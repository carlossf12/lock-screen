import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "LockBackgroundConfig.js" as LockBackgroundConfig
import "components" as Components

Item {
  id: root

  property var shell: null
  property var service: null
  property bool pendingOpen: false
  property bool closingFromHost: false
  property string activeSection: "background"

  readonly property bool opened: window.visible
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME")
    || (Quickshell.env("HOME") + "/.config")
  readonly property string configPath: configHome
    + "/omarchy/carlossf12.lock-screen.json"
  readonly property var persistedConfig: settingsState.persistedConfig
  readonly property var draftConfig: settingsState.draftConfig
  readonly property var draftValidation: settingsState.draftValidation
  readonly property bool savePending: settingsState.savePending
  readonly property string saveError: settingsState.saveError
  readonly property bool editingEnabled: settingsState.sourceSupported
    && !settingsState.savePending
  readonly property bool applyEnabled: settingsState.applyEnabled
    && customPreview.applyReady
  readonly property var presets: LockBackgroundConfig.presetCatalog()
  readonly property var positions: [
    { value: "top-left", label: "Top left" },
    { value: "top", label: "Top" },
    { value: "top-right", label: "Top right" },
    { value: "left", label: "Left" },
    { value: "center", label: "Center" },
    { value: "right", label: "Right" },
    { value: "bottom-left", label: "Bottom left" },
    { value: "bottom", label: "Bottom" },
    { value: "bottom-right", label: "Bottom right" }
  ]

  function modeLabel(mode) {
    if (mode === "current") return "Current"
    if (mode === "custom") return "Custom"
    return "Fixed"
  }

  function configLabel(config) {
    if (config.backgroundMode === "fixed")
      return "Fixed - " + LockBackgroundConfig.presetLabel(config.fixedPreset)
    return modeLabel(config.backgroundMode)
  }

  function beginEditing() {
    settingsState.beginEditing()
  }

  function showPanel() {
    beginEditing()
    pendingOpen = false
    closingFromHost = false
    activeSection = "background"
    window.visible = true
    Qt.callLater(function() { sectionGroup.forceActiveFocus() })
  }

  function open(payloadJson) {
    if (settingsState.ready) showPanel()
    else {
      pendingOpen = true
      configFile.reload()
    }
  }

  function close() {
    closingFromHost = true
    pendingOpen = false
    window.visible = false
    beginEditing()
    closingFromHost = false
  }

  function requestClose() {
    if (settingsState.savePending) return
    if (shell && typeof shell.hide === "function")
      shell.hide("carlossf12.lock-screen")
    else window.visible = false
  }

  function cancelEditing() {
    if (settingsState.savePending) return
    beginEditing()
    requestClose()
  }

  function applyDraft() {
    if (!applyEnabled) return
    settingsState.applyDraft()
  }

  function applyLoadedConfig(raw) {
    settingsState.load(raw, !window.visible)
    if (pendingOpen) showPanel()
  }

  Components.SettingsState {
    id: settingsState

    onWriteRequested: function(serialized) {
      configFile.setText(serialized)
    }

    onCloseRequested: root.requestClose()
  }

  FileView {
    id: configFile
    path: root.configPath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      if (!settingsState.savePending) root.applyLoadedConfig(text())
    }
    onLoadFailed: {
      if (!settingsState.savePending) root.applyLoadedConfig("")
    }
    onFileChanged: reload()
    onSaved: settingsState.saveSucceeded()
    onSaveFailed: function(error) { settingsState.saveFailed() }
  }

  FloatingWindow {
    id: window
    title: "Lock Screen Settings"
    visible: false
    color: Commons.Color.background
    implicitWidth: 640
    implicitHeight: 590
    minimumSize: Qt.size(520, 440)
    maximumSize: Qt.size(760, 760)

    onVisibleChanged: {
      if (!visible && !settingsState.savePending) settingsState.beginEditing()
      if (!visible && !root.closingFromHost
          && root.shell && typeof root.shell.hide === "function") {
        root.shell.hide("carlossf12.lock-screen")
      }
    }

    FocusScope {
      anchors.fill: parent
      focus: true

      Keys.onEscapePressed: root.cancelEditing()

      Column {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Style.space(16)
        anchors.leftMargin: Style.space(16)
        anchors.rightMargin: Style.space(16)
        spacing: Style.space(6)

        Text {
          width: parent.width
          text: "Lock Screen Settings"
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.iconLarge
          font.bold: true
        }

        Text {
          width: parent.width
          text: "Active: " + root.configLabel(root.persistedConfig)
          color: Qt.darker(Commons.Color.foreground, 1.35)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }

        Text {
          width: parent.width
          visible: settingsState.statusMessage !== ""
          text: settingsState.statusMessage
          color: settingsState.sourceSupported ? Commons.Color.foreground : Commons.Color.urgent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Ui.ButtonGroup {
          id: sectionGroup
          width: parent.width
          options: [
            { value: "background", label: "Background" },
            { value: "appearance", label: "Appearance" },
            { value: "center", label: "Center" }
          ]
          value: root.activeSection
          onChanged: function(value) { root.activeSection = value }
        }
      }

      Item {
        id: contentArea
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footer.top
        anchors.topMargin: Style.space(10)
        anchors.leftMargin: Style.space(16)
        anchors.rightMargin: Style.space(16)
        anchors.bottomMargin: Style.space(10)

        ScrollView {
          id: backgroundScroll
          anchors.fill: parent
          visible: root.activeSection === "background"
          clip: true
          contentWidth: availableWidth

          Column {
            width: backgroundScroll.availableWidth
            spacing: Style.space(10)
            enabled: root.editingEnabled

            Text {
              width: parent.width
              text: "Wallpaper source"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            Ui.ButtonGroup {
              id: modeGroup
              width: parent.width
              options: [
                { value: "fixed", label: "Fixed" },
                { value: "current", label: "Current" },
                { value: "custom", label: "Custom" }
              ]
              value: settingsState.draftConfig.backgroundMode
              onChanged: function(value) { settingsState.setDraftMode(value) }
            }

            Text {
              width: parent.width
              visible: settingsState.draftConfig.backgroundMode !== "fixed"
              text: settingsState.draftConfig.backgroundMode === "current"
                ? "Follow the current desktop wallpaper."
                : "Use an absolute path to another image."
              color: Qt.darker(Commons.Color.foreground, 1.3)
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              wrapMode: Text.WordWrap
            }

            Grid {
              id: presetGrid
              anchors.horizontalCenter: parent.horizontalCenter
              width: Math.min(parent.width, 440)
              columns: width < 360 ? 1 : 2
              spacing: Style.space(8)
              visible: settingsState.draftConfig.backgroundMode === "fixed"

              Repeater {
                model: root.presets

                delegate: Rectangle {
                  id: presetCard
                  required property var modelData

                  readonly property bool selected:
                    settingsState.draftConfig.fixedPreset === modelData.id

                  width: presetGrid.columns === 1
                    ? presetGrid.width
                    : (presetGrid.width - presetGrid.spacing) / 2
                  height: width * 9 / 16
                  radius: 6
                  color: Commons.Color.background
                  border.width: selected ? 3 : 1
                  border.color: selected
                    ? Commons.Color.accent
                    : Qt.rgba(1, 1, 1, 0.24)
                  clip: true

                  Image {
                    anchors.fill: parent
                    anchors.margins: presetCard.border.width
                    source: Qt.resolvedUrl(presetCard.modelData.assetPath)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                  }

                  Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: presetCard.border.width
                    height: Style.space(28)
                    color: Qt.rgba(0.02, 0.03, 0.05, 0.78)

                    Text {
                      anchors.fill: parent
                      anchors.leftMargin: Style.space(8)
                      anchors.rightMargin: Style.space(8)
                      text: presetCard.modelData.label
                      color: presetCard.selected ? Commons.Color.accent : "white"
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      font.bold: presetCard.selected
                      verticalAlignment: Text.AlignVCenter
                      elide: Text.ElideRight
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked:
                      settingsState.setDraftPreset(presetCard.modelData.id)
                  }
                }
              }
            }

            Column {
              width: parent.width
              spacing: Style.space(7)
              visible: settingsState.draftConfig.backgroundMode === "custom"

              Text {
                text: "Custom path"
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Ui.TextField {
                id: customPathField
                width: parent.width
                text: settingsState.draftConfig.backgroundPath
                placeholderText: "/absolute/path/to/image.jpg"
                activeFocusOnTab: true
                onTextEdited: settingsState.setDraftPath(text)
              }

              Row {
                spacing: Style.space(8)

                Ui.Button {
                  text: "Paste"
                  bordered: true
                  focusable: true
                  onClicked: customPreview.paste(Quickshell.clipboardText)
                }

                Ui.Button {
                  text: "Clear"
                  bordered: true
                  focusable: true
                  onClicked: customPreview.clear()
                }
              }

              Rectangle {
                width: parent.width
                height: Style.space(150)
                radius: 6
                color: Qt.rgba(1, 1, 1, 0.035)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.16)
                clip: true

                Components.CustomWallpaperPreview {
                  id: customPreview
                  anchors.fill: parent
                  anchors.margins: 1
                  path: settingsState.draftConfig.backgroundPath
                  backgroundMode: settingsState.draftConfig.backgroundMode
                  pathValid: settingsState.draftValidation.valid
                  onPathChangeRequested: function(requestedPath) {
                    settingsState.setDraftPath(requestedPath)
                  }
                }
              }

              Text {
                width: parent.width
                text: settingsState.draftValidation.valid
                  ? customPreview.statusText
                  : settingsState.draftValidation.error
                color: customPreview.statusKind === "ready"
                  && settingsState.draftValidation.valid
                    ? Commons.Color.accent
                    : (customPreview.statusKind === "loading"
                        ? Commons.Color.foreground
                        : Commons.Color.urgent)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }
            }
          }
        }

        ScrollView {
          id: appearanceScroll
          anchors.fill: parent
          visible: root.activeSection === "appearance"
          clip: true
          contentWidth: availableWidth

          Column {
            width: appearanceScroll.availableWidth
            spacing: Style.space(12)
            enabled: root.editingEnabled

            Text {
              width: parent.width
              text: "Image fit"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            Ui.ButtonGroup {
              width: parent.width
              options: [
                { value: "cover", label: "Cover" },
                { value: "contain", label: "Contain" }
              ]
              value: settingsState.draftConfig.appearance.fit
              onChanged: function(value) { settingsState.setDraftFit(value) }
            }

            Text {
              width: parent.width
              text: "Image position"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            Grid {
              id: positionGrid
              width: parent.width
              columns: 3
              spacing: Style.space(7)

              Repeater {
                model: root.positions

                delegate: Rectangle {
                  required property var modelData
                  readonly property bool selected:
                    settingsState.draftConfig.appearance.position
                      === modelData.value

                  width: (positionGrid.width - positionGrid.spacing * 2) / 3
                  height: Style.space(42)
                  radius: 5
                  color: selected
                    ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.18)
                    : Qt.rgba(1, 1, 1, 0.04)
                  border.width: selected ? 2 : 1
                  border.color: selected
                    ? Commons.Color.accent
                    : Qt.rgba(1, 1, 1, 0.2)

                  Text {
                    anchors.fill: parent
                    anchors.margins: Style.space(4)
                    text: modelData.label
                    color: selected ? Commons.Color.accent : Commons.Color.foreground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    font.bold: selected
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked:
                      settingsState.setDraftPosition(parent.modelData.value)
                  }
                }
              }
            }

            Ui.Toggle {
              width: parent.width
              label: "Blur"
              description: "Soften the wallpaper behind lock screen content."
              checked: settingsState.draftConfig.appearance.blur.enabled
              onClicked: settingsState.setDraftBlurEnabled(!checked)
            }

            Row {
              width: parent.width
              spacing: Style.space(10)
              enabled: settingsState.draftConfig.appearance.blur.enabled

              Slider {
                id: blurSlider
                width: parent.width - blurValue.width - parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                from: 0
                to: 1
                stepSize: 0.01
                value: settingsState.draftConfig.appearance.blur.amount
                onMoved: settingsState.setDraftBlurAmount(value)
              }

              Text {
                id: blurValue
                width: Style.space(44)
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(
                  settingsState.draftConfig.appearance.blur.amount * 100
                ) + "%"
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                horizontalAlignment: Text.AlignRight
              }
            }

            Ui.Toggle {
              width: parent.width
              label: "Dark overlay"
              description: "Improve contrast between the wallpaper and controls."
              checked: settingsState.draftConfig.appearance.overlay.enabled
              onClicked: settingsState.setDraftOverlayEnabled(!checked)
            }

            Row {
              width: parent.width
              spacing: Style.space(10)
              enabled: settingsState.draftConfig.appearance.overlay.enabled

              Slider {
                id: overlaySlider
                width: parent.width - overlayValue.width - parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                from: 0
                to: 1
                stepSize: 0.01
                value: settingsState.draftConfig.appearance.overlay.opacity
                onMoved: settingsState.setDraftOverlayOpacity(value)
              }

              Text {
                id: overlayValue
                width: Style.space(44)
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(
                  settingsState.draftConfig.appearance.overlay.opacity * 100
                ) + "%"
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                horizontalAlignment: Text.AlignRight
              }
            }
          }
        }

        ScrollView {
          id: centerScroll
          anchors.fill: parent
          visible: root.activeSection === "center"
          clip: true
          contentWidth: availableWidth

          Column {
            width: centerScroll.availableWidth
            spacing: Style.space(10)
            enabled: root.editingEnabled

            Text {
              width: parent.width
              text: "Center widget"
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            Text {
              width: parent.width
              text: "Choose the center presentation stored in schema v2. "
                + "Widget rendering will be added in the next implementation phases."
              color: Qt.darker(Commons.Color.foreground, 1.3)
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              wrapMode: Text.WordWrap
            }

            Ui.ButtonGroup {
              width: parent.width
              options: [
                { value: "clock", label: "Clock" },
                { value: "arc-clock", label: "Arc clock" },
                { value: "animated-lock", label: "Animated lock" },
                { value: "none", label: "None" }
              ]
              value: settingsState.draftConfig.center.widget
              onChanged: function(value) {
                settingsState.setDraftCenterWidget(value)
              }
            }

            Text {
              width: parent.width
              text: "Password presentation is derived from the selected widget "
                + "and is not stored separately."
              color: Qt.darker(Commons.Color.foreground, 1.3)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }
          }
        }
      }

      Column {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Style.space(16)
        anchors.rightMargin: Style.space(16)
        anchors.bottomMargin: Style.space(16)
        spacing: Style.space(8)

        Text {
          width: parent.width
          visible: settingsState.saveError !== ""
          text: settingsState.saveError
          color: Commons.Color.urgent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Row {
          anchors.right: parent.right
          spacing: Style.space(10)

          Ui.Button {
            text: "Cancel"
            bordered: true
            focusable: true
            enabled: !settingsState.savePending
            onClicked: root.cancelEditing()
          }

          Ui.Button {
            text: settingsState.savePending ? "Applying..." : "Apply"
            bordered: true
            selected: true
            focusable: true
            enabled: root.applyEnabled
            onClicked: root.applyDraft()
          }
        }
      }
    }
  }
}
