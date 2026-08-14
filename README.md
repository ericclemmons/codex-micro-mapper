# Codex Micro Mapper

A small native macOS menu-bar app that maps vendor-specific Codex Micro button
events to ordinary keyboard shortcuts without taking exclusive control of the
device.

## Current scope

- Shows Codex Micro connection and permission status.
- Uses an interactive device face instead of exposing internal HID identifiers.
- Captures shortcuts without triggering global-hotkey apps while recording.
- Recognizes Raycast's synthetic Hyper Key and displays it as `✦`.
- Saves a mapping only after confirmation from the physical Micro button.
- Clears a mapping back to pass-through.
- Ships with the discovered Mic mapping: `ACT10` to `Hyper + Space`.
- Lets you learn and map the bottom-right Codex key.
- Treats the six illuminated agent keys as Codex-managed.
- Can register itself to launch at login.

Pass-through means Mapper does nothing; Codex still receives the original HID
event. Before assigning a shortcut, set that key's native action to
**Unassigned** in Codex to avoid both actions firing.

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

## Map the microphone or Codex key

1. Click the microphone or bottom-right Codex key on the device visualization.
2. If prompted, press that physical Micro key so Mapper can identify it.
3. Press the keyboard shortcut to record it.
4. Press the same physical Micro key to save.

To remove a shortcut, click its key in the visualization and choose **Clear
mapping**. The key then passes through without Mapper emitting a shortcut.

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
