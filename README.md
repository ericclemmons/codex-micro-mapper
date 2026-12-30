# Codex Micro Mapper

A small native macOS menu-bar app that maps vendor-specific Codex Micro button
events to ordinary keyboard shortcuts without taking exclusive control of the
device.

## T3 Code

| Control | Does |
|---|---|
| Top 2 agent keys | Your top two pinned threads, in sidebar order |
| Lower 4 agent keys | Your most recently opened threads |
| Row of four, key 1 | Toggle the browser side panel (`⌘⇧J`) |
| Key 2 | Toggle the terminal drawer (`⌘J`) |
| Key 3 | Settle the thread (`⌘⇧S`) |
| Key 4 | New thread (`⌘N`) |
| Mic (hold) | Holds Option, for Hex dictation. Turn on Hex's YOLO mode to send on release |
| Codex | Next thread that needs you, failed, finished or is working. Repeat to rotate |
| Dial | Turn right: same as Codex. Turn left: back through those jumps. Press: command palette |
| Joystick | Up and down: scroll. Left and right: back and forward (`⌘[`, `⌘]`) |

Lights: orange needs you, red failed, green finished and unread, blue working,
dim white idle. If another app is in front, the T3 Code shortcuts bring T3 Code
forward instead of typing into that app.

Thread state is polled read-only from `~/.t3/userdata/statev2.sqlite`. That
schema is private to T3 Code and can change in any update. Only threads on this
Mac are listed, and worker threads spawned by agents are skipped until you open
them. `make t3-keys` prints what each agent key would open.

Quit the ChatGPT app while using this. It drives the same lights and keys.

## Mapper

- Shows Codex Micro connection and permission status.
- Captures shortcuts without triggering global-hotkey apps while recording.
- Saves a mapping only after confirmation from the physical Micro button.
- Lets you remap all six keys across the bottom two rows.
- Can register itself to launch at login.

## Build and run

The installed Command Line Tools currently contain a Swift 6.3.3 compiler and
a mismatched macOS 26.5 SDK. The Makefile deliberately uses the compatible
macOS 15.4 SDK.

```sh
make test
make app
make install
open "$HOME/Applications/Codex Micro Mapper.app"
```

## The Blood version

`blood/` is the same app in [Blood](https://github.com/anomalyco/blood), on AppKit
and IOKit directly. It has its own name and bundle id, so it installs nothing
over the Swift app. Run one at a time: both would drive the same Micro.

```sh
blood/build.sh run     # build and start "Codex Micro Mapper Blood"
blood/build.sh test    # check, tests, build
".build/Codex Micro Mapper Blood.app/Contents/MacOS/mapper" --t3-keys
```

It needs Blood 0.0.26. `blood/micro` decides what happens and touches nothing;
`blood/app` listens to macOS and does it. A local build is ad-hoc signed, so macOS
asks for the permissions again after a rebuild. Set `CODESIGN_IDENTITY` to avoid that.

What it must do is written in `domain/micro`: words, rules and scenes. The scenes
play on the app's own binary (`mapper --play`), not on a copy.

```sh
pnpm install
pnpm scenes     # every scene, on the built app
pnpm orders     # random orders of everything that can happen, held to the rules
pnpm mistakes   # 19 planted mistakes in the Blood code: each must be noticed
pnpm prove      # the rules, proved on a small model of the app
```

## Homebrew

After the first signed release is published:

```sh
brew install --cask ericclemmons/tap/codex-micro-mapper
```

The app needs:

1. **Input Monitoring** to read Codex Micro reports.
2. **Accessibility** to emit configured keyboard shortcuts.

Use the buttons in the app to open the corresponding System Settings pages.
You can also right-click the menu-bar icon for permission links, launch-at-login,
and Quit.

## Map a bottom key

1. Click any key in the bottom two rows of the device visualization.
2. If prompted, press that physical Micro key so Mapper can identify it.
3. Press the keyboard shortcut to record it.
4. Press the same physical Micro key to save.

To remove a shortcut, click its key in the visualization and choose **Clear
mapping**. The Codex key then goes back to jumping to the next thread; other keys do nothing.

## Development

```sh
make clean
make test
make app
```

The app is ad-hoc signed for local use. Rebuilding at the same installed path
may require macOS to confirm permissions again.

Tagged GitHub releases are Developer-ID signed and notarized. The release
workflow publishes `Codex-Micro-Mapper.zip` and updates
`ericclemmons/homebrew-tap` automatically.

Before merging the initial release workflow, configure these Actions secrets:

- `CERTIFICATE_P12`
- `CERTIFICATE_PASSWORD`
- `NOTARY_KEY_ID`
- `NOTARY_ISSUER_ID`
- `NOTARY_KEY_P8`
- `TAP_TOKEN`

They match the secrets used by `ericclemmons/aside`; GitHub does not expose
existing secret values for copying between repositories.

The app icon uses the [Codex Micro](https://worklouder.cc/codex-micro) product
image from Work Louder.
