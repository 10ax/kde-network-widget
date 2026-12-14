import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

RowLayout {
    id: row

    property string valueText: ""
    property string arrow: ""
    property bool showArrow: false
    property int pixelSize: Kirigami.Theme.defaultFont.pixelSize

    spacing: Math.max(2, Math.round(row.pixelSize * 0.25))

    Text {
        visible: row.showArrow
        text: row.arrow
        font.pixelSize: row.pixelSize
        color: Kirigami.Theme.textColor
        opacity: 0.75
        Layout.alignment: Qt.AlignVCenter
    }

    Text {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        text: row.valueText
        horizontalAlignment: Text.AlignRight
        font.pixelSize: row.pixelSize
        color: Kirigami.Theme.textColor
        wrapMode: Text.NoWrap
        elide: Text.ElideNone
        // Belt and braces: implicitWidth above is measured from the widest
        // plausible string, so this should never actually clip.
        clip: true
    }
}
