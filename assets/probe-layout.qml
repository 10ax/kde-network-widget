import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

import "../contents/ui"

// Offscreen geometry probe, no display needed:
//
//   QT_QPA_PLATFORM=offscreen qml6 assets/probe-layout.qml
//
// It reproduces the font maths of the compact representation for plausible
// panel heights and prints whether the two rows actually fit. Numbers beat
// eyeballing a 16 px readout.
Item {
    id: root

    width: 400
    height: 200

    FontMetrics {
        id: preferredMetrics
        font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.78)
    }

    readonly property real lineRatio: preferredMetrics.font.pixelSize > 0
        ? preferredMetrics.lineSpacing / preferredMetrics.font.pixelSize
        : 1.4

    Component {
        id: rowComponent
        SpeedRow {}
    }

    function measure(slotHeight) {
        const pixelSize = Math.max(7, Math.min(preferredMetrics.font.pixelSize,
                                              Math.floor((slotHeight - 2) / 2 / root.lineRatio)));
        const top = rowComponent.createObject(root, { pixelSize: pixelSize, valueText: "44,5 KiB/s" });
        const bottom = rowComponent.createObject(root, { pixelSize: pixelSize, valueText: "1023,9 MiB/s" });
        const used = top.implicitHeight + bottom.implicitHeight;
        const width = Math.ceil(top.implicitWidth);
        console.log("slot=" + slotHeight
                    + " px=" + pixelSize
                    + " rows=" + Math.round(used)
                    + " fits=" + (used <= slotHeight)
                    + " width=" + width);
        top.destroy();
        bottom.destroy();
    }

    Component.onCompleted: {
        console.log("gridUnit=" + Kirigami.Units.gridUnit + " preferredPx=" + preferredMetrics.font.pixelSize
                    + " ratio=" + root.lineRatio.toFixed(3));
        [28, 32, 34, 38, 44, 48].forEach(root.measure);
        Qt.quit();
    }
}
