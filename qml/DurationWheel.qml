import QtQuick 2.6
import Sailfish.Silica 1.0

Flickable {
    id: wheel

    property int maximumValue
    property int initialValue
    readonly property int rowHeight: Theme.itemSizeSmall
    readonly property int selectedValue: Math.max(0, Math.min(maximumValue, Math.round(contentY / rowHeight)))

    height: 3 * rowHeight
    contentWidth: width
    contentHeight: (maximumValue + 3) * rowHeight
    flickableDirection: Flickable.VerticalFlick
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    function select(value) {
        contentY = value * rowHeight
    }

    Component.onCompleted: select(initialValue)
    onMovementEnded: select(selectedValue)

    Column {
        y: wheel.rowHeight
        width: wheel.width

        Repeater {
            model: wheel.maximumValue + 1

            delegate: BackgroundItem {
                id: wheelRow

                readonly property int option: index
                readonly property bool selected: option === wheel.selectedValue

                width: wheel.width
                height: wheel.rowHeight
                onClicked: wheel.select(option)

                Rectangle {
                    anchors.fill: parent
                    visible: wheelRow.selected
                    color: Theme.highlightBackgroundColor
                    opacity: 0.15
                }

                Label {
                    anchors.centerIn: parent
                    text: wheelRow.option < 10 ? "0" + wheelRow.option : String(wheelRow.option)
                    color: wheelRow.selected || wheelRow.down ? Theme.highlightColor : Theme.secondaryColor
                    font.pixelSize: wheelRow.selected ? Theme.fontSizeLarge : Theme.fontSizeMedium
                }
            }
        }
    }
}
