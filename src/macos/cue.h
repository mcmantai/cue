#include <stdint.h>

// Events for the window loop, one byte each through a pipe. Mirrored in src/macos/native.blood.
enum {
    EV_THEME = 1, EV_REOPEN = 2, EV_QUIT = 3, EV_RECORDED = 4, EV_RECORD_CANCELLED = 5, EV_OPEN_FAILED = 6,
    EV_UPDATE_CHECKED = 7, EV_UPDATE_FAILED = 8, EV_UPDATE_INSTALLED = 9,
    EV_NOTES = 10, EV_NOTES_FAILED = 11,
};

// What the released Cue is called by macOS. Cue Dev, which build.sh makes, has another identifier.
#define BUNDLE_ID @"app.cue.launcher"

// From any thread.
void cue_post(uint8_t event);
