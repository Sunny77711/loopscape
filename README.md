# Loopscape

A small native macOS app built with SwiftUI and AppKit. Drop in an animated GIF to loop it behind your desktop icons, across connected displays.

## Run

Requires macOS 13 or later and Xcode command line tools with Swift 5.9 or later.

```sh
./scripts/build-app.sh
open "build/Loopscape.app"
```

You can also open `Package.swift` in Xcode and run the executable target.

## First version

- Choose or drop an animated GIF; importing starts playback.
- Show the original GIF filename, including after reopening the app; hover to see long filenames.
- Preview the animation and switch between Fill and Fit.
- See Ready, Playing, Paused, or Sleeping status in the window and menu bar.
- Choose a GIF with ⌘O, adjust Fill/Fit, pause/resume, or remove the imported GIF from the main window.
- Pause, resume, choose, or remove the wallpaper from the menu bar.
- Pause restores your normal wallpaper. Quit closes every wallpaper window.
- Playback suspends when the system or displays sleep and resumes on wake.
- Display changes rebuild the wallpaper windows automatically.
- The imported GIF and scaling preference are remembered. Reopening the app starts paused; press Set Wallpaper to resume.

GIFs are copied into `~/Library/Application Support/Loopscape`, so moving the original doesn't break playback. Copies use unique internal filenames to avoid collisions; the original name is saved separately for display. GIFs imported before filename support need to be imported again to show their original names. No network services or third-party dependencies are used.

## Limits and manual checks

Large GIFs can use substantial memory and CPU, especially across multiple monitors. Start with a small, screen-sized GIF. This version does not include video playback, launch at login, per-monitor selection, or a dedicated screen-lock observer.

Before a release, check on a Mac: import and drag/drop a GIF; reject a static image; compare Fill and Fit; confirm desktop icons remain clickable; pause/resume; sleep/wake; connect/disconnect a monitor; switch Spaces; quit and reopen. Full-screen apps and desktop window layering can behave differently across macOS releases and need hands-on verification.

## Development

```sh
swift build
```

The packaging script creates an ad-hoc signed local app in `build/`. Distribution to other Macs requires proper signing and notarization.
