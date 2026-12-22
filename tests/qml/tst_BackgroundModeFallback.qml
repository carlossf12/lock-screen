import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components
import "../../LockBackgroundConfig.js" as LockBackgroundConfig

TestCase {
  id: testCase
  name: "BackgroundModeFallback"
  when: windowShown
  width: 320
  height: 180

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
    id: backgroundComponent

    Components.Background {
      width: testSurface.width
      height: testSurface.height
    }
  }

  Component {
    id: imageProbeComponent

    Image {}
  }

  SignalSpy {
    id: effectiveSourceSpy
    signalName: "effectiveSourceChanged"
  }

  function configFor(mode, path) {
    var config = LockBackgroundConfig.defaultConfig()
    config.backgroundMode = mode
    config.backgroundPath = path
    return config
  }

  function assertBundledFallbackSelected(config, currentPath) {
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var primary = LockBackgroundConfig.primarySourceFor(config, currentPath)
    var background = createTemporaryObject(backgroundComponent, testSurface, {
      primarySource: primary,
      fallbackSource: fallback
    })

    verify(background !== null)
    compare(primary, "")
    compare(background.effectiveSource, fallback)
  }

  function test_emptyPrimaryUsesBundledFallback() {
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var background = createTemporaryObject(backgroundComponent, testSurface, {
      primarySource: "",
      fallbackSource: fallback
    })
    var probe = createTemporaryObject(imageProbeComponent, testSurface, {
      source: background.effectiveSource
    })

    verify(background !== null)
    verify(probe !== null)
    compare(background.effectiveSource, fallback)
    tryCompare(probe, "status", Image.Ready)
  }

  function test_validPrimaryWithQueryRemainsSelected() {
    var primary = Qt.resolvedUrl("../../assets/wallpapers/moonlit-mountain.png?v=17")
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var background = createTemporaryObject(backgroundComponent, testSurface, {
      primarySource: primary,
      fallbackSource: fallback
    })

    verify(background !== null)
    compare(background.effectiveSource, primary)
    compare(background.effectiveSource.toString(), primary.toString())
  }

  function test_nonEmptyPrimaryFailureUsesBundledFallback() {
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    ignoreWarning(new RegExp("QML Image: Cannot open: .*missing-f30-wallpaper\\.png"))
    var background = createTemporaryObject(backgroundComponent, testSurface, {
      primarySource: Qt.resolvedUrl("missing-f30-wallpaper.png"),
      fallbackSource: fallback
    })

    verify(background !== null)
    tryCompare(background, "primaryFailed", true)
    compare(background.effectiveSource, fallback)

    effectiveSourceSpy.target = background
    effectiveSourceSpy.clear()
    wait(100)
    compare(effectiveSourceSpy.count, 0)
    compare(background.effectiveSource, fallback)
    effectiveSourceSpy.target = null
  }

  function test_unsetPrimaryKeepsUsableFallbackStable() {
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var background = createTemporaryObject(backgroundComponent, testSurface, {
      fallbackSource: fallback
    })
    var probe = createTemporaryObject(imageProbeComponent, testSurface, {
      source: background.effectiveSource
    })

    verify(background !== null)
    verify(probe !== null)
    compare(background.primarySource.toString(), "")
    compare(background.effectiveSource, fallback)
    tryCompare(probe, "status", Image.Ready)

    effectiveSourceSpy.target = background
    effectiveSourceSpy.clear()
    wait(100)
    compare(effectiveSourceSpy.count, 0)
    effectiveSourceSpy.target = null
  }

  function test_currentWithoutWallpaperUsesBundledFallback() {
    assertBundledFallbackSelected(configFor("current", ""), "")
  }

  function test_customWithEmptyNormalizedSourceUsesBundledFallback() {
    var normalized = LockBackgroundConfig.normalize(configFor("custom", ""))

    compare(normalized.backgroundMode, "custom")
    compare(normalized.backgroundPath, "")
    assertBundledFallbackSelected(normalized, "/ignored-current.jpg")
  }
}
