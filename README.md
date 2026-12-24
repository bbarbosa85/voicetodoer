# VoiceTodoer

A native, **100% local & offline** macOS Menu Bar to-do app with voice dictation, on-device AI task parsing, List & Mini Kanban views, and zero cloud dependencies.

**Website:** [voicetodoer.batora.net](https://voicetodoer.batora.net)

## Download

**[Download VoiceTodoer.dmg (Latest Release)](https://github.com/bbarbosa85/voicetodoer/releases/latest/download/VoiceTodoer.dmg)**

> Open the `.dmg` and drag **VoiceTodoer** into your **Applications** folder.  
> Requires **macOS 26.0+** (Apple Silicon recommended).

## How It Works

* **Global Shortcuts:**
  * `⌥Z` — Open the Menu Bar popover in **Voice Dictation** mode (100% offline).
  * `⌥X` — Open the Menu Bar popover in **Text Capture** mode.
* **List & Mini Kanban (`List | Kanban`):**
  * **List Mode:** **To Do**, **Doing**, **Scheduled** (grouped list + Calendar view), and **Done** (auto-clears after 2 days, configurable).
  * **Kanban Mode:** 3-column board (**To Do**, **Doing**, **Done**) with `Today | All` filter and drag-and-drop.
* **100% Private:** Uses Apple's on-device `Speech` and `FoundationModels` (Apple Intelligence) — no account, no API keys, no internet required.

---

*Want to build from source or contribute? See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).*

## Release & Versioning Rules

- **Never** create or publish a Git tag or GitHub Release without explicit user permission.
- Never overwrite or reuse an existing Git tag/release.
- Always increment the version (`CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, plus `docs/index.html` and `docs/download.html`) before generating a new release.
- Always update the website (`docs/index.html`, `docs/download.html`, and `docs/docs.html` if needed) with the new version number and release/download links whenever a new release is published.
- Build the versioned DMG (`./scripts/build_dmg.sh` → `dist/VoiceTodoer-v<version>.dmg`) and publish it under a new `v<version>` GitHub Release.
