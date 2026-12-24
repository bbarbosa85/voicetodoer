# VoiceTodoer — Agent & Development Rules

## Release & Versioning Rules
- **Never** create or publish a Git tag or GitHub Release without explicit user permission.
- Never overwrite or reuse an existing Git tag or GitHub Release.
- Always increment the version (`CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, plus `docs/index.html` and `docs/download.html`) before generating a new release.
- Always update the website (`docs/index.html`, `docs/download.html`, and `docs/docs.html` if needed) with the new version number and release/download links whenever a new release is published.
- Build the versioned DMG (`./scripts/build_dmg.sh` → `dist/VoiceTodoer-v<version>.dmg`) and publish it under a new `v<version>` GitHub Release.

## Build & Code Rules
- Run `swift test` before committing or releasing Swift changes.
- Keep TCC permission callbacks (`AVCaptureDevice.requestAccess`, `SFSpeechRecognizer.requestAuthorization`) in a `nonisolated` context so Swift 6 does not assert `@MainActor` isolation on background TCC queues.
