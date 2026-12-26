// Finding, checking and installing new versions of Cue from its GitHub releases. Nothing is
// downloaded until cue_update_install, which only runs when the user says yes.
#import <AppKit/AppKit.h>
#import <Security/Security.h>
#include "cue.h"

static NSString *const RELEASES = @"https://api.github.com/repos/mcmantai/cue/releases/";
static NSString *const DOWNLOADS = @"https://github.com/mcmantai/cue/releases/download/";
static const NSTimeInterval DAY = 24 * 60 * 60;

// Why the last check or install failed. Mirrored in src/macos/native.blood.
enum { WHY_NETWORK = 1, WHY_UNTRUSTED = 2, WHY_PLACE = 3, WHY_INSTALL = 4 };

// Main thread only.
static NSString *g_version = @"", *g_notes = @"";
static NSURL *g_url;
static bool g_busy;
static NSTimer *g_timer;
static NSDate *g_checked;  // when GitHub last answered
static int32_t g_why;

static void finish(uint8_t event, int32_t why) {
    dispatch_async(dispatch_get_main_queue(), ^{ g_busy = false; g_why = why; cue_post(event); });
}

static NSURLSession *session(void) {
    static NSURLSession *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *c = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        c.timeoutIntervalForRequest = 20;
        c.timeoutIntervalForResource = 10 * 60;
        s = [NSURLSession sessionWithConfiguration:c];
    });
    return s;
}

// Who signed this copy, or nil for one built on this Mac.
static NSString *own_team(void) {
    static NSString *team;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        SecCodeRef me = NULL;
        SecStaticCodeRef code = NULL;
        CFDictionaryRef info = NULL;
        if (SecCodeCopySelf(kSecCSDefaultFlags, &me) == errSecSuccess && SecCodeCopyStaticCode(me, kSecCSDefaultFlags, &code) == errSecSuccess
            && SecCodeCopySigningInformation(code, kSecCSSigningInformation, &info) == errSecSuccess) {
            team = [((__bridge NSDictionary *)info)[(__bridge NSString *)kSecCodeInfoTeamIdentifier] copy];
        }
        if (info) CFRelease(info);
        if (code) CFRelease(code);
        if (me) CFRelease(me);
    });
    return team;
}

// Whether `app` is Cue at that version, unaltered, signed by the same developer as this copy, and
// notarized by Apple. The version matters: an old release is still signed, and may have known bugs.
static bool trusted(NSURL *app, NSString *team, NSString *version) {
    NSString *rule = [NSString stringWithFormat:@"anchor apple generic and identifier \"%@\""
        " and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
        " and certificate leaf[subject.OU] = \"%@\" and notarized", BUNDLE_ID, team];
    SecStaticCodeRef code = NULL;
    SecRequirementRef must = NULL;
    OSStatus status = SecRequirementCreateWithString((__bridge CFStringRef)rule, kSecCSDefaultFlags, &must);
    if (status == errSecSuccess) status = SecStaticCodeCreateWithPath((__bridge CFURLRef)app, kSecCSDefaultFlags, &code);
    if (status == errSecSuccess) status = SecStaticCodeCheckValidity(code, kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate, must);
    if (code) CFRelease(code);
    if (must) CFRelease(must);
    if (status != errSecSuccess) { NSLog(@"Cue: update refused: %d", (int)status); return false; }
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfURL:[app URLByAppendingPathComponent:@"Contents/Info.plist"] error:nil];
    return [info[@"CFBundleShortVersionString"] isEqual:version];
}

static bool run(NSString *tool, NSArray<NSString *> *arguments) {
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:tool];
    task.arguments = arguments;
    if (![task launchAndReturnError:nil]) return false;
    [task waitUntilExit];
    return task.terminationStatus == 0;
}

// 1 when this copy can replace itself: only one signed by a developer knows whose updates to trust.
int32_t cue_update_possible(void) { return NSBundle.mainBundle.bundleIdentifier && own_team() ? 1 : 0; }

// Asks GitHub about the release at `path`. `done` gets the release, or nil, and the HTTP status, off the main thread.
static void ask(NSString *path, void (^done)(NSDictionary *release, NSInteger status)) {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[RELEASES stringByAppendingString:path]]];
    [request setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
    [[session() dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = error ? 0 : ((NSHTTPURLResponse *)response).statusCode;
        id release = status == 200 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        done([release isKindOfClass:NSDictionary.class] ? release : nil, status);
    }] resume];
}

static NSString *notes_of(NSDictionary *release) { return [release[@"body"] isKindOfClass:NSString.class] ? release[@"body"] : @""; }

void cue_update_check(void) {
    if (g_busy) return;
    g_busy = true;
    ask(@"latest", ^(NSDictionary *release, NSInteger status) {
        (void)status;
        NSString *tag = release[@"tag_name"];
        if (![tag isKindOfClass:NSString.class] || ![tag hasPrefix:@"v"]) { finish(EV_UPDATE_FAILED, WHY_NETWORK); return; }
        NSString *notes = notes_of(release);
        // Made here, not taken from the answer, so it can only ever be one of Cue's own releases.
        NSString *name = [tag stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet];
        NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"%@%@/Cue.zip", DOWNLOADS, name]];
        dispatch_async(dispatch_get_main_queue(), ^{
            g_version = [tag substringFromIndex:1];
            g_notes = notes;
            g_url = url;
            g_checked = [NSDate date];
            g_busy = false;
            cue_post(EV_UPDATE_CHECKED);
        });
    });
}

// Checks now and then once a day, or stops. Looks at the clock every hour, since a timer set for a
// day doesn't count the time the Mac is asleep. A check that fails is tried again an hour later.
void cue_update_watch(int32_t on) {
    [g_timer invalidate];
    g_timer = nil;
    if (!on || !cue_update_possible()) return;
    g_timer = [NSTimer scheduledTimerWithTimeInterval:60 * 60 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        if (!g_checked || -g_checked.timeIntervalSinceNow >= DAY) cue_update_check();
    }];
    g_timer.tolerance = 5 * 60;
    if (!g_checked || -g_checked.timeIntervalSinceNow >= DAY) cue_update_check();
}

// Waits for this copy to quit, then opens the one now in its place.
static bool reopen_after_quit(NSURL *app) {
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:@"/bin/sh"];
    task.arguments = @[@"-c", @"n=0; while kill -0 \"$1\" 2>/dev/null && [ $n -lt 100 ]; do sleep 0.1; n=$((n+1)); done; exec /usr/bin/open \"$2\"",
                       @"sh", [NSString stringWithFormat:@"%d", getpid()], app.path];
    return [task launchAndReturnError:nil];
}

// Puts the downloaded zip in place of this copy. Returns 0, or why not. Off the main thread.
static int32_t install(NSURL *zip, NSURL *here, NSURL *work, NSString *team, NSString *version) {
    NSFileManager *files = NSFileManager.defaultManager;
    if (!run(@"/usr/bin/ditto", @[@"-x", @"-k", zip.path, work.path])) return WHY_UNTRUSTED;
    NSURL *fresh = [work URLByAppendingPathComponent:@"Cue.app"];
    if (!trusted(fresh, team, version)) return WHY_UNTRUSTED;
    NSError *error = nil;
    if (![files replaceItemAtURL:here withItemAtURL:fresh backupItemName:nil options:0 resultingItemURL:nil error:&error]) {
        NSLog(@"Cue: update not installed: %@", error);
        return WHY_INSTALL;
    }
    return 0;
}

// Downloads the version last found and swaps it in. Posts INSTALLED, after which Cue should quit.
void cue_update_install(void) {
    if (g_busy) return;
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *here = NSBundle.mainBundle.bundleURL;
    NSString *team = own_team(), *version = g_version;
    g_busy = true;
    if (!team || !g_url) { finish(EV_UPDATE_FAILED, WHY_INSTALL); return; }
    // macOS runs an app straight from a download out of a hidden read-only copy.
    if ([here.path containsString:@"/AppTranslocation/"] || ![files isWritableFileAtPath:here.path]
        || ![files isWritableFileAtPath:here.URLByDeletingLastPathComponent.path]) { finish(EV_UPDATE_FAILED, WHY_PLACE); return; }
    // On the same disk as this copy, so that swapping them is a single step.
    NSURL *work = [files URLForDirectory:NSItemReplacementDirectory inDomain:NSUserDomainMask appropriateForURL:here create:YES error:nil];
    if (!work) { finish(EV_UPDATE_FAILED, WHY_INSTALL); return; }
    [[session() downloadTaskWithURL:g_url completionHandler:^(NSURL *file, NSURLResponse *response, NSError *error) {
        int32_t why = WHY_NETWORK;
        if (!error && ((NSHTTPURLResponse *)response).statusCode == 200) why = install(file, here, work, team, version);
        [NSFileManager.defaultManager removeItemAtURL:work error:nil];
        if (why == 0 && !reopen_after_quit(here)) NSLog(@"Cue: updated, but it has to be opened by hand");
        finish(why == 0 ? EV_UPDATE_INSTALLED : EV_UPDATE_FAILED, why);
    }] resume];
}

int32_t cue_update_problem(void) { return g_why; }

// Copies `text` as UTF-8, cut to fit without splitting a letter. Returns its length.
static uint64_t copy_out(NSString *text, uint8_t *out, uint64_t cap) {
    NSUInteger used = 0;
    [text getBytes:out maxLength:cap usedLength:&used encoding:NSUTF8StringEncoding options:0 range:NSMakeRange(0, text.length) remainingRange:NULL];
    return used;
}
uint64_t cue_update_version(uint8_t *out, uint64_t cap) { return copy_out(g_version, out, cap); }
uint64_t cue_update_notes(uint8_t *out, uint64_t cap) { return copy_out(g_notes, out, cap); }

// What the release of this version says. Any copy can ask, also one that can't update itself.
static NSString *g_own_notes = @"";

void cue_notes_get(const uint8_t *bytes, uint64_t len) {
    NSString *version = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
    ask([@"tags/v" stringByAppendingString:version], ^(NSDictionary *release, NSInteger status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            g_own_notes = notes_of(release);
            // A version that isn't released yet has no notes, which is no failure.
            cue_post(release || status == 404 ? EV_NOTES : EV_NOTES_FAILED);
        });
    });
}
uint64_t cue_notes(uint8_t *out, uint64_t cap) { return copy_out(g_own_notes, out, cap); }

int32_t cue_still(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion ? 1 : 0; }
