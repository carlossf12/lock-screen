import QtQuick
import QtQuick.Controls
import "../../../components" as Components

// Non-locking visual harness. No field, credentials, Service or session lock.
Rectangle {
  id: root
  width: 920
  height: 740
  color: "#111822"
  property bool previewMode: true
  property int remainingEvents: 0
  property string scenario: "Waiting"
  readonly property alias loadedArc: host.loadedItem
  property var scenarioNames: ["Waiting", "One pulse", "Repeated pulses",
    "Rapid typing", "Authenticating", "Failure", "Success"]

  Components.InputPulseAdapter {
    id: pulse
    previewMode: root.previewMode
  }
  Components.VisualStateAdapter {
    id: visual
    previewMode: root.previewMode
    previewVisualState: "waiting"
  }

  function showScenario(index) {
    if (!root.previewMode) return
    burst.stop()
    root.remainingEvents = 0
    root.scenario = root.scenarioNames[index]
    visual.previewVisualState = "waiting"
    if (index >= 1 && index <= 3) {
      visual.previewVisualState = "typing"
      pulse.previewInputPulseSerial += 1
      root.remainingEvents = index === 2 ? 2 : index === 3 ? 7 : 0
      burst.interval = index === 3 ? 70 : 620
      if (root.remainingEvents > 0) burst.start()
    } else {
      visual.previewVisualState = index === 4 ? "authenticating"
        : index === 5 ? "failure" : index === 6 ? "success" : "waiting"
    }
  }

  Timer {
    id: burst
    repeat: true
    onTriggered: {
      if (!root.previewMode || root.remainingEvents <= 0) {
        stop()
        return
      }
      pulse.previewInputPulseSerial += 1
      root.remainingEvents -= 1
      if (root.remainingEvents === 0) stop()
    }
  }

  Text {
    x: 28
    y: 22
    text: "Arc feedback · non-locking preview"
    color: "#fffaf2"
    font.pixelSize: 22
  }
  Text {
    x: 28
    y: 58
    text: root.scenario
    color: "#a8bfd6"
    font.pixelSize: 16
  }
  Components.CenterWidgetHost {
    id: host
    objectName: "arcFeedbackHost"
    width: parent.width
    y: 118
    widget: "arc-clock"
    displayDate: new Date(2026, 9, 12, 10, 8)
    visualState: visual.visualState
    inputPulseSerial: pulse.effectiveInputPulseSerial
  }
  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    y: 604
    text: "One transient fragment · no cumulative progress · no authentication"
    color: "#a8bfd6"
    font.pixelSize: 14
  }
  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    y: 650
    spacing: 6
    Repeater {
      model: root.scenarioNames
      Button {
        required property string modelData
        required property int index
        text: modelData
        enabled: root.previewMode
        onClicked: root.showScenario(index)
      }
    }
  }
}
