import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog

    property string fieldLabel
    property int initialSeconds
    property int minimumSeconds
    property int maximumSeconds
    readonly property int durationSeconds: minutes.selectedValue * 60 + seconds.selectedValue
    readonly property bool inRange: durationSeconds >= minimumSeconds && durationSeconds <= maximumSeconds

    canAccept: inRange && !minutes.moving && !seconds.moving

    function durationText(totalSeconds) {
        return Math.floor(totalSeconds / 60) + ":" + ("0" + totalSeconds % 60).slice(-2)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height
        interactive: contentHeight > height

        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingMedium

            DialogHeader { title: dialog.fieldLabel }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: dialog.durationText(dialog.durationSeconds)
                font.pixelSize: Theme.fontSizeLarge
            }

            Row {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                spacing: Theme.paddingMedium

                Column {
                    width: (parent.width - parent.spacing) / 2

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: qsTr("Minutes")
                    }

                    DurationWheel {
                        id: minutes
                        width: parent.width
                        maximumValue: Math.floor(dialog.maximumSeconds / 60)
                        initialValue: Math.floor(dialog.initialSeconds / 60)
                    }
                }

                Column {
                    width: (parent.width - parent.spacing) / 2

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: qsTr("Seconds")
                    }

                    DurationWheel {
                        id: seconds
                        width: parent.width
                        maximumValue: 59
                        initialValue: dialog.initialSeconds % 60
                    }
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: !dialog.inRange
                text: qsTr("Choose a duration from %1 to %2.")
                      .arg(dialog.durationText(dialog.minimumSeconds))
                      .arg(dialog.durationText(dialog.maximumSeconds))
            }
        }
    }
}
