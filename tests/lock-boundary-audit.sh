#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'lock-boundary-audit: %s\n' "$*" >&2
  exit 1
}

family='panelFamilies/ValoraFamily.qml'
qmldir='modules/valora/qmldir'
lock='modules/valora/ValoraLock.qml'
context='modules/valora/ValoraLockContext.qml'
surface='modules/valora/ValoraLockSurface.qml'
stage='modules/valora/ValoraLockStage.qml'
preview='modules/valora/ValoraLockStudio.qml'
fingerprint_pam='modules/valora/pam/fprintd.conf'
session='modules/valora/services/ValoraSession.qml'
features='install/arch/features.txt'

for path in "$family" "$qmldir" "$lock" "$context" "$surface" "$stage" "$preview" "$fingerprint_pam" "$session" "$features"; do
  [[ -f "$path" ]] || fail "missing native lock path: $path"
done

for registration in \
  'ValoraLockContext 1.0 ValoraLockContext.qml' \
  'ValoraLockStage 1.0 ValoraLockStage.qml' \
  'ValoraLockStudio 1.0 ValoraLockStudio.qml' \
  'ValoraLockTint 1.0 ValoraLockTint.qml' \
  'ValoraLockSurface 1.0 ValoraLockSurface.qml' \
  'ValoraLock 1.0 ValoraLock.qml'; do
  rg -q "^${registration}$" "$qmldir" || fail "missing qmldir registration: $registration"
done

rg -q 'component: ValoraLock \{\}' "$family" \
  || fail 'ValoraFamily does not load the native lock'
if rg -n '^import qs\.modules\.ii\.lock$|component: Lock \{\}' "$family"; then
  fail 'ValoraFamily still loads the inherited lock runtime'
fi

for symbol in \
  'WlSessionLock[[:space:]]*\{' \
  'WlSessionLockSurface[[:space:]]*\{' \
  'ValoraState\.screenLocked' \
  'lockContext\.refreshFingerprints\(\)' \
  'target: "lock"'; do
  rg -q "$symbol" "$lock" || fail "ValoraLock lost secure/native contract: $symbol"
done
if rg -n '^import qs$|^import qs\.services$|^import qs\.modules\.common|^import qs\.modules\.ii|\bGlobalStates\.|\bConfig\.|\bAppearance\.' "$lock" "$context" "$surface"; then
  fail 'native lock regressed to inherited root/common/config/UI dependencies'
fi

rg -q 'Quickshell\.Services\.Pam' "$context" \
  || fail 'ValoraLockContext is not using Quickshell PAM'
rg -q '\bPamContext[[:space:]]*\{' "$context" \
  || fail 'ValoraLockContext does not own a PAM transaction'
rg -q 'configDirectory:[[:space:]]*"pam"' "$context" \
  || fail 'fingerprint PamContext lost its Valora-owned PAM directory'
rg -q 'config:[[:space:]]*"fprintd\.conf"' "$context" \
  || fail 'fingerprint PamContext lost its native PAM profile'
rg -q 'fprintd-list' "$context" \
  || fail 'ValoraLockContext lost optional fingerprint discovery'
for finger in left-thumb left-index-finger right-thumb right-index-finger; do
  rg -q "\"${finger}\"" "$context" \
    || fail "fingerprint discovery lost stable fprintd finger identifier: $finger"
done
rg -q 'fingerprintNames\.some\(name => output\.includes\(name\)\)' "$context" \
  || fail 'fingerprint discovery regressed to locale-dependent output parsing'
rg -q 'readonly property int fingerprintRetryLimit:[[:space:]]*[1-9]' "$context" \
  || fail 'fingerprint transient retries are no longer bounded'
rg -q 'fingerprintRetryCount \+ 1 < root\.fingerprintRetryLimit' "$context" \
  || fail 'fingerprint PAM errors can retry without the native retry bound'
rg -q '^[[:space:]]*auth[[:space:]]+required[[:space:]]+pam_fprintd\.so([[:space:]]|$)' "$fingerprint_pam" \
  || fail 'native fingerprint PAM profile does not require pam_fprintd.so'
rg -q '^fprintd$' "$features" \
  || fail 'fingerprint-capable native lock is missing fprintd from the feature manifest'

for symbol in 'wallpaperPathForScreen' 'ValoraPaths\.defaultWallpaperPath' 'ValoraWallpapers\.generatedVideoPosterUrl' 'activeAudioTrack: -1' 'ValoraSession\.suspend' 'ValoraSession\.poweroff'; do
  rg -q "$symbol" "$surface" || fail "ValoraLockSurface lost native dependency: $symbol"
done

for view in "$surface" "$preview"; do
  for shared in 'ValoraLockStage {' 'ValoraLockTint {'; do
    rg -Fq "$shared" "$view" || fail "Lock presentation is detached in $view"
  done
done
rg -Fq 'displayName: privateMode ? ""' "$stage" || fail 'private lock resolves the account name'
rg -Fq 'source: root.privateMode || !visible ? ""' "$stage" || fail 'private lock loads the profile photo'
rg -Fq 'preview: true' "$preview" || fail 'lock preview enables live actions'
rg -Fq 'enabled: false' "$preview" || fail 'designer stage may accept input'
rg -Fq 'ValoraConfig.editGroup(next)' "$preview" || fail 'designer must use the existing committed setting owner'
rg -Fq 'preview ? previewLayout : committedComposition.style ?? ValoraConfig.lockStyle' "$stage" || fail 'runtime lock may read the draft layout'
rg -Fq 'preview ? previewPrivate : ValoraConfig.lockPrivate' "$stage" || fail 'runtime lock may read draft privacy'
rg -Fq 'outputName: root.outputName' "$surface" || fail 'live lock composition is not output-bound'
rg -Fq 'gradient: ValoraLockTint { dim: stage.effectiveDim }' "$surface" || fail 'live dim does not follow output composition'
rg -Fq 'previewPositions: root.displayComposition.positions' "$preview" || fail 'preview does not share composition geometry'
rg -Fq 'preview ? previewPositions : committedComposition.positions' "$stage" || fail 'runtime lock may read draft positions'
if rg -q 'TextInput|Password|PamContext|ValoraLock(Surface|Context)|tryUnlock|currentText' "$stage" "$preview"; then
  fail 'The shared lock preview may not accept credentials or start authentication'
fi

for symbol in 'text: root.Window.active ? root.context.currentText : ""' \
  'enabled: !root.context.unlockInProgress && passwordInput.length > 0' \
  'echoMode: TextInput.Password' 'passwordMaskDelay: 0' 'Qt.ImhSensitiveData' 'Qt.ImhNoPredictiveText' 'Qt.ImhHiddenText'; do
  rg -Fq "$symbol" "$surface" || fail "Lock input lost privacy property: $symbol"
done
rg -q 'ipc", "call", "lock", "activate"' "$session" \
  || fail 'ValoraSession.lock does not route to the native lock IPC'
if rg -n 'loginctl.*lock-session' "$session"; then
  fail 'ValoraSession.lock still uses the old logind-only lock path'
fi

printf 'lock-boundary-audit: native WlSessionLock/PAM/fprintd runtime, refresh, bounded retries and owned fingerprint profile are valid\n'
