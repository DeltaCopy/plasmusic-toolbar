import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.components as PlasmaComponents3
import org.kde.coreaddons 1.0 as KCoreAddons


Item {
    property double position: 0;  // Last song position detected in microseconds
    property double length: 0;  // Length of the entire song in microseconds;
    property bool playing: false;
    property alias enableChangePosition: timeTrackSlider.enabled;
    property alias refreshInterval: timer.interval;
    property bool disablePositionUpdate: false
    signal requireChangePosition(position: double);
    signal requireUpdatePosition();


    Layout.preferredHeight: column.implicitHeight
    Layout.fillWidth: true

    id: container

    onLengthChanged: {
        disablePositionUpdate = true
        // When reducing maximumValue, value is clamped to it, however
        // when increasing it again it gets its old value back.
        // To keep us from seeking to the end of the track when moving
        // to a new track, we'll reset the value to zero and ask for the position again
        timeTrackSlider.value = 0
        timeTrackSlider.to = container.length
        container.requireUpdatePosition()
        disablePositionUpdate = false
    }

    onPositionChanged: {
        if (!timeTrackSlider.pressed) {
            // we also don't want passive position updates
            disablePositionUpdate = true
            // Slider refuses to set value beyond its end, make sure "to" is up-to-date first
            timeTrackSlider.to = container.length;
            timeTrackSlider.value = container.position
            disablePositionUpdate = false
        }
    }

    Timer {
        id: timer
        interval: 1000/1
        running: container.playing && !timeTrackSlider.pressed && interval > 0 && timeTrackSlider.to >= 1000000
        repeat: true
        onTriggered: {
            if (!timeTrackSlider.pressed) {
                container.disablePositionUpdate = true
                if (timeTrackSlider.value == timeTrackSlider.to) {
                    container.requireUpdatePosition()
                } else {
                    timeTrackSlider.value += 1000000
                }
                container.disablePositionUpdate = false
            }
        }
    }

    Timer {
        id: queuedPositionUpdate
        interval: 100
        onTriggered: {
            if (container.position == timeTrackSlider.value) {
                return;
            }
           container.requireChangePosition(timeTrackSlider.value)
        }
    }

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 0

        //slider
        PlasmaComponents3.Slider {
            id: timeTrackSlider
            Layout.fillWidth: true
            z: 999
            value: 0
            stepSize: 5000000 // 5s in microseconds.



            onPressedChanged: () => {
                if (!pressed) {
                    timeTrackSlider.moved()
                }
            }
            onMoved: {
                if (!container.disablePositionUpdate) {
                    // delay setting the position to avoid race conditions
                    queuedPositionUpdate.restart()

                }

                if (pressed) {
                    return
                }

                // changingPosition = true
                // const targetPosition = timeTrackSlider.value * container.songLength
                // if (targetPosition != container.songPosition) {
                //     container.requireChangePosition(targetPosition)
                // }
                // changingPosition = false
            }

            // Disable the slider events when songLength is 0 or less
            Loader {
                anchors.fill: parent
                sourceComponent: container.length <= 0 ? sliderDisabler : null
                Component {
                    id: sliderDisabler
                    MouseArea {
                        onWheel: (wheel) => { wheel.accepted = true }
                        onClicked: (mouse) => { mouse.accepted = true }
                        onPressed: (mouse) => { mouse.accepted = true }
                    }
                }
            }
        }

        RowLayout {
            Layout.preferredWidth: parent.width
            id: timeLabels
            function formatDuration(duration) {
                if (container.length <= 0) {
                    return "-:--"
                }

                const hideHours = container.length < 3600000000 // 1 hour in microseconds
                const durationFormatOption = hideHours ? KCoreAddons.FormatTypes.FoldHours : KCoreAddons.FormatTypes.DefaultDuration
                return KCoreAddons.Format.formatDuration(duration/1000, durationFormatOption)
            }

            // elapsed
            PlasmaComponents3.Label {
                Layout.alignment: Qt.AlignLeft
                 text: timeLabels.formatDuration(timeTrackSlider.value)
            }

            //remaining
            PlasmaComponents3.Label {
                Layout.alignment: Qt.AlignRight
                text: timeLabels.formatDuration(timeTrackSlider.to)
            }

        }
    }
}
