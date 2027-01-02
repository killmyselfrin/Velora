// Only bounded EQ controls belong in portable profiles. An imported file
// may never select a physical output, start a service, or load a plugin path.
function sanitize(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)
            || !Array.isArray(value.gains) || value.gains.length !== 5
            || value.gains.some(gain => typeof gain !== "number" || !Number.isFinite(gain)
                || gain < -6 || gain > 6)
            || typeof value.balance !== "number" || !Number.isFinite(value.balance)
            || value.balance < -1 || value.balance > 1
            || typeof value.compressor !== "boolean")
        return null
    return {
        gains: value.gains.map(gain => Math.round(gain)),
        balance: Math.round(value.balance * 10) / 10,
        compressor: value.compressor
    }
}

// Peaking-biquad magnitude at the stated reference rate. Matches the
// native filter's Freq, Q=0.9 and dB gain settings. Headroom/balance are
// independent scalar gains, compression is time-varying.
function responseAt(gains, frequency, rate) {
    const bands = [80, 250, 1000, 3000, 8000]
    const w = 2 * Math.PI * frequency / rate
    const c1 = Math.cos(w), s1 = Math.sin(w)
    const c2 = Math.cos(2 * w), s2 = Math.sin(2 * w)
    let db = 0
    for (let i = 0; i < bands.length; ++i) {
        const gain = Number(gains[i]) || 0
        if (gain === 0 || bands[i] >= rate / 2) continue
        const w0 = 2 * Math.PI * bands[i] / rate
        const alpha = Math.sin(w0) / (2 * 0.9)
        const A = Math.pow(10, gain / 40)
        const b0 = 1 + alpha * A, b1 = -2 * Math.cos(w0), b2 = 1 - alpha * A
        const a0 = 1 + alpha / A, a1 = b1, a2 = 1 - alpha / A
        const nr = b0 + b1 * c1 + b2 * c2, ni = -b1 * s1 - b2 * s2
        const dr = a0 + a1 * c1 + a2 * c2, di = -a1 * s1 - a2 * s2
        db += 10 * Math.log10((nr * nr + ni * ni) / Math.max(1e-18, dr * dr + di * di))
    }
    return db
}

function responseCurve(gains) {
    const points = []
    // Logarithmic 20 Hz – 20 kHz horizontal scale; 101 actual response
    // samples at 48 kHz. No audio stream or recording is involved.
    for (let i = 0; i <= 100; ++i)
        points.push(responseAt(gains, 20 * Math.pow(1000, i / 100), 48000))
    return points
}
