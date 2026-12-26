// What only macOS can do for Cue: opening apps, recording a shortcut, launch at login,
// the system theme, and being asked to reopen or quit. Everything runs on the main thread.
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <ServiceManagement/ServiceManagement.h>
#include <fcntl.h>
#include <unistd.h>
#include "cue.h"

// Modifier bits, mirrored in src/core/hotkey.blood.
enum { MOD_CMD = 1, MOD_SHIFT = 2, MOD_OPT = 4, MOD_CTRL = 8 };

static int g_pipe[2] = { -1, -1 };
static bool g_recording;
static uint32_t g_code, g_mods;

void cue_post(uint8_t event) {
    if (g_pipe[1] >= 0) (void)!write(g_pipe[1], &event, 1);
}

static NSString *text_of(const uint8_t *bytes, uint64_t len) {
    return [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
}

@interface CueEvents : NSObject
@end
@implementation CueEvents
- (void)themeChanged:(NSNotification *)note { (void)note; cue_post(EV_THEME); }
- (void)reopen:(NSAppleEventDescriptor *)event reply:(NSAppleEventDescriptor *)reply { (void)event; (void)reply; cue_post(EV_REOPEN); }
- (void)quit:(NSAppleEventDescriptor *)event reply:(NSAppleEventDescriptor *)reply { (void)event; (void)reply; cue_post(EV_QUIT); }
@end
static CueEvents *g_events;

// The end of the pipe to watch, or -1.
int32_t cue_events_fd(void) {
    if (g_pipe[0] < 0) {
        if (pipe(g_pipe) != 0) return -1;
        for (int i = 0; i < 2; i++) {
            fcntl(g_pipe[i], F_SETFL, O_NONBLOCK);
            fcntl(g_pipe[i], F_SETFD, FD_CLOEXEC);
        }
    }
    return g_pipe[0];
}

// The next event, or 0 when there are none.
int32_t cue_next_event(void) {
    uint8_t event = 0;
    return read(g_pipe[0], &event, 1) == 1 ? event : 0;
}

static bool g_at_login;

// Call before the first window. Makes the app object ours, and notes whether macOS started Cue
// because the user logged in.
void cue_prepare(void) {
    [NSClassFromString(@"CueApplication") sharedApplication];
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        (void)note;
        NSAppleEventDescriptor *event = NSAppleEventManager.sharedAppleEventManager.currentAppleEvent;
        g_at_login = event.eventID == kAEOpenApplication
            && [event paramDescriptorForKeyword:keyAEPropData].enumCodeValue == keyAELaunchedAsLogInItem;
    }];
}

// 1 for every copy but the released Cue, so that none of them touches its settings.
int32_t cue_dev(void) { return [NSBundle.mainBundle.bundleIdentifier isEqualToString:BUNDLE_ID] ? 0 : 1; }

// 1 when macOS was asked for less transparency.
int32_t cue_opaque(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency ? 1 : 0; }

int32_t cue_at_login(void) { return g_at_login ? 1 : 0; }

// Call once the first window exists: AppKit installs its own handlers for these before that. Its
// answer to "quit" is always "cancel", which would hold up logging out.
void cue_listen(void) {
    g_events = [CueEvents new];
    [NSDistributedNotificationCenter.defaultCenter addObserver:g_events selector:@selector(themeChanged:)
                                                          name:@"AppleInterfaceThemeChangedNotification" object:nil];
    NSAppleEventManager *events = NSAppleEventManager.sharedAppleEventManager;
    [events setEventHandler:g_events andSelector:@selector(reopen:reply:) forEventClass:kCoreEventClass andEventID:kAEReopenApplication];
    [events setEventHandler:g_events andSelector:@selector(quit:reply:) forEventClass:kCoreEventClass andEventID:kAEQuitApplication];
}

int32_t cue_system_dark(void) {
    NSString *style = [NSUserDefaults.standardUserDefaults persistentDomainForName:NSGlobalDomain][@"AppleInterfaceStyle"];
    return [style isEqualToString:@"Dark"] ? 1 : 0;
}

void cue_open_app(const uint8_t *bytes, uint64_t len) {
    NSString *path = text_of(bytes, len);
    if (!path) { cue_post(EV_OPEN_FAILED); return; }
    [NSWorkspace.sharedWorkspace openApplicationAtURL:[NSURL fileURLWithPath:path]
                                        configuration:[NSWorkspaceOpenConfiguration configuration]
                                    completionHandler:^(NSRunningApplication *app, NSError *error) {
        (void)app;
        if (error) cue_post(EV_OPEN_FAILED);
    }];
}

void cue_reveal(const uint8_t *bytes, uint64_t len) {
    NSString *path = text_of(bytes, len);
    if (!path || ![NSFileManager.defaultManager fileExistsAtPath:path]) { cue_post(EV_OPEN_FAILED); return; }
    [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[[NSURL fileURLWithPath:path]]];
}

void cue_copy(const uint8_t *bytes, uint64_t len) {
    NSString *text = text_of(bytes, len);
    if (!text) return;
    [NSPasteboard.generalPasteboard clearContents];
    [NSPasteboard.generalPasteboard setString:text forType:NSPasteboardTypeString];
}

// The copies of an app that are running, by its identifier: macOS may run it from another path than
// the one it is listed at, as it does with Safari. None for Finder, which is always there.
static NSArray<NSRunningApplication *> *running_copies(const uint8_t *bytes, uint64_t len) {
    NSString *path = text_of(bytes, len);
    NSString *name = path ? [NSBundle bundleWithPath:path].bundleIdentifier : nil;
    if (!name || [name isEqualToString:@"com.apple.finder"]) return @[];
    return [NSRunningApplication runningApplicationsWithBundleIdentifier:name];
}

int32_t cue_running(const uint8_t *bytes, uint64_t len) { return running_copies(bytes, len).count ? 1 : 0; }

// Asks, as Quit in the app's own menu does, so that it can offer to save first.
void cue_quit_app(const uint8_t *bytes, uint64_t len) {
    for (NSRunningApplication *app in running_copies(bytes, len)) [app terminate];
}

// The colour an app's icon is known by, as 0xRRGGBB, light enough for black text. 0 for an icon in greys.
static uint32_t icon_color(NSString *path) {
    enum { SIDE = 32, HUES = 24 };
    uint8_t px[SIDE * SIDE * 4] = { 0 };
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c = CGBitmapContextCreate(px, SIDE, SIDE, 8, SIDE * 4, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!c) return 0;
    NSRect box = NSMakeRect(0, 0, SIDE, SIDE);
    CGImageRef icon = [[NSWorkspace.sharedWorkspace iconForFile:path] CGImageForProposedRect:&box context:nil hints:nil];
    if (icon) CGContextDrawImage(c, CGRectMake(0, 0, SIDE, SIDE), icon);
    CGContextRelease(c);

    // Strong colours count for more, so that a white icon with a red band is red.
    double weight[HUES] = { 0 }, sum[HUES][3] = { { 0 } }, all = 0, solid = 0;
    for (int i = 0; i < SIDE * SIDE; i++) {
        if (px[i * 4 + 3] < 200) continue;
        solid++;
        double r = px[i * 4] / 255.0, g = px[i * 4 + 1] / 255.0, b = px[i * 4 + 2] / 255.0;
        double top = fmax(r, fmax(g, b)), range = top - fmin(r, fmin(g, b));
        if (top < 0.2 || range / top < 0.25) continue;
        double hue = top == r ? fmod((g - b) / range + 6, 6) : top == g ? (b - r) / range + 2 : (r - g) / range + 4;
        double w = range * range;
        int h = (int)(hue / 6 * HUES) % HUES;
        weight[h] += w; all += w;
        sum[h][0] += r * w; sum[h][1] += g * w; sum[h][2] += b * w;
    }
    if (!solid || all / solid < 0.004) return 0;

    // The strongest hue with its neighbours, since one colour often lies across two of them.
    int best = 0;
    double most = -1;
    for (int h = 0; h < HUES; h++) {
        double w = weight[h] + weight[(h + 1) % HUES] + weight[(h + HUES - 1) % HUES];
        if (w > most) { most = w; best = h; }
    }
    double rgb[3] = { 0 };
    for (int k = 0; k < 3; k++) rgb[k] = (sum[best][k] + sum[(best + 1) % HUES][k] + sum[(best + HUES - 1) % HUES][k]) / most;
    for (int n = 0; n < 20; n++) {
        double light = 0.2126 * pow(rgb[0], 2.2) + 0.7152 * pow(rgb[1], 2.2) + 0.0722 * pow(rgb[2], 2.2);
        if (light >= 0.3) break;
        for (int k = 0; k < 3; k++) rgb[k] += (1 - rgb[k]) * 0.08;
    }
    return (uint32_t)lround(rgb[0] * 255) << 16 | (uint32_t)lround(rgb[1] * 255) << 8 | (uint32_t)lround(rgb[2] * 255);
}

static NSMutableDictionary<NSString *, NSNumber *> *g_colors;  // by path
static NSMutableOrderedSet<NSString *> *g_unlearned;

static uint32_t color_of(NSString *path) {
    if (!g_colors) g_colors = [NSMutableDictionary dictionary];
    if (!g_colors[path]) g_colors[path] = @(icon_color(path));
    return g_colors[path].unsignedIntValue;
}

uint32_t cue_icon_color(const uint8_t *bytes, uint64_t len) {
    NSString *path = text_of(bytes, len);
    return path ? color_of(path) : 0;
}

// One icon at a time with a pause after each, so that typing never waits for more than one.
static void learn_next(void) {
    @autoreleasepool {
        NSString *path = g_unlearned.firstObject;
        if (!path) return;
        color_of(path);
        [g_unlearned removeObjectAtIndex:0];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ learn_next(); });
}

// Works out an app's colour soon, since a few icons are slow to draw.
void cue_learn_color(const uint8_t *bytes, uint64_t len) {
    NSString *path = text_of(bytes, len);
    if (!path || g_colors[path]) return;
    if (!g_unlearned) g_unlearned = [NSMutableOrderedSet orderedSet];
    bool idle = g_unlearned.count == 0;
    [g_unlearned addObject:path];
    if (idle) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ learn_next(); });
}

// The name macOS shows for an app, as UTF-8. Returns its length, 0 for none. Remembered, since asking
// takes long enough to notice for all of them.
uint64_t cue_app_name(const uint8_t *bytes, uint64_t len, uint8_t *out, uint64_t cap) {
    static NSMutableDictionary<NSString *, NSData *> *known;
    if (!known) known = [NSMutableDictionary dictionary];
    NSString *path = text_of(bytes, len);
    if (!path) return 0;
    NSData *text = known[path];
    if (!text) {
        NSString *name = [NSFileManager.defaultManager displayNameAtPath:path];
        // There when Finder is set to show every extension.
        if ([name.pathExtension.lowercaseString isEqualToString:@"app"]) name = name.stringByDeletingPathExtension;
        text = [name dataUsingEncoding:NSUTF8StringEncoding] ?: NSData.data;
        known[path] = text;
    }
    if (text.length > cap) return 0;
    memcpy(out, text.bytes, text.length);
    return text.length;
}

// Where a window this size goes on the screen with the pointer: centred, a little above the middle.
void cue_place(float w, float h, float *out, uint64_t n) {
    if (n < 2) return;
    NSPoint at = NSEvent.mouseLocation;
    NSScreen *screen = NSScreen.mainScreen;
    for (NSScreen *s in NSScreen.screens) if (NSMouseInRect(at, s.frame, NO)) screen = s;
    NSRect r = screen.visibleFrame;
    out[0] = (float)round(NSMidX(r) - w / 2);
    out[1] = (float)round(NSMinY(r) + (r.size.height - h) * 0.62);
}

// 0 off, 1 on, 2 waiting for approval in System Settings, -1 not possible for this copy.
int32_t cue_login_status(void) {
    if (!NSBundle.mainBundle.bundleIdentifier) return -1;
    switch (SMAppService.mainAppService.status) {
        case SMAppServiceStatusEnabled: return 1;
        case SMAppServiceStatusRequiresApproval: return 2;
        default: return 0;
    }
}

int32_t cue_login_set(int32_t on) {
    if (!NSBundle.mainBundle.bundleIdentifier) return 0;
    NSError *error = nil;
    SMAppService *service = SMAppService.mainAppService;
    BOOL ok = on ? [service registerAndReturnError:&error] : [service unregisterAndReturnError:&error];
    if (!ok) NSLog(@"Cue: launch at login: %@", error);
    return ok ? 1 : 0;
}

void cue_login_settings(void) { [SMAppService openSystemSettingsLoginItems]; }

static uint32_t mods_of(NSEventModifierFlags f) {
    return ((f & NSEventModifierFlagCommand) ? MOD_CMD : 0) | ((f & NSEventModifierFlagShift) ? MOD_SHIFT : 0)
         | ((f & NSEventModifierFlagOption) ? MOD_OPT : 0) | ((f & NSEventModifierFlagControl) ? MOD_CTRL : 0);
}

void cue_record_start(void) { g_recording = true; }
void cue_record_stop(void) { g_recording = false; }

// While recording, takes key presses off the queue before Blood's window sees them. An event monitor
// can't do this: those run in sendEvent:, which Blood's window loop skips for keys.
@interface CueApplication : NSApplication
@end
@implementation CueApplication
- (NSEvent *)nextEventMatchingMask:(NSEventMask)mask untilDate:(NSDate *)until inMode:(NSRunLoopMode)mode dequeue:(BOOL)dequeue {
    for (;;) {
        NSEvent *e = [super nextEventMatchingMask:mask untilDate:until inMode:mode dequeue:dequeue];
        if (!g_recording || !dequeue || e.type != NSEventTypeKeyDown) return e;
        if (e.isARepeat) continue;
        uint32_t mods = mods_of(e.modifierFlags);
        if (e.keyCode == kVK_Escape && mods == 0) {
            cue_post(EV_RECORD_CANCELLED);
        } else {
            g_code = e.keyCode;
            g_mods = mods;
            cue_post(EV_RECORDED);
        }
    }
}
@end

uint32_t cue_recorded_code(void) { return g_code; }
uint32_t cue_recorded_mods(void) { return g_mods; }

// 1 when macOS itself has this shortcut turned on, such as Spotlight's.
int32_t cue_key_taken(uint32_t code, uint32_t mods) {
    UInt32 want = ((mods & MOD_CMD) ? cmdKey : 0) | ((mods & MOD_SHIFT) ? shiftKey : 0)
                | ((mods & MOD_OPT) ? optionKey : 0) | ((mods & MOD_CTRL) ? controlKey : 0);
    CFArrayRef found = NULL;
    if (CopySymbolicHotKeys(&found) != noErr || !found) return 0;
    for (NSDictionary *k in CFBridgingRelease(found)) {
        if (![k[(__bridge NSString *)kHISymbolicHotKeyEnabled] boolValue]) continue;
        UInt32 have = [k[(__bridge NSString *)kHISymbolicHotKeyModifiers] unsignedIntValue] & (cmdKey | shiftKey | optionKey | controlKey);
        if ([k[(__bridge NSString *)kHISymbolicHotKeyCode] unsignedIntValue] == code && have == want) return 1;
    }
    return 0;
}

// What the current keyboard layout prints for a key, as UTF-8. Returns its length, 0 for none.
uint64_t cue_key_text(uint32_t code, uint8_t *out, uint64_t cap) {
    TISInputSourceRef source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource();
    if (!source) return 0;
    uint64_t n = 0;
    CFDataRef data = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData);
    if (data) {
        UInt32 dead = 0;
        UniChar chars[4];
        UniCharCount count = 0;
        if (UCKeyTranslate((const UCKeyboardLayout *)CFDataGetBytePtr(data), (UInt16)code, kUCKeyActionDisplay, 0, LMGetKbdType(),
                           kUCKeyTranslateNoDeadKeysMask, &dead, 4, &count, chars) == noErr && count > 0 && chars[0] > 0x20 && chars[0] != 0x7f) {
            NSData *text = [[NSString stringWithCharacters:chars length:count].uppercaseString dataUsingEncoding:NSUTF8StringEncoding];
            if (text.length <= cap) { memcpy(out, text.bytes, text.length); n = text.length; }
        }
    }
    CFRelease(source);
    return n;
}
