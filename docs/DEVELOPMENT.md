# Development & Building from Source

## Requirements

- **macOS 26.0+** (Apple Silicon recommended)
- **Xcode 26+ / Swift 6**
- For offline voice dictation: enable **Dictation** and download your language in **System Settings → Keyboard → Dictation → Languages**.
- For automatic multi-task splitting: enable **Apple Intelligence** in **System Settings**.

## Build & Run Locally

```bash
# Build the .app bundle and launch it
./scripts/build_app.sh
```

## Create Release `.dmg`

```bash
./scripts/build_dmg.sh
```

The installer will be generated at `dist/VoiceTodoer.dmg`.
