<div align="center">

# 🧹 DevBroom

**Free up disk space eaten by developer junk, right from your menu bar.**

[![Latest release](https://img.shields.io/github/v/release/sadicelik/DevBroom?label=release)](https://github.com/sadicelik/DevBroom/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/sadicelik/DevBroom/total)](https://github.com/sadicelik/DevBroom/releases)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)
![Apple silicon and Intel](https://img.shields.io/badge/Apple%20silicon%20%7C%20Intel-universal-lightgrey)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

<img src="docs/assets/popover.png" alt="DevBroom popover with storage bar and four groups" width="420">

</div>

DevBroom finds the space that Xcode, simulators, `node_modules`, build folders, package caches and AI model downloads quietly take over, shows you exactly how much each one uses, and lets you pick what to clear. It lives next to your free space in the menu bar, has no Dock icon, and **never removes anything until you press Clean and confirm**.

Built for small-disk Macs (it started on a 256 GB MacBook Air) where clearing caches by hand had become a weekly chore.

## Contents

- [Screenshots](#screenshots)
- [What it cleans](#what-it-cleans)
- [How it works](#how-it-works)
- [Safety rules](#safety-rules)
- [Install](#install)
- [First launch](#first-launch)
- [Settings](#settings)
- [FAQ](#faq)
- [Uninstall](#uninstall)
- [Build from source](#build-from-source)
- [Contributing](#contributing)
- [License](#license)

## Screenshots

<table>
<tr>
<td width="50%" valign="top">
<b>Scan results</b><br>
<img src="docs/assets/popover.png" alt="Popover with four groups" width="360"><br>
How much is ready to clean, what fills the disk, and where free space will end up (the thin line on the bar). Right-click an item to reveal it in Finder.
</td>
<td width="50%" valign="top">
<b>Clean summary</b><br>
<img src="docs/assets/clean-summary.png" alt="Clean summary before confirming" width="360"><br>
Everything that will happen, before anything happens.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<b>After cleaning</b><br>
<img src="docs/assets/clean-done.png" alt="Result with Delete from Trash now" width="360"><br>
A short broom sweep, then get the space back straight away: delete only what DevBroom just moved from the Trash.
</td>
<td width="50%" valign="top" rowspan="2">
<b>Settings</b><br>
<img src="docs/assets/settings.png" alt="Settings window" width="360"><br>
Recently-used window, low-space alert, project folders.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<b>First run</b><br>
<img src="docs/assets/guide.png" alt="First-run guide" width="360"><br>
Three short cards explain the basics. Bring them back any time from Settings.
</td>
</tr>
</table>

## What it cleans

The panel has four groups: **Xcode & Simulators**, **Caches**, **Projects** and **Large downloads**. Open a group to see its categories and items. Each item is one of two kinds:

- **Rebuilds:** your tools recreate it on their own. Ticked by default only if you haven't used it in the last 14 days.
- **Re-download:** must be downloaded again later. Marked "re-download" and **never** ticked by default.

### Xcode & Simulators

| Category | Kind | How it's removed |
|---|---|---|
| Xcode DerivedData | Rebuilds | Trash |
| Xcode previews and caches (SwiftUI preview simulators, documentation cache, simulator caches) | Rebuilds | Trash |
| iOS DeviceSupport | Re-download | Trash |
| Simulator devices | Re-download | `xcrun simctl delete`, permanent |
| Simulator runtimes | Re-download | `xcrun simctl runtime delete`, permanent |

### Caches

| Category | Kind | How it's removed |
|---|---|---|
| Package caches: npm, Yarn, pnpm, pip, uv, Homebrew, CocoaPods, Gradle, Gradle wrapper, Cargo, Go modules, Bun | Rebuilds | Trash |
| Package caches: Maven, Dart/Flutter, swifterpm | Re-download | Trash |
| App caches: `~/Library/Caches`, and the cache folders that apps such as VS Code and Discord keep in `~/Library/Application Support` | Rebuilds | Trash |
| Old VS Code and Cursor extension versions | Rebuilds | Trash |
| Old Claude Code and Codex versions (never the current one or one that is running) | Re-download | Trash |

### Projects

| Category | Kind | How it's removed |
|---|---|---|
| `node_modules` | Rebuilds | Trash |
| Project builds: HarmonyOS `build`, `oh_modules`, `.hvigor` · Android/Gradle `build`, `.gradle` · Flutter `build` · Xcode `build` · SwiftPM `.build` · Rust `target` · Python `.venv` · Next.js `.next`, Turborepo `.turbo`, Parcel `.parcel-cache` | Rebuilds | Trash |

### Large downloads

| Category | Kind | How it's removed |
|---|---|---|
| AI model downloads: Hugging Face models and datasets, LM Studio models (one item per model), Ollama models (one item for all of them) | Re-download | Trash |
| Android emulators (`~/.android/avd`) and SDK system images | Re-download | Trash |
| Docker images, build cache and stopped containers | Re-download | `docker system prune -a -f`, permanent (volumes are never touched) |
| Wallpaper downloads | Re-download | Trash (only the downloaded videos) |

Anything moved to the Trash can be put back until you empty the Trash. The few permanent removals go through the vendor's own tool and need a second confirmation.

## How it works

1. **Click the menu bar icon.** The last results appear at once, then each group refreshes as the new scan finishes. A small spinner marks the groups still scanning. The very first time, three short welcome cards explain the basics.
2. **Pick what to clear.** Old, rebuildable items are already ticked. Open a group to tick or untick categories and single items. Ticking a whole group selects only what rebuilds itself; re-downloads are ticked by category or one by one.
3. **Press Clean.** A summary lists what moves to the Trash and what gets deleted permanently, with sizes.
4. **Confirm.** DevBroom works through the list, skips anything that fails, and tells you what it moved.
5. **Get the space back.** Press **Delete from Trash now** to permanently delete only what DevBroom just moved (it asks once more). Anything else in your Trash is left alone. Or keep it in the Trash and decide later.

Handy extras:

- **Menu bar broom:** shows your free space and turns orange when it drops below your low-space limit.
- **What fills the disk:** the line under the bar shows used, total and free space. Click it to see how much is taken by applications, your files, macOS and the rest. This is only for information: DevBroom never cleans those. It is measured at most once an hour, or when you press Rescan.
- **Item counts, sorting and search:** each category shows how many items it holds. Open it to sort by size, least recently used or name, and to search when it has more than 10 items.
- **Hide from DevBroom:** right-click an item you always want to keep. It is never offered again until you unhide it in Settings.
- **Keyboard:** ⌘R rescans, ⌘⏎ opens the Clean summary (nothing is removed before you confirm), ⌘, opens Settings, Esc closes.
- **Works with several screens:** Settings opens in front, on the screen your mouse is on.

Closing the panel stops the scan straight away. Categories that didn't finish keep their old numbers and say "not updated".

## Safety rules

1. **Never touches active work.** Anything used in the last 14 days (you can change this) starts unticked and is tagged "recently used". Ticks you change by hand last until the panel closes. Just before cleaning, items from an unfinished scan are checked again.
2. **No background scanning.** It scans only while the panel is open. While closed, the only work is a cheap free-space check every minute.
3. **No waiting.** Opening the panel shows the last results at once.
4. **Nothing removed without you.** Nothing is removed until you press Clean and confirm the summary.
5. **Build folders need a project marker.** A build folder is listed only when its project file is present: next to it (for example `build.gradle` or `settings.gradle`, `pubspec.yaml`, `Cargo.toml`, `Package.swift`, `package.json`, `hvigorfile.ts`, an `.xcodeproj`), or inside it for `.venv`. Gradle's own `~/.gradle` cache is never treated as a project build. It is skipped when git tracks any file inside it. "Recently used" is measured over the whole project, so an edit in another module protects the build folder.
6. **Re-downloads are never ticked.** AI models, Android emulators, simulators and other re-download items always start unticked, are marked "re-download", and are never selected by ticking a whole group. A running Android emulator is also tagged "in use".
7. **Only old extension versions are offered.** DevBroom lists an editor extension only when a newer version of the same extension sits next to it, and never one listed in the editor's `extensions.json`. If that file is missing, nothing is offered.
8. **One gatekeeper.** Every removal passes a single safety check that refuses anything outside the known locations, anything inside an app bundle, and symbolic links.

## Install

1. Download **`DevBroom.zip`** from the [latest release](https://github.com/sadicelik/DevBroom/releases/latest) and unzip it.
2. Move **`DevBroom.app`** to `/Applications` and open it.

Requirements:

- macOS 14 Sonoma or later, on Apple silicon or Intel.
- Optional: Xcode (for the simulator categories) and Docker Desktop (for the Docker category). Categories for tools you don't have are simply hidden, greyed out or empty.

## First launch

DevBroom is open source and ad-hoc signed, but not notarized by Apple, so macOS blocks the first launch:

1. Open **System Settings → Privacy & Security**.
2. Scroll to the message about DevBroom and click **Open Anyway**. You only do this once.

Prefer Terminal? This does the same:

```sh
xattr -dr com.apple.quarantine /Applications/DevBroom.app
```

You may then see two more prompts:

- **Notifications:** used only for the low disk space alert.
- **Access to Desktop, Documents or Downloads:** the project search and the disk sizes start in your home folder. Saying no just skips that folder. You can narrow both in Settings. Photo libraries are never opened, so they count as Other.

## Settings

Open the panel and click **Settings** (or press ⌘,).

| Setting | Default | What it does |
|---|---|---|
| Recently used | 14 days | Items used more recently start unticked. |
| Notify below | 15 GB free | Sends one alert when free space drops below this. |
| Project scan roots | Your home folder | Where DevBroom looks for `node_modules`, build folders and model downloads. Hidden folders and `~/Library` are always skipped. |
| Hidden items | None | Items you hid from the panel. Unhide brings them back at the next scan. |
| Show guide again | | Shows the three welcome cards again in the panel. |
| Launch at login | Off | Starts DevBroom when you log in. |

## FAQ

**I cleaned, but my free space didn't change.**
Items moved to the Trash still take space until you empty the Trash. After a clean, press **Delete from Trash now** to delete just those items. Docker can also take a few minutes to hand space back after a prune.

**Why are some items unticked?**
They were used recently, they need a re-download, or their app is running. You can still tick them yourself.

**Is it safe to delete simulator runtimes?**
Yes, Xcode downloads them again when you need them, but they are large (often 8 GB or more), so they are never ticked for you.

**Does DevBroom need admin rights or Full Disk Access?**
No. It only removes files in your own user folders and never asks for an admin password.

**Does it send any data anywhere?**
No. DevBroom has no network code. Everything happens on your Mac.

## Uninstall

1. Click the menu bar icon and choose **Quit**.
2. Delete `DevBroom.app` from `/Applications`.
3. Optional: remove its saved scan and settings:

```sh
rm -rf ~/Library/Application\ Support/DevBroom
defaults delete io.github.sadicelik.DevBroom
```

If you turned on Launch at login, turn it off first in Settings (or remove it in **System Settings → General → Login Items**).

## Build from source

You need Xcode 16 or later (Swift 6).

```sh
git clone https://github.com/sadicelik/DevBroom.git
cd DevBroom
swift test                    # run the tests
scripts/build-release.sh      # build dist/DevBroom.app and dist/DevBroom.zip
```

The release script runs the tests, builds a universal binary, signs it ad hoc, and opens the menu bar panel for a few seconds to check it. It makes no zip if anything fails. Don't click elsewhere while the panel is open: that closes it and fails the check.

The README screenshots are drawn by the app itself from example data (no screen capture, no real files):

```sh
dist/DevBroom.app/Contents/MacOS/DevBroom --render-screenshots "$PWD/docs/assets" -AppleLocale en_US -AppleLanguages '(en)'
```

## Contributing

Issues and pull requests are welcome. If you'd like DevBroom to clean something new, open an issue with the folder path, the tool that creates it, and how that tool rebuilds it. Please run `swift test` before sending a pull request.

## License

[MIT](LICENSE) © 2026 Sadi Celik
