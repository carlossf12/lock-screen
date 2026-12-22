import QtQuick

// One instance belongs to one LockView. Tokens carry only an insertion edge.
QtObject {
  property bool previewMode: false
  property int inputPulseSerial: 0
  property int previewInputPulseSerial: 0

  readonly property int effectiveInputPulseSerial: previewMode
    ? previewInputPulseSerial
    : inputPulseSerial

  function observeInsertion() {
    if (!previewMode) inputPulseSerial += 1
  }
}
