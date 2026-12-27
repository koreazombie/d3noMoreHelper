<div align="center">

<img src="docs/icon.png" width="112" alt="">

# D3 NoMoreHelper

### [⬇ Download](https://github.com/koreazombie/d3noMoreHelper/releases/latest/download/D3NoMoreHelper.zip)

**A key repeater for Diablo III on Apple silicon Macs**

[한국어](README.md)

<img src="docs/screenshot-en.jpg" width="640" alt="D3 NoMoreHelper window: six skill keycaps, repeat while held, pause keys, chat and town portal pause, and click guard">

</div>

> [!WARNING]
> Automating input may violate Blizzard's terms, and **your account could be penalized.** Whether you use this app, and what follows, is your responsibility. It has no detection-evasion features and never will.

## About

D3 NoMoreHelper repeats the skill keys and mouse clicks you choose at fixed intervals. It aims to match the features of [D3Helper 2.0](https://d3helper.co.kr) for Windows, with an interface and code written from scratch for the Mac in Swift and SwiftUI.

This is an early version. It has not been tested thoroughly in the game itself, so please open an issue if something goes wrong.

## Features

| Feature | What it does |
|---|---|
| **Start/Stop key** | One key starts the helper; pressing it again stops it. |
| **6 skills × 4 setups** | Give each skill a key and an interval in milliseconds, and switch setups per class. Mouse buttons work too. |
| **Repeat while held** | Repeats left click, right click or up to three other keys while you hold a key. Works even while stopped. |
| **Pause keys** | While one is held, the skills you marked as pausable stop. Up to three. |
| **Pause in chat** | Opening the chat with `Return` stops every repeat; closing it with `Return` or `Esc` resumes them. Can be turned off. |
| **Pause for town portal** | While repeating, the portal key (`T` by default) stops every repeat until you press the start key again, so nothing cancels the portal or fires in town. It can also resume by itself after a set time. Only the key is seen, so reaching town through a map waypoint does not pause. |
| **Click guard** | Blocks automatic clicks over the skill bar, minimap and other game interface. Follows the size of the game window. |
| **Settings files** | Settings save automatically, and can be exported and loaded as `.d3nmh` files. |

It also takes care of a few details:

- **It only acts while the game is in front.** Switch to another app and it stops at once; come back and it continues.
- **It never clicks outside the game window.**
- **Your input language doesn't matter.** Keys are recognized by position, not by letter.
- **It points out conflicts** when one key is used for two features.
- **It doesn't use the network.** Your keystrokes are never recorded or sent anywhere.

## Requirements

- An Apple silicon Mac (Intel Macs are not supported)
- macOS 14 or later
- Diablo III for Mac

Diablo IV and Diablo II: Resurrected have no Mac version and are not supported.

## Install

1. Download [D3NoMoreHelper.zip](https://github.com/koreazombie/d3noMoreHelper/releases/latest/download/D3NoMoreHelper.zip) and unzip it.
2. Move `D3NoMoreHelper.app` to your Applications folder and open it.
3. If macOS blocks it, close the message and go to **System Settings → Privacy & Security**. Near the bottom, click **Open Anyway** next to D3NoMoreHelper. You only need to do this once.

macOS blocks the app because it is not notarized, which requires a paid Apple developer account. If you would rather not run it that way, build it yourself as described below. Every version and its changes are listed under [Releases](https://github.com/koreazombie/d3noMoreHelper/releases/latest).

### Build it yourself

The command line tools (Swift 6 or later) are enough; Xcode is not required.

```bash
xcode-select --install
```

```bash
git clone https://github.com/koreazombie/d3noMoreHelper.git
```

```bash
cd d3noMoreHelper && scripts/build-app.sh
```

Move `build/D3NoMoreHelper.app` to your Applications folder and open it.

### Accessibility access

The app needs permission to detect keys and send them to the game. Click **Open Settings** in the app, then turn on D3 NoMoreHelper under **System Settings → Privacy & Security → Accessibility**. You don't need to relaunch it.

If the app stops working after an update or a rebuild even though access is on, clear the old permission and start again from **Open Settings**. Turning the switch off and on does not help. The app uses an ad-hoc signature, so macOS treats each build as a different app.

```bash
tccutil reset Accessibility io.github.koreazombie.d3nomorehelper
```

## How to use

1. Click the **Start/Stop key** keycap and press the key you want. `Esc` clears it.
2. The skill keycaps start with the game's default keys (`1` to `4`, left click, right click). Enter an interval below each skill you want to repeat. `1000` is one second and `0` is off. If you changed a key in the game, click its keycap and press the new key. To choose left or right click, right-click the keycap.
3. Go back to the game and press the Start/Stop key.

The shortest interval is 10 ms. Very short intervals can keep other skills from being cast, so start high and work down. For the Start/Stop key, prefer a function key or a mouse button, which you never use while typing in chat.

### If Cmd+Tab does nothing

If `⌘ Tab` cannot leave full screen, the game may be blocking system shortcuts. In the game, press `Esc`, go to **Options → Mac Users** and turn off **Disable OS Keyboard Shortcuts**.

## Known limits

- The app only guesses from `Return` and `Esc` whether the chat is open. Confirming a dialog with `Return`, or opening or closing the chat with the mouse, can throw it off. If the repeats stay paused, press `Return` once more. If your Start/Stop key is a mouse button or a function key, pressing it also resumes them.
- The click guard areas are approximations based on a 1080p picture and may differ slightly from the real interface.
- D3Helper's `.d3helper` files cannot be loaded.

## Development

```bash
swift test
```

If you see `plugin for module 'TestingMacros' not found`, point Swift to the plugin.

```bash
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

- `Sources/HelperCore`: settings, repeat rules, timers and click guard. Testable without an interface.
- `Sources/D3NoMoreHelper`: key detection and delivery, and the SwiftUI interface.

## Credits

This started as an attempt to modernize [sunghyuk/D3-Skill-Assistant](https://github.com/sunghyuk/D3-Skill-Assistant). It contains none of the original code or images. The feature set follows [D3Helper](https://d3helper.co.kr).

This project is not affiliated with either of them. Diablo and Blizzard Entertainment are trademarks of Blizzard Entertainment, Inc., and this project is not associated with Blizzard.

## License

[Apache License 2.0](LICENSE)
