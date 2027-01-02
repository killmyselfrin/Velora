#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() { printf 'welcome-boundary-audit: %s\n' "$*" >&2; exit 1; }

startup='modules/valora/ValoraStartupState.qml'
intro='modules/valora/ValoraIntro.qml'
scene='modules/valora/ValoraIntroScene.qml'
family='panelFamilies/ValoraFamily.qml'
i18n='modules/valora/config/ValoraLocale.qml'
[[ -s "$startup" && -s "$intro" && -s "$scene" ]] || fail 'standalone startup intro files are missing'
rg -Fq 'singleton ValoraStartupState 1.0 ValoraStartupState.qml' modules/valora/qmldir || fail 'startup coordinator is not registered'
rg -Fq 'ValoraIntro 1.0 ValoraIntro.qml' modules/valora/qmldir || fail 'intro surface is not registered'
rg -Fq 'ValoraIntroScene 1.0 ValoraIntroScene.qml' modules/valora/qmldir || fail 'entry scene is not registered'
rg -Fq 'sourceComponent: ValoraIntroScene {' "$intro" || fail 'entry scene is not used by the native window'
rg -Fq 'active: window.visible' "$intro" || fail 'entry scene remains resident after dismissal'
rg -Fq 'onDismissed: if (window.visible && !ValoraState.screenLocked)' "$intro" || fail 'entry can consume a locked or absent screen'
rg -Fq 'ValoraMotion.panelTransformEnabled' "$startup" || fail 'automatic startup ignores reduced motion'
rg -Fq 'ValoraWallpapers.generatedVideoPosterUrl(wallpaperPath)' "$intro" || fail 'intro starts an additional wallpaper decoder or omits video still'
rg -Fq 'ValoraPanelLoader { component: ValoraIntro {} }' "$family" || fail 'intro is not mounted at shell level'
rg -Fq 'root.waitingForUnlock = true' "$startup" || fail 'startup does not defer while the session is locked'
rg -Fq 'root.presentIntroOrContinue()' "$startup" || fail 'startup does not resume its intro decision after unlock'
rg -Fq 'root.introSeen = true' "$startup" || fail 'intro completion is not persisted'
rg -Fq 'root.persist()' "$startup" || fail 'intro preference changes are not persisted'
rg -Fq 'if (!root.stateDirectoryReady)' "$startup" || fail 'startup state load can race directory creation'
rg -Fq 'WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None' "$intro" || fail 'intro does not scope keyboard focus to its visible lifetime'
rg -Fq '!ValoraStartupState.introVisible' modules/valora/ValoraSurfaceRouter.qml || fail 'language picker can compete with startup intro'
rg -Fq 'root.ready = true' "$i18n" || fail 'localization readiness is not published'
if rg -ni '(<script|ShaderEffect|Infinite|https?://|MediaPlayer)' "$intro" "$scene"; then
  fail 'startup intro must stay local, finite and shader-free'
fi
rg -Fq 'onClicked: root.dismiss()' "$scene" || fail 'intro cannot be dismissed by click'
rg -Fq 'Keys.onPressed:' "$scene" || fail 'intro cannot be dismissed by key'
if sed -n '/id: entrance/,/id: exit/p' "$scene" | rg -q 'finishIntro|dismiss\(|exit\.start|finishDismissal'; then
  fail 'intro exits on its own after the reveal'
fi
rg -Fq 'Click or press any key to continue' "$scene" || fail 'intro skip hint is missing'
rg -Fq '!ValoraLocale.ready' "$startup" || fail 'intro must wait for localization'
rg -Fq 'ValoraDesktopVelaWidget' "$scene" || fail 'missing animated butterfly'
if rg 'ValoraWelcome|ValoraOnboarding|welcomeOpen' "$family" "$startup" modules/valora/{qmldir,ValoraSurfaceRegistry.qml}; then
  fail 'retired setup wizard can still be opened'
fi
echo 'welcome-boundary-audit: finite, wallpaper-aware native entry; reduced motion, focus and lock contracts preserved'
