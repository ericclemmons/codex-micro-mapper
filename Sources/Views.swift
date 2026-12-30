import AppKit
import SwiftUI

struct MapperView: View {
    @ObservedObject var controller: MapperController

    private func mapping(_ defaultMapping: ButtonMapping) -> ButtonMapping {
        controller.mappings.first(where: { $0.id == defaultMapping.id }) ?? defaultMapping
    }

    private var selectedMapping: ButtonMapping? {
        controller.mappings.first { $0.id == controller.selectedMappingID }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: 14) {
                compactStatus
                deviceFace
                instructionCard
            }
            .padding(16)
        }
        .frame(width: 440, height: 660, alignment: .top)
        .background(appBackground)
        .environment(\.colorScheme, .light)
        .onAppear { controller.refreshPermissions() }
    }

    private var header: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.purple.gradient)
                    .frame(width: 38, height: 38)
                Image(systemName: "command")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Codex Micro Mapper").font(.headline)
                Text(controller.isConnected ? "Micro connected" : "Waiting for Codex Micro")
                    .font(.caption)
                    .foregroundStyle(controller.isConnected ? .green : .secondary)
            }
            Spacer()
            Button { NSApplication.shared.terminate(nil) } label: {
                Image(systemName: "power")
            }
            .buttonStyle(.plain)
            .help("Quit Mapper")
        }
        .padding(14)
        .background(appBackground)
    }

    private var compactStatus: some View {
        HStack(spacing: 12) {
            permissionBadge("Input", granted: controller.inputPermissionGranted) {
                controller.openInputMonitoringSettings()
            }
            permissionBadge("Accessibility", granted: controller.accessibilityGranted) {
                controller.requestAccessibility()
                if !controller.accessibilityGranted { controller.openAccessibilitySettings() }
            }
            Spacer()
            Toggle("Login", isOn: Binding(
                get: { controller.launchAtLogin },
                set: controller.setLaunchAtLogin
            ))
            .toggleStyle(.switch)
            .controlSize(.small)
            .help("Launch at login")
        }
        .padding(.horizontal, 4)
    }

    private func permissionBadge(
        _ label: String,
        granted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(label, systemImage: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.caption.weight(.medium))
                .foregroundStyle(granted ? .green : .orange)
        }
        .buttonStyle(.plain)
        .help(granted ? "Permission granted" : "Open System Settings")
    }

    /// The Micro as it looks on the desk, seen from above. Measured from a photo.
    private var deviceFace: some View {
        ZStack {
            MicroCase()
            Grid(horizontalSpacing: 5, verticalSpacing: 5) {
                GridRow {
                    MicroKnob()
                        .help("Turn: next waiting thread, or back to the previous one. Press: command palette")
                        .blockedCursor()
                    agentKey(0)
                    agentKey(1)
                    MicroStick()
                        .help("Up and down: scroll. Left and right: back and forward")
                        .blockedCursor()
                }
                GridRow {
                    agentKey(2)
                    agentKey(3)
                    agentKey(4)
                    agentKey(5)
                }
                GridRow {
                    mappingKey(mapping(.browser), cap: "grid")
                    mappingKey(mapping(.terminal), cap: "terminal")
                    mappingKey(mapping(.settle), cap: "brush")
                    mappingKey(mapping(.newThread), cap: "pencil")
                }
                GridRow {
                    MicroSensor().help("Device status").blockedCursor()
                    mappingKey(mapping(.microphone), cap: "mic", width: 2 * MicroCase.key + 5).gridCellColumns(2)
                    mappingKey(mapping(.codex), cap: "send")
                }
            }
        }
        .frame(width: MicroCase.size, height: MicroCase.size)
    }

    private func agentKey(_ index: Int) -> some View {
        let thread = controller.agentThreads[index]
        return Button {
            if let thread { controller.openThread(thread) }
        } label: {
            Text(thread?.title ?? "")
                .font(.system(size: 9, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .foregroundStyle(.black.opacity(0.78))
                .padding(7)
                .frame(width: MicroCase.key, height: MicroCase.key)
                .background(FrostedCap(glow: agentColor(thread?.status), lit: thread.map { $0.status != .idle } ?? false))
        }
        .buttonStyle(.plain)
        .pointingCursor()
        .help(thread.map { "\($0.title) (\($0.status.rawValue))" } ?? "No thread")
    }

    private func agentColor(_ status: T3Status?) -> Color {
        switch status {
        case .needsYou: return .orange
        case .failed: return .red
        case .unread: return .green
        case .working: return .blue
        case .idle: return .white
        case nil: return .gray
        }
    }

    private func mappingKey(_ mapping: ButtonMapping, cap: String, width: CGFloat = MicroCase.key) -> some View {
        let selected = controller.selectedMappingID == mapping.id
        return Button {
            if selected {
                controller.cancelEditing()
            } else {
                controller.beginMapping(mapping)
            }
        } label: {
            ZStack {
                WhiteCap(selected: selected)
                CapIcon(name: cap).frame(width: 23, height: 23).offset(y: -5)
                Text(mappingLabel(mapping))
                    .font(.system(size: 7.5, weight: .medium))
                    .foregroundStyle(.black.opacity(0.55))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 7)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 9)
            }
            .frame(width: width, height: MicroCase.key)
        }
        .buttonStyle(.plain)
        .pointingCursor()
        .help("Click to change the \(mapping.name.lowercased()) shortcut")
    }

    private func mappingLabel(_ mapping: ButtonMapping) -> String {
        if controller.learningMappingID == mapping.id { return "Press \(mapping.name)" }
        if controller.recordingShortcutForID == mapping.id { return "Press shortcut" }
        if controller.confirmingMappingID == mapping.id { return "Press to save" }
        if let shortcut = mapping.shortcut {
            if shortcut == .holdOption { return "Hold to talk ⌥" }
            return mapping.t3Only == true ? "\(mapping.name) \(shortcut.displayName)" : shortcut.displayName
        }
        return mapping.id == ButtonMapping.codex.id ? "Next thread" : "Nothing"
    }

    private var instructionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: instructionIcon)
                    .font(.title3)
                    .foregroundStyle(.purple)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(instructionTitle).font(.subheadline.weight(.semibold))
                    Text(instructionText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if let selectedMapping {
                HStack {
                    if selectedMapping.shortcut != nil {
                        Button("Clear mapping") { controller.clearShortcut(selectedMapping) }
                            .buttonStyle(.plain)
                            .foregroundStyle(.red)
                    }
                    Spacer()
                    Button("Cancel") { controller.cancelEditing() }
                }
                .font(.caption)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(appBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.08)))
    }

    private var instructionIcon: String {
        if controller.learningMappingID != nil { return "dot.radiowaves.left.and.right" }
        if controller.recordingShortcutForID != nil { return "keyboard" }
        if controller.confirmingMappingID != nil { return "checkmark.circle" }
        if controller.message != nil { return "checkmark.circle.fill" }
        return "hand.tap"
    }

    private var instructionTitle: String {
        if controller.learningMappingID != nil { return "Identify the Micro button" }
        if controller.recordingShortcutForID != nil { return "Record a shortcut" }
        if controller.confirmingMappingID != nil { return "Confirm on the Micro" }
        if controller.message != nil { return "Mapping updated" }
        return "Click a mappable key"
    }

    private var instructionText: String {
        controller.message ?? "Then press a keyboard shortcut and press the same physical button to save."
    }

    private var appBackground: Color {
        Color(red: 245.0 / 255.0, green: 245.0 / 255.0, blue: 245.0 / 255.0)
    }
}

private extension View {
    func pointingCursor() -> some View {
        onHover { hovering in
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }

    func blockedCursor() -> some View {
        onHover { hovering in
            if hovering { NSCursor.operationNotAllowed.push() } else { NSCursor.pop() }
        }
    }
}
