import AppKit
import ApplicationServices
import Combine
import Foundation
import IOKit.hid
import ServiceManagement

@MainActor
final class MapperController: ObservableObject {
    @Published var isConnected = false
    @Published var inputPermissionGranted = false
    @Published var accessibilityGranted = AXIsProcessTrusted()
    @Published var mappings: [ButtonMapping]
    @Published var learningMappingID: UUID?
    @Published var recordingShortcutForID: UUID?
    @Published var confirmingMappingID: UUID?
    @Published var pendingShortcut: ShortcutBinding?
    @Published var selectedMappingID: UUID?
    @Published var lastLearnedAction: String?
    @Published var message: String?
    @Published var launchAtLogin = false

    @Published var agentThreads: [T3Thread?] = Array(repeating: nil, count: T3Slots.count)
    private var allThreads: [T3Thread] = []
    private var rotation = T3Rotation()
    private var lastDialTurn = Date.distantPast
    private var stick = StickTracker()
    private var scrollSpeed = 0.0
    private var scrollStarted = Date.distantPast
    private var scrollTimer: Timer?
    private var jumpTimer: Timer?
    private var pollTimer: Timer?
    private var pollCount = 0

    private let listener = HIDListener()
    private let shortcutCapture = ShortcutCapture()
    // v1 held the Codex Desktop layout. A new key gives every Mac the T3 Code one.
    private let mappingsKey = "buttonMappings.v3"
    private let mappingsKeyV2 = "buttonMappings.v2"

    init() {
        if let data = UserDefaults.standard.data(forKey: mappingsKey),
           let saved = try? JSONDecoder().decode([ButtonMapping].self, from: data),
           !saved.isEmpty
        {
            mappings = ButtonMapping.addingMissingDefaults(to: saved)
        } else if let data = UserDefaults.standard.data(forKey: mappingsKeyV2),
                  let saved = try? JSONDecoder().decode([ButtonMapping].self, from: data)
        {
            mappings = ButtonMapping.addingMissingDefaults(to: ButtonMapping.fromV2(saved))
        } else {
            mappings = ButtonMapping.defaults
        }

        listener.onConnectionChanged = { [weak self] connected in
            Task { @MainActor in
                self?.isConnected = connected
                if !connected {
                    self?.scroll(0)
                    self?.stick = StickTracker()
                }
                self?.updateLights()
            }
        }
        listener.onInput = { [weak self] input in
            Task { @MainActor in
                switch input {
                case .key(let action): self?.handle(action)
                case .stick(let angle, let distance): self?.handleStick(angle: angle, distance: distance)
                }
            }
        }
        shortcutCapture.onShortcut = { [weak self] shortcut in
            Task { @MainActor in
                self?.captured(shortcut)
            }
        }
        shortcutCapture.onCancel = { [weak self] in
            Task { @MainActor in
                self?.cancelEditing()
            }
        }

        let status = listener.start()
        inputPermissionGranted = status == kIOReturnSuccess
        accessibilityGranted = AXIsProcessTrusted()

        if #available(macOS 13.0, *) {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }

        pollT3()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollT3() }
        }
    }

    private func pollT3() {
        Task { [weak self] in
            let threads = await Task.detached { T3Store.threads() }.value ?? []
            guard let self else { return }
            let slots = T3Slots.assign(threads, previous: self.agentThreads.map { $0?.id })
            self.allThreads = threads
            self.rotation.observe(threads)
            self.pollCount += 1
            let changed = slots != self.agentThreads
            if changed { self.agentThreads = slots }
            // The periodic resend restores the lights after the device sleeps.
            if changed || self.pollCount % 15 == 0 { self.updateLights() }
        }
    }

    private func updateLights() {
        guard isConnected else { return }
        listener.send(method: "v.oai.thstatus", params: agentThreads.enumerated().map { index, thread in
            var light = thread?.status.light ?? ["c": 0, "b": 0, "e": 0, "s": 0]
            light["id"] = index
            return light
        })
    }

    /// The top two open their thread. The lower four press ⌘1 to ⌘4, whatever they show.
    func pressAgentKey(_ index: Int) {
        guard agentThreads.indices.contains(index) else { return }
        // A recording would take the ⌘1 for itself.
        if index >= T3Slots.workingCount, recordingShortcutForID != nil { return }
        jumpTimer?.invalidate()
        let thread = agentThreads[index]
        if let thread { rotation.jumped(to: thread.id, all: allThreads) }
        if index >= T3Slots.workingCount {
            jump(ShortcutBinding.sidebarChats[index - T3Slots.workingCount])
        } else if let thread {
            T3Store.open(thread.id)
        }
    }

    /// Brings T3 Code forward first if needed, and types once it is there.
    private func jump(_ shortcut: ShortcutBinding) {
        guard !T3Store.isFrontmost else { return tapInT3(shortcut) }
        T3Store.open()
        let deadline = Date().addingTimeInterval(2)
        jumpTimer = Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self, timer.isValid else { return }
                guard Date() < deadline, self.recordingShortcutForID == nil else { return timer.invalidate() }
                guard T3Store.isFrontmost else { return }
                timer.invalidate()
                self.tapInT3(shortcut)
            }
        }
    }

    private func openNextWaitingThread() {
        T3Store.open(rotation.forward(slots: agentThreads, all: allThreads)?.id)
    }

    private func openPreviousThread() {
        if let thread = rotation.back(all: allThreads) { T3Store.open(thread.id) }
    }

    /// A quick twist sends many ticks. One thread per 0.2 s keeps it controllable.
    private func turnDial(_ jump: () -> Void) {
        guard Date().timeIntervalSince(lastDialTurn) > 0.2 else { return }
        lastDialTurn = Date()
        jump()
    }

    private func handleStick(angle: Double, distance: Double) {
        guard selectedMappingID == nil, let event = stick.update(angle: angle, distance: distance) else { return }
        switch event {
        case .back: tapInT3(.back)
        case .forward: tapInT3(.forward)
        case .scroll(let speed): scroll(speed)
        }
    }

    private func scroll(_ speed: Double) {
        scrollSpeed = speed
        scrollStarted = Date()
        guard speed != 0 else {
            scrollTimer?.invalidate()
            scrollTimer = nil
            return
        }
        guard scrollTimer == nil else { return }
        guard T3Store.isFrontmost else { return T3Store.open() }
        // Scrolls go to whatever is at the event's location. Leave it at the pointer
        // when that is over T3 Code, so side panels scroll too.
        var target: CGPoint?
        if let frame = T3Store.windowFrame, let pointer = CGEvent(source: nil)?.location, !frame.contains(pointer) {
            target = CGPoint(x: frame.midX, y: frame.midY)
        }
        scrollTimer = Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.scrollTick(at: target) }
        }
    }

    private func scrollTick(at target: CGPoint?) {
        guard scrollTimer != nil else { return }
        // Backstop for a lost release: nothing heard from the stick for a while.
        if Date().timeIntervalSince(scrollStarted) > 8 { return scroll(0) }
        let pixels = Int32((-30 * scrollSpeed * abs(scrollSpeed)).rounded())
        guard pixels != 0, let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: pixels, wheel2: 0, wheel3: 0
        ) else { return }
        if let target { event.location = target }
        event.post(tap: .cghidEventTap)
    }

    /// Agent keys and the dial are fixed; the bottom keys go through `mappings`.
    private func handleT3(_ action: HIDAction) -> Bool {
        guard action.id.hasPrefix("AG") || action.id.hasPrefix("ENC") else { return false }
        guard action.pressed else { return true }
        switch action.id {
        case "ENC_CW": turnDial(openNextWaitingThread)
        case "ENC_CC": turnDial(openPreviousThread)
        case "ENC_CLK": tapInT3(.commandPalette)
        default:
            if let index = Int(action.id.dropFirst(2)) { pressAgentKey(index) }
        }
        return true
    }

    private func tapInT3(_ shortcut: ShortcutBinding) {
        guard T3Store.isFrontmost else { return T3Store.open() }
        send(shortcut, pressed: true)
        send(shortcut, pressed: false)
    }

    func beginMapping(_ mapping: ButtonMapping) {
        cancelEditing()
        selectedMappingID = mapping.id
        if mapping.actionID != nil {
            beginShortcutRecording(mapping)
            return
        }
        learningMappingID = mapping.id
        message = "Press this button on the Codex Micro."
    }

    func cancelLearning() {
        learningMappingID = nil
        if recordingShortcutForID == nil && confirmingMappingID == nil { message = nil }
    }

    func beginShortcutRecording(_ mapping: ButtonMapping) {
        shortcutCapture.stop()
        learningMappingID = nil
        recordingShortcutForID = mapping.id
        selectedMappingID = mapping.id
        confirmingMappingID = nil
        pendingShortcut = nil
        message = "Press the keyboard shortcut you want to assign."
        if !shortcutCapture.start() {
            recordingShortcutForID = nil
            message = "Shortcut capture needs Accessibility permission."
        }
    }

    func cancelShortcutRecording() {
        shortcutCapture.stop()
        recordingShortcutForID = nil
        if learningMappingID == nil && confirmingMappingID == nil { message = nil }
    }

    func cancelEditing() {
        shortcutCapture.stop()
        learningMappingID = nil
        recordingShortcutForID = nil
        confirmingMappingID = nil
        pendingShortcut = nil
        selectedMappingID = nil
        message = nil
    }

    func clearShortcut(_ mapping: ButtonMapping) {
        update(mapping.id) { $0.shortcut = nil }
        cancelEditing()
        message = "Mapping cleared."
    }

    func addMapping() {
        let number = mappings.count + 1
        mappings.append(ButtonMapping(
            id: UUID(),
            name: "Custom button \(number)",
            actionID: nil,
            shortcut: nil
        ))
        save()
    }

    func removeMapping(_ mapping: ButtonMapping) {
        guard mappings.count > 1 else { return }
        mappings.removeAll { $0.id == mapping.id }
        save()
    }

    func rename(_ mapping: ButtonMapping, to name: String) {
        update(mapping.id) { $0.name = name.isEmpty ? "Custom button" : name }
    }

    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        accessibilityGranted = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    func openInputMonitoringSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }

    func openAccessibilitySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    func refreshPermissions() {
        accessibilityGranted = AXIsProcessTrusted()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard #available(macOS 13.0, *) else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            message = "Could not update launch at login: \(error.localizedDescription)"
        }
    }

    private func handle(_ action: HIDAction) {
        if handleT3(action) { return }

        if let mappingID = learningMappingID, action.pressed {
            for index in mappings.indices
            where mappings[index].id != mappingID && mappings[index].actionID == action.id
            {
                mappings[index].actionID = nil
            }
            update(mappingID) { $0.actionID = action.id }
            lastLearnedAction = action.id
            learningMappingID = nil
            if let mapping = mappings.first(where: { $0.id == mappingID }) {
                beginShortcutRecording(mapping)
            }
            return
        }

        if let mappingID = confirmingMappingID,
           let mapping = mappings.first(where: { $0.id == mappingID }),
           mapping.actionID == action.id,
           action.pressed,
           let shortcut = pendingShortcut
        {
            update(mappingID) {
                $0.shortcut = shortcut
                $0.t3Only = nil
            }
            cancelEditing()
            message = "Saved \(shortcut.displayName)."
            return
        }

        if selectedMappingID != nil { return }

        guard let mapping = mappings.first(where: { $0.actionID == action.id }) else { return }
        guard let shortcut = mapping.shortcut else {
            if mapping.id == ButtonMapping.codex.id, action.pressed { openNextWaitingThread() }
            return
        }

        if mapping.t3Only == true {
            if action.pressed { tapInT3(shortcut) }
        } else {
            send(shortcut, pressed: action.pressed)
        }
    }

    private func captured(_ shortcut: ShortcutBinding) {
        guard let mappingID = recordingShortcutForID else { return }
        recordingShortcutForID = nil
        pendingShortcut = shortcut
        confirmingMappingID = mappingID
        message = "\(shortcut.displayName) captured. Press the physical Micro button to save."
    }

    private func send(_ shortcut: ShortcutBinding, pressed: Bool) {
        accessibilityGranted = AXIsProcessTrusted()
        guard let event = CGEvent(
            keyboardEventSource: nil,
            virtualKey: CGKeyCode(shortcut.keyCode),
            keyDown: pressed
        ) else { return }
        event.flags = shortcut.flags(pressed: pressed)
        event.post(tap: .cghidEventTap)
    }

    private func update(_ id: UUID, change: (inout ButtonMapping) -> Void) {
        guard let index = mappings.firstIndex(where: { $0.id == id }) else { return }
        change(&mappings[index])
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(mappings) else { return }
        UserDefaults.standard.set(data, forKey: mappingsKey)
    }
}
