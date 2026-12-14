# AnRit Music (`Music-Desktop`)

A modern, local-first **Windows desktop music player** built by **Anni**
([Anni-s-Apps](https://github.com/Anni-s-Apps)) with Flutter.

Stream and play music, manage your local library and playlists, follow synced
lyrics, and download for offline listening — all in a fast desktop shell with a
custom title bar, adaptive sidebar, and a Dynamic Island style mini-player.

> **Platform:** Windows 10/11 (64-bit) only, for now.

## Highlights

- **Modern Desktop Shell**: Custom title bar, adaptive sidebar, keyboard shortcuts, and Discord Rich Presence integration.
- **Sub-Windows & Visuals**: Dedicated Canvas window and Dynamic Island mini-player experience.
- **Audio Engine**: Built on `just_audio` + `media_kit` for Windows with local library management, playlists, lyrics, and offline downloads.
- **Local-First Storage**: Fast local persistence powered by Isar.

## Features

- **Playback**: Gapless queue with up-next view, shuffle/repeat, sleep timer, volume boost, 8D audio mode, and audio output selection.
- **Discovery**: Explore home with quick picks, charts, top artists, and moods & genres (SimpMusic), plus global search across songs, albums, artists, and playlists.
- **Library**: Local songs, playlists, albums, artists, recently played, favourites, and downloads — stored locally with Isar.
- **Lyrics**: Synced lyrics with offset adjustment, lyrics provider search, floating lyrics, embedded lyrics editing, and lyrics sharing.
- **Extras**: Music reels (vertical video feed), fullscreen music video player, music video downloads, song recognition, and ringtone trimmer.
- **Downloads**: Offline downloads with audio tagging and smart replace for library tracks.

## Download

Get pre-built installers and portable builds from the
[Releases page](https://github.com/Anni-s-Apps/Music-Desktop/releases).

- **Installer** (`AnRit_Music_Setup_vX.Y.Z.exe`) — recommended for most users.
- **Portable** (`AnRit_Music_Portable_vX.Y.Z.zip`) — unzip and run `desktop_music_player.exe`.

## Build from source

### Prerequisites

- Windows 10/11 (64-bit)
- [Flutter](https://docs.flutter.dev/get-started/install/windows) **3.47.6** (stable channel) — matches `.metadata` in this repo
- Visual Studio Build Tools with **Desktop development with C++** (MSVC toolchain, required by Flutter for Windows desktop)

### Steps

```powershell
git clone https://github.com/Anni-s-Apps/Music-Desktop.git
cd Music-Desktop
flutter pub get
flutter run -d windows
```

Release build:

```powershell
flutter build windows --release
# Output: build\windows\x64\runner\Release\
```

Installer (requires [Inno Setup](https://jrsoftware.org/isinfo.php)):

```powershell
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" setup.iss
# Output: installer_output\
```

[Download the latest Windows installer](https://github.com/Anni-s-Apps/Music-Desktop/releases/latest).
Choose the setup EXE to install or the portable ZIP to unpack.

`.github/workflows/release.yml` analyzes, tests and packages the app. A push
or merge to main publishes both files on GitHub Releases after checks pass.
Changes limited to this README and the workflow skip the branch build.
The release uses the pubspec version if newer, otherwise it increments the
latest patch version. A tag such as `v1.2.0` sets an explicit version.
Pull requests and manual branch runs only upload workflow artifacts.

### Windows media controls

Rebuild the Windows runner when updating the native media bridge. During
playback, check the title, artist and cover in Windows or PixelPerch. Try
pause, resume, previous, next and seeking on a track with a known duration.
Stopping playback should clear the session. Playback works independently
of PixelPerch.

### Notes for contributors

- The Isar generated file (`lib/features/music/services/global_db.g.dart`) is committed
  to the repo, so `build_runner` is **not** needed for a normal build. Only regenerate
  it if you change the Isar schema:

  ```powershell
  dart run build_runner build --delete-conflicting-outputs
  ```

- Some dependencies are vendored under `third_party/` (`just_audio_media_kit`,
  `youtube_explode_dart`) as path dependencies — no extra setup needed after
  `flutter pub get`.

## Tech stack

- **App**: Flutter / Dart, Provider for state management
- **Audio/Video**: `just_audio` + `media_kit` (Windows)
- **Storage**: Isar (local-first), `shared_preferences`
- **Providers**: SimpMusic / YouTube streaming, lyrics services
- **Desktop**: `window_manager`, custom title bar and sub-windows

## Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) first —
it covers setup, code style, and the pull request process.

## License

This project is licensed under the **GNU General Public License v3.0** — see
[LICENSE](LICENSE) for the full text, or <https://www.gnu.org/licenses/gpl-3.0.txt>.

- You may use, study, modify, and redistribute this software under GPL-3.0 terms.
- Derivative works must also be licensed under GPL-3.0 (copyleft).
- Contributions submitted to this repository are licensed under GPL-3.0 as well.

Vendored code under `third_party/` keeps its own upstream licenses (see the
`LICENSE` files inside those folders).

## Acknowledgements

Built by **Anni** ([Anni-s-Apps](https://github.com/Anni-s-Apps)). Thanks to the
maintainers of Flutter, `media_kit`, Isar, and the other open-source projects
this app depends on.
