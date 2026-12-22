import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components
import "fixtures" as Fixtures

TestCase {
  id: testCase
  name: "PreviewIsolation"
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
    id: pulseAdapterComponent
    Components.InputPulseAdapter {}
  }

  Component { id: arcPreviewComponent; Fixtures.ArcFeedbackPreview {} }

  function createAdapter(properties) {
    var adapter = createTemporaryObject(adapterComponent, testSurface, properties || {})
    verify(adapter !== null)
    wait(0)
    return adapter
  }

  function test_previewOverrideWorksOnlyInPreviewMode() {
    var production = createAdapter({ previewVisualState: "failure" })
    compare(production.previewMode, false)
    compare(production.visualState, "waiting")

    var preview = createAdapter({
      previewMode: true,
      previewVisualState: "failure",
      previewFailureSerial: 7
    })
    compare(preview.visualState, "failure")
    compare(preview.failureSerial, 7)
  }

  function test_invalidPreviewStateFallsBackToProduction() {
    var preview = createAdapter({
      previewMode: true,
      previewVisualState: "future-state",
      previewFailureSerial: 7,
      failedAttempts: 2,
      hasUserInput: true
    })

    compare(preview.visualState, "typing")
    compare(preview.failureSerial, 2)
  }

  function test_simulatedSuccessChangesOnlyPresentation() {
    var preview = createAdapter({
      previewMode: true,
      previewVisualState: "success",
      inputEnabled: true,
      hasUserInput: true
    })
    compare(preview.visualState, "success")
    compare(preview.inputEnabled, true)
    compare(preview.passwordAttemptPending, false)
    verify(!("finishUnlock" in preview))
  }

  function test_previewPulseTokenCannotOverrideProduction() {
    var adapter = createTemporaryObject(pulseAdapterComponent, testSurface)
    verify(adapter !== null)
    adapter.observeInsertion()
    adapter.previewInputPulseSerial = 20
    compare(adapter.effectiveInputPulseSerial, 1)

    adapter.previewMode = true
    compare(adapter.effectiveInputPulseSerial, 20)
    adapter.observeInsertion()
    compare(adapter.inputPulseSerial, 1)
    adapter.previewInputPulseSerial = 21
    compare(adapter.effectiveInputPulseSerial, 21)

    adapter.previewMode = false
    compare(adapter.effectiveInputPulseSerial, 1)
  }

  function test_newPulseAdapterStartsWithFreshSessionToken() {
    var first = createTemporaryObject(pulseAdapterComponent, testSurface)
    verify(first !== null)
    first.observeInsertion()
    first.observeInsertion()
    compare(first.inputPulseSerial, 2)

    var next = createTemporaryObject(pulseAdapterComponent, testSurface)
    verify(next !== null)
    compare(next.inputPulseSerial, 0)
    compare(next.effectiveInputPulseSerial, 0)
  }

  function test_arcPreviewScenarios_data() {
    return [{ tag: "waiting", index: 0, state: "waiting" },
      { tag: "one-pulse", index: 1, state: "typing" },
      { tag: "repeated", index: 2, state: "typing" },
      { tag: "rapid", index: 3, state: "typing" },
      { tag: "authenticating", index: 4, state: "authenticating" },
      { tag: "failure", index: 5, state: "failure" },
      { tag: "success", index: 6, state: "success" }]
  }

  function test_arcPreviewScenarios(data) {
    var preview = createTemporaryObject(arcPreviewComponent, testSurface)
    verify(preview !== null)
    var arc = preview.loadedArc
    preview.showScenario(data.index)
    compare(arc.visualState, data.state)
    if (data.state === "typing") {
      tryVerify(function() { return arc.pulseOpacity > 0 })
      compare(findChild(arc, "accentPath").strokeColor.a, 0)
      tryCompare(preview, "remainingEvents", 0)
      // The last timer tick can leave the new pulse at its initial opacity 0.
      // Let the 260 ms gesture finish before testing persistent resting state.
      wait(300)
      compare(arc.pulseOpacity, 0)
      compare(arc.pulseAngle, 0)
      compare(arc.pulseOriginAngle, 0)
    } else {
      compare(arc.pulseOpacity, 0)
      compare(findChild(arc, "accentArc").sweepAngle,
        data.state === "authenticating" ? 278 : 360)
    }
    compare(preview.loadedArc, arc)
  }

  function test_arcPreviewCannotSimulateOutsidePreviewMode() {
    var preview = createTemporaryObject(arcPreviewComponent, testSurface, {
      previewMode: false
    })
    verify(preview !== null)
    preview.showScenario(3)
    preview.showScenario(6)
    wait(100)
    compare(preview.loadedArc.visualState, "waiting")
    compare(preview.loadedArc.inputPulseSerial, 0)
    compare(preview.loadedArc.pulseOpacity, 0)
    compare(preview.remainingEvents, 0)
  }
}
