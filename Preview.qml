pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
  id: root

  property var visualStates: [
    "waiting", "typing", "authenticating", "failure", "success"
  ]
  property int visualStateIndex: 0
  property int failureSerial: 0
  property int previewPulseSerial: 0
  property bool previewFingerprintUnavailable: false
  readonly property string previewVisualState: visualStates[visualStateIndex]

  Timer {
    interval: 1800
    repeat: true
    running: true
    onTriggered: {
      root.visualStateIndex = (root.visualStateIndex + 1) % root.visualStates.length
      if (root.previewVisualState === "failure") root.failureSerial += 1
    }
  }

  // Non-locking harness only: drive the same payload-free insertion token so
  // the per-character pulse can be reviewed without a real password.
  Timer {
    interval: 620
    repeat: true
    running: root.previewVisualState === "typing"
    onTriggered: root.previewPulseSerial += 1
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: previewWindow
      required property var modelData

      screen: modelData
      visible: true
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "carlossf12-lock-screen-preview"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region {}

      LockView {
        anchors.fill: parent
        previewMode: true
        previewVisualState: root.previewVisualState
        previewFailureSerial: root.failureSerial
        previewInputPulseSerial: root.previewPulseSerial
        previewPasswordText: "••••"
        fingerprintUnavailable: root.previewFingerprintUnavailable
        inputEnabled: false
      }
    }
  }
}
