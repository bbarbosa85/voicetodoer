# VoiceTodoer

**Speak your tasks.** Press `⌥Z` anywhere on your Mac to dictate and organize tasks — **100% offline**.

- **Website:** https://voicetodoer.batora.net
- **Download:** https://voicetodoer.batora.net/download.html
- **Documentation & Shortcuts:** https://voicetodoer.batora.net/docs.html

## Why VoiceTodoer?

- **100% Offline & Private:** On-device macOS Speech Recognition and Apple Intelligence parsing. Zero accounts, zero cloud, zero tracking.
- **Three Views in One Menu Bar Popover:** Switch seamlessly between **List**, **3-column Kanban** (*To Do*, *Doing*, *Done*), and **2-column Calendar** (`⌘1`, `⌘2`, `⌘3`).
- **Keyboard-First Navigation:** Open your list with `⌥A`, navigate with `↑`/`↓`, complete with `Space`, edit inline with `Enter`, and move across statuses with `⌥←`/`⌥→`.
- **Smart Local Parsing:** Automatically splits dictated phrases into clean tasks with dates (*Today*, *Tomorrow*, overdue highlights) and inline notes.
- **Built-in Auto-Update:** Checks GitHub Releases and installs updates directly from the app.

## Requirements

- **macOS 26+**
- **Apple silicon**

## Installation

1. Download the latest `.dmg` from [voicetodoer.batora.net/download.html](https://voicetodoer.batora.net/download.html).
2. Open the `.dmg` and drag **VoiceTodoer.app** into your **Applications** folder.
3. On first launch, if macOS asks for confirmation (Gatekeeper), open **System Settings → Privacy & Security** and click **Open Anyway** (or right-click **VoiceTodoer.app** → **Open**).

## Default Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌥Z` | Dictate a new task anywhere |
| `⌥X` | Quick-type a new task anywhere |
| `⌥A` | Open the VoiceTodoer task list |
| `Space` / `Enter` | Complete / edit selected task inline |
| `⌥←` / `⌥→` | Move task between *To Do*, *Doing*, and *Done* |
| `⌘1` / `⌘2` / `⌘3` | Switch between *List*, *Kanban*, and *Calendar* |
| `⌘,` | Open Preferences |

## Development

- Run tests: `swift test`
- Build & run local `.app`: `./scripts/build_app.sh`
- Build versioned `.dmg`: `./scripts/build_dmg.sh`
- Development & release rules: see [AGENTS.md](AGENTS.md)
