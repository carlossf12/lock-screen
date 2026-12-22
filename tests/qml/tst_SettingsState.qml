import QtQuick
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "SettingsState"

  Component {
    id: stateComponent

    Components.SettingsState {}
  }

  SignalSpy {
    id: writeSpy
    signalName: "writeRequested"
  }

  SignalSpy {
    id: closeSpy
    signalName: "closeRequested"
  }

  function completeV2() {
    return {
      schemaVersion: 2,
      backgroundMode: "fixed",
      backgroundPath: "",
      fixedPreset: "moonlit-mountain",
      appearance: {
        fit: "contain",
        position: "bottom-right",
        blur: { enabled: false, amount: 0.2 },
        overlay: { enabled: true, opacity: 0.7 }
      },
      center: { widget: "arc-clock" }
    }
  }

  function rawV2() {
    return JSON.stringify(completeV2())
  }

  function createState(raw) {
    var state = createTemporaryObject(stateComponent, testCase)
    verify(state !== null)
    writeSpy.target = state
    closeSpy.target = state
    writeSpy.clear()
    closeSpy.clear()
    state.load(raw === undefined ? "" : raw, true)
    writeSpy.clear()
    closeSpy.clear()
    return state
  }

  function cleanup() {
    writeSpy.target = null
    closeSpy.target = null
  }

  function test_legacyLoadNormalizesCompleteV2WithoutWriting() {
    var state = createState(JSON.stringify({
      backgroundMode: "current",
      backgroundPath: "/ignored.jpg",
      fixedPreset: "celestial-torii"
    }))

    compare(state.sourceFormat, "legacy")
    compare(state.sourceSupported, true)
    compare(state.draftConfig.schemaVersion, 2)
    compare(state.draftConfig.backgroundMode, "current")
    compare(state.draftConfig.backgroundPath, "")
    compare(state.draftConfig.fixedPreset, "celestial-torii")
    compare(state.draftConfig.appearance.fit, "cover")
    compare(state.draftConfig.appearance.position, "center")
    compare(state.draftConfig.appearance.blur.enabled, true)
    compare(state.draftConfig.appearance.blur.amount, 0.46)
    compare(state.draftConfig.appearance.overlay.enabled, true)
    compare(state.draftConfig.appearance.overlay.opacity, 0.44)
    compare(state.draftConfig.center.widget, "clock")
    compare(writeSpy.count, 0)
  }

  function test_emptyLoadUsesDefaultsWithoutWriting() {
    var state = createState("")

    compare(state.sourceFormat, "empty")
    compare(state.draftConfig.schemaVersion, 2)
    compare(state.draftConfig.backgroundMode, "fixed")
    compare(state.draftConfig.fixedPreset, "misty-torii-shrine")
    compare(state.draftConfig.center.widget, "clock")
    compare(writeSpy.count, 0)
  }

  function test_malformedLoadUsesDefaultsAndOnlyWritesAfterApply() {
    var state = createState("{")

    compare(state.sourceFormat, "invalid")
    compare(state.sourceSupported, true)
    compare(state.draftConfig.backgroundMode, "fixed")
    compare(writeSpy.count, 0)

    state.applyDraft()

    compare(writeSpy.count, 1)
    var saved = JSON.parse(writeSpy.signalArguments[0][0])
    compare(saved.schemaVersion, 2)
    compare(saved.appearance.blur.amount, 0.46)
    compare(saved.center.widget, "clock")
  }

  function test_unknownSchemaDisablesApplyAndNeverWrites() {
    var raw = "{\"schemaVersion\":99,\"future\":{\"keep\":true}}"
    var state = createState(raw)

    compare(state.sourceFormat, "unsupported")
    compare(state.sourceSupported, false)
    compare(state.sourceRaw, raw)
    compare(state.applyEnabled, false)

    state.applyDraft()

    compare(writeSpy.count, 0)
    compare(closeSpy.count, 0)
    verify(state.saveError.length > 0)
  }

  function test_deepCopiesPreventNestedDraftAliasing() {
    var state = createState(rawV2())

    state.setDraftBlurAmount(0.83)
    state.setDraftOverlayEnabled(false)
    state.setDraftCenterWidget("animated-lock")

    compare(state.persistedConfig.appearance.blur.amount, 0.2)
    compare(state.persistedConfig.appearance.overlay.enabled, true)
    compare(state.persistedConfig.center.widget, "arc-clock")
    compare(state.draftConfig.appearance.blur.amount, 0.83)
    compare(state.draftConfig.appearance.overlay.enabled, false)
    compare(state.draftConfig.center.widget, "animated-lock")
    verify(state.persistedConfig !== state.draftConfig)
    verify(state.persistedConfig.appearance !== state.draftConfig.appearance)
    verify(state.persistedConfig.appearance.blur !== state.draftConfig.appearance.blur)
  }

  function test_beginEditingDiscardsDraftWithoutWriting() {
    var state = createState(rawV2())
    state.setDraftFit("cover")
    state.setDraftPosition("top-left")

    state.beginEditing()

    compare(state.draftConfig.appearance.fit, "contain")
    compare(state.draftConfig.appearance.position, "bottom-right")
    compare(writeSpy.count, 0)
  }

  function test_equalCanonicalV2ClosesWithoutWriting() {
    var state = createState(rawV2())

    state.applyDraft()

    compare(writeSpy.count, 0)
    compare(closeSpy.count, 1)
    compare(state.savePending, false)
  }

  function test_legacyApplyWritesCanonicalV2EvenWhenValuesMatchDefaults() {
    var state = createState("{}")

    state.applyDraft()

    compare(writeSpy.count, 1)
    compare(closeSpy.count, 0)
    compare(state.savePending, true)
    var saved = JSON.parse(writeSpy.signalArguments[0][0])
    compare(saved.schemaVersion, 2)
    compare(saved.center.widget, "clock")
  }

  function test_settersPreserveUnrelatedFields() {
    var state = createState(rawV2())

    state.setDraftMode("custom")
    state.setDraftPath("/tmp/wallpaper.png")
    state.setDraftFit("cover")
    state.setDraftPosition("left")
    state.setDraftBlurEnabled(true)
    state.setDraftOverlayOpacity(0.31)
    state.setDraftCenterWidget("none")

    compare(state.draftConfig.backgroundMode, "custom")
    compare(state.draftConfig.backgroundPath, "/tmp/wallpaper.png")
    compare(state.draftConfig.fixedPreset, "moonlit-mountain")
    compare(state.draftConfig.appearance.fit, "cover")
    compare(state.draftConfig.appearance.position, "left")
    compare(state.draftConfig.appearance.blur.enabled, true)
    compare(state.draftConfig.appearance.blur.amount, 0.2)
    compare(state.draftConfig.appearance.overlay.enabled, true)
    compare(state.draftConfig.appearance.overlay.opacity, 0.31)
    compare(state.draftConfig.center.widget, "none")
  }

  function test_invalidDraftBlocksWrite() {
    var state = createState(rawV2())
    state.setDraftMode("custom")
    state.setDraftPath("relative.png")

    compare(state.applyEnabled, false)
    state.applyDraft()

    compare(writeSpy.count, 0)
    compare(closeSpy.count, 0)
    verify(state.saveError.length > 0)
  }

  function test_validAppearanceValuesSurviveSerializeRoundTrip() {
    var state = createState(rawV2())
    state.setDraftFit("cover")
    state.setDraftPosition("top-left")
    state.setDraftBlurEnabled(true)
    state.setDraftBlurAmount(0.67)
    state.setDraftOverlayEnabled(false)
    state.setDraftOverlayOpacity(0.11)

    state.applyDraft()

    compare(writeSpy.count, 1)
    var saved = JSON.parse(writeSpy.signalArguments[0][0])
    compare(saved.schemaVersion, 2)
    compare(saved.appearance.fit, "cover")
    compare(saved.appearance.position, "top-left")
    compare(saved.appearance.blur.enabled, true)
    compare(saved.appearance.blur.amount, 0.67)
    compare(saved.appearance.overlay.enabled, false)
    compare(saved.appearance.overlay.opacity, 0.11)
  }

  function test_centerWidgetValuesSurviveSerializeRoundTrip_data() {
    return [
      { tag: "clock", widget: "clock" },
      { tag: "arc-clock", widget: "arc-clock" },
      { tag: "animated-lock", widget: "animated-lock" },
      { tag: "none", widget: "none" }
    ]
  }

  function test_centerWidgetValuesSurviveSerializeRoundTrip(data) {
    var initial = completeV2()
    initial.center.widget = data.widget === "clock" ? "arc-clock" : "clock"
    var state = createState(JSON.stringify(initial))
    state.setDraftCenterWidget(data.widget)

    state.applyDraft()

    compare(writeSpy.count, 1)
    var saved = JSON.parse(writeSpy.signalArguments[0][0])
    compare(saved.schemaVersion, 2)
    compare(saved.center.widget, data.widget)
  }

  function test_applyDoesNotPromoteBeforeSaveConfirmation() {
    var state = createState(rawV2())
    state.setDraftCenterWidget("none")

    state.applyDraft()

    compare(writeSpy.count, 1)
    compare(state.savePending, true)
    compare(state.persistedConfig.center.widget, "arc-clock")
    compare(state.pendingConfig.center.widget, "none")
  }

  function test_saveFailureKeepsPersistedAndDraftState() {
    var state = createState(rawV2())
    state.setDraftBlurAmount(0.91)
    state.applyDraft()

    state.saveFailed()

    compare(state.savePending, false)
    compare(state.pendingConfig, null)
    compare(state.persistedConfig.appearance.blur.amount, 0.2)
    compare(state.draftConfig.appearance.blur.amount, 0.91)
    verify(state.saveError.length > 0)
    compare(closeSpy.count, 0)
  }

  function test_saveSuccessPromotesPendingAndCloses() {
    var state = createState(rawV2())
    state.setDraftOverlayOpacity(0.12)
    state.setDraftCenterWidget("animated-lock")
    state.applyDraft()

    state.saveSucceeded()

    compare(state.savePending, false)
    compare(state.pendingConfig, null)
    compare(state.persistedConfig.appearance.overlay.opacity, 0.12)
    compare(state.persistedConfig.center.widget, "animated-lock")
    compare(state.draftConfig.appearance.overlay.opacity, 0.12)
    compare(state.sourceFormat, "v2")
    compare(closeSpy.count, 1)
  }
}
