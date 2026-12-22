import QtQuick

Item {
  id: root

  property string widget: "clock"
  property date displayDate: new Date()
  property int clockSize: 128
  property int weekdaySize: 22
  property int dateSize: 16
  property int contentSpacing: 12
  property string visualState: "waiting"
  property int failureSerial: 0
  // Forwarded payload-free insertion token; changing it must never recreate
  // the loaded item, only update a property on the existing one.
  property int inputPulseSerial: 0

  readonly property string resolvedWidget: resolveWidget(widget)
  readonly property string resolvedVisualState: resolveVisualState(visualState)
  readonly property alias loadedItem: widgetLoader.item

  implicitWidth: loadedItem ? loadedItem.implicitWidth : 0
  implicitHeight: loadedItem ? loadedItem.implicitHeight : 0
  visible: loadedItem !== null

  function resolveWidget(value) {
    switch (value) {
    case "arc-clock":
    case "animated-lock":
    case "clock":
    case "none":
      return value
    default:
      return "clock"
    }
  }

  function componentFor(value) {
    switch (value) {
    case "arc-clock":
      return arcClockComponent
    case "animated-lock":
      return animatedLockComponent
    case "none":
      return undefined
    default:
      return clockComponent
    }
  }

  function resolveVisualState(value) {
    switch (value) {
    case "waiting":
    case "typing":
    case "authenticating":
    case "failure":
    case "success":
      return value
    default:
      return "waiting"
    }
  }

  Component {
    id: clockComponent

    ClockWidget {
      width: root.width
      displayDate: root.displayDate
      clockSize: root.clockSize
      weekdaySize: root.weekdaySize
      dateSize: root.dateSize
      contentSpacing: root.contentSpacing
    }
  }

  Component {
    id: arcClockComponent

    ArcClockWidget {
      width: root.width
      displayDate: root.displayDate
      clockSize: root.clockSize
      weekdaySize: root.weekdaySize
      dateSize: root.dateSize
      contentSpacing: root.contentSpacing
      visualState: root.resolvedVisualState
      failureSerial: root.failureSerial
      inputPulseSerial: root.inputPulseSerial
    }
  }

  Component {
    id: animatedLockComponent

    AnimatedLockWidget {
      width: root.width
      clockSize: root.clockSize
      visualState: root.resolvedVisualState
      failureSerial: root.failureSerial
      inputPulseSerial: root.inputPulseSerial
      open: root.resolvedVisualState === "success"
    }
  }

  Loader {
    id: widgetLoader
    width: root.width
    sourceComponent: root.componentFor(root.resolvedWidget)
  }
}
