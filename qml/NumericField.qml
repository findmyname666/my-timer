import QtQuick 2.6
import Sailfish.Silica 1.0

TextField {
    property int minimum
    property int maximum
    readonly property int value: Number(text)
    readonly property bool valid: acceptableInput && value >= minimum && value <= maximum
    width: parent.width
    inputMethodHints: Qt.ImhDigitsOnly
    validator: RegExpValidator { regExp: /[0-9]{1,4}/ }
}
