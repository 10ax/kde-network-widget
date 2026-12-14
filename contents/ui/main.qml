pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid

import "../js/rate.js" as Rate

PlasmoidItem {
    id: root

    readonly property string helperPath: decodeURIComponent(
        String(Qt.resolvedUrl("../scripts/net-speed-sample")).replace(/^file:\/\//, ""))

    // Clamped on read: the config file is user-editable and the executable
    // engine has a 1 s minimum polling interval of its own.
    readonly property int pollInterval: {
        const value = Number.parseInt(Plasmoid.configuration.pollInterval, 10);
        // 1000 is the executable engine's own floor: a faster timer only asks
        // for a run that gets coalesced anyway.
        return Number.isFinite(value) ? Math.max(1000, Math.min(5000, value)) : 1000;
    }
    readonly property string wantedInterface: String(Plasmoid.configuration.interface || "").trim()
    readonly property string unitSetting: String(Plasmoid.configuration.unit || "auto")
    readonly property string suffixMode: {
        const value = String(Plasmoid.configuration.suffix || "none");
        return ["none", "arrows", "letters"].indexOf(value) !== -1 ? value : "none";
    }
    readonly property string downloadSuffix: root.suffixMode === "arrows" ? "↓" : (root.suffixMode === "letters" ? "D" : "")
    readonly property string uploadSuffix: root.suffixMode === "arrows" ? "↑" : (root.suffixMode === "letters" ? "U" : "")
    readonly property bool uploadOnTop: String(Plasmoid.configuration.topRow || "download") === "upload"

    // Row order follows topRow; the marker and colour travel with the value.
    readonly property string topText: root.uploadOnTop ? root.uploadText : root.downloadText
    readonly property string bottomText: root.uploadOnTop ? root.downloadText : root.uploadText
    readonly property string topSuffix: root.uploadOnTop ? root.uploadSuffix : root.downloadSuffix
    readonly property string bottomSuffix: root.uploadOnTop ? root.downloadSuffix : root.uploadSuffix
    readonly property color topColor: root.uploadOnTop ? root.uploadColor : root.downloadColor
    readonly property color bottomColor: root.uploadOnTop ? root.downloadColor : root.uploadColor

    // speedtest.net accent colours: teal for download, violet for upload.
    readonly property color downloadColor: "#00c8b3"
    readonly property color uploadColor: "#9d5cf5"

    // Qt.locale().decimalPoint, not a hardcoded comma: the readout is numbers,
    // and numbers follow the locale.
    readonly property string decimalSeparator: Qt.locale().decimalPoint

    property real downloadRate: 0
    property real uploadRate: 0
    property string activeInterface: ""
    property string errorText: ""
    property var previousCounters: null
    property string previousInterface: ""
    property real previousStamp: 0

    readonly property string downloadText: Rate.formatRate(root.downloadRate, root.decimalSeparator, root.unitSetting)
    readonly property string uploadText: Rate.formatRate(root.uploadRate, root.decimalSeparator, root.unitSetting)

    toolTipMainText: root.errorText.length > 0 ? i18n("Network speed unavailable") : i18n("Network speed")
    toolTipSubText: {
        if (root.errorText.length > 0) {
            return root.errorText;
        }
        const iface = root.activeInterface.length > 0 ? root.activeInterface : i18n("no interface");
        return i18n("↓ %1 · ↑ %2 on %3, every %4 s",
                    root.downloadText, root.uploadText, iface, Math.round(root.pollInterval / 1000));
    }

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    function refresh() {
        // No per-poll cache-buster in the source name: the executable engine
        // re-runs a known source after its minimum interval, and a unique name
        // per poll leaves one container behind each time.
        executableEngine.connectSource(shellQuote(root.helperPath));
    }

    function consumeSample(output, exitCode) {
        if (exitCode !== 0 || output.length === 0) {
            root.errorText = i18n("The sampler did not run (exit code %1)", exitCode);
            return;
        }

        let sample;
        try {
            sample = JSON.parse(output);
        } catch (error) {
            root.errorText = i18n("The sampler printed something that is not JSON");
            return;
        }

        if (!sample || sample.ok !== true) {
            root.errorText = i18n("The sampler could not read the counters: %1",
                                  sample && sample.error ? sample.error : i18n("unknown reason"));
            return;
        }

        const iface = Rate.selectInterface(sample.routes, root.wantedInterface);
        const counters = Rate.countersFor(sample.dev, iface);
        if (!counters) {
            root.errorText = iface.length === 0
                ? i18n("No default route: choose an interface in the widget settings")
                : i18n("No traffic counters for %1", iface);
            return;
        }

        // A different interface is a different counter: start a new window
        // instead of reporting its total as this second's traffic.
        if (iface !== root.previousInterface) {
            root.previousCounters = null;
            root.previousInterface = iface;
        }

        // The helper stamps the read itself; Date.now() would add the helper's
        // spawn latency to the window and skew the rate.
        const stamped = Number(sample.now);
        const now = Number.isFinite(stamped) && stamped > 0 ? stamped : Date.now();
        const rates = Rate.computeRates(root.previousCounters, counters, (now - root.previousStamp) / 1000);
        if (rates) {
            root.downloadRate = rates.download;
            root.uploadRate = rates.upload;
        }
        root.previousCounters = counters;
        root.previousStamp = now;
        root.activeInterface = iface;
        root.errorText = "";
    }

    P5Support.DataSource {
        id: executableEngine

        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            executableEngine.disconnectSource(sourceName);
            root.consumeSample(String(data.stdout || "").trim(), Number(data["exit code"]));
        }
    }

    Timer {
        interval: root.pollInterval
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Two rows, one above the other. No Text.Fit anywhere: the width is
    // measured from a sample string with the same font, so the text cannot
    // outgrow its box the way the Color Grid face does.
    //
    // The panel lays applets out in a Qt Quick Layout, so the size has to be
    // declared through Layout.* as well: implicit size alone leaves the applet
    // with a slot but no height to paint into (measured: blank slot in the
    // panel, no QML error anywhere).
    compactRepresentation: Item {
        id: compact

        FontMetrics {
            id: preferredMetrics
            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.78)
        }

        // lineSpacing/pixelSize for this theme font (1.36 on Breeze, not the 1.2
        // a guess would use), so two rows actually fit the slot.
        readonly property real lineRatio: preferredMetrics.font.pixelSize > 0
            ? preferredMetrics.lineSpacing / preferredMetrics.font.pixelSize
            : 1.4

        // Only ever shrinks below the preferred size, so an auto-sized panel
        // cannot feed its own height back into the font and start a loop.
        // Two 1 px accent rules take 2 px of the slot.
        readonly property int pixelSize: compact.height > 0
            ? Math.max(7, Math.min(preferredMetrics.font.pixelSize,
                                   Math.floor((compact.height - 2) / 2 / compact.lineRatio)))
            : preferredMetrics.font.pixelSize

        FontMetrics {
            id: metrics
            font.pixelSize: compact.pixelSize
        }

        // Content-hugging width: measured from the two strings actually shown,
        // in the font they are rendered with, so the widget takes only what the
        // current values need and grows when a digit arrives.
        function digitStableWidth(text) {
            // Every digit measured as an "8": digits are tabular in the theme
            // font, so the width follows the number of digits and does not
            // jitter when a 1 becomes an 8.
            return metrics.advanceWidth(String(text).replace(/[0-9]/g, "8"));
        }
        readonly property real valueWidth: Math.max(
            compact.digitStableWidth(root.downloadText),
            compact.digitStableWidth(root.uploadText))
        readonly property real suffixWidth: {
            const longest = root.downloadSuffix.length >= root.uploadSuffix.length
                ? root.downloadSuffix : root.uploadSuffix;
            return longest.length > 0 ? metrics.advanceWidth(longest) : 0;
        }
        // Mirrors SpeedRow.spacing.
        readonly property real markerGap: Math.max(2, Math.round(compact.pixelSize * 0.25))

        // The panel reads the applet's implicit size for the slot but also
        // honours the Layout mirrors: with only implicitWidth the slot came out
        // 27-34 px wide while the item reported 81.
        implicitWidth: Math.ceil(compact.valueWidth
            + (compact.suffixWidth > 0 ? compact.markerGap + compact.suffixWidth : 0)) + 1
        implicitHeight: column.implicitHeight

        Layout.minimumWidth: compact.implicitWidth
        Layout.preferredWidth: compact.implicitWidth
        Layout.maximumWidth: compact.implicitWidth
        Layout.minimumHeight: compact.implicitHeight
        Layout.preferredHeight: compact.implicitHeight

        ColumnLayout {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            SpeedRow {
                Layout.fillWidth: true
                pixelSize: compact.pixelSize
                accentColor: root.topColor
                suffixText: root.topSuffix
                valueText: root.topText
            }

            SpeedRow {
                Layout.fillWidth: true
                pixelSize: compact.pixelSize
                accentColor: root.bottomColor
                suffixText: root.bottomSuffix
                valueText: root.bottomText
            }
        }
    }

    // A full representation is not decoration here: an applet that only
    // declares the compact one never gets its compact item created by the
    // panel (measured: compactRepresentationItem stayed null for minutes).
    fullRepresentation: PlasmaExtras.Representation {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
        Layout.minimumHeight: body.implicitHeight + topPadding + bottomPadding
        Layout.preferredHeight: body.implicitHeight + topPadding + bottomPadding
        collapseMarginsHint: true

        contentItem: ColumnLayout {
            id: body

            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 3
                text: i18n("Network speed")
                elide: Text.ElideRight
            }

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 2
                horizontalAlignment: Text.AlignRight
                text: root.topText + (root.topSuffix.length > 0 ? " " + root.topSuffix : "")
            }

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 2
                horizontalAlignment: Text.AlignRight
                text: root.bottomText + (root.bottomSuffix.length > 0 ? " " + root.bottomSuffix : "")
            }

            Text {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 20
                wrapMode: Text.WordWrap
                opacity: 0.7
                font.pointSize: Kirigami.Theme.defaultFont.pointSize - 1
                text: root.errorText.length > 0
                    ? root.errorText
                    : i18n("%1 · every %2 s", root.activeInterface, Math.round(root.pollInterval / 1000))
            }
        }
    }

}
