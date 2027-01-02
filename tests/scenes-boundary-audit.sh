#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  # Scheduling must subscribe only while needed and never replace the base
# configuration with a temporary scene's presentation.
for contract in \
  'SystemClock[[:space:]]*\{' \
  'enabled: root.ready && root.autoSwitchEnabled && root.timeRules.length > 0' \
  'precision: SystemClock.Minutes' \
  'function matchingTimeRuleFor\(date\): var' \
  'timeRules: root.sanitizeTimeRules\(root.timeRules\)' \
  'root.autoTimeRule = null'; do
  rg -q "$contract" "$SCENES" || fail "Scene schedule lost contract: $contract"
done
rg -Fq 'ValoraScenes.activePolicy?.themePreset' modules/valora/ValoraTheme.qml \
  || fail 'Scene theme is not a temporary native presentation policy'
rg -Fq 'ValoraScenes.activePolicy?.widgetPolicy === "hide"' modules/valora/ValoraDesktopCanvas.qml \
  || fail 'Scene widget visibility no longer uses temporary policy'
rg -Fq '(!sceneWidgetsHidden || editingHere)' modules/valora/ValoraDesktopCanvas.qml \
  || fail 'Scene widget overlay obstructs explicitly requested editing'
rg -Fq 'key: "sceneSchedule"' "$SETTINGS_REGISTRY" \
  || fail 'Scene schedules missing Settings search route'
rg -Fq 'delete copy.wallpaperPath' "$SCENES" \
  || fail 'shareable scene diagnostics expose local wallpaper paths'
rg -Fq 'ValoraScenes.activePolicy?.soundPolicy !== "quiet"' modules/valora/services/ValoraUiFeedback.qml \
  || fail 'quiet scene bypasses existing interface sound gate'
rg -Fq 'if (!root.quietAutomatic) root.trigger(indicator)' modules/valora/ValoraOsd.qml \
  || fail 'quiet scene no longer gates automatic feedback'
printf 'scenes-boundary-audit: %s\n' "$*" >&2
  exit 1
}

SCENES=modules/valora/services/ValoraScenes.qml
SERVICES=modules/valora/services/qmldir
UI_QMLDIR=modules/valora/qmldir
PATHS=modules/valora/config/ValoraPaths.qml
SEARCH=modules/valora/services/ValoraSearch.qml
AUDIO=modules/valora/services/ValoraAudio.qml
RECORDER=modules/valora/services/ValoraRecorder.qml
RECORD_SCRIPT=scripts/videos/record.sh
CONTEXT=modules/valora/ValoraContext.qml
CONTEXT_ISLAND=modules/valora/ValoraContextIsland.qml
RUNTIME=modules/valora/ValoraRuntimeProbe.qml
QUICK_CONTROLS=modules/valora/ValoraQuickControls.qml
SWITCHER=modules/valora/ValoraSceneSwitcher.qml
SETTINGS=modules/valora/ValoraSettingsScenes.qml
SETTINGS_REGISTRY=modules/valora/ValoraSettingsPageRegistry.qml
DOCK=modules/valora/ValoraDock.qml
MOTION=modules/valora/ValoraMotion.qml

for path in "$SCENES" "$SERVICES" "$UI_QMLDIR" "$PATHS" "$SEARCH" "$AUDIO" "$RECORDER" "$RECORD_SCRIPT" "$CONTEXT" "$CONTEXT_ISLAND" "$RUNTIME" "$QUICK_CONTROLS" "$SWITCHER" "$SETTINGS" "$SETTINGS_REGISTRY" "$DOCK" "$MOTION"; do
  [[ -f "$path" ]] || fail "missing scene integration path: $path"
done

rg -q '^singleton ValoraScenes 1\.0 ValoraScenes\.qml$' "$SERVICES" \
  || fail 'ValoraScenes is not registered in the native services module'
rg -q '^singleton ValoraRecorder 1\.0 ValoraRecorder\.qml$' "$SERVICES" \
  || fail 'ValoraRecorder is not registered in the native services module'
rg -q '^ValoraSceneSwitcher 1\.0 ValoraSceneSwitcher\.qml$' "$UI_QMLDIR" \
  || fail 'ValoraSceneSwitcher is not registered in the native UI module'
rg -q '^ValoraSettingsScenes 1\.0 ValoraSettingsScenes\.qml$' "$UI_QMLDIR" \
  || fail 'ValoraSettingsScenes is not registered in the native UI module'
rg -q 'sceneStateFile: root\.join\(root\.stateDirectory, "scenes\.json"\)' "$PATHS" \
  || fail 'scene runtime state is not stored in the Valora state directory'

for contract in \
  '^import Quickshell\.Wayland$' \
  'property string selectedSceneId: "balanced"' \
  'property string activeSceneId: "balanced"' \
  'property bool autoSwitchEnabled: true' \
  'sceneIds: catalog\.map' \
  'readonly property int ruleLimit: 64' \
  'function policySummary\(sceneId\): string' \
  'matchModes: \["exact", "prefix", "contains"\]' \
  'activeAppId: String\(ToplevelManager\.activeToplevel\?\.appId' \
  'activeRule: root\.autoSceneActive' \
  'function policyFor\(sceneId\): var' \
  'function defaultRules\(\): var' \
  'pattern: "steam_app_", match: "prefix", scene: "gaming"' \
  'pattern: "gamescope", match: "contains", scene: "gaming"' \
  'function matchingRuleFor\(appId\): var' \
  'function matchingSceneFor\(appId\): string' \
  'function evaluateAutoScene\(\): void' \
  'function setRule\(patternValue, matchType, sceneId\): bool' \
  'function removeRule\(patternValue, matchType\): bool' \
  'function setAppRule\(appId, sceneId\): bool' \
  'function removeAppRule\(appId\): bool' \
  'function setPatternRule\(pattern: string, matchType: string, sceneId: string\): string' \
  'function removePatternRule\(pattern: string, matchType: string\): string' \
  'property bool manualOverride:' \
  'property string manualOverrideAppId:' \
  'property bool baselineCaptured:' \
  'ValoraNotifications\.silent' \
  'ValoraIdle\.setInhibit' \
  'ValoraPerformance\.setGameMode' \
  'selectedScene: root\.selectedSceneId' \
  'autoSwitch: root\.autoSwitchEnabled' \
  'rules: root\.sanitizeRules\(root\.appRules\)' \
  'target: "scenes"'; do
  rg -q "$contract" "$SCENES" || fail "scene service lost contract: $contract"
done

if rg -n 'ValoraConfig\.[A-Za-z0-9_]+[[:space:]]*=' "$SCENES"; then
  fail 'Scenes must overlay runtime policy instead of mutating persistent base config'
fi
if rg -n 'Timer[[:space:]]*\{[^}]*repeat:[[:space:]]*true' "$SCENES"; then
  fail 'Scenes regressed to permanent polling instead of active-window events/debounce'
fi

for scene in balanced gaming focus work; do
  rg -Fq "{ id: \"$scene\"" "$SCENES" || fail "Scene missing from catalog: $scene"
done
for contract in '...ValoraScenes.catalog.map(scene =>' 'icon: scene.icon' 'active: ValoraScenes.activeSceneId === scene.id' 'ValoraScenes.activate(scene.id, "launcher")'; do
  rg -Fq "$contract" "$SEARCH" || fail "Launcher bypassed the scene catalog: $contract"
done

for contract in \
  'function gamingActionResults\(\): var' \
  'ValoraAudio\.toggleMicrophoneMute\(\)' \
  'ValoraAudio\.cycleDefaultSink\(\)' \
  'ValoraRecorder\.toggleFullscreen\(true\)' \
  'ValoraPerformance\.toggleGameMode\(\)' \
  'ValoraNotifications\.silent = !ValoraNotifications\.silent' \
  'ValoraMedia\.togglePlaying\(\)' \
  'if \(needle\.length === 0\)' \
  'const contextual = root\.gamingActionResults\(\)'; do
  rg -q "$contract" "$SEARCH" || fail "Gaming Launcher actions lost native service contract: $contract"
done

for contract in \
  'function sceneManagementResults\(needle: string\): var' \
  'ValoraScenes\.setAutoSwitch\(!ValoraScenes\.autoSwitchEnabled\)' \
  'ValoraScenes\.clearManualOverride\(\)' \
  'for \(const scene of ValoraScenes\.catalog\)' \
  'ValoraScenes\.setRule\(appId, "exact", sceneId\)' \
  'ValoraScenes\.matchingRuleFor\(appId\)' \
  'ValoraScenes\.removeRule\(activeRule\.pattern, activeRule\.match\)' \
  'const contextualManagement = root\.sceneManagementResults\(needle\)' \
  'return contextualManagement\.concat\(builtIns\)'; do
  rg -q "$contract" "$SEARCH" || fail "Launcher 2.0 scene management lost native service contract: $contract"
done

if rg -n 'Quickshell\.execDetached\([^\n]*(hyprctl|wpctl|nmcli|wf-recorder|pkill)|command:[^\n]*(hyprctl|wpctl|nmcli|wf-recorder|pkill)|record\.sh' "$SEARCH"; then
  fail 'contextual Launcher actions bypass native Valora services'
fi

for contract in \
  'function nextOutputDevice\(\): var' \
  'function nextOutputName\(\): string' \
  'function cycleDefaultSink\(\): bool' \
  'root\.setDefaultSink\(next\)'; do
  rg -q "$contract" "$AUDIO" || fail "Audio output cycling lost contract: $contract"
done

for contract in \
  'recorderScript: Quickshell\.shellPath\("scripts/videos/record\.sh"\)' \
  'readonly property bool ownedRecording: recordProcess\.running' \
  'readonly property bool recording: root\.ownedRecording \|\| root\.externalRecording' \
  'function startFullscreen\(sound\): bool' \
  'function startRegion\(sound\): bool' \
  'function stop\(\): bool' \
  'recordProcess\.signal\(15\)' \
  'function toggleFullscreen\(sound\): bool' \
  'running: root\.externalRecording && !root\.ownedRecording' \
  'target: "recorder"'; do
  rg -q "$contract" "$RECORDER" || fail "Recorder service lost contract: $contract"
done
if rg -n 'pkill|killall' "$RECORD_SCRIPT" "$RECORDER"; then
  fail 'a screen recording can only stop its own process'
fi
rg -q 'exec wf-recorder' "$RECORD_SCRIPT" \
  || fail 'native recorder no longer delegates to the validated recording script'

[[ "$(rg -Fc 'ValoraSceneSwitcher {' modules/valora/ValoraControlCenter.qml)" == 1 ]] ||
  fail 'Control Center must own a single scene switcher component'
rg -Fq 'sourceComponent: root.sceneControls' "$QUICK_CONTROLS" ||
  fail 'Quick Controls lost the shared scene switcher'
rg -Fq 'active: !root.pickerOpen && !root.drawer' "$QUICK_CONTROLS" ||
  fail 'Quick Controls still loads hidden scene controls'
for contract in \
  'property string activationSource: "control-center"' \
  'ValoraScenes\.activate\(sceneId, root\.activationSource\)' \
  'model: ValoraScenes\.catalog' \
  'ValoraScenes\.setAutoSwitch\(!ValoraScenes\.autoSwitchEnabled\)' \
  'ValoraScenes\.autoSceneActive' \
  'ValoraScenes\.activeSceneId'; do
  rg -q "$contract" "$SWITCHER" || fail "Scene switcher lost contract: $contract"
done

rg -q 'key: "scenes".*source: "ValoraSettingsScenes\.qml"' "$SETTINGS_REGISTRY" \
  || fail 'Settings registry no longer routes the Scenes page'
for contract in \
  'property string ruleMatch: "exact"' \
  'id: "prefix"' \
  'id: "contains"' \
  'ValoraSceneSwitcher[[:space:]]*\{' \
  'activationSource: "settings"' \
  'ValoraScenes\.setAutoSwitch\(checked\)' \
  'ValoraScenes\.setRule\(pattern, root\.ruleMatch, root\.ruleScene\)' \
  'ValoraScenes\.removeRule\(ruleCard\.modelData\.pattern, ruleCard\.modelData\.match\)' \
  'ValoraScenes\.matchingRuleFor\(ValoraScenes\.activeAppId\)' \
  'ValoraScenes\.defaultRules\(\)'; do
  rg -q "$contract" "$SETTINGS" || fail "Scenes Settings lost explicit rule-mode contract: $contract"
done
for contract in \
  'ValoraSettingsTabs {' \
  'ValoraSettingsSummary {' \
  'ValoraActionButton {' \
  'ValoraSettingsControlRow {' \
  'ValoraSettingsChoice {' \
  'ValoraTheme.settingsWidth(list.width)' \
  'root.focusPattern' \
  'ValoraScenes.policySummary(' \
  'ValoraScenes.clearManualOverride()' \
  'ValoraScenes.setPolicyValue(' \
  'ValoraScenes.resetScenePolicy(' \
  'ValoraScenes.ruleLimit'; do
  rg -Fq "$contract" "$SETTINGS" || fail "Scenes Settings lost shared UI or policy control: $contract"
done
if rg -n 'surfaceRadius:[[:space:]]*[0-9]' "$SETTINGS"; then
  fail 'Scenes Settings reintroduced hard-coded surface radii'
fi
if rg -n 'FileView|scenes\.json|ValoraPaths\.sceneStateFile' "$SETTINGS"; then
  fail 'Scenes Settings must use ValoraScenes instead of reading or writing scene persistence directly'
fi

for contract in \
  'sceneHidePolicy: String\(ValoraScenes\.activePolicy\?\.dockPolicy' \
  'if \(dockWindow\.fullscreenActive \|\| root\.sceneHidePolicy\)' \
  '&& !root\.sceneHidePolicy' \
  'visible: dockWindow\.fullscreenActive \|\| root\.sceneHidePolicy'; do
  rg -q "$contract" "$DOCK" || fail "Dock lost temporary Scene visibility overlay: $contract"
done
if rg -n 'sceneHidePolicy.*ValoraConfig\.|ValoraConfig\.(dockAutoHide|dockPinned|dockEnabled)[[:space:]]*=.*scene' "$DOCK"; then
  fail 'Dock Scene overlay must not rewrite persisted dock configuration'
fi

for contract in \
  '^import qs\.modules\.valora\.services$' \
  'motionScale: ValoraTheme\.motionScale' \
  'sceneMotionHint: String\(ValoraScenes\.activePolicy\?\.motionHint' \
  'sceneDurationFactor: sceneMotionHint === "fast" \? 0\.72' \
  ': sceneMotionHint === "quiet" \? 0\.82' \
  'animationFast \* sceneDurationFactor' \
  'animationDuration \* sceneDurationFactor' \
  'animationSlow \* sceneDurationFactor' \
  'transformMotionEnabled: motionScale > 0\.05'; do
  rg -q "$contract" "$MOTION" || fail "Motion lost temporary Scene cadence contract: $contract"
done
if rg -n 'ValoraConfig\.[A-Za-z0-9_]+[[:space:]]*=' "$MOTION"; then
  fail 'Scene motion cadence must not rewrite persisted Style Studio settings'
fi

for contract in \
  'target: ValoraScenes' \
  'target: ValoraRecorder' \
  'gameplayRecording: ValoraRecorder\.ownedRecording' \
  'recording: ValoraRecorder\.recording' \
  'sceneAutomatic: ValoraScenes\.autoSceneActive' \
  'sceneRule: ValoraScenes\.activeRule' \
  ': sceneActive \? "scene"' \
  'function sceneActivityDetail\(\): string'; do
  rg -q "$contract" "$CONTEXT" || fail "Context model lost scene activity contract: $contract"
done

for contract in \
  'sceneId: ValoraScenes\.activeSceneId' \
  'sceneAutomatic: ValoraContext\.sceneAutomatic' \
  'ValoraContext\.mode === "scene"' \
  'sceneMarkerVisible:' \
  'gameplayRecording: ValoraContext\.gameplayRecording' \
  'indicatorIcon: root\.gameplayRecording \? "stop_circle"' \
  'onClicked: ValoraRecorder\.stop\(\)'; do
  rg -q "$contract" "$CONTEXT_ISLAND" || fail "Context Island 2.0 lost activity contract: $contract"
done

for contract in \
  'active: ValoraScenes\.activeSceneId' \
  'activeRule: ValoraScenes\.activeRule' \
  'policy: ValoraScenes\.reportPolicy' \
  'sceneRulePattern: ValoraContext\.sceneRulePattern' \
  'sceneRuleMatch: ValoraContext\.sceneRuleMatch'; do
  rg -q "$contract" "$RUNTIME" || fail "Runtime scene diagnostics lost contract: $contract"
done
for contract in \
  'recorder: \{' \
  'recording: ValoraRecorder\.recording' \
  'owned: ValoraRecorder\.ownedRecording' \
  'elapsed: ValoraRecorder\.elapsedSeconds' \
  'error: ValoraRecorder\.lastError'; do
  rg -q "$contract" "$RUNTIME" || fail "Runtime recorder diagnostics lost contract: $contract"
done

printf 'scenes-boundary-audit: native scene state, reversible policies, explicit exact/prefix/contains rules, Nocturne Settings states, temporary dock/motion overlays, native gaming actions, Launcher 2.0 scene management, persistent scene-aware Context Island activity and runtime diagnostics are valid\n'
