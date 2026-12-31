# Contributing to Loopscape

Use macOS 13 or later with Swift 5.9 or later and Xcode command line tools.
Open `Package.swift` in Xcode, or run:

```sh
swift build
swift test
./scripts/build-app.sh
```

Keep each change focused on one behavior and include a regression test for a
bug fix when it can be exercised without changing the real desktop or login items.
Tests generate their media locally and use temporary library directories.
Do not commit personal wallpapers, build products, or local signing credentials.

For changes to playback, library UI, power handling, or launch at login, run the
relevant manual checks in [README.md](README.md). Include your macOS version and
which checks you completed in the pull request. CI covers compilation, tests,
shell syntax, bundle metadata, and ad-hoc signing; display layering, real battery
notifications, and login approval still require a Mac with those capabilities.

## Restricted build environments

If Swift reports that its module cache is not writable, keep caches in the checkout:

```sh
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache"
swift test --disable-sandbox --cache-path .build/cache
```

Use `--disable-sandbox` only when the host environment already restricts the build.
The packaging and icon scripts configure their own local module caches.

## Packaging from a synced folder

Finder metadata in cloud-managed folders can make ad-hoc signing fail with
“resource fork, Finder information, or similar detritus not allowed.” Build the
bundle in a local temporary directory in that case:

```sh
LOOPSCAPE_BUILD_DIR="$(mktemp -d /tmp/loopscape-app.XXXXXX)" ./scripts/build-app.sh
```

The script prints the resulting app path. Move the app to a stable local
Applications folder before configuring launch at login.

## Library troubleshooting

Quit Loopscape before inspecting or backing up
`~/Library/Application Support/Loopscape`. Copy the entire folder, including
`library.json` and all media files, to preserve the mapping between them.
A malformed index, unsafe filename, duplicate ID, or shared copy filename is
reported instead of silently overwritten. Restore a known-good complete backup
when available; avoid deleting the index as a repair step because it holds the
saved names and library entries. Missing individual files can be removed from
the library UI and imported again from their originals.

When reporting a problem, describe the file container and codec, approximate
resolution and duration, display arrangement, power state, and steps to reproduce.
Do not attach private media or your library manifest unless you intend to share it.
