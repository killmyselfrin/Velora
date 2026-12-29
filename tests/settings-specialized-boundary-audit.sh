#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'settings-specialized-boundary-audit: %s\n' "$*" >&2
  exit 1
}

backup='modules/valora/ValoraBackupSettings.qml'
language='modules/valora/ValoraSettingsLanguage.qml'

for file in "$backup" "$language"; do
  [[ -f "$file" ]] || fail "missing specialized Settings page: $file"
done

for contract in \
  'readonly property bool compactLayout:' \
  'FileDialog[[:space:]]*\{' \
  'ValoraBackup\.exportBackup\(selectedFile\)' \
  'ValoraBackup\.restoreBackup\(root\.selectedRestorePath\)' \
  'columns:[[:space:]]*root\.compactLayout \? 1 : 2' \
  'showStateRail:[[:space:]]*true' \
  'stateRailColor:[[:space:]]*root\.statusColor' \
  'ValoraDivider[[:space:]]*\{' \
  'surfaceRadius:[[:space:]]*ValoraTheme\.radiusLarge' \
  'surfaceRadius:[[:space:]]*ValoraTheme\.radiusSmall'; do
  grep -Eq "$contract" "$backup" || fail "Backup Settings lost contract: $contract"
done

if grep -Eq 'surfaceRadius:[[:space:]]*[0-9]' "$backup"; then
  fail 'Backup Settings reintroduced hard-coded surface radii'
fi
if grep -Eq 'Process[[:space:]]*\{|Quickshell\.execDetached|pkexec|sudo' "$backup"; then
  fail 'Backup Settings bypasses the ValoraBackup service boundary'
fi

for contract in \
  'readonly property bool compactLayout:' \
  'ValoraLocale\.supportedLanguages' \
  'ValoraLocale\.language' \
  'ValoraLocale\.setLanguage\(languageCard\.modelData\.code\)' \
  'Accessible\.role: Accessible\.RadioButton' \
  'Keys\.onPressed:' \
  'activeFocusOnTab:[[:space:]]*true' \
  'surfaceRadius:[[:space:]]*ValoraTheme\.radiusLarge' \
  'ValoraSettingsSummary[[:space:]]*\{'; do
  grep -Eq "$contract" "$language" || fail "Language Settings lost contract: $contract"
done

if grep -Eq 'surfaceRadius:[[:space:]]*[0-9]' "$language"; then
  fail 'Language Settings reintroduced hard-coded surface radii'
fi
if grep -Eq 'FileView|Process[[:space:]]*\{|Quickshell\.execDetached' "$language"; then
  fail 'Language Settings bypasses the ValoraLocale ownership boundary'
fi

printf 'settings-specialized-boundary-audit: responsive Backup/Language pages use Nocturne surfaces while preserving native backup and i18n ownership\n'
