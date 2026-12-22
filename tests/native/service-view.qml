import QtQuick
import Quickshell
import "." as Plugin
import "LockBackgroundConfig.js" as LockConfig

// Run only through service-view.sh. This config loads the two production
// views in an isolated display/runtime. It never loads Service.qml.
ShellRoot {
  id: smoke

  property int step: 0
  property var states: []
  property int submits: 0
  readonly property url imageUrl: Qt.resolvedUrl("fixtures/alignment.png")
  readonly property string imagePath: decodeURIComponent(imageUrl.toString().substring(7))

  function expect(condition, message) {
    if (!condition) throw new Error(message)
  }

  FloatingWindow {
    visible: true
    implicitWidth: 800
    implicitHeight: 450

    Plugin.LockView {
      id: view
      anchors.fill: parent
      inputEnabled: false
    }
  }

  Plugin.Settings { id: settings }

  function centerConfig(widget) {
    const config = LockConfig.defaultConfig()
    config.center.widget = widget
    return JSON.stringify(config)
  }

  Connections {
    target: view
    function onVisualStateChanged() { smoke.states.push(view.visualState) }
    function onSubmitPassword(password) { smoke.submits += 1 }
    // Mirror the Service: the view reports edits, the host owns passwordText.
    function onPasswordTextEdited(password) { view.passwordText = password }
  }

  function named(item, name) {
    if (item.objectName === name) return item
    for (const child of item.children) {
      const match = named(child, name)
      if (match) return match
    }
    return null
  }

  Timer {
    interval: 30
    repeat: true
    running: true
    onTriggered: {
      try {
        const wallpaper = smoke.named(view, "wallpaper")
        const input = smoke.named(view, "passwordInput")
        const indicator = smoke.named(view, "fingerprintIndicator")
        if (smoke.step === 0) {
          if (!settings.editingEnabled || view.configVersion === 0) return
          smoke.expect(!settings.opened && !input.enabled && !indicator.visible, "initial window/input state")
          settings.open("{}")
          smoke.expect(settings.opened, "Settings opens in the isolated host")
          settings.close()
          smoke.expect(!settings.opened, "Settings closes in the isolated host")
          view.applyConfig('{"backgroundMode":"current"}')
          view.wallpaperDecodeSize = Qt.size(160, 90)
          view.backgroundPath = smoke.imagePath
          smoke.step = 1
        } else if (smoke.step === 1) {
          if (wallpaper.status !== Image.Ready) return
          smoke.expect(wallpaper.source.toString() === smoke.imageUrl.toString(), "shared v=0 still")
          smoke.expect(wallpaper.sourceSize === Qt.size(160, 90), "current decode dimensions")
          view.backgroundVersion = 7
          smoke.expect(wallpaper.source.toString() === smoke.imageUrl + "?v=7", "shared cache revision")
          view.backgroundVersionPrefix = "lockv"
          smoke.expect(wallpaper.source.toString() === smoke.imageUrl + "?lockv=7", "private cache revision")
          view.backgroundPath = "/test/theme/ambient.MP4"
          smoke.expect(wallpaper.source === view.fallbackBackgroundSource, "video without poster uses fallback")
          view.videoPosterPath = "/test/missing-poster.jpg"
          smoke.step = 2
        } else if (smoke.step === 2) {
          if (wallpaper.source !== view.fallbackBackgroundSource) return
          view.videoPosterPath = smoke.imagePath
          smoke.step = 3
        } else if (smoke.step === 3) {
          if (wallpaper.status !== Image.Ready) return
          smoke.expect(wallpaper.source.toString() === smoke.imageUrl + "?lockv=7", "new poster clears failed primary")
          view.applyConfig('{"backgroundMode":"fixed"}')
          smoke.expect(wallpaper.source === view.fallbackBackgroundSource, "fixed ignores poster")
          smoke.expect(wallpaper.sourceSize === Qt.size(view.width, view.height), "fixed ignores host decode size")
          view.applyConfig(JSON.stringify({ backgroundMode: "custom", backgroundPath: smoke.imagePath }))
          smoke.step = 4
        } else if (smoke.step === 4) {
          if (wallpaper.status !== Image.Ready) return
          const custom = smoke.imageUrl + "?v=" + view.configVersion
          smoke.expect(wallpaper.source.toString() === custom, "custom keeps its cache revision")
          view.backgroundVersion += 1
          view.wallpaperDecodeSize = Qt.size(240, 135)
          smoke.expect(wallpaper.source.toString() === custom, "custom ignores host cache revision")
          view.fingerprintConfigured = true
          const configuredGlyph = indicator.text
          view.fingerprintUnavailable = true
          smoke.expect(indicator.visible && indicator.text !== configuredGlyph, "unavailable fingerprint presentation")
          smoke.expect(view.visualState === "waiting", "fingerprint availability never implies success")
          smoke.step = 5
        } else if (smoke.step === 5) {
          // Combined Service 4.6.1 + F11 wiring on the real LockView, no Service.
          const host = smoke.named(view, "centerWidgetHost")
          const field = smoke.named(view, "passwordField")
          view.fingerprintUnavailable = false
          view.applyConfig(smoke.centerConfig("arc-clock"))
          view.previewMode = false
          view.inputEnabled = true
          smoke.expect(view.lockBackgroundConfig.center.widget === "arc-clock" && view.passwordPresentation === "field",
            "arc-clock center configuration")
          smoke.expect(host.loadedItem && host.loadedItem.objectName === "arcClockWidget", "arc widget loaded")
          smoke.expect(input.enabled && view.acceptsInput, "production input accepted")
          smoke.expect(view.inputPulseSerial === 0 && view.effectiveInputPulseSerial === 0, "no initial pulse")
          input.insert(0, "a")
          view.passwordText = "a"
          smoke.expect(view.inputPulseSerial === 1 && host.inputPulseSerial === 1 && host.loadedItem.inputPulseSerial === 1,
            "insertion reaches InputPulseAdapter, CenterWidgetHost and Arc Clock")
          smoke.expect(view.visualState === "typing", "typing state")
          input.insert(1, "b")
          view.passwordText = "ab"
          input.remove(1, 2)
          view.passwordText = "a"
          smoke.expect(view.inputPulseSerial === 2, "deletion emits no insertion pulse")
          smoke.states = []
          input.accepted()
          smoke.expect(smoke.submits === 1 && input.text === "" && view.passwordAttemptPending,
            "submit order arms DEC-001 latch, clears and submits once")
          smoke.expect(view.inputPulseSerial === 2, "submit clear emits no pulse")
          view.passwordText = ""
          view.authenticatingPassword = true
          smoke.expect(view.visualState === "authenticating", "authenticating state")
          smoke.expect(smoke.states.indexOf("waiting") === -1, "no transient waiting between typing and authenticating")
          view.authenticatingPassword = false
          view.inputEnabled = false
          smoke.expect(view.visualState === "success", "opportunistic success after password attempt")
          smoke.expect(smoke.states.filter(s => s === "success").length === 1, "single success transition")
          view.inputEnabled = true
          view.applyConfig(smoke.centerConfig("animated-lock"))
          smoke.expect(view.passwordPresentation === "concealed", "animated lock conceals the field")
          smoke.expect(host.loadedItem && host.loadedItem.objectName === "animatedLockWidget", "animated lock loaded")
          input.insert(0, "c")
          smoke.expect(view.inputPulseSerial === 3 && host.loadedItem.inputPulseSerial === 3,
            "insertion reaches Animated Lock")
          view.fingerprintConfigured = true
          view.fingerprintUnavailable = true
          smoke.expect(field.fingerprintUnavailable && view.visualState !== "success", "fingerprint presentation is not success")
          // A development Preview instance starts without production text.
          view.passwordText = ""
          view.previewMode = true
          view.inputEnabled = true
          field.inputPulseRequested()
          smoke.expect(view.inputPulseSerial === 3, "Preview ignores field pulses")
          view.previewInputPulseSerial = 9
          smoke.expect(view.effectiveInputPulseSerial === 9 && host.inputPulseSerial === 9, "Preview drives its own pulse token")
          smoke.expect(!input.enabled && view.visualState === "waiting" && !view.passwordAttemptPending,
            "development Preview keeps authentication/input isolated")
          view.loadBackground = false
          smoke.expect(wallpaper.source.toString() === "", "disabled background issues no image request")
          console.log("SERVICE_VIEW_SMOKE_PASS")
          Qt.quit()
        }
      } catch (error) {
        console.error("SERVICE_VIEW_SMOKE_FAIL", error)
        Qt.exit(1)
      }
    }
  }
}
