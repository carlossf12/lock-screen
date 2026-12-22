import QtQuick

Item {
  id: root
  objectName: "clockWidget"

  property date displayDate: new Date()
  property int clockSize: 128
  property int weekdaySize: 22
  property int dateSize: 16
  property int contentSpacing: 12

  implicitWidth: clockContent.implicitWidth
  implicitHeight: clockContent.implicitHeight

  Column {
    id: clockContent
    width: root.width
    spacing: root.contentSpacing

    ClockBlock {
      objectName: "clockBlock"
      anchors.horizontalCenter: parent.horizontalCenter
      displayDate: root.displayDate
      fontSize: root.clockSize
    }

    Rectangle {
      objectName: "clockSeparator"
      width: Math.round(Math.max(104, Math.min(parent.width * 0.24, 156)))
      height: 1
      radius: 1
      color: Qt.rgba(1, 0.98, 0.94, 0.36)
      anchors.horizontalCenter: parent.horizontalCenter
    }

    DateBlock {
      objectName: "dateBlock"
      width: parent.width
      displayDate: root.displayDate
      weekdaySize: root.weekdaySize
      dateSize: root.dateSize
    }
  }
}
