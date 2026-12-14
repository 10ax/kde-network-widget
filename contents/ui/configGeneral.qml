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

    property alias cfg_showArrows: arrowsCheck.checked

    // Not aliases: both controls map an index to a non-control value.
    property int cfg_pollInterval: 1000
    property string cfg_interface: ""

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

        QQC2.CheckBox {
            id: arrowsCheck

            text: i18n("Prefix the rows with ↓ and ↑")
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
    }

    Component.onCompleted: listEngine.connectSource("ls /sys/class/net")
}
