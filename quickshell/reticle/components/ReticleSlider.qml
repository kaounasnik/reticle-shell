import QtQuick
import "../core"

Item {
    id: slider

    property real value: 0.0
    property color accentColor: Theme.systemAccent
    property real stepSize: 0.05
    property bool interactive: true

    signal moved(real newValue)

    // Internal visual ratio tracked independently from external `value` while dragging
    property real dragValue: 0.0
    property real wheelAccum: 0
    readonly property bool dragging: sliderDrag.active || sliderTap.pressed

    implicitWidth: 200
    implicitHeight: 24

    function clamp01(v) {
        const n = Number(v);
        if (isNaN(n)) {
            return 0.0;
        }
        return Math.max(0.0, Math.min(1.0, n));
    }

    function valueFromX(px) {
        const pad = 4;
        const usable = Math.max(1, width - pad * 2);
        return clamp01((px - pad) / usable);
    }

    function commitDragX(px) {
        const nextVal = valueFromX(px);
        if (Math.abs(nextVal - dragValue) >= 0.0005 || nextVal === 0.0 || nextVal === 1.0) {
            dragValue = nextVal;
            moved(nextVal);
        }
    }

    Component.onCompleted: {
        dragValue = clamp01(value);
    }

    // Compute directly from `value` so external updates (e.g. Fn + Space D-Bus sync)
    // always reflect immediately without waiting on dependent property evaluation order.
    onValueChanged: {
        if (!slider.dragging) {
            dragValue = clamp01(value);
        }
    }

    // Pill track container
    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Theme.tileOffBg
        border.width: 1
        border.color: (sliderHover.hovered || slider.dragging)
            ? Qt.rgba(1, 1, 1, 0.22)
            : Theme.borderHairline
        clip: true
        antialiasing: true

        Behavior on border.color {
            ColorAnimation { duration: Theme.animFast }
        }

        // Vivid accent fill bar: 1:1 framerate during drag, smooth ease for wheel/external changes
        Rectangle {
            id: fillBar
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: slider.dragValue <= 0.001
                ? 0
                : Math.max(height, Math.round(parent.width * slider.dragValue))
            radius: height / 2
            color: slider.accentColor
            antialiasing: true

            Behavior on width {
                enabled: !slider.dragging
                NumberAnimation {
                    duration: Theme.scaledDuration(110)
                    easing.type: Easing.OutCubic
                }
            }

            // Subtle handle indicator inside the leading edge of the fill bar
            Rectangle {
                visible: fillBar.width >= fillBar.height
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 4
                height: Math.max(8, parent.height - 12)
                radius: 2
                color: Qt.rgba(0, 0, 0, slider.dragging ? 0.55 : 0.35)
                antialiasing: true
            }
        }
    }

    WheelHandler {
        enabled: slider.interactive
        acceptedDevices: PointerDevice.AllDevices
        acceptedPointerTypes: PointerDevice.AllPointerTypes
        onWheel: event => {
            if (slider.dragging) {
                return;
            }
            const delta = (Math.abs(event.angleDelta.y) >= Math.abs(event.angleDelta.x))
                ? event.angleDelta.y
                : event.angleDelta.x;
            if (delta === 0) {
                return;
            }
            slider.wheelAccum += delta;
            if (slider.wheelAccum >= 120) {
                const nextUp = slider.clamp01(slider.dragValue + slider.stepSize);
                slider.wheelAccum = 0;
                slider.dragValue = nextUp;
                slider.moved(nextUp);
            } else if (slider.wheelAccum <= -120) {
                const nextDown = slider.clamp01(slider.dragValue - slider.stepSize);
                slider.wheelAccum = 0;
                slider.dragValue = nextDown;
                slider.moved(nextDown);
            }
        }
    }

    HoverHandler {
        id: sliderHover
        enabled: slider.interactive
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        acceptedPointerTypes: PointerDevice.Generic | PointerDevice.Finger | PointerDevice.Cursor | PointerDevice.Pen
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: sliderTap
        enabled: slider.interactive
        acceptedButtons: Qt.LeftButton
        acceptedDevices: PointerDevice.AllDevices
        acceptedPointerTypes: PointerDevice.AllPointerTypes
        gesturePolicy: TapHandler.ReleaseWithinBounds
        dragThreshold: 6
        grabPermissions: PointerHandler.CanTakeOverFromItems
            | PointerHandler.CanTakeOverFromHandlersOfSameType
            | PointerHandler.ApprovesTakeOverByAnything
        onTapped: eventPoint => {
            slider.commitDragX(eventPoint.position.x);
        }
    }

    DragHandler {
        id: sliderDrag
        enabled: slider.interactive
        target: null
        acceptedButtons: Qt.LeftButton
        acceptedDevices: PointerDevice.AllDevices
        acceptedPointerTypes: PointerDevice.AllPointerTypes
        xAxis.enabled: true
        yAxis.enabled: false
        dragThreshold: 3
        grabPermissions: PointerHandler.CanTakeOverFromItems
            | PointerHandler.CanTakeOverFromHandlersOfDifferentType
            | PointerHandler.ApprovesCancellation

        onActiveChanged: {
            if (active) {
                slider.commitDragX(centroid.position.x);
            }
        }

        onCentroidChanged: {
            if (active) {
                slider.commitDragX(centroid.position.x);
            }
        }
    }
}
