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
    <img src="docs/launcher-light.png" width="726" alt="Cue, with a search field over a list of apps: Favorites first, then Recent">
  </picture>
</p>

Press <kbd>⌥</kbd> <kbd>Space</kbd> anywhere and your favorite and recent apps are at the top of the list. For any other, type part of an app's name, and press <kbd>Return</kbd>. Any part of the name works: `studio` finds Visual Studio Code. So do its initials, `vsc`. Accents don't matter: `cafe` finds Café.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/search-dark.png">
    <img src="docs/search-light.png" width="726" alt="Cue showing the apps that match “fi”">
  </picture>
</p>

Cue also opens your Git repositories, works out sums and searches the web.

## Install

Cue needs macOS 15 or later on a Mac with Apple silicon.

Download `Cue.zip` from [Releases](https://github.com/mcmantai/cue/releases), unzip it, and move `Cue.app` to Applications.

## Use

| Keys | |
| --- | --- |
| <kbd>⌥</kbd> <kbd>Space</kbd> | Open or close Cue |
| <kbd>↑</kbd> <kbd>↓</kbd> | Choose an app |
| <kbd>Tab</kbd> | Jump to the next part of the list: Favorites, Recent or All apps |
| <kbd>Return</kbd> | Open it, or switch to it |
| <kbd>⌘</kbd> <kbd>1</kbd> to <kbd>⌘</kbd> <kbd>8</kbd> | Open one of the eight in sight. Hold <kbd>⌘</kbd> to see their numbers |
| <kbd>⌥</kbd> <kbd>↑</kbd>, <kbd>⌥</kbd> <kbd>↓</kbd> | Move the selected favorite up or down |
| <kbd>⌘</kbd> <kbd>K</kbd> | More actions for the selected app |
| <kbd>⌘</kbd> <kbd>Return</kbd> | Show it in Finder |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> | Copy its path |
| <kbd>⌘</kbd> <kbd>,</kbd> | Settings |
| <kbd>Esc</kbd> | Clear what you typed, go back, or close Cue |

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/numbers-dark.png">
    <img src="docs/numbers-light.png" width="726" alt="Cue while ⌘ is held down, with a number beside each app in sight">
  </picture>
</p>

The list starts with your favorites, then the last five other apps you opened with Cue, then all the rest by name. A dot marks the apps that are open. Your recent apps stay on your Mac, with your settings.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/actions-dark.png">
    <img src="docs/actions-light.png" width="726" alt="The actions for Messages, beside its name: switch to, show in Finder, copy path, add to favorites, set alias, hide and quit">
  </picture>
</p>

To make Cue your own, right-click an app, or select it and press <kbd>⌘</kbd> <kbd>K</kbd>:

- **Add to Favorites** keeps it at the top of the list. To change their order, select one and press <kbd>⌥</kbd> <kbd>↑</kbd> or <kbd>⌥</kbd> <kbd>↓</kbd>.
- **Set alias…** gives it a short name of yours. The app shows up as you type it, and comes first once you have typed it all.
- **Hide** takes it out of Cue. Typing its full name still finds it.

Your apps, in the settings, has all of these in one place. Type there to find any other app, choose the star, the alias or Hide with <kbd>←</kbd> and <kbd>→</kbd>, and press <kbd>Return</kbd>.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/yours-dark.png">
    <img src="docs/yours-light.png" width="726" alt="Your apps: the favorites, then an app with an alias, then the hidden ones. The selected app has a star, its alias and a Hide button">
  </picture>
</p>

Type a sum, such as `18*24` or `(3+4)/2`, and press <kbd>Return</kbd> to copy the answer. Cue knows `+`, `-`, `*`, `/`, `^`, `%` and brackets, and `200+10%` is 220, as on a calculator.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/sum-dark.png">
    <img src="docs/sum-light.png" width="726" alt="Cue with “18*24” typed and the answer, 432, below it">
  </picture>
</p>

When nothing matches what you typed, <kbd>Return</kbd> searches the web for it in your browser. Nothing is sent until you press it.

## Repos

Repos is in the list like an app. Type `repos` to find it, or give it an alias of your own. Open it for all the Git repositories in a folder you choose, with the last ones you opened first. The first time, it asks for that folder.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/repos-dark.png">
    <img src="docs/repos-light.png" width="726" alt="Repos: the last ones opened, then the others. The selected one can be opened in VS Code, Terminal, GitHub or Finder">
  </picture>
</p>

Type to find a repo, and press <kbd>Return</kbd> to open it in your editor. Press <kbd>→</kbd> first to choose your terminal, its web page or Finder instead, or use the keys:

| Keys | |
| --- | --- |
| <kbd>⌥</kbd> <kbd>Return</kbd> | Open it in your terminal |
| <kbd>⇧</kbd> <kbd>Return</kbd> | Open its page on GitHub, Bitbucket, GitLab or wherever else it is |
| <kbd>⌘</kbd> <kbd>Return</kbd> | Show it in Finder |
| <kbd>Esc</kbd> | Back to your apps |

To open Cue straight in Repos from any app, set a shortcut under Settings › Repos. It needs a folder first, so Cue asks for one if you haven't chosen it yet.

Cue lists only real Git repositories, which have a `.git` inside, and leaves out every other folder. It looks up to three folders deep, and not inside a repository. If you type a repo's name among your apps and nothing else matches, Cue offers to look for it in Repos. Repos can be a favorite, have an alias or be hidden, as any app can.

## Good to know

Pointing at an app selects it too. Cue takes on the color of the selected app's icon, unless you choose another in Appearance. If the app is running, <kbd>⌘</kbd> <kbd>K</kbd> also offers to quit it.

The window is frosted glass, or Liquid Glass on macOS 26, so your desktop shows through. You can make it solid in Appearance. If Reduce transparency is on in System Settings, Cue stays solid.

Cue's own pages are found by typing too: `settings`, `new` for what's new, `your` for your apps, and `quit`.

Cue has no Dock icon. To quit it, type `quit` and choose Quit Cue, which is in the settings too.

## Settings

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/settings-dark.png">
    <img src="docs/settings-light.png" width="726" alt="Cue's settings in a list, each with what it is set to. Appearance is selected">
  </picture>
</p>

Press <kbd>↑</kbd> and <kbd>↓</kbd> to choose a setting, <kbd>←</kbd> and <kbd>→</kbd> to change it, and <kbd>Return</kbd> to do what it says on the right. Typing finds a setting, also by what it can be: `dark` finds Appearance.

- **Shortcut:** press <kbd>Return</kbd> or click it, then press the new keys. To use <kbd>⌘</kbd> <kbd>Space</kbd>, first turn off Spotlight's shortcut in System Settings › Keyboard › Keyboard Shortcuts.
- **Appearance:** how Cue looks, on a page of its own.
  - **Theme:** light, dark, or the same as your Mac.
  - **Color:** from the selected app's icon, one color of your choice, or none. Your color can be your Mac's accent color or one of eight others.
  - **Glow:** the soft light behind the list. Without it, what is selected keeps its color.
  - **Background:** glass, or solid.
- **Open at login:** move Cue to Applications before turning this on.
- **Web search:** Google, DuckDuckGo or Bing, or off if Cue should only find apps.
- **Your apps:** your favorites, aliases and hidden apps.
- **Repos:** the folder your repos are in, a shortcut that opens them, and the editor and terminal they open in. Cue lists the ones it knows on your Mac, such as VS Code, Xcode, Warp, iTerm and Ghostty, and you can choose any other app.
- **Updates:** Cue looks on GitHub once a day. When there is a new version, Cue says so beside the search field. Click that to see what's new, then update or say not now, which hides it until the next version. Nothing is installed unless you say yes.
- **What's new:** what changed in the version you have.

## License

[MIT](LICENSE)
