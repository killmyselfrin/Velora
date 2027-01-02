#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'ui-polish-audit: %s\n' "$*" >&2
  exit 1
}

settings='modules/valora/ValoraSettings.qml'
settings_v3='modules/valora/ValoraSettingsContentV3.qml'
settings_navigation='modules/valora/ValoraSettingsNavigation.qml'
settings_header='modules/valora/ValoraSettingsPageHeader.qml'
settings_section='modules/valora/ValoraSettingsSectionPage.qml'
settings_control='modules/valora/ValoraSettingsControlRow.qml'
settings_search='modules/valora/ValoraSettingsSearch.qml'
settings_home='modules/valora/ValoraSettingsHome.qml'
settings_about='modules/valora/ValoraSettingsAbout.qml'
control='modules/valora/ValoraControlCenter.qml'
control_header='modules/valora/ValoraControlCenterHeader.qml'
control_footer='modules/valora/ValoraControlCenterFooter.qml'
control_actions='modules/valora/ValoraControlCenterActionDock.qml'
control_media='modules/valora/ValoraControlCenterMediaCard.qml'
quick='modules/valora/ValoraQuickControls.qml'
quick_tile='modules/valora/ValoraQuickControlTile.qml'
device_picker='modules/valora/ValoraDevicePicker.qml'
wallpaper_studio='modules/valora/ValoraWallpaperStudio.qml'
wallpaper_selector='modules/valora/ValoraWallpaperSelector.qml'
bluetooth='modules/valora/services/ValoraBluetooth.qml'
context='modules/valora/ValoraContext.qml'
context_island='modules/valora/ValoraContextIsland.qml'
performance='modules/valora/services/ValoraPerformance.qml'
notifications='modules/valora/ValoraNotificationCenter.qml'
osd='modules/valora/ValoraOsd.qml'
systray='modules/valora/ValoraSysTray.qml'
adaptive_icon='modules/valora/ValoraAdaptiveIcon.qml'
icon_resolver='modules/valora/ValoraIconResolver.qml'
workspaces='modules/valora/ValoraWorkspaces.qml'

for file in \
  "$wallpaper_studio" "$wallpaper_selector" \
  "$settings" "$settings_v3" "$settings_navigation" "$settings_header" \
  "$settings_section" "$settings_control" "$settings_search" "$settings_home" "$settings_about" \
  "$control" "$control_header" "$control_footer" "$control_actions" "$control_media" \
  "$quick" "$quick_tile" "$device_picker" "$bluetooth" "$context" "$context_island" "$performance" "$notifications" \
  "$osd" "$systray" "$adaptive_icon" "$icon_resolver" "$workspaces"; do
  [[ -f "$file" ]] || fail "missing polished UI/runtime surface: $file"
done

# Settings is intentionally a coordinator: one moving selection rail, one
# animated page loader, one shared motion language. Do not regress to a static
# Loader.source binding or per-row active backgrounds.
rg -q 'id:[[:space:]]*selectionRail' "$settings_navigation" \
  || fail 'Settings navigation lost the moving selection rail'
rg -q 'ValoraMotion\.selectionTravel' "$settings_navigation" \
  || fail 'Settings selection rail no longer uses shared motion'
rg -q 'function loadCurrentPage\(animated: bool\)' "$settings_v3" \
  || fail 'Settings coordinator lost animated page loading'
rg -q 'pageLoader\.source[[:space:]]*=' "$settings_v3" \
  || fail 'Settings coordinator lost programmatic page switching'
if rg -q 'pageExit|enabled: !pageEnter.running' "$settings_v3"; then
  fail 'Page exit or entry motion must never block the next settings input'
fi
rg -q 'root\.setPageSource\(nextSource\)' "$settings_v3" || fail 'Settings must swap the requested page immediately'
rg -q 'id:[[:space:]]*pageEnter' "$settings_v3" \
  || fail 'Settings coordinator lost page enter motion'
rg -q 'ValoraSettingsPageHeader[[:space:]]*\{' "$settings_v3" \
  || fail 'Settings coordinator lost the shared page header'
rg -q 'ValoraSettingsSearch[[:space:]]*\{' "$settings" \
  || fail 'Settings lost integrated search'
rg -q 'ValoraSettingsControlRow[[:space:]]*\{' "$settings_section" \
  || fail 'Settings sections lost reusable control rows'
rg -q 'ValoraSwitch[[:space:]]*\{' "$settings_control" \
  || fail 'Settings control rows lost the shared switch'
if rg -n 'source:[[:space:]]*root\.currentPageInfo\?\.source|property bool active:[[:space:]]*false' \
  "$settings_v3" "$settings_navigation"; then
  fail 'Settings reintroduced a stale static-page or active-property contract'
fi

# The diagnostic shortcut uses the common keyboard-accessible action.
# Home keeps hardware facts compact and noninteractive.
for contract in \
  'width: ValoraTheme.settingsWidth(flick.width)' \
  'ValoraSettingsPageRegistry.pinnableSettings()' \
  'root.addPin(pinPicker.selection.key)' \
  'root.removePin(pin.modelData.key)' \
  'activeFocusOnTab: true' \
  'objectName: "system-diagnostics"' \
  'ValoraSettingsRouter.request("about", "diagnostics")' \
  'tile.forceActiveFocus()' \
  'tile.triggered()' \
  'event.key === Qt.Key_Space' \
  'event.key === Qt.Key_Return' \
  'event.key === Qt.Key_Enter' \
  'columns: homeColumn.width >= 580 ? 3 : 1' \
  'Layout.minimumWidth: 0' \
  'showInnerRim: true'; do
  rg -Fq "$contract" "$settings_home" \
    || fail "Settings Home lost keyboard/responsive glass contract: $contract"
done
# The current output's wallpaper sits next to four equally sized shortcuts.
# Stack the preview first, then collapse the shortcuts on very narrow screens.
rg -Fq 'columns: homeColumn.width >= 580 ? 2 : 1' "$settings_home" \
  || fail 'Settings Home wallpaper preview lost its compact layout'
rg -Fq 'wallpaper: root.wallpaperPreviewUrl' "$settings_home" \
  || fail 'Settings Home lost the selected output wallpaper'
rg -Fq 'ValoraPreviewFrame {' "$settings_home" \
  || fail 'Settings Home bypasses the common preview frame and its low-power fallback'
rg -Fq 'Modes.current(root.monitor)' "$settings_home" \
  || fail 'Settings Home lost its live display mode'
rg -Fq 'id: setupGrid' "$settings_home" \
  || fail 'Settings Home lost its current-setup dashboard grid'
rg -Fq 'columns: homeColumn.width >= 362 ? 2 : 1' "$settings_home" \
  || fail 'Settings Home dashboard tiles lost their compact layout'
rg -Fq 'surfaceRadius: ValoraTheme.radiusHero' "$settings_home" \
  || fail 'Settings Home dashboard lost modular surface geometry'
rg -Fq 'showStateRail: tile.accent || tile.critical || tile.activeFocus' "$settings_home" \
  || fail 'Settings Home tiles lost their contextual accent'
rg -Fq 'activeFocusOnTab: true' "$settings_home" \
  || fail 'Settings Home dashboard lost keyboard focus'
[[ "$(rg -Fc 'SetupTile {' "$settings_home")" == 4 ]] \
  || fail 'Settings Home should expose four setup tiles alongside the wallpaper preview'
[[ "$(rg -Fc 'InfoRow {' "$settings_home")" == 3 ]] \
  || fail 'Settings Home lost compact distribution, kernel and GPU facts'
[[ "$(rg -Fc 'ValoraSettingsRouter.request("about", "diagnostics")' "$settings_home")" == 1 ]] \
  || fail 'Settings Home duplicated its diagnostics destination'
[[ "$(rg -Fc 'showInnerRim: true' "$settings_home")" == 3 ]] \
  || fail 'Settings Home modular and section surfaces lost glass material'
for route in 'root.openPage("wallpapers")' 'root.openPage("themes")' 'root.openPage("displays")' 'root.openPage("scenes")' 'root.openPage("about")'; do
  rg -Fq "$route" "$settings_home" \
    || fail "Settings Home lost its existing dashboard route: $route"
done


# Read-only hardware metadata can be much longer than its left-hand label.
# Long hardware names must wrap in the available column. Action groups
# use the same adaptive summary as the other Settings destinations.
for contract in \
  'Layout.minimumWidth: 0' \
  'Math.min(140, systemRow.width * 0.32)' \
  'wrapMode: Text.Wrap' \
  'textFormat: Text.PlainText' \
  'ValoraSettingsSummary {' \
  'ValoraMotion.transformMotionEnabled' \
  'ValoraTools.has("Qt/labs/lottieqt")' \
  'visible: !player.item?.ready'; do
  rg -Fq "$contract" "$settings_about" \
    || fail "About layout or optional Vela fallback missing: $contract"
done
for contract in 'columns: root.stacked ? 1 : 2' 'body.implicitHeight' 'buttons.implicitWidth'; do
  rg -Fq "$contract" modules/valora/ValoraSettingsSummary.qml \
    || fail "Settings summary lost responsive content layout: $contract"
done

# Control Center is a wide glass dashboard with one Quick Controls path,
# dedicated media/activity panes and one action dock/device-picker owner.
rg -q 'readonly property int panelHeight:' "$control" \
  || fail 'Control Center lost bounded floating height'
# Small logical outputs must not clip the dashboard or create duplicate controls.
rg -q 'readonly property bool compactPanel:' "$control" \
  || fail 'Control Center lost compact-output layout policy'
placement='modules/valora/ValoraPanelPlacement.js'
rg -Fq 'Placement.systemPanel(screenWidth, screenHeight,' "$control" \
  || fail 'Control Center no longer derives its limits from the focused output'
rg -Fq 'Math.min(root.placement.width,' "$control" \
  || fail 'Control Center width can exceed the output again'
rg -Fq 'Math.min(root.placement.height,' "$control" \
  || fail 'Control Center height can exceed the output again'
for contract in 'Placement.controlDockLimits(screenWidth, screenHeight, presentationRequest.anchor)' \
  'Placement.controlDockPanel(screenWidth, screenHeight,' 'exclusionMode: root.attached ? ExclusionMode.Ignore : ExclusionMode.Normal' \
  'visible: root.controlsVisible' 'visible: root.mediaVisible && !quickControls.pickerOpen' \
  'visible: root.activityVisible && !quickControls.pickerOpen' 'transientSand: true' \
  'ValoraControlCenterSections {'; do
  rg -Fq "$contract" "$control" || fail "Control Center lost anchored section/material path: $contract"
done
rg -Fq 'screenWidth - 2 * gap - (vertical ? reserve : 0)' "$placement" \
  || fail 'shared panel width must account for margins and a vertical bar'
rg -Fq 'screenHeight - 2 * gap - (vertical ? 0 : reserve)' "$placement" \
  || fail 'shared panel height must account for margins and a horizontal bar'
rg -Fq 'Flickable {' "$control" \
  || fail 'Control Center lost overflow scrolling'
rg -Fq 'columns: root.dashboardColumns' "$control" \
  || fail 'Control Center lost responsive one/two/three-lane dashboard'
rg -Fq 'readonly property int dashboardColumns: panelWidth < 740 ? 1 : panelWidth < 980 ? 2 : 3' "$control" \
  || fail 'Control Center dashboard breakpoints drifted from its content widths'
# On wide displays Quick Controls, media/actions and notifications each own
# a deliberate lane. Device pickers expand across all three lanes.
for contract in \
  'Layout.columnSpan: quickControls.pickerOpen && !root.compactPanel ? root.dashboardColumns : 1' \
  'Layout.preferredWidth: root.compactPanel ? -1 : 430' \
  'Layout.preferredWidth: root.compactPanel ? -1 : (visible ? 320 : 0)' \
  'Layout.columnSpan: root.dashboardColumns === 2 ? 2 : 1' \
  'Layout.preferredWidth: root.compactPanel ? -1 : 280' \
  'Layout.preferredHeight: !root.expanded ? Math.max(160, Math.min(350, root.panelHeight - 170))' \
  ': root.dashboardColumns === 3 ? 250 : 208' \
  'Layout.preferredHeight: quickStack.implicitHeight + 2 * padding' \
  'idleColor: ValoraTheme.surfaceRaised' \
  'showSheen: root.expanded' \
  'showInnerRim: root.expanded'; do
  rg -Fq "$contract" "$control" \
    || fail "Control Center lost three-lane visual architecture: $contract"
done

[[ "$(rg -Fc 'ValoraQuickControls {' "$control")" == 1 ]] \
  || fail 'Control Center duplicated the live Quick Controls owner'
[[ "$(rg -Fc 'ValoraNotificationCenter {' "$control")" == 1 ]] \
  || fail 'Control Center duplicated notification composition'
rg -q 'property bool heldVisible:[[:space:]]*false' "$control" \
  || fail 'Control Center lost animated close hold'
rg -q 'quickControls\.pickerMode[[:space:]]*=[[:space:]]*""' "$control" \
  || fail 'Control Center no longer closes device picker during dismissal'
rg -q 'event\.key[[:space:]]*!==[[:space:]]*Qt\.Key_Escape' "$control" \
  || fail 'Control Center lost Escape handling'
rg -q 'ValoraQuickControls[[:space:]]*\{' "$control" \
  || fail 'Control Center lost Quick Controls composition'
rg -q 'tileColumns:[[:space:]]*2' "$control" \
  || fail 'Control Center lost dashboard two-column Quick Controls'
rg -q 'ValoraNotificationCenter[[:space:]]*\{' "$control" \
  || fail 'Control Center lost notification composition'
for component in \
  ValoraControlCenterHeader \
  ValoraControlCenterFooter \
  ValoraControlCenterActionDock \
  ValoraControlCenterMediaCard; do
  rg -q "${component}[[:space:]]*\\{" "$control" \
    || fail "Control Center lost frame/content component: ${component}"
done
if rg -n 'component (HeaderButton|MediaCard):' "$control"; then
  fail 'Control Center regained inline header/media presentation'
fi

# Search and session actions share one adaptive header; the offscreen radio
# test also checks the actual hit targets at narrow and dashboard widths.
for contract in \
  'objectName: "controlCenterActions"' \
  'objectName: "controlCenterSearch"' \
  'idleBorderColor: ValoraTheme.borderFaint' \
  'hoverBorderColor: ValoraTheme.borderStrong' \
  'Layout.minimumWidth: 0'; do
  rg -Fq "$contract" "$control_header" \
    || fail "Control Center header lost adaptive glass layout: $contract"
done
for contract in \
  'readonly property bool compactFooter: root.width < 520' \
  'visible: !root.compactFooter && root.systemIdentity.length > 0' \
  'Layout.maximumWidth: root.width * 0.36' \
  'Layout.minimumWidth: 0' \
  'font.pixelSize: ValoraTheme.typeLabel'; do
  rg -Fq "$contract" "$control_footer" \
    || fail "Control Center footer lost bounded compact layout: $contract"
done

if rg -q 'powerRequested|power_settings_new|controlCenterPower' "$control_header"; then
  fail 'Control Center header duplicates the lower power actions'
fi
# Header/footer are presentation-only and emit intents back to the coordinator.
for contract in \
  'required property string identityText' \
  'required property string timeText' \
  'required property string dateText' \
  'signal launcherRequested\(\)' \
  'signal settingsRequested\(\)' \
  'signal layoutRequested\(\)'; do
  rg -q "$contract" "$control_header" \
    || fail "Control Center header lost presentation contract: ${contract}"
done
for contract in \
  'property bool privacyActive: false' \
  'property string systemIdentity: ""' \
  'signal reloadRequested\(\)' \
  'signal closeRequested\(\)'; do
  rg -q "$contract" "$control_footer" \
    || fail "Control Center footer lost presentation contract: ${contract}"
done
for contract in \
  'onLauncherRequested: panelWindow\.openSurface\("launcher"\)' \
  'onSettingsRequested: panelWindow\.openSurface\("settings"\)' \
  'onClipboardRequested: ValoraState\.openClipboardSearch\(\)' \
  'function onFocusPowerActions\(\).*powerStrip\.focusActions\(\)' \
  'onReloadRequested: ValoraSession\.reloadDesktop\(\)' \
  'onCloseRequested: panelWindow\.hide\(\)'; do
  rg -q "$contract" "$control" \
    || fail "Control Center lost coordinator-owned frame action: ${contract}"
done
if rg -n 'ValoraNotifications\.silent[[:space:]]*=[[:space:]]*!ValoraNotifications\.silent' "$control"; then
  fail 'Control Center header regained duplicate notification-silent toggle'
fi

for signal in screenshotRequested recordingRequested translatorRequested oskRequested wallpaperRequested clipboardRequested; do
  rg -q "signal ${signal}\\(\\)" "$control_actions" \
    || fail "Control Center action dock lost signal: ${signal}"
done
for action in Screenshot Translate Keyboard Wallpaper Clipboard; do
  rg -q "label:[[:space:]]*qsTr\\(\\\"${action}\\\"\\)" "$control_actions" \
    || fail "Control Center action dock lost ${action}"
done
if rg -q 'powerRequested|power_settings_new|label:[[:space:]]*qsTr\("Performance"\)|label:[[:space:]]*qsTr\("DND"\)' "$control_actions"; then
  fail 'Control Center reintroduced duplicate system toggles in the action dock'
fi

# The action dock must allocate room for all six actions at the current
# spacing; a fixed short height used to clip the last row at 2-column widths.
for contract in \
  'readonly property bool singleColumn: root.width < 224' \
  'readonly property int actionRows: root.singleColumn ? 6 : 3' \
  'readonly property int actionHeight: 44' \
  'implicitHeight: 2 * ValoraTheme.spacing + root.headerHeight' \
  '+ root.actionRows * root.actionHeight' \
  'columns: root.singleColumn ? 1 : 2' \
  'icon: root.recording ? "stop_circle" : "screen_record"' \
  'onTriggered: root.recordingRequested()' \
  'component ActionButton: ValoraActionButton' \
  'Layout.minimumWidth: 0' \
  'Layout.preferredHeight: root.actionHeight' \
  'showInnerRim: true' \
  'ValoraHint {' \
  'font.pixelSize: ValoraTheme.typeClock'; do
  rg -Fq "$contract" "$control_actions" \
    || fail "Control Center action dock lost adaptive layout/material: $contract"
done
[[ "$(rg -c '^[[:space:]]+ActionButton \{' "$control_actions")" == 6 ]] \
  || fail 'Action dock needs six distinct shortcuts'
# Actual bounds, keyboard and pointer delivery are exercised in offscreen Qt.
rg -Fq 'ValoraControlCenterActionDock {' tests/test-inline-power.py \
  || fail 'Missing live shortcut layout check'

# Every Control Center surface shares the semantic Valora type scale.
# Numeric font literals tend to drift between cards as the panel evolves.
for file in "$control" "$control_header" "$control_footer" \
            "$control_actions" "$control_media" "$quick" "$quick_tile" "$notifications"; do
  if rg -n 'font\.pixelSize:[[:space:]]*[0-9]+' "$file"; then
    fail "Control Center surface bypasses shared typography roles: $file"
  fi
done

# Radios use their own panel. Only instantiate the embedded device list
# while a sound picker is visible.
for contract in \
  'ValoraState.showRadioPicker(' \
  'pickerActive: root.pickerMode === "output"' \
  'pickerActive: root.pickerMode === "input"' \
  'sourceComponent: ValoraDevicePicker {' \
  'active: root.pickerOpen'; do
  rg -Fq "$contract" "$quick" || fail "Quick controls lost device handling: $contract"
done
if rg -q 'passwordRequested|onPasswordRequested' "$control" "$quick"; then
  fail 'Control Center duplicates radio password entry'
fi
rg -q 'onPasswordRequested:' modules/valora/ValoraRadioPanel.qml ||
  fail 'Radio panel lost password focus handling'

# Extracted frame/action/media surfaces are presentation-only. System
# services and state transitions remain in the Control Center coordinator.
for presentation in "$control_header" "$control_footer" "$control_actions" "$control_media"; do
  if rg -n '^import qs\.modules\.valora\.(services|config)' "$presentation"; then
    fail "$presentation imported services/config instead of staying presentation-only"
  fi
  if rg -n 'Valora(Network|Bluetooth|Audio|Privacy|Performance|State|Session|Media|Notifications)\.' "$presentation"; then
    fail "$presentation bypasses Control Center coordinator ownership"
  fi
done
for contract in \
  'property bool mediaAvailable: false' \
  'property bool playing: false' \
  'property real progress: 0' \
  'signal seekRequested\(real ratio\)' \
  'signal openRequested\(\)' \
  'signal previousRequested\(\)' \
  'signal togglePlayingRequested\(\)' \
  'signal nextRequested\(\)' \
  'idleColor: ValoraTheme\.surfaceSubtle' \
  'showStateRail: false'; do
  rg -q "$contract" "$control_media" \
    || fail "Control Center media card lost presentation contract: ${contract}"
done
for contract in \
  'mediaAvailable: ValoraMedia\.available' \
  'playing: ValoraMedia\.isPlaying' \
  'progress: ValoraMedia\.progress' \
  'canSeek: ValoraMedia\.canSeek' \
  'hasDuration: ValoraMedia\.length > 0' \
  'onSeekRequested: ratio => ValoraMedia\.seekRatio\(ratio\)' \
  'onOpenRequested: ValoraState\.toggleSurface\("mediaOverlay"\)' \
  'onPreviousRequested: ValoraMedia\.previous\(\)' \
  'onTogglePlayingRequested: ValoraMedia\.togglePlaying\(\)' \
  'onNextRequested: ValoraMedia\.next\(\)'; do
  rg -q "$contract" "$control" \
    || fail "Control Center lost coordinator-owned media binding/action: ${contract}"
done

# The media tile follows the same material/typography contract and does
# not decode artwork or expose an active click target when media is absent.
for contract in \
  'surfaceRadius: ValoraTheme.radiusHero' \
  'idleBorderColor: ValoraTheme.borderFaint' \
  'hoverBorderColor: ValoraTheme.borderStrong' \
  'interactive: root.mediaAvailable' \
  'wallpaper: root.mediaAvailable && root.visible ? root.artUrl : ""' \
  'resolution: root.artSize * 2' \
  'Layout.maximumWidth: root.width * 0.36' \
  'trackHeight: 5' \
  'enabled: root.mediaAvailable && root.hasDuration && root.canSeek' \
  'onCommitted: ratio => root.seekRequested(ratio)' \
  'canTogglePlaying: root.canTogglePlaying' \
  'maximumLineCount: root.compact ? 1 : 2' \
  'enabled: root.mediaAvailable'; do
  rg -Fq "$contract" "$control_media" \
    || fail "Control Center media card lost the Valora Flow contract: $contract"
done
[[ "$(rg -Fc 'font.pixelSize: ValoraTheme.typeMicro' "$control_media")" == 4 ]] \
  || fail 'Control Center media metadata bypasses shared typography roles'
rg -Fq 'font.pixelSize: ValoraTheme.typeCaption' "$control_media" \
  || fail 'Control Center media subtitle bypasses shared typography roles'
rg -Fq 'font.pixelSize: ValoraTheme.typeBody' "$control_media" \
  || fail 'Control Center media title bypasses shared typography roles'


# Notifications remain readable at rest, and entry fades honor the shared
# low-motion and Gaming Mode policy, including hidden Control Center panels.
for contract in \
  'surfaceRadius: ValoraTheme.radiusHero' \
  'idleBorderColor: ValoraTheme.borderFaint' \
  'font.pixelSize: ValoraTheme.typeLabel' \
  'font.pixelSize: ValoraTheme.typeMicro' \
  'opacity: entered || !ValoraMotion.panelMotionEnabled || !root.visible ? 1 : 0' \
  'enabled: ValoraMotion.panelMotionEnabled && root.visible' \
  'showSheen: true'; do
  rg -Fq "$contract" "$notifications" \
    || fail "Notification Center lost legible low-motion glass: $contract"
done


# The Notification Center keeps notification-service ownership while sharing
# the same quiet glass material and compact list presentation.
for contract in \
  'idleColor: notifications.length .* ValoraTheme\.surfaceSubtle' \
  'showInnerRim: true' \
  'stateRailWidth: 2' \
  'delegate: Item[[:space:]]*\{' \
  'ValoraNotificationCard[[:space:]]*\{' \
  'compact: true' \
  'ValoraNotifications\.discardAllNotifications\(\)' \
  'ValoraNotifications\.markAllRead\(\)'; do
  rg -q "$contract" "$notifications" \
    || fail "Notification Center lost content-pair contract: ${contract}"
done

# Quick Controls: system toggles are confirmed async transactions, brightness
# has a non-clickable icon, while speaker/microphone icons keep real mute actions.
rg -q 'property bool iconEnabled:[[:space:]]*false' "$quick" \
  || fail 'Quick Controls lost explicit slider-icon interactivity'
rg -q 'title:[[:space:]]*qsTr\("Volume"\)' "$quick" \
  || fail 'Quick Controls lost volume row'
rg -q 'contextText:[[:space:]]*ValoraAudio\.sinkName' "$quick" \
  || fail 'Volume row lost current output context'
rg -q 'contextText:[[:space:]]*ValoraAudio\.sourceName' "$quick" \
  || fail 'Microphone row lost current input context'
rg -q 'readonly property bool tileBusy:' "$quick_tile" \
  || fail 'Quick Control tiles lost asynchronous busy state'
# Indefinite spinner animations should not defeat reduced-motion or Gaming
# policies, and the icon must return to an upright pose when work completes.
rg -Fq 'running: root.tileBusy && ValoraMotion.panelMotionEnabled && root.visible' "$quick_tile" \
  || fail 'Quick Control busy animation no longer respects motion/performance settings'
rg -Fq 'onStopped: busyIcon.rotation = 0' "$quick_tile" \
  || fail 'Quick Control spinner leaves completed action icons rotated'
for busy_binding in \
  'ValoraNetwork\.wifiBusy' \
  'ValoraPerformance\.busy' \
  'ValoraBluetooth\.busy' \
  'ValoraEasyEffects\.busy'; do
  rg -q "$busy_binding" "$quick_tile" \
    || fail "Quick Control busy state lost binding: ${busy_binding}"
done
rg -q 'readonly property bool tileError:' "$quick_tile" \
  || fail 'Quick Control tiles lost actionable error state'
for error_binding in \
  'ValoraNetwork\.wifiToggleError' \
  'ValoraPerformance\.lastError' \
  'ValoraBluetooth\.lastError' \
  'ValoraEasyEffects\.lastError'; do
  rg -q "$error_binding" "$quick_tile" \
    || fail "Quick Control error state lost binding: ${error_binding}"
done
rg -q 'ValoraPerformance\.toggleGameMode\(\)' "$quick_tile" \
  || fail 'Game Mode tile no longer invokes the performance service'
rg -q 'ValoraNetwork\.toggleWifi\(\)' "$quick_tile" \
  || fail 'Wi-Fi tile no longer invokes the transactional radio toggle'
rg -q 'root\.pickerRequested\("bluetooth"\)' "$quick_tile" \
  || fail 'Bluetooth tile no longer opens the inline device picker'
rg -q 'readonly property bool bluetoothMode:[[:space:]]*mode === "bluetooth"' "$device_picker" \
  || fail 'Device picker lost Bluetooth mode'
rg -q '^[[:space:]]*\? ValoraNetwork\.availableNetworks$' "$device_picker" \
  || fail 'Wi-Fi picker must expose all scanned networks'
rg -q '^[[:space:]]*\? ValoraBluetooth\.devices$' "$device_picker" \
  || fail 'Bluetooth picker no longer renders native device state'
rg -q 'function toggleDevice\(device\): void' "$bluetooth" \
  || fail 'Bluetooth service lost device connect/disconnect action'

# Hyprland 0.55+ performance IPC is the primary path. The legacy keyword path is
# retained only as a compatibility fallback and must not be used for probing.
rg -q '"hyprctl",[[:space:]]*"eval",[[:space:]]*root\.modernGameModeExpression' "$performance" \
  || fail 'Performance service lost Hyprland 0.55+ eval path'
rg -q 'getoption animations\.enabled' "$performance" \
  || fail 'Performance service lost modern animations.enabled probe'
rg -q 'signal gameModeApplied\(bool enabled\)' "$performance" \
  || fail 'Performance service lost confirmed apply signal'
rg -q 'root\.gameModeActive[[:space:]]*===[[:space:]]*root\.requestedGameMode' "$performance" \
  || fail 'Performance service no longer verifies applied state'

# Context Island owns compact transient feedback. Privacy always wins and stale
# volume/network events are coalesced rather than replayed after capture ends.
rg -q 'if \(root\.recording \|\| root\.camera \|\| root\.microphone\)' "$context" \
  || fail 'Context service lost privacy priority guard'
rg -q 'id:[[:space:]]*audioEventTimer' "$context" \
  || fail 'Context service lost coalesced audio events'
rg -q 'id:[[:space:]]*networkEventTimer' "$context" \
  || fail 'Context service lost coalesced network events'
rg -q 'onGameModeApplied\(enabled: bool\)' "$context" \
  || fail 'Context service no longer follows confirmed performance changes'
rg -q 'readonly property bool progressMode:' "$context_island" \
  || fail 'Context Island lost transient progress mode'
rg -q 'ValoraContext\.eventProgress' "$context_island" \
  || fail 'Context Island lost live event progress'
rg -q 'ValoraMedia\.progress' "$context_island" \
  || fail 'Context Island lost live media progress'

# Now Playing is visibly distinct from generic context: album artwork,
# readable central metadata and a dedicated right-hand transport target.
# Keep state ownership in the existing MPRIS service and don't retain images
# when the music capsule is hidden or another context takes priority.
for contract in \
  'readonly property bool albumArtAvailable: root.mediaMode' \
  'readonly property int modeMinimumWidth: root.mediaMode ? 320' \
  'id: mediaCover' \
  'source: root.albumArtAvailable && root.visible && root.hostActive ? ValoraMedia.artUrl : ""' \
  'sourceSize.width: 96' \
  'asynchronous: true' \
  'fillMode: Image.PreserveAspectCrop' \
  'ValoraMedia.isPlaying ? "pause" : "play_arrow"' \
  'ValoraMedia.canTogglePlaying' \
  'ValoraMedia.togglePlaying()' \
  'ValoraState.mediaOverlayOpen = true'; do
  rg -Fq "$contract" "$context_island" \
    || fail "Context Island lost its Now Playing layout: $contract"
done


# Compact Bar surfaces use the same soft Valora Flow material and leave
# no text smaller than 9px. TextMetrics must match their visible text.
rg -Fq 'surfaceRadius: Math.min(ValoraTheme.radiusHero, height / 2)' "$context_island" \
  || fail 'Context Island lost the shared rounded material'
rg -Fq 'showSheen: root.priorityMode || (!root.haloStyle && !root.chromaticBackground && !root.integratedBackground)' "$context_island" \
  || fail 'Context Island lost its context-sensitive glass catch-light policy'
[[ "$(rg -Fc 'font.pixelSize: ValoraTheme.typeLabel' "$context_island")" == 2 ]] \
  || fail 'Context Island title font and metrics differ'
[[ "$(rg -Fc 'font.pixelSize: ValoraTheme.typeMicro' "$context_island")" == 2 ]] \
  || fail 'Context Island detail font and metrics differ'
rg -Fq 'scale: root.morphMotionAllowed && recorderMouse.containsMouse' "$context_island" \
  || fail 'Context Island recorder icon animates during gaming/low-motion'
rg -Fq 'showInnerRim: true' "$systray" \
  || fail 'System tray lost shared soft hover rim'
rg -Fq 'hoverColor: ValoraTheme.surfaceSubtle' "$systray" \
  || fail 'System tray hover lost shared glass wash'
python3 - "$context_island" <<'PY'
from pathlib import Path
import re
import sys
source = Path(sys.argv[1]).read_text()
lines = source.splitlines()
for n, line in enumerate(lines):
    if not re.search(r"Behavior on [\w.]+\s*\{", line):
        continue
    remainder = line.split("{", 1)[1]
    guarded = "enabled: root.morphMotionAllowed" in remainder
    if not guarded and n + 1 < len(lines):
        guarded = lines[n + 1].strip() == "enabled: root.morphMotionAllowed"
    if not guarded:
        raise SystemExit(f"Context Island animation is not motion-gated at line {n + 1}")
PY


# Shared visuals and fallbacks should not create noisy generic icon requests.
rg -q 'ValoraAdaptiveIcon[[:space:]]*\{' "$systray" \
  || fail 'System tray lost adaptive icon rendering'
rg -q 'source\.indexOf\("\?"\)' "$adaptive_icon" \
  || fail 'Adaptive icon no longer strips provider fallback queries'
for generic in applications-system preferences-system preferences-desktop-theme multimedia-volume-control hwloc; do
  rg -q "name === \"${generic}\"" "$icon_resolver" \
    || fail "Icon resolver lost generic fallback: ${generic}"
done

# Keep the rest of the major visible surfaces on shared motion/components.
rg -q 'ValoraMotion\.' "$workspaces" || fail 'Workspaces lost shared motion'
rg -q 'ValoraMotion\.standard' "$notifications" || fail 'Notification Center lost shared motion'
rg -q 'id:[[:space:]]*cardTranslate' "$osd" || fail 'OSD lost runtime-safe translate target'
rg -q 'ValoraMotion\.' "$osd" || fail 'OSD lost shared motion'

# Reusable system surfaces must stay on shared theme/motion tokens and avoid
# stale active-property collisions or one-off legacy colors.
if rg -n '#24ffffff|shortDuration|mediumDuration' \
  "$control" "$control_header" "$control_footer" "$control_actions" "$control_media" \
  "$quick" "$quick_tile" "$notifications"; then
  fail 'current system surfaces reintroduced stale colors or motion aliases'
fi
if rg -n 'property bool active:[[:space:]]*false' \
  "$control_header" "$control_footer" "$control_actions" "$control_media" \
  "$quick" "$quick_tile" "$notifications"; then
  fail 'reusable system surfaces reintroduced an active-property collision'
fi

# Require the shared typography scale and legible text in both editors.
wallpaper_cinema='modules/valora/ValoraWallpaperCinema.qml'
for wallpaper_ui in "$wallpaper_studio" "$wallpaper_selector" "$wallpaper_cinema" modules/valora/ValoraWallpaperTransitions.qml; do
  if rg -n 'font\.pixelSize:[[:space:]]*[0-9]+' "$wallpaper_ui"; then
    fail "Wallpaper UI reintroduced hard-coded font sizes: $wallpaper_ui"
  fi
  roles=(typeBody typeClock)
  if [[ $wallpaper_ui == "$wallpaper_selector" ]]; then roles=(typeBody typeLabel typeTitle); fi
  if [[ $wallpaper_ui == "$wallpaper_cinema" ]]; then roles=(typeClock); fi
  if [[ $wallpaper_ui == "$wallpaper_selector" || $wallpaper_ui == "$wallpaper_cinema" ]]; then
    ! rg -q 'font\.pixelSize: ValoraTheme\.type(Tiny|Micro|Caption)' "$wallpaper_ui" \
      || fail "Keep gallery labels readable over the live desktop: $wallpaper_ui"
  fi
  for role in "${roles[@]}"; do
    rg -Fq "ValoraTheme.$role" "$wallpaper_ui" \
      || fail "Wallpaper UI no longer consumes shared typography role $role: $wallpaper_ui"
  done
done

# Device Picker and quick-control state semantics.
if rg -n 'font\.pixelSize:[[:space:]]*[0-9]+' "$device_picker"; then
  fail 'Device Picker reintroduced hard-coded font sizes'
fi
for role in typeTiny typeMicro typeCaption typeLabel; do
  rg -Fq "ValoraTheme.$role" "$device_picker" \
    || fail "Device Picker no longer consumes shared typography role: $role"
done
rg -Fq 'readonly property bool serviceAvailable:' "$quick_tile" \
  || fail 'Quick Control tile lost explicit backing-service availability'
rg -Fq 'readonly property string tileState:' "$quick_tile" \
  || fail 'Quick Control tile lost explicit state classification'
rg -Fq 'enabled: root.available && root.serviceAvailable && !root.tileBusy' "$quick_tile" \
  || fail 'Unavailable or busy Quick Control tile is still actionable'
rg -Fq 'opacity: root.serviceAvailable ? 1 : 0.62' "$quick_tile" \
  || fail 'Unavailable Quick Control lost its subdued icon'
rg -Fq 'visible: root.showMenu && !root.iconOnly && root.serviceAvailable' "$quick_tile" \
  || fail 'Unavailable Quick Control advertises an unusable detail button'
rg -Fq 'qsTr("Unavailable")' "$quick_tile" \
  || fail 'Unavailable EasyEffects state has no honest status label'
rg -Fq 'readonly property string statusMessage:' "$device_picker" \
  || fail 'Device Picker lost explicit loading/empty/error messaging'
rg -Fq 'root.busy || root.statusError || root.visibleEntries.length === 0' "$device_picker" \
  || fail 'Device Picker hides loading or error feedback when list is empty'
rg -Fq 'ValoraBluetooth.blocked ? qsTr("Adapter blocked")' "$device_picker" \
  || fail 'Bluetooth picker no longer distinguishes blocked adapter state'
rg -Fq 'qsTr("Saved · secured")' "$device_picker" \
  || fail 'Wi-Fi picker lost saved-network status'
rg -Fq 'qsTr("Paired · ready to connect")' "$device_picker" \
  || fail 'Bluetooth picker lost paired-device status'
rg -Fq 'qsTr("Disconnecting…")' "$device_picker" \
  || fail 'Bluetooth picker lost disconnecting feedback'

printf 'ui-polish-audit: animated glass Settings, dashboard Control Center, confirmed system transactions, priority-aware Context Island, shared controls and icon fallbacks are valid\n'
