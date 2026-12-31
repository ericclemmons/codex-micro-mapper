# Codex Micro Mapper

A small native macOS menu-bar app that maps vendor-specific Codex Micro button
events to ordinary keyboard shortcuts without taking exclusive control of the
device. It is written in [Blood](https://github.com/anomalyco/blood), on AppKit and
IOKit directly.

The lower four agent keys and the six keys below them are keyboard shortcuts you can
change. Out of the box they are set up for T3 Code. The top two agent keys, the dial and
the joystick are fixed.

## T3 Code

| Control | Does |
|---|---|
| Top 2 agent keys | The first two working threads |
| Lower 4 agent keys | Press `⌘1` through `⌘4`: the first four chats in the sidebar |
| Row of four, key 1 | Toggle the browser side panel (`⌘⇧J`) |
| Key 2 | Toggle the terminal drawer (`⌘J`) |
| Key 3 | Settle the thread (`⌘⇧S`) |
| Key 4 | New thread (`⌘N`) |
| Mic (hold) | Holds Option, for Hex dictation. Turn on Hex's YOLO mode to send on release |
| Codex | Return, in any app |
| Dial | Turn right: next thread that needs you, failed, finished or is working. Turn left: back through those jumps. Press: command palette |
| Joystick | Up and down: scroll. Left and right: back and forward (`⌘[`, `⌘]`) |

Lights: orange needs you, red failed, green finished and unread, blue working,
dim white idle. If another app is in front, the T3 Code shortcuts bring T3 Code
forward instead of typing into that app.

Thread state is polled read-only from `~/.t3/userdata/statev2.sqlite`. That
schema is private to T3 Code and can change in any update. Only threads on this
Mac are listed. `make t3-keys` prints what each agent key shows. The lower four
only press `⌘1` through `⌘4`, so T3 Code decides what opens. Their lights and
titles are read from the database and can differ if you drag or group chats in
the sidebar, have drafts, turn off its Working section or filter it to a project.

Quit the ChatGPT app while using this. It drives the same lights and keys.

## Mapper

- Shows Codex Micro connection and permission status.
- Captures shortcuts without triggering global-hotkey apps while recording.
- Saves a mapping only after confirmation from the physical Micro button.
- Lets you remap the lower four agent keys and all six keys across the bottom two rows.
- Can register itself to launch at login.

## Build and run

It needs macOS 15 and Blood 0.0.26, which `Scripts/install-blood.sh` installs.

```sh
Scripts/install-blood.sh
pnpm install
make app
make test
open ".build/Codex Micro Mapper.app"
```

Quit the installed app first: both would drive the same Micro. A local build is ad-hoc
signed, so macOS asks for the permissions again. Don't copy it over the one from Homebrew.

`blood/micro` decides what happens and touches nothing; `blood/app` listens to macOS
and does it. What it must do is written in `domain/micro`: words, rules and scenes. They
are checked on the app's own binary (`--play`), not on a copy.

```sh
pnpm scenes     # every scene, on the built app
pnpm orders     # random orders of everything that can happen, held to the rules
pnpm mistakes   # planted mistakes in the Blood code: each must be noticed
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

## Change a shortcut

1. Click one of the lower four agent keys, or any key in the bottom two rows of the
   device visualization.
2. If prompted, press that physical Micro key so Mapper can identify it.
3. Press the keyboard shortcut to record it.
4. Press the same physical Micro key to save.

To remove a shortcut, click its key in the visualization and choose **Clear
mapping**. The Codex key then jumps to the next waiting thread; other keys do nothing.

The new shortcut goes to whatever app is in front. An agent key with another shortcut
shows no chat and stays dark. To undo a change, record the key's own shortcut again.

## Releases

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
