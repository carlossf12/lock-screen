import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "InputFeedbackIntegration"
  when: windowShown

  Window {
    id: testWindow
    width: 640
    height: 560
    visible: true
    Item { id: testSurface; anchors.fill: parent }
  }

  Component {
    id: harnessComponent
    Item {
      id: harness
      width: 640
      height: 560
      property string passwordText: ""
      readonly property alias field: field
      readonly property alias pulses: pulses
      readonly property alias host: host

      Components.InputPulseAdapter { id: pulses }
      Components.VisualStateAdapter {
        id: visual
        hasUserInput: harness.passwordText.length > 0
      }
      Components.CenterWidgetHost {
        id: host
        width: parent.width
        widget: "arc-clock"
        visualState: visual.visualState
        inputPulseSerial: pulses.effectiveInputPulseSerial
      }
      Components.PasswordField {
        id: field
        y: 440
        passwordText: harness.passwordText
        onPasswordTextEdited: function(password) { harness.passwordText = password }
        onPasswordSubmissionStarted: visual.observePasswordAttempt()
        onInputPulseRequested: pulses.observeInsertion()
      }
    }
  }

  Component { id: spyComponent; SignalSpy {} }

  function createHarness() {
    if (Qt.platform.pluginName === "offscreen")
      skip("The offscreen platform cannot activate a top-level window")
    var harness = createTemporaryObject(harnessComponent, testSurface)
    verify(harness !== null)
    wait(0)
    testWindow.requestActivate()
    harness.field.forcePasswordFocus()
    var input = findChild(harness.field, "passwordInput")
    verify(input !== null)
    tryVerify(function() { return input.activeFocus })
    verify(harness.host.loadedItem !== null)
    return harness
  }

  function test_realTypingReachesArcAndKeepsLoaderIdentity() {
    var harness = createHarness()
    var arc = harness.host.loadedItem
    var edges = createTemporaryObject(spyComponent, testSurface, {
      target: harness.pulses, signalName: "inputPulseSerialChanged"
    })
    keyClick(Qt.Key_A)
    compare(harness.pulses.inputPulseSerial, 1)
    compare(harness.host.inputPulseSerial, 1)
    compare(arc.inputPulseSerial, 1)
    compare(arc.visualState, "typing")
    tryVerify(function() { return arc.pulseAngle > 0 })
    verify(arc.pulseOpacity > 0)
    compare(findChild(arc, "accentPath").strokeColor.a, 0)
    keyClick(Qt.Key_B)
    compare(edges.count, 2)
    compare(arc.inputPulseSerial, 2)
    compare(harness.host.loadedItem, arc)
    tryCompare(arc, "pulseAngle", 0)
    compare(arc.pulseOpacity, 0)
  }

  function test_selectedDeletionDoesNotReachArc_data() {
    return [
      { tag: "Backspace", key: Qt.Key_Backspace },
      { tag: "Delete", key: Qt.Key_Delete }
    ]
  }

  function test_selectedDeletionDoesNotReachArc(data) {
    var harness = createHarness()
    var input = findChild(harness.field, "passwordInput")
    var arc = harness.host.loadedItem
    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    keyClick(Qt.Key_C)
    wait(300)
    tryCompare(arc, "pulseAngle", 0)
    var motion = createTemporaryObject(spyComponent, testSurface, {
      target: arc, signalName: "pulseAngleChanged"
    })
    var appearance = createTemporaryObject(spyComponent, testSurface, {
      target: arc, signalName: "pulseOpacityChanged"
    })
    var position = createTemporaryObject(spyComponent, testSurface, {
      target: arc, signalName: "pulseOriginAngleChanged"
    })
    input.select(0, 2)
    keyClick(data.key)
    compare(input.text, "c")
    compare(harness.pulses.inputPulseSerial, 3)
    compare(harness.host.inputPulseSerial, 3)
    compare(arc.inputPulseSerial, 3)
    compare(arc.visualState, "typing")
    wait(300)
    compare(motion.count, 0)
    compare(appearance.count, 0)
    compare(position.count, 0)
    compare(arc.pulseAngle, 0)
    compare(arc.pulseOriginAngle, 0)
    compare(arc.pulseOpacity, 0)
    compare(harness.host.loadedItem, arc)
  }

  function test_selectedReplacementReachesArcExactlyOnce() {
    var harness = createHarness()
    var input = findChild(harness.field, "passwordInput")
    var arc = harness.host.loadedItem
    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    wait(300)
    tryCompare(arc, "pulseAngle", 0)
    var insertion = createTemporaryObject(spyComponent, testSurface, {
      target: harness.field, signalName: "inputPulseRequested"
    })
    input.select(0, 2)
    keyClick(Qt.Key_C)
    compare(input.text, "c")
    compare(insertion.count, 1)
    compare(insertion.signalArguments[0].length, 0)
    compare(harness.pulses.inputPulseSerial, 3)
    compare(harness.host.inputPulseSerial, 3)
    compare(arc.inputPulseSerial, 3)
    tryVerify(function() { return arc.pulseAngle > 0 })
    verify(arc.pulseOpacity > 0)
    tryCompare(arc, "pulseAngle", 0)
    compare(arc.pulseOpacity, 0)
    compare(harness.host.loadedItem, arc)
  }
}
