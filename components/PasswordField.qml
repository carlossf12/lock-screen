import QtQuick

Item {
  id: root
  objectName: "passwordField"

  property int fieldWidth: 230
  property int fieldHeight: 46
  property string presentation: "field"
  property bool fingerprintConfigured: false
  property bool fingerprintUnavailable: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property bool inputEnabled: true
  property string passwordText: ""
  property bool syncingPasswordText: false

  // Internal only: previous character count, used to detect ordinary
  // insertions so a payload-free pulse signal can be emitted. It is never
  // exposed to widgets and must never be bound to any visual geometry.
  property int inputBaselineLength: 0
  // A typed key or paste can replace selected text without increasing length.
  property bool replacementInsertionPending: false

  readonly property int fieldFontSize: Math.round(Math.max(16, Math.min(fieldHeight * 0.45, 22)))
  readonly property bool errorState: failureMessage.length > 0
  readonly property bool concealed: presentation === "concealed"
  readonly property bool showFingerprint: fingerprintConfigured || fingerprintUnavailable
  readonly property real fingerprintReserve: showFingerprint ? Math.round(fieldHeight * 0.62) : 0

  implicitWidth: fieldWidth
  implicitHeight: fieldHeight + (statusText.visible ? statusText.implicitHeight + 7 : 0)

  signal submitPassword(string password)
  signal passwordSubmissionStarted()
  signal passwordTextEdited(string password)
  // Payload-free: reports one insertion event, even for multi-character paste.
  // It never carries the character, password, length, or cursor position.
  signal inputPulseRequested()
  signal clearFailureRequested()
  signal wakeRequested()

  function forcePasswordFocus() {
    if (inputEnabled && !authenticatingPassword) passwordInput.forceActiveFocus()
  }

  function restorePasswordFocus() {
    const window = root.Window.window
    if (!window || !window.active || passwordInput.activeFocus) return
    // VT/DPMS can remove the keyboard focus. Leave a focused sibling alone.
    if (!window.activeFocusItem || window.activeFocusItem === window.contentItem) forcePasswordFocus()
  }

  // Returns true when the key was consumed (autorepeat guard, Escape, Ctrl-U).
  function handleWakeKey(event) {
    wakeRequested()
    if (event.isAutoRepeat && event.key !== Qt.Key_Backspace && event.key !== Qt.Key_Delete) {
      event.accepted = true
      return true
    }
    if (event.key === Qt.Key_Escape || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U)) {
      passwordTextEdited("")
      event.accepted = true
      return true
    }
    return false
  }

  // A typed key or paste over a selection inserts without increasing length.
  function isReplacementInsertion(event) {
    var hasSelection = passwordInput.selectionStart !== passwordInput.selectionEnd
    var pasteKey = ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V)
      || ((event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_Insert)
    // KeyEvent.text can contain editing controls (Backspace is U+0008).
    // Only printable text may mark a selected-range replacement as insertion.
    var text = event.text || ""
    var typedKey = text.length > 0
      && !/[\u0000-\u001f\u007f-\u009f]/.test(text)
      && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
    return hasSelection && (typedKey || pasteKey)
  }

  // Service guards run first. Only an unconsumed key may mark a selected-range
  // replacement, so a discarded autorepeat can never leave a pending pulse.
  function handleKeyPress(event) {
    replacementInsertionPending = false
    if (handleWakeKey(event)) return
    replacementInsertionPending = isReplacementInsertion(event)
  }

  function syncPasswordText() {
    if (passwordInput.text === passwordText) return
    syncingPasswordText = true
    passwordInput.text = passwordText
    syncingPasswordText = false
  }

  onPasswordTextChanged: syncPasswordText()
  onInputEnabledChanged: {
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }
  onAuthenticatingPasswordChanged: {
    if (!authenticatingPassword) Qt.callLater(restorePasswordFocus)
  }
  Window.onActiveChanged: Qt.callLater(restorePasswordFocus)
  Window.onActiveFocusItemChanged: Qt.callLater(restorePasswordFocus)
  Component.onCompleted: {
    syncPasswordText()
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  Rectangle {
    id: capsule
    objectName: "passwordCapsule"
    width: root.fieldWidth
    height: root.fieldHeight
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    radius: height / 2
    color: Qt.rgba(0.96, 0.94, 0.9, root.authenticatingPassword ? 0.13 : 0.18)
    border.color: root.errorState ? Qt.rgba(1, 0.36, 0.32, 0.58) : Qt.rgba(1, 0.98, 0.94, 0.32)
    border.width: root.errorState ? 2 : 1
    opacity: root.concealed ? 0 : 1
  }

  TextInput {
    id: passwordInput
    objectName: "passwordInput"
    anchors.fill: capsule
    anchors.leftMargin: Math.round(capsule.height * 0.55) + root.fingerprintReserve
    anchors.rightMargin: Math.round(capsule.height * 0.55) + root.fingerprintReserve
    verticalAlignment: TextInput.AlignVCenter
    horizontalAlignment: TextInput.AlignHCenter
    activeFocusOnPress: true
    clip: true
    enabled: root.inputEnabled && !root.authenticatingPassword
    readOnly: root.authenticatingPassword
    echoMode: TextInput.Password
    passwordCharacter: "\u2022"
    passwordMaskDelay: 0
    color: "#fffaf2"
    selectionColor: Qt.rgba(1, 0.98, 0.94, 0.28)
    selectedTextColor: "#fffaf2"
    font.family: "monospace"
    font.pixelSize: root.fieldFontSize
    cursorVisible: activeFocus && enabled && !root.concealed
    opacity: root.concealed ? 0 : 1
    selectByMouse: false

    onTextChanged: {
      var currentLength = passwordInput.text.length
      if (!root.syncingPasswordText) {
        // A net increase means an insertion occurred (typed, pasted, or
        // committed by an IME). A typed/pasted selection replacement can also
        // insert without increasing length. Each edit is one payload-free
        // pulse; programmatic sync, clear, and deletion do not emit one.
        var insertionOccurred = currentLength > root.inputBaselineLength
          || root.replacementInsertionPending
        root.passwordTextEdited(passwordInput.text)
        if (currentLength > 0) root.wakeRequested()
        if (currentLength > 0 && root.failureMessage.length > 0) root.clearFailureRequested()
        if (insertionOccurred) root.inputPulseRequested()
      }
      root.inputBaselineLength = currentLength
      root.replacementInsertionPending = false
    }

    onAccepted: {
      var submitted = passwordInput.text
      if (submitted.length > 0) root.passwordSubmissionStarted()
      root.passwordTextEdited("")
      if (submitted.length > 0) root.submitPassword(submitted)
    }

    Keys.onPressed: function(event) { root.handleKeyPress(event) }
    Keys.onReleased: root.replacementInsertionPending = false
  }

  Text {
    objectName: "passwordPlaceholder"
    textFormat: Text.PlainText
    anchors.fill: capsule
    anchors.leftMargin: Math.round(capsule.height * 0.55) + root.fingerprintReserve
    anchors.rightMargin: Math.round(capsule.height * 0.55) + root.fingerprintReserve
    visible: passwordInput.text.length === 0
    text: root.authenticatingPassword ? "Checking..." : ""
    color: Qt.rgba(0.97, 0.96, 0.94, 0.72)
    font.family: "monospace"
    font.pixelSize: root.fieldFontSize
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    opacity: root.concealed ? 0 : 1
  }

  Text {
    objectName: "concealedInputHint"
    textFormat: Text.PlainText
    anchors.fill: capsule
    visible: root.concealed
    text: root.authenticatingPassword ? "Checking..." : "Type password"
    color: Qt.rgba(0.97, 0.96, 0.94, 0.72)
    font.family: "monospace"
    font.pixelSize: Math.round(root.fieldFontSize * 0.72)
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
  }

  Text {
    objectName: "fingerprintIndicator"
    textFormat: Text.PlainText
    anchors.right: capsule.right
    anchors.rightMargin: Math.round(capsule.height * 0.4)
    anchors.verticalCenter: capsule.verticalCenter
    visible: root.showFingerprint
    text: root.fingerprintUnavailable ? "󰺱" : "󰈷"
    color: root.fingerprintUnavailable
      ? Qt.rgba(1, 0.54, 0.48, 0.95)
      : Qt.rgba(0.97, 0.96, 0.94, 0.55)
    Accessible.name: root.fingerprintUnavailable ? "Fingerprint unavailable" : "Fingerprint"
    font.family: "monospace"
    font.pixelSize: Math.round(root.fieldFontSize * 0.75)
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }

  Text {
    id: statusText
    objectName: "passwordStatusText"
    textFormat: Text.PlainText
    anchors.top: capsule.bottom
    anchors.topMargin: 7
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.max(root.fieldWidth, 240)
    visible: root.failureMessage.length > 0
    text: root.failureMessage
    color: Qt.rgba(1, 0.54, 0.48, 0.95)
    font.family: "monospace"
    font.pixelSize: Math.round(Math.max(11, Math.min(root.fieldHeight * 0.28, 14)))
    horizontalAlignment: Text.AlignHCenter
    elide: Text.ElideRight
  }
}
