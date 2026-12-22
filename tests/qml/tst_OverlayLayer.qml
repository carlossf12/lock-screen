import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "OverlayLayer"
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
    id: overlayComponent

    Components.OverlayLayer {
      width: testSurface.width
      height: testSurface.height
    }
  }

  function createOverlay(properties) {
    var overlay = createTemporaryObject(overlayComponent, testSurface, properties || {})
    verify(overlay !== null)
    return overlay
  }

  function alphaPercent(color) {
    return Math.round(color.a * 100)
  }

  function test_defaultsMatchV14() {
    var overlay = createOverlay()
    var tint = findChild(overlay, "uniformTint")
    var topScrim = findChild(overlay, "topScrim")
    var bottomScrim = findChild(overlay, "bottomScrim")

    compare(overlay.overlayEnabled, true)
    compare(overlay.overlayOpacity, 0.44)
    compare(overlay.visible, true)
    verify(tint !== null)
    compare(alphaPercent(tint.color), 44)
    verify(topScrim !== null)
    compare(topScrim.height, overlay.height * 0.34)
    compare(alphaPercent(topScrim.gradient.stops[0].color), 60)
    compare(alphaPercent(topScrim.gradient.stops[1].color), 0)
    verify(bottomScrim !== null)
    compare(bottomScrim.height, overlay.height * 0.42)
    compare(alphaPercent(bottomScrim.gradient.stops[0].color), 0)
    compare(alphaPercent(bottomScrim.gradient.stops[1].color), 70)
  }

  function test_disabledHidesTintAndBothScrims() {
    var overlay = createOverlay({ overlayEnabled: false })

    compare(overlay.visible, false)
  }

  function test_opacityEndpointsAffectOnlyUniformTint() {
    var overlay = createOverlay({ overlayOpacity: 0 })
    var tint = findChild(overlay, "uniformTint")
    var topScrim = findChild(overlay, "topScrim")
    var bottomScrim = findChild(overlay, "bottomScrim")

    compare(alphaPercent(tint.color), 0)
    compare(alphaPercent(topScrim.gradient.stops[0].color), 60)
    compare(alphaPercent(bottomScrim.gradient.stops[1].color), 70)

    overlay.overlayOpacity = 1
    compare(alphaPercent(tint.color), 100)
    compare(alphaPercent(topScrim.gradient.stops[0].color), 60)
    compare(alphaPercent(bottomScrim.gradient.stops[1].color), 70)
  }
}
