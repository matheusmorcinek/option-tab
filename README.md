# OptionTab

A small Windows-style window switcher for macOS. Press **Option+Tab** to see every open window, across all apps, with a live preview, and jump straight to the one you want.

It is meant for people coming from Windows who miss Alt+Tab. macOS's built-in Cmd+Tab switches between apps, not windows, and shows no previews, so with several windows of the same app open you can't jump to a specific one. OptionTab brings back the Windows behavior, and does only that one thing, in a few hundred lines of Swift.

## Usage

| Keys | Action |
| --- | --- |
| Option+Tab | Open the switcher / select the next window |
| Option+Shift+Tab | Select the previous window |
| Arrow keys (while holding Option) | Move left, right, up and down in the grid |
| Release Option | Switch to the selected window |
| Return | Switch to the selected window |
| Esc | Cancel |
| Click a preview | Switch to that window |

A quick Option+Tab tap switches to the previous window without showing the panel.

The menu bar icon has **Launch at Login** and **Quit**.

## Requirements

- macOS 14 (Sonoma) or later
- Swift toolchain: Xcode, or just the Command Line Tools (`xcode-select --install`)

## Install

```sh
git clone <repo-url> option-tab
cd option-tab
./build.sh
```

`build.sh` compiles a release build, packages it as `OptionTab.app`, installs it to `~/Applications` and launches it. Run it again any time to rebuild and relaunch.

### Grant permissions

On first launch macOS asks for two permissions. Both are in **System Settings → Privacy & Security**:

1. **Accessibility**: needed to catch Option+Tab and bring windows to the front. The switcher starts working as soon as this is granted.
2. **Screen & System Audio Recording**: needed for the window previews. Without it the switcher shows app icons instead. macOS only applies this permission after a restart, so accept **Quit & Reopen** (or quit from the menu bar and open the app again).

If OptionTab is missing from either list, click **+** and add `~/Applications/OptionTab.app`.

Rebuilding keeps both permissions, because the app is signed with a requirement tied to its bundle id (`dev.local.optiontab`) rather than to the binary hash.

## Limitations

- Only windows on the current desktop (Space) are listed, plus minimized windows and windows of hidden apps. Windows on other Spaces and full-screen apps are not included.
- Browser tabs inside one window are not listed separately. macOS only draws the active tab, so there is nothing to preview for the others. Separate browser windows each get their own entry.
- Minimized windows show the last preview captured while they were visible, or the app icon.

## Troubleshooting

The app logs each switch and any preview capture error:

```sh
/usr/bin/log show --last 10m --predicate 'subsystem == "dev.local.optiontab"' --style compact
```

Use the full `/usr/bin/log` path: zsh has a built-in `log` command that shadows it.

If the previews show only app icons and the log says `screen recording: false`, grant Screen Recording and restart the app.

## Uninstall

```sh
pkill -x OptionTab
rm -rf ~/Applications/OptionTab.app
tccutil reset Accessibility dev.local.optiontab
tccutil reset ScreenCapture dev.local.optiontab
```

If you enabled **Launch at Login**, turn it off from the menu bar before deleting the app.

## How it works

| File | Role |
| --- | --- |
| `HotkeyTap.swift` | Event tap that intercepts Option+Tab and the navigation keys |
| `WindowList.swift` | Lists windows through the Accessibility API, ordered front to back |
| `Thumbnails.swift` | Captures previews with ScreenCaptureKit and caches them |
| `Switcher.swift` | Switch session state and selection |
| `SwitcherPanel.swift` | The floating panel (AppKit panel with SwiftUI content) |
| `WindowFocus.swift` | Unminimizes, raises and activates the chosen window |

It uses one private API, `_AXUIElementGetWindow`, to match Accessibility windows to their window ids. This is widely used by window managers and has been stable for years, but it is the reason OptionTab cannot ship in the Mac App Store.

## License

MIT. See [LICENSE](LICENSE).
