import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Config page for the "General" group in contents/config/main.xml. The root is
// KCM.SimpleKCM (a Kirigami.ScrollablePage with the page padding and a title),
// not a bare FormLayout: a bare form sits flush against the dialog and has no
// heading.
KCM.SimpleKCM {
    id: page

    property int cfg_pollInterval: 1000
    property string cfg_interface: ""
    property string cfg_unit: "auto"
    property string cfg_suffix: "arrows"
    property string cfg_topRow: "download"

    readonly property var topRowModel: [
        { value: "download", text: i18n("Download") },
        { value: "upload", text: i18n("Upload") }
    ]

    readonly property var unitModel: [
        { value: "auto", text: i18n("Automatic (KiB/s, MiB/s, GiB/s)") },
        { value: "B/s", text: i18n("B/s (bytes)") },
        { value: "KiB/s", text: i18n("KiB/s (binary)") },
        { value: "MiB/s", text: i18n("MiB/s (binary)") },
        { value: "GiB/s", text: i18n("GiB/s (binary)") },
        { value: "KB/s", text: i18n("KB/s (decimal)") },
        { value: "MB/s", text: i18n("MB/s (decimal)") },
        { value: "GB/s", text: i18n("GB/s (decimal)") },
        { value: "kbps", text: i18n("kbps (bits, decimal)") },
        { value: "Mbps", text: i18n("Mbps (bits, decimal)") },
        { value: "Gbps", text: i18n("Gbps (bits, decimal)") }
    ]

    readonly property var suffixModel: [
        { value: "none", text: i18n("None") },
        { value: "arrows", text: i18n("Arrows ↓ ↑ on the right") },
        { value: "letters", text: i18n("Letters D U on the right") }
    ]

    readonly property var intervalModel: [1000, 2000, 5000].map(function (ms) {
        return {
            value: ms,
            text: i18n("%1 s", Qt.locale().toString(ms / 1000, "f", ms % 1000 === 0 ? 0 : 1))
        };
    })

    property var interfaceModel: [{ value: "", text: i18n("Automatic (default route)") }]

    function rebuildInterfaceModel(names) {
        const options = [{ value: "", text: i18n("Automatic (default route)") }];
        names.forEach(function (name) {
            options.push({ value: name, text: name });
        });
        if (page.cfg_interface.length > 0 && names.indexOf(page.cfg_interface) === -1) {
            options.push({ value: page.cfg_interface, text: i18n("%1 (not present)", page.cfg_interface) });
        }
        page.interfaceModel = options;
    }

    P5Support.DataSource {
        id: listEngine

        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            listEngine.disconnectSource(sourceName);
            const names = String(data.stdout || "").split("\n")
                .map(line => line.trim())
                .filter(name => name.length > 0 && name !== "lo");
            names.sort();
            page.rebuildInterfaceModel(names);
        }
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: intervalCombo

            Kirigami.FormData.label: i18n("Update every:")

            textRole: "text"
            valueRole: "value"
            model: page.intervalModel
            currentIndex: Math.max(0, model.findIndex(option => option.value === page.cfg_pollInterval))
            onActivated: page.cfg_pollInterval = currentValue
        }

        QQC2.ComboBox {
            id: interfaceCombo

            Kirigami.FormData.label: i18n("Interface:")

            textRole: "text"
            valueRole: "value"
            model: page.interfaceModel
            currentIndex: Math.max(0, model.findIndex(option => option.value === page.cfg_interface))
            onActivated: page.cfg_interface = currentValue
        }

        QQC2.ComboBox {
            id: unitCombo

            Kirigami.FormData.label: i18n("Unit:")

            textRole: "text"
            valueRole: "value"
            model: page.unitModel
            currentIndex: Math.max(0, model.findIndex(option => option.value === page.cfg_unit))
            onActivated: page.cfg_unit = currentValue
        }

        QQC2.ComboBox {
            id: topRowCombo

            Kirigami.FormData.label: i18n("Top row:")

            textRole: "text"
            valueRole: "value"
            model: page.topRowModel
            currentIndex: Math.max(0, model.findIndex(option => option.value === page.cfg_topRow))
            onActivated: page.cfg_topRow = currentValue
        }

        QQC2.ComboBox {
            id: suffixCombo

            Kirigami.FormData.label: i18n("Marker:")

            textRole: "text"
            valueRole: "value"
            model: page.suffixModel
            currentIndex: Math.max(0, model.findIndex(option => option.value === page.cfg_suffix))
            onActivated: page.cfg_suffix = currentValue
        }

        QQC2.Label {
            Layout.fillWidth: true
            // A long one-line label would widen the whole page past the dialog,
            // which is what clips it.
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            opacity: 0.7
            text: i18n("“Automatic” follows the interface that carries the default route. Summing every interface is not offered: VPN and container traffic would be counted twice.")
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            opacity: 0.7
            text: i18n("A fixed unit does not rescale: the value is always converted to it. Units prefixed k/Ki, M/Mi, G/Gi are bytes; kbps, Mbps and Gbps are bits.")
        }
    }

    Component.onCompleted: listEngine.connectSource("ls /sys/class/net")
}
