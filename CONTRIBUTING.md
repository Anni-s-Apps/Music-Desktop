# Contributing to AnRit Music

Thanks for your interest in improving AnRit Music! This guide covers everything
you need to get a change merged. For support questions, please open an issue
instead of a pull request.

## Before you start

- This app is **Windows-only** (Flutter desktop). You need Windows 10/11 (64-bit).
- Read the [LICENSE](LICENSE) — this project is GPL-3.0, and by submitting a
  contribution you agree to license it under GPL-3.0 as well.

## Setup

Prerequisites:

- Flutter **3.47.6** (stable channel) — matches `.metadata` in this repo
- Visual Studio Build Tools with **Desktop development with C++** (MSVC)

```powershell
git clone https://github.com/Anni-s-Apps/Music-Desktop.git
cd Music-Desktop
flutter pub get
flutter run -d windows
```

The Isar generated file (`lib/features/music/services/global_db.g.dart`) is
committed, so you do **not** need `build_runner` for a normal build. Only run
this if you change the Isar schema:

```powershell
dart run build_runner build --delete-conflicting-outputs
```

## Making changes

1. Fork the repository and clone your fork.
2. Create a branch from `main`:
   - Features: `feat/your-feature`
   - Fixes: `fix/short-description`
   - Docs/chores: `docs/...`, `chore/...`
3. Make your change in small, focused commits. Use clear commit messages
   (e.g. `feat(player): add sleep timer presets`, `fix(library): stop duplicate songs on refresh`).
4. Run the checks before opening a PR:

   ```powershell
   dart format .
   flutter analyze
   flutter test
   ```

   Note: the codebase currently has some pre-existing info/warning-level lints.
   Please don't introduce new ones, and fixing existing ones in a separate PR is welcome.

5. Open a Pull Request against `main` and fill in the PR template:
   what changed, why, and how you tested it (screenshots/GIF for UI changes).

## Code style

- Follow the existing style in `lib/` and the rules in `analysis_options.yaml`
  (`flutter_lints`).
- Run `dart format .` — formatted code keeps reviews fast.
- Keep changes focused: one feature/fix per PR. Avoid unrelated refactors and
  don't commit build output (`build/`, `installer_output/` are git-ignored).
- Prefer existing utilities/widgets in `lib/core/` and `lib/features/music/`
  over adding new patterns.

## Project layout

```
lib/
  core/        theme, services, providers, transitions, notifications
  features/
    music/     player, library, search, lyrics, downloads, SimpMusic/YouTube
    music_reels/
    video_player/
  widgets/     shared widgets
  main.dart
third_party/   vendored path dependencies (just_audio_media_kit, youtube_explode_dart)
windows/       Windows runner (C++/CMake)
setup.iss      Inno Setup installer script
```

## Releases

Releases are built by GitHub Actions (`.github/workflows/release.yml`) when a
`vX.Y.Z` tag is pushed. Please don't bump versions or create tags in normal PRs —
maintainers handle releases.

## Reporting bugs & requesting features

- Bug reports: use the **Bug report** issue template — include Windows version,
  app version, steps to reproduce, and logs if available.
- Features: use the **Feature request** template.
- Security issues: **do not** open a public issue — follow [SECURITY.md](SECURITY.md).

Thanks again for contributing! 🎵
