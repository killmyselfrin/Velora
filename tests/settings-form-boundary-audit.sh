#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'settings-form-boundary-audit: %s\n' "$*" >&2
  exit 1
}

section='modules/valora/ValoraSettingsSectionPage.qml'
row='modules/valora/ValoraSettingsControlRow.qml'

for file in "$section" "$row"; do
  [[ -f "$file" ]] || fail "missing Settings form file: $file"
done

for metric in \
  'readonly property int settingsMeasure: 1040' \
  'return width < 700 ? root.panelPadding : 22' \
  'Math.max(1, Math.min(root.settingsMeasure, width - 2 * root.settingsInset(width)))'; do
  grep -Fq "$metric" modules/valora/ValoraTheme.qml || fail "Missing responsive sheet sizing: $metric"
done

for contract in \
  'function reveal\(item\): void' \
  'settingsList\.forceLayout\(\)' \
  'sectionColumn\.forceLayout\(\)' \
  'target\.mapToItem\(settingsFlick\.contentItem, 0, 0\)\.y' \
  'onContentHeightChanged: if \(root\.revealTarget\) root\.revealCurrent\(\)' \
  'settingsFlick\.cancelFlick\(\)' \
  'root\.reveal\(settingsRows\.itemAt\(index\)\)' \
  'settingsFlick\.contentHeight - settingsFlick\.height' \
  'item.height > settingsFlick.height' \
  'width: ValoraTheme\.settingsWidth\(settingsFlick.width\)' \
  'ValoraSettingsControlRow[[:space:]]*\{'; do
  grep -Eq "$contract" "$section" || fail "Settings section lost form-layout contract: $contract"
done

if grep -Eq 'index[[:space:]]*\*[[:space:]]*[0-9]|function entryHeight\(' "$section"; then
  fail 'Settings deep-link scrolling regressed to fixed index-based row offsets'
fi

for contract in \
  'implicitHeight: Math.max\(root.stacked .*editorLayout.implicitHeight' \
  'ValoraSlider[[:space:]]*\{' \
  'ValoraSettingsChoice[[:space:]]*\{' \
  'activeFocusOnTab:[[:space:]]*root\.toggleRow' \
  'activeFocusOnTab: true' \
  'sourceComponent: .*root.toggleRow .*switchEditor' \
  'root\.numberRow .*sliderEditor .*root.choiceRow .*choiceEditor .*textEditor' \
  'readonly property bool compactRow:' \
  'maximumLineCount:[[:space:]]*root.compactRow[[:space:]]*\?[[:space:]]*3[[:space:]]*:[[:space:]]*2' \
  'ValoraDivider[[:space:]]*\{' \
  'enabled:[[:space:]]*root\.toggleRow' \
  'root\.numberRow && event\.key === Qt\.Key_Left' \
  'root\.numberRow && event\.key === Qt\.Key_Right' \
  'root\.choiceRow && event\.key === Qt\.Key_Left' \
  'root\.choiceRow && event\.key === Qt\.Key_Right'; do
  grep -Eq "$contract" "$row" || fail "Settings control row lost interaction contract: $contract"
done

choice='modules/valora/ValoraSettingsChoice.qml'
for contract in 'Controls\.ComboBox' 'Controls\.ItemDelegate' 'Controls\.Popup' 'currentIndex' 'highlightedIndex' 'wheelEnabled: false'; do
  grep -Eq "$contract" "$choice" || fail "Shared Settings dropdown lost interaction contract: $contract"
done
grep -q 'ValoraSettingsChoice' modules/valora/ValoraDisplaySettings.qml || fail 'Displays must share the Settings dropdown'

printf 'settings-form-boundary-audit: responsive form geometry, accurate deep-link scrolling, shared dividers and keyboard-operable numeric/choice controls are valid\n'
