import Foundation
import AppKit
import CoreGraphics

enum DragEngineStatus: Equatable {
    case disabled
    case waitingForPermission
    case idle
    case armed
    case dragging
}

/// Core zero-delay Double-Tap-to-Drag engine combining:
/// 1. Real-time capacitive trackpad frames from MultitouchSupport (~90-120 Hz)
/// 2. Low-level CGEventTap transforming mouseMoved -> leftMouseDragged and optionally
///    buffering Tap 1 clicks (Windows Precision Touchpad behavior) with instant flush on
///    keyboard/scroll/right-click/2-finger/distant-touch events.
final class DragEngine {
    /// Magic tag placed in `eventSourceUserData` on every synthetic event we post
    /// so our CGEventTap passes them straight through without locking or recursing.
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
        case postMouseDown(location: CGPoint, flags: CGEventFlags, clickState: Int64)
        case postMouseDrag(location: CGPoint, flags: CGEventFlags, clickState: Int64)
        case postMouseUp(location: CGPoint, flags: CGEventFlags, clickState: Int64)
        case statusChanged(DragEngineStatus)
        case dragCompleted
    }

    private let lock = NSLock()
    private var config: DragConfig
    private var state: State = .idle

    // Touch tracking
    private var previousContactCount: Int = 0
    private var activeContactCount: Int = 0
    private var wasMultiTouchActive: Bool = false
    private var lastTapLiftTime: Double = 0
    private var lastDragFrameTime: Double = 0
    private var lastKnownCursor: CGPoint = .zero

    // Physical click vs tap-to-click disambiguation
    private var isPhysicalLeftButtonDown: Bool = false

    // Windows Precision mode (Tap 1 deferral)
    private var deferredTap1DownPending: Bool = false
    private var deferredTap1Click: DeferredClick? = nil
    private var suppressNativeTapClickUntil: Double = 0
    private var suppressNativeTapUpPending: Bool = false

    // Consecutive click tracker for flawless double-click / triple-click / word-drag
    private var lastEmittedClickTime: Double = 0
    private var lastEmittedClickPos: CGPoint = .zero
    private var lastEmittedClickCount: Int = 0

    // Timers (scheduled on high-priority serial queue)
    private let timerQueue = DispatchQueue(label: "io.github.conradzn.snapdrag.timers", qos: .userInteractive)
    private var armedTimer: DispatchWorkItem?
    private var holdTimer: DispatchWorkItem?
    private var watchdogTimer: DispatchSourceTimer?

    // System interfaces
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var multitouchBridge: MultitouchBridge?
    private var iohidBridge: IOHIDTouchpadBridge?
    private var mtDeviceCount: Int = 0
    private var hidDeviceCount: Int = 0
    private var lastMTFrameTimestamp: Double = 0
    private var sleepObserver: NSObjectProtocol?

    // Callbacks to UI
    var onStatusChanged: ((DragEngineStatus) -> Void)?
    var onDeviceCountChanged: ((Int) -> Void)?
    var onDragCompleted: (() -> Void)?

    // Tuning constants (normalized trackpad units 0.0..1.0)
    private let tapMaxTrackpadMove: Float = 0.032
    private let maxDoubleTapTrackpadDist: Float = 0.17
    private let dragStartTrackpadMove: Float = 0.011

    init(config: DragConfig) {
        self.config = config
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
        if wasEnabled && !newConfig.isEnabled {
            actions.append(contentsOf: resetStateLocked(reason: .disabled))
        } else if !wasEnabled && newConfig.isEnabled {
            let status: DragEngineStatus = (eventTap != nil) ? .idle : .waitingForPermission
            actions.append(.statusChanged(status))
        }
        lock.unlock()
        execute(actions)
    }

    /// Starts Multitouch listener + CGEventTap. Returns true if CGEventTap succeeded
    /// (requires Accessibility permission).
    @discardableResult
    func start() -> Bool {
        if multitouchBridge == nil {
            let bridge = MultitouchBridge(
                onFrame: { [weak self] contacts, _ in
                    guard let self = self else { return }
                    self.lastMTFrameTimestamp = CACurrentMediaTime()
                    self.handleTouchFrame(contacts: contacts)
                },
                onDeviceCountChanged: { [weak self] count in
                    guard let self = self else { return }
                    self.lock.lock()
                    self.mtDeviceCount = count
                    let total = self.mtDeviceCount + self.hidDeviceCount
                    self.lock.unlock()
                    DispatchQueue.main.async {
                        self.onDeviceCountChanged?(total)
                    }
                }
            )
            multitouchBridge = bridge
            bridge.start()
        }

        // Companion IOHID Digitizer backend for non-Apple / OpenCore USB or raw HID touchpads
        if iohidBridge == nil {
            let hid = IOHIDTouchpadBridge(
                onFrame: { [weak self] contacts, _ in
                    guard let self = self else { return }
                    // Avoid duplicate frames if MultitouchSupport just reported active hardware touch
                    if (CACurrentMediaTime() - self.lastMTFrameTimestamp) < 0.15 {
                        return
                    }
                    self.handleTouchFrame(contacts: contacts)
                },
                onDeviceCountChanged: { [weak self] count in
                    guard let self = self else { return }
                    self.lock.lock()
                    self.hidDeviceCount = count
                    let total = self.mtDeviceCount + self.hidDeviceCount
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
            notifyStatus(.waitingForPermission)
            return false
        }

        startWatchdog()
        notifyStatus(config.isEnabled ? .idle : .disabled)
        return true
    }

    func stop() {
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

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: dragEngineEventTapCallback,
            userInfo: selfPtr
        ) else {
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
        if case .dragging(_, let clickState, _) = state {
            // Failsafe: if trackpad stops reporting frames mid-drag (e.g. Bluetooth disconnect),
            // release mouse button immediately so it can NEVER get stuck!
            if now - lastDragFrameTime > 0.35 {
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

    // MARK: - Multitouch Frame State Machine (~90-120 Hz)

    private func handleTouchFrame(contacts: [TouchContact]) {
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

        guard config.isEnabled, eventTap != nil else {
            if count == 0 { wasMultiTouchActive = false }
            return
        }

        if count >= 2 {
            wasMultiTouchActive = true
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

        case .touch1Down(let fingerID, let startX, let startY, let downTime, _):
            if count >= 2 || isPhysicalLeftButtonDown {
                state = .idle
            } else if count == 1 {
                let c = contacts[0]
                let moved = hypot(c.x - startX, c.y - startY)
                if c.identifier != fingerID || moved > tapMaxTrackpadMove || (now - downTime) > config.tapMaxDurationSeconds {
                    // Normal cursor movement or long touch, not a quick tap
                    state = .idle
                }
            } else {
                // count == 0 -> Finger lifted!
                wasMultiTouchActive = false
                if (now - downTime) <= config.tapMaxDurationSeconds && !isPhysicalLeftButtonDown {
                    let cursor = Self.queryCursorLocation()
                    lastKnownCursor = cursor
                    lastTapLiftTime = now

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
                // 2+ fingers (e.g. scroll or right-click right after a tap) -> flush Tap 1 immediately!
                cancelTimersLocked()
                state = .idle
                actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                actions.append(.statusChanged(.idle))
            } else if count == 1 {
                let c = contacts[0]
                let dt = now - liftTime
                let dist = hypot(c.x - tapX, c.y - tapY)
                if dt <= config.doubleTapWindowSeconds && dist <= maxDoubleTapTrackpadDist && !isPhysicalLeftButtonDown {
                    // Touch 2 landed right near Tap 1 within the double-tap window!
                    cancelArmedTimerLocked()
                    let currentCursor = Self.queryCursorLocation()
                    lastKnownCursor = currentCursor
                    // If cursor barely drifted since Tap 1, anchor drag start at exact Tap 1 pixel
                    let anchorCursor = (hypot(currentCursor.x - tapCursor.x, currentCursor.y - tapCursor.y) <= 4.0)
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
                    // Touch 2 landed far away (moving cursor from another part of pad) or expired -> flush Tap 1!
                    cancelTimersLocked()
                    state = .idle
                    actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                    actions.append(.statusChanged(.idle))
                }
            }

        case .touch2Pending(let fingerID, let startX, let startY, _, let startCursor, let priorClickCount):
            if count >= 2 {
                // Multi-touch started on Touch 2 -> cancel pending drag and flush Tap 1
                cancelTimersLocked()
                state = .idle
                actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                actions.append(.statusChanged(.idle))
            } else if count == 1 {
                let c = contacts[0]
                if c.identifier != fingerID {
                    cancelTimersLocked()
                    state = .idle
                    actions.append(contentsOf: flushDeferredTap1Locked(now: now, priorClickCount: priorClickCount))
                    actions.append(.statusChanged(.idle))
                } else {
                    let mtDist = hypot(c.x - startX, c.y - startY)
                    let curCursor = Self.queryCursorLocation()
                    lastKnownCursor = curCursor
                    let curDist = hypot(curCursor.x - startCursor.x, curCursor.y - startCursor.y)

                    if Double(curDist) >= config.dragStartDistancePt || mtDist >= dragStartTrackpadMove {
                        actions.append(contentsOf: engageDragLocked(
                            fingerID: fingerID,
                            startCursor: startCursor,
                            currentCursor: curCursor,
                            priorClickCount: priorClickCount,
                            now: now,
                            emitInitialDragMove: true
                        ))
                    }
                }
            } else {
                // count == 0 -> Touch 2 lifted quickly without moving -> DOUBLE-CLICK!
                wasMultiTouchActive = false
                cancelTimersLocked()
                state = .idle

                let flags = Self.currentModifierFlags()
                if config.preventAccidentalClick && (deferredTap1Click != nil || deferredTap1DownPending) {
                    let tap1 = deferredTap1Click ?? DeferredClick(location: startCursor, flags: flags)
                    deferredTap1Click = nil
                    deferredTap1DownPending = false

                    // Suppress macOS's duplicate native Tap 2 click arriving ~1-5ms later
                    suppressNativeTapClickUntil = now + 0.095
                    suppressNativeTapUpPending = false

                    let c1 = Int64(priorClickCount + 1)
                    let c2 = Int64(priorClickCount + 2)
                    lastEmittedClickTime = now
                    lastEmittedClickPos = startCursor
                    lastEmittedClickCount = Int(c2)

                    actions.append(.postClick(location: tap1.location, flags: tap1.flags, clickState: c1))
                    actions.append(.postClick(location: startCursor, flags: flags, clickState: c2))
                } else {
                    // Instant Click mode (or macOS Tap-to-Click off): macOS handles Tap 2 natively
                    lastEmittedClickTime = now
                    lastEmittedClickPos = startCursor
                    lastEmittedClickCount = priorClickCount + 2
                }
                actions.append(.statusChanged(.idle))
            }

        case .dragging(let fingerID, let clickState, let startTime):
            lastDragFrameTime = now
            let stillTouching = contacts.contains(where: { $0.identifier == fingerID })
            if !stillTouching {
                // ZERO-DELAY RELEASE! Finger left capacitive surface -> release mouse button NOW!
                if count == 0 {
                    wasMultiTouchActive = false
                }
                state = .idle
                let releasePos = Self.queryCursorLocation()
                lastKnownCursor = releasePos
                let flags = Self.currentModifierFlags()

                // Guard against macOS Tap-to-Click firing a phantom click after a very brief drag
                if (now - startTime) < 0.28 {
                    suppressNativeTapClickUntil = now + 0.095
                    suppressNativeTapUpPending = false
                }

                actions.append(.postMouseUp(location: releasePos, flags: flags, clickState: clickState))
                actions.append(.statusChanged(.idle))
                actions.append(.dragCompleted)
            }
        }
    }

    // MARK: - CGEventTap Handler

    fileprivate func handleCGEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // Auto-recover if macOS disables our tap due to system stall
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        // Fast-path: never intercept our own synthetic events (zero lock, zero recursion)
        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventTag {
            return Unmanaged.passUnretained(event)
        }

        let now = CACurrentMediaTime()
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
            case .dragging(_, let clickState, _):
                // Transform hardware mouseMoved into native leftMouseDragged in-place,
                // preserving exact HID acceleration, deltas, and modifier keys!
                event.type = .leftMouseDragged
                event.setIntegerValueField(.mouseEventButtonNumber, value: 0)
                event.setIntegerValueField(.mouseEventClickState, value: clickState)
                event.setDoubleValueField(.mouseEventPressure, value: 1.0)

            case .touch2Pending(let fingerID, _, _, _, let startCursor, let priorClickCount):
                let dist = hypot(loc.x - startCursor.x, loc.y - startCursor.y)
                if Double(dist) >= config.dragStartDistancePt {
                    // Sub-millisecond drag engagement right on the first crossing mouseMoved!
                    actions.append(contentsOf: engageDragLocked(
                        fingerID: fingerID,
                        startCursor: startCursor,
                        currentCursor: loc,
                        priorClickCount: priorClickCount,
                        now: now,
                        emitInitialDragMove: false
                    ))
                    // Transform THIS very event into the first leftMouseDragged!
                    if case .dragging(_, let dragClickState, _) = state {
                        event.type = .leftMouseDragged
                        event.setIntegerValueField(.mouseEventButtonNumber, value: 0)
                        event.setIntegerValueField(.mouseEventClickState, value: dragClickState)
                        event.setDoubleValueField(.mouseEventPressure, value: 1.0)
                    }
                }

            case .armedAfterTap1(_, _, _, _, let priorClickCount):
                // If cursor moves while no finger is touching the trackpad (e.g. external mouse),
                // immediately flush any deferred Tap 1 click at its original position!
                if activeContactCount == 0 && deferredTap1Click != nil {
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

            // Distinguish macOS Tap-to-Click (fires right after finger lifts, or within a few ms
            // even if Touch 2 already landed on an ultra-fast double tap) from physical Force Touch
            // clicks & external mouse clicks.
            let isUltraFastTap1InTouch2: Bool = {
                if case .touch2Pending(_, _, _, let t2Down, _, _) = state {
                    return (now - lastTapLiftTime) < 0.055 && (now - t2Down) < 0.035
                }
                return false
            }()
            let isLikelyTapToClick = (activeContactCount == 0 && (now - lastTapLiftTime) < 0.09)
                || (now < suppressNativeTapClickUntil && activeContactCount == 0)
                || isUltraFastTap1InTouch2

            if isLikelyTapToClick && now < suppressNativeTapClickUntil {
                suppressNativeTapUpPending = true
                swallowEvent = true
            } else if config.preventAccidentalClick && isLikelyTapToClick {
                switch state {
                case .armedAfterTap1, .touch2Pending:
                    // Buffer Tap 1 click until double-tap window resolves!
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
                // Real physical trackpad click or external mouse click
                if activeContactCount >= 1 {
                    isPhysicalLeftButtonDown = true
                }
                // Flush any deferred Tap 1 before the physical click proceeds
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
            // Immediately flush any buffered Tap 1 click BEFORE typing, scrolling, or right-clicking
            // so tapping a text field and immediately typing NEVER loses focus!
            actions.append(contentsOf: flushPendingTap1AndResetIfArmedLocked(now: now))

        default:
            break
        }

        lock.unlock()

        // Always post synthetic events OUTSIDE the lock!
        if !actions.isEmpty {
            execute(actions)
        }

        return swallowEvent ? nil : Unmanaged.passUnretained(event)
    }

    // MARK: - Timers & Helpers (Locked)

    private func engageDragLocked(
        fingerID: Int32,
        startCursor: CGPoint,
        currentCursor: CGPoint,
        priorClickCount: Int,
        now: Double,
        emitInitialDragMove: Bool
    ) -> [OutgoingAction] {
        cancelTimersLocked()
        // Discard Tap 1's buffered click completely — ZERO accidental link/button clicks!
        deferredTap1Click = nil
        deferredTap1DownPending = false

        let dragClickState: Int64 = (priorClickCount >= 1) ? Int64(min(priorClickCount + 1, 3)) : 1
        state = .dragging(fingerID: fingerID, clickState: dragClickState, startTime: now)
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
        lastEmittedClickCount = Int(clickState)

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
        case .dragging(_, let clickState, _):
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
        if case .touch2Pending(let fingerID, _, _, _, let startCursor, let priorClickCount) = state {
            holdTimer = nil
            if activeContactCount == 1 {
                actions.append(contentsOf: engageDragLocked(
                    fingerID: fingerID,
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
            case .postMouseDown(let loc, let flags, let clickState):
                postMouseEvent(type: .leftMouseDown, location: loc, flags: flags, clickState: clickState)
            case .postMouseDrag(let loc, let flags, let clickState):
                postMouseEvent(type: .leftMouseDragged, location: loc, flags: flags, clickState: clickState)
            case .postMouseUp(let loc, let flags, let clickState):
                postMouseEvent(type: .leftMouseUp, location: loc, flags: flags, clickState: clickState)
            case .statusChanged(let status):
                notifyStatus(status)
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
        event.post(tap: .cghidEventTap)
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
