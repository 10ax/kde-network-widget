.pragma library

// Pure sample handling. Kept free of i18n and of any Qt object so the unit
// tests in contents/tests can load it under qmltestrunner.

// "auto" ladder: binary, rescales as the value grows.
var UNITS = ["B/s", "KiB/s", "MiB/s", "GiB/s", "TiB/s"];

// Fixed units: bytes per displayed unit and decimals. Bit units are decimal
// (1 kbps = 1000 bit/s = 125 B/s), like speedtest.net shows them.
var FIXED_UNITS = {
    "B/s": { bytesPerUnit: 1, decimals: 0 },
    "KiB/s": { bytesPerUnit: 1024, decimals: 1 },
    "MiB/s": { bytesPerUnit: 1024 * 1024, decimals: 1 },
    "GiB/s": { bytesPerUnit: 1024 * 1024 * 1024, decimals: 1 },
    "KB/s": { bytesPerUnit: 1000, decimals: 1 },
    "MB/s": { bytesPerUnit: 1000 * 1000, decimals: 1 },
    "GB/s": { bytesPerUnit: 1000 * 1000 * 1000, decimals: 1 },
    "kbps": { bytesPerUnit: 125, decimals: 2 },
    "Mbps": { bytesPerUnit: 125000, decimals: 2 },
    "Gbps": { bytesPerUnit: 125000000, decimals: 2 }
};

// The configured interface wins; otherwise the first default route. Summing
// every interface is deliberately not an option: VPN and container traffic is
// counted twice that way.
function selectInterface(routes, configured) {
    var wanted = String(configured === undefined || configured === null ? "" : configured).trim();
    if (wanted.length > 0) {
        return wanted;
    }
    if (!Array.isArray(routes) || routes.length === 0) {
        return "";
    }
    return String(routes[0]);
}

function countersFor(devices, iface) {
    if (!Array.isArray(devices) || typeof iface !== "string" || iface.length === 0) {
        return null;
    }
    for (var i = 0; i < devices.length; ++i) {
        var entry = devices[i];
        if (!entry || entry.name !== iface) {
            continue;
        }
        var rx = Number(entry.rx);
        var tx = Number(entry.tx);
        if (!isFinite(rx) || !isFinite(tx)) {
            return null;
        }
        return { rx: rx, tx: tx };
    }
    return null;
}

// Returns null when there is nothing to compare against or the time delta is
// unusable, and zeros when a counter went backwards (the interface was
// re-created, so the next sample starts a new window).
function computeRates(previousCounters, currentCounters, elapsedSeconds) {
    if (!currentCounters) {
        return null;
    }
    var seconds = Number(elapsedSeconds);
    if (!isFinite(seconds) || seconds <= 0) {
        return null;
    }
    if (!previousCounters) {
        return { download: 0, upload: 0 };
    }
    var received = Number(currentCounters.rx) - Number(previousCounters.rx);
    var sent = Number(currentCounters.tx) - Number(previousCounters.tx);
    if (!isFinite(received) || !isFinite(sent)) {
        return null;
    }
    if (received < 0 || sent < 0) {
        return { download: 0, upload: 0 };
    }
    return { download: received / seconds, upload: sent / seconds };
}

function withSeparator(text, decimalSeparator) {
    return decimalSeparator ? text.replace(".", decimalSeparator) : text;
}

function formatRate(bytesPerSecond, decimalSeparator, unitSetting) {
    var value = Number(bytesPerSecond);
    if (!isFinite(value) || value <= 0) {
        value = 0;
    }

    var setting = String(unitSetting === undefined || unitSetting === null ? "auto" : unitSetting);
    var fixed = FIXED_UNITS[setting];
    if (fixed) {
        var fixedText = (value / fixed.bytesPerUnit).toFixed(fixed.decimals);
        return withSeparator(fixedText, decimalSeparator) + " " + setting;
    }

    var unit = 0;
    var text;
    // Loop on the rounded text, not the raw value: 1023.96 KiB rounds to
    // "1024.0" and must still show up as 1.0 MiB.
    for (;;) {
        text = value.toFixed(unit === 0 ? 0 : 1);
        if (Number(text) < 1024 || unit === UNITS.length - 1) {
            break;
        }
        value /= 1024;
        unit += 1;
    }
    return withSeparator(text, decimalSeparator) + " " + UNITS[unit];
}
