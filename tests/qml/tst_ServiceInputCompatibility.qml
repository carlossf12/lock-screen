import QtQuick
import QtTest
import "../../components" as Components

Item {
  id: scene
  width: 600
  height: 350

  Component {
    id: field
    Components.PasswordField {}
  }

  TestCase {
    name: "ServiceInputCompatibility"
    when: windowShown

    function test_autoRepeatDropsTypingAndSubmitButLeavesDeletion() {
      const view = createTemporaryObject(field, scene)
      verify(view)
      for (const key of [Qt.Key_A, Qt.Key_Return, Qt.Key_Enter]) {
        const event = { key: key, isAutoRepeat: true, modifiers: 0, accepted: false }
        view.handleWakeKey(event)
        verify(event.accepted)
      }
      for (const key of [Qt.Key_Backspace, Qt.Key_Delete]) {
        const event = { key: key, isAutoRepeat: true, modifiers: 0, accepted: false }
        view.handleWakeKey(event)
        verify(!event.accepted)
      }
      const event = { key: Qt.Key_A, isAutoRepeat: false, modifiers: 0, accepted: false }
      view.handleWakeKey(event)
      verify(!event.accepted)
    }

    function test_restoresLostFocusWithoutTakingItFromASibling() {
      const view = createTemporaryObject(field, scene)
      verify(view)
      const input = findChild(view, "passwordInput")
      const window = view.Window.window
      if (!window.active) skip("Qt backend has no active test window")
      view.forcePasswordFocus()
      tryCompare(input, "activeFocus", true)
      scene.forceActiveFocus()
      view.restorePasswordFocus()
      verify(scene.activeFocus)
      window.contentItem.forceActiveFocus()
      tryCompare(input, "activeFocus", true)
      view.inputEnabled = false
      window.contentItem.forceActiveFocus()
      view.restorePasswordFocus()
      verify(!input.activeFocus)
      view.inputEnabled = true
      view.authenticatingPassword = true
      window.contentItem.forceActiveFocus()
      view.restorePasswordFocus()
      verify(!input.activeFocus)
    }

    function test_selectedDeletionStillEditsTheField() {
      const view = createTemporaryObject(field, scene)
      verify(view)
      const input = findChild(view, "passwordInput")
      if (!view.Window.window.active) skip("Qt backend has no active test window")
      view.forcePasswordFocus()
      tryCompare(input, "activeFocus", true)
      for (const key of [Qt.Key_Backspace, Qt.Key_Delete]) {
        input.text = "abcd"
        input.select(1, 3)
        keyClick(key)
        compare(input.text, "ad")
      }
    }
  }
}
