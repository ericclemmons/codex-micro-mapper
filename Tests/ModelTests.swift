import Foundation

@main
enum ModelTests {
    static func main() {
        func parse(_ report: [UInt8]) -> HIDAction? {
            var decoder = HIDDecoder()
            guard case .key(let action) = decoder.feed(report).first else { return nil }
            return action
        }

        let press = [0x06, 0x02, 0x2d] + Array(#"{"m":"v.oai.hid","p":{"k":"ACT10","act":1}}"#.utf8) + [0x0d, 0x0a, 0x7d]
        precondition(parse(press) == HIDAction(id: "ACT10", pressed: true))

        let release = [0x06, 0x02, 0x2d] + Array(#"{"m":"v.oai.hid","p":{"k":"ACT10","act":0}}"#.utf8) + [0x0d, 0x0a]
        precondition(parse(release) == HIDAction(id: "ACT10", pressed: false))

        let unrelated = Array(#"{"m":"other","p":{"k":"ACT10","act":1}}"#.utf8)
        precondition(parse(unrelated) == nil)

        precondition(ShortcutBinding.hyperSpace.displayName == "✦Space")

        let controlA = ShortcutBinding(keyCode: 0, modifiers: 1 << 18)
        precondition(controlA.displayName == "⌃A")

        let raycastHyperSpace = ShortcutBinding(
            keyCode: 49,
            modifiers: (1 << 17) | (1 << 18) | (1 << 19) | (1 << 20)
        )
        precondition(raycastHyperSpace.displayName == "✦Space")

        precondition(ShortcutBinding.holdOption.flags(pressed: true).contains(.maskAlternate))
        precondition(ShortcutBinding.holdOption.flags(pressed: false).isEmpty)

        let legacyMappings = [ButtonMapping.microphone]
        let migratedMappings = ButtonMapping.addingMissingDefaults(to: legacyMappings)
        precondition(migratedMappings.count == 6)
        precondition(migratedMappings.first == .microphone)
        precondition(Set(migratedMappings.map(\.id)).count == 6)
        precondition(migratedMappings.contains(.browser))
        precondition(migratedMappings.contains(.terminal))
        precondition(migratedMappings.contains(.settle))
        precondition(migratedMappings.contains(.newThread))
        precondition(migratedMappings.contains(.codex))

        precondition(ButtonMapping.codex.shortcut?.displayName == "Return")
        var oldCodex = ButtonMapping.codex
        oldCodex.shortcut = nil
        precondition(ButtonMapping.fromV2([.microphone, oldCodex]) == [.microphone, .codex])

        var customizedCodex = ButtonMapping.codex
        customizedCodex.actionID = "ACT11"
        customizedCodex.shortcut = controlA
        precondition(ButtonMapping.fromV2([customizedCodex]) == [customizedCodex])
        let currentMappings = [.microphone, customizedCodex]
        let mergedMappings = ButtonMapping.addingMissingDefaults(to: currentMappings)
        precondition(mergedMappings.first(where: { $0.id == customizedCodex.id }) == customizedCodex)

        let agent = Array(#"{"m":"v.oai.hid","p":{"k":"AG03","act":1,"ag":3}}"#.utf8) + [0x0d, 0x0a]
        precondition(parse(agent) == HIDAction(id: "AG03", pressed: true))
        let tick = Array(#"{"m":"v.oai.hid","p":{"k":"ENC_CW","act":2}}"#.utf8) + [0x0d, 0x0a]
        precondition(parse(tick) == HIDAction(id: "ENC_CW", pressed: true))

        // A stick message longer than one report arrives in two pieces.
        let stickJSON = Data(#"{"m":"v.oai.rad","p":{"a":0.7512345678901234,"d":0.98765432109876}}"#.utf8)
        for bluetooth in [true, false] {
            var decoder = HIDDecoder()
            let inputs = HIDPayloadParser.frame(stickJSON, bluetooth: bluetooth).flatMap { decoder.feed($0) }
            precondition(inputs == [.stick(angle: 0.7512345678901234, distance: 0.98765432109876)])
            let rest = HIDPayloadParser.frame(Data(#"{"m":"v.oai.rad","p":{"a":0,"d":0}}"#.utf8), bluetooth: bluetooth)
            precondition(rest.flatMap { decoder.feed($0) } == [.stick(angle: 0, distance: 0)])
        }

        var stick = StickTracker()
        precondition(stick.update(angle: 0, distance: 0.3) == nil)
        precondition(stick.update(angle: 0, distance: 0.8) == .forward)
        precondition(stick.update(angle: 0.5, distance: 1) == nil)
        precondition(stick.update(angle: 0, distance: 0) == nil)
        precondition(stick.update(angle: 0.5, distance: 0.8) == .back)
        precondition(stick.update(angle: 0, distance: 0) == nil)
        guard case .scroll(let up) = stick.update(angle: 0.75, distance: 1), up < -0.99 else { fatalError("up") }
        guard case .scroll = stick.update(angle: 0, distance: 1) else { fatalError("axis lock") }
        precondition(stick.update(angle: 0, distance: 0) == .scroll(0))

        let usb = HIDPayloadParser.frame(Data(repeating: 0x41, count: 70), bluetooth: false)
        precondition(usb.map(\.count) == [63, 63] && usb[0][..<2] == [0x02, 61] && usb[1][..<2] == [0x02, 11])
        let ble = HIDPayloadParser.frame(Data(repeating: 0x41, count: 70), bluetooth: true)
        precondition(ble.map(\.count) == [64, 64] && ble[0][..<3] == [0x06, 0x02, 61])

        func thread(_ id: String, _ status: T3Status, pin: String? = nil, at visited: String) -> T3Thread {
            T3Thread(id: id, title: id, pinOrder: pin, status: status, visitedAt: visited, returnedAt: visited)
        }
        let pins = [
            thread("p3", .unread, pin: "n", at: "9"),
            thread("p1", .idle, pin: "e", at: "1"),
            thread("p2", .idle, pin: "g", at: "2"),
        ]
        let first = T3Slots.assign(pins + [
            thread("a", .idle, at: "3"), thread("b", .working, at: "4"), thread("c", .needsYou, at: "5"),
            thread("d", .idle, at: "6"), thread("old", .unread, at: "0"),
        ], previous: [])
        precondition(first.map { $0?.id } == ["b", nil, "p1", "p2", "p3", "d"])

        // The top row shows working threads; the second row mirrors the current
        // first four sidebar threads.
        let second = T3Slots.assign(pins + [
            thread("a", .idle, at: "8"), thread("b", .idle, at: "4"),
            thread("d", .idle, at: "6"), thread("e", .working, at: "7"),
        ], previous: first.map { $0?.id })
        precondition(second.map { $0?.id } == ["e", nil, "p1", "p2", "p3", "a"])

        let workingOnTop = T3Slots.assign([
            thread("work", .working, at: "9"), thread("ask", .needsYou, at: "8"),
            thread("done", .unread, at: "7"), thread("idle", .idle, at: "6"),
        ], previous: [])
        precondition(workingOnTop.map { $0?.id } == ["work", nil, "ask", "done", "idle", nil])

        precondition(ShortcutBinding.sidebarChats.map(\.displayName) == ["⌘1", "⌘2", "⌘3", "⌘4"])

        // Repeated presses visit everything waiting, not just the most urgent two.
        var rotation = T3Rotation()
        var live = [
            thread("home", .idle, at: "9"), thread("ask", .needsYou, at: "1"),
            thread("done", .unread, at: "2"), thread("busy", .working, at: "3"),
        ]
        var visited: [String] = []
        for step in 0..<5 {
            rotation.observe(live)
            guard let next = rotation.forward(slots: Array(live.prefix(1)) + [live[2], live[3]], all: live) else { break }
            visited.append(next.id)
            let index = live.firstIndex { $0.id == next.id }!
            live[index].visitedAt = "9\(step)"
            if live[index].status == .unread { live[index].status = .idle }
        }
        precondition(visited == ["ask", "done", "busy", "ask", "busy"], "\(visited)")

        // The dial retraces those jumps to where you started, then forward again.
        let back = (0..<6).map { _ in rotation.back(all: live)?.id }
        precondition(back == ["ask", "busy", "done", "ask", "home", nil], "\(back)")
        precondition(rotation.forward(slots: [], all: live)?.id == "ask")

        print("Model tests passed")

        if CommandLine.arguments.contains("--live") {
            let start = Date()
            guard let threads = T3Store.threads() else { fatalError("Could not read T3 Code state") }
            print("\(threads.count) threads in \(Int(Date().timeIntervalSince(start) * 1000)) ms")
            for (index, thread) in T3Slots.assign(threads, previous: []).enumerated() {
                print("AG0\(index)", thread.map { "\($0.status.rawValue)\t\($0.title)\t\(T3Store.link(to: $0.id)?.absoluteString ?? "")" } ?? "-")
            }
        }
    }
}
