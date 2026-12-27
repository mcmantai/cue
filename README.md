<p align="center"><img src="docs/icon.png" width="128" alt=""></p>
<h1 align="center">Cue</h1>
<p align="center">A small, fast app launcher for macOS, written in Swift and AppKit.</p>
<p align="center">
  <a href="https://github.com/mcmantai/cue/releases/latest"><img src="https://img.shields.io/github/v/release/mcmantai/cue?style=flat-square&label=release&color=0a84ff" alt="Latest release"></a>
  <a href="https://github.com/mcmantai/cue/releases"><img src="https://img.shields.io/github/downloads/mcmantai/cue/total?style=flat-square&color=0a84ff" alt="Downloads"></a>
  <a href="#install"><img src="https://img.shields.io/badge/macOS-15%2B-black?style=flat-square&logo=apple&logoColor=white" alt="macOS 15 or later"></a>
  <a href="Package.swift"><img src="https://img.shields.io/badge/Swift-6-f05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/mcmantai/cue?style=flat-square&color=34c759" alt="MIT license"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/launcher-dark.png">
    <img src="docs/launcher-light.png" width="726" alt="Cue, with a search field over a row of eight app icons">
  </picture>
</p>

Press <kbd>⌥</kbd> <kbd>Space</kbd> anywhere and your favorite and recent apps are there, a key away. For any other, type part of an app's name, and press <kbd>Return</kbd>. Any part of the name works: `studio` finds Visual Studio Code. So do its initials, `vsc`. Accents don't matter: `cafe` finds Café.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/search-dark.png">
    <img src="docs/search-light.png" width="726" alt="Cue showing the apps that match “fi”, and a web search for it below them">
  </picture>
</p>

Cue also works out sums and searches the web.

## Install

Cue needs macOS 15 or later on a Mac with Apple silicon.

Download `Cue.zip` from [Releases](https://github.com/mcmantai/cue/releases), unzip it, and move `Cue.app` to Applications.

## Use

| Keys | |
| --- | --- |
| <kbd>⌥</kbd> <kbd>Space</kbd> | Open or close Cue |
| <kbd>←</kbd> <kbd>→</kbd> | Choose an icon |
| <kbd>↓</kbd> | List your favorites, recent apps and all others, then <kbd>↑</kbd> <kbd>↓</kbd> to choose one |
| <kbd>Return</kbd> | Open it, or switch to it |
| <kbd>⌘</kbd> <kbd>1</kbd> to <kbd>⌘</kbd> <kbd>8</kbd> | Open one of the eight in sight. Hold <kbd>⌘</kbd> to see their numbers |
| <kbd>⌥</kbd> <kbd>←</kbd>, <kbd>⌥</kbd> <kbd>→</kbd> | Move the selected favorite along the row |
| <kbd>⌘</kbd> <kbd>K</kbd> | More actions for the selected app |
| <kbd>⌘</kbd> <kbd>Return</kbd> | Show it in Finder |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> | Copy its path |
| <kbd>⌘</kbd> <kbd>,</kbd> | Settings |
| <kbd>Esc</kbd> | Go back, or close Cue |

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/numbers-dark.png">
    <img src="docs/numbers-light.png" width="726" alt="Cue while ⌘ is held down, with the numbers 1 to 8 on the icons">
  </picture>
</p>

The row holds eight apps: up to six favorites, then the apps you opened last with Cue. If that leaves room, apps that are already open fill it. A dot marks the ones that are open. Your recent apps stay on your Mac, with your settings.

Press <kbd>↓</kbd> for the whole list: your favorites, the last five other apps you opened, then all the rest by name.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/list-dark.png">
    <img src="docs/list-light.png" width="726" alt="Cue’s list of apps, with Favorites first and Recent below them">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/actions-dark.png">
    <img src="docs/actions-light.png" width="726" alt="The actions for Messages, below its icon: switch to, show in Finder, copy path, add to favorites, set alias, hide and quit">
  </picture>
</p>

To make Cue your own, right-click an app, or select it and press <kbd>⌘</kbd> <kbd>K</kbd>:

- **Add to Favorites** keeps it at the start of the row. To change their order, select one and press <kbd>⌥</kbd> <kbd>←</kbd> or <kbd>⌥</kbd> <kbd>→</kbd>. The row has room for six. The list below it starts with all of them, and there <kbd>⌥</kbd> <kbd>↑</kbd> and <kbd>⌥</kbd> <kbd>↓</kbd> move them.
- **Set alias…** gives it a short name of yours. The app shows up as you type it, and comes first once you have typed it all.
- **Hide** takes it out of Cue. Hidden apps are listed in the settings, where you can bring them back. Typing an app's full name finds it too.

Type a sum, such as `18*24` or `(3+4)/2`, and press <kbd>Return</kbd> to copy the answer. Cue knows `+`, `-`, `*`, `/`, `^`, `%` and brackets, and `200+10%` is 220, as on a calculator.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/sum-dark.png">
    <img src="docs/sum-light.png" width="726" alt="Cue with “18*24” typed and the answer, 432, below it">
  </picture>
</p>

The last result is always a web search for what you typed, which opens in your browser. Nothing is sent until you choose it.

Pointing at an app selects it too. Cue takes on the color of the selected app's icon. If the app is running, <kbd>⌘</kbd> <kbd>K</kbd> also offers to quit it.

The window is frosted glass, or Liquid Glass on macOS 26, so your desktop shows through. If Reduce transparency is on in System Settings, Cue stays solid.

Cue has no Dock icon. To quit it, open the settings and click Quit Cue.

## Settings

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/settings-dark.png">
    <img src="docs/settings-light.png" width="726" alt="Cue's settings: shortcut, theme, web search, open at login, check for updates and hidden apps">
  </picture>
</p>

- **Shortcut:** click it and press the new keys. To use <kbd>⌘</kbd> <kbd>Space</kbd>, first turn off Spotlight's shortcut in System Settings › Keyboard › Keyboard Shortcuts.
- **Theme:** light, dark, or the same as your Mac.
- **Web search:** Google, DuckDuckGo or Bing, or off if Cue should only find apps.
- **Open at login:** move Cue to Applications before turning this on.
- **Check for updates:** Cue looks on GitHub once a day. When there is a new version, Cue says so beside the search field. Click that to see what's new, then update or say not now. Nothing is installed unless you say yes.
- **Hidden apps:** the apps you left out of the list, each with a button to bring it back. Only there once you have hidden one.

Click the version at the bottom to see what's new in it.

## License

[MIT](LICENSE)
