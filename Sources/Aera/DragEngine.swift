import Foundation
import AppKit
import CoreGraphics
import QuartzCore

enum DragEngineStatus: Equatable {
    case disabled
    case waitingForPermission
    case idle
    case armed
    case dragging
}

/// Core zero-delay Double-Tap-to-Drag engine combining THREE universal touch backends:
/// 1. MultitouchSupport.framework (~90-120 Hz raw capacitive frames: Apple Trackpad, Magic Trackpad,
///    OpenCore VoodooI2C / VoodooPS2 / VoodooRMI / VoodooSMBus via VoodooInput)
/// 2. CGEventTap NSEvent.EventType.gesture (rawValue 29) -> NSTouch (works on EVERY trackpad macOS sees,
///    requiring only Accessibility permission)
/// 3. IOHIDManager Digitizer TouchPad (composite I2C/USB/Bluetooth non-Apple touchpads)
final class DragEngine {
    private static let syntheticEventTag: Int64 = 0x534E415044524701

    private enum State {
        case idle
        case touch1Down(
            fingerID: Int32,
            startX: Float,
            startY: Float,
            downTime: Double,
            startCursor: CGPoint
        )
        case armedAfterTap1(
            tapX: Float,
            tapY: Float,
            liftTime: Double,
            tapCursor: CGPoint,
            priorClickCount: Int
        )
        case touch2Pending(
            fingerID: Int32,
            startX: Float,
            startY: Float,
            downTime: Double,
            startCursor: CGPoint,
            priorClickCount: Int
        )
        case dragging(
            fingerID: Int32,
            lastX: Float,
            lastY: Float,
            clickState: Int64,
            startTime: Double
        )
    }

    private struct DeferredClick {
        let location: CGPoint
        let flags: CGEventFlags
    }

    private enum OutgoingAction {
        case postClick(location: CGPoint, flags: CGEventFlags, clickState: Int64)
        case postDoubleClick(
            location1: CGPoint,
            flags1: CGEventFlags,
            clickState1: Int64,
            location2: CGPoint,
            flags2: CGEventFlags,
            clickState2: Int64
        )
        case postMouseDown(location: CGPoint, flags: CGEventFlags, clickState: Int64)
        case postMouseDrag(location: CGPoint, flags: CGEventFlags, clickState: Int64)
        case postMouseUp(location: CGPoint, flags: CGEventFlags, clickState: Int64)
        case statusChanged(DragEngineStatus)
        case touchTelemetry(count: Int, source: String)
        case dragCompleted
    }

    private let lock = NSLock()
    private var config: DragConfig
    private var state: State = .idle
    private let pointerFeelEngine: PointerFeelEngine

    // Touch tracking
    private var previousContactCount: Int = 0
    private var activeContactCount: Int = 0
    private var wasMultiTouchActive: Bool = false
    private var lastTapLiftTime: Double = 0
    private var lastDragFrameTime: Double = 0
    private var lastKnownCursor: CGPoint = .zero
    private var lastPublishedTouchCount: Int = -1
    private var lastPublishedSource: String = ""

    // Physical click vs tap-to-click disambiguation
    private var isPhysicalLeftButtonDown: Bool = false

    // Windows Precision mode (Tap 1 deferral)
    private var deferredTap1DownPending: Bool = false
    private var deferredTap1Click: DeferredClick? = nil
    private var suppressNativeTapClickUntil: Double = 0
    private var suppressNativeTapRemaining: Int = 0
    private var suppressNativeTapUpPending: Bool = false

    // Consecutive click tracker for flawless double-click / triple-click / word-drag
    private var lastEmittedClickTime: Double = 0
    private var lastEmittedClickPos: CGPoint = .zero
    private var lastEmittedClickCount: Int = 0

    // Timers
    private let timerQueue = DispatchQueue(label: "io.github.conradzn.aera.timers", qos: .userInteractive)
    private var armedTimer: DispatchWorkItem?
    private var holdTimer: DispatchWorkItem?
    private var watchdogTimer: DispatchSourceTimer?

    // System interfaces
    private var eventTap: CFMachPort?
    private var activeTapLocation: CGEventTapLocation = .cgSessionEventTap
    private var runLoopSource: CFRunLoopSource?
    private var multitouchBridge: MultitouchBridge?
    private var iohidBridge: IOHIDTouchpadBridge?
    private var mtDeviceCount: Int = 0
    private var hidDeviceCount: Int = 0
    private var hasReceivedMTFrame: Bool = false
    private var lastMTFrameTimestamp: Double = 0
    private var lastGestureFrameTimestamp: Double = 0
    private var sleepObserver: NSObjectProtocol?

    // Callbacks to UI
    var onStatusChanged: ((DragEngineStatus) -> Void)?
    var onDeviceCountChanged: ((Int) -> Void)?
    var onTouchTelemetry: ((Int, String) -> Void)?
    var onEventTapStateChanged: ((Bool) -> Void)?
    var onDragCompleted: (() -> Void)?

    // Tuning constants (forgiving for both Apple Trackpad and OpenCore ELAN/Synaptics/ALPS I2C)
    private let tapMaxTrackpadMove: Float = 0.080
    private let tapMaxCursorMovePt: Double = 14.0
    private let maxDoubleTapTrackpadDist: Float = 0.30
    private let dragStartTrackpadMove: Float = 0.012

    init(config: DragConfig) {
        self.config = config
        self.pointerFeelEngine = PointerFeelEngine(config: config.pointerFeel)
        self.lastKnownCursor = Self.queryCursorLocation()
    }

    deinit {
        stop()
    }

    func updateConfig(_ newConfig: DragConfig) {
        var actions: [OutgoingAction] = []
        lock.lock()
        let wasEnabled = config.isEnabled
        config = newConfig
        pointerFeelEngine.updateConfig(newConfig.pointerFeel, engineEnabled: newConfig.isEnabled)
        if wasEnabled && !newConfig.isEnabled {
            actions.append(contentsOf: resetStateLocked(reason: .disabled))
        } else if !wasEnabled && newConfig.isEnabled {
            let status: DragEngineStatus = (eventTap != nil) ? .idle : .waitingForPermission
            actions.append(.statusChanged(status))
        }
        lock.unlock()
        execute(actions)
    }

    @discardableResult
    func start() -> Bool {
        if multitouchBridge == nil {
            let bridge = MultitouchBridge(
                onFrame: { [weak self] contacts, _ in
                    guard let self = self else { return }
                    self.lock.lock()
                    self.hasReceivedMTFrame = true
                    self.lastMTFrameTimestamp = CACurrentMediaTime()
                    self.lock.unlock()
                    self.handleTouchFrame(contacts: contacts, sourceName: "Multitouch")
                },
                onDeviceCountChanged: { [weak self] count in
                    guard let self = self else { return }
                    self.lock.lock()
                    self.mtDeviceCount = count
                    if count == 0 {
                        self.hasReceivedMTFrame = false
                    }
                    let total = max(self.mtDeviceCount, self.hidDeviceCount)
                    self.lock.unlock()
                    DispatchQueue.main.async {
                        self.onDeviceCountChanged?(total)
                    }
                }
            )
            multitouchBridge = bridge
            bridge.start()
        }

        if iohidBridge == nil {
            let hid = IOHIDTouchpadBridge(
                onFrame: { [weak self] contacts, _ in
                    guard let self = self else { return }
                    let now = CACurrentMediaTime()
                    self.lock.lock()
                    let mtActive = self.mtDeviceCount > 0 && self.hasReceivedMTFrame
                    let recentOther = (now - self.lastMTFrameTimestamp) < 0.15 || (now - self.lastGestureFrameTimestamp) < 0.15
                    self.lock.unlock()
                    if mtActive || recentOther {
                        return
                    }
                    self.handleTouchFrame(contacts: contacts, sourceName: "IOHID")
                },
                onDeviceCountChanged: { [weak self] count in
                    guard let self = self else { return }
                    self.lock.lock()
                    self.hidDeviceCount = count
                    let total = max(self.mtDeviceCount, self.hidDeviceCount)
                    self.lock.unlock()
                    DispatchQueue.main.async {
                        self.onDeviceCountChanged?(total)
                    }
                }
            )
            iohidBridge = hid
            hid.start()
        }

        if sleepObserver == nil {
            sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.forceReleaseIfDragging()
            }
        }

        guard installEventTap() else {
            DispatchQueue.main.async { [weak self] in
                self?.onEventTapStateChanged?(false)
            }
            notifyStatus(.waitingForPermission)
            return false
        }

        DispatchQueue.main.async { [weak self] in
            self?.onEventTapStateChanged?(true)
        }
        pointerFeelEngine.start(engineEnabled: config.isEnabled)
        startWatchdog()
        notifyStatus(config.isEnabled ? .idle : .disabled)
        return true
    }

    func stop() {
        pointerFeelEngine.stop()
        forceReleaseIfDragging()

        watchdogTimer?.cancel()
        watchdogTimer = nil

        if let obs = sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            sleepObserver = nil
        }

        uninstallEventTap()

        multitouchBridge?.stop()
        multitouchBridge = nil

        iohidBridge?.stop()
        iohidBridge = nil
    }

    /// Safely reattaches trackpad streams and re-enables the event tap without tearing down
    /// MultitouchSupport.framework or deallocating active bridges in-flight.
    @discardableResult
    func reloadTrackpads() -> Bool {
        forceReleaseIfDragging()

        lock.lock()
        hasReceivedMTFrame = false
        lastMTFrameTimestamp = 0
        lastGestureFrameTimestamp = 0
        previousContactCount = 0
        activeContactCount = 0
        wasMultiTouchActive = false
        suppressNativeTapRemaining = 0
        suppressNativeTapClickUntil = 0
        suppressNativeTapUpPending = false
        lock.unlock()

        if let mt = multitouchBridge {
            mt.reattachDevices()
        } else {
            return start()
        }

        if let hid = iohidBridge {
            hid.stop()
            hid.start()
        }

        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
            DispatchQueue.main.async { [weak self] in
                self?.onEventTapStateChanged?(true)
            }
        } else {
            guard installEventTap() else {
                DispatchQueue.main.async { [weak self] in
                    self?.onEventTapStateChanged?(false)
                }
                notifyStatus(.waitingForPermission)
                return false
            }
            DispatchQueue.main.async { [weak self] in
                self?.onEventTapStateChanged?(true)
            }
        }

        lock.lock()
        let currentConfig = config
        lock.unlock()
        pointerFeelEngine.updateConfig(currentConfig.pointerFeel, engineEnabled: currentConfig.isEnabled)
        notifyStatus(currentConfig.isEnabled ? .idle : .disabled)
        return true
    }

    func forceReleaseIfDragging() {
        var actions: [OutgoingAction] = []
        lock.lock()
        actions.append(contentsOf: resetStateLocked(reason: config.isEnabled ? .idle : .disabled))
        lock.unlock()
        execute(actions)
    }

    // MARK: - CGEventTap Setup

    private func installEventTap() -> Bool {
        if eventTap != nil { return true }

        let eventsOfInterest: [CGEventType] = [
            .mouseMoved,
            .leftMouseDown,
            .leftMouseUp,
            .leftMouseDragged,
            .rightMouseDown,
            .otherMouseDown,
            .scrollWheel,
            .keyDown
        ]
        var mask: CGEventMask = 0
        for type in eventsOfInterest {
            mask |= (1 << type.rawValue)
        }
        // Also listen to NSEvent.EventType.gesture (rawValue 29) as universal fallback touch stream!
        mask |= (1 << 29)

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        // Prefer .cgSessionEventTap (works reliably on macOS 13-26 with standard Accessibility permission)
        // and fall back to .cghidEventTap if needed.
        var createdTap: CFMachPort? = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: dragEngineEventTapCallback,
            userInfo: selfPtr
        )
        if createdTap != nil {
            activeTapLocation = .cgSessionEventTap
        } else {
            createdTap = CGEvent.tapCreate(
                tap: .cghidEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: dragEngineEventTapCallback,
                userInfo: selfPtr
            )
            activeTapLocation = .cghidEventTap
        }

        guard let tap = createdTap else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source
        return true
    }

    private func uninstallEventTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func startWatchdog() {
        watchdogTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: timerQueue)
        timer.schedule(deadline: .now() + 0.15, repeating: 0.15)
        timer.setEventHandler { [weak self] in
            self?.checkDragWatchdog()
        }
        timer.resume()
        watchdogTimer = timer
    }

    private func checkDragWatchdog() {
        var actions: [OutgoingAction] = []
        let now = CACurrentMediaTime()
        lock.lock()
        if case .dragging(_, _, _, let clickState, _) = state {
            if now - lastDragFrameTime > 0.45 {
                let pos = lastKnownCursor
                let flags = Self.currentModifierFlags()
                state = .idle
                actions.append(.postMouseUp(location: pos, flags: flags, clickState: clickState))
                actions.append(.statusChanged(.idle))
                actions.append(.dragCompleted)
            }
        }
        lock.unlock()
        execute(actions)
    }

    // MARK: - Universal Touch Frame State Machine

    private func handleTouchFrame(contacts: [TouchContact], sourceName: String) {
        let now = CACurrentMediaTime()
        var actions: [OutgoingAction] = []

        lock.lock()
        defer {
            lock.unlock()
            execute(actions)
        }

        let count = contacts.count
        let prevCount = previousContactCount
        previousContactCount = count
        activeContactCount = count

        if count != lastPublishedTouchCount || sourceName != lastPublishedSource {
            lastPublishedTouchCount = count
            lastPublishedSource = sourceName
            actions.append(.touchTelemetry(count: count, source: sourceName))
        }

        guard config.isEnabled, eventTap != nil else {
            if count == 0 { wasMultiTouchActive = false }
            return
        }

        if count >= 2 {
            wasMultiTouchActive = true
        }

        // Self-heal if a physical leftMouseUp was missed while finger lifted off trackpad
        if count == 0 && isPhysicalLeftButtonDown && !CGEventSource.buttonState(.combinedSessionState, button: .left) {
            isPhysicalLeftButtonDown = false
        }

        switch state {
        case .idle:
            if count == 0 {
                wasMultiTouchActive = false
            } else if count == 1 && prevCount == 0 && !wasMultiTouchActive && !isPhysicalLeftButtonDown {
                let c = contacts[0]
                let cursor = Self.queryCursorLocation()
                lastKnownCursor = cursor
                state = .touch1Down(
                    fingerID: c.identifier,
                    startX: c.x,
                    startY: c.y,
                    downTime: now,
                    startCursor: cursor
                )
            }

        case .touch1Down(_, let startX, let startY, let downTime, let startCursor):
            if count >= 2 || isPhysicalLeftButtonDown {
                state = .idle
            } else if count == 1 {
                let c = contacts[0]
                let moved = hypot(c.x - startX, c.y - startY)
                let cur = Self.queryCursorLocation()
                lastKnownCursor = cur
                let curMoved = Double(hypot(cur.x - startCursor.x, cur.y - startCursor.y))
                if (moved > tapMaxTrackpadMove && curMoved > tapMaxCursorMovePt) || (now - downTime) > config.tapMaxDurationSeconds {
                    state = .idle
                }
            } else {
                // count == 0 -> Finger lifted!
                wasMultiTouchActive = false
                if (now - downTime) <= config.tapMaxDurationSeconds && !isPhysicalLeftButtonDown {
                    let cursor = Self.queryCursorLocation()
                    lastKnownCursor = cursor
                    lastTapLiftTime = now

                    // Clear any leftover suppression from a previous double-click/drag so it can
                    // NEVER swallow Tap 1 of a brand-new tap or double-click!
                    suppressNativeTapRemaining = 0
                    suppressNativeTapClickUntil = 0
                    suppressNativeTapUpPending = false

                    let priorCount = computePriorClickCountLocked(now: now, cursor: cursor)
                    state = .armedAfterTap1(
                        tapX: startX,
                        tapY: startY,
                        liftTime: now,
                        tapCursor: cursor,
                        priorClickCount: priorCount
                    )
                    scheduleArmedTimeoutLocked(after: config.doubleTapWindowSeconds)
                    actions.append(.statusChanged(.armed))
                } else {
                    state = .idle
                }
            }

        case .armedAfterTap1(let tapX, let tapY, let liftTime, let tapCursor, let priorClickCount):
            if count == 0 {
                wasMultiTouchActive = false
            } else if count >= 2 {
                cancelTimersLocked()
                state = .idle
                actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                actions.append(.statusChanged(.idle))
            } else if count == 1 {
                let c = contacts[0]
                let dt = now - liftTime
                let dist = hypot(c.x - tapX, c.y - tapY)
                if dt <= config.doubleTapWindowSeconds && dist <= maxDoubleTapTrackpadDist && !isPhysicalLeftButtonDown {
                    cancelArmedTimerLocked()
                    let currentCursor = Self.queryCursorLocation()
                    lastKnownCursor = currentCursor
                    let anchorCursor = (hypot(currentCursor.x - tapCursor.x, currentCursor.y - tapCursor.y) <= 5.0)
                        ? tapCursor
                        : currentCursor

                    state = .touch2Pending(
                        fingerID: c.identifier,
                        startX: c.x,
                        startY: c.y,
                        downTime: now,
                        startCursor: anchorCursor,
                        priorClickCount: priorClickCount
                    )
                    scheduleHoldToDragTimerLocked(after: config.holdToDragSeconds)
                } else {
                    cancelTimersLocked()
                    state = .idle
                    actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                    actions.append(.statusChanged(.idle))
                }
            }

        case .touch2Pending(let fingerID, let startX, let startY, _, let startCursor, let priorClickCount):
            if count >= 2 {
                cancelTimersLocked()
                state = .idle
                actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                actions.append(.statusChanged(.idle))
            } else if count == 1 {
                let c = contacts[0]
                let mtDist = hypot(c.x - startX, c.y - startY)
                let curCursor = Self.queryCursorLocation()
                lastKnownCursor = curCursor
                let curDist = Double(hypot(curCursor.x - startCursor.x, curCursor.y - startCursor.y))

                if curDist >= config.dragStartDistancePt || mtDist >= dragStartTrackpadMove {
                    actions.append(contentsOf: engageDragLocked(
                        fingerID: c.identifier,
                        touchX: c.x,
                        touchY: c.y,
                        startCursor: startCursor,
                        currentCursor: curCursor,
                        priorClickCount: priorClickCount,
                        now: now,
                        emitInitialDragMove: true
                    ))
                } else if c.identifier != fingerID {
                    // Keep tracking smoothly if driver reassigned fingerID on initial touch settle
                    state = .touch2Pending(
                        fingerID: c.identifier,
                        startX: startX,
                        startY: startY,
                        downTime: now,
                        startCursor: startCursor,
                        priorClickCount: priorClickCount
                    )
                }
            } else {
                // count == 0 -> Touch 2 lifted quickly without moving -> DOUBLE-CLICK!
                wasMultiTouchActive = false
                cancelTimersLocked()
                state = .idle
                lastTapLiftTime = now

                let flags = Self.currentModifierFlags()
                if config.preventAccidentalClick && (deferredTap1Click != nil || deferredTap1DownPending) {
                    let hadPendingTap1Up = deferredTap1DownPending
                    let tap1 = deferredTap1Click ?? DeferredClick(location: startCursor, flags: flags)
                    deferredTap1Click = nil
                    deferredTap1DownPending = false

                    // Suppress ONLY the single delayed native Tap 2 click macOS is about to emit
                    // (and swallow Tap 1's in-flight native leftMouseUp if it hasn't arrived yet).
                    suppressNativeTapRemaining = 1
                    suppressNativeTapClickUntil = now + 0.16
                    suppressNativeTapUpPending = hadPendingTap1Up

                    // A 2-tap gesture after an already-completed double-click (priorClickCount >= 2)
                    // must start a fresh double-click (1, 2) instead of sending ignored clicks (3, 4)!
                    let effectivePrior = (priorClickCount >= 2) ? 0 : priorClickCount
                    let c1 = Int64(effectivePrior + 1)
                    let c2 = Int64(effectivePrior + 2)
                    lastEmittedClickTime = now
                    lastEmittedClickPos = startCursor
                    lastEmittedClickCount = Int(c2)

                    actions.append(.postDoubleClick(
                        location1: tap1.location,
                        flags1: tap1.flags,
                        clickState1: c1,
                        location2: startCursor,
                        flags2: flags,
                        clickState2: c2
                    ))
                } else {
                    let effectivePrior = (priorClickCount >= 2) ? 0 : priorClickCount
                    lastEmittedClickTime = now
                    lastEmittedClickPos = startCursor
                    lastEmittedClickCount = effectivePrior + 2
                }
                actions.append(.statusChanged(.idle))
            }

        case .dragging(let fingerID, let lastX, let lastY, let clickState, let startTime):
            lastDragFrameTime = now

            if count == 0 {
                // ZERO-DELAY RELEASE! Finger left capacitive surface -> release mouse button NOW!
                wasMultiTouchActive = false
                state = .idle
                let releasePos = Self.queryCursorLocation()
                lastKnownCursor = releasePos
                let flags = Self.currentModifierFlags()

                if (now - startTime) < 0.28 {
                    suppressNativeTapRemaining = 1
                    suppressNativeTapClickUntil = now + 0.16
                    suppressNativeTapUpPending = false
                }

                actions.append(.postMouseUp(location: releasePos, flags: flags, clickState: clickState))
                actions.append(.statusChanged(.idle))
                actions.append(.dragCompleted)
            } else if let tracked = contacts.first(where: { $0.identifier == fingerID }) {
                state = .dragging(fingerID: fingerID, lastX: tracked.x, lastY: tracked.y, clickState: clickState, startTime: startTime)
            } else if count == 1 {
                // Driver reassigned ID mid-drag while 1 finger stayed near same spot (common on ELAN/Synaptics I2C)
                let c = contacts[0]
                if hypot(c.x - lastX, c.y - lastY) < 0.14 {
                    state = .dragging(fingerID: c.identifier, lastX: c.x, lastY: c.y, clickState: clickState, startTime: startTime)
                } else {
                    state = .idle
                    let releasePos = Self.queryCursorLocation()
                    lastKnownCursor = releasePos
                    let flags = Self.currentModifierFlags()
                    actions.append(.postMouseUp(location: releasePos, flags: flags, clickState: clickState))
                    actions.append(.statusChanged(.idle))
                    actions.append(.dragCompleted)
                }
            } else {
                // Original dragging finger lifted while other fingers are touching -> release immediately!
                state = .idle
                let releasePos = Self.queryCursorLocation()
                lastKnownCursor = releasePos
                let flags = Self.currentModifierFlags()
                actions.append(.postMouseUp(location: releasePos, flags: flags, clickState: clickState))
                actions.append(.statusChanged(.idle))
                actions.append(.dragCompleted)
            }
        }
    }

    // MARK: - CGEventTap Handler

    fileprivate func handleCGEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventTag {
            return Unmanaged.passUnretained(event)
        }

        let now = CACurrentMediaTime()

        // Universal Fallback Backend #2: NSEvent.EventType.gesture (rawValue 29) -> NSTouch!
        // Fires on EVERY trackpad macOS supports (Apple + OpenCore VoodooI2C/VoodooPS2/RMI/SMBus)
        // using ONLY Accessibility permission!
        if type.rawValue == 29 {
            lock.lock()
            let mtActive = (mtDeviceCount > 0 && hasReceivedMTFrame) || (now - lastMTFrameTimestamp) < 0.15
            lock.unlock()
            if !mtActive, let nsEvent = NSEvent(cgEvent: event) {
                let allTouches = nsEvent.allTouches()
                if !allTouches.isEmpty {
                    lock.lock()
                    lastGestureFrameTimestamp = now
                    lock.unlock()
                    let activeTouches = nsEvent.touches(matching: .touching, in: nil)
                    let contacts: [TouchContact] = activeTouches.compactMap { t in
                        guard t.type == .indirect else { return nil }
                        let idHash = Int32(truncatingIfNeeded: (t.identity as? NSObject)?.hash ?? 0)
                        return TouchContact(
                            identifier: idHash,
                            state: 4,
                            x: Float(t.normalizedPosition.x),
                            y: Float(t.normalizedPosition.y),
                            size: 1.0,
                            majorAxis: 8.0
                        )
                    }
                    handleTouchFrame(contacts: contacts, sourceName: "Gesture")
                }
            }
            return Unmanaged.passUnretained(event)
        }

        var actions: [OutgoingAction] = []
        var swallowEvent = false

        lock.lock()

        guard config.isEnabled else {
            lock.unlock()
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .mouseMoved:
            let loc = event.location
            lastKnownCursor = loc

            switch state {
            case .dragging(_, _, _, let clickState, _):
                lastDragFrameTime = now
                event.type = .leftMouseDragged
                event.setIntegerValueField(.mouseEventButtonNumber, value: 0)
                event.setIntegerValueField(.mouseEventClickState, value: clickState)
                event.setDoubleValueField(.mouseEventPressure, value: 1.0)

            case .touch2Pending(let fingerID, let sx, let sy, _, let startCursor, let priorClickCount):
                let dist = Double(hypot(loc.x - startCursor.x, loc.y - startCursor.y))
                if dist >= config.dragStartDistancePt {
                    actions.append(contentsOf: engageDragLocked(
                        fingerID: fingerID,
                        touchX: sx,
                        touchY: sy,
                        startCursor: startCursor,
                        currentCursor: loc,
                        priorClickCount: priorClickCount,
                        now: now,
                        emitInitialDragMove: false
                    ))
                    if case .dragging(_, _, _, let dragClickState, _) = state {
                        event.type = .leftMouseDragged
                        event.setIntegerValueField(.mouseEventButtonNumber, value: 0)
                        event.setIntegerValueField(.mouseEventClickState, value: dragClickState)
                        event.setDoubleValueField(.mouseEventPressure, value: 1.0)
                    }
                }

            case .armedAfterTap1(_, _, _, let tapCursor, let priorClickCount):
                // Ignore tiny residual sub-pixel jitter right after finger lift so it never
                // prematurely aborts a double-tap or desyncs Tap 1 / Tap 2 pairing.
                let movedFromTap = Double(hypot(loc.x - tapCursor.x, loc.y - tapCursor.y))
                if activeContactCount == 0 && deferredTap1Click != nil && movedFromTap > 5.0 {
                    cancelTimersLocked()
                    state = .idle
                    actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                    actions.append(.statusChanged(.idle))
                }

            default:
                break
            }

        case .leftMouseDown:
            lastKnownCursor = event.location

            let isSuppressingNativeTap = (suppressNativeTapRemaining > 0 && now < suppressNativeTapClickUntil)
            let isDelayedTap1InTouch2: Bool = {
                if case .touch2Pending(_, _, _, let t2Down, _, _) = state, deferredTap1Click == nil {
                    return (now - lastTapLiftTime) < 0.16 && (now - t2Down) < 0.11
                }
                return false
            }()
            let isLikelyTapToClick = (activeContactCount == 0 && (now - lastTapLiftTime) < 0.16)
                || isSuppressingNativeTap
                || isDelayedTap1InTouch2

            if isSuppressingNativeTap {
                suppressNativeTapRemaining -= 1
                if suppressNativeTapRemaining <= 0 {
                    suppressNativeTapClickUntil = 0
                }
                suppressNativeTapUpPending = true
                swallowEvent = true
            } else if config.preventAccidentalClick && isLikelyTapToClick {
                switch state {
                case .armedAfterTap1, .touch2Pending:
                    deferredTap1DownPending = true
                    deferredTap1Click = DeferredClick(location: event.location, flags: event.flags)
                    swallowEvent = true
                case .dragging:
                    suppressNativeTapUpPending = true
                    swallowEvent = true
                default:
                    break
                }
            } else {
                if activeContactCount >= 1 {
                    isPhysicalLeftButtonDown = true
                }
                actions.append(contentsOf: flushPendingTap1AndResetIfArmedLocked(now: now))
            }

        case .leftMouseUp:
            lastKnownCursor = event.location

            if suppressNativeTapUpPending {
                suppressNativeTapUpPending = false
                swallowEvent = true
            } else if deferredTap1DownPending {
                deferredTap1DownPending = false
                swallowEvent = true
            } else {
                isPhysicalLeftButtonDown = false
            }

        case .leftMouseDragged:
            lastKnownCursor = event.location

        case .keyDown, .scrollWheel, .rightMouseDown, .otherMouseDown:
            actions.append(contentsOf: flushPendingTap1AndResetIfArmedLocked(now: now))

        default:
            break
        }

        lock.unlock()

        if !actions.isEmpty {
            execute(actions)
        }

        return swallowEvent ? nil : Unmanaged.passUnretained(event)
    }

    // MARK: - Timers & Helpers (Locked)

    private func engageDragLocked(
        fingerID: Int32,
        touchX: Float,
        touchY: Float,
        startCursor: CGPoint,
        currentCursor: CGPoint,
        priorClickCount: Int,
        now: Double,
        emitInitialDragMove: Bool
    ) -> [OutgoingAction] {
        cancelTimersLocked()
        if deferredTap1DownPending {
            suppressNativeTapUpPending = true
        }
        deferredTap1Click = nil
        deferredTap1DownPending = false

        let dragClickState: Int64 = (priorClickCount >= 1) ? Int64(min(priorClickCount + 1, 3)) : 1
        state = .dragging(fingerID: fingerID, lastX: touchX, lastY: touchY, clickState: dragClickState, startTime: now)
        lastDragFrameTime = now

        let flags = Self.currentModifierFlags()
        var actions: [OutgoingAction] = [
            .postMouseDown(location: startCursor, flags: flags, clickState: dragClickState),
            .statusChanged(.dragging)
        ]
        if emitInitialDragMove {
            actions.append(.postMouseDrag(location: currentCursor, flags: flags, clickState: dragClickState))
        }
        return actions
    }

    private func flushDeferredTap1Locked(now: Double, priorClickCount: Int) -> [OutgoingAction] {
        guard let click = deferredTap1Click else {
            deferredTap1DownPending = false
            return []
        }
        deferredTap1Click = nil
        deferredTap1DownPending = false

        let clickState = Int64(priorClickCount + 1)
        lastEmittedClickTime = now
        lastEmittedClickPos = click.location
        // After a triple-click (3), reset counter so the next gesture begins cleanly at click 1
        lastEmittedClickCount = (clickState >= 3) ? 0 : Int(clickState)

        return [.postClick(location: click.location, flags: click.flags, clickState: clickState)]
    }

    private func flushPendingTap1AndResetIfArmedLocked(now: Double) -> [OutgoingAction] {
        switch state {
        case .armedAfterTap1(_, _, _, _, let priorClickCount):
            cancelTimersLocked()
            state = .idle
            var actions = flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount)
            actions.append(.statusChanged(.idle))
            return actions
        case .touch2Pending(_, _, _, _, _, let priorClickCount):
            cancelTimersLocked()
            state = .idle
            var actions = flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount)
            actions.append(.statusChanged(.idle))
            return actions
        default:
            return []
        }
    }

    private func resetStateLocked(reason: DragEngineStatus) -> [OutgoingAction] {
        cancelTimersLocked()
        var actions: [OutgoingAction] = []
        let now = CACurrentMediaTime()

        switch state {
        case .dragging(_, _, _, let clickState, _):
            let pos = Self.queryCursorLocation()
            let flags = Self.currentModifierFlags()
            actions.append(.postMouseUp(location: pos, flags: flags, clickState: clickState))
            actions.append(.dragCompleted)
        case .armedAfterTap1(_, _, _, _, let prior), .touch2Pending(_, _, _, _, _, let prior):
            actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: prior))
        default:
            deferredTap1Click = nil
            deferredTap1DownPending = false
        }

        state = .idle
        isPhysicalLeftButtonDown = false
        suppressNativeTapRemaining = 0
        suppressNativeTapClickUntil = 0
        suppressNativeTapUpPending = false
        actions.append(.statusChanged(reason))
        return actions
    }

    private func computePriorClickCountLocked(now: Double, cursor: CGPoint) -> Int {
        let interval = NSEvent.doubleClickInterval
        if (now - lastEmittedClickTime) <= interval &&
           hypot(cursor.x - lastEmittedClickPos.x, cursor.y - lastEmittedClickPos.y) <= 8.0 {
            return min(lastEmittedClickCount, 2)
        }
        return 0
    }

    private func scheduleArmedTimeoutLocked(after seconds: Double) {
        cancelArmedTimerLocked()
        let item = DispatchWorkItem { [weak self] in
            self?.handleArmedTimeout()
        }
        armedTimer = item
        timerQueue.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    private func scheduleHoldToDragTimerLocked(after seconds: Double) {
        cancelHoldTimerLocked()
        let item = DispatchWorkItem { [weak self] in
            self?.handleHoldToDragTimeout()
        }
        holdTimer = item
        timerQueue.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    private func cancelArmedTimerLocked() {
        armedTimer?.cancel()
        armedTimer = nil
    }

    private func cancelHoldTimerLocked() {
        holdTimer?.cancel()
        holdTimer = nil
    }

    private func cancelTimersLocked() {
        cancelArmedTimerLocked()
        cancelHoldTimerLocked()
    }

    private func handleArmedTimeout() {
        var actions: [OutgoingAction] = []
        let now = CACurrentMediaTime()
        lock.lock()
        if case .armedAfterTap1(_, _, _, _, let priorClickCount) = state {
            armedTimer = nil
            state = .idle
            actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
            actions.append(.statusChanged(.idle))
        }
        lock.unlock()
        execute(actions)
    }

    private func handleHoldToDragTimeout() {
        var actions: [OutgoingAction] = []
        let now = CACurrentMediaTime()
        lock.lock()
        if case .touch2Pending(let fingerID, let sx, let sy, _, let startCursor, let priorClickCount) = state {
            holdTimer = nil
            if activeContactCount == 1 {
                actions.append(contentsOf: engageDragLocked(
                    fingerID: fingerID,
                    touchX: sx,
                    touchY: sy,
                    startCursor: startCursor,
                    currentCursor: startCursor,
                    priorClickCount: priorClickCount,
                    now: now,
                    emitInitialDragMove: false
                ))
            }
        }
        lock.unlock()
        execute(actions)
    }

    // MARK: - Synthetic Event Dispatch (Always Unlocked!)

    private func execute(_ actions: [OutgoingAction]) {
        for action in actions {
            switch action {
            case .postClick(let loc, let flags, let clickState):
                postMouseEvent(type: .leftMouseDown, location: loc, flags: flags, clickState: clickState)
                postMouseEvent(type: .leftMouseUp, location: loc, flags: flags, clickState: clickState)
            case .postDoubleClick(let loc1, let flags1, let c1, let loc2, let flags2, let c2):
                postMouseEvent(type: .leftMouseDown, location: loc1, flags: flags1, clickState: c1)
                postMouseEvent(type: .leftMouseUp, location: loc1, flags: flags1, clickState: c1)
                // Tiny 6 ms separation guarantees distinct timestamps so Finder, WebKit,
                // Chromium/Electron and SwiftUI always recognize click 2 as a true double-click.
                timerQueue.asyncAfter(deadline: .now() + 0.006) { [weak self] in
                    self?.postMouseEvent(type: .leftMouseDown, location: loc2, flags: flags2, clickState: c2)
                    self?.postMouseEvent(type: .leftMouseUp, location: loc2, flags: flags2, clickState: c2)
                }
            case .postMouseDown(let loc, let flags, let clickState):
                postMouseEvent(type: .leftMouseDown, location: loc, flags: flags, clickState: clickState)
            case .postMouseDrag(let loc, let flags, let clickState):
                postMouseEvent(type: .leftMouseDragged, location: loc, flags: flags, clickState: clickState)
            case .postMouseUp(let loc, let flags, let clickState):
                postMouseEvent(type: .leftMouseUp, location: loc, flags: flags, clickState: clickState)
            case .statusChanged(let status):
                notifyStatus(status)
            case .touchTelemetry(let count, let source):
                DispatchQueue.main.async { [weak self] in
                    self?.onTouchTelemetry?(count, source)
                }
            case .dragCompleted:
                DispatchQueue.main.async { [weak self] in
                    self?.onDragCompleted?()
                }
            }
        }
    }

    private func postMouseEvent(type: CGEventType, location: CGPoint, flags: CGEventFlags, clickState: Int64) {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let event = CGEvent(
            mouseEventSource: source,
            mouseType: type,
            mouseCursorPosition: location,
            mouseButton: .left
        ) else {
            return
        }
        event.flags = flags
        event.setIntegerValueField(.mouseEventButtonNumber, value: 0)
        event.setIntegerValueField(.mouseEventClickState, value: clickState)
        if type == .leftMouseDown || type == .leftMouseDragged {
            event.setDoubleValueField(.mouseEventPressure, value: 1.0)
        }
        event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        event.post(tap: activeTapLocation)
    }

    private func notifyStatus(_ status: DragEngineStatus) {
        DispatchQueue.main.async { [weak self] in
            self?.onStatusChanged?(status)
        }
    }

    private static func queryCursorLocation() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    private static func currentModifierFlags() -> CGEventFlags {
        CGEventSource.flagsState(.combinedSessionState)
    }
}

private let dragEngineEventTapCallback: CGEventTapCallBack = { proxy, type, event, userInfo in
    guard let userInfo = userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let engine = Unmanaged<DragEngine>.fromOpaque(userInfo).takeUnretainedValue()
    return engine.handleCGEvent(proxy: proxy, type: type, event: event)
}
