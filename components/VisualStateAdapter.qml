import QtQuick

Item {
  id: root

  property bool previewMode: false
  property string previewVisualState: ""
  property int previewFailureSerial: 0

  property bool authenticatingPassword: false
  property string failureMessage: ""
  property int failedAttempts: 0
  property bool inputEnabled: true
  property bool hasUserInput: false

  property bool passwordAttemptPending: false

  readonly property string productionVisualState: resolveProductionState()
  readonly property bool previewOverrideActive: previewMode
    && isKnownState(previewVisualState)
  readonly property string visualState: previewOverrideActive
    ? previewVisualState
    : productionVisualState
  readonly property int failureSerial: previewOverrideActive
    ? Math.max(0, previewFailureSerial)
    : Math.max(0, failedAttempts)

  function isKnownState(value) {
    return value === "waiting"
      || value === "typing"
      || value === "authenticating"
      || value === "failure"
      || value === "success"
  }

  function resolveProductionState() {
    if (failureMessage.length > 0) return "failure"
    if (!inputEnabled) return passwordAttemptPending ? "success" : "waiting"
    if (authenticatingPassword || passwordAttemptPending) return "authenticating"
    if (hasUserInput) return "typing"
    return "waiting"
  }

  function observePasswordAttempt() {
    passwordAttemptPending = true
  }

  onAuthenticatingPasswordChanged: {
    if (authenticatingPassword) observePasswordAttempt()
  }

  onFailureMessageChanged: {
    if (failureMessage.length > 0) passwordAttemptPending = false
  }

  onInputEnabledChanged: {
    if (inputEnabled) passwordAttemptPending = false
  }
}
