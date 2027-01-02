#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'multimonitor-boundary-audit: %s\n' "$*" >&2
  exit 1
}

focused_surfaces=(
  modules/valora/ValoraLauncher.qml
  modules/valora/ValoraControlCenter.qml
  modules/valora/ValoraDayPanel.qml
  modules/valora/ValoraTaskManager.qml
  modules/valora/ValoraSettings.qml
  modules/valora/ValoraMediaOverlay.qml
  modules/valora/ValoraOverview.qml
  modules/valora/ValoraOverlay.qml
  modules/valora/ValoraOnScreenKeyboard.qml
  modules/valora/ValoraScreenTranslator.qml
  modules/valora/ValoraWallpaperSelector.qml
  modules/valora/ValoraSessionScreen.qml
  modules/valora/ValoraPolkit.qml
  modules/valora/ValoraNotificationPopup.qml
  modules/valora/ValoraOsd.qml
)

for file in "${focused_surfaces[@]}"; do
  [[ -f "$file" ]] || fail "missing focused-screen surface: $file"
  rg -q '^import Quickshell\.Hyprland$' "$file" \
    || fail "$file does not import Quickshell.Hyprland"
  if [[ "$file" == */ValoraControlCenter.qml ]]; then
    # A bar click must pin the originating output, not drift to current focus.
    # An unpinned IPC invocation still uses focus and the primary fallback.
    rg -Uq 'readonly property var focusedScreen: presentationRequest\?\.output\s*\n\s*\? Quickshell\.screens\.find\(screen => screen.name === presentationRequest.output\)\s*\n\s*: Quickshell\.screens\.find\(' "$file" \
      || fail "$file lost invocation-bound output selection"
    rg -Uq 'onFocusedScreenChanged: \{\s*\n\s*if \(!focusedScreen && ValoraState.controlCenterOpen && presentationRequest\?\.output\)\s*\n\s*ValoraState.setPrimaryOpen\("controlCenter", false\)' "$file" \
      || fail "$file must close when its pinned output disappears"
  else
    rg -q 'readonly property var focusedScreen:[[:space:]]*Quickshell\.screens\.find\(' "$file" \
      || fail "$file does not resolve a focused Quickshell screen"
  fi
  rg -q 'Hyprland\.focusedMonitor\?\.name' "$file" \
    || fail "$file does not anchor focusedScreen to Hyprland.focusedMonitor"
  rg -q '\?\?[[:space:]]*Quickshell\.screens\[0\]' "$file" \
    || fail "$file lost its safe primary-screen fallback"
  rg -q 'screen:[[:space:]]*root\.focusedScreen' "$file" \
    || fail "$file PanelWindow is not bound to the focused screen"
done

# A removed Wayland output can unmap a layer while its open flag is still
# true. Re-evaluate visibility when the chosen output changes. Reading the
# PanelWindow's own screen inside visible causes a Qt binding loop.
rg -q 'key: "displays".*source: "ValoraDisplaySettings\.qml"' modules/valora/ValoraSettingsPageRegistry.qml \
  || fail 'Displays must follow the focused Settings window across outputs'
for event in monitoradded monitorremoved configreloaded; do
  rg -q "\"$event\"" modules/valora/services/ValoraMonitorManager.qml \
    || fail "Display profiles are not reconciled after $event"
done
for surface in Launcher ControlCenter Settings TaskManager MediaOverlay Overview Overlay; do
  file="modules/valora/Valora$surface.qml"
  if [[ "$surface" == ControlCenter ]]; then
    rg -q '^\s*visible: .*&& !!root\.focusedScreen && !ValoraState\.screenLocked$' "$file" \
      || fail "$file can stay visible after output removal or lock"
  else
    rg -q '^\s*visible: .*&& !!root\.focusedScreen$' "$file" \
      || fail "$file can stay hidden after the active output is unplugged"
  fi
done
for pair in 'DayPanel:calendar' 'WallpaperSelector:wallpaper'; do
  file="modules/valora/Valora${pair%:*}.qml"
  rg -q "onScreenChanged: ValoraFocusGrab\.remapLoadedPanel\(\w+, \"${pair#*:}\"\)" "$file" \
    || fail "$file must wait for layer-shell to switch screens before remapping"
done
rg -Uq 'function remapLoadedPanel\([^\n]+\n\s*Qt\.callLater\(' modules/valora/ValoraFocusGrab.qml \
  || fail 'Loader-owned panels must recover outside the screen-change handler'
rg -Fq 'ValoraState.surfaceOpen(surfaceId)' modules/valora/ValoraFocusGrab.qml \
  || fail 'never reshow a closed panel'

# DropShelf can be invoked by a specific hot corner. It therefore remembers the
# concrete invocation monitor in its transient service and only falls back to
# the currently focused screen when no target was supplied.
dropshelf='modules/valora/ValoraDropShelfPanel.qml'
[[ -f "$dropshelf" ]] || fail "missing DropShelf surface: $dropshelf"
rg -q '^import Quickshell\.Hyprland$' "$dropshelf" \
  || fail 'DropShelf does not import Quickshell.Hyprland'
rg -q 'readonly property var focusedScreen:[[:space:]]*Quickshell\.screens\.find\(' "$dropshelf" \
  || fail 'DropShelf lost focused-screen fallback resolution'
rg -q 'Hyprland\.focusedMonitor\?\.name' "$dropshelf" \
  || fail 'DropShelf fallback is not anchored to Hyprland.focusedMonitor'
rg -q 'ValoraDropShelf\.targetScreenName' "$dropshelf" \
  || fail 'DropShelf no longer resolves its invocation monitor'
rg -q '\?\?[[:space:]]*root\.focusedScreen' "$dropshelf" \
  || fail 'DropShelf lost focused-screen fallback for unknown invocation monitors'
rg -q 'screen:[[:space:]]*root\.targetScreen' "$dropshelf" \
  || fail 'DropShelf window is not pinned to its invocation screen'

# Desktop menu keeps the concrete invocation screen in ValoraState because its
# popup position is tied to a pointer/desktop coordinate rather than only focus.
desktop_menu='modules/valora/ValoraDesktopMenu.qml'
[[ -f "$desktop_menu" ]] || fail "missing desktop menu: $desktop_menu"
rg -q 'Hyprland\.focusedMonitor\?\.name' "$desktop_menu" \
  || fail 'desktop menu no longer resolves its invocation monitor'
for source in ValoraDesktopMenu ValoraDesktopWidgets ValoraBackground; do
  rg -Fq 'ValoraState.openDesktopMenu(' "modules/valora/$source.qml" \
    || fail "$source bypasses the common desktop menu coordinates"
done
rg -Fq 'root.desktopMenuScreen = screen' modules/valora/ValoraState.qml \
  || fail 'desktop menu no longer stores its invocation screen'
rg -q 'screen:[[:space:]]*ValoraState\.desktopMenuScreen' "$desktop_menu" \
  || fail 'desktop menu window is not pinned to its invocation screen'

# Both Bar orientations must fail open onto an available monitor if every
# configured output vanishes after a hotplug, rename or docking change. Only
# one fallback Bar is shown until a configured screen returns.
registry='modules/valora/ValoraBarModuleRegistry.qml'
[[ -f "$registry" ]] || fail 'missing shared Bar module registry'
for contract in \
  'function selectBarScreens\(screens, configured, focusedName: string\): var' \
  'if \(available\.length === 0\)' \
  'if \(!Array\.isArray\(configured\) \|\| configured\.length === 0\)' \
  'if \(matching\.length > 0\)' \
  'available\.find\(screen => screen\.name === focusedName\)' \
  'return \[focused \?\? available\[0\]\]'; do
  rg -q "$contract" "$registry" || fail "Bar failover lost contract: $contract"
done
for bar in modules/valora/ValoraBar.qml modules/valora/ValoraVerticalBar.qml; do
  rg -Uq 'model:[[:space:]]*ValoraBarModuleRegistry\.selectBarScreens\(' "$bar" \
    || fail "$bar lost resilient monitor selection"
  rg -q 'ValoraConfig\.barScreenList' "$bar" \
    || fail "$bar ignores selected monitor preferences"
  rg -q 'Hyprland\.focusedMonitor\?\.name' "$bar" \
    || fail "$bar lost focused-monitor failover"
done

# Per-monitor surfaces use Variants/monitor models instead of a focused-screen
# overlay. Do not force the focused-screen contract onto those families.
for file in \
  modules/valora/ValoraBackground.qml \
  modules/valora/ValoraBar.qml \
  modules/valora/ValoraVerticalBar.qml \
  modules/valora/ValoraScreenFrame.qml; do
  [[ -f "$file" ]] || fail "missing per-monitor surface: $file"
done

printf 'multimonitor-boundary-audit: focused overlays, invocation-bound DropShelf and desktop menu are pinned to the intended Hyprland monitor\n'
