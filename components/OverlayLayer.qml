import QtQuick

Item {
  id: root

  property bool overlayEnabled: true
  property real overlayOpacity: 0.44

  visible: overlayEnabled

  Rectangle {
    objectName: "uniformTint"
    anchors.fill: parent
    color: Qt.rgba(0.02, 0.027, 0.043, root.overlayOpacity)
  }

  Rectangle {
    objectName: "topScrim"
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    height: parent.height * 0.34
    gradient: Gradient {
      GradientStop { position: 0.0; color: Qt.rgba(0.008, 0.012, 0.024, 0.6) }
      GradientStop { position: 1.0; color: Qt.rgba(0.008, 0.012, 0.024, 0.0) }
    }
  }

  Rectangle {
    objectName: "bottomScrim"
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: parent.height * 0.42
    gradient: Gradient {
      GradientStop { position: 0.0; color: Qt.rgba(0.008, 0.012, 0.024, 0.0) }
      GradientStop { position: 1.0; color: Qt.rgba(0.008, 0.012, 0.024, 0.7) }
    }
  }
}
