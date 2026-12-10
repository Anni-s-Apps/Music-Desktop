# Open-Source Checklist

Status of making this repo public-ready. License is settled; most community
files are done. Remaining items are manual verification on GitHub.

## ✅ License: GNU GPL v3.0

- [x] `LICENSE` replaced with the full official **GNU GPL-3.0** text
      (<https://www.gnu.org/licenses/gpl-3.0.txt>), committed as
      "Change license to GPL-3.0" and pushed to `main`.
- [x] `README.md` License section updated to GPL-3.0 (copyleft: derivatives
      must stay GPL-3.0; contributions are licensed under GPL-3.0).
- [ ] Note: a previous PolyForm Noncommercial commit exists in git history
      before the GPL-3.0 commit — that's fine, GPL-3.0 is the license from
      the GPL commit onward. Don't re-license old releases retroactively
      without thinking about it.

## 🔐 Secrets & cleanup

- [x] Initial scan: no hardcoded API-keys/passwords pattern found in `lib/`
      (regex scan for `api_key/secret/password = "..."` assignments).
- [ ] Manual pass: search for personal paths (`C:\Users\<name>`), emails,
      tokens in code, issues, and commit history before announcing publicly.
      Rotate anything real you find — deleting it later is not enough.
- [x] `installer_output/` added to `.gitignore` and the tracked
      `AnRit_Music_Setup_v1.0.0.exe` removed from git (`git rm --cached`,
      local file kept). `/build/` and `.dart_tool/` were already ignored.
- [ ] Check git history for the removed `.exe` — it remains in old commits
      until history is rewritten; acceptable unless size/policy is a problem.

## 📦 Vendored code (`third_party/`)

- [x] Upstream `LICENSE` files kept in `third_party/just_audio_media_kit/` and
      `third_party/youtube_explode_dart/`.
- [x] README notes vendored code keeps its own upstream licenses.
- [ ] Optional: add a `third_party/README.md` with upstream repo links + versions.

## 🛠️ Build setup (Windows only — for now)

- [x] README "Build from source": Flutter **3.47.6** stable, MSVC C++ tools,
      `flutter pub get`, `flutter run -d windows`, release build + Inno Setup.
- [x] Isar note documented: `global_db.g.dart` is committed; regenerate only
      on schema change (`dart run build_runner build --delete-conflicting-outputs`).
- [ ] Fresh-clone test on a clean machine/folder: clone, `pub get`, build —
      should work with zero local files.
- [ ] Code signing is still open — unsigned installers trigger Windows
      SmartScreen warnings. Decide later (certificates cost money).

## ⚙️ GitHub Actions

- [x] `.github/workflows/ci.yml` — push/PR to `main`: analyze, test, Windows
      release build, artifact upload.
- [x] `.github/workflows/release.yml` — tag `vX.Y.Z` or manual run: portable
      zip + Inno installer + GitHub Release.
- [ ] Verify CI goes green on the first push, and dry-run the release workflow once.
- [ ] `flutter analyze` currently reports ~33 pre-existing info/warning lints,
      so CI uses `--no-fatal-warnings --no-fatal-infos`. Fix gradually, then
      drop those flags to make CI strict.

## 📄 Community files

- [x] `CONTRIBUTING.md` — setup, branch/commit style, checks, project layout.
- [x] `.github/ISSUE_TEMPLATE/bug_report.md` and `feature_request.md`.
- [x] `.github/pull_request_template.md`.
- [x] `CODE_OF_CONDUCT.md` (adapted from Contributor Covenant 2.1).
- [x] `SECURITY.md` — private reporting via GitHub Security Advisories.
- [ ] Add screenshots/GIFs to README (main window, player, mini-player) —
      no images exist in `assets/` yet.

## 🚀 Repo & release hygiene (GitHub UI — manual)

- [ ] Repo description + topics (`flutter`, `windows`, `music-player`) + social preview image.
- [ ] Branch protection on `main`: require CI check before merging.
- [ ] Enable GitHub Security Advisories / private vulnerability reporting.
- [ ] Release habit: bump `version:` in `pubspec.yaml` to match tag `vX.Y.Z`,
      then `git tag vX.Y.Z && git push origin vX.Y.Z`.

## Later (aage ke liye)

- [ ] Linux/macOS support (currently Windows-only; workflows are `windows-latest`).
- [ ] Code signing for the installer.
- [ ] More tests — currently only `test/widget_test.dart`.
