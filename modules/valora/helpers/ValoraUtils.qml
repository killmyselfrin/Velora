pragma Singleton

import QtQuick

QtObject {
    function clampInt(value: var, minimum: int, maximum: int, fallback: int): int {
        const number = Number(value)
        if (!Number.isFinite(number))
            return Math.max(minimum, Math.min(maximum, fallback))
        return Math.round(Math.max(minimum, Math.min(maximum, number)))
    }
}
