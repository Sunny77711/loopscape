# Loopscape

<img src="Assets/AppIcon/Loopscape-1024.png" width="128" height="128" alt="Loopscape mint infinity icon">

A small native macOS app built with SwiftUI and AppKit. Drop in an animated GIF or local video to loop it behind your desktop icons, across connected displays.

## Run

Requires macOS 13 or later and Xcode command line tools with Swift 5.9 or later.

```sh
./scripts/build-app.sh
open "build/Loopscape.app"
```

You can also open `Package.swift` in Xcode and run the executable target.

## Features

- Choose or drop an animated GIF, MP4, MOV, or M4V; importing starts playback.
- Show the original filename, including after reopening the app; hover to see long filenames.
- Preview the animation and switch between Fill and Fit.
- See Ready, Playing, Paused, Sleeping, or On battery status in the window and menu bar.
- Choose a wallpaper with ⌘O, adjust Fill/Fit, pause/resume, or clear the active wallpaper from the main window.
- Pause, resume, choose, or clear the wallpaper from the menu bar.
- Pause restores your normal wallpaper. Quit closes every wallpaper window.
- Playback suspends when the system or displays sleep and resumes on wake.
- Display changes rebuild the wallpaper windows automatically.
- The selected wallpaper and scaling preference are remembered. Reopening the app starts paused; press Resume to play it again.

Imported media is copied into `~/Library/Application Support/Loopscape`, so moving the original doesn't break playback. Copies use unique internal filenames to avoid collisions; the original name is saved separately for display. GIFs imported before filename support need to be imported again to show their original names. No network services or third-party dependencies are used.

## Wallpaper library

Every import is kept in your local library. Open **Library** beside the status badge to browse static thumbnails, search by filename, and click a wallpaper to play it. Entries are shown newest first. Importing two files with the same name keeps separate copies.

**Clear** restores your normal desktop and keeps the wallpaper in the library. The trash button in the library permanently deletes Loopscape’s copy after confirmation; the original source file stays untouched. Deleting the active wallpaper also clears the desktop. Your previously saved wallpaper is added to the library automatically on first launch.

The library index is stored atomically in `library.json` alongside the copies. A damaged index is reported rather than silently replaced; back up this folder before making manual changes.

## Looping video wallpapers

Choose a local **MP4, MOV, or M4V** file with **Choose Wallpaper…**, ⌘O, or drag/drop. macOS must be able to decode its codec; the container extension alone doesn’t guarantee compatibility. Audio-only, unplayable, protected, and zero-duration videos are rejected before copying. Imports run asynchronously, show progress text, and preserve the previous wallpaper if validation fails.

Videos loop using [AVPlayerLooper](https://developer.apple.com/documentation/avfoundation/avplayerlooper) and are always muted. Fill crops to cover the screen; Fit preserves the whole image with black borders. Manual pause, battery suspension, sleep, Clear, and Quit apply to videos too. Library video thumbnails are static and marked VIDEO, and existing GIF libraries remain compatible. GIFs and videos keep separate unique filenames with their original extensions.

Desktop displays and the preview use independent players, so their loop positions aren’t synchronized. Pausing the preview preserves its frame, while desktop windows are removed; resuming desktop playback starts a new loop. Exact loop appearance depends on how the clip was edited. Prefer short, screen-sized H.264/HEVC clips rather than very high-resolution files.

Manual video checks: import and drop a short MP4/MOV/M4V; watch several loop boundaries; compare Fill/Fit with portrait video; verify audio stays muted; pause/resume; switch saved GIF/video entries; clear; delete; restart; test battery and sleep transitions; confirm no playback remains after Quit. Automated tests create a silent clip locally and check decoding, persistence, player muting and teardown; visible loop boundaries and multi-display behavior still need hands-on verification.

## Launch at login

Open **Loopscape → Settings…** (⌘,) or **Settings…** in the menu bar menu. Turn on **Launch Loopscape at login** to register the app with macOS. It is off until you opt in. If macOS requires approval, follow **Open Login Items in System Settings**; the toggle only shows on once macOS reports the item enabled. Pending requests can be cancelled, and turning the setting off unregisters the app.

Build the app first, quit any running copy, and put `build/Loopscape.app` in a stable location such as `/Applications` or `~/Applications` before enabling this. Use that installed copy consistently; moving or replacing it may require enabling the setting again. Running the command-line executable or an Xcode executable without an app bundle disables the toggle.

Login opens Loopscape with your last wallpaper selected but paused. Press Resume to start playback. The app does not change your login items merely by opening Settings. Status refreshes when you return from System Settings, and registration failures are displayed inline.

This uses Apple's [SMAppService.mainApp](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp), available on macOS 13 and later, with no helper executable or custom LaunchAgent.

Manual verification on an installed app: enable the setting; approve if prompted; check macOS Login Items; quit and log out/in to verify launch; disable and verify it is removed. Also change approval externally and reopen Settings to check status refresh. Actual login, system approval, and signing behavior must be checked on your Mac; automated tests use a mock service and do not register a real login item.

## Pause on battery power

In **Settings → Energy**, turn on **Pause on battery power**. The preference is off by default and saved across launches. While on battery, requested playback shows **On battery**, closes wallpaper windows to restore your normal desktop, and stops the preview animation. Connecting external power resumes requested playback automatically. Importing or selecting a wallpaper on battery respects the same setting.

Manual Pause takes precedence: reconnecting power won’t restart a manually paused wallpaper. Clear stays cleared. Turning the preference off allows requested playback immediately, unless your Mac/displays are sleeping. Sleep continues to take precedence over battery suspension.

Power changes are observed with Apple's [IOPS power-source notifications](https://developer.apple.com/documentation/iokit/1523868-iopsnotificationcreaterunloopsou), without polling. Settings shows the current source. If macOS cannot identify it, playback follows your manual controls rather than assuming battery operation. Desktop Macs on external power continue normally.

Manual check on a MacBook: play a GIF, enable the setting, unplug and verify **On battery** plus a stopped preview and restored desktop; reconnect and verify playback resumes. Repeat after manually pausing, clearing, selecting another GIF, toggling the preference on battery, and sleeping/waking. Restart to verify the preference persists. Automated tests cover the policy; cable changes and actual power notifications still need hardware verification.

## Limits and manual checks

Large GIFs and videos can use substantial memory, CPU, and GPU resources, especially across multiple monitors. Start with a small, screen-sized GIF. This version does not include per-monitor selection, or a dedicated screen-lock observer.

Before a release, check on a Mac: import and drag/drop a GIF; reject a static image; compare Fill and Fit; confirm desktop icons remain clickable; pause/resume; sleep/wake; connect/disconnect a monitor; switch Spaces; quit and reopen; import multiple GIFs; search the library; clear and reselect; cancel/confirm deletion of active and inactive entries. Full-screen apps and desktop window layering can behave differently across macOS releases and need hands-on verification.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md) for regression checks, cache troubleshooting, and library backup guidance.

```sh
swift build
swift test
```

The packaging script creates an ad-hoc signed local app in `build/`. Distribution to other Macs requires proper signing and notarization.

## App icon artwork

The packaged app uses a custom mint infinity ribbon on a rounded dark-teal tile. The PNG preview above and the multi-resolution `.icns` share the same original vector drawing. Transparent margins and a subtle shadow keep the silhouette clear against light and dark desktops.

To regenerate the artwork on macOS:

```sh
./scripts/build-icon.sh
./scripts/build-app.sh
```

`scripts/draw-icon.swift` is the editable source (AppKit/CoreGraphics, no third-party dependencies). The icon script renders each size directly from the drawing, builds the ten standard/Retina slots from 16 to 1024 pixels, and writes `Assets/AppIcon/Loopscape.icns`. Intermediate files stay in `.build/icon-artwork`. The app build copies that committed icon into `Contents/Resources` and declares it in `CFBundleIconFile` before signing, so normal builds don't need to regenerate artwork.

Quit the app and replace your installed copy with the rebuilt bundle to see the icon. Finder and the Dock may retain a cached icon briefly; relaunch the installed copy if needed. Command-line/Xcode executable runs don't use the packaged bundle icon. The menu bar keeps its small monochrome symbol for readability.
