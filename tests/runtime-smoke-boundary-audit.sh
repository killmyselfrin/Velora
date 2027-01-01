#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'runtime-smoke-boundary-audit: %s\n' "$*" >&2
  exit 1
}

smoke='scripts/runtime-smoke-check.sh'
payload='scripts/validate-runtime-payload.sh'
pruner='scripts/prune-runtime.sh'
phase4_audit='tests/phase4-visible-runtime-audit.sh'
cli='scripts/valora'
diagnostics='modules/valora/services/ValoraDiagnostics.qml'
services_qmldir='modules/valora/services/qmldir'
about='modules/valora/ValoraSettingsAbout.qml'

for file in "$smoke" "$payload" "$pruner" "$phase4_audit" "$cli" "$diagnostics" "$services_qmldir" "$about"; do
  [[ -f "$file" ]] || fail "missing runtime-smoke boundary file: $file"
done

bash -n "$smoke"
bash -n "$cli"

for contract in \
  'live-probe\.sh' \
  'payload=.*phase4_json' \
  'probe_runtime' \
  'ActiveEnterTimestamp' \
  'journalctl --user -u "\$SERVICE"' \
  '--log-file' \
  '--strict-logs' \
  'QQmlApplicationEngine failed to load' \
  'is not a type' \
  'ReferenceError:' \
  'TypeError:' \
  'Unable to assign' \
  'Cannot assign' \
  'Detected anchors on an item that is managed by a layout' \
  'Binding loop detected' \
  'Runtime smoke validation:' \
  "printf 'PASS\\\\n'"; do
  grep -Eq -- "$contract" "$smoke" || fail "runtime smoke validator lost contract: $contract"
done

if grep -Eq '_COMM=qs|journalctl.*qs[^a-zA-Z]' "$smoke"; then
  fail 'runtime smoke validator scans generic qs journals and may mix unrelated Quickshell configs'
fi

# Test the command that Settings runs. A healthy IPC snapshot alone must
# not mask an error raised while a lazy page was being constructed.
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
cat >"$fixture/qs" <<'STUB'
#!/usr/bin/env bash
[[ "$*" == '-c valora ipc call runtime phase4' ]] || exit 1
echo '{"ready":true,"bar":{"ready":true,"open":true,"vertical":false},"monitors":["TEST"],"settings":{"open":false},"lock":{"locked":false},"capture":{},"chrome":{},"primaryOpen":false}'
STUB
chmod +x "$fixture/qs"
scan_fixture() {
  PATH="$fixture:$PATH" VALORA_QS_CONFIG=valora \
    bash "$smoke" --strict-logs --log-file "$fixture/foreground" > "$fixture/report"
}
echo 'Qt: optional audio backend not present' > "$fixture/foreground"
scan_fixture || fail 'healthy foreground log was rejected'
for signature in 'Invalid property assignment' 'Cannot set activeFocusOnTab' \
    'Cannot instantiate bound inline component in different file' 'Required property layout was not initialized' 'TypeError:'; do
  echo "WARN @modules/valora/ValoraSettingsPreview.qml[20:21]: $signature private-test-data" > "$fixture/foreground"
  if scan_fixture; then fail "missed $signature"; fi
  grep -Fq 'ValoraSettingsPreview.qml:20:21' "$fixture/report" || fail 'missing component location'
  if grep -Fq 'private-test-data' "$fixture/report"; then fail 'leaked diagnostic payload'; fi
done

grep -Eq 'scripts/runtime-smoke-check\.sh' "$payload" \
  || fail 'runtime payload does not require runtime-smoke-check.sh'
grep -Fq 'bash -n "$TARGET/$path"' "$payload" \
  || fail 'runtime payload does not syntax-check required shell helpers'
grep -Eq 'runtime-smoke-check\.sh' "$pruner" \
  || fail 'runtime pruner does not protect runtime-smoke-check.sh'
grep -Eq 'runtime_smoke=' "$phase4_audit" \
  || fail 'Phase 4 boundary does not track runtime smoke validator'

for contract in \
  'validate smoke \[--since WHEN\] \[--log-file FILE\] \[--strict-logs\]' \
  'find_script' \
  '^run_validator\(\)' \
  '^[[:space:]]*smoke\)' \
  'run_validator runtime-smoke-check\.sh "\$@"' \
  '^[[:space:]]*phase4\)' \
  'run_validator phase4-live-check\.sh "\$@"' \
  'run_validator runtime-smoke-check\.sh'; do
  grep -Eq "$contract" "$cli" || fail "Valora CLI lost runtime-smoke route: $contract"
done

grep -Eq '^singleton ValoraDiagnostics 1\.0 ValoraDiagnostics\.qml$' "$services_qmldir" \
  || fail 'ValoraDiagnostics is not registered in the native services module'
for contract in \
  'readonly property string smokeScript: Quickshell\.shellPath\("scripts/runtime-smoke-check\.sh"\)' \
  'property bool running: false' \
  'property bool hasResult: false' \
  'property bool lastOk: false' \
  'property string lastOutput: ""' \
  'function runSmoke\(\): void' \
  'command: \["bash", root\.smokeScript\]' \
  'root\.lastOk = exitCode === 0' \
  'Qt\.formatDateTime\(new Date\(\), "HH:mm"\)'; do
  grep -Eq "$contract" "$diagnostics" || fail "runtime diagnostics service lost contract: $contract"
done

if grep -Eq 'Component\.onCompleted.*runSmoke|Timer[[:space:]]*\{|validate[[:space:]]+phase4[[:space:]]+--full|ipc[[:space:]]+(lock|region|screenTranslator)|pkexec|sudo|pacman|systemctl[[:space:]]+(reboot|poweroff|suspend)' "$diagnostics"; then
  fail 'runtime diagnostics service gained automatic, destructive or privileged behavior'
fi

for contract in \
  'ValoraDiagnostics\.running' \
  'ValoraDiagnostics\.hasResult' \
  'ValoraDiagnostics\.lastOk' \
  'ValoraDiagnostics\.lastOutput' \
  'ValoraDiagnostics\.runSmoke\(\)' \
  'valora validate smoke' \
  'ValoraSettingsControlRow[[:space:]]*\{' \
  'ValoraUpdater\.setAutomaticUpdates\(checked\)' \
  'ValoraUpdater\.setExperimental\(checked\)'; do
  grep -Eq "$contract" "$about" || fail "Settings About lost runtime diagnostics UX contract: $contract"
done

if grep -Eq 'Component\.onCompleted.*ValoraDiagnostics\.runSmoke|validate[[:space:]]+phase4[[:space:]]+--full|ipc[[:space:]]+(lock|region|screenTranslator)' "$about"; then
  fail 'Settings About runs runtime diagnostics automatically or exposes destructive validation'
fi

printf 'runtime-smoke-boundary-audit: live IPC, current-service log isolation, high-signal QML signatures, manual non-destructive Settings diagnostics, CLI routing and runtime payload retention are valid\n'
