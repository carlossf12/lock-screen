import QtQuick

Item {
  id: root

  property string path: ""
  property string backgroundMode: "fixed"
  property bool pathValid: false

  readonly property string normalizedPath: String(path || "").trim()
  readonly property url previewSource: pathValid ? fileUrl(normalizedPath) : ""
  readonly property int previewStatus: previewImage.status
  readonly property bool ready: previewStatus === Image.Ready
  readonly property bool applyReady: applyReadyFor(
    backgroundMode,
    previewStatus,
    pathValid
  )
  readonly property string statusKind: statusKindFor(
    normalizedPath,
    previewStatus,
    pathValid
  )
  readonly property string statusText: {
    if (statusKind === "loading") return "Loading…"
    if (statusKind === "ready") return "Image ready"
    if (statusKind === "error") return "Unable to load image"
    return "Enter an absolute image path"
  }

  signal pathChangeRequested(string requestedPath)

  function fileUrl(value) {
    var text = String(value || "").trim()
    if (!text) return ""
    var encoded = text.split("/").map(encodeURIComponent).join("/")
    return "file://" + encoded
  }

  function applyReadyFor(mode, status, isPathValid) {
    return mode !== "custom"
      || (isPathValid === true && status === Image.Ready)
  }

  function statusKindFor(value, status, isPathValid) {
    if (!String(value || "").trim()) return "empty"
    if (isPathValid === false) return "invalid"
    if (status === Image.Loading) return "loading"
    if (status === Image.Ready) return "ready"
    if (status === Image.Error) return "error"
    return "empty"
  }

  function paste(text) {
    pathChangeRequested(String(text || "").trim())
  }

  function clear() {
    pathChangeRequested("")
  }

  Image {
    id: previewImage
    objectName: "customPreviewImage"
    anchors.fill: parent
    source: root.previewSource
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    cache: false
    sourceSize.width: width
    sourceSize.height: height
  }
}
