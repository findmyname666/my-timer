import QtQuick 2.6
import Sailfish.Silica 1.0

SilicaListView {
    id: wheel

    readonly property int rowHeight: Theme.itemSizeSmall

    height: 3 * rowHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    preferredHighlightBegin: rowHeight
    preferredHighlightEnd: 2 * rowHeight
    highlightRangeMode: ListView.StrictlyEnforceRange
    highlightMoveDuration: 0
    snapMode: ListView.SnapToItem

    highlight: Rectangle {
        color: Theme.highlightBackgroundColor
        opacity: 0.15
    }

    delegate: BackgroundItem {
        id: wheelRow
        width: wheel.width
        height: wheel.rowHeight
        onClicked: wheel.currentIndex = index

        Label {
            anchors.centerIn: parent
            text: ("0" + index).slice(-2)
            color: index === wheel.currentIndex || wheelRow.down
                   ? Theme.highlightColor : Theme.secondaryColor
            font.pixelSize: index === wheel.currentIndex ? Theme.fontSizeLarge : Theme.fontSizeMedium
        }
    }
}
