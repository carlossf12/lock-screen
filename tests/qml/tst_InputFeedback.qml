import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "InputFeedback"
  when: windowShown
  width: 520
  height: 260

  Window {
    id: testWindow
    width: testCase.width
    height: testCase.height
    color: "#20242b"
    visible: true

    Item {
      id: testSurface
      anchors.fill: parent
    }
  }

  Component {
    id: harnessComponent

    Item {
      id: harness
      property string passwordText: ""
      readonly property alias field: field

      Components.PasswordField {
        id: field
        fieldWidth: 230
        fieldHeight: 46
        passwordText: harness.passwordText
        onPasswordTextEdited: function(password) { harness.passwordText = password }
      }
    }
  }

  Component {
    id: signalSpy
    SignalSpy {}
  }

  function createHarness() {
    var harness = createTemporaryObject(harnessComponent, testSurface)
    verify(harness !== null)
    wait(0)
    return harness
  }

  function activateInput(harness) {
    if (Qt.platform.pluginName === "offscreen")
      skip("The offscreen platform cannot activate a top-level window")
    var input = findChild(harness.field, "passwordInput")
    verify(input !== null)
    testWindow.requestActivate()
    harness.field.forcePasswordFocus()
    tryVerify(function() { return input.activeFocus })
    return input
  }

  function pulseSpyFor(field) {
    var spy = signalSpy.createObject(testSurface, {
      target: field,
      signalName: "inputPulseRequested"
    })
    verify(spy !== null)
    return spy
  }

  function test_firstInsertionEmitsExactlyOnePayloadFreePulse() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    compare(input.text, "a")
    compare(spy.count, 1)
    // A payload-free signal exposes no character, password, or length argument.
    compare(spy.signalArguments[0].length, 0)
  }

  function test_eachAdditionalInsertionEmitsOneMorePulse() {
    var harness = createHarness()
    activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    compare(spy.count, 1)
    keyClick(Qt.Key_B)
    compare(spy.count, 2)
    keyClick(Qt.Key_C)
    compare(spy.count, 3)
  }

  function test_replacingSelectedCharacterStillEmitsOnePulse() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    compare(spy.count, 2)

    input.select(0, 1)
    keyClick(Qt.Key_C)
    compare(input.text, "cb")
    compare(spy.count, 3)
    compare(spy.signalArguments[2].length, 0)
  }

  function test_replacingLongerSelectionStillEmitsOnePulse() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    compare(spy.count, 2)

    input.select(0, 2)
    keyClick(Qt.Key_C)
    compare(input.text, "c")
    compare(spy.count, 3)
    compare(spy.signalArguments[2].length, 0)
  }

  function test_rapidInsertionProducesDistinctInsertionEvents() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    var letters = [Qt.Key_S, Qt.Key_E, Qt.Key_C, Qt.Key_R, Qt.Key_E, Qt.Key_T]
    for (var i = 0; i < letters.length; i += 1) keyClick(letters[i])

    compare(input.text, "secret")
    compare(spy.count, 6)
  }

  function test_backspaceIsNotAnInsertion() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    compare(spy.count, 2)

    keyClick(Qt.Key_Backspace)
    compare(input.text, "a")
    compare(spy.count, 2)
  }

  function test_backspaceOverSelectedRangeIsNotAnInsertion() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)
    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    keyClick(Qt.Key_C)
    compare(spy.count, 3)

    input.select(0, 2)
    keyClick(Qt.Key_Backspace)
    compare(input.text, "c")
    compare(spy.count, 3)
  }

  function test_deleteOverSelectedRangeIsNotAnInsertion() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)
    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    keyClick(Qt.Key_C)
    compare(spy.count, 3)

    input.select(0, 2)
    keyClick(Qt.Key_Delete)
    compare(input.text, "c")
    compare(spy.count, 3)
  }

  function test_selectedControlKeyDoesNotPulse_data() {
    return [
      { tag: "Escape", key: Qt.Key_Escape, modifiers: Qt.NoModifier },
      { tag: "Ctrl-U", key: Qt.Key_U, modifiers: Qt.ControlModifier },
      { tag: "Return", key: Qt.Key_Return, modifiers: Qt.NoModifier },
      { tag: "Enter", key: Qt.Key_Enter, modifiers: Qt.NoModifier }
    ]
  }

  function test_selectedControlKeyDoesNotPulse(data) {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)
    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    input.select(0, 2)
    keyClick(data.key, data.modifiers)
    compare(input.text, "")
    compare(spy.count, 2)
  }

  function test_deleteIsNotAnInsertion() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    compare(spy.count, 2)

    keyClick(Qt.Key_Left)
    keyClick(Qt.Key_Delete)
    compare(input.text, "a")
    compare(spy.count, 2)
  }

  function test_escapeClearIsNotAnInsertion() {
    var harness = createHarness()
    activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    compare(spy.count, 1)

    keyClick(Qt.Key_Escape)
    compare(harness.passwordText, "")
    compare(spy.count, 1)
  }

  function test_controlUClearIsNotAnInsertion() {
    var harness = createHarness()
    var input = activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    compare(spy.count, 2)

    keyClick(Qt.Key_U, Qt.ControlModifier)
    compare(input.text, "")
    compare(spy.count, 2)
  }

  function test_submitClearIsNotAnInsertion() {
    var harness = createHarness()
    activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    compare(spy.count, 1)

    keyClick(Qt.Key_Return)
    compare(harness.passwordText, "")
    compare(spy.count, 1)
  }

  function test_externalResetIsNotAnInsertion() {
    var harness = createHarness()
    activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    harness.passwordText = "external"
    wait(0)
    compare(spy.count, 0)

    harness.passwordText = ""
    wait(0)
    compare(spy.count, 0)
  }

  function test_payloadFreeSignalNeverCarriesSecretData() {
    var harness = createHarness()
    activateInput(harness)
    var spy = pulseSpyFor(harness.field)

    keyClick(Qt.Key_A)
    keyClick(Qt.Key_B)
    compare(spy.count, 2)

    for (var i = 0; i < spy.count; i += 1) {
      compare(spy.signalArguments[i].length, 0)
    }
    // The visual event API must not expose any password-bearing property.
    verify(!("inputPulseText" in harness.field))
    verify(!("inputPulseLength" in harness.field))
  }
}
