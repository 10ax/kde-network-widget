import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

// One readout: the value right-aligned, an optional marker after it in the
// accent colour, and a 1 px accent rule under the whole row.
ColumnLayout {
    id: row

    property string valueText: ""
    property string suffixText: ""
    property color accentColor: Kirigami.Theme.textColor
    property int pixelSize: Kirigami.Theme.defaultFont.pixelSize

    spacing: 0

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.max(2, Math.round(row.pixelSize * 0.25))

        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: row.valueText
            horizontalAlignment: Text.AlignRight
            font.pixelSize: row.pixelSize
            color: Kirigami.Theme.textColor
            wrapMode: Text.NoWrap
            elide: Text.ElideNone
            // Belt and braces: the width above is measured from the widest
            // plausible string, so this should never actually clip.
            clip: true
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            visible: row.suffixText.length > 0
            text: row.suffixText
            font.pixelSize: row.pixelSize
            color: row.accentColor
            wrapMode: Text.NoWrap
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: row.accentColor
    }
}
