import Cocoa

final class Engine {
    static let shared = Engine()

    let edgeZone: Float = 0.12
    let sensitivity: Float = 1.6
    let rotationThreshold: Float = 0.55 // ~32 degrees two-finger twist
    let wheelHoldDuration: Double = 0.55 // hold duration to open Action Wheel
    let edgeHoldDuration: Double = 0.28  // hold duration before edge slide changes volume/brightness

    private let lock = NSLock()
    private var _scribble = false
    private var _wheel = false
    private var _swallow = false
    private var mouseButtonDown = false
    private var forcePressed = false
    private var wheelLockout = false   // blocks re-opening until all fingers lift
    private var touchesDown = false    // true while at least one finger is on the pad
    var onScribbleChange: ((Bool) -> Void)?

    func tryOpenWheel() {
        lock.lock()
        if _wheel || wheelLockout { lock.unlock(); return }
        wheelLockout = true
        lock.unlock()

        DispatchQueue.main.async {
            guard let url = FinderHelper.selectedFinderItemURL() else { return }
            self.lock.lock()
            let stillDown = self.touchesDown
            if stillDown { self._wheel = true }
            self.lock.unlock()
            guard stillDown else { return }
            Feedback.pulse(sound: "Pop")
            WheelOverlay.shared.show(at: NSEvent.mouseLocation, targetURL: url)
        }
    }

    var wheelActive: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _wheel }
        set {
            lock.lock()
            let changed = (_wheel != newValue)
            _wheel = newValue
            if changed && !newValue {
                if touchesDown { wheelLockout = true }
                forcePressed = false
            }
            lock.unlock()
            guard changed else { return }
            if newValue {
                DispatchQueue.main.async {
                    guard let url = FinderHelper.selectedFinderItemURL() else {
                        self.lock.lock(); self._wheel = false; self.lock.unlock()
                        HUD.shared.show("Select an item in Finder", symbol: "doc.badge.questionmark")
                        return
                    }
                    Feedback.pulse(sound: "Pop")
                    WheelOverlay.shared.show(at: NSEvent.mouseLocation, targetURL: url)
                }
            } else {
                WheelOverlay.shared.hide()
            }
        }
    }

    var scribbleActive: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _scribble }
        set {
            lock.lock()
            let changed = (_scribble != newValue)
            _scribble = newValue
            if !newValue {
                strokes.removeAll()
                activeFingerID = nil
                finalizeWork?.cancel()
                finalizeWork = nil
            }
            lock.unlock()
            guard changed else { return }
            onScribbleChange?(newValue)
            Feedback.pulse(sound: newValue ? "Glass" : "Pop")
            if newValue { HUD.shared.show("Draw a letter", symbol: "scribble.variable") }
            ScribbleOverlay.shared.setVisible(newValue)
        }
    }

    func shouldSwallowMouse() -> Bool {
        lock.lock()
        let swallow = _swallow, scribble = _scribble, wheel = _wheel
        lock.unlock()
        if wheel || swallow { return true }
        if scribble { return !ScribbleOverlay.shared.containsMouse() }
        return false
    }

    private func setSwallow(_ v: Bool) { lock.lock(); _swallow = v; lock.unlock() }

    func setMouseButton(down: Bool) {
        lock.lock()
        mouseButtonDown = down
        if !down { forcePressed = false }
        let wasWheel = _wheel
        let stillTouching = touchesDown
        lock.unlock()
        if !down && wasWheel && !stillTouching {
            WheelOverlay.shared.executeSelectedAndClose()
        }
    }

    func setForcePressed(_ pressed: Bool) {
        lock.lock()
        forcePressed = pressed
        lock.unlock()
    }

    private enum Edge { case left, right }
    private var edge: Edge?
    private var edgeID: Int32 = -1
    private var edgeCandidateID: Int32 = -1
    private var edgeCandidateSide: Edge?
    private var edgeStartTime: Double = 0
    private var edgeStartX: Float = 0
    private var edgeStartY: Float = 0
    private var edgeMovedEarly = false
    private var lastY: Float = 0
    private var level: Float = 0
    private var lastHapticLevel: Float = 0

    private var pressID: Int32 = -1
    private var pressStartTime: Double = 0
    private var pressStartX: Float = 0
    private var pressStartY: Float = 0
    private var pressMovedEarly = false
    private var wheelOriginX: Float = 0
    private var wheelOriginY: Float = 0
    private var wheelFingerID: Int32 = -1

    private var rotPair: (Int32, Int32)?
    private var lastAngle: Float = 0
    private var accumRotation: Float = 0
    private var threeStart: Double?
    private var gestureLatched = false

    private var strokes: [[CGPoint]] = []
    private var activeFingerID: Int32?
    private var finalizeWork: DispatchWorkItem?

    func handle(_ touches: [TouchPoint], time: Double) {
        lock.lock()
        touchesDown = !touches.isEmpty
        if touches.isEmpty { wheelLockout = false }
        lock.unlock()

        if touches.isEmpty {
            gestureLatched = false
            rotPair = nil
            accumRotation = 0
            threeStart = nil
            pressID = -1
            pressMovedEarly = false
            wheelFingerID = -1
            endEdge()
            if scribbleActive { finishCurrentStroke() }
            if wheelActive { WheelOverlay.shared.executeSelectedAndClose() }
            return
        }

        if wheelActive {
            if let t = touches.first(where: { $0.id == wheelFingerID }) {
                WheelOverlay.shared.updateTrackpadSelection(dx: t.x - wheelOriginX, dy: t.y - wheelOriginY)
            } else if let t = touches.first {
                wheelFingerID = t.id
                wheelOriginX = t.x
                wheelOriginY = t.y
            }
            return
        }

        if scribbleActive && touches.count == 3 {
            if threeStart == nil { threeStart = time }
        } else if let s = threeStart {
            if scribbleActive && touches.count < 3 && (time - s) < 0.35 && !gestureLatched {
                gestureLatched = true
                scribbleActive = false
            }
            threeStart = nil
        }

        if touches.count == 2 && !gestureLatched {
            endEdge()
            pressID = -1
            let sorted = touches.sorted { $0.id < $1.id }
            let a = sorted[0], b = sorted[1]
            let angle = atan2f(b.y - a.y, b.x - a.x)

            if let pair = rotPair, pair.0 == a.id && pair.1 == b.id {
                var delta = angle - lastAngle
                while delta > .pi { delta -= 2 * .pi }
                while delta < -.pi { delta += 2 * .pi }
                accumRotation += delta
                lastAngle = angle

                if abs(accumRotation) >= rotationThreshold {
                    gestureLatched = true
                    accumRotation = 0
                    scribbleActive.toggle()
                }
            } else {
                rotPair = (a.id, b.id)
                lastAngle = angle
                accumRotation = 0
            }
            return
        } else {
            rotPair = nil
            accumRotation = 0
        }

        if gestureLatched { return }

        if scribbleActive {
            handleScribble(touches)
            return
        }

        if touches.count == 1, let t = touches.first {
            let inMiddle = t.x >= edgeZone && t.x <= (1 - edgeZone)
            lock.lock()
            let deep = forcePressed
            let locked = wheelLockout
            lock.unlock()

            if edge == nil && !locked && (inMiddle || deep) {
                if pressID != t.id {
                    pressID = t.id
                    pressStartTime = time
                    pressStartX = t.x
                    pressStartY = t.y
                    pressMovedEarly = false
                } else {
                    let held = time - pressStartTime
                    let moved = hypot(t.x - pressStartX, t.y - pressStartY)
                    if moved > 0.035 {
                        pressMovedEarly = true
                    }
                    if (!pressMovedEarly && held >= wheelHoldDuration) || deep {
                        wheelFingerID = t.id
                        wheelOriginX = t.x
                        wheelOriginY = t.y
                        pressID = -1
                        endEdge()
                        tryOpenWheel()
                        return
                    }
                }
            } else {
                pressID = -1
                pressMovedEarly = false
            }
        } else {
            pressID = -1
            pressMovedEarly = false
        }

        handleEdges(touches, time: time)
    }

    private func handleScribble(_ touches: [TouchPoint]) {
        guard touches.count == 1, let t = touches.first else {
            finishCurrentStroke()
            return
        }
        lock.lock()
        finalizeWork?.cancel()
        finalizeWork = nil
        let pt = CGPoint(x: CGFloat(t.x), y: CGFloat(t.y))
        if activeFingerID == t.id, !strokes.isEmpty {
            if let prev = strokes[strokes.count - 1].last {
                if hypot(pt.x - prev.x, pt.y - prev.y) > 0.005 {
                    strokes[strokes.count - 1].append(pt)
                }
            }
        } else {
            activeFingerID = t.id
            strokes.append([pt])
        }
        let currentStrokes = strokes
        lock.unlock()

        let matched = LetterRecognizer.shared.recognizeQuick(strokes: currentStrokes)?.letter
        ScribbleOverlay.shared.update(strokes: currentStrokes, matched: matched)
    }

    private func finishCurrentStroke() {
        lock.lock()
        guard activeFingerID != nil else { lock.unlock(); return }
        activeFingerID = nil
        let currentStrokes = strokes
        finalizeWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.finalizeScribble()
        }
        finalizeWork = work
        lock.unlock()

        LetterRecognizer.shared.recognizeWithVision(strokes: currentStrokes) { [weak self] match in
            guard let self = self, self.scribbleActive else { return }
            ScribbleOverlay.shared.update(strokes: currentStrokes, matched: match?.letter)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: work)
    }

    private func finalizeScribble() {
        lock.lock()
        guard _scribble else { lock.unlock(); return }
        let finalStrokes = strokes
        lock.unlock()

        LetterRecognizer.shared.recognizeWithVision(strokes: finalStrokes) { [weak self] match in
            DispatchQueue.main.async {
                guard let self = self, self.scribbleActive else { return }
                if let match = match {
                    let letter = match.letter.uppercased()
                    if let path = ShortcutStore.shared.mappings[letter],
                       FileManager.default.fileExists(atPath: path) {
                        let name = ShortcutStore.shared.appName(for: path)
                        self.scribbleActive = false
                        _ = ShortcutStore.shared.launch(letter: letter)
                        Feedback.pulse(sound: "Glass")
                        HUD.shared.show("\(letter) → \(name)", symbol: "arrow.up.forward.app")
                    } else {
                        HUD.shared.show("“\(letter)” has no app assigned", symbol: "questionmark.circle")
                        self.lock.lock()
                        self.strokes.removeAll()
                        self.lock.unlock()
                        ScribbleOverlay.shared.update(strokes: [], matched: nil)
                    }
                } else {
                    HUD.shared.show("Couldn't recognize letter", symbol: "exclamationmark.circle")
                    self.lock.lock()
                    self.strokes.removeAll()
                    self.lock.unlock()
                    ScribbleOverlay.shared.update(strokes: [], matched: nil)
                }
            }
        }
    }

    private func endEdge() {
        edge = nil
        edgeID = -1
        edgeCandidateID = -1
        edgeCandidateSide = nil
        edgeMovedEarly = false
        setSwallow(false)
    }

    private func showEdgeHUD() {
        if edge == .right {
            let sym = level <= 0 ? "speaker.slash.fill" : (level < 0.34 ? "speaker.wave.1.fill" : (level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"))
            HUD.shared.show("Volume", symbol: sym, progress: level)
        } else {
            let sym = level < 0.45 ? "sun.min.fill" : "sun.max.fill"
            HUD.shared.show("Brightness", symbol: sym, progress: level)
        }
    }

    private func handleEdges(_ touches: [TouchPoint], time: Double) {
        if edge == nil {
            guard touches.count == 1, let t = touches.first else {
                endEdge()
                return
            }
            let side: Edge? = t.x > 1 - edgeZone ? .right : (t.x < edgeZone ? .left : nil)
            if edgeCandidateID != t.id {
                if let side {
                    edgeCandidateID = t.id
                    edgeCandidateSide = side
                    edgeStartTime = time
                    edgeStartX = t.x
                    edgeStartY = t.y
                    edgeMovedEarly = false
                }
                return
            }
            if side != edgeCandidateSide || hypot(t.x - edgeStartX, t.y - edgeStartY) > 0.035 {
                edgeMovedEarly = true
                return
            }
            if !edgeMovedEarly && (time - edgeStartTime) >= edgeHoldDuration, let side = edgeCandidateSide {
                edge = side
                edgeID = t.id
                lastY = t.y
                level = (side == .right) ? SystemControl.getVolume() : SystemControl.getBrightness()
                lastHapticLevel = level
                setSwallow(true)
                Feedback.pulse(.generic)
                showEdgeHUD()
            }
            return
        }
        guard touches.count == 1, let t = touches.first, t.id == edgeID else { endEdge(); return }
        let dy = t.y - lastY
        lastY = t.y
        let newLevel = max(0, min(1, level + dy * sensitivity))
        let hitBoundary = (newLevel == 0 || newLevel == 1) && newLevel != level
        level = newLevel
        if hitBoundary || abs(level - lastHapticLevel) >= 0.06 {
            lastHapticLevel = level
            Feedback.pulse(.levelChange)
        }
        if edge == .right {
            SystemControl.setVolume(level)
        } else {
            SystemControl.setBrightness(level)
        }
        showEdgeHUD()
    }
}
