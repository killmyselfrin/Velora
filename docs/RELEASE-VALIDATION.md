# Valora release validation

Valora's standalone source/runtime boundary is automated. A stable release still depends on evidence from a **real Hyprland / Wayland / PAM / GPU session**, so those gates must never be marked complete from CI alone.

## 1. Install the release candidate

Obtain the source archive, its SHA-256 file, and the expected full commit SHA from the same reviewed candidate. Do not use a moving `main` bootstrap URL to test a specific revision.

For an unreleased candidate, use GitHub Actions → **Valora release boundary** → **Run workflow** and select its branch or tag. Once the manually started workflow succeeds, download the `Valora-source-<full SHA>-run-<attempt>` artifact and extract its outer ZIP. The artifact contains the verified source tarball and checksum and expires after seven days. The regular PR workflow still tests the temporary merge commit and does not upload an installable artifact. A manually dispatched workflow artifact is not a Stable release. Compare the SHA in the run and artifact name against the intended reviewed candidate before trusting it.

Alternatively, in a clean source checkout, `git checkout --detach <reviewed-full-SHA>` and run `bash scripts/package-release.sh /absolute/path/outside/the/checkout`. This produces the same kind of source archive and checksum without depending on an Actions artifact.

In a disposable account on a physical Hyprland machine, start from a new empty directory containing only those two downloaded files. Verify the checksum and the embedded revision before extracting or running the installer. Replace `REVIEWED_FULL_SHA` with the independently verified candidate commit.

```bash
expected_revision=REVIEWED_FULL_SHA
sha256sum -c Valora-2.0.0-rc.1.tar.gz.sha256 &&
  test "$(tar -xOf Valora-2.0.0-rc.1.tar.gz Valora-2.0.0-rc.1/REVISION)" = "$expected_revision" &&
  test ! -e Valora-2.0.0-rc.1 &&
  tar -xzf Valora-2.0.0-rc.1.tar.gz &&
  cd Valora-2.0.0-rc.1 &&
  bash install.sh --no-login-theme &&
  valora version &&
  valora doctor all
```

Record the revision, Quickshell/Qt versions, GPU, compositor and monitor layout. Test SDDM separately on hardware with a recovery path. For upgrades, back up the profile first and confirm that `valora rollback` restores the previous CLI and runtime.

For runtime debugging, stop the user service and run Quickshell in the foreground:

```bash
valora stop
valora run
```

When `valora run` already owns this configuration, a second launch exits without adding panels. Exit the foreground process normally before upgrading or rolling back. Finish any capture, unlock and confirm or revert pending display changes before stopping or restarting the service.

### Measure performance

On the same monitor layout, wallpaper and power profile, warm up the shell and run an idle pass. Repeat during a fixed sequence of settings, overlay, overview and wallpaper operations. Keep the report with the revision and the exact sequence.

```bash
valora doctor performance --seconds 60 --interval 5
valora doctor performance --seconds 3600 --interval 30
```

By default the command samples for one second. CPU is the change in user and system ticks during each interval, with 100% for one logical CPU. RSS, PSS and private dirty memory are in MiB. The peak is the maximum sampled RSS. Rising descriptor and thread counts that fail to settle after closing a panel deserve investigation. Optional GPU time sums engine milliseconds across unique DRM clients of this process. A dash means unavailable counters or a changing set of clients. The command excludes other applications, the compositor, wallpaper helpers and recorder processes. It stops on PID reuse. The final summary adds a time-weighted p95 of **interval-average** CPU, memory/descriptor/thread deltas and GPU coverage. Compare baseline and candidate using the same sample interval; this is not a frame-time p95 or a compositor FPS measurement.

For a machine-readable comparison, run the same workload and interval on each revision and save a separate summary after each run:

```bash
valora doctor performance --seconds 60 --interval 5 --json > valora-performance.json
```

`--json` emits a single `valora.performance.v1` summary object after a completed measurement. It includes the requested and measured duration, interval-weighted CPU p95, sampled peak RSS, initial/final/delta memory and descriptor counts, and GPU coverage. Unknown counters are `null`; installed revision (when recorded) describes installed files, not proof of the running process revision. There are no process names, command lines or paths. With no running instance it emits `status: "no-runtime"`, zero samples and exits 3; if the process changes or a duplicate is detected, it fails rather than reporting a partial result as complete. Compare only `status: "ok"` reports from the same hardware, renderer, monitor layout, interval and workload; GPU engine time should only be compared with matching coverage. This is not a GPU FPS or latency benchmark.

For each physical output separately, repeat the overlay-open, search reversal, wallpaper and widget sequences at 60/120/144 Hz if supported. Record compositor presentation timestamps or an external frame pacing trace, plus native screen captures and the output scale. Do not equate timer ticks or an offscreen Qt test with frames presented by Hyprland.

## 2. Run the full validator

Use the installed CLI:

```bash
valora validate release --full
```

From a matching source checkout, run the validator directly.

```bash
./scripts/release-live-check.sh --full
```

Close open Valora panels and finish any recording before running the live exercises. Use a track with a matching local LRC file to test karaoke without a network lookup. Missing synchronized lyrics leave this check partial.

The release validator runs three layers.

### Installed-runtime integrity

It verifies that the installed payload contains the current standalone product, including:

- `ValoraFamily` and the native module graph;
- native Task Manager + process service;
- Command Deck / Overlay;
- native MPRIS + Lyrics service;
- `lyrics-resolve.py`;
- product, Phase 4 and release live validators;
- strict runtime-payload validation after pruning.

### Current product live probe

`product-live-check.sh` performs non-destructive runtime checks against the running shell:

- reads the live `ValoraRuntimeProbe` snapshot and checks the actual panel windows on the selected outputs, including intentional hiding and vertical mode
- declines to take over the desktop if a primary panel, capture, lock or pending write is active
- opens the native Task Manager through IPC;
- waits for a real current-user process snapshot;
- closes Task Manager and confirms coordinator state returns to closed;
- opens/closes the fullscreen Command Deck through IPC;
- inspects current MPRIS/Lyrics runtime state;
- treats resolver/network/timeout failures as hard product failures when an active player is available;
- treats a legitimate `not-found` lyrics result or lack of an active MPRIS player as incomplete evidence rather than inventing a pass.

The same product probe is also run by the default non-interactive release validator:

```bash
valora validate release
```

### Phase 4 + interactive release gates

`--full` additionally runs:

```bash
bash "$HOME/.config/quickshell/valora/scripts/phase4-live-check.sh" --full
```

The full run temporarily tests the vertical bar and restores its orientation and visibility. Screenshot validation replaces the clipboard with the selected image. Translation is optional and asks before invoking an online provider. Only select public test text. Declining translation leaves the report partial. Unlock normally when the lock screen appears. The check requires a secure lock acknowledgement from the compositor. Running without a terminal skips the interactive operations.

The release validator then asks for human confirmation of the parts that cannot be judged reliably from scripts:

- clean/fresh installation context;
- visible graphics/render stability;
- native Task Manager presentation and safe End/Force-stop UX;
- correct line timing with a known synchronized track
- preservation of the user profile through upgrade and rollback
- extended GPU and memory stability, hotplug and suspend/resume
- real audio, Wi-Fi, Bluetooth, brightness, video capture, keyboard navigation and fractional scale
- multi-monitor placement/focus when at least two outputs are present;
- fullscreen/game behavior for Bar/Dock, Command Deck and Media Overlay.

## 3. Useful validation modes

Safe environment + current product probe:

```bash
valora validate release
```

Safe product probe plus Phase 4 runtime probe:

```bash
valora validate release --phase4
```

Complete interactive release run:

```bash
valora validate release --full
```

Raw current-product probe only:

```bash
bash "$HOME/.config/quickshell/valora/scripts/product-live-check.sh"
```

## 4. Reports and result codes

Reports are saved by default under:

```text
~/.local/state/valora/reports/release-validation-YYYYMMDD-HHMMSS-XXXXXX.txt
```

Each run creates a private file (0600). Existing files and links are refused. Reports include package versions, vendor and device IDs when available, numeric display geometry, fullscreen state and test outcomes. They omit window titles, EDID serials, workspace names, session identifiers, track names, lyrics, clipboard content and process arguments. Review reports before sharing them. Raw logs from a separate smoke check can contain paths.

Choose a new path for a custom report.

```bash
valora validate release --full --report ~/valora-release-test.txt
```

Result codes:

- `0` — every gate exercised by that run passed;
- `1` — at least one hard gate failed
- `2` — invalid arguments or an existing report destination
- `3` — no hard failure, but at least one required live gate remains unsupported/unvalidated.

For example, a single-monitor machine must produce a partial multi-monitor result instead of claiming multi-monitor validation.

## 5. Recommended manual pass

After the automated sequence, verify the normal product flow once on the same installed build:

1. Bar and Context Island in normal applications.
2. Vertical Bar mode and Super reveal.
3. Dock pinned/running apps, focus cycling, middle-click, pin/unpin and autohide.
4. Spaces / Overview workspace and individual-window activation.
5. Type immediately after opening the launcher. Repeat with a cold process and a warm one. Check the first character, **Ctrl + 1** through **Ctrl + 5**, arrow navigation, closing during entry and reopening during exit. The clipboard query must clear on dismissal.
6. Check Wi-Fi, Bluetooth, audio, microphone, brightness, night light and notifications in Control Center. Disconnect an audio device during playback. Verify that mute, zero volume and missing devices remain distinguishable.
7. Check Theme Library, search and pinned controls in both languages and both palettes. Navigate into a nested section, resize the window and confirm the focused row stays visible. Repeat with motion off. Confirm changes survive a restart.
8. Wallpaper image/video preview, apply and random/slideshow behavior. Open Settings with a video on two outputs. Only the covered wallpaper should pause. Close Settings to resume, then lock to pause both.
9. Notification popup, history and actions.
10. OSD for audio/display changes.
11. Test a native MPRIS player and a browser. Seek, change tracks before cover art loads, then try a live stream with no duration. Check that the closed fullscreen player starts no new color extractions.
12. Lyrics with a known supported track; confirm the correct artist/title is selected and synced lines follow playback.
13. Native Task Manager search/sort/process details; test graceful End on a disposable process.
14. Command Deck in a normal workspace and in a real fullscreen application.
15. Screenshot/OCR/translation/recording.
16. OSK and DropShelf.
17. Compare the normal and enlarged lock previews with the wallpaper and layout on each locked display. Attach and remove an output while locked. With disposable text, confirm the dots follow keyboard focus, survive output removal and clear with Escape. Verify `qs -c valora ipc call lock secure` and test password, configured fingerprints and Polkit separately.
18. Session actions/warnings.
19. Open the calendar with a horizontal and a vertical bar. Check the offline week strip, a configured forecast and its last day. Toggle weather off while its settings page is open. The preview should collapse without a blank row.

## 6. Hardware coverage

One machine cannot close every release checkbox. A release candidate should retain reports from at least:

- one NVIDIA Hyprland system;
- one AMD or Intel graphics system (preferably both over time);
- one system with at least two active monitors;
- one real fullscreen/game workload;
- one system capable of exercising password/PAM lock;
- fingerprint hardware when fingerprint support is advertised as validated.

Unsupported hardware should remain marked **partial**, not silently treated as passed.

## 7. Source package after live validation

After the relevant live gates pass and the release commit is clean:

```bash
./tests/source-lineage-audit.sh
./tests/runtime-payload-audit.sh
./scripts/package-release.sh
```

The packager emits:

```text
dist/Valora-<VERSION>.tar.gz
dist/Valora-<VERSION>.tar.gz.sha256
```

Verify it before publishing:

```bash
cd dist
sha256sum -c Valora-<VERSION>.tar.gz.sha256
```

Keep `2.0.0-rc.1` marked as a release candidate while required hardware evidence is missing. Publish Stable only after reviewing the real-session reports and resolving blocking issues.
