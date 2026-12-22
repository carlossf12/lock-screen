import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Components

TestCase {
  id: testCase
  name: "ArcClockWidget"
  when: windowShown
  width: 720
  height: 620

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
    id: arcComponent

    Components.ArcClockWidget {
      width: 640
      displayDate: new Date(2026, 8, 18, 14, 7)
      clockSize: 128
      weekdaySize: 22
      dateSize: 16
      contentSpacing: 12
    }
  }

  Component {
    id: signalSpy
    SignalSpy {}
  }

  function createArc(properties) {
    var arc = createTemporaryObject(arcComponent, testSurface, properties || {})
    verify(arc !== null)
    wait(0)
    return arc
  }

  function maxAlphaNear(image, x, y, radius) {
    var maximum = 0
    for (var px = Math.floor(x - radius); px <= Math.ceil(x + radius); px += 1) {
      for (var py = Math.floor(y - radius); py <= Math.ceil(y + radius); py += 1) {
        maximum = Math.max(maximum, image.alpha(px, py))
      }
    }
    return maximum
  }

  function test_componentLoadsWithResponsiveImplicitGeometry() {
    var arc = createArc()

    compare(arc.objectName, "arcClockWidget")
    compare(arc.visualState, "waiting")
    compare(arc.failureSerial, 0)
    verify(arc.implicitWidth > 0)
    verify(arc.implicitHeight > 0)
    verify(arc.contentSide > 0)
  }

  function test_internalSquareIsCenteredAndBounded() {
    var arc = createArc()
    var square = findChild(arc, "arcSquare")

    verify(square !== null)
    compare(square.width, square.height)
    compare(square.x, (arc.width - square.width) / 2)
    verify(square.x >= 0)
    verify(square.x + square.width <= arc.width)
    compare(arc.implicitHeight, square.height)
  }

  function test_resizeKeepsSquareCenteredInsideHost() {
    var arc = createArc()
    var square = findChild(arc, "arcSquare")
    var originalSide = square.width

    arc.width = 300
    wait(0)

    verify(square.width < originalSide)
    compare(square.width, square.height)
    compare(square.x, (arc.width - square.width) / 2)
    verify(square.x >= 0)
    verify(square.x + square.width <= arc.width)
    verify(arc.contentScale < 1)
    verify(centerContentFits(square))
  }

  function test_degenerateWidthStaysSafeAndRecovers() {
    var arc = createArc({ width: 0 })
    var square = findChild(arc, "arcSquare")
    var track = findChild(arc, "trackArc")

    compare(arc.contentSide, 0)
    compare(arc.contentScale, 0)
    compare(arc.ringRadius, 0)
    compare(square.width, 0)
    compare(square.height, 0)
    compare(track.radiusX, 0)
    compare(track.radiusY, 0)

    arc.width = 4
    wait(0)
    compare(arc.contentSide, 4)
    verify(arc.contentScale > 0 && arc.contentScale <= 1)
    compare(arc.ringRadius, 0)
    verify(square.width >= 0 && square.height >= 0)

    arc.width = 640
    wait(0)
    compare(arc.contentSide, arc.intendedSide)
    compare(arc.contentScale, 1)
    verify(arc.ringRadius > 0)
    compare(square.width, square.height)
  }

  function centerContentFits(square) {
    var clockBlock = findChild(square, "arcClockBlock")
    var dateBlock = findChild(square, "arcDateBlock")
    verify(clockBlock !== null)
    verify(dateBlock !== null)
    var content = clockBlock.parent
    return content.height * content.scale <= square.height
      && content.width * content.scale <= square.width
  }

  function test_trackAndAccentUseBoundedAngleArcs() {
    var arc = createArc()
    var track = findChild(arc, "trackArc")
    var accent = findChild(arc, "accentArc")

    verify(track !== null)
    verify(accent !== null)
    compare(track.centerX, arc.contentSide / 2)
    compare(track.centerY, arc.contentSide / 2)
    compare(track.radiusX, track.radiusY)
    compare(accent.radiusX, track.radiusX)
    compare(accent.radiusY, track.radiusY)
    verify(track.radiusX + arc.strokeWidth / 2
      <= arc.contentSide / 2 - arc.edgeSafetyInset)
    compare(track.startAngle, -90)
    compare(accent.startAngle, -90)
    compare(track.sweepAngle, 360)
    compare(accent.sweepAngle, 360)
    compare(accent.sweepAngle, track.sweepAngle)
  }

  function test_reusesClockAndDateBlocksInsideRing() {
    var arc = createArc()
    var clockBlock = findChild(arc, "arcClockBlock")
    var dateBlock = findChild(arc, "arcDateBlock")

    verify(clockBlock !== null)
    verify(dateBlock !== null)
    compare(clockBlock.displayDate.getTime(), arc.displayDate.getTime())
    compare(clockBlock.fontSize, 128)
    compare(dateBlock.displayDate.getTime(), arc.displayDate.getTime())
    compare(dateBlock.weekdaySize, 22)
    compare(dateBlock.dateSize, 16)
  }

  function test_hasNoAuthenticationOrPasswordInterface() {
    var arc = createArc()

    verify("visualState" in arc)
    verify("failureSerial" in arc)
    verify(!("passwordText" in arc))
    verify(!("authenticatingPassword" in arc))
  }

  function test_visualStatePaletteKeepsReadableContent() {
    var arc = createArc()
    var accent = findChild(arc, "accentPath")
    var clockBlock = findChild(arc, "arcClockBlock")

    compare(accent.strokeColor, arc.neutralAccentColor)
    arc.visualState = "failure"
    compare(accent.strokeColor, arc.failureAccentColor)
    compare(clockBlock.visible, true)
    arc.visualState = "success"
    compare(accent.strokeColor, arc.successAccentColor)
    compare(clockBlock.visible, true)
  }

  function test_fullRingStates_data() {
    return [{ tag: "waiting", state: "waiting", red: 0.43, green: 0.66, blue: 0.90 },
      { tag: "failure", state: "failure", red: 1, green: 0.36, blue: 0.32 },
      { tag: "success", state: "success", red: 0.43, green: 0.85, blue: 0.55 }]
  }

  function test_fullRingStates(data) {
    var arc = createArc({ visualState: data.state })
    var accent = findChild(arc, "accentArc")
    var color = findChild(arc, "accentPath").strokeColor
    compare(accent.sweepAngle, 360, "Rest/result accent must cover the entire circle")
    fuzzyCompare(color.r, data.red, 0.005)
    fuzzyCompare(color.g, data.green, 0.005)
    fuzzyCompare(color.b, data.blue, 0.005)
    verify(color.a > 0.9)
    compare(findChild(arc, "arcShape").rotation, 0)
    compare(findChild(arc, "typingPulseShape").visible, false)
  }

  function test_authenticatingRotatesStaticArcGeometry() {
    var arc = createArc({ visualState: "authenticating" })
    var shape = findChild(arc, "arcShape")
    var accent = findChild(arc, "accentArc")
    var initialRotation = shape.rotation

    tryVerify(function() {
      return Math.abs(shape.rotation - initialRotation) > 1
    })
    compare(accent.sweepAngle, 278)
    arc.visualState = "waiting"
    tryCompare(shape, "rotation", 0)
    compare(accent.sweepAngle, 360)
  }

  function test_renderedArcHasClockwiseTopOriginAndClearEdges() {
    // The top-origin/gap oracle belongs to the verification arc, not the
    // complete waiting/result ring. Sample relative to its current rotation.
    var arc = createArc({ visualState: "authenticating" })
    var square = findChild(arc, "arcSquare")
    var track = findChild(arc, "trackArc")

    waitForRendering(arc)
    var rotation = findChild(arc, "arcShape").rotation
    var image = grabImage(arc)
    var centerX = square.x + track.centerX
    var centerY = square.y + track.centerY
    var radius = track.radiusX
    var accentAngle = rotation * Math.PI / 180
    var accentAlpha = maxAlphaNear(image,
      centerX + radius * Math.cos(accentAngle),
      centerY + radius * Math.sin(accentAngle), 3)
    var gapAngle = (225 + rotation) * Math.PI / 180
    var gapAlpha = maxAlphaNear(
      image,
      centerX + radius * Math.cos(gapAngle),
      centerY + radius * Math.sin(gapAngle),
      3
    )

    verify(accentAlpha > 180)
    verify(gapAlpha > 20)
    verify(gapAlpha < accentAlpha)
    compare(image.alpha(Math.floor(square.x), 0), 0)
    compare(image.alpha(Math.floor(square.x + square.width - 1), 0), 0)
  }

  function test_renderedNarrowHostKeepsPixelsOffEveryEdge() {
    var arc = createArc({ width: 300 })

    waitForRendering(arc)
    var image = grabImage(arc)
    for (var x = 0; x < image.width; x += 1) {
      compare(image.alpha(x, 0), 0)
      compare(image.alpha(x, image.height - 1), 0)
    }
    for (var y = 0; y < image.height; y += 1) {
      compare(image.alpha(0, y), 0)
      compare(image.alpha(image.width - 1, y), 0)
    }
  }

  function test_inputPulseDrivesOnlyTransientTransformAndReturnsToRest() {
    var arc = createArc({ visualState: "typing" })
    var accent = findChild(arc, "accentArc")
    var track = findChild(arc, "trackArc")
    var sweepBefore = accent.sweepAngle
    var radiusBefore = track.radiusX

    arc.inputPulseSerial = 1
    tryVerify(function() { return arc.pulseAngle !== 0 })
    tryCompare(arc, "pulseAngle", 0)

    // The sweep and radius geometry must never change; only the transform does.
    compare(accent.sweepAngle, sweepBefore)
    compare(accent.sweepAngle, 360)
    compare(track.radiusX, radiusBefore)
  }

  function test_typingUsesLargerSeparateFragmentAndHidesFullAccent() {
    var arc = createArc({ visualState: "typing" })
    var large = findChild(arc, "accentArc")
    var accent = findChild(arc, "accentPath")
    var pulse = findChild(arc, "typingPulseArc")
    var pulseShape = findChild(arc, "typingPulseShape")
    verify(pulse !== null, "Typing needs its own arc, not the state accent")
    verify(pulseShape !== null)
    verify(pulse.sweepAngle >= 60 && pulse.sweepAngle <= 120,
      "Fragment must be medium-large, but no more than one third of the circle")
    verify(pulse !== large)
    compare(findChild(pulseShape, "typingPulseArc"), pulse)
    compare(findChild(findChild(arc, "arcShape"), "typingPulseArc"), null)
    compare(pulse.radiusX, arc.ringRadius)
    compare(pulse.radiusY, arc.ringRadius)
    compare(accent.strokeColor.a, 0)
    compare(pulseShape.visible, false)

    arc.inputPulseSerial = 1
    tryVerify(function() { return pulseShape.visible && pulseShape.opacity > 0 })
    compare(accent.strokeColor.a, 0)
    compare(findChild(arc, "arcShape").rotation, 0)
    tryCompare(pulseShape, "opacity", 0)
    compare(pulseShape.visible, false)
    compare(arc.pulseAngle, 0)
  }

  function test_rapidReplayResetsMotionAndChangesFragmentOrigin() {
    var arc = createArc({ visualState: "typing" })
    var pulseShape = findChild(arc, "typingPulseShape")
    verify(pulseShape !== null)
    arc.inputPulseSerial = 1
    tryVerify(function() { return arc.pulseAngle > 1 && pulseShape.opacity > 0 })
    var firstOrigin = pulseShape.transform[0].angle - arc.pulseAngle
    arc.inputPulseSerial = 2
    compare(arc.pulseAngle, 0)
    compare(pulseShape.opacity, 0)
    verify(pulseShape.transform[0].angle !== firstOrigin,
      "A new edge must choose a different origin, not retain the last fragment")
    tryVerify(function() { return arc.pulseAngle > 1 && pulseShape.opacity > 0 })
    tryCompare(pulseShape, "opacity", 0)
    compare(arc.pulseAngle, 0)
    compare(pulseShape.transform[0].angle, 0)
  }

  function test_fragmentPositionVariesWithoutReadingTokenMagnitude() {
    var regular = createArc({ visualState: "typing" })
    var sparse = createArc({ visualState: "typing" })
    var regularTransform = findChild(regular, "typingPulseShape").transform[0]
    var sparseTransform = findChild(sparse, "typingPulseShape").transform[0]
    var positions = {}
    var last = -1
    for (var i = 1; i <= 16; i += 1) {
      regular.inputPulseSerial = i
      sparse.inputPulseSerial = i * 7919
      var angle = regularTransform.angle
      verify(angle >= 0 && angle < 360)
      verify(angle !== last, "Consecutive pulse locations must differ")
      compare(sparseTransform.angle, angle,
        "Token values must not determine the chosen position")
      positions[angle] = true
      last = angle
    }
    verify(Object.keys(positions).length > 1)
    wait(320)
    compare(regularTransform.angle, 0)
    compare(sparseTransform.angle, 0)
  }

  function test_nonTypingStatesNeverUseInsertionFragment_data() {
    return [{ tag: "waiting", state: "waiting" },
      { tag: "authenticating", state: "authenticating" },
      { tag: "failure", state: "failure" },
      { tag: "success", state: "success" }]
  }

  function test_nonTypingStatesNeverUseInsertionFragment(data) {
    var arc = createArc({ visualState: "typing" })
    var pulseShape = findChild(arc, "typingPulseShape")
    verify(pulseShape !== null)
    arc.inputPulseSerial = 1
    tryVerify(function() { return pulseShape.opacity > 0 })
    arc.visualState = data.state
    compare(pulseShape.opacity, 0)
    compare(pulseShape.visible, false)
    compare(arc.pulseAngle, 0)
    compare(pulseShape.transform[0].angle, 0)
    arc.inputPulseSerial = 2
    wait(100)
    compare(pulseShape.opacity, 0)
    compare(arc.pulseAngle, 0)
    compare(pulseShape.transform[0].angle, 0)
    verify(findChild(arc, "accentPath").strokeColor.a > 0)
  }

  function test_hiddenWidgetDropsPendingFragment() {
    var arc = createArc({ visualState: "typing" })
    var pulseShape = findChild(arc, "typingPulseShape")
    verify(pulseShape !== null)
    arc.inputPulseSerial = 1
    tryVerify(function() { return pulseShape.opacity > 0 })
    arc.visible = false
    compare(pulseShape.opacity, 0)
    compare(arc.pulseAngle, 0)
    compare(pulseShape.transform[0].angle, 0)
    arc.inputPulseSerial = 2
    arc.visible = true
    wait(100)
    compare(pulseShape.opacity, 0)
    compare(pulseShape.visible, false)
    compare(pulseShape.transform[0].angle, 0)
  }

  function test_inputPulseReplaysWhileStateStaysTyping() {
    var arc = createArc({ visualState: "typing" })

    arc.inputPulseSerial = 1
    tryVerify(function() { return arc.pulseAngle !== 0 })
    tryCompare(arc, "pulseAngle", 0)
    compare(arc.visualState, "typing")

    arc.inputPulseSerial = 2
    tryVerify(function() { return arc.pulseAngle !== 0 })
    tryCompare(arc, "pulseAngle", 0)
    compare(arc.visualState, "typing")
  }

  function test_restGeometryIsIndependentOfInsertionCount_data() {
    return [{ tag: "1", count: 1 }, { tag: "8", count: 8 },
      { tag: "120", count: 120 }]
  }

  function test_restGeometryIsIndependentOfInsertionCount(data) {
    var fixedDate = new Date(2026, 9, 12, 10, 8)
    var shortRun = createArc({ visualState: "typing", displayDate: fixedDate })
    var longRun = createArc({ visualState: "typing", displayDate: fixedDate })

    shortRun.inputPulseSerial = 1
    for (var i = 1; i <= data.count; i += 1) longRun.inputPulseSerial = i

    wait(320)
    tryCompare(shortRun, "pulseAngle", 0)
    tryCompare(longRun, "pulseAngle", 0)

    var shortTrack = findChild(shortRun, "trackArc")
    var longTrack = findChild(longRun, "trackArc")
    var shortAccent = findChild(shortRun, "accentArc")
    var longAccent = findChild(longRun, "accentArc")
    var shortPulse = findChild(shortRun, "typingPulseArc")
    var longPulse = findChild(longRun, "typingPulseArc")

    compare(shortRun.contentSide, longRun.contentSide)
    compare(shortTrack.radiusX, longTrack.radiusX)
    compare(shortTrack.sweepAngle, longTrack.sweepAngle)
    compare(shortAccent.sweepAngle, longAccent.sweepAngle)
    compare(shortRun.ringRadius, longRun.ringRadius)
    compare(shortRun.pulseOpacity, 0)
    compare(longRun.pulseOpacity, 0)
    compare(shortPulse.sweepAngle, longPulse.sweepAngle)
    compare(shortPulse.startAngle, longPulse.startAngle)
    compare(shortPulse.radiusX, longPulse.radiusX)
    compare(findChild(longRun, "typingPulseShape").visible, false)
    compare(findChild(shortRun, "typingPulseShape").transform[0].angle, 0)
    compare(findChild(longRun, "typingPulseShape").transform[0].angle, 0)
    verify(grabImage(shortRun).equals(grabImage(longRun)),
      "Settled rendered presentation must be independent of insertion count")
  }

  function test_rapidInsertionRestartsCleanlyWithoutObjectGrowth() {
    var arc = createArc({ visualState: "typing" })
    var accent = findChild(arc, "accentArc")
    var childCountBefore = arc.children.length

    for (var i = 1; i <= 120; i += 1) arc.inputPulseSerial = i

    // No queue growth and no stuck animation: the ring always settles to rest.
    tryCompare(arc, "pulseAngle", 0)
    compare(arc.pulseOpacity, 0)
    compare(accent.sweepAngle, 360)
    compare(arc.children.length, childCountBefore)
  }

  function test_pulseStopsAndResetsWhenLeavingTyping() {
    var arc = createArc({ visualState: "typing" })

    arc.inputPulseSerial = 1
    tryVerify(function() { return arc.pulseAngle !== 0 })
    arc.visualState = "waiting"
    compare(arc.pulseAngle, 0)

    arc.visualState = "authenticating"
    arc.inputPulseSerial = 2
    wait(120)
    compare(arc.pulseAngle, 0)
  }

  function test_typingAfterFailureClearsRedAccent() {
    var arc = createArc()
    var accent = findChild(arc, "accentPath")

    arc.visualState = "failure"
    compare(accent.strokeColor, arc.failureAccentColor)
    arc.visualState = "typing"
    compare(accent.strokeColor.a, 0)
    compare(findChild(arc, "typingPulsePath").strokeColor, arc.activeAccentColor)
  }

  function test_hasNoUnlockOrPasswordGate() {
    var arc = createArc()

    verify("inputPulseSerial" in arc)
    verify("visualState" in arc)
    verify("failureSerial" in arc)
    verify(!("passwordText" in arc))
    verify(!("passwordLength" in arc))
    verify(!("authenticatingPassword" in arc))
    verify(!("finishUnlock" in arc))
    verify(!("unlockReady" in arc))
    verify(!("animationFinished" in arc))
  }

  // Waiting breath: bounded, full-ring, never infinite, never typing-like.
  function test_waitingBreathEndsInStaticFullRing() {
    let arc = createArc()
    let breath = findChild(arc, "waitingBreathShape")
    let breathArc = findChild(arc, "waitingBreathArc")
    let accent = findChild(arc, "accentArc")
    verify(breath !== null && breathArc !== null)
    compare(breathArc.sweepAngle, 360)
    tryVerify(function() { return arc.waitingBreathOpacity > 0.2 && breath.visible })
    compare(findChild(arc, "typingPulseShape").visible, false)
    compare(accent.sweepAngle, 360)
    compare(findChild(arc, "accentPath").strokeColor, arc.neutralAccentColor)
    verify(arc.waitingBreathActive)
    // Opacity touches 0 between cycles; completion is the animation stopping.
    tryCompare(arc, "waitingBreathActive", false, 4000)
    compare(arc.waitingBreathOpacity, 0)
    compare(breath.visible, false)
    let spy = signalSpy.createObject(testSurface,
      { target: arc, signalName: "waitingBreathOpacityChanged" })
    wait(1500)
    compare(spy.count, 0, "breath must not loop after its bounded cycles")
    compare(findChild(arc, "arcShape").rotation, 0)
    compare(accent.sweepAngle, 360)
  }

  function test_waitingBreathIsNotRestartedByRepaintOrResize() {
    let arc = createArc()
    tryCompare(arc, "waitingBreathActive", false, 4000)
    let spy = signalSpy.createObject(testSurface,
      { target: arc, signalName: "waitingBreathOpacityChanged" })
    arc.width = 500
    arc.displayDate = new Date(2026, 8, 18, 14, 8)
    arc.failureSerial += 1
    waitForRendering(arc)
    wait(300)
    compare(spy.count, 0)
  }

  function test_waitingBreathStopsWhenLeavingWaiting_data() {
    return [{ tag: "typing" }, { tag: "authenticating" }, { tag: "failure" },
      { tag: "success" }, { tag: "hidden" }]
  }

  function test_waitingBreathStopsWhenLeavingWaiting(data) {
    let arc = createArc()
    tryVerify(function() { return arc.waitingBreathOpacity > 0.1 })
    if (data.tag === "hidden") arc.visible = false
    else arc.visualState = data.tag
    compare(arc.waitingBreathOpacity, 0)
    compare(arc.waitingBreathActive, false)
    compare(findChild(arc, "waitingBreathShape").visible, false)
    let spy = signalSpy.createObject(testSurface,
      { target: arc, signalName: "waitingBreathOpacityChanged" })
    wait(400)
    compare(spy.count, 0)
  }

  function test_authenticatingEntryIsPerceptibleImmediately() {
    let arc = createArc()
    let shape = findChild(arc, "arcShape")
    let start = Date.now()
    arc.visualState = "authenticating"
    // Colour and partial geometry are already in place on the first frame.
    compare(findChild(arc, "accentArc").sweepAngle, 278)
    compare(findChild(arc, "accentPath").strokeColor, arc.activeAccentColor)
    tryVerify(function() { return shape.rotation > 30 }, 500)
    verify(Date.now() - start < 110, "entry motion must be perceptible before 110 ms")
  }

  function test_authenticatingEntryIsInterruptibleBefore120ms_data() {
    return [{ tag: "failure", state: "failure" }, { tag: "success", state: "success" },
      { tag: "typing", state: "typing" }]
  }

  function test_authenticatingEntryIsInterruptibleBefore120ms(data) {
    let arc = createArc({ visualState: "authenticating" })
    let shape = findChild(arc, "arcShape")
    wait(30)
    arc.visualState = data.state
    compare(shape.rotation, 0)
    compare(findChild(arc, "accentArc").sweepAngle, 360)
    wait(250)
    compare(shape.rotation, 0)
  }

}
