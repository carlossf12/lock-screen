import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

// Combined Service 4.6.1 input guards (autorepeat, wake, focus) and F11
// payload-free insertion pulses, exercised through the production
// PasswordField key path and the real adapters/host used by LockView.
TestCase {
  id: testCase
  name: "ServiceF11InputIntegration"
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
      property var events: []
      readonly property alias field: field
      readonly property alias pulses: pulses
      readonly property alias visual: visual
      readonly property alias host: host

      Components.InputPulseAdapter { id: pulses }
      Components.VisualStateAdapter {
        id: visual
        hasUserInput: harness.passwordText.length > 0
        onVisualStateChanged: harness.events.push("state:" + visualState)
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
        onPasswordTextEdited: function(password) {
          harness.events.push(password.length === 0 ? "cleared" : "edited")
          harness.passwordText = password
        }
        onPasswordSubmissionStarted: {
          harness.events.push("submissionStarted")
          visual.observePasswordAttempt()
        }
        onSubmitPassword: function(password) { harness.events.push("submit") }
        onInputPulseRequested: pulses.observeInsertion()
      }
    }
  }

  Component {
    id: signalSpy
    SignalSpy {}
  }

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

  function typeAbcd(harness) {
    keyClick(Qt.Key_A); keyClick(Qt.Key_B); keyClick(Qt.Key_C); keyClick(Qt.Key_D)
    compare(findChild(harness.field, "passwordInput").text, "abcd")
    compare(harness.pulses.inputPulseSerial, 4)
  }

  function repeatEvent(key, text) {
    return { key: key, text: text, isAutoRepeat: true, modifiers: Qt.NoModifier, accepted: false }
  }

  // A. A discarded autorepeat over a selection leaves no pending replacement:
  // a later non-insertion edit must not be reported as an insertion.
  function test_discardedAutoRepeatLeavesNoPendingReplacement() {
    var harness = createHarness()
    var input = findChild(harness.field, "passwordInput")
    typeAbcd(harness)
    input.select(0, 2)
    var event = repeatEvent(Qt.Key_X, "x")
    harness.field.handleKeyPress(event)
    verify(event.accepted)
    compare(input.text, "abcd")
    compare(harness.field.replacementInsertionPending, false)
    compare(harness.pulses.inputPulseSerial, 4)
    input.remove(0, 2)
    compare(input.text, "cd")
    compare(harness.pulses.inputPulseSerial, 4)
  }

  // B. The next valid insertion after a discarded autorepeat yields exactly one pulse.
  function test_validInsertionAfterDiscardedRepeatPulsesOnce() {
    var harness = createHarness()
    var input = findChild(harness.field, "passwordInput")
    typeAbcd(harness)
    input.select(0, 2)
    harness.field.handleKeyPress(repeatEvent(Qt.Key_X, "x"))
    compare(harness.pulses.inputPulseSerial, 4)
    keyClick(Qt.Key_Y)
    compare(input.text, "ycd")
    compare(harness.pulses.inputPulseSerial, 5)
    compare(harness.field.replacementInsertionPending, false)
  }

  // C. Deletion, including allowed Backspace/Delete autorepeat, never pulses.
  function test_selectedDeletionAndDeletionRepeatNeverPulse_data() {
    return [{ tag: "Backspace", key: Qt.Key_Backspace, text: "\b" },
            { tag: "Delete", key: Qt.Key_Delete, text: "\u007f" }]
  }
  function test_selectedDeletionAndDeletionRepeatNeverPulse(data) {
    var harness = createHarness()
    var input = findChild(harness.field, "passwordInput")
    typeAbcd(harness)
    var event = repeatEvent(data.key, data.text)
    input.select(1, 3)
    harness.field.handleKeyPress(event)
    verify(!event.accepted)
    compare(harness.field.replacementInsertionPending, false)
    keyClick(data.key)
    compare(input.text, "ad")
    compare(harness.pulses.inputPulseSerial, 4)
  }

  // D. Escape and Ctrl-U clear through the parent binding without a pulse.
  function test_escapeAndCtrlUClearWithoutPulse_data() {
    return [{ tag: "Escape", key: Qt.Key_Escape, modifiers: Qt.NoModifier },
            { tag: "Ctrl-U", key: Qt.Key_U, modifiers: Qt.ControlModifier }]
  }
  function test_escapeAndCtrlUClearWithoutPulse(data) {
    var harness = createHarness()
    var input = findChild(harness.field, "passwordInput")
    typeAbcd(harness)
    input.select(0, 2)
    keyClick(data.key, data.modifiers)
    compare(input.text, "")
    compare(harness.passwordText, "")
    compare(harness.pulses.inputPulseSerial, 4)
    compare(harness.field.replacementInsertionPending, false)
    keyClick(Qt.Key_Z)
    compare(input.text, "z")
    compare(harness.pulses.inputPulseSerial, 5)
  }

  // E. Focus loss/restoration emits no pulse, respects a focused sibling and
  // stays inactive while authenticating.
  function test_focusRecoveryEmitsNoPulseAndNoLoop() {
    var harness = createHarness()
    var input = findChild(harness.field, "passwordInput")
    typeAbcd(harness)
    var focusChanges = 0
    var counter = function() { focusChanges += 1 }
    input.activeFocusChanged.connect(counter)
    // Lost keyboard focus (VT/DPMS): the window keeps only its content item.
    input.focus = false
    tryCompare(input, "activeFocus", true)
    wait(50)
    verify(focusChanges <= 2, "focus restoration must not loop")
    compare(harness.pulses.inputPulseSerial, 4)
    // A focused sibling is left alone.
    testSurface.forceActiveFocus()
    harness.field.restorePasswordFocus()
    wait(50)
    verify(testSurface.activeFocus)
    // No restoration while authenticating; restoration resumes afterwards.
    harness.field.authenticatingPassword = true
    testSurface.focus = false
    harness.field.restorePasswordFocus()
    wait(50)
    verify(!input.activeFocus)
    harness.field.authenticatingPassword = false
    tryCompare(input, "activeFocus", true)
    compare(input.text, "abcd")
    compare(harness.pulses.inputPulseSerial, 4)
    input.activeFocusChanged.disconnect(counter)
  }

  // F. DEC-001 order: submissionStarted -> clear -> submit, no pulse on clear,
  // typing -> authenticating without a transient waiting, single success.
  function test_submitOrderHasNoTransientWaitingOrPulse() {
    var harness = createHarness()
    typeAbcd(harness)
    compare(harness.visual.visualState, "typing")
    harness.events = []
    keyClick(Qt.Key_Return)
    compare(harness.events.filter(function(e) { return e.indexOf("state:") !== 0 }),
            ["submissionStarted", "cleared", "submit"])
    compare(harness.pulses.inputPulseSerial, 4)
    harness.field.authenticatingPassword = true
    harness.visual.authenticatingPassword = true
    compare(harness.visual.visualState, "authenticating")
    verify(harness.events.indexOf("state:waiting") === -1)
    harness.visual.authenticatingPassword = false
    harness.visual.inputEnabled = false
    compare(harness.visual.visualState, "success")
    compare(harness.events.filter(function(e) { return e === "state:success" }).length, 1)
  }

  // A repeated Return is discarded by the guard and never submits twice.
  function test_autoRepeatReturnNeverResubmits() {
    var harness = createHarness()
    typeAbcd(harness)
    harness.events = []
    var event = repeatEvent(Qt.Key_Return, "\r")
    harness.field.handleKeyPress(event)
    verify(event.accepted)
    compare(harness.events.indexOf("submit"), -1)
  }

  // H. Long sequences rest exactly like a single insertion: no accumulation
  // and no persistent representation of length.
  function restSnapshot(arc) {
    var shape = findChild(arc, "typingPulseShape")
    var pulse = findChild(arc, "typingPulseArc")
    return [arc.pulseAngle, arc.pulseOpacity, shape.visible, shape.transform[0].angle,
            pulse.sweepAngle, pulse.startAngle, findChild(arc, "accentArc").sweepAngle,
            findChild(arc, "trackArc").sweepAngle, arc.ringRadius, arc.visualState]
  }
  function test_longSequenceRestsLikeSingleInsertion() {
    var harness = createHarness()
    var arc = harness.host.loadedItem
    keyClick(Qt.Key_A)
    wait(320)
    tryCompare(arc, "pulseAngle", 0)
    var single = restSnapshot(arc)
    var childCount = arc.children.length
    for (let i = 0; i < 120; i += 1) keyClick(Qt.Key_B)
    compare(harness.pulses.inputPulseSerial, 121)
    wait(320)
    tryCompare(arc, "pulseAngle", 0)
    compare(restSnapshot(arc), single)
    compare(arc.children.length, childCount)
  }

  // I. Animated Lock through the same production key path: the lock's own
  // parts react; deletion, clears and discarded repeats never flash.
  function useAnimatedLock(harness) {
    harness.host.widget = "animated-lock"
    tryVerify(function() {
      return harness.host.loadedItem !== null
        && harness.host.loadedItem.objectName === "animatedLockWidget"
    })
    harness.field.forcePasswordFocus()
    tryVerify(function() { return findChild(harness.field, "passwordInput").activeFocus })
    return harness.host.loadedItem
  }

  function test_animatedLockFlashesOneZonePerRealInsertion() {
    let harness = createHarness()
    let lock = useAnimatedLock(harness)
    let zoneSpy = signalSpy.createObject(testSurface,
      { target: lock, signalName: "pulseZoneChanged" })
    keyClick(Qt.Key_A)
    compare(harness.visual.visualState, "typing")
    verify(lock.pulseZone >= 0 && lock.pulseZone <= 2)
    tryVerify(function() { return lock.pulseLevel > 0 })
    tryCompare(lock, "pulseZone", -1, 1000)
    verify(zoneSpy.count >= 2)
    compare(findChild(lock, "lockBody").border.color, lock.neutralLockColor)
  }

  function test_animatedLockIgnoresDeletionClearAndDiscardedRepeat() {
    let harness = createHarness()
    let lock = useAnimatedLock(harness)
    let input = findChild(harness.field, "passwordInput")
    typeAbcd(harness)
    tryCompare(lock, "pulseZone", -1, 1000)
    let zoneSpy = signalSpy.createObject(testSurface,
      { target: lock, signalName: "pulseZoneChanged" })
    keyClick(Qt.Key_Backspace)
    input.select(0, 2)
    keyClick(Qt.Key_Delete)
    input.select(0, 1)
    harness.field.handleKeyPress(repeatEvent(Qt.Key_X, "x"))
    keyClick(Qt.Key_U, Qt.ControlModifier)
    compare(input.text, "")
    compare(harness.pulses.inputPulseSerial, 4)
    wait(lock.typingPulseDuration + 50)
    compare(zoneSpy.count, 0)
    compare(lock.pulseLevel, 0)
  }

  function test_animatedLockSubmitTurnsKeyThenResultColoursWholeLock() {
    let harness = createHarness()
    let lock = useAnimatedLock(harness)
    typeAbcd(harness)
    harness.events = []
    keyClick(Qt.Key_Return)
    compare(harness.events.filter(function(e) { return e.indexOf("state:") !== 0 }),
            ["submissionStarted", "cleared", "submit"])
    compare(harness.visual.visualState, "authenticating")
    verify(harness.events.indexOf("state:waiting") === -1)
    compare(lock.pulseZone, -1)
    tryVerify(function() { return Math.abs(lock.keyholeAngle) > 20 })
    compare(lock.open, false)
    compare(findChild(lock, "lockShackle").rotation, 0)
    compare(findChild(lock, "lockBody").border.color, lock.activeLockColor)

    harness.visual.failureMessage = "Authentication failed"
    harness.visual.failedAttempts = 1
    compare(harness.visual.visualState, "failure")
    compare(lock.keyholeAngle, 0)
    compare(findChild(lock, "lockShacklePath").strokeColor, lock.failureLockColor)
    compare(findChild(lock, "lockBody").border.color, lock.failureLockColor)
    compare(findChild(lock, "lockKeyholeCircle").color, lock.failureLockColor)

    // Next attempt succeeds: input disabled after an observed attempt.
    harness.visual.failureMessage = ""
    keyClick(Qt.Key_E)
    tryCompare(lock, "pulseZone", -1, 1000)
    keyClick(Qt.Key_Return)
    harness.visual.authenticatingPassword = true
    harness.visual.authenticatingPassword = false
    harness.visual.inputEnabled = false
    compare(harness.visual.visualState, "success")
    compare(lock.open, true)
    compare(findChild(lock, "lockBody").border.color, lock.successLockColor)
    tryVerify(function() { return findChild(lock, "lockShackle").rotation < -20 })
  }

  function test_animatedLockLongSequenceRestsLikeSingleInsertion() {
    let harness = createHarness()
    let lock = useAnimatedLock(harness)
    function snap() {
      return [lock.pulseLevel, lock.pulseZone, lock.keyholeAngle,
        findChild(lock, "lockKeyhole").scale,
        findChild(lock, "lockKeyholeFlash").opacity,
        findChild(lock, "lockShackleLeftFlash").opacity,
        findChild(lock, "lockShackleRightFlash").opacity,
        String(findChild(lock, "lockBody").border.color), lock.visualState,
        findChild(lock, "animatedLockSquare").children.length]
    }
    keyClick(Qt.Key_A)
    tryCompare(lock, "pulseZone", -1, 1000)
    let single = snap()
    for (let i = 0; i < 120; i += 1) keyClick(Qt.Key_B)
    compare(harness.pulses.inputPulseSerial, 121)
    tryCompare(lock, "pulseZone", -1, 1000)
    compare(snap(), single)
  }

}
