import QtQuick
import QtQuick.Shapes

Item {
  id: root
  objectName: "arcClockWidget"

  property date displayDate: new Date()
  property int clockSize: 128
  property int weekdaySize: 22
  property int dateSize: 16
  property int contentSpacing: 12
  property string visualState: "waiting"
  property int failureSerial: 0
  // Opaque, payload-free change token: it only signals "a character insertion
  // occurred". The widget reacts to the change edge and never reads the value
  // as a length, count, or progress anywhere in its geometry.
  property int inputPulseSerial: 0
  // One transient fragment, independent of the large state accent. These
  // values return to 0; token magnitude never affects geometry or position.
  property real pulseAngle: 0
  property real pulseOriginAngle: 0
  property real pulseOpacity: 0
  readonly property real typingPulseSweep: 82
  // Bounded rest acknowledgement: a full-ring glow that breathes a fixed
  // number of times on entering waiting, then stays at 0. Never a loop.
  property real waitingBreathOpacity: 0
  readonly property int waitingBreathCycles: 2
  readonly property real waitingBreathPeak: 0.55
  readonly property bool waitingBreathActive: waitingBreathAnimation.running

  QtObject {
    id: pulsePositions
    // Reproducible visual variation, not security randomness or input history.
    // Only event edges advance this fixed-size state; token values are unused.
    property int state: 0x6d2b79f5
    property int lastSlot: -1

    function nextAngle() {
      var next = state
      next ^= next << 13
      next ^= next >>> 17
      next ^= next << 5
      state = next
      var slot = (next >>> 0) % 8
      if (slot === lastSlot) slot = (slot + 1) % 8
      lastSlot = slot
      return slot * 45
    }
  }

  readonly property color neutralAccentColor: Qt.rgba(0.43, 0.66, 0.90, 0.92)
  readonly property color activeAccentColor: Qt.rgba(0.50, 0.75, 1.0, 0.96)
  readonly property color failureAccentColor: Qt.rgba(1, 0.36, 0.32, 0.92)
  readonly property color successAccentColor: Qt.rgba(0.43, 0.85, 0.55, 0.92)
  readonly property color accentColor: {
    if (visualState === "failure") return failureAccentColor
    if (visualState === "success") return successAccentColor
    if (visualState === "authenticating") return activeAccentColor
    return neutralAccentColor
  }

  // Keep the ring restrained across the shared responsive clock-size range.
  readonly property int strokeWidth: Math.round(
    Math.max(4, Math.min(clockSize * 0.05, 8)))
  readonly property int innerPadding: Math.round(
    Math.max(14, Math.min(clockSize * 0.16, 28)))
  // Leaves logical-pixel room for the centered stroke and its antialiasing.
  readonly property real edgeSafetyInset: 2
  readonly property real intendedSide: Math.ceil((
    Math.max(centerContent.implicitWidth, centerContent.implicitHeight)
      + innerPadding * 2 + strokeWidth + edgeSafetyInset * 2) / 2) * 2
  readonly property real contentSide: Math.max(0, Math.min(width, intendedSide))
  readonly property real contentScale: intendedSide > 0
    ? Math.min(1, contentSide / intendedSide)
    : 1
  readonly property real arcCenter: contentSide / 2
  readonly property real ringRadius: Math.max(
    0, arcCenter - strokeWidth / 2 - edgeSafetyInset)
  // Full rest/result rings; a distinct partial arc rotates during verification.
  // Never derived from password data, event count or token magnitude.
  readonly property real accentSweep: visualState === "authenticating" ? 278 : 360

  implicitWidth: intendedSide
  implicitHeight: contentSide

  Item {
    id: arcSquare
    objectName: "arcSquare"
    width: root.contentSide
    height: width
    anchors.horizontalCenter: parent.horizontalCenter

    Shape {
      id: arcShape
      objectName: "arcShape"
      anchors.fill: parent

      ShapePath {
        objectName: "trackPath"
        fillColor: "transparent"
        strokeColor: Qt.rgba(0.66, 0.75, 0.84, 0.22)
        strokeWidth: root.strokeWidth
        capStyle: ShapePath.FlatCap

        PathAngleArc {
          id: trackArc
          objectName: "trackArc"
          centerX: root.arcCenter
          centerY: root.arcCenter
          radiusX: root.ringRadius
          radiusY: root.ringRadius
          startAngle: -90
          sweepAngle: 360
        }
      }

      ShapePath {
        id: accentPath
        objectName: "accentPath"
        fillColor: "transparent"
        // Typing uses only the quiet track and its separate transient fragment.
        strokeColor: root.visualState === "typing" ? "transparent" : root.accentColor
        strokeWidth: root.strokeWidth
        capStyle: ShapePath.RoundCap

        PathAngleArc {
          id: accentArc
          objectName: "accentArc"
          centerX: root.arcCenter
          centerY: root.arcCenter
          radiusX: root.ringRadius
          radiusY: root.ringRadius
          startAngle: -90
          sweepAngle: root.accentSweep
        }
      }
    }

    Shape {
      id: waitingBreathShape
      objectName: "waitingBreathShape"
      anchors.fill: parent
      visible: root.visualState === "waiting" && root.waitingBreathOpacity > 0
      opacity: root.waitingBreathOpacity

      ShapePath {
        objectName: "waitingBreathPath"
        fillColor: "transparent"
        strokeColor: Qt.rgba(0.86, 0.94, 1.0, 1)
        strokeWidth: root.strokeWidth
        capStyle: ShapePath.FlatCap

        PathAngleArc {
          objectName: "waitingBreathArc"
          centerX: root.arcCenter
          centerY: root.arcCenter
          radiusX: root.ringRadius
          radiusY: root.ringRadius
          startAngle: -90
          sweepAngle: 360
        }
      }
    }

    Shape {
      id: typingPulseShape
      objectName: "typingPulseShape"
      anchors.fill: parent
      visible: root.visualState === "typing" && root.pulseOpacity > 0
      opacity: root.pulseOpacity
      transform: Rotation {
        origin.x: root.arcCenter
        origin.y: root.arcCenter
        angle: root.pulseOriginAngle + root.pulseAngle
      }

      ShapePath {
        objectName: "typingPulsePath"
        fillColor: "transparent"
        strokeColor: root.activeAccentColor
        strokeWidth: root.strokeWidth
        capStyle: ShapePath.RoundCap

        PathAngleArc {
          objectName: "typingPulseArc"
          centerX: root.arcCenter
          centerY: root.arcCenter
          radiusX: root.ringRadius
          radiusY: root.ringRadius
          startAngle: -90
          sweepAngle: root.typingPulseSweep
        }
      }
    }

    // Verification motion: a fast entry so a short PAM round trip is still
    // perceptible, then the steady loop. Leaving the state stops it at once.
    SequentialAnimation {
      id: authenticatingRotation
      running: root.visible && root.visualState === "authenticating"
      NumberAnimation {
        target: arcShape; property: "rotation"; from: 0; to: 70
        duration: 120; easing.type: Easing.OutCubic
      }
      NumberAnimation {
        target: arcShape; property: "rotation"; from: 70; to: 430
        duration: 1400; loops: Animation.Infinite
      }
      onRunningChanged: {
        if (!running) arcShape.rotation = 0
      }
    }

    SequentialAnimation {
      id: waitingBreathAnimation
      loops: root.waitingBreathCycles
      NumberAnimation {
        target: root; property: "waitingBreathOpacity"; from: 0
        to: root.waitingBreathPeak; duration: 520; easing.type: Easing.InOutSine
      }
      NumberAnimation {
        target: root; property: "waitingBreathOpacity"
        to: 0; duration: 680; easing.type: Easing.InOutSine
      }
    }

    SequentialAnimation {
      id: inputPulseAnimation
      // Restart motion at a new origin, including rapid input: never queue a
      // fragment, retain its visible position, or allocate objects per key.
      PropertyAction { target: root; property: "pulseAngle"; value: 0 }
      PropertyAction { target: root; property: "pulseOpacity"; value: 0 }
      ParallelAnimation {
        NumberAnimation {
          target: root
          property: "pulseAngle"
          from: 0
          to: 18
          duration: 260
          easing.type: Easing.OutCubic
        }
        SequentialAnimation {
          NumberAnimation {
            target: root
            property: "pulseOpacity"
            from: 0
            to: 1
            duration: 60
            easing.type: Easing.OutQuad
          }
          NumberAnimation {
            target: root
            property: "pulseOpacity"
            to: 0
            duration: 200
            easing.type: Easing.InQuad
          }
        }
      }
      PropertyAction { target: root; property: "pulseAngle"; value: 0 }
      PropertyAction { target: root; property: "pulseOriginAngle"; value: 0 }
    }

    Column {
      id: centerContent
      anchors.centerIn: parent
      spacing: root.contentSpacing
      scale: root.contentScale

      ClockBlock {
        id: clockBlock
        objectName: "arcClockBlock"
        anchors.horizontalCenter: parent.horizontalCenter
        displayDate: root.displayDate
        fontSize: root.clockSize
      }

      Rectangle {
        objectName: "arcClockSeparator"
        width: Math.round(Math.max(104, Math.min(root.clockSize * 1.2, 156)))
        height: 1
        radius: 1
        color: Qt.rgba(1, 0.98, 0.94, 0.36)
        anchors.horizontalCenter: parent.horizontalCenter
      }

      DateBlock {
        id: dateBlock
        objectName: "arcDateBlock"
        anchors.horizontalCenter: parent.horizontalCenter
        displayDate: root.displayDate
        weekdaySize: root.weekdaySize
        dateSize: root.dateSize
      }
    }
  }

  onInputPulseSerialChanged: {
    // Event-driven only, never per-frame, and only while the user is typing.
    // Rapid typing restarts the same animation instance instead of queueing
    // work; waiting/authenticating/failure/success stay quiet.
    if (root.visible && root.visualState === "typing") {
      inputPulseAnimation.stop()
      root.pulseOriginAngle = pulsePositions.nextAngle()
      inputPulseAnimation.restart()
    }
  }

  function stopWaitingBreath() {
    waitingBreathAnimation.stop()
    root.waitingBreathOpacity = 0
  }

  // Started only by entering waiting (creation, becoming visible, or a state
  // edge), never by repaint, resize, date or serial changes.
  function startWaitingBreath() {
    if (root.visible && root.visualState === "waiting") {
      waitingBreathAnimation.stop()
      root.waitingBreathOpacity = 0
      waitingBreathAnimation.start()
    }
  }

  Component.onCompleted: startWaitingBreath()

  Component.onDestruction: {
    waitingBreathAnimation.stop()
    inputPulseAnimation.stop()
  }

  onVisualStateChanged: {
    if (root.visualState === "waiting") startWaitingBreath()
    else stopWaitingBreath()
    // No insertion fragment may survive into an authentication/result state.
    if (root.visualState !== "typing") {
      inputPulseAnimation.stop()
      root.pulseAngle = 0
      root.pulseOriginAngle = 0
      root.pulseOpacity = 0
    }
  }

  onVisibleChanged: {
    if (root.visible) startWaitingBreath()
    else stopWaitingBreath()
    if (!root.visible) {
      inputPulseAnimation.stop()
      root.pulseAngle = 0
      root.pulseOriginAngle = 0
      root.pulseOpacity = 0
    }
  }
}
