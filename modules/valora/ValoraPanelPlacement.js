.pragma library

function verticalBar(height, surface, margin) {
    return {
        thickness: Math.max(48, Math.min(82, height + 18)),
        gap: surface === "hug" || surface === "panel"
            ? 0 : Math.max(0, Math.min(16, Math.round(margin / 3)))
    }
}

// Convert a physical edge inset to the local space of a centre-scaled canvas.
function railInset(margin, extent, scale) {
    return (margin - extent * (1 - scale) / 2) / scale
}

// Two rails can share the same height on opposite edges. On one edge they
// need room for both stacks and the gap, regardless of the saved zoom.
function fitRails(requested, balanced, width, height, firstWidth, firstHeight, secondWidth, secondHeight) {
    const gap = firstHeight > 0 && secondHeight > 0 ? 12 : 0
    const neededHeight = balanced ? Math.max(firstHeight, secondHeight) : firstHeight + secondHeight + gap
    const w1 = firstHeight > 0 ? firstWidth : 0
    const w2 = secondHeight > 0 ? secondWidth : 0
    const neededWidth = balanced ? w1 + w2 + gap : Math.max(w1, w2)
    return Math.min(requested, Math.max(1, width) / Math.max(1, neededWidth),
        Math.max(1, height) / Math.max(1, neededHeight))
}

// Logical coordinates. The layer-shell anchor places the window; retain the
// bar clearance separately from the visible gap between adjacent surfaces.
function systemPanel(screenWidth, screenHeight, vertical, barRight, barBottom, barHeight, extraInset) {
    const gap = 12
    const cross = vertical ? screenWidth : screenHeight
    const inset = Math.min(Math.max(0, extraInset), Math.max(0, cross - 260))
    const reserve = vertical ? Math.max(inset, verticalBar(barHeight, "panel", 0).thickness)
        : Math.max(inset, barHeight + 12)
    return {
        gap: gap,
        right: !vertical || barRight,
        bottom: !vertical && barBottom,
        width: Math.max(1, screenWidth - 2 * gap - (vertical ? reserve : 0)),
        height: Math.max(1, screenHeight - 2 * gap - (vertical ? 0 : reserve)),
        leftMargin: gap + (vertical && !barRight ? inset : 0),
        rightMargin: gap + (vertical && barRight ? inset : 0),
        topMargin: gap + (!vertical && !barBottom ? inset : 0),
        bottomMargin: gap + (!vertical && barBottom ? inset : 0),
        enterX: vertical ? (barRight ? 8 : -8) : 0,
        enterY: vertical ? 0 : (barBottom ? 8 : -8)
    }
}

// Use the same logical coordinates for the top bar and the launcher layer.
function horizontalBar(height, scale, surface) {
    const podHeight = Math.max(34, Math.min(64, Math.round(height * scale)))
    const outerGap = surface === "hug" || surface === "panel" ? 0 : 6
    const baseHeight = Math.max(40, podHeight + 2 * outerGap)
    const launcherStretch = Math.max(12, Math.round(podHeight * 0.32))
    // Layer-shell margins use integer logical pixels. Both surfaces meet on
    // a shared row, independent of the output scale and odd pod heights.
    const dockLine = Math.floor(outerGap + (baseHeight + podHeight) / 2) + launcherStretch
    return {
        podHeight: podHeight,
        outerGap: outerGap,
        baseHeight: baseHeight,
        launcherStretch: launcherStretch,
        launcherTop: dockLine
    }
}

// Use exactly the same integer edge for the island and launcher. Layer-shell
// positions are whole logical pixels; quantising the extension in both owners
// avoids a one-pixel seam at fractional compositor scale.
function launcherExtension(geometry, progress) {
    return Math.round(geometry.launcherStretch * Math.max(0, Math.min(1, progress)))
}

function launcherAttachmentTop(geometry, progress) {
    return geometry.launcherTop - geometry.launcherStretch + launcherExtension(geometry, progress)
}

function launcherCanDock(vertical, bottom, surface, preset, showBackground, centeredModules) {
    return !vertical && !bottom && surface !== "panel" && preset !== "halo"
        && preset !== "orbit" && showBackground && centeredModules.includes("context")
}

// Use the very same width and flare on both independent layer windows.
// Do not force a wider island into a narrower search card: the top corners
// need an actual shoulder and must remain visible outside the connection.
function launcherPanelWidth(requestedWidth, screenWidth, padding) {
    return Math.max(1, Math.min(requestedWidth, screenWidth - 2 * padding))
}

function centeredStart(screenWidth, width) {
    return Math.floor((screenWidth - width) / 2)
}

function launcherConnectionCenter(screenWidth, islandWidth, panelWidth) {
    return centeredStart(screenWidth, islandWidth) + islandWidth / 2
        - centeredStart(screenWidth, panelWidth)
}

function launcherCanJoin(islandWidth, panelWidth, panelRadius) {
    return islandWidth > 0 && panelWidth >= islandWidth + 2 * Math.max(2, panelRadius)
}

function launcherFlare(geometry, progress, islandWidth, panelWidth, panelRadius) {
    if (!launcherCanJoin(islandWidth, panelWidth, panelRadius)) return 0
    const extension = launcherExtension(geometry, progress)
    const amount = extension / geometry.launcherStretch
    // The curved bridge cannot enter the rounded outer corners.
    return Math.max(0, Math.min(20, extension * 1.4,
        (panelWidth - islandWidth) / 2 - panelRadius) * amount)
}

// A shared aspect-preserving canvas for wallpaper and actual desktop faces.
// The editor is a separate, unscaled surface; normalized saved placements
// remain in the full-size desktop coordinates. Small outputs use a bottom tray.
function desktopEditor(width, height, vertical, barRight, barBottom, barHeight, dockEnabled, dockHeight) {
    const gap = 14
    const left = gap + (vertical && !barRight ? barHeight + 26 : 0)
    const right = gap + (vertical && barRight ? barHeight + 26 : 0)
    const top = gap + (!vertical && !barBottom ? barHeight + 12 : 0)
    const bottom = gap + Math.max(!vertical && barBottom ? barHeight + 12 : 0,
        dockEnabled ? dockHeight + 8 : 0)
    const usableWidth = Math.max(1, width - left - right)
    const usableHeight = Math.max(1, height - top - bottom)
    // A wide, short output has room for a sidebar, not for two stacked
    // bands whose header and footer alone can consume the catalog.
    const short = usableHeight < 320
    const stacked = usableWidth < 660 && !(short && usableWidth >= 420)
    const panelWidth = stacked ? usableWidth : Math.min(320, Math.max(short ? 248 : 232, Math.round(usableWidth * 0.24)))
    const minimumCanvasHeight = Math.min(72, Math.max(1, Math.round(usableHeight * 0.24)))
    const panelHeight = stacked ? Math.max(1, Math.min(200, usableHeight - gap - minimumCanvasHeight,
        Math.max(110, Math.round(usableHeight * 0.47)))) : usableHeight
    const viewWidth = Math.max(1, usableWidth - (stacked ? 0 : panelWidth + gap))
    const viewHeight = Math.max(1, usableHeight - (stacked ? panelHeight + gap : 0))
    const scale = Math.min(1, viewWidth / Math.max(1, width), viewHeight / Math.max(1, height))
    return {
        stacked: stacked,
        scale: scale,
        x: left + (viewWidth - width * scale) / 2,
        y: top + (viewHeight - height * scale) / 2,
        panelX: stacked ? left : left + viewWidth + gap,
        panelY: stacked ? top + viewHeight + gap : top,
        panelWidth: panelWidth,
        panelHeight: panelHeight
    }
}

// The source is expressed in output-local logical pixels, so the same
// calculation also works for fractional scaling and non-primary monitors.
// Ignore the compositor's exclusive-zone inset only for this known anchor.
function controlDockLimits(screenWidth, screenHeight, anchor) {
    const gap = Math.min(12, Math.max(0, Math.floor((Math.min(screenWidth, screenHeight) - 1) / 2)))
    const vertical = anchor.edge === "left" || anchor.edge === "right"
    const cross = vertical ? screenWidth : screenHeight
    const clearance = Math.max(0, Number(anchor.clearance) || 0)
    const inset = Math.min(Math.max(0, cross - gap - 1), Math.round(clearance) + 2)
    return {
        gap: gap,
        inset: inset,
        width: Math.max(1, screenWidth - (vertical ? inset + gap : 2 * gap)),
        height: Math.max(1, screenHeight - (vertical ? 2 * gap : inset + gap))
    }
}

function controlDockPanel(screenWidth, screenHeight, anchor, panelWidth, panelHeight) {
    const limits = controlDockLimits(screenWidth, screenHeight, anchor)
    const vertical = anchor.edge === "left" || anchor.edge === "right"
    const right = anchor.edge === "right"
    const bottom = anchor.edge === "bottom"
    const extent = Math.max(1, Math.min(vertical ? limits.height : limits.width,
        vertical ? panelHeight : panelWidth))
    const axis = vertical ? screenHeight : screenWidth
    const coordinate = Number(anchor.center)
    const mid = Number.isFinite(coordinate) ? coordinate : axis / 2
    const minimum = Math.min(limits.gap, Math.max(0, axis - extent))
    const maximum = Math.max(minimum, axis - extent - limits.gap)
    const start = Math.round(Math.max(minimum, Math.min(maximum, mid - extent / 2)))
    return {
        attached: true,
        width: limits.width,
        height: limits.height,
        right: right,
        bottom: bottom,
        leftMargin: vertical ? limits.inset : start,
        rightMargin: right ? limits.inset : limits.gap,
        topMargin: vertical ? start : limits.inset,
        bottomMargin: bottom ? limits.inset : limits.gap,
        anchorPosition: Math.max(0, Math.min(extent, mid - start)),
        enterX: vertical ? (right ? 8 : -8) : 0,
        enterY: vertical ? 0 : (bottom ? 8 : -8)
    }
}
