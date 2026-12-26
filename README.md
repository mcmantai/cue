<p align="center"><img src="docs/icon.png" width="128" alt=""></p>
<h1 align="center">Cue</h1>
<p align="center">A small, fast app launcher for macOS, written in <a href="https://blood-lang.org">Blood</a>.</p>
<p align="center">
  <a href="https://github.com/mcmantai/cue/actions/workflows/test.yml"><img src="https://github.com/mcmantai/cue/actions/workflows/test.yml/badge.svg?branch=main" alt="Tests"></a>
  <a href="https://github.com/mcmantai/cue/releases/latest"><img src="https://img.shields.io/github/v/release/mcmantai/cue" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B%20%C2%B7%20Apple%20silicon-black?logo=apple" alt="macOS 15 or later, Apple silicon">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/mcmantai/cue" alt="MIT license"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/launcher-dark.png">
    <img src="docs/launcher-light.png" width="726" alt="Cue showing the apps that match “fi”">
  </picture>
</p>

Press <kbd>⌥</kbd> <kbd>Space</kbd> anywhere, type part of an app's name, and press <kbd>Return</kbd>. Any part of the name works: `studio` finds Visual Studio Code. So do its initials, `vsc`. Accents don't matter: `cafe` finds Café.

## Install

Cue needs macOS 15 or later on a Mac with Apple silicon.

Download `Cue.zip` from [Releases](https://github.com/mcmantai/cue/releases), unzip it, and move `Cue.app` to Applications.

## Use

| Keys | |
| --- | --- |
| <kbd>⌥</kbd> <kbd>Space</kbd> | Open or close Cue |
| <kbd>↑</kbd> <kbd>↓</kbd> | Choose an app |
| <kbd>Return</kbd> | Open it |
| <kbd>⌘</kbd> <kbd>K</kbd> | More actions for the selected app |
| <kbd>⌘</kbd> <kbd>Return</kbd> | Show it in Finder |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> | Copy its path |
| <kbd>⌘</kbd> <kbd>,</kbd> | Settings |
| <kbd>Esc</kbd> | Go back, or close Cue |

Cue opens on the last five apps you opened with it, with all your apps below them. That list stays on your Mac, with your settings.

Pointing at an app selects it too. Cue takes on the color of the selected app's icon. If the app is running, <kbd>⌘</kbd> <kbd>K</kbd> also offers to quit it.

The window is frosted glass, so your desktop shows through. If Reduce transparency is on in System Settings, Cue stays solid.

Cue has no Dock icon. To quit it, open the settings and click Quit Cue.

## Settings

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/settings-dark.png">
    <img src="docs/settings-light.png" width="726" alt="Cue's settings: shortcut, theme, open at login and check for updates">
  </picture>
</p>

- **Shortcut:** click it and press the new keys. To use <kbd>⌘</kbd> <kbd>Space</kbd>, first turn off Spotlight's shortcut in System Settings › Keyboard › Keyboard Shortcuts.
- **Theme:** light, dark, or the same as your Mac.
- **Open at login:** move Cue to Applications before turning this on.
- **Check for updates:** Cue looks on GitHub once a day. When there is a new version, a small Q pulses in the corner. Click it to see what's new, then update or say not now. Nothing is installed unless you say yes.

## License

[MIT](LICENSE)
