#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'launcher-boundary-audit: %s\n' "$*" >&2
  exit 1
}

launcher='modules/valora/ValoraLauncher.qml'
search_bar='modules/valora/ValoraLauncherSearchBar.qml'
mode_bar='modules/valora/ValoraLauncherModeBar.qml'
search='modules/valora/services/ValoraSearch.qml'
results_view='modules/valora/ValoraLauncherResultsView.qml'
footer='modules/valora/ValoraLauncherFooter.qml'

for file in "$launcher" "$search_bar" "$mode_bar" "$results_view" "$footer"; do
  [[ -f "$file" ]] || fail "missing Launcher boundary file: $file"
done

# Launcher owns search/service state and execution. Extracted pieces only render
# presentation and emit user intent back to the coordinator.
for component in \
  ValoraLauncherSearchBar \
  ValoraLauncherModeBar \
  ValoraLauncherResultsView \
  ValoraLauncherFooter; do
  grep -Eq "${component}[[:space:]]*\\{" "$launcher" \
    || fail "Launcher lost extracted component: $component"
done

if grep -Eq '^[[:space:]]*(component[[:space:]]+(ModeChip|PinnedApp):|TextInput[[:space:]]*\{|id:[[:space:]]*(idleAction|resultRow))' "$launcher"; then
  fail 'Launcher regained inline search/mode/content presentation'
fi
if grep -Eq 'No results|Quick access|Dock apps' "$launcher"; then
  fail 'Launcher coordinator regained idle/results copy that belongs to presentation components'
fi

for presentation in "$search_bar" "$mode_bar" "$results_view" "$footer"; do
  if grep -Eq '^import qs\.modules\.valora\.(services|config|models)' "$presentation"; then
    fail "$presentation imported services/config/models instead of remaining presentation-only"
  fi
  if grep -Eq 'Valora(Search|State|Config)\.' "$presentation"; then
    fail "$presentation bypasses Launcher coordinator ownership"
  fi
done

# Presentation components must never become a second execution path.
if grep -Eq '\.execute\(' "$results_view" "$footer"; then
  fail 'Launcher content presentation executes actions directly instead of emitting intent'
fi

for contract in \
  'property string queryText: ""' \
  'signal queryEdited\(string text\)' \
  'signal clearRequested\(\)' \
  'signal settingsRequested\(\)' \
  'signal escapeRequested\(\)' \
  'signal selectionMoveRequested\(int delta\)' \
  'signal submitRequested\(\)' \
  'function focusSearch\(\): void' \
  'Qt\.Key_Escape' \
  'Qt\.Key_Down' \
  'Qt\.Key_Up' \
  'Qt\.Key_Return'; do
  grep -Eq "$contract" "$search_bar" \
    || fail "Launcher SearchBar lost contract: $contract"
done

for contract in \
  'required property int currentIndex' \
  'signal modeRequested\(string prefix\)' \
  'required property var modes' \
  'model: root\.modes' \
  'root\.currentIndex === index' \
  'currentIndex: root\.currentIndex' \
  'Keys\.onLeftPressed' 'Keys\.onRightPressed'; do
  grep -Eq "$contract" "$mode_bar" \
    || fail "Launcher ModeBar lost contract: $contract"
done
for id in app action command calculator clipboard; do
  grep -Fq "id: \"$id\", prefix:" "$search" || fail "missing Launcher mode: $id"
done
grep -Fq 'modes: ValoraSearch.modes' "$launcher" || fail 'Launcher lost the shared mode catalog'

# Idle pins and filtered matches use the same presentation and selection.
if grep -Eq 'ValoraLauncherIdleContent|idleViewport|executePinned' "$launcher"; then
  fail 'launcher reinstated a second application list'
fi
for contract in \
  'function browseResults(limit: int)' \
  'for (const group of [root.pinnedApps, root.applications])' \
  'root.applicationResult(app)' 'root.applicationResult(match.candidate.entry)' \
  'root.navigationResults("", entries)' 'root.navigationResults(needle, apps)' 'readonly property bool clipboardMode:' \
  'readonly property string mode:' 'readonly property string body:'; do
  grep -Fq "$contract" "$search" || fail "Launcher search lost contract: $contract"
done

for contract in \
  'property var results: \[\]' \
  'property int selectedIndex: -1' \
  'signal selectionHovered\(int index\)' \
  'signal activateRequested\(int index\)' \
  'component ResultRow: ValoraSurface' \
  'text: qsTr\("No results"\)' \
  'activeFocusOnTab: true'; do
  grep -Eq "$contract" "$results_view" \
    || fail "Launcher ResultsView lost contract: $contract"
done

for contract in \
  'root.selectedIndex . 1' \
  'root.resultCount > 0' \
  'qsTr.*↑↓ Navigate.*Enter Open.*Esc Close' \
  'ValoraTheme\.borderFaint'; do
  grep -Eq "$contract" "$footer" \
    || fail "Launcher Footer lost contract: $contract"
done

for contract in \
  'queryText: ValoraSearch\.query' \
  'ValoraSearch\.query = text' \
  'onClearRequested: root\.reset\(\)' \
  'ValoraState\.setPrimaryOpen\("settings", true\)' \
  'onEscapeRequested: root\.close\(\)' \
  'selection\.move\(delta\)' \
  'onSubmitRequested: root\.executeSelected\(\)' \
  'onModeRequested: prefix => root\.setMode\(prefix\)' \
  'searchBar\.focusSearch\(\)' \
  'results: root\.results' \
  'selectedIndex: selection\.currentIndex' \
  'onSelectionHovered: index => selection\.select\(index\)'; do
  grep -Eq "$contract" "$launcher" \
    || fail "Launcher coordinator lost wiring contract: $contract"
done

# Prefix interpretation belongs to ValoraSearch. Only the coordinator may
# close the UI and invoke an action for the currently selected item.
for contract in \
  'ValoraSearch\.results\.slice\(0, ValoraConfig\.launcherResults\)' \
  'ValoraSearch\.browseResults\(ValoraConfig\.launcherResults\)' \
  'currentIndex: ValoraSearch\.modeIndex' \
  'ValoraSearch\.query = prefix \+ ValoraSearch\.body' \
  'function executeSelected\(\): void' \
  'ValoraState\.screenLocked' \
  'ValoraState\.setSurfaceOpen\(result.surface, true\)' \
  'result\.execute\(\)'; do
  grep -Eq "$contract" "$launcher" \
    || fail "Launcher lost coordinator/search execution contract: $contract"
done

# The compositor blurs the layer bounds: anchoring both horizontal edges
# makes the entire output as wide as the launcher despite its narrow card.
python3 - "$launcher" <<'PYTEST'
import pathlib
import sys

source = pathlib.Path(sys.argv[1]).read_text()
window = source.split("PanelWindow {", 1)[1].split("function present()", 1)[0]
assert "anchors.top: true" in window
assert not any(edge in window for edge in ("left: true", "right: true",
                                            "anchors.left:", "anchors.right:"))
assert 'implicitWidth: root.launcherPanelWidth' in window
assert 'Placement.launcherPanelWidth(ValoraConfig.launcherWidth,' in source
assert 'focusedScreen?.width' in source.split('PanelWindow {', 1)[0]
assert 'launcherIslandWidths[focusedScreen?.name' in source
assert 'connectionSpan: root.islandWidth + 2 * root.launcherFlare' in source
assert 'coatingJoins: Qt.vector4d(root.dockedToIsland ? 1 : 0' in source
assert "Math.min(usableHeight, launcherSurface.implicitHeight)" in window
surface = source.split("id: launcherSurface", 1)[1].split("ColumnLayout {", 1)[0]
assert "anchors.fill: parent" in surface
assert 'function onFrameSwapped()' in surface and 'onInputFocused:' in source
assert 'property: "launcherReveal"' in surface and 'launcherSurface.reveal' in surface
bar = pathlib.Path("modules/valora/ValoraBar.qml").read_text()
assert "Placement.launcherExtension(barWindow.dockGeometry, ValoraState.launcherReveal)" in bar
assert "Placement.launcherAttachmentTop(root.dockGeometry, ValoraState.launcherReveal)" in window
assert "lockSurfaceGeometry: root.dockedToIsland" in surface
assert "Behavior on launcherExtension" not in bar, "island must follow the launcher on reversal"
PYTEST

printf 'launcher-boundary-audit: extracted SearchBar/ModeBar/ResultsView/Footer remain presentation-only while query, selection and execution stay coordinator-owned\n'
