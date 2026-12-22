import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "CustomWallpaper"
  when: windowShown
  width: 360
  height: 220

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
    id: previewComponent

    Components.CustomWallpaperPreview {
      width: 320
      height: 180
    }
  }

  Component {
    id: harnessComponent

    Item {
      property alias stateObject: state
      property alias previewObject: preview

      Components.SettingsState {
        id: state
      }

      Components.CustomWallpaperPreview {
        id: preview
        width: 320
        height: 180
        path: state.draftConfig.backgroundPath
        backgroundMode: state.draftConfig.backgroundMode
        pathValid: state.draftValidation.valid
        onPathChangeRequested: function(requestedPath) {
          state.setDraftPath(requestedPath)
        }
      }
    }
  }

  SignalSpy {
    id: writeSpy
    signalName: "writeRequested"
  }

  function defaultRaw() {
    return JSON.stringify({
      schemaVersion: 2,
      backgroundMode: "fixed",
      backgroundPath: "",
      fixedPreset: "misty-torii-shrine",
      appearance: {
        fit: "cover",
        position: "center",
        blur: { enabled: true, amount: 0.46 },
        overlay: { enabled: true, opacity: 0.44 }
      },
      center: { widget: "clock" }
    })
  }

  function fixturePath() {
    var url = Qt.resolvedUrl("fixtures/alignment.png").toString()
    return decodeURIComponent(url.substring("file://".length))
  }

  function createPreview(properties) {
    var preview = createTemporaryObject(
      previewComponent,
      testSurface,
      properties || {}
    )
    verify(preview !== null)
    return preview
  }

  function createHarness() {
    var harness = createTemporaryObject(harnessComponent, testSurface)
    verify(harness !== null)
    harness.stateObject.load(defaultRaw(), true)
    writeSpy.target = harness.stateObject
    writeSpy.clear()
    return harness
  }

  function cleanup() {
    writeSpy.target = null
  }

  function test_emptyCustomPathIsNullAndBlocksApply() {
    var preview = createPreview({ backgroundMode: "custom", path: "" })

    compare(preview.previewStatus, Image.Null)
    compare(preview.statusKind, "empty")
    compare(preview.applyReady, false)
  }

  function test_relativeCustomPathIsRejectedByStrictDraftValidation() {
    var harness = createHarness()

    harness.stateObject.setDraftPath("relative/image.png")

    compare(harness.stateObject.draftValidation.valid, false)
    compare(harness.previewObject.applyReady, false)
    compare(writeSpy.count, 0)
  }

  function test_missingAbsolutePathReportsErrorAndBlocksApply() {
    var preview = createPreview({
      backgroundMode: "custom",
      pathValid: true
    })
    ignoreWarning(new RegExp(
      "QML Image: Cannot open: .*missing/lock-screen-f5\\.png"
    ))
    preview.path = "/definitely/missing/lock-screen-f5.png"

    tryCompare(preview, "previewStatus", Image.Error)
    compare(preview.statusKind, "error")
    compare(preview.applyReady, false)
  }

  function test_decodableLocalImageBecomesReady() {
    var preview = createPreview({
      backgroundMode: "custom",
      pathValid: true,
      path: fixturePath()
    })

    tryCompare(preview, "previewStatus", Image.Ready)
    compare(preview.statusKind, "ready")
    compare(preview.applyReady, true)
  }

  function test_loadingDisablesCustomApply() {
    var preview = createPreview()

    compare(preview.applyReadyFor("custom", Image.Loading, true), false)
    compare(preview.statusKindFor("/tmp/image.png", Image.Loading), "loading")
  }

  function test_errorDisablesCustomApply() {
    var preview = createPreview()

    compare(preview.applyReadyFor("custom", Image.Error, true), false)
  }

  function test_readyEnablesCustomSpecificGate() {
    var preview = createPreview()

    compare(preview.applyReadyFor("custom", Image.Ready, true), true)
  }

  function test_invalidPathBlocksApplyEvenIfStatusWereReady() {
    var preview = createPreview()

    compare(preview.applyReadyFor("custom", Image.Ready, false), false)
  }

  function test_nonCustomModesIgnorePreviewError_data() {
    return [
      { tag: "fixed", mode: "fixed" },
      { tag: "current", mode: "current" }
    ]
  }

  function test_nonCustomModesIgnorePreviewError(data) {
    var preview = createPreview()

    compare(preview.applyReadyFor(data.mode, Image.Error, false), true)
  }

  function test_pasteTrimsOnlySurroundingWhitespaceAndUpdatesDraft() {
    var harness = createHarness()

    harness.previewObject.paste("  file:///tmp/image name.png  ")

    compare(
      harness.stateObject.draftConfig.backgroundPath,
      "file:///tmp/image name.png"
    )
    compare(harness.stateObject.draftValidation.valid, false)
    compare(writeSpy.count, 0)
  }

  function test_clearResetsDraftAndPreviewWithoutWriting() {
    var harness = createHarness()
    harness.stateObject.setDraftPath(fixturePath())
    tryCompare(harness.previewObject, "previewStatus", Image.Ready)

    harness.previewObject.clear()

    compare(harness.stateObject.draftConfig.backgroundPath, "")
    tryCompare(harness.previewObject, "previewStatus", Image.Null)
    compare(harness.previewObject.statusKind, "empty")
    compare(harness.previewObject.applyReady, false)
    compare(writeSpy.count, 0)
  }

  function test_cancelAfterCustomEditRestoresPersistedState() {
    var harness = createHarness()
    harness.stateObject.setDraftPath(fixturePath())

    harness.stateObject.beginEditing()

    compare(harness.stateObject.draftConfig.backgroundMode, "fixed")
    compare(harness.stateObject.draftConfig.backgroundPath, "")
    compare(writeSpy.count, 0)
  }

  function test_validCustomApplySerializesAbsolutePath() {
    var harness = createHarness()
    var path = fixturePath()
    harness.stateObject.setDraftPath(path)
    tryCompare(harness.previewObject, "previewStatus", Image.Ready)

    verify(harness.stateObject.applyEnabled)
    verify(harness.previewObject.applyReady)
    harness.stateObject.applyDraft()

    compare(writeSpy.count, 1)
    var saved = JSON.parse(writeSpy.signalArguments[0][0])
    compare(saved.schemaVersion, 2)
    compare(saved.backgroundMode, "custom")
    compare(saved.backgroundPath, path)
  }

  function test_failedSaveRetainsValidCustomDraft() {
    var harness = createHarness()
    var path = fixturePath()
    harness.stateObject.setDraftPath(path)
    tryCompare(harness.previewObject, "previewStatus", Image.Ready)
    harness.stateObject.applyDraft()

    harness.stateObject.saveFailed()

    compare(harness.stateObject.persistedConfig.backgroundMode, "fixed")
    compare(harness.stateObject.persistedConfig.backgroundPath, "")
    compare(harness.stateObject.draftConfig.backgroundMode, "custom")
    compare(harness.stateObject.draftConfig.backgroundPath, path)
    compare(harness.previewObject.applyReady, true)
  }

  function test_previewUrlEncodesEveryPathSegmentAsData() {
    var preview = createPreview({
      backgroundMode: "custom",
      pathValid: false,
      path: "  /tmp/folder name/a#b.png  "
    })

    compare(
      preview.fileUrl(preview.path),
      "file:///tmp/folder%20name/a%23b.png"
    )
  }

  function test_changingSourceCannotKeepEarlierReadyState() {
    var preview = createPreview({
      backgroundMode: "custom",
      pathValid: true,
      path: fixturePath()
    })
    tryCompare(preview, "previewStatus", Image.Ready)

    ignoreWarning(new RegExp(
      "QML Image: Cannot open: .*missing/new-source\\.png"
    ))
    preview.path = "/definitely/missing/new-source.png"

    tryCompare(preview, "previewStatus", Image.Error)
    compare(preview.applyReady, false)
    verify(preview.previewSource.toString().indexOf("new-source.png") !== -1)
  }
}
