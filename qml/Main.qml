import QtQuick 2.6
import QtMultimedia 5.6
import Sailfish.Silica 1.0
import Nemo.KeepAlive 1.2
import Nemo.Notifications 1.0

ApplicationWindow {
    id: app
    allowedOrientations: Orientation.Portrait
    property var setupPage: null

    function duration(seconds) {
        var minutes = Math.floor(seconds / 60)
        var remainder = (seconds % 60).toFixed(2).replace(/\.?0+$/, "")
        return minutes + ":" + (seconds % 60 < 10 ? "0" : "") + remainder
    }

    function phaseLabel() {
        switch (intervalTimer.phase) {
        case 1: return qsTr("Preparation")
        case 2: return qsTr("Work")
        case 3: return qsTr("Rest")
        case 4: return qsTr("Session complete")
        default: return qsTr("Ready")
        }
    }

    function playCue(cue) {
        var sounds = [startTone, halfwayTone, finalMinuteTone, endTone]
        for (var i = 0; i < sounds.length; ++i) {
            if (sounds[i].playing)
                sounds[i].stop()
        }
        sounds[cue - 1].play()
    }

    function updateNotification() {
        var key = intervalTimer.running ? intervalTimer.phase + "/" + intervalTimer.round : ""
        if (key === phaseNotice.phaseKey)
            return
        phaseNotice.phaseKey = key
        if (!key) {
            phaseNotice.close()
            return
        }
        phaseNotice.summary = app.phaseLabel()
        phaseNotice.body = intervalTimer.round > 0
                ? qsTr("Round %1 of %2").arg(intervalTimer.round).arg(intervalTimer.setup.rounds)
                  + " · " + qsTr("ends at %1").arg(Qt.formatTime(new Date(Date.now() + intervalTimer.remaining * 1000)))
                : qsTr("Starts at %1").arg(Qt.formatTime(new Date(Date.now() + intervalTimer.remaining * 1000)))
        phaseNotice.expireTimeout = (intervalTimer.remaining + 1) * 1000
        phaseNotice.publish()
    }

    KeepAlive {
        enabled: intervalTimer.running || startTone.playing || halfwayTone.playing
                 || finalMinuteTone.playing || endTone.playing
    }
    Notification {
        id: phaseNotice
        property string phaseKey: ""
        appName: qsTr("My Timer")
        Component.onDestruction: close()
    }
    SoundEffect { id: startTone; category: "alarm"; source: "../sounds/start.wav" }
    SoundEffect { id: halfwayTone; category: "alarm"; source: "../sounds/first.wav" }
    SoundEffect { id: finalMinuteTone; category: "alarm"; source: "../sounds/second.wav" }
    SoundEffect { id: endTone; category: "alarm"; source: "../sounds/end.wav" }

    Connections {
        target: intervalTimer
        onCue: app.playCue(sound)
        onStateChanged: app.updateNotification()
    }

    initialPage: Component {
        Page {
            id: setupPage

            readonly property bool setupValid: prep.valid && work.valid
                                               && rounds.valid && rest.valid
                                               && first.valid && second.valid
                                               && first.value < second.value

            function startDraft() {
                if (setupValid && intervalTimer.saveSetup(prep.value, work.value, rounds.value,
                                                          rest.value, first.value, second.value))
                    intervalTimer.toggle()
            }

            Component.onCompleted: app.setupPage = setupPage

            SilicaFlickable {
                id: scroller
                anchors.fill: parent
                contentHeight: content.height + Theme.paddingLarge
                clip: true
                VerticalScrollDecorator {}

                Connections {
                    target: intervalTimer
                    property bool wasActive: false
                    onStateChanged: {
                        if (wasActive !== intervalTimer.active) {
                            wasActive = intervalTimer.active
                            scroller.contentY = 0
                        }
                    }
                }

                Column {
                    id: content
                    width: parent.width
                    spacing: Theme.paddingMedium

                    PageHeader { title: qsTr("My Timer") }

                    Column {
                        width: parent.width
                        visible: !intervalTimer.active
                        spacing: Theme.paddingSmall

                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: intervalTimer.phase === 4
                            text: qsTr("Session complete")
                        }
                        NumericField { id: prep; label: qsTr("Preparation (seconds)"); initial: intervalTimer.setup.prep; minimum: 0; maximum: 600 }
                        NumericField { id: work; label: qsTr("Round length (seconds)"); initial: intervalTimer.setup.work; minimum: 1; maximum: 3600 }
                        NumericField { id: rounds; label: qsTr("Rounds"); initial: intervalTimer.setup.rounds; minimum: 1; maximum: 99 }
                        NumericField { id: rest; label: qsTr("Rest between rounds (seconds)"); initial: intervalTimer.setup.rest; minimum: 0; maximum: 3600 }
                        NumericField { id: first; label: qsTr("First cue (%)"); initial: intervalTimer.setup.firstCue; minimum: 1; maximum: 98 }
                        NumericField { id: second; label: qsTr("Second cue (%)"); initial: intervalTimer.setup.secondCue; minimum: 2; maximum: 99 }

                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            wrapMode: Text.Wrap
                            text: first.value >= second.value
                                  ? qsTr("The first cue must be earlier than the second.")
                                  : qsTr("Cues at %1 and %2 · session %3")
                                      .arg(app.duration(work.value * first.value / 100))
                                      .arg(app.duration(work.value * second.value / 100))
                                      .arg(app.duration(prep.value + work.value * rounds.value
                                                        + rest.value * (rounds.value - 1)))
                            visible: prep.valid && work.valid
                                     && rounds.valid && rest.valid
                                     && first.valid && second.valid
                        }

                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Preview sounds")
                            onClicked: {
                                var sample = soundPreview.nextCue
                                app.playCue(sample)
                                soundPreview.nextCue = sample % 4 + 1
                            }
                            QtObject { id: soundPreview; property int nextCue: 1 }
                        }

                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Start")
                            enabled: setupPage.setupValid
                            onClicked: setupPage.startDraft()
                        }
                    }

                    Column {
                        width: parent.width
                        visible: intervalTimer.active
                        spacing: Theme.paddingLarge

                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: app.phaseLabel()
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            font.pixelSize: Theme.fontSizeHuge
                            text: app.duration(intervalTimer.remaining)
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Round %1 of %2").arg(Math.max(1, intervalTimer.round))
                                                        .arg(intervalTimer.setup.rounds)
                        }
                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: intervalTimer.paused ? qsTr("Resume") : qsTr("Pause")
                            onClicked: intervalTimer.toggle()
                        }
                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("End session")
                            onClicked: pageStack.push(endDialog, { sessionId: intervalTimer.sessionId })
                        }

                    }
                }
            }
        }
    }

    Component {
        id: endDialog
        Dialog {
            property int sessionId
            canAccept: intervalTimer.active && intervalTimer.sessionId === sessionId
            onAccepted: intervalTimer.endSession(sessionId)

            Column {
                width: parent.width
                DialogHeader { acceptText: qsTr("End session"); cancelText: qsTr("Keep session") }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.Wrap
                    text: qsTr("End the current session?")
                }
            }
        }
    }

    cover: Component {
        CoverBackground {
            Column {
                anchors.centerIn: parent
                spacing: Theme.paddingSmall
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: app.phaseLabel()
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: intervalTimer.active ? app.duration(intervalTimer.remaining) : qsTr("My Timer")
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: intervalTimer.round > 0
                    text: intervalTimer.round + " / " + intervalTimer.setup.rounds
                }
            }
            CoverActionList {
                enabled: intervalTimer.active || (app.setupPage && app.setupPage.setupValid)
                CoverAction {
                    iconSource: intervalTimer.running ? "image://theme/icon-cover-pause"
                                                      : "image://theme/icon-cover-play"
                    onTriggered: {
                        if (intervalTimer.active)
                            intervalTimer.toggle()
                        else if (app.setupPage)
                            app.setupPage.startDraft()
                    }
                }
            }
        }
    }
}
