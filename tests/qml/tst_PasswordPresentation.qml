import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "PasswordPresentation"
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
    id: passwordFieldComponent

    Components.PasswordField {
      fieldWidth: 230
      fieldHeight: 46
      onPasswordTextEdited: function(password) { passwordText = password }
    }
  }

  Component {
    id: signalSpy

    SignalSpy {}
  }

  function createField(properties) {
    var field = createTemporaryObject(
      passwordFieldComponent, testSurface, properties || {})
    verify(field !== null)
    wait(0)
    return field
  }

  function focusInput(field) {
    var input = findChild(field, "passwordInput")
    verify(input !== null)
    testWindow.requestActivate()
    field.forcePasswordFocus()
    tryVerify(function() { return input.focus })
    return input
  }

  function activeInputOrSkip(field) {
    if (Qt.platform.pluginName === "offscreen")
      skip("The offscreen platform cannot activate a top-level window")
    var input = focusInput(field)
    if (!input.activeFocus)
      skip("The active platform did not grant top-level keyboard focus")
    return input
  }

  function typeSecret() {
    keyClick(Qt.Key_S)
    keyClick(Qt.Key_E)
    keyClick(Qt.Key_C)
    keyClick(Qt.Key_R)
    keyClick(Qt.Key_E)
    keyClick(Qt.Key_T)
  }

  function test_fieldPresentationRemainsTheDefault() {
    var field = createField()
    var capsule = findChild(field, "passwordCapsule")
    var input = findChild(field, "passwordInput")
    var placeholder = findChild(field, "passwordPlaceholder")
    var hint = findChild(field, "concealedInputHint")

    compare(field.presentation, "field")
    compare(capsule.opacity, 1)
    compare(input.opacity, 1)
    compare(placeholder.opacity, 1)
    compare(hint.visible, false)
  }

  function test_concealedPreservesTextInputIdentityEnabledAndFocus() {
    var field = createField()
    var input = focusInput(field)
    var originalInput = input

    field.presentation = "concealed"
    wait(0)

    compare(findChild(field, "passwordInput"), originalInput)
    compare(input.enabled, true)
    compare(input.focus, true)
    if (Qt.platform.pluginName !== "offscreen")
      compare(input.activeFocus, true)
    compare(input.opacity, 0)
    compare(input.cursorVisible, false)

    field.presentation = "field"
    wait(0)
    compare(findChild(field, "passwordInput"), originalInput)
    compare(input.focus, true)
    if (Qt.platform.pluginName !== "offscreen")
      compare(input.activeFocus, true)
  }

  function test_concealedPreservesTypingAndSubmit() {
    var field = createField({ presentation: "concealed" })
    var input = activeInputOrSkip(field)
    var submitSpy = signalSpy.createObject(testSurface, {
      target: field,
      signalName: "submitPassword"
    })
    verify(submitSpy !== null)

    typeSecret()
    compare(input.text, "secret")
    compare(field.passwordText, "secret")

    keyClick(Qt.Key_Return)
    compare(submitSpy.count, 1)
    compare(submitSpy.signalArguments[0][0], "secret")
    compare(input.text, "")
    compare(field.passwordText, "")
  }

  function test_concealedPreservesEscapeControlUAndExternalReset() {
    var field = createField({ presentation: "concealed" })
    var input = activeInputOrSkip(field)

    keyClick(Qt.Key_F)
    keyClick(Qt.Key_I)
    keyClick(Qt.Key_R)
    keyClick(Qt.Key_S)
    keyClick(Qt.Key_T)
    keyClick(Qt.Key_U, Qt.ControlModifier)
    compare(input.text, "")

    keyClick(Qt.Key_S)
    keyClick(Qt.Key_E)
    keyClick(Qt.Key_C)
    keyClick(Qt.Key_O)
    keyClick(Qt.Key_N)
    keyClick(Qt.Key_D)
    keyClick(Qt.Key_Escape)
    compare(input.text, "")

    field.passwordText = "external"
    wait(0)
    compare(input.text, "external")
    field.passwordText = ""
    wait(0)
    compare(input.text, "")
  }

  function test_concealedHidesLengthAndUsesOnlyNeutralHint() {
    var field = createField({ presentation: "concealed" })
    var capsule = findChild(field, "passwordCapsule")
    var input = findChild(field, "passwordInput")
    var placeholder = findChild(field, "passwordPlaceholder")
    var hint = findChild(field, "concealedInputHint")
    var initialWidth = field.implicitWidth
    var initialHeight = field.implicitHeight

    compare(capsule.opacity, 0)
    compare(input.opacity, 0)
    compare(placeholder.opacity, 0)
    compare(hint.visible, true)
    compare(hint.text, "Type password")

    field.passwordText = "a"
    wait(0)
    compare(hint.text, "Type password")
    compare(field.implicitWidth, initialWidth)
    compare(field.implicitHeight, initialHeight)

    field.passwordText = "a much longer password"
    wait(0)
    compare(hint.text, "Type password")
    compare(field.implicitWidth, initialWidth)
    compare(field.implicitHeight, initialHeight)
  }

  function test_concealedKeepsErrorAndFingerprintStatusVisible() {
    var field = createField({
      presentation: "concealed",
      failureMessage: "Authentication failed",
      fingerprintConfigured: true
    })
    var status = findChild(field, "passwordStatusText")
    var fingerprint = findChild(field, "fingerprintIndicator")

    verify(status !== null)
    compare(status.visible, true)
    compare(status.text, "Authentication failed")
    verify(status.opacity > 0)
    verify(fingerprint !== null)
    compare(fingerprint.visible, true)
    verify(fingerprint.opacity > 0)
  }

  function test_concealedShowsCheckingOnlyDuringAuthentication() {
    var field = createField({ presentation: "concealed" })
    var hint = findChild(field, "concealedInputHint")

    compare(hint.text, "Type password")
    field.authenticatingPassword = true
    compare(hint.text, "Checking...")
    field.authenticatingPassword = false
    compare(hint.text, "Type password")
  }

  function test_switchingBackToFieldRestoresVisualsWithoutReconstruction() {
    var field = createField({ presentation: "concealed" })
    var input = findChild(field, "passwordInput")
    var capsule = findChild(field, "passwordCapsule")
    var placeholder = findChild(field, "passwordPlaceholder")
    var hint = findChild(field, "concealedInputHint")

    field.presentation = "field"
    wait(0)

    compare(findChild(field, "passwordInput"), input)
    compare(capsule.opacity, 1)
    compare(input.opacity, 1)
    compare(placeholder.opacity, 1)
    compare(hint.visible, false)
  }
}
