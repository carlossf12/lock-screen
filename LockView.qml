import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import "./components" as Components
import "LockBackgroundConfig.js" as LockBackgroundConfig

Item {
  id: root

  property bool previewMode: false
  property string previewPasswordText: "••••"
  property string previewVisualState: ""
  property int previewFailureSerial: 0
  property string backgroundPath: ""
  property string videoPosterPath: ""
  property int backgroundVersion: 0
  property string backgroundVersionPrefix: "v"
  property size wallpaperDecodeSize: Qt.size(0, 0)
  property bool fingerprintConfigured: false
  property bool fingerprintUnavailable: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property int failedAttempts: 0
  property bool inputEnabled: true
  property bool loadBackground: true
  property string passwordText: ""
  property alias inputPulseSerial: inputPulseAdapter.inputPulseSerial
  property alias previewInputPulseSerial: inputPulseAdapter.previewInputPulseSerial
  property string configRaw: ""
  property var lockBackgroundConfig: LockBackgroundConfig.normalize(configRaw)
  property int configVersion: 0

  readonly property string visualState: visualStateAdapter.visualState
  readonly property int failureSerial: visualStateAdapter.failureSerial
  readonly property bool passwordAttemptPending: visualStateAdapter.passwordAttemptPending
  // Opaque per-insertion token. Preview may drive its own counter for the
  // non-locking visual harness; production uses the field-driven counter.
  readonly property int effectiveInputPulseSerial: inputPulseAdapter.effectiveInputPulseSerial

  readonly property real shortSide: Math.min(width, height)
  readonly property real safeMargin: Math.max(24, shortSide * 0.045)
  readonly property real mainOffset: -Math.round(height * 0.055)
  readonly property int clockSize: Math.round(Math.max(86, Math.min(height * 0.145, 168)))
  readonly property int weekdaySize: Math.round(Math.max(16, Math.min(height * 0.027, 25)))
  readonly property int dateSize: Math.round(Math.max(13, Math.min(height * 0.022, 20)))
  readonly property int lockSize: Math.round(Math.max(14, Math.min(height * 0.024, 22)))
  readonly property int passwordWidth: Math.round(Math.max(190, Math.min(width * 0.135, 260)))
  readonly property int passwordHeight: Math.round(Math.max(38, Math.min(height * 0.045, 50)))
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  readonly property string configPath: configHome + "/omarchy/carlossf12.lock-screen.json"
  readonly property string backgroundMode: lockBackgroundConfig.backgroundMode
  readonly property string configuredBackgroundPath: lockBackgroundConfig.backgroundPath
  readonly property string fixedPreset: lockBackgroundConfig.fixedPreset
  readonly property var backgroundAppearance: lockBackgroundConfig.appearance
  readonly property string passwordPresentation: lockBackgroundConfig.center.widget === "animated-lock"
    ? "concealed"
    : "field"
  readonly property bool acceptsInput: inputEnabled && !previewMode
  readonly property url fallbackBackgroundSource: Qt.resolvedUrl(
    LockBackgroundConfig.presetAssetPath(LockBackgroundConfig.defaultFixedPreset()))
  readonly property url primaryBackgroundSource: {
    if (!loadBackground) return ""
    if (backgroundMode === "fixed")
      return Qt.resolvedUrl(LockBackgroundConfig.presetAssetPath(fixedPreset))
    if (backgroundMode === "current") {
      const path = Commons.Util.isVideoPath(backgroundPath) ? videoPosterPath : backgroundPath
      if (!path || Commons.Util.isVideoPath(path)) return ""
      const url = Commons.Util.fileUrl(path)
      return backgroundVersion || backgroundVersionPrefix !== "v"
        ? url + "?" + backgroundVersionPrefix + "=" + backgroundVersion
        : url
    }
    return configuredBackgroundPath
      ? Commons.Util.fileUrl(configuredBackgroundPath) + "?v=" + configVersion
      : ""
  }

  signal submitPassword(string password)
  signal passwordTextEdited(string password)
  signal clearFailureRequested()
  signal wakeRequested()

  function applyConfig(raw) {
    configRaw = String(raw || "")
    configVersion += 1
  }

  function forcePasswordFocus() {
    if (acceptsInput) passwordField.forcePasswordFocus()
  }

  onInputEnabledChanged: {
    if (acceptsInput) Qt.callLater(forcePasswordFocus)
  }
  onFailureMessageChanged: {
    if (acceptsInput) Qt.callLater(forcePasswordFocus)
  }
  Component.onCompleted: {
    if (acceptsInput) Qt.callLater(forcePasswordFocus)
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  FileView {
    id: configFile
    path: root.configPath
    watchChanges: true
    printErrors: false
    onLoaded: root.applyConfig(text())
    onLoadFailed: root.applyConfig("")
    onFileChanged: reload()
  }

  Components.InputPulseAdapter {
    id: inputPulseAdapter
    previewMode: root.previewMode
  }

  Components.VisualStateAdapter {
    id: visualStateAdapter
    previewMode: root.previewMode
    previewVisualState: root.previewVisualState
    previewFailureSerial: root.previewFailureSerial
    authenticatingPassword: root.authenticatingPassword
    failureMessage: root.failureMessage
    failedAttempts: root.failedAttempts
    inputEnabled: root.inputEnabled
    hasUserInput: root.passwordText.length > 0
  }

  Components.Background {
    anchors.fill: parent
    primarySource: root.primaryBackgroundSource
    primaryDecodeSize: root.backgroundMode === "current" ? root.wallpaperDecodeSize : Qt.size(0, 0)
    fallbackSource: root.loadBackground ? root.fallbackBackgroundSource : ""
    fit: root.backgroundAppearance.fit
    position: root.backgroundAppearance.position
    blurEnabled: root.backgroundAppearance.blur.enabled
    blurAmount: root.backgroundAppearance.blur.amount
  }

  Components.OverlayLayer {
    anchors.fill: parent
    overlayEnabled: root.backgroundAppearance.overlay.enabled
    overlayOpacity: root.backgroundAppearance.overlay.opacity
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.acceptsInput
    hoverEnabled: true
    onClicked: {
      root.wakeRequested()
      root.forcePasswordFocus()
    }
    onPositionChanged: root.wakeRequested()
  }

  Item {
    id: stage
    anchors.centerIn: parent
    anchors.verticalCenterOffset: root.mainOffset
    width: Math.min(parent.width - root.safeMargin * 2, 640)
    height: content.implicitHeight

    Column {
      id: content
      width: parent.width
      spacing: Math.round(Math.max(7, Math.min(root.height * 0.013, 16)))

      Components.CenterWidgetHost {
        objectName: "centerWidgetHost"
        width: parent.width
        widget: root.lockBackgroundConfig.center.widget
        displayDate: clock.date
        clockSize: root.clockSize
        weekdaySize: root.weekdaySize
        dateSize: root.dateSize
        contentSpacing: content.spacing
        visualState: root.visualState
        failureSerial: root.failureSerial
        inputPulseSerial: root.effectiveInputPulseSerial
      }

      Text {
        objectName: "standaloneLockGlyph"
        textFormat: Text.PlainText
        text: "\uf023"
        color: Qt.rgba(0.97, 0.96, 0.94, 0.86)
        font.family: "monospace"
        font.pixelSize: root.lockSize
        horizontalAlignment: Text.AlignHCenter
        anchors.horizontalCenter: parent.horizontalCenter
        topPadding: Math.round(Math.max(12, Math.min(root.height * 0.02, 22)))
        visible: root.lockBackgroundConfig.center.widget !== "animated-lock"
      }

      Components.PasswordField {
        id: passwordField
        objectName: "passwordField"
        fieldWidth: root.passwordWidth
        fieldHeight: root.passwordHeight
        anchors.horizontalCenter: parent.horizontalCenter
        presentation: root.passwordPresentation
        fingerprintConfigured: root.fingerprintConfigured
        fingerprintUnavailable: root.fingerprintUnavailable
        authenticatingPassword: root.previewMode
          ? root.visualState === "authenticating"
          : root.authenticatingPassword
        failureMessage: root.failureMessage
        inputEnabled: root.acceptsInput
        passwordText: root.previewMode ? root.previewPasswordText : root.passwordText
        onPasswordSubmissionStarted: visualStateAdapter.observePasswordAttempt()
        onPasswordTextEdited: function(password) { root.passwordTextEdited(password) }
        onInputPulseRequested: inputPulseAdapter.observeInsertion()
        onSubmitPassword: function(password) { root.submitPassword(password) }
        onClearFailureRequested: root.clearFailureRequested()
        onWakeRequested: root.wakeRequested()
      }
    }
  }
}
