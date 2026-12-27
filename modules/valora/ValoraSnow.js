.pragma library

// Local coordinates follow the long axis of the bar. Each output owns its
// small field. The pointer clears every sample along its path, even if a
// fast gesture skips frames or the bar is running in reduced-motion mode.
function field(length, depth) {
    const count = Math.min(640, Math.max(2, Math.ceil(length / 5)))
    const drift = []
    for (let i = 0; i <= count; ++i)
        drift.push(1.7 + 0.7 * Math.cos(i * 0.37) + 0.52 * Math.cos(i * 0.83))
    const flakes = []
    for (let i = 0; i < Math.min(126, Math.ceil(length / 21)); ++i)
        flakes.push({x: Math.random() * length, y: Math.random() * depth,
            speed: 9 + Math.random() * 18, radius: 0.48 + Math.random() * 0.85, phase: Math.random() * 6.28})
    return {length: length, depth: depth, step: length / count, drift: drift, flakes: flakes,
        spray: [], cursor: -1, time: 0}
}

function sweep(f, x, motion) {
    const previous = f.cursor < 0 ? x : f.cursor
    f.cursor = x
    const radius = 30
    const from = Math.max(0, Math.floor((Math.min(previous, x) - radius) / f.step))
    const to = Math.min(f.drift.length - 1, Math.ceil((Math.max(previous, x) + radius) / f.step))
    for (let i = from; i <= to; ++i) {
        const pos = i * f.step
        const dist = Math.max(0, Math.min(previous, x) - pos, pos - Math.max(previous, x))
        const keep = Math.min(1, Math.pow(dist / radius, 3))
        if (motion && keep < 0.5 && f.drift[i] > 1 && f.spray.length < 36) {
            f.spray.push({x: pos, y: f.depth - f.drift[i], life: 0.26 + Math.random() * 0.26,
                vx: Math.sign(x - previous) * 28 + Math.random() * 50 - 25,
                vy: -22 - Math.random() * 39})
        }
        f.drift[i] *= keep
    }
}

function advance(f, elapsed, vertical) {
    const dt = Math.max(0, Math.min(0.09, elapsed))
    f.time += dt
    for (let i = 0; i < f.drift.length; ++i) {
        const x = i * f.step
        const max = 2.45 + 0.72 * Math.cos(i * 0.37) + 0.64 * Math.cos(i * 0.83)
        if (f.cursor < 0 || Math.abs(f.cursor - x) > 24)
            f.drift[i] += (max - f.drift[i]) * dt * 0.1
    }
    for (const flake of f.flakes) {
        const wave = Math.sin(f.time * 2 + flake.phase)
        flake.x = (flake.x + (vertical ? flake.speed : 3 + wave * 6) * dt + f.length) % f.length
        flake.y += (vertical ? 3 + wave * 2 : flake.speed) * dt
        const i = Math.round(flake.x / f.step)
        if (flake.y > f.depth - f.drift[i]) {
            if (f.cursor < 0 || Math.abs(f.cursor - flake.x) > 24)
                f.drift[i] = Math.min(4.5, f.drift[i] + flake.radius * 0.45)
            flake.y = -2
            flake.x = Math.random() * f.length
        }
    }
    for (let i = f.spray.length - 1; i >= 0; --i) {
        const s = f.spray[i]
        s.life -= dt
        s.x += s.vx * dt
        s.y += s.vy * dt
        s.vy += 152 * dt
        if (s.life < 0 || s.y > f.depth) f.spray.splice(i, 1)
    }
}
