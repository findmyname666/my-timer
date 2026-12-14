import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog

    property string fieldLabel
    property int initialSeconds
    property int minimumSeconds
    property int maximumSeconds
    readonly property int durationSeconds: minutes.value * 60 + seconds.value
    readonly property bool inRange: durationSeconds >= minimumSeconds && durationSeconds <= maximumSeconds

    canAccept: minutes.valid && seconds.valid && inRange

    function durationText(totalSeconds) {
        return Math.floor(totalSeconds / 60) + ":" + ("0" + totalSeconds % 60).slice(-2)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge

        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingMedium

            DialogHeader { title: dialog.fieldLabel }

            Row {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                spacing: Theme.paddingMedium

                NumericField {
                    id: minutes
                    width: (parent.width - parent.spacing) / 2
                    label: qsTr("Minutes")
                    placeholderText: label
                    text: String(Math.floor(dialog.initialSeconds / 60))
                    minimum: 0
                    maximum: Math.floor(dialog.maximumSeconds / 60)
                    backgroundStyle: TextEditor.FilledBackground
                    validator: RegExpValidator { regExp: /[0-9]{1,2}/ }
                    errorHighlight: !valid
                    EnterKey.enabled: valid
                    EnterKey.iconSource: "image://theme/icon-m-enter-next"
                    EnterKey.onClicked: seconds.forceActiveFocus()
                }

                NumericField {
                    id: seconds
                    width: (parent.width - parent.spacing) / 2
                    label: qsTr("Seconds")
                    placeholderText: label
                    text: ("0" + dialog.initialSeconds % 60).slice(-2)
                    minimum: 0
                    maximum: 59
                    backgroundStyle: TextEditor.FilledBackground
                    validator: RegExpValidator { regExp: /[0-9]{1,2}/ }
                    errorHighlight: !valid
                    EnterKey.iconSource: "image://theme/icon-m-enter-close"
                    EnterKey.onClicked: focus = false
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: !minutes.valid ? qsTr("Minutes must be between 0 and %1.").arg(minutes.maximum)
                    : !seconds.valid ? qsTr("Seconds must be between 0 and 59.")
                    : !dialog.inRange ? qsTr("Choose a duration from %1 to %2.")
                                       .arg(dialog.durationText(dialog.minimumSeconds))
                                       .arg(dialog.durationText(dialog.maximumSeconds))
                    : dialog.durationText(dialog.durationSeconds)
            }
        }
    }
}
