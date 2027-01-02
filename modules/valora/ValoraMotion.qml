pragma Singleton

import QtQuick
import Quickshell.Services.UPower
import qs.modules.valora.services
import qs.modules.valora.config

QtObject {
    id: root

    // One motion language for the entire shell. The persisted Style Studio
    // scale stays authoritative; Scenes only apply a temporary cadence factor
    // and never rewrite the user's motion preference.
    readonly property real motionScale: ValoraTheme.motionScale
    readonly property string sceneMotionHint: String(ValoraScenes.activePolicy?.motionHint ?? "balanced")
    readonly property real sceneDurationFactor: sceneMotionHint === "fast" ? 0.72
        : sceneMotionHint === "quiet" ? 0.82
        : 1.0
    readonly property bool enabled: motionScale > 0.001

    // Transform motion is intentionally stricter than color/opacity motion.
    // Scale and translation force more scene-graph work on translucent shell
    // surfaces, so the reduced-motion end of Style Studio disables those
    // transforms while still allowing cheap visual feedback to remain useful.
    // Scene cadence does not alter this threshold; Gaming's Game Mode remains
    // responsible for disabling expensive transforms where appropriate.
    readonly property bool conserving: UPower.onBattery && UPower.displayDevice.ready
        && UPower.displayDevice.percentage <= 0.20
    readonly property bool transformMotionEnabled: motionScale > 0.05 && ValoraTheme.motionAmount > 0.001
        && !conserving && !ValoraPerformance.gameModeActive

    readonly property int micro: Math.max(0, Math.round(ValoraTheme.animationFast * sceneDurationFactor))
    readonly property int standard: Math.max(0, Math.round(ValoraTheme.animationDuration * sceneDurationFactor))
    readonly property int relaxed: Math.max(0, Math.round(ValoraTheme.animationSlow * sceneDurationFactor))
    readonly property int enter: Math.max(0, Math.round(ValoraTheme.animationSlow * 1.08 * sceneDurationFactor))

    // Small cadence used by Settings and other dense surfaces. Keep the delay
    // short enough that staggered content still feels immediate rather than
    // theatrical. It scales with the user's persisted motion preference and
    // the temporary Scene cadence.
    // Primary shell panels share one open/close cadence and hold lifetime.
    // Animation is opt-out for low-motion preferences and active Game Mode.
    // Only opacity is animated by default; small translations stay disabled
    // when reducing motion so translucent full-screen surfaces remain cheap.
    readonly property bool panelMotionEnabled: enabled && !ValoraPerformance.gameModeActive
    readonly property bool panelTransformEnabled: transformMotionEnabled && !ValoraPerformance.gameModeActive
    readonly property int panelEnterDuration: panelMotionEnabled ? standard : 0
    readonly property int panelExitDuration: panelMotionEnabled
        ? Math.max(0, Math.round(standard * 0.70))
        : 0
    readonly property int panelHoldDuration: panelExitDuration > 0 ? panelExitDuration + 24 : 1

    readonly property int staggerStep: Math.max(0, Math.round(22 * motionScale * sceneDurationFactor))
    readonly property int selectionTravel: Math.max(1, Math.round(standard * 1.08))

    // Compatibility aliases used by larger surfaces. Keeping these aliases here
    // prevents individual components from inventing their own timing language.
    readonly property int shortDuration: micro
    readonly property int mediumDuration: standard
    readonly property int longDuration: relaxed

    readonly property int easeStandard: Easing.OutCubic
    readonly property int easeEmphasized: Easing.OutQuart
    readonly property int easeEnter: Easing.OutQuart
    readonly property int easeExit: Easing.InCubic

    // Amplitude is independent of duration. A quiet scene softens motion
    // without modifying the persisted style or changing hit target geometry.
    readonly property real strength: transformMotionEnabled
        ? ValoraTheme.motionAmount * (sceneMotionHint === "quiet" ? 0.55 : 1) : 0
    // Qt integrates SpringAnimation in fixed steps. Keep the system damped
    // on short durations as well as when the target reverses mid-flight.
    // Neutral tuning (100% spring, 50% inertia) exactly preserves the previous
    // response and damping. Higher inertia decreases damping, but the
    // bounded values keep even fast repeated selections convergent.
    readonly property real springTuning: Math.max(0.65, Math.min(1.35, Number(ValoraConfig.style.motionSpring ?? 1.0)))
    readonly property real inertiaTuning: Math.max(0, Math.min(1, Number(ValoraConfig.style.motionInertia ?? 0.5)))
    readonly property real baseResponse: Math.max(0.13, Math.min(0.47, 0.24 * Math.pow(150 / Math.max(1, standard), 2)))
    readonly property real response: Math.max(0.10, Math.min(0.60, baseResponse * springTuning))
    readonly property real resistance: Math.max(0.45, Math.min(0.98,
        (1.58 * Math.sqrt(response) + (1 - strength) * 0.12) * (1.2 - 0.4 * inertiaTuning)))
    readonly property real pressScale: 1 - 0.032 * strength
    readonly property real softPressScale: 1 - 0.016 * strength
    readonly property real hoverScale: 1 + 0.01 * strength
    readonly property real subtleHoverScale: 1 + 0.004 * strength

    readonly property real disabledOpacity: 0.42
}
