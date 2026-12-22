import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "CenterWidgetHost"
  when: windowShown
  width: 720
  height: 520

  Window {
    id: testWindow
    width: testCase.width
    height: testCase.height
    visible: true

    Item {
      id: testSurface
      anchors.fill: parent
    }
  }

  Component {
    id: hostComponent

    Components.CenterWidgetHost {
      width: 640
      clockSize: 128
      weekdaySize: 22
      dateSize: 16
      contentSpacing: 12
      displayDate: new Date(2026, 8, 18, 14, 7)
    }
  }

  function createHost(properties) {
    var host = createTemporaryObject(hostComponent, testSurface, properties || {})
    verify(host !== null)
    tryVerify(function() {
      return host.widget === "none" || host.loadedItem !== null
    })
    return host
  }

  function test_clockLoadsClockWidget() {
    var host = createHost({ widget: "clock" })

    compare(host.widget, "clock")
    compare(host.resolvedWidget, "clock")
    verify(host.loadedItem !== null)
    compare(host.loadedItem.objectName, "clockWidget")
    compare(host.visible, true)
  }

  function test_noneLoadsNoCenterWidget() {
    var host = createHost({ widget: "none" })

    compare(host.widget, "none")
    compare(host.resolvedWidget, "none")
    compare(host.loadedItem, null)
    compare(host.implicitHeight, 0)
    compare(host.visible, false)
  }

  function test_arcClockLoadsDistinctWidget() {
    var host = createHost({ widget: "arc-clock" })

    compare(host.widget, "arc-clock")
    compare(host.resolvedWidget, "arc-clock")
    verify(host.loadedItem !== null)
    compare(host.loadedItem.objectName, "arcClockWidget")
  }

  function test_animatedLockLoadsDistinctWidget() {
    var host = createHost({ widget: "animated-lock" })

    compare(host.widget, "animated-lock")
    compare(host.resolvedWidget, "animated-lock")
    verify(host.loadedItem !== null)
    compare(host.loadedItem.objectName, "animatedLockWidget")
  }

  function test_unexpectedValueUsesClockWithoutMutatingSelection() {
    var host = createHost({ widget: "future-widget" })

    compare(host.widget, "future-widget")
    compare(host.resolvedWidget, "clock")
    verify(host.loadedItem !== null)
    compare(host.loadedItem.objectName, "clockWidget")
  }

  function test_displayAndGeometryChangesKeepLoadedItemIdentity() {
    var host = createHost({ widget: "clock" })
    var originalItem = host.loadedItem

    host.displayDate = new Date(2026, 8, 19, 9, 31)
    host.clockSize = 144
    host.weekdaySize = 24
    host.dateSize = 18
    host.contentSpacing = 14
    wait(0)

    compare(host.loadedItem, originalItem)
    compare(host.loadedItem.displayDate.getTime(), host.displayDate.getTime())
    compare(host.loadedItem.clockSize, 144)
    compare(host.loadedItem.contentSpacing, 14)
  }

  function test_animatedLockVisualStatesKeepIdentityAndDriveOpen() {
    var host = createHost({ widget: "animated-lock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    var states = ["typing", "authenticating", "failure", "success"]
    for (var i = 0; i < states.length; i += 1) {
      host.visualState = states[i]
      host.failureSerial = i + 1
      wait(0)

      compare(host.loadedItem, originalItem)
      compare(host.loadedItem.visualState, states[i])
      compare(host.loadedItem.failureSerial, i + 1)
      compare(host.loadedItem.open, states[i] === "success")
    }

    compare(host.loadedItem.open, true)
    host.visualState = "waiting"
    wait(0)
    compare(host.loadedItem, originalItem)
    compare(host.loadedItem.open, false)
    compare(loadedItemSpy.count, 0)
  }

  function test_arcClockVisualStatesKeepIdentityAndStaticGeometry() {
    var host = createHost({ widget: "arc-clock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.visualState = "authenticating"
    host.failureSerial = 2
    wait(0)

    compare(host.loadedItem, originalItem)
    compare(host.loadedItem.visualState, "authenticating")
    compare(host.loadedItem.failureSerial, 2)
    compare(loadedItemSpy.count, 0)
  }

  function test_clockIgnoresVisualInputsWithoutReloading() {
    var host = createHost({ widget: "clock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.visualState = "failure"
    host.failureSerial = 3
    wait(0)

    compare(host.loadedItem, originalItem)
    verify(!("visualState" in host.loadedItem))
    verify(!("failureSerial" in host.loadedItem))
    compare(loadedItemSpy.count, 0)
  }

  function test_invalidVisualStateFallsBackWithoutPasswordApi() {
    var host = createHost({
      widget: "animated-lock",
      visualState: "future-state"
    })

    compare(host.resolvedVisualState, "waiting")
    compare(host.loadedItem.visualState, "waiting")
    verify(!("passwordText" in host))
    verify(!("passwordLength" in host))
    verify(!("passwordText" in host.loadedItem))
    verify(!("passwordLength" in host.loadedItem))
  }

  function verifySwitchRecreatesOnce(fromWidget, toWidget, expectedObjectName) {
    var host = createHost({ widget: fromWidget })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = toWidget
    tryVerify(function() {
      return host.loadedItem !== null
        && host.loadedItem.objectName === expectedObjectName
    })

    verify(host.loadedItem !== originalItem)
    compare(loadedItemSpy.count, 1)
  }

  function test_clockToAnimatedLockReplacesItemOnce() {
    verifySwitchRecreatesOnce("clock", "animated-lock", "animatedLockWidget")
  }

  function test_animatedLockToClockReplacesItemOnce() {
    verifySwitchRecreatesOnce("animated-lock", "clock", "clockWidget")
  }

  function test_arcClockToAnimatedLockReplacesItemOnce() {
    verifySwitchRecreatesOnce("arc-clock", "animated-lock", "animatedLockWidget")
  }

  function test_animatedLockToArcClockReplacesItemOnce() {
    verifySwitchRecreatesOnce("animated-lock", "arc-clock", "arcClockWidget")
  }

  function test_clockToArcClockReplacesItemOnce() {
    var host = createHost({ widget: "clock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "arc-clock"
    tryVerify(function() {
      return host.loadedItem !== null
        && host.loadedItem.objectName === "arcClockWidget"
    })

    verify(host.loadedItem !== originalItem)
    compare(loadedItemSpy.count, 1)
  }

  function test_arcClockToClockReplacesItemOnce() {
    var host = createHost({ widget: "arc-clock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "clock"
    tryVerify(function() {
      return host.loadedItem !== null
        && host.loadedItem.objectName === "clockWidget"
    })

    verify(host.loadedItem !== originalItem)
    compare(loadedItemSpy.count, 1)
  }

  function test_arcClockNoOpAndPropertyChangesKeepIdentity() {
    var host = createHost({ widget: "arc-clock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "arc-clock"
    host.displayDate = new Date(2026, 8, 19, 9, 31)
    host.clockSize = 144
    host.weekdaySize = 24
    host.dateSize = 18
    host.contentSpacing = 14
    host.width = 600
    wait(0)

    compare(host.loadedItem, originalItem)
    compare(host.loadedItem.displayDate.getTime(), host.displayDate.getTime())
    compare(host.loadedItem.clockSize, 144)
    compare(host.loadedItem.contentSpacing, 14)
    compare(loadedItemSpy.count, 0)
  }

  function test_switchingClockToNoneRemovesOnlyLoadedItem() {
    var host = createHost({ widget: "clock" })
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "none"
    tryCompare(host, "loadedItem", null)

    compare(loadedItemSpy.count, 1)
    compare(host.visible, false)
  }

  function test_switchingArcClockToNoneRemovesOnlyLoadedItem() {
    var host = createHost({ widget: "arc-clock" })
    compare(host.loadedItem.objectName, "arcClockWidget")
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "none"
    tryCompare(host, "loadedItem", null)

    compare(host.widget, "none")
    compare(host.resolvedWidget, "none")
    compare(loadedItemSpy.count, 1)
    compare(host.implicitHeight, 0)
    compare(host.visible, false)
  }

  function test_switchingNoneToClockRestoresOneWidget() {
    var host = createHost({ widget: "none" })
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "clock"
    tryVerify(function() { return host.loadedItem !== null })

    compare(loadedItemSpy.count, 1)
    compare(host.loadedItem.objectName, "clockWidget")
    compare(host.visible, true)
  }

  function test_switchingNoneToArcClockCreatesOneWidget() {
    var host = createHost({ widget: "none" })
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "arc-clock"
    tryVerify(function() {
      return host.loadedItem !== null
        && host.loadedItem.objectName === "arcClockWidget"
    })

    compare(loadedItemSpy.count, 1)
    compare(host.visible, true)
  }

  function test_switchingNoneToAnimatedLockCreatesOneWidget() {
    var host = createHost({ widget: "none" })
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "animated-lock"
    tryVerify(function() {
      return host.loadedItem !== null
        && host.loadedItem.objectName === "animatedLockWidget"
    })

    compare(loadedItemSpy.count, 1)
    compare(host.visible, true)
  }

  function test_switchingAnimatedLockToNoneDestroysOneWidget() {
    var host = createHost({ widget: "animated-lock" })
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.widget = "none"
    tryCompare(host, "loadedItem", null)

    compare(loadedItemSpy.count, 1)
    compare(host.visible, false)
  }

  function test_clockWidgetReusesBlocksAndCompatibleGeometry() {
    var host = createHost({ widget: "clock" })
    var widget = host.loadedItem
    var clockBlock = findChild(widget, "clockBlock")
    var separator = findChild(widget, "clockSeparator")
    var dateBlock = findChild(widget, "dateBlock")

    verify(clockBlock !== null)
    verify(separator !== null)
    verify(dateBlock !== null)
    compare(clockBlock.fontSize, 128)
    compare(dateBlock.weekdaySize, 22)
    compare(dateBlock.dateSize, 16)
    compare(separator.width, 154)
    compare(separator.height, 1)
    compare(widget.implicitHeight,
      clockBlock.implicitHeight + separator.height
        + dateBlock.implicitHeight + 24)
    compare(host.implicitHeight, widget.implicitHeight)
  }

  function test_inputPulseSerialForwardsToArcClockWithoutReloading() {
    var host = createHost({ widget: "arc-clock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.inputPulseSerial = 5
    wait(0)

    compare(host.loadedItem, originalItem)
    compare(host.loadedItem.inputPulseSerial, 5)
    compare(loadedItemSpy.count, 0)
  }

  function test_inputPulseSerialForwardsToAnimatedLockWithoutReloading() {
    var host = createHost({ widget: "animated-lock" })
    var originalItem = host.loadedItem
    var loadedItemSpy = signalSpy.createObject(testSurface, {
      target: host,
      signalName: "loadedItemChanged"
    })
    verify(loadedItemSpy !== null)

    host.inputPulseSerial = 7
    wait(0)

    compare(host.loadedItem, originalItem)
    compare(host.loadedItem.inputPulseSerial, 7)
    compare(loadedItemSpy.count, 0)
  }

  function test_inputPulseSerialIsHarmlessForNoneAndClock() {
    var noneHost = createHost({ widget: "none" })
    noneHost.inputPulseSerial = 3
    wait(0)
    compare(noneHost.loadedItem, null)

    var clockHost = createHost({ widget: "clock" })
    var originalItem = clockHost.loadedItem
    clockHost.inputPulseSerial = 4
    wait(0)
    compare(clockHost.loadedItem, originalItem)
    verify(!("inputPulseSerial" in clockHost.loadedItem))
  }

  Component {
    id: signalSpy

    SignalSpy {}
  }
}
