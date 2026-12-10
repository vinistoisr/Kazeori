import QtQuick

Rectangle {
    id: root
    property string label: ""
    property bool active: false
    property bool filled: false
    property bool disabled: false
    property int fontSize: 28
    signal clicked()

    implicitHeight: 74
    implicitWidth: Math.max(118, txt.implicitWidth + 44)
    radius: 6
    color: disabled ? "#f4f4f4" : (filled || active ? "#111111" : "#ffffff")
    border.color: disabled ? "#bbbbbb" : "#111111"
    border.width: (filled || active) ? 3 : 2

    Text {
        id: txt
        anchors.centerIn: parent
        text: root.label
        font.pixelSize: root.fontSize
        font.weight: (root.filled || root.active) ? Font.Bold : Font.DemiBold
        color: root.disabled ? "#999999" : ((root.filled || root.active) ? "#ffffff" : "#111111")
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.disabled
        onClicked: root.clicked()
    }
}
