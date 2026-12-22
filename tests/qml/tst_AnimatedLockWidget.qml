import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "AnimatedLockWidget"
  when: windowShown
  width: 720
  height: 520

  Window {
    id: testWindow
    width: testCase.width
    height: testCase.height
    color: "transparent"
    visible: true

    Item {
      id: testSurface
      anchors.fill: parent
    }
  }

  Component {
    id: animatedLockComponent

    Components.AnimatedLockWidget {
      width: 640
      clockSize: 128
    }
  }

  Component {
    id: signalSpy
    SignalSpy {}
  }

  function createWidget(properties) {
    var widget = createTemporaryObject(
      animatedLockComponent, testSurface, properties || {})
    verify(widget !== null)
    wait(0)
    return widget
  }

  function test_loadsClosedWithResponsiveImplicitGeometry() {
    var widget = createWidget()

    compare(widget.objectName, "animatedLockWidget")
    compare(widget.visualState, "waiting")
    compare(widget.failureSerial, 0)
    compare(widget.open, false)
    verify(widget.implicitWidth > 0)
    verify(widget.implicitHeight > 0)
    verify(widget.contentSide > 0)
  }

  function test_internalSquareIsCenteredAndBounded() {
    var widget = createWidget()
    var square = findChild(widget, "animatedLockSquare")

    verify(square !== null)
    compare(square.width, square.height)
    compare(square.x, (widget.width - square.width) / 2)
    verify(square.x >= 0)
    verify(square.x + square.width <= widget.width)
    compare(widget.implicitHeight, square.height)
  }

  function test_narrowAndDegenerateWidthsKeepNonNegativeGeometry() {
    var widget = createWidget({ width: 148 })
    var square = findChild(widget, "animatedLockSquare")
    var body = findChild(widget, "lockBody")
    var shackle = findChild(widget, "lockShackle")

    compare(square.width, 148)
    compare(square.width, square.height)
    verify(body.width > 0 && body.height > 0)
    verify(shackle.width > 0 && shackle.height > 0)

    widget.width = 0
    wait(0)
    compare(widget.contentSide, 0)
    compare(square.width, 0)
    verify(body.width >= 0 && body.height >= 0)
    verify(shackle.width >= 0 && shackle.height >= 0)

    widget.width = 640
    wait(0)
    compare(widget.contentSide, widget.intendedSide)
    verify(body.width > 0 && shackle.width > 0)
  }

  // Every descendant, including Shape/ShapePath/path elements that are not
  // visual children, so an exterior ring cannot hide in a non-Item list.
  function collectDescendants(object, out) {
    out = out || []
    if (!object) return out
    out.push(object)
    let lists = ["data", "pathElements"]
    for (let l = 0; l < lists.length; l += 1) {
      let list = object[lists[l]]
      if (!list) continue
      for (let i = 0; i < list.length; i += 1)
        if (list[i] && out.indexOf(list[i]) < 0) collectDescendants(list[i], out)
    }
    return out
  }

  function test_lockPrimitivesAreVisibleWithoutExteriorArc() {
    let widget = createWidget()
    let body = findChild(widget, "lockBody")
    let shackle = findChild(widget, "lockShackle")
    let keyhole = findChild(widget, "lockKeyhole")

    verify(body !== null && body.visible && body.opacity > 0)
    verify(shackle !== null && shackle.visible && shackle.opacity > 0)
    verify(keyhole !== null && keyhole.visible && keyhole.opacity > 0)
    compare(findChild(widget, "lockAccentArc"), null)
    compare(findChild(widget, "lockAccentShape"), null)
    compare(findChild(widget, "lockAccentPath"), null)
    // Only the shackle's own bend may be an arc; nothing circles the lock.
    let all = collectDescendants(widget)
    let arcs = 0
    for (let i = 0; i < all.length; i += 1) {
      let o = all[i]
      if (o && ("radiusX" in o) && ("sweepAngle" in o)) {
        arcs += 1
        verify(o.radiusX <= widget.shackleRadius + 0.01,
          "No arc larger than the shackle bend may exist")
      }
    }
    verify(arcs > 0)
  }

  // Some platforms (QPA minimal) return an empty grab. A pixel oracle cannot
  // run there; skip explicitly instead of reading out-of-range pixels.
  function grabOrSkip(item) {
    let image = grabImage(item)
    if (image.width === 0 || image.height === 0)
      skip("This platform returns empty item grabs; pixel oracle needs offscreen")
    return image
  }

  function test_renderedWaitingLockHasNoExteriorRing() {
    let widget = createWidget()
    waitForRendering(widget)
    let image = grabOrSkip(widget)
    let square = findChild(widget, "animatedLockSquare")
    let cx = square.x + square.width / 2
    let cy = widget.lockTop + widget.drawSide * 0.50
    let r = widget.drawSide * 0.46
    // Sample the whole circle the former accent occupied, avoiding the body.
    for (let deg = 0; deg < 360; deg += 6) {
      let a = deg * Math.PI / 180
      let x = Math.round(cx + r * Math.cos(a))
      let y = Math.round(cy + r * Math.sin(a))
      let body = findChild(widget, "lockBody")
      let shackle = findChild(widget, "lockShackle")
      let inBody = x >= square.x + body.x - 2 && x <= square.x + body.x + body.width + 2
        && y >= body.y - 2 && y <= body.y + body.height + 2
      let inShackle = x >= square.x + shackle.x - 2
        && x <= square.x + shackle.x + shackle.width + 2
        && y >= shackle.y - 2 && y <= shackle.y + shackle.height + 2
      if (inBody || inShackle) continue
      compare(image.alpha(x, y), 0, "exterior ring pixel at " + deg + " deg")
    }
  }

  function lockPartColors(widget) {
    return {
      shackle: findChild(widget, "lockShacklePath").strokeColor,
      body: findChild(widget, "lockBody").border.color,
      circle: findChild(widget, "lockKeyholeCircle").color,
      slot: findChild(widget, "lockKeyholeSlot").color
    }
  }

  function test_stateColorReachesBodyShackleAndKeyhole_data() {
    return [
      { tag: "waiting", state: "waiting", key: "neutralLockColor" },
      { tag: "typing", state: "typing", key: "neutralLockColor" },
      { tag: "authenticating", state: "authenticating", key: "activeLockColor" },
      { tag: "failure", state: "failure", key: "failureLockColor" },
      { tag: "success", state: "success", key: "successLockColor" }
    ]
  }

  function test_stateColorReachesBodyShackleAndKeyhole(data) {
    let widget = createWidget({ visualState: data.state })
    let expected = widget[data.key]
    let parts = lockPartColors(widget)
    compare(parts.shackle, expected)
    compare(parts.body, expected)
    compare(parts.circle, expected)
    compare(parts.slot, expected)
    widget.visualState = "waiting"
    parts = lockPartColors(widget)
    compare(parts.shackle, widget.neutralLockColor)
    compare(parts.body, widget.neutralLockColor)
    compare(parts.circle, widget.neutralLockColor)
    compare(parts.slot, widget.neutralLockColor)
  }

  function test_renderedResultColorIsOnTheLockItself_data() {
    return [
      { tag: "failure", state: "failure", channel: "r" },
      { tag: "success", state: "success", channel: "g" }
    ]
  }

  function test_renderedResultColorIsOnTheLockItself(data) {
    let widget = createWidget({ visualState: data.state })
    wait(400)
    waitForRendering(widget)
    let image = grabOrSkip(widget)
    let square = findChild(widget, "animatedLockSquare")
    let body = findChild(widget, "lockBody")
    // Middle of the body's left border, well inside the stroke.
    let x = Math.round(square.x + body.x + body.border.width / 2)
    let y = Math.round(body.y + body.height / 2)
    let px = image.pixel(x, y)
    verify(px.a > 0.5, "body border must be painted")
    if (data.channel === "r")
      verify(px.r > px.g + 0.25 && px.r > px.b + 0.25, "failure body must be red")
    else
      verify(px.g > px.r + 0.2 && px.g > px.b + 0.1, "success body must be green")
  }

  function test_openChangesOnlyLocalVisualGeometryWithoutRecreation() {
    var widget = createWidget()
    var originalWidget = widget
    var shackle = findChild(widget, "lockShackle")
    var closedY = shackle.y
    var closedRotation = shackle.rotation

    compare(closedRotation, 0)
    widget.open = true
    tryVerify(function() {
      return shackle.rotation < -20 && shackle.y < closedY
    })

    compare(widget, originalWidget)
    compare(widget.open, true)

    widget.open = false
    tryVerify(function() {
      return Math.abs(shackle.rotation - closedRotation) < 0.01
        && Math.abs(shackle.y - closedY) < 0.01
    })
    compare(widget, originalWidget)
  }

  function test_publicApiHasNoAuthenticationOrUnlockGate() {
    var widget = createWidget()

    verify("open" in widget)
    verify("visualState" in widget)
    verify("failureSerial" in widget)
    verify(!("passwordText" in widget))
    verify(!("passwordLength" in widget))
    verify(!("authenticatingPassword" in widget))
    verify(!("finishUnlock" in widget))
    verify(!("unlockReady" in widget))
    verify(!("animationFinished" in widget))
  }

  function test_visualStatesControlOnlyPresentation() {
    let widget = createWidget()
    let states = ["typing", "authenticating", "failure", "success", "waiting"]
    for (let i = 0; i < states.length; i += 1) {
      widget.visualState = states[i]
      // `open` is driven by the host, never by the widget's own state.
      compare(widget.open, false)
    }
  }

  function test_authenticatingTurnsKeyholeWithShackleClosed() {
    let widget = createWidget()
    let shackle = findChild(widget, "lockShackle")
    let keyhole = findChild(widget, "lockKeyhole")
    let closedY = shackle.y
    compare(widget.keyholeAngle, 0)

    widget.visualState = "authenticating"
    tryVerify(function() { return Math.abs(widget.keyholeAngle) > 20 })
    // The rotation is applied to the rendered keyhole, not just a flag.
    compare(keyhole.transform[0].angle, widget.keyholeAngle)
    compare(widget.open, false)
    compare(shackle.rotation, 0)
    compare(shackle.y, closedY)
    compare(widget.pulseLevel, 0)
    compare(widget.pulseZone, -1)

    widget.visualState = "failure"
    compare(widget.keyholeAngle, 0)
    wait(200)
    compare(widget.keyholeAngle, 0)
  }

  function test_authenticatingIsVisibleImmediatelyAndInterruptible() {
    let widget = createWidget()
    let start = Date.now()
    widget.visualState = "authenticating"
    // The first rendered frames already show colour and a turning keyhole.
    compare(lockPartColors(widget).body, widget.activeLockColor)
    tryVerify(function() { return Math.abs(widget.keyholeAngle) > 20 }, 500)
    verify(Date.now() - start < 110, "keyhole turn must be perceptible before 110 ms")

    // A PAM outcome earlier than the entry motion cancels it at once.
    let fresh = createWidget({ visualState: "authenticating" })
    wait(30)
    fresh.visualState = "success"
    compare(fresh.keyholeAngle, 0)
    compare(lockPartColors(fresh).body, fresh.successLockColor)
    wait(200)
    compare(fresh.keyholeAngle, 0)
  }

  function test_failureSerialReplaysShakeWithoutMovingLayout() {
    var widget = createWidget()
    var square = findChild(widget, "animatedLockSquare")
    var initialX = square.x
    var shakeSpy = signalSpy.createObject(testSurface, {
      target: widget,
      signalName: "shakeOffsetChanged"
    })
    verify(shakeSpy !== null)

    widget.visualState = "failure"
    tryVerify(function() { return shakeSpy.count > 0 })
    tryCompare(widget, "shakeOffset", 0)
    compare(square.x, initialX)

    shakeSpy.clear()
    widget.failureSerial += 1
    tryVerify(function() { return shakeSpy.count > 0 })
    tryCompare(widget, "shakeOffset", 0)
    compare(square.x, initialX)
  }

  function test_newLockSerialResetDoesNotReplayFailureShake() {
    var widget = createWidget()
    var shakeSpy = signalSpy.createObject(testSurface, {
      target: widget,
      signalName: "shakeOffsetChanged"
    })
    verify(shakeSpy !== null)

    widget.failureSerial = 1
    widget.visualState = "failure"
    tryVerify(function() { return shakeSpy.count > 0 })
    tryCompare(widget, "shakeOffset", 0)

    widget.visualState = "waiting"
    shakeSpy.clear()
    widget.failureSerial = 0
    wait(280)
    compare(shakeSpy.count, 0)
    compare(widget.shakeOffset, 0)
  }

  function test_renderedNarrowWidgetKeepsPixelsOffEveryEdge() {
    var widget = createWidget({ width: 148 })

    waitForRendering(widget)
    var image = grabImage(widget)
    for (var x = 0; x < image.width; x += 1) {
      compare(image.alpha(x, 0), 0)
      compare(image.alpha(x, image.height - 1), 0)
    }
    for (var y = 0; y < image.height; y += 1) {
      compare(image.alpha(0, y), 0)
      compare(image.alpha(image.width - 1, y), 0)
    }
  }

  function test_genericLockPrimitivesHaveBalancedPlacement() {
    let widget = createWidget()
    let body = findChild(widget, "lockBody")
    let square = findChild(widget, "animatedLockSquare")
    let shackle = findChild(widget, "lockShackle")
    let keyhole = findChild(widget, "lockKeyhole")
    let circle = findChild(widget, "lockKeyholeCircle")

    // Design invariants use rendered placement, not production ratio constants.
    compare(body.color.a, 0)
    compare(body.border.color, widget.neutralLockColor)
    verify(body.border.width > 0)
    compare(body.x + body.width / 2, square.width / 2)
    verify(body.x > 0 && body.x + body.width < square.width)
    verify(body.y > 0 && body.y + body.height < square.height)
    verify(body.radius > 0 && body.radius < Math.min(body.width, body.height) / 2)
    verify(shackle.y < body.y)
    compare(shackle.x + shackle.width / 2, square.width / 2)
    compare(circle.radius, circle.width / 2)
    verify(circle.width > 0)
    compare(keyhole.x + keyhole.width / 2, body.x + body.width / 2)
    // The keyhole, at any turn angle, stays inside the body's inner area.
    let angles = [0, 45, 90, 180, 270]
    for (let a = 0; a < angles.length; a += 1) {
      widget.keyholeAngle = angles[a]
      let corners = [[0, 0], [keyhole.width, 0], [0, keyhole.height],
        [keyhole.width, keyhole.height]]
      for (let i = 0; i < corners.length; i += 1) {
        let pt = keyhole.mapToItem(body, corners[i][0], corners[i][1])
        verify(pt.x > body.border.width && pt.x < body.width - body.border.width)
        verify(pt.y > body.border.width && pt.y < body.height - body.border.width)
      }
    }
    widget.keyholeAngle = 0
  }

  function test_statesKeepGeometryAndOpenMovementWithinBounds_data() {
    var rows = []
    var widths = [0, 148, 640]
    var states = ["waiting", "typing", "authenticating", "failure", "success"]
    for (var w = 0; w < widths.length; w += 1)
      for (var s = 0; s < states.length; s += 1)
        rows.push({ tag: widths[w] + "-" + states[s],
          width: widths[w], state: states[s] })
    return rows
  }

  function test_statesKeepGeometryAndOpenMovementWithinBounds(data) {
    var widget = createWidget({ width: data.width,
      visualState: data.state, open: data.state === "success" })
    var square = findChild(widget, "animatedLockSquare")
    var body = findChild(widget, "lockBody")
    var shackle = findChild(widget, "lockShackle")
    wait(300)
    verify(body.width >= 0 && body.height >= 0)
    verify(shackle.width >= 0 && shackle.height >= 0)
    var corners = [[0, 0], [shackle.width, 0],
      [0, shackle.height], [shackle.width, shackle.height]]
    for (var i = 0; i < corners.length; i += 1) {
      var point = shackle.mapToItem(square, corners[i][0], corners[i][1])
      verify(point.x >= -0.01 && point.x <= square.width + 0.01)
      verify(point.y >= -0.01 && point.y <= square.height + 0.01)
    }
    if (data.width === 0) return
    var image = grabImage(widget)
    for (var x = 0; x < image.width; x += 1) {
      compare(image.alpha(x, 0), 0)
      compare(image.alpha(x, image.height - 1), 0)
    }
    for (var y = 0; y < image.height; y += 1) {
      compare(image.alpha(0, y), 0)
      compare(image.alpha(image.width - 1, y), 0)
    }
  }

  function flashOpacities(widget) {
    return [
      findChild(widget, "lockKeyholeFlash").opacity,
      findChild(widget, "lockShackleLeftFlash").opacity,
      findChild(widget, "lockShackleRightFlash").opacity
    ]
  }

  function test_typingPulseFlashesExactlyOneZone() {
    let widget = createWidget({ visualState: "typing" })
    let body = findChild(widget, "lockBody")
    let bodyWidthBefore = body.width
    compare(flashOpacities(widget), [0, 0, 0])

    widget.inputPulseSerial = 1
    verify(widget.pulseZone >= 0 && widget.pulseZone <= 2)
    tryVerify(function() { return widget.pulseLevel > 0.5 })
    let lit = flashOpacities(widget)
    let count = 0
    for (let i = 0; i < 3; i += 1) {
      if (lit[i] > 0) {
        count += 1
        compare(i, widget.pulseZone)
      }
    }
    compare(count, 1)
    // Non-flashing parts keep the theme-neutral colour while typing.
    compare(lockPartColors(widget).body, widget.neutralLockColor)

    tryCompare(widget, "pulseZone", -1, 1000)
    compare(widget.pulseLevel, 0)
    compare(flashOpacities(widget), [0, 0, 0])
    compare(body.width, bodyWidthBefore)
    compare(widget.visualState, "typing")
    verify(widget.typingPulseDuration >= 250 && widget.typingPulseDuration <= 450)
  }

  function zoneSequence(widget, serials) {
    let zones = []
    for (let i = 0; i < serials.length; i += 1) {
      widget.inputPulseSerial = serials[i]
      zones.push(widget.pulseZone)
    }
    return zones
  }

  function test_zoneSelectionIgnoresSerialMagnitudeAndAvoidsFixedPattern() {
    let a = createWidget({ visualState: "typing" })
    let b = createWidget({ visualState: "typing" })
    let small = [], wild = []
    for (let i = 1; i <= 30; i += 1) {
      small.push(i)
      wild.push((i % 2 ? 1 : -1) * (i * 7919 + 13))
    }
    let za = zoneSequence(a, small)
    let zb = zoneSequence(b, wild)
    compare(za, zb, "zone choice must depend only on event edges")
    let seen = [false, false, false]
    for (let j = 0; j < za.length; j += 1) {
      verify(za[j] >= 0 && za[j] <= 2)
      seen[za[j]] = true
      if (j > 0) verify(za[j] !== za[j - 1], "no consecutive repetition")
    }
    verify(seen[0] && seen[1] && seen[2])
    let periodic = true
    for (let k = 3; k < za.length; k += 1)
      if (za[k] !== za[k - 3]) periodic = false
    verify(!periodic, "selection must not be a fixed three-step alternation")
  }

  function restSnapshot(widget) {
    let keyhole = findChild(widget, "lockKeyhole")
    return [widget.pulseLevel, widget.pulseZone, widget.keyholeAngle,
      widget.shakeOffset, keyhole.scale, flashOpacities(widget).join(","),
      String(lockPartColors(widget).circle), String(lockPartColors(widget).body),
      findChild(widget, "lockBody").width, findChild(widget, "lockShackle").y,
      widget.children.length, findChild(widget, "animatedLockSquare").children.length]
  }

  function test_restIsIdenticalAfterOneEightAnd120Events_data() {
    return [{ tag: "1", n: 1 }, { tag: "8", n: 8 }, { tag: "120", n: 120 }]
  }

  function test_restIsIdenticalAfterOneEightAnd120Events(data) {
    let reference = createWidget({ visualState: "typing" })
    reference.inputPulseSerial = 1
    tryCompare(reference, "pulseZone", -1, 1000)
    let expected = restSnapshot(reference)

    let widget = createWidget({ visualState: "typing" })
    for (let i = 1; i <= data.n; i += 1) widget.inputPulseSerial = i
    tryCompare(widget, "pulseZone", -1, 1000)
    compare(restSnapshot(widget), expected)
  }

  function test_pulseCancelsOnStateChangeHideAndDestroy_data() {
    return [{ tag: "authenticating" }, { tag: "waiting" }, { tag: "failure" },
      { tag: "success" }, { tag: "hidden" }]
  }

  function test_pulseCancelsOnStateChangeHideAndDestroy(data) {
    let widget = createWidget({ visualState: "typing" })
    widget.inputPulseSerial = 1
    tryVerify(function() { return widget.pulseLevel > 0 })
    if (data.tag === "hidden") widget.visible = false
    else widget.visualState = data.tag
    compare(widget.pulseLevel, 0)
    compare(widget.pulseZone, -1)
    compare(flashOpacities(widget), [0, 0, 0])
    let levelSpy = signalSpy.createObject(testSurface,
      { target: widget, signalName: "pulseLevelChanged" })
    wait(widget.typingPulseDuration + 100)
    compare(levelSpy.count, 0, "no residual pulse callback")

    // Destroying mid-pulse and mid-turn leaves nothing running.
    let doomed = createWidget({ visualState: "typing" })
    doomed.inputPulseSerial = 7
    doomed.visualState = "authenticating"
    doomed.destroy()
    wait(200)
  }

  function test_pulsesIgnoredOutsideTyping() {
    let widget = createWidget({ visualState: "authenticating" })
    widget.inputPulseSerial = 3
    compare(widget.pulseZone, -1)
    compare(widget.pulseLevel, 0)
    widget.visualState = "failure"
    widget.inputPulseSerial = 4
    compare(widget.pulseZone, -1)
  }

  function test_successOpensVisuallyWithoutUnlockSideEffects() {
    let widget = createWidget()
    let shackle = findChild(widget, "lockShackle")
    let body = findChild(widget, "lockBody")

    widget.visualState = "success"
    widget.open = true
    compare(lockPartColors(widget).shackle, widget.successLockColor)
    compare(lockPartColors(widget).body, widget.successLockColor)
    compare(lockPartColors(widget).circle, widget.successLockColor)
    tryVerify(function() { return shackle.rotation < -20 })
    tryVerify(function() {
      // Both legs leave the body: the pivot leg is lifted clear of the
      // body's top border, not merely rotated in place.
      let left = shackle.mapToItem(body.parent,
        shackle.width / 2 - widget.shackleRadius, shackle.height)
      let right = shackle.mapToItem(body.parent,
        shackle.width / 2 + widget.shackleRadius, shackle.height)
      return left.y < body.y - 0.5 && right.y < body.y - 0.5
    })
    // The body itself never moves to simulate opening.
    compare(body.y, widget.bodyTop)

    // The open transition is purely visual: no completion callback, no unlock
    // signal, and no state that claims authentication completed.
    verify(!("finishUnlock" in widget))
    verify(!("unlockReady" in widget))
    verify(!("animationFinished" in widget))
    verify(!("unlockCompleted" in widget))
    compare(widget.open, true)
  }

  function test_failureShakesWithFullRedLock() {
    let widget = createWidget()
    let maxOffset = 0
    let spy = signalSpy.createObject(testSurface,
      { target: widget, signalName: "shakeOffsetChanged" })
    widget.visualState = "failure"
    let parts = lockPartColors(widget)
    compare(parts.shackle, widget.failureLockColor)
    compare(parts.body, widget.failureLockColor)
    compare(parts.circle, widget.failureLockColor)
    compare(parts.slot, widget.failureLockColor)
    tryVerify(function() {
      maxOffset = Math.max(maxOffset, Math.abs(widget.shakeOffset))
      return maxOffset >= 5
    })
    tryCompare(widget, "shakeOffset", 0)
    // The error colour stays stable after the shake ends.
    wait(200)
    compare(lockPartColors(widget).body, widget.failureLockColor)
    verify(spy.count > 0)
  }

  function test_inputPulseApiHasNoPasswordOrLengthPayload() {
    var widget = createWidget()

    verify("inputPulseSerial" in widget)
    verify(!("passwordText" in widget))
    verify(!("passwordLength" in widget))
    verify(!("inputPulseText" in widget))
    verify(!("inputPulseLength" in widget))
  }
}
