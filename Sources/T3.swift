import AppKit
import Foundation
import SQLite3

enum T3Status: String {
    case needsYou, failed, unread, working, idle

    /// Lower sorts first when filling the live agent keys.
    var urgency: Int {
        switch self {
        case .needsYou: return 0
        case .failed: return 1
        case .unread: return 2
        case .working: return 3
        case .idle: return 4
        }
    }

    /// `c` color, `b` brightness, `e` effect (1 solid, 6 shallow breath), `s` speed.
    var light: [String: Any] {
        switch self {
        case .needsYou: return ["c": 0xFF7A00, "b": 1.0, "e": 6, "s": 0.5]
        case .failed: return ["c": 0xFF0000, "b": 1.0, "e": 1, "s": 0]
        case .unread: return ["c": 0x00FF40, "b": 0.75, "e": 1, "s": 0]
        case .working: return ["c": 0x0060FF, "b": 0.75, "e": 6, "s": 0.25]
        case .idle: return ["c": 0xFFFFFF, "b": 0.125, "e": 1, "s": 0]
        }
    }
}

struct T3Thread: Equatable {
    var id: String
    var title: String
    /// Position in the sidebar's Pinned section, or nil when not pinned.
    var pinOrder: String?
    var status: T3Status
    var visitedAt: String
}

enum T3Slots {
    static let pinnedCount = 2
    static let count = 6

    /// Keys 0-1: the top two pinned threads, in sidebar order. Keys 2-5: the most
    /// recently visited of the rest. A thread keeps its key while it still
    /// qualifies, so keys never move under a finger.
    static func assign(_ threads: [T3Thread], previous: [String?]) -> [T3Thread?] {
        let pinned = threads.filter { $0.pinOrder != nil }
            .sorted { ($0.pinOrder ?? "", $0.id) < ($1.pinOrder ?? "", $1.id) }
        let recent = threads.filter { $0.pinOrder == nil }.sorted { $0.visitedAt > $1.visitedAt }
        let previous = previous.count == count ? previous : Array(repeating: nil, count: count)
        // Pinned keys mirror the sidebar exactly; only the recent ones are sticky.
        return (0..<pinnedCount).map { $0 < pinned.count ? pinned[$0] : nil }
            + place(Array(recent.prefix(count - pinnedCount)), in: Array(previous[pinnedCount...]))
    }

    private static func place(_ chosen: [T3Thread], in previous: [String?]) -> [T3Thread?] {
        var slots = previous.map { id in chosen.first { $0.id == id } }
        for thread in chosen where !slots.contains(where: { $0?.id == thread.id }) {
            if let free = slots.firstIndex(where: { $0 == nil }) { slots[free] = thread }
        }
        return slots
    }
}

/// Picks the thread the "next" key jumps to. Unvisited work comes first, most
/// urgent first; after that it rotates, least recently jumped to first.
struct T3Rotation {
    private var jumps: [String: Int] = [:]
    private var statuses: [String: T3Status] = [:]
    private var counter = 0
    private var last: String?
    /// Jumps so far, so the dial can retrace them.
    private var history: [String] = []
    private var position = 0

    /// A thread whose status changed counts as new again.
    mutating func observe(_ threads: [T3Thread]) {
        for thread in threads where statuses[thread.id] != thread.status { jumps[thread.id] = nil }
        statuses = Dictionary(threads.map { ($0.id, $0.status) }, uniquingKeysWith: { $1 })
    }

    /// Records a jump, dropping anything the dial had stepped back over.
    mutating func jumped(to id: String, all: [T3Thread]) {
        if history.isEmpty, let open = all.max(by: { $0.visitedAt < $1.visitedAt })?.id { history = [open] }
        history = Array(history.prefix(position + 1).suffix(50))
        if history.last != id { history.append(id) }
        position = history.count - 1
        mark(id)
    }

    /// Retraces forward if the dial went back, otherwise finds the next waiting thread.
    mutating func forward(slots: [T3Thread?], all: [T3Thread]) -> T3Thread? {
        while position + 1 < history.count {
            position += 1
            if let thread = all.first(where: { $0.id == history[position] }) {
                mark(thread.id)
                return thread
            }
        }
        guard let thread = next(slots: slots, all: all) else { return nil }
        jumped(to: thread.id, all: all)
        return thread
    }

    mutating func back(all: [T3Thread]) -> T3Thread? {
        while position > 0 {
            position -= 1
            if let thread = all.first(where: { $0.id == history[position] }) {
                mark(thread.id)
                return thread
            }
        }
        return nil
    }

    private mutating func mark(_ id: String) {
        counter += 1
        jumps[id] = counter
        last = id
    }

    /// Considers the six keys, plus any other thread that is asking a question.
    func next(slots: [T3Thread?], all: [T3Thread]) -> T3Thread? {
        let keys = slots.compactMap { $0 }
        let waiting = keys.filter { $0.status != .idle }
            + all.filter { thread in thread.status == .needsYou && !keys.contains { $0.id == thread.id } }
        let open = all.max { $0.visitedAt < $1.visitedAt }?.id
        let elsewhere = waiting.filter { $0.id != last && $0.id != open }
        return (elsewhere.isEmpty ? waiting : elsewhere).min {
            (jumps[$0.id] ?? 0, $0.status.urgency) < (jumps[$1.id] ?? 0, $1.status.urgency)
        }
    }
}

/// Reads T3 Code's local state database. Read-only; the schema is private to T3
/// Code, so an update can break this. Failure means "no threads", never a write.
final class T3Store {
    static let bundleID = "com.t3tools.t3code"
    private static let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".t3/userdata")

    static func threads() -> [T3Thread]? {
        var db: OpaquePointer?
        let path = directory.appendingPathComponent("statev2.sqlite").path
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return nil }
        sqlite3_busy_timeout(db, 200)

        let sql = """
        SELECT t.thread_id, t.title,
          CASE WHEN t.payload_json->>'$.pinnedAt' IS NOT NULL
            THEN COALESCE(t.payload_json->>'$.pinOrderKey', '~' || (t.payload_json->>'$.pinnedAt')) END,
          EXISTS (SELECT 1 FROM orchestration_v2_projection_runtime_requests q
                  WHERE q.thread_id = t.thread_id AND q.status = 'pending'),
          COALESCE(r.status, ''),
          COALESCE(r.completed_at > COALESCE(t.payload_json->>'$.lastVisitedAt', ''), 0),
          COALESCE(t.payload_json->>'$.lastVisitedAt', '')
        FROM orchestration_v2_projection_threads t
        LEFT JOIN orchestration_v2_projection_runs r ON r.thread_id = t.thread_id
          AND r.ordinal = (SELECT MAX(ordinal) FROM orchestration_v2_projection_runs
                           WHERE thread_id = t.thread_id)
        WHERE t.deleted_at IS NULL AND t.archived_at IS NULL
          AND t.payload_json->>'$.lineage.relationshipToParent' IS NULL
          AND t.payload_json->>'$.settledAt' IS NULL
          AND COALESCE(t.payload_json->>'$.snoozedUntil', '') < strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
          -- Skip workers that agents spawned, until you open one yourself. T3 stamps
          -- a thread as visited when it is created, hence the margin.
          AND (t.payload_json->>'$.createdBy' = 'user'
            OR t.payload_json->>'$.pinnedAt' IS NOT NULL
            OR (julianday(t.payload_json->>'$.lastVisitedAt') - julianday(t.created_at)) * 86400 > 5
            OR EXISTS (SELECT 1 FROM orchestration_v2_projection_runtime_requests q
                       WHERE q.thread_id = t.thread_id AND q.status = 'pending'))
        """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return nil }

        func text(_ column: Int32) -> String {
            sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
        }
        var threads: [T3Thread] = []
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { return threads }
            guard step == SQLITE_ROW else { return nil }
            let status: T3Status
            if sqlite3_column_int(statement, 3) != 0 {
                status = .needsYou
            } else if ["queued", "preparing", "starting", "running", "waiting"].contains(text(4)) {
                status = .working
            } else if sqlite3_column_int(statement, 5) != 0 {
                status = text(4) == "failed" ? .failed : .unread
            } else {
                status = .idle
            }
            threads.append(T3Thread(
                id: text(0),
                title: text(1),
                pinOrder: sqlite3_column_type(statement, 2) == SQLITE_NULL ? nil : text(2),
                status: status,
                visitedAt: text(6)
            ))
        }
    }

    static func link(to threadID: String) -> URL? {
        let file = directory.appendingPathComponent("environment-id")
        guard let environment = try? String(contentsOf: file, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
            let encoded = threadID.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(["-", "_"]))
        else { return nil }
        return URL(string: "t3code://threads/\(environment)/\(encoded)")
    }

    static var isFrontmost: Bool {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleID
    }

    /// Frontmost T3 Code window, in global top-left coordinates.
    static var windowFrame: CGRect? {
        let pids = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).map(\.processIdentifier)
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        return windows.first {
            pids.contains($0[kCGWindowOwnerPID as String] as? pid_t ?? 0) && $0[kCGWindowLayer as String] as? Int == 0
        }.flatMap { $0[kCGWindowBounds as String] as? NSDictionary }
            .flatMap { CGRect(dictionaryRepresentation: $0) }
    }

    static func open(_ threadID: String? = nil) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        if let threadID, let url = link(to: threadID) {
            NSWorkspace.shared.open([url], withApplicationAt: app, configuration: configuration)
        } else {
            NSWorkspace.shared.openApplication(at: app, configuration: configuration)
        }
    }
}
