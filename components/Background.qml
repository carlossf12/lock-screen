import QtQuick
import QtQuick.Effects

Item {
  id: root

  property url primarySource: ""
  property url fallbackSource: ""
  property size primaryDecodeSize: Qt.size(0, 0)
  property bool primaryFailed: false
  property string fit: "cover"
  property string position: "center"
  property bool blurEnabled: true
  property real blurAmount: 0.46

  readonly property bool usePrimary: primarySource.toString().length > 0 && !primaryFailed
  readonly property url effectiveSource: usePrimary ? primarySource : fallbackSource
  readonly property size decodeSize: usePrimary && primaryDecodeSize.width > 0 && primaryDecodeSize.height > 0
    ? primaryDecodeSize
    : Qt.size(width, height)
  readonly property int wallpaperFillMode: fit === "contain"
    ? Image.PreserveAspectFit
    : Image.PreserveAspectCrop
  readonly property int wallpaperHorizontalAlignment:
    ["top-left", "left", "bottom-left"].indexOf(position) !== -1
      ? Image.AlignLeft
      : (["top-right", "right", "bottom-right"].indexOf(position) !== -1
          ? Image.AlignRight
          : Image.AlignHCenter)
  readonly property int wallpaperVerticalAlignment:
    ["top-left", "top", "top-right"].indexOf(position) !== -1
      ? Image.AlignTop
      : (["bottom-left", "bottom", "bottom-right"].indexOf(position) !== -1
          ? Image.AlignBottom
          : Image.AlignVCenter)

  onPrimarySourceChanged: primaryFailed = false

  Rectangle {
    anchors.fill: parent
    color: "#080b10"
  }

  Image {
    id: wallpaper
    objectName: "wallpaper"
    anchors.fill: parent
    source: root.decodeSize.width > 0 && root.decodeSize.height > 0 ? root.effectiveSource : ""
    fillMode: root.wallpaperFillMode
    horizontalAlignment: root.wallpaperHorizontalAlignment
    verticalAlignment: root.wallpaperVerticalAlignment
    clip: true
    asynchronous: true
    cache: true
    sourceSize: root.decodeSize
    onStatusChanged: {
      if (status === Image.Error && root.usePrimary && root.primarySource !== root.fallbackSource)
        root.primaryFailed = true
    }
  }

  MultiEffect {
    id: backgroundEffect
    objectName: "backgroundEffect"
    anchors.fill: wallpaper
    source: wallpaper
    autoPaddingEnabled: false
    blurEnabled: root.blurEnabled && wallpaper.status === Image.Ready
    blur: root.blurAmount
    blurMax: 64
    blurMultiplier: 0.58
    brightness: -0.04
    contrast: -0.04
    saturation: 0.9
  }
}
