import QtQuick
import QtTest

import "../js/rate.js" as Rate

TestCase {
    name: "Rate"

    function test_selectInterfacePrefersConfigured() {
        compare(Rate.selectInterface(["enp1s0", "wg0"], "wg0"), "wg0");
    }

    function test_selectInterfaceFallsBackToDefaultRoute() {
        compare(Rate.selectInterface(["enp1s0", "wg0"], ""), "enp1s0");
        compare(Rate.selectInterface([], ""), "");
        compare(Rate.selectInterface(undefined, undefined), "");
    }

    function test_countersForFindsInterface() {
        const devices = [
            { name: "enp1s0", rx: 100, tx: 200 },
            { name: "wg0", rx: 300, tx: 400 }
        ];
        compare(Rate.countersFor(devices, "wg0").rx, 300);
        compare(Rate.countersFor(devices, "wg0").tx, 400);
        compare(Rate.countersFor(devices, "missing"), null);
        compare(Rate.countersFor(devices, ""), null);
    }

    function test_computeRates() {
        const rates = Rate.computeRates({ rx: 1000, tx: 500 }, { rx: 3048, tx: 1524 }, 2);
        compare(rates.download, 1024);
        compare(rates.upload, 512);
    }

    function test_computeRatesFirstSampleIsZero() {
        const rates = Rate.computeRates(null, { rx: 1000, tx: 500 }, 1);
        compare(rates.download, 0);
        compare(rates.upload, 0);
    }

    function test_computeRatesCounterReset() {
        const rates = Rate.computeRates({ rx: 1000, tx: 500 }, { rx: 10, tx: 5 }, 1);
        compare(rates.download, 0);
        compare(rates.upload, 0);
    }

    function test_computeRatesRejectsBadElapsed() {
        compare(Rate.computeRates({ rx: 1, tx: 1 }, { rx: 2, tx: 2 }, 0), null);
        compare(Rate.computeRates({ rx: 1, tx: 1 }, { rx: 2, tx: 2 }, NaN), null);
        compare(Rate.computeRates(null, null, 1), null);
    }

    function test_formatRateUnits() {
        compare(Rate.formatRate(0, ","), "0 B/s");
        compare(Rate.formatRate(999, ","), "999 B/s");
        compare(Rate.formatRate(1024, ","), "1,0 KiB/s");
        compare(Rate.formatRate(1024 * 1024, ","), "1,0 MiB/s");
        compare(Rate.formatRate(1024 * 1024 * 1024, ","), "1,0 GiB/s");
    }

    function test_formatRateRoundsAcrossUnits() {
        compare(Rate.formatRate(1023.96 * 1024, ","), "1,0 MiB/s");
        compare(Rate.formatRate(44.5 * 1024, ","), "44,5 KiB/s");
        compare(Rate.formatRate(44.5 * 1024, "."), "44.5 KiB/s");
    }

    function test_formatRateRejectsGarbage() {
        compare(Rate.formatRate(-5, ","), "0 B/s");
        compare(Rate.formatRate("nope", ","), "0 B/s");
        compare(Rate.formatRate(undefined, ","), "0 B/s");
    }

    function test_formatRateFixedUnits() {
        compare(Rate.formatRate(1000, ",", "KB/s"), "1,0 KB/s");
        compare(Rate.formatRate(1000 * 1000, ",", "MB/s"), "1,0 MB/s");
        compare(Rate.formatRate(1024, ",", "KiB/s"), "1,0 KiB/s");
        compare(Rate.formatRate(2 * 1024 * 1024, ",", "MiB/s"), "2,0 MiB/s");
        compare(Rate.formatRate(1500, ",", "B/s"), "1500 B/s");
        compare(Rate.formatRate(125000, ",", "Mbps"), "1,00 Mbps");
        compare(Rate.formatRate(125000000, ".", "Gbps"), "1.00 Gbps");
        compare(Rate.formatRate(250000, ",", "Mbps"), "2,00 Mbps");
        compare(Rate.formatRate(125, ",", "kbps"), "1,00 kbps");
    }

    function test_formatRateFixedUnitsDoNotRescale() {
        // 5 MiB/s stays in MB/s or KiB/s, it does not jump to a bigger unit.
        const fiveMiB = 5 * 1024 * 1024;
        compare(Rate.formatRate(fiveMiB, ",", "MB/s"), "5,2 MB/s");
        compare(Rate.formatRate(fiveMiB, ",", "KiB/s"), "5120,0 KiB/s");
        compare(Rate.formatRate(0, ",", "Mbps"), "0,00 Mbps");
    }

    function test_formatRateUnknownSettingFallsBackToAuto() {
        compare(Rate.formatRate(1024, ",", "bogus"), "1,0 KiB/s");
        compare(Rate.formatRate(1024, ",", undefined), "1,0 KiB/s");
    }
}
