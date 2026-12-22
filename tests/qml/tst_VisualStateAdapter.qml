import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "VisualStateAdapter"
  when: windowShown
  width: 960
  height: 640

  Window {
    id: testWindow
    width: testCase.width
    height: testCase.height
    visible: true

    Item {
      id: testSurface
      anchors.fill: parent
    }
  }

  Component {
    id: adapterComponent

    Components.VisualStateAdapter {}
  }

  Component {
    id: signalSpy
    SignalSpy {}
  }

  Component {
    id: realSubmitComponent

    Item {
      id: harness
      property string passwordText: ""
      property bool authenticatingPassword: false
      property string failureMessage: ""
      property int failedAttempts: 0
      property bool inputEnabled: true
      property var observations: []
      property var submitEvents: []
      readonly property alias field: field
      readonly property alias adapter: adapter

      Components.VisualStateAdapter {
        id: adapter
        authenticatingPassword: harness.authenticatingPassword
        failureMessage: harness.failureMessage
        failedAttempts: harness.failedAttempts
        inputEnabled: harness.inputEnabled
        hasUserInput: harness.passwordText.length > 0
      }

      Components.PasswordField {
        id: field
        presentation: "concealed"
        passwordText: harness.passwordText
        authenticatingPassword: harness.authenticatingPassword
        failureMessage: harness.failureMessage
        inputEnabled: harness.inputEnabled
        onPasswordSubmissionStarted: {
          harness.submitEvents.push("started")
          adapter.observePasswordAttempt()
        }
        onPasswordTextEdited: function(password) {
          harness.submitEvents.push(password.length > 0 ? "edit" : "clear")
          harness.passwordText = password
        }
        onSubmitPassword: function(password) {
          harness.submitEvents.push("submit")
          harness.authenticatingPassword = true
        }
        onClearFailureRequested: harness.failureMessage = ""
      }

      Connections {
        target: adapter
        function onVisualStateChanged() {
          harness.observations.push({
            hasUserInput: adapter.hasUserInput,
            passwordAttemptPending: adapter.passwordAttemptPending,
            authenticatingPassword: adapter.authenticatingPassword,
            inputEnabled: adapter.inputEnabled,
            failureMessage: adapter.failureMessage,
            visualState: adapter.visualState
          })
        }
      }
    }
  }

  function createRealSubmitHarness() {
    var harness = createTemporaryObject(realSubmitComponent, testSurface)
    verify(harness !== null)
    wait(0)
    return harness
  }

  function activeRealInputOrSkip(harness) {
    if (Qt.platform.pluginName === "offscreen")
      skip("The offscreen platform cannot activate a top-level window")
    var input = findChild(harness.field, "passwordInput")
    verify(input !== null)
    testWindow.requestActivate()
    harness.field.forcePasswordFocus()
    tryVerify(function() { return input.activeFocus })
    return input
  }

  function observedStates(harness) {
    return harness.observations.map(function(value) { return value.visualState })
  }

  function test_realPasswordFieldReturnNeverEmitsTransientWaiting() {
    var harness = createRealSubmitHarness()
    var input = activeRealInputOrSkip(harness)

    keyClick(Qt.Key_S)
    compare(input.text, "s")
    compare(harness.adapter.visualState, "typing")
    harness.observations = []
    harness.submitEvents = []

    keyClick(Qt.Key_Return)
    compare(input.text, "")
    compare(harness.passwordText, "")
    compare(harness.adapter.passwordAttemptPending, true)
    compare(harness.adapter.visualState, "authenticating")
    compare(harness.submitEvents.join(","), "started,clear,submit")
    compare(observedStates(harness).join(","), "authenticating")
    compare(harness.observations[0].hasUserInput, true)
    compare(harness.observations[0].passwordAttemptPending, true)
    compare(harness.observations[0].authenticatingPassword, false)
    compare(harness.observations[0].inputEnabled, true)
    compare(harness.observations[0].failureMessage, "")
  }

  function test_realPasswordFieldCancelAndExternalResetNeverArmAttempt() {
    var harness = createRealSubmitHarness()
    var input = activeRealInputOrSkip(harness)

    keyClick(Qt.Key_A)
    compare(harness.adapter.visualState, "typing")
    keyClick(Qt.Key_Escape)
    compare(input.text, "")
    compare(harness.adapter.visualState, "waiting")
    compare(harness.adapter.passwordAttemptPending, false)

    keyClick(Qt.Key_B)
    compare(harness.adapter.visualState, "typing")
    keyClick(Qt.Key_U, Qt.ControlModifier)
    compare(input.text, "")
    compare(harness.adapter.visualState, "waiting")
    compare(harness.adapter.passwordAttemptPending, false)

    harness.passwordText = "external"
    compare(input.text, "external")
    compare(harness.adapter.visualState, "typing")
    harness.passwordText = ""
    compare(input.text, "")
    compare(harness.adapter.visualState, "waiting")
    compare(harness.adapter.passwordAttemptPending, false)

    harness.inputEnabled = false
    compare(harness.adapter.visualState, "waiting")
  }

  function test_realSubmitFailureRetryAndResetHaveNoTransientWaiting() {
    var harness = createRealSubmitHarness()
    activeRealInputOrSkip(harness)

    keyClick(Qt.Key_A)
    harness.observations = []
    keyClick(Qt.Key_Return)
    harness.authenticatingPassword = false
    harness.failedAttempts = 1
    harness.failureMessage = "Authentication failed (1)"
    compare(observedStates(harness).join(","), "authenticating,failure")
    compare(harness.adapter.passwordAttemptPending, false)
    compare(harness.adapter.failureSerial, 1)

    harness.observations = []
    keyClick(Qt.Key_B)
    compare(harness.adapter.visualState, "typing")
    keyClick(Qt.Key_Return)
    harness.authenticatingPassword = false
    harness.failedAttempts = 2
    harness.failureMessage = "Authentication failed (2)"
    compare(observedStates(harness).join(","), "typing,authenticating,failure")
    compare(harness.adapter.failureSerial, 2)
    compare(harness.adapter.passwordAttemptPending, false)

    harness.observations = []
    harness.failureMessage = ""
    harness.failedAttempts = 0
    compare(observedStates(harness).join(","), "waiting")
    compare(harness.adapter.failureSerial, 0)
    compare(harness.adapter.passwordAttemptPending, false)
    harness.inputEnabled = false
    compare(harness.adapter.visualState, "waiting")
  }

  function test_realSubmitSuccessIsOpportunisticAndCycleResetsLatch() {
    var harness = createRealSubmitHarness()
    activeRealInputOrSkip(harness)

    keyClick(Qt.Key_A)
    harness.observations = []
    keyClick(Qt.Key_Return)
    harness.authenticatingPassword = false
    compare(harness.adapter.visualState, "authenticating")
    harness.inputEnabled = false
    compare(observedStates(harness).join(","), "authenticating,success")
    harness.inputEnabled = true
    compare(harness.adapter.passwordAttemptPending, false)
    compare(harness.adapter.visualState, "waiting")
  }

  function createAdapter(properties) {
    var adapter = createTemporaryObject(adapterComponent, testSurface, properties || {})
    verify(adapter !== null)
    wait(0)
    return adapter
  }

  function stateSpy(adapter) {
    var spy = signalSpy.createObject(testSurface, {
      target: adapter,
      signalName: "visualStateChanged"
    })
    verify(spy !== null)
    return spy
  }

  function test_idleAndTypingUseOnlyLocalBooleanInterpretation() {
    var adapter = createAdapter()

    verify(!("passwordText" in adapter))
    verify(!("passwordLength" in adapter))
    compare(adapter.visualState, "waiting")
    adapter.hasUserInput = true
    compare(adapter.visualState, "typing")
    adapter.hasUserInput = false
    compare(adapter.visualState, "waiting")
    adapter.hasUserInput = true
    compare(adapter.visualState, "typing")
  }

  function test_authenticationLatchBridgesOutcomeOrdering() {
    var adapter = createAdapter()
    var spy = stateSpy(adapter)

    adapter.authenticatingPassword = true
    compare(adapter.visualState, "authenticating")
    compare(adapter.passwordAttemptPending, true)
    spy.clear()

    adapter.authenticatingPassword = false
    compare(adapter.visualState, "authenticating")
    compare(spy.count, 0)

    adapter.failedAttempts = 1
    adapter.failureMessage = "Authentication failed (1)"
    compare(adapter.visualState, "failure")
    compare(adapter.passwordAttemptPending, false)
    compare(spy.count, 1)
  }

  function test_submitArmsLatchBeforeServicePropertyUpdates() {
    var adapter = createAdapter()

    adapter.observePasswordAttempt()

    compare(adapter.passwordAttemptPending, true)
    compare(adapter.visualState, "authenticating")
  }

  function test_successRequiresAttemptAndHasNoTransientWaiting() {
    var adapter = createAdapter()
    var spy = stateSpy(adapter)

    adapter.authenticatingPassword = true
    spy.clear()
    adapter.authenticatingPassword = false
    adapter.inputEnabled = false

    compare(adapter.visualState, "success")
    compare(spy.count, 1)
  }

  function test_genericAndServicePreviewDisableStayWaiting() {
    var generic = createAdapter()
    generic.inputEnabled = false
    compare(generic.visualState, "waiting")

    var servicePreview = createAdapter({
      previewMode: false,
      inputEnabled: false,
      authenticatingPassword: false,
      failureMessage: "",
      failedAttempts: 0,
      hasUserInput: false
    })
    compare(servicePreview.visualState, "waiting")
  }

  function test_failureBeatsAuthenticatingAndDisabledInput() {
    var adapter = createAdapter({
      inputEnabled: false,
      authenticatingPassword: true,
      failureMessage: "Authentication failed"
    })

    compare(adapter.visualState, "failure")
  }

  function test_fingerprintAvailabilityNeverImpliesSuccess() {
    var adapter = createAdapter()

    verify(!("fingerprintConfigured" in adapter))
    compare(adapter.visualState, "waiting")
    adapter.inputEnabled = false
    compare(adapter.visualState, "waiting")
  }

  function test_newEnabledCycleClearsAttemptAndReturnsWaiting() {
    var adapter = createAdapter()
    adapter.authenticatingPassword = true
    adapter.authenticatingPassword = false
    adapter.inputEnabled = false
    compare(adapter.visualState, "success")

    adapter.inputEnabled = true
    compare(adapter.passwordAttemptPending, false)
    compare(adapter.visualState, "waiting")
  }

  function test_failureSerialUsesOnlyTheVisualEventNumber() {
    var adapter = createAdapter()

    compare(adapter.failureSerial, 0)
    adapter.failedAttempts = 1
    compare(adapter.failureSerial, 1)
    adapter.failedAttempts = 2
    compare(adapter.failureSerial, 2)
  }
}
