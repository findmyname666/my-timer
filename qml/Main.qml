import QtQuick 2.6
import QtMultimedia 5.6
import Sailfish.Silica 1.0
import Nemo.KeepAlive 1.2
import Nemo.Notifications 1.0

ApplicationWindow {
    id: app
    allowedOrientations: Orientation.Portrait
    property var setupPage: null
    property string pendingProfileName: ""

    function duration(seconds) {
        var minutes = Math.floor(seconds / 60)
        var remainder = (seconds % 60).toFixed(2).replace(/\.?0+$/, "")
        return minutes + ":" + (seconds % 60 < 10 ? "0" : "") + remainder
    }

    function chooseDuration(label, seconds, minimum, maximum, apply) {
        var dialog = pageStack.push(Qt.resolvedUrl("DurationDialog.qml"), {
            fieldLabel: label,
            initialSeconds: seconds,
            minimumSeconds: minimum,
            maximumSeconds: maximum
        })
        dialog.accepted.connect(function() { apply(dialog.durationSeconds) })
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

    // Keep this order aligned with the persisted Sound values.
    readonly property var sounds: [
        { name: qsTr("Single gong"), effect: startTone },
        { name: qsTr("Desk bell"), effect: halfwayTone },
        { name: qsTr("Double bell"), effect: finalMinuteTone },
        { name: qsTr("Triple gong"), effect: endTone },
        { name: qsTr("Chime"), effect: chimeTone },
        { name: qsTr("Snare hit"), effect: snareTone },
        { name: qsTr("Steam whistle"), effect: whistleTone }
    ]

    function soundName(sound) {
        return sounds[sound - 1].name
    }

    function chooseSound(sound, apply) {
        var dialog = pageStack.push(soundDialog, { selectedSound: sound })
        dialog.accepted.connect(function() { apply(dialog.selectedSound) })
    }

    function playCue(cue) {
        for (var i = 0; i < sounds.length; ++i) {
            var effect = sounds[i].effect
            if (effect.playing)
                effect.stop()
        }
        sounds[cue - 1].effect.play()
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
        enabled: intervalTimer.running || app.sounds.some(function(sound) {
            return sound.effect.playing
        })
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
    SoundEffect { id: chimeTone; category: "alarm"; source: "../sounds/chime.wav" }
    SoundEffect { id: snareTone; category: "alarm"; source: "../sounds/snare.wav" }
    SoundEffect { id: whistleTone; category: "alarm"; source: "../sounds/whistle.wav" }

    Connections {
        target: intervalTimer
        onCue: app.playCue(sound)
        onStateChanged: app.updateNotification()
    }

    Component {
        id: storageErrorLabel
        Label {
            wrapMode: Text.Wrap
            color: Theme.errorColor
            text: intervalTimer.storageErrorMessage
        }
    }

    initialPage: Component {
        Page {
            id: setupPage

            property int startSound: intervalTimer.setup.startSound
            property int endSound: intervalTimer.setup.endSound
            property int prepSeconds: intervalTimer.setup.prep
            property int workSeconds: intervalTimer.setup.work
            property int restSeconds: intervalTimer.setup.rest
            property int cueRevision: 0
            property bool ready: false
            property string profileSaveError: ""
            property string updateErrorProfileName: ""
            readonly property string cueError: validateCues(cueModel.count, cueRevision)
            readonly property bool setupValid: rounds.valid && cueError === ""

            ListModel { id: cueModel }

            Timer {
                id: draftSaver
                interval: 300
                onTriggered: setupPage.rememberDraft()
            }

            Connections {
                target: Qt.application
                onStateChanged: {
                    if (Qt.application.state !== Qt.ApplicationActive && draftSaver.running) {
                        draftSaver.stop()
                        setupPage.rememberDraft()
                    }
                }
            }

            function draftTextChanged() {
                if (ready)
                    draftSaver.restart()
            }

            function validateCues(count, revision) {
                var seen = {}
                for (var i = 0; i < count; ++i) {
                    var text = cueModel.get(i).percentText
                    var percent = Number(text)
                    if (!/^[0-9]{1,2}$/.test(text) || percent < 1 || percent > 99)
                        return qsTr("Enter a percentage from 1 to 99 for each cue.")
                    if (seen[percent])
                        return qsTr("Each cue needs a different percentage.")
                    seen[percent] = true
                }
                return ""
            }

            function draft() {
                var cues = []
                for (var i = 0; i < cueModel.count; ++i) {
                    var row = cueModel.get(i)
                    cues.push({ percent: Number(row.percentText), sound: row.sound })
                }
                return { prep: prepSeconds, work: workSeconds, rounds: rounds.value, rest: restSeconds,
                         startSound: startSound, endSound: endSound, cues: cues }
            }

            function rememberDraft() {
                if (ready && setupValid)
                    intervalTimer.saveSetup(draft())
            }

            function addCue() {
                var used = {}
                for (var i = 0; i < cueModel.count; ++i)
                    used[Number(cueModel.get(i).percentText)] = true
                var percent = 50
                while (used[percent])
                    percent = percent % 99 + 1
                cueModel.append({ percentText: String(percent), sound: 2 })
                rememberDraft()
            }

            function loadDraft() {
                draftSaver.stop()
                ready = false
                var saved = intervalTimer.setup
                prepSeconds = saved.prep
                workSeconds = saved.work
                rounds.text = String(saved.rounds)
                restSeconds = saved.rest
                startSound = saved.startSound
                endSound = saved.endSound
                cueModel.clear()
                for (var i = 0; i < saved.cues.length; ++i) {
                    var cue = saved.cues[i]
                    cueModel.append({ percentText: String(cue.percent), sound: cue.sound })
                }
                ready = true
            }

            function startDraft() {
                if (setupValid && intervalTimer.saveSetup(draft()))
                    intervalTimer.toggle()
            }

            function saveProfile(name, update) {
                draftSaver.stop()
                var updatedProfileName = update ? name.trim() : ""
                var saved = intervalTimer.saveProfile(name, draft(), update)
                if (!saved) {
                    app.pendingProfileName = update ? "" : name
                    updateErrorProfileName = updatedProfileName
                    profileSaveError = intervalTimer.profileSaveStorageError
                            ? intervalTimer.storageErrorMessage
                            : qsTr("Could not save this profile. Try again.")
                } else if (updateErrorProfileName === updatedProfileName) {
                    dismissProfileSaveError()
                }
            }

            function dismissProfileSaveError() {
                app.pendingProfileName = ""
                updateErrorProfileName = ""
                profileSaveError = ""
            }

            Component.onCompleted: {
                loadDraft()
                app.setupPage = setupPage
            }

            SilicaFlickable {
                id: scroller
                anchors.fill: parent
                contentHeight: content.height + Theme.paddingLarge
                clip: true
                VerticalScrollDecorator {}

                PullDownMenu {
                    visible: !intervalTimer.active
                    MenuItem {
                        text: qsTr("Profiles")
                        enabled: intervalTimer.profileNames.length > 0
                        onClicked: pageStack.push(profilesPage)
                    }
                    MenuItem {
                        text: qsTr("Save as profile")
                        enabled: setupPage.setupValid
                        onClicked: pageStack.push(saveProfileDialog, { initialName: app.pendingProfileName })
                    }
                    MenuItem {
                        text: qsTr("Update profile")
                        visible: intervalTimer.selectedProfile !== ""
                        enabled: setupPage.setupValid
                        onClicked: setupPage.saveProfile(intervalTimer.selectedProfile, true)
                    }
                }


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
                        spacing: Theme.paddingSmall
                        visible: setupPage.profileSaveError !== ""

                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            wrapMode: Text.Wrap
                            color: Theme.errorColor
                            text: setupPage.profileSaveError
                        }
                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Dismiss")
                            onClicked: setupPage.dismissProfileSaveError()
                        }
                    }

                    Loader {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        height: item ? item.implicitHeight : 0
                        active: intervalTimer.storageError && !intervalTimer.profileSaveStorageError
                                && intervalTimer.storageErrorMessage !== setupPage.profileSaveError
                        sourceComponent: storageErrorLabel
                    }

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
                        SectionHeader {
                            visible: intervalTimer.selectedProfile !== ""
                            text: intervalTimer.selectedProfile
                        }

                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Start")
                            enabled: setupPage.setupValid
                            onClicked: setupPage.startDraft()
                        }

                        ValueButton {
                            width: parent.width
                            label: qsTr("Preparation")
                            value: app.duration(setupPage.prepSeconds)
                            onClicked: app.chooseDuration(label, setupPage.prepSeconds, 0, 600, function(seconds) {
                                setupPage.prepSeconds = seconds
                                setupPage.rememberDraft()
                            })
                        }
                        ValueButton {
                            width: parent.width
                            label: qsTr("Round length")
                            value: app.duration(setupPage.workSeconds)
                            onClicked: app.chooseDuration(label, setupPage.workSeconds, 1, 3600, function(seconds) {
                                setupPage.workSeconds = seconds
                                setupPage.rememberDraft()
                            })
                        }
                        NumericField {
                            id: rounds
                            label: qsTr("Rounds")
                            minimum: 1
                            maximum: 99
                            onTextChanged: setupPage.draftTextChanged()
                        }
                        ValueButton {
                            width: parent.width
                            label: qsTr("Rest between rounds")
                            value: app.duration(setupPage.restSeconds)
                            onClicked: app.chooseDuration(label, setupPage.restSeconds, 0, 3600, function(seconds) {
                                setupPage.restSeconds = seconds
                                setupPage.rememberDraft()
                            })
                        }

                        ValueButton {
                            width: parent.width
                            label: qsTr("Start sound")
                            value: app.soundName(setupPage.startSound)
                            onClicked: app.chooseSound(setupPage.startSound, function(sound) {
                                setupPage.startSound = sound
                                setupPage.rememberDraft()
                            })
                        }
                        ValueButton {
                            width: parent.width
                            label: qsTr("End sound")
                            value: app.soundName(setupPage.endSound)
                            onClicked: app.chooseSound(setupPage.endSound, function(sound) {
                                setupPage.endSound = sound
                                setupPage.rememberDraft()
                            })
                        }

                        SectionHeader { text: qsTr("Round cues") }

                        Repeater {
                            model: cueModel
                            delegate: Column {
                                width: parent.width

                                NumericField {
                                    label: qsTr("Cue %1 (%)").arg(index + 1)
                                    minimum: 1
                                    maximum: 99
                                    property bool initialized: false
                                    Component.onCompleted: {
                                        text = percentText
                                        initialized = true
                                    }
                                    onTextChanged: {
                                        if (initialized && setupPage.ready && text !== percentText) {
                                            cueModel.setProperty(index, "percentText", text)
                                            ++setupPage.cueRevision
                                            setupPage.draftTextChanged()
                                        }
                                    }
                                }
                                ValueButton {
                                    width: parent.width
                                    label: qsTr("Cue sound")
                                    value: app.soundName(sound)
                                    description: Number(percentText) >= 1 && Number(percentText) <= 99
                                                 ? qsTr("%1 remaining").arg(app.duration(setupPage.workSeconds * (100 - Number(percentText)) / 100))
                                                 : ""
                                    onClicked: app.chooseSound(sound, function(chosen) {
                                        cueModel.setProperty(index, "sound", chosen)
                                        setupPage.rememberDraft()
                                    })
                                }
                                Button {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: qsTr("Remove cue")
                                    onClicked: {
                                        cueModel.remove(index)
                                        setupPage.rememberDraft()
                                    }
                                }
                            }
                        }

                        Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Add cue")
                            enabled: cueModel.count < 99
                            onClicked: setupPage.addCue()
                        }

                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            wrapMode: Text.Wrap
                            text: setupPage.cueError !== "" ? setupPage.cueError
                                  : qsTr("Session %1").arg(app.duration(setupPage.prepSeconds + setupPage.workSeconds * rounds.value
                                                                        + setupPage.restSeconds * (rounds.value - 1)))
                            visible: setupPage.cueError !== "" || setupPage.setupValid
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
        id: soundDialog
        Dialog {
            id: soundPicker
            property int selectedSound
            DialogHeader { id: soundHeader; title: qsTr("Choose a sound") }
            SilicaFlickable {
                anchors.top: soundHeader.bottom
                anchors.bottom: parent.bottom
                width: parent.width
                contentHeight: soundRows.height + Theme.paddingLarge
                clip: true
                VerticalScrollDecorator {}

                Column {
                    id: soundRows
                    width: parent.width
                    Repeater {
                        model: app.sounds.length
                        delegate: Row {
                            width: parent.width
                            BackgroundItem {
                                width: parent.width - preview.width
                                height: preview.height
                                onClicked: soundPicker.selectedSound = index + 1
                                Label {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.horizontalPageMargin
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: app.soundName(index + 1)
                                    color: soundPicker.selectedSound === index + 1 ? Theme.highlightColor : Theme.primaryColor
                                }
                            }
                            Button {
                                id: preview
                                text: qsTr("Preview")
                                onClicked: app.playCue(index + 1)
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: saveProfileDialog
        Dialog {
            id: profileDialog
            property string initialName: ""
            property bool submitting: false
            readonly property string profileName: titleField.text.trim()
            readonly property bool nameTooLong: profileName.length > 60
            readonly property bool duplicateName: intervalTimer.profileNames.indexOf(profileName) !== -1

            canAccept: !submitting && profileName !== "" && !nameTooLong && !duplicateName
                       && app.setupPage.setupValid && !intervalTimer.active
            onAccepted: {
                submitting = true
                app.setupPage.saveProfile(titleField.text, false)
            }
            onRejected: {
                if (app.setupPage.updateErrorProfileName === "")
                    app.setupPage.dismissProfileSaveError()
            }

            Column {
                width: parent.width
                DialogHeader { acceptText: qsTr("Save profile") }
                TextField {
                    id: titleField
                    width: parent.width
                    label: qsTr("Profile name")
                    placeholderText: label
                    text: profileDialog.initialName
                    errorHighlight: !profileDialog.submitting
                                    && (profileDialog.nameTooLong || profileDialog.duplicateName)
                }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.Wrap
                    visible: titleField.errorHighlight
                    text: profileDialog.nameTooLong
                          ? qsTr("Use 60 characters or fewer.")
                          : qsTr("A profile with this name already exists.")
                }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.Wrap
                    color: Theme.errorColor
                    visible: !profileDialog.submitting && text !== ""
                    text: app.setupPage.updateErrorProfileName === "" ? app.setupPage.profileSaveError : ""
                }
            }
        }
    }

    Component {
        id: profilesPage
        Page {
            Loader {
                id: profileStorageError
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                height: item ? item.implicitHeight : 0
                active: intervalTimer.storageError && !intervalTimer.profileSaveStorageError
                sourceComponent: storageErrorLabel
            }
            SilicaListView {
                anchors.top: profileStorageError.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                header: PageHeader { title: qsTr("Profiles") }
                model: intervalTimer.profileNames
                VerticalScrollDecorator {}
                delegate: ListItem {
                    id: profileItem
                    property string profileName: modelData
                    onClicked: {
                        if (intervalTimer.loadProfile(profileName)) {
                            app.setupPage.loadDraft()
                            pageStack.pop()
                        }
                    }
                    menu: ContextMenu {
                        MenuItem {
                            text: qsTr("Delete")
                            onClicked: pageStack.push(deleteProfileDialog, { profileName: profileItem.profileName })
                        }
                    }
                    Label {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.horizontalPageMargin
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: profileItem.profileName
                        color: profileItem.highlighted || intervalTimer.selectedProfile === profileItem.profileName
                               ? Theme.highlightColor : Theme.primaryColor
                    }
                }
            }
        }
    }

    Component {
        id: deleteProfileDialog
        Dialog {
            property string profileName
            onAccepted: intervalTimer.removeProfile(profileName)
            Column {
                width: parent.width
                DialogHeader { acceptText: qsTr("Delete profile") }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.Wrap
                    text: qsTr("Delete “%1”?").arg(profileName)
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
                enabled: intervalTimer.active || (app.setupPage && app.setupPage.setupValid
                                                  && pageStack.currentPage === app.setupPage)
                CoverAction {
                    iconSource: intervalTimer.running ? "image://theme/icon-cover-pause"
                                                      : "image://theme/icon-cover-play"
                    onTriggered: {
                        if (intervalTimer.active)
                            intervalTimer.toggle()
                        else if (app.setupPage && pageStack.currentPage === app.setupPage)
                            app.setupPage.startDraft()
                    }
                }
            }
        }
    }
}
