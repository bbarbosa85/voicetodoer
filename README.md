# VoiceTodoer

A native, **100% local & offline** macOS Menu Bar to-do app with voice dictation, on-device AI task parsing, List & Mini Kanban views, and zero cloud dependencies.

## Features

- **100% Local & Private:** Uses Apple's on-device `Speech` framework (`requiresOnDeviceRecognition`) and `FoundationModels` (Apple Intelligence) — no account, no API keys, no data leaves your Mac.
- **Global Shortcuts:**
  - `⌥Z` — Open the Menu Bar popover directly in **Voice Dictation** mode (60s timer + progress bar, pause-safe transcript, `Esc` to stop recording).
  - `⌥X` — Open the Menu Bar popover directly in **Text Capture** mode with auto-focus.
- **Two-Step Capture & Review:** Type or dictate naturally, then review/edit each parsed task before confirming.
- **List & Mini Kanban (`List | Kanban`):**
  - **List Mode:** Sidebar with **To Do**, **Doing**, **Scheduled** (grouped by Today, Tomorrow, full date + Calendar view), and **Done** (auto-clears after 2 days, configurable).
  - **Kanban Mode:** 3-column board (**To Do**, **Doing**, **Done**) with `Today | All` filter and drag-and-drop between columns.
  - **Drag-to-Reorder:** Reorder tasks in both List and Kanban with a directional insertion indicator and smooth animations.
  - **Right-Click Context Menu:** Move status, schedule date (`Today`, `Tomorrow`, `Next Week`, or custom date picker), edit, or delete.
- **Custom Sound Effects:** Subtle audio feedback for moving tasks (`To Do ↔ Doing`), completing tasks (`Done`), and deleting tasks.

## Requirements

- **macOS 26.0+** (Apple Silicon recommended)
- **Xcode 26+ / Swift 6** (to build from source)
- For offline voice dictation: enable **Dictation** and download your language in **System Settings → Keyboard → Dictation → Languages**.
- For automatic multi-task splitting: enable **Apple Intelligence** in **System Settings**.

## How to Build & Run

```bash
# Build the .app bundle and launch it
./scripts/build_app.sh
```

To generate a distributable `.dmg` in `dist/VoiceTodoer.dmg`:

```bash
./scripts/build_dmg.sh
```

## Download

Check the **Releases** page on GitHub to download the latest `VoiceTodoer.dmg`.
