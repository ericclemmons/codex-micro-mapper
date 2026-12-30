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
        .frame(width: 440, height: 560, alignment: .top)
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

    private var deviceFace: some View {
        VStack(spacing: 0) {
            HStack {
                Text("CODEX MICRO")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.68))
                Spacer()
                Circle().fill(.black.opacity(0.7)).frame(width: 7, height: 7)
            }
            .padding(.bottom, 9)

            Grid(horizontalSpacing: 7, verticalSpacing: 7) {
                GridRow {
                    knob
                    agentKey(0)
                    agentKey(1)
                    analogStick
                }
                GridRow {
                    agentKey(2)
                    agentKey(3)
                    agentKey(4)
                    agentKey(5)
                }
                GridRow {
                    mappingKey(mapping(.browser), icon: "globe")
                    mappingKey(mapping(.terminal), icon: "terminal")
                    mappingKey(mapping(.settle), icon: "paintbrush")
                    mappingKey(mapping(.newThread), icon: "square.and.pencil")
                }
                GridRow {
                    statusLights
                    mappingKey(mapping(.microphone), icon: "mic.fill").gridCellColumns(2)
                    mappingKey(mapping(.codex), icon: mapping(.codex).shortcut == nil ? "brain.head.profile" : "return")
                }
            }

            Text("LET'S BUILD")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.42))
                .padding(.top, 9)
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Color(white: 0.96), Color(white: 0.79)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(.white.opacity(0.75), lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
    }

    private var knob: some View {
        ZStack {
            Circle().fill(Color(white: 0.76))
            Circle()
                .trim(from: 0.08, to: 0.70)
                .stroke(.black.opacity(0.7), style: StrokeStyle(lineWidth: 11, lineCap: .round))
                .rotationEffect(.degrees(45))
                .padding(9)
        }
        .frame(height: 58)
        .help("Turn: next waiting thread, or back to the previous one. Press: command palette")
        .blockedCursor()
    }

    private var analogStick: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.08))
            Circle().fill(Color(white: 0.10)).padding(10)
            Image(systemName: "xmark").foregroundStyle(.gray.opacity(0.6))
        }
        .frame(height: 58)
        .help("Up and down: scroll. Left and right: back and forward")
        .blockedCursor()
    }

    private func agentKey(_ index: Int) -> some View {
        let thread = controller.agentThreads[index]
        let color = agentColor(thread?.status)
        return Button {
            if let thread { controller.openThread(thread) }
        } label: {
            Text(thread?.title ?? "—")
                .font(.system(size: 8, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .foregroundStyle(.black.opacity(0.8))
                .padding(6)
                .frame(maxWidth: .infinity, minHeight: 58, maxHeight: 58)
                .background(color.opacity(0.55).gradient, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.8), lineWidth: 2))
                .shadow(color: color.opacity(0.75), radius: thread?.status == .idle ? 0 : 7)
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

    private var statusLights: some View {
        HStack(spacing: 4) {
            VStack(spacing: 4) {
                Circle().fill(.blue).frame(width: 5, height: 5)
                Circle().fill(.yellow).frame(width: 5, height: 5)
                Circle().fill(.green).frame(width: 5, height: 5)
            }
            Circle().fill(.black.opacity(0.82)).frame(width: 25, height: 25)
        }
        .frame(maxWidth: .infinity, minHeight: 54)
        .help("Device status")
        .blockedCursor()
    }

    private func mappingKey(_ mapping: ButtonMapping, icon: String) -> some View {
        Button {
            if controller.selectedMappingID == mapping.id {
                controller.cancelEditing()
            } else {
                controller.beginMapping(mapping)
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .medium))
                Text(mappingLabel(mapping))
                    .font(.system(
                        size: mapping.id == ButtonMapping.microphone.id ? 10 : 8,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.black.opacity(0.82))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                controller.selectedMappingID == mapping.id
                    ? AnyShapeStyle(Color.purple.opacity(0.42).gradient)
                    : AnyShapeStyle(keySurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(controller.selectedMappingID == mapping.id ? .purple : .white.opacity(0.8), lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .pointingCursor()
        .help("Click to change the \(mapping.name.lowercased()) shortcut")
    }

    private func mappingLabel(_ mapping: ButtonMapping) -> String {
        if controller.learningMappingID == mapping.id { return "PRESS \(mapping.name.uppercased())" }
        if controller.recordingShortcutForID == mapping.id { return "PRESS SHORTCUT" }
        if controller.confirmingMappingID == mapping.id { return "PRESS \(mapping.name.uppercased()) TO SAVE" }
        if let shortcut = mapping.shortcut {
            return mapping.t3Only == true
                ? "\(mapping.name.uppercased()) \(shortcut.displayName)" : shortcut.displayName
        }
        return mapping.id == ButtonMapping.codex.id ? "NEXT THREAD" : "PASS-THROUGH"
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

    private var keySurface: some ShapeStyle {
        LinearGradient(
            colors: [.white, Color(white: 0.82)],
            startPoint: .top,
            endPoint: .bottom
        )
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
