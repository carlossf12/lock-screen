import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "Background"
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

  SignalSpy {
    id: effectiveSourceSpy
    signalName: "effectiveSourceChanged"
  }

  function createBackground(properties) {
    var background = createTemporaryObject(backgroundComponent, testSurface, properties || {})
    verify(background !== null)
    return background
  }

  function test_defaultAppearanceMatchesV14() {
    var background = createBackground()
    var wallpaper = findChild(background, "wallpaper")
    var effect = findChild(background, "backgroundEffect")

    compare(background.fit, "cover")
    compare(background.position, "center")
    compare(background.blurEnabled, true)
    compare(background.blurAmount, 0.46)
    verify(wallpaper !== null)
    compare(wallpaper.fillMode, Image.PreserveAspectCrop)
    compare(wallpaper.horizontalAlignment, Image.AlignHCenter)
    compare(wallpaper.verticalAlignment, Image.AlignVCenter)
    compare(wallpaper.clip, true)
    verify(effect !== null)
    compare(effect.blur, 0.46)
    compare(effect.blurMax, 64)
    compare(effect.blurMultiplier, 0.58)
    compare(effect.brightness, -0.04)
    compare(effect.contrast, -0.04)
    compare(effect.saturation, 0.9)
  }

  function test_fitMapping_data() {
    return [
      { tag: "cover", fit: "cover", expected: Image.PreserveAspectCrop },
      { tag: "contain", fit: "contain", expected: Image.PreserveAspectFit }
    ]
  }

  function test_fitMapping(data) {
    var background = createBackground({ fit: data.fit })
    var wallpaper = findChild(background, "wallpaper")

    compare(wallpaper.fillMode, data.expected)
    compare(wallpaper.width, background.width)
    compare(wallpaper.height, background.height)
    compare(wallpaper.clip, true)
  }

  function test_positionMapping_data() {
    return [
      { tag: "top-left", position: "top-left", horizontal: Image.AlignLeft, vertical: Image.AlignTop },
      { tag: "top", position: "top", horizontal: Image.AlignHCenter, vertical: Image.AlignTop },
      { tag: "top-right", position: "top-right", horizontal: Image.AlignRight, vertical: Image.AlignTop },
      { tag: "left", position: "left", horizontal: Image.AlignLeft, vertical: Image.AlignVCenter },
      { tag: "center", position: "center", horizontal: Image.AlignHCenter, vertical: Image.AlignVCenter },
      { tag: "right", position: "right", horizontal: Image.AlignRight, vertical: Image.AlignVCenter },
      { tag: "bottom-left", position: "bottom-left", horizontal: Image.AlignLeft, vertical: Image.AlignBottom },
      { tag: "bottom", position: "bottom", horizontal: Image.AlignHCenter, vertical: Image.AlignBottom },
      { tag: "bottom-right", position: "bottom-right", horizontal: Image.AlignRight, vertical: Image.AlignBottom }
    ]
  }

  function test_positionMapping(data) {
    for (var i = 0; i < 2; i += 1) {
      var background = createBackground({
        fit: i === 0 ? "cover" : "contain",
        position: data.position
      })
      var wallpaper = findChild(background, "wallpaper")

      compare(wallpaper.horizontalAlignment, data.horizontal)
      compare(wallpaper.verticalAlignment, data.vertical)
      background.destroy()
    }
  }

  function test_coverAlignmentControlsVisibleCrop() {
    var source = Qt.resolvedUrl("fixtures/alignment.png")
    var left = createBackground({
      width: 200,
      height: 200,
      primarySource: source,
      fallbackSource: source,
      fit: "cover",
      position: "left",
      blurEnabled: false
    })
    var leftWallpaper = findChild(left, "wallpaper")
    tryCompare(leftWallpaper, "status", Image.Ready)
    waitForRendering(left)
    var leftImage = grabImage(left)
    verify(leftImage.red(100, 100) > 240)
    verify(leftImage.blue(100, 100) < 15)

    var right = createBackground({
      width: 200,
      height: 200,
      primarySource: source,
      fallbackSource: source,
      fit: "cover",
      position: "right",
      blurEnabled: false
    })
    var rightWallpaper = findChild(right, "wallpaper")
    tryCompare(rightWallpaper, "status", Image.Ready)
    waitForRendering(right)
    var rightImage = grabImage(right)
    verify(rightImage.red(100, 100) < 15)
    verify(rightImage.blue(100, 100) > 240)
  }

  function test_containAlignmentPlacesLetterboxing() {
    var source = Qt.resolvedUrl("fixtures/alignment.png")
    var top = createBackground({
      width: 200,
      height: 200,
      primarySource: source,
      fallbackSource: source,
      fit: "contain",
      position: "top",
      blurEnabled: false
    })
    var topWallpaper = findChild(top, "wallpaper")
    tryCompare(topWallpaper, "status", Image.Ready)
    waitForRendering(top)
    var topImage = grabImage(top)
    verify(topImage.red(50, 25) > 240)
    verify(topImage.green(50, 175) < 20)
    verify(topImage.blue(50, 175) < 20)

    var bottom = createBackground({
      width: 200,
      height: 200,
      primarySource: source,
      fallbackSource: source,
      fit: "contain",
      position: "bottom",
      blurEnabled: false
    })
    var bottomWallpaper = findChild(bottom, "wallpaper")
    tryCompare(bottomWallpaper, "status", Image.Ready)
    waitForRendering(bottom)
    var bottomImage = grabImage(bottom)
    verify(bottomImage.green(50, 25) < 20)
    verify(bottomImage.blue(50, 25) < 20)
    verify(bottomImage.red(50, 175) > 240)
  }

  function test_blurMappingAndDisabledFastPath() {
    var source = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var background = createBackground({ primarySource: source, fallbackSource: source })
    var wallpaper = findChild(background, "wallpaper")
    var effect = findChild(background, "backgroundEffect")

    tryCompare(wallpaper, "status", Image.Ready)
    compare(effect.blurEnabled, true)

    background.blurAmount = 0
    compare(effect.blur, 0)
    background.blurAmount = 1
    compare(effect.blur, 1)

    background.blurEnabled = false
    compare(effect.blurEnabled, false)
  }

  function test_primaryFailureKeepsBundledFallback() {
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    ignoreWarning(new RegExp("QML Image: Cannot open: .*missing-wallpaper\\.png"))
    var background = createBackground({
      primarySource: Qt.resolvedUrl("missing-wallpaper.png"),
      fallbackSource: fallback
    })
    var wallpaper = findChild(background, "wallpaper")

    tryCompare(background, "primaryFailed", true)
    compare(background.effectiveSource, background.fallbackSource)
    tryCompare(wallpaper, "status", Image.Ready)
  }

  function test_validPrimaryWithQueryRemainsSelected() {
    var primary = Qt.resolvedUrl("fixtures/alignment.png?v=17")
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var background = createBackground({ primarySource: primary, fallbackSource: fallback })
    var wallpaper = findChild(background, "wallpaper")

    compare(background.effectiveSource, primary)
    compare(wallpaper.source, primary)
    tryCompare(wallpaper, "status", Image.Ready)
  }

  function test_emptyPrimaryUsesBundledFallback() {
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var background = createBackground({ primarySource: "", fallbackSource: fallback })
    var wallpaper = findChild(background, "wallpaper")

    compare(background.effectiveSource, background.fallbackSource)
    tryCompare(wallpaper, "status", Image.Ready)
  }

  function test_unsetPrimaryKeepsFallbackStable() {
    var fallback = Qt.resolvedUrl("../../assets/wallpapers/misty-torii-shrine.png")
    var background = createBackground({ fallbackSource: fallback })
    var wallpaper = findChild(background, "wallpaper")

    compare(background.primarySource.toString(), "")
    compare(background.effectiveSource, fallback)
    tryCompare(wallpaper, "status", Image.Ready)

    effectiveSourceSpy.target = background
    effectiveSourceSpy.clear()
    wait(100)
    compare(effectiveSourceSpy.count, 0)
    compare(background.effectiveSource, fallback)
    effectiveSourceSpy.target = null
  }
}
