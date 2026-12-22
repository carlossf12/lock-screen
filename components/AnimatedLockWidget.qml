import QtQuick
import QtQuick.Shapes

// Generic padlock whose own parts express the shared visual states. There is
// no exterior ring: colour, typing flashes, the key turn, the shake and the
// shackle opening all live on the shackle, body and keyhole.
Item {
  id: root
  objectName: "animatedLockWidget"

  property int clockSize: 128
  property bool open: false
  property string visualState: "waiting"
  property int failureSerial: 0
  // Opaque, payload-free change token shared with the Arc Clock. It only means
  // "a character insertion occurred"; the lock never reads its value as a
  // length, count, or progress.
  property int inputPulseSerial: 0
  property real shakeOffset: 0
  // One transient typing flash: zone 0 keyhole, 1 left shackle side, 2 right
  // shackle side, -1 none. Both return to rest after every flash.
  property int pulseZone: -1
  property real pulseLevel: 0
  property real keyholeAngle: 0
  // Presentation tuning for visual acceptance, not an authentication contract.
  readonly property int typingPulseDuration: 340

  QtObject {
    id: pulseZones
    // Reproducible visual variation, not security randomness or input history.
    // Only event edges advance this fixed-size state; token values are unused.
    property int state: 0x2f6b4a1d
    property int lastZone: -1

    function next() {
      var value = state
      value ^= value << 13
      value ^= value >>> 17
      value ^= value << 5
      state = value
      var zone = (value >>> 0) % 3
      // Never repeat the previous zone; pick either remaining one so the
      // sequence does not settle into a fixed three-step alternation.
      if (zone === lastZone) zone = (lastZone + 1 + ((value >>> 9) & 1)) % 3
      lastZone = zone
      return zone
    }
  }

  // Parts are painted opaque and the whole lock is composited once at
  // lockOpacity, so overlapping strokes (legs in the body border, keyhole
  // head over its slot, flashes over the shackle) never show alpha seams.
  readonly property real lockOpacity: 0.94
  readonly property color neutralLockColor: Qt.rgba(1, 0.98, 0.94, 1)
  readonly property color activeLockColor: Qt.rgba(0.50, 0.75, 1.0, 1)
  readonly property color failureLockColor: Qt.rgba(1, 0.36, 0.32, 1)
  readonly property color successLockColor: Qt.rgba(0.43, 0.85, 0.55, 1)
  readonly property color typingFlashColor: activeLockColor
  // Single colour source for every lock part, so no state can tint only an
  // auxiliary element.
  readonly property color stateColor: {
    if (visualState === "failure") return failureLockColor
    if (visualState === "success") return successLockColor
    if (visualState === "authenticating") return activeLockColor
    return neutralLockColor
  }

  readonly property real intendedSide: Math.ceil(
    Math.max(204, Math.min(clockSize * 2.12, 318)) / 2) * 2
  readonly property real contentSide: Math.max(0, Math.min(width, intendedSide))

  // Project-selected generic lock geometry: a compact body and slimmer
  // shackle leave room for the shake and the bounded opening transform.
  // Every dimension scales from the same square, including at zero width.
  readonly property real drawSide: contentSide * 0.78
  readonly property real lockTop: (contentSide - drawSide) / 2
  readonly property real centerX: contentSide / 2
  readonly property real bodyWidth: drawSide * 0.72
  readonly property real bodyHeight: drawSide * 0.50
  readonly property real bodyTop: lockTop + drawSide * 0.44
  readonly property real bodyStroke: drawSide * 0.06
  readonly property real bodyRadius: drawSide * 0.10
  readonly property real shackleRadius: drawSide * 0.16
  readonly property real shackleStroke: drawSide * 0.06
  readonly property real shackleCenterY: lockTop + drawSide * 0.24
  readonly property real shackleLegBottom: lockTop + drawSide * 0.5
  readonly property real shackleTop: shackleCenterY - shackleRadius - shackleStroke / 2
  readonly property real shackleHeight: Math.max(0, shackleLegBottom - shackleTop)
  // With the -22 degree turn, this lift clears the pivot leg from the body
  // border while the swung corner stays inside the square (see tests).
  readonly property real shackleOpenLift: shackleHeight * 0.16
  readonly property real keyholeDiameter: drawSide * 0.11
  readonly property real keyholeCenterY: lockTop + drawSide * 0.68

  implicitWidth: intendedSide
  implicitHeight: contentSide

  Item {
    id: lockSquare
    objectName: "animatedLockSquare"
    width: root.contentSide
    height: width
    anchors.horizontalCenter: parent.horizontalCenter
    transform: Translate { x: root.shakeOffset }
    opacity: root.lockOpacity
    layer.enabled: width > 0
    layer.samples: 4
    layer.smooth: true

    // Lock shackle: a stroked U whose local geometry is constant. Only the
    // whole Item transform (y/rotation) animates, so no Shape is
    // retriangulated per frame. The side flashes ride the same transform.
    Item {
      id: shackle
      objectName: "lockShackle"
      width: root.shackleRadius * 2 + root.shackleStroke
      height: root.shackleHeight
      x: root.centerX - width / 2
      y: root.open ? root.shackleTop - root.shackleOpenLift : root.shackleTop
      rotation: root.open ? -22 : 0
      transformOrigin: Item.BottomLeft

      readonly property real bendY: root.shackleCenterY - root.shackleTop

      Behavior on y {
        NumberAnimation {
          duration: root.open ? 190 : 160
          easing.type: Easing.OutCubic
        }
      }

      Behavior on rotation {
        NumberAnimation {
          duration: root.open ? 190 : 160
          easing.type: Easing.OutCubic
        }
      }

      Shape {
        anchors.fill: parent

        ShapePath {
          objectName: "lockShacklePath"
          fillColor: "transparent"
          strokeColor: root.stateColor
          strokeWidth: root.shackleStroke
          capStyle: ShapePath.FlatCap

          PathMove { x: shackle.width / 2 - root.shackleRadius; y: shackle.height }
          PathLine { x: shackle.width / 2 - root.shackleRadius; y: shackle.bendY }
          PathAngleArc {
            centerX: shackle.width / 2
            centerY: shackle.bendY
            radiusX: root.shackleRadius
            radiusY: root.shackleRadius
            startAngle: 180
            sweepAngle: 180
          }
          PathLine { x: shackle.width / 2 + root.shackleRadius; y: shackle.height }
        }
      }

      // Left side of the shackle: leg plus the quarter bend above it.
      Shape {
        id: leftFlash
        objectName: "lockShackleLeftFlash"
        anchors.fill: parent
        opacity: root.pulseZone === 1 ? root.pulseLevel : 0
        visible: opacity > 0

        ShapePath {
          fillColor: "transparent"
          strokeColor: root.typingFlashColor
          strokeWidth: root.shackleStroke
          capStyle: ShapePath.FlatCap

          PathMove { x: shackle.width / 2 - root.shackleRadius; y: shackle.height }
          PathLine { x: shackle.width / 2 - root.shackleRadius; y: shackle.bendY }
          PathAngleArc {
            centerX: shackle.width / 2
            centerY: shackle.bendY
            radiusX: root.shackleRadius
            radiusY: root.shackleRadius
            startAngle: 180
            sweepAngle: 90
          }
        }
      }

      Shape {
        id: rightFlash
        objectName: "lockShackleRightFlash"
        anchors.fill: parent
        opacity: root.pulseZone === 2 ? root.pulseLevel : 0
        visible: opacity > 0

        ShapePath {
          fillColor: "transparent"
          strokeColor: root.typingFlashColor
          strokeWidth: root.shackleStroke
          capStyle: ShapePath.FlatCap

          PathMove { x: shackle.width / 2 + root.shackleRadius; y: shackle.height }
          PathLine { x: shackle.width / 2 + root.shackleRadius; y: shackle.bendY }
          PathAngleArc {
            centerX: shackle.width / 2
            centerY: shackle.bendY
            radiusX: root.shackleRadius
            radiusY: root.shackleRadius
            startAngle: 0
            sweepAngle: -90
          }
        }
      }
    }

    Rectangle {
      id: lockBody
      objectName: "lockBody"
      x: root.centerX - root.bodyWidth / 2
      y: root.bodyTop
      width: root.bodyWidth
      height: root.bodyHeight
      radius: root.bodyRadius
      color: "transparent"
      border.color: root.stateColor
      border.width: root.bodyStroke
    }

    // Keyhole: a round head and a slot below it, so a turn is visible. It
    // rotates about the head centre and scales slightly when it flashes.
    Item {
      id: keyhole
      objectName: "lockKeyhole"
      width: root.keyholeDiameter
      height: root.keyholeDiameter * 1.9
      x: root.centerX - width / 2
      y: root.keyholeCenterY - root.keyholeDiameter / 2
      scale: root.pulseZone === 0 ? 1 + 0.22 * root.pulseLevel : 1
      transformOrigin: Item.Top
      transform: Rotation {
        origin.x: keyhole.width / 2
        origin.y: root.keyholeDiameter / 2
        angle: root.keyholeAngle
      }

      Rectangle {
        id: keyholeSlot
        objectName: "lockKeyholeSlot"
        width: parent.width * 0.42
        height: parent.height - root.keyholeDiameter / 2
        x: (parent.width - width) / 2
        y: root.keyholeDiameter / 2
        radius: width / 3
        color: root.stateColor
      }

      Rectangle {
        id: keyholeCircle
        objectName: "lockKeyholeCircle"
        width: parent.width
        height: width
        radius: width / 2
        color: root.stateColor
      }

      Item {
        id: keyholeFlash
        objectName: "lockKeyholeFlash"
        anchors.fill: parent
        opacity: root.pulseZone === 0 ? root.pulseLevel : 0
        visible: opacity > 0

        Rectangle {
          width: keyholeSlot.width
          height: keyholeSlot.height
          x: keyholeSlot.x
          y: keyholeSlot.y
          radius: keyholeSlot.radius
          color: root.typingFlashColor
        }
        Rectangle {
          width: keyholeCircle.width
          height: width
          radius: width / 2
          color: root.typingFlashColor
        }
      }
    }
  }

  SequentialAnimation {
    id: inputPulseAnimation
    // One flash at a time: a new insertion restarts this single instance at a
    // new zone instead of queueing work or allocating objects.
    NumberAnimation {
      target: root; property: "pulseLevel"; from: 0; to: 1
      duration: 70; easing.type: Easing.OutQuad
    }
    NumberAnimation {
      target: root; property: "pulseLevel"; to: 0
      duration: root.typingPulseDuration - 70; easing.type: Easing.InQuad
    }
    PropertyAction { target: root; property: "pulseZone"; value: -1 }
  }

  // Key turn while the password is verified: a fast entry so even a short PAM
  // round trip shows motion, then a steady loop. It runs only in this state.
  SequentialAnimation {
    id: keyTurnAnimation
    running: root.visible && root.visualState === "authenticating"
    NumberAnimation {
      target: root; property: "keyholeAngle"; from: 0; to: 80
      duration: 120; easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root; property: "keyholeAngle"; from: 80; to: 440
      duration: 1000; loops: Animation.Infinite
    }
    onRunningChanged: {
      if (!running) root.keyholeAngle = 0
    }
  }

  SequentialAnimation {
    id: failureShake

    NumberAnimation { target: root; property: "shakeOffset"; to: -7; duration: 45 }
    NumberAnimation { target: root; property: "shakeOffset"; to: 7; duration: 70 }
    NumberAnimation { target: root; property: "shakeOffset"; to: -5; duration: 55 }
    NumberAnimation { target: root; property: "shakeOffset"; to: 5; duration: 45 }
    NumberAnimation { target: root; property: "shakeOffset"; to: 0; duration: 45 }
  }

  function replayFailure() {
    if (visualState === "failure") failureShake.restart()
  }

  function resetTypingPulse() {
    inputPulseAnimation.stop()
    root.pulseLevel = 0
    root.pulseZone = -1
  }

  onVisualStateChanged: {
    if (visualState === "failure") replayFailure()
    // Rest identically in every non-typing state.
    if (visualState !== "typing") resetTypingPulse()
  }

  onVisibleChanged: {
    if (!visible) resetTypingPulse()
  }

  onFailureSerialChanged: {
    if (visualState === "failure") replayFailure()
  }

  onInputPulseSerialChanged: {
    // Event-driven only and only while typing; the token value is unused.
    if (root.visible && root.visualState === "typing") {
      inputPulseAnimation.stop()
      root.pulseLevel = 0
      root.pulseZone = pulseZones.next()
      inputPulseAnimation.restart()
    }
  }

  Component.onDestruction: {
    inputPulseAnimation.stop()
    keyTurnAnimation.stop()
    failureShake.stop()
  }
}
