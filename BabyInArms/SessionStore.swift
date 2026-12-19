import BabyInArmsCore
import Foundation

/// Plain JSON files in the app's own folder. Nothing leaves the phone.
struct SessionStore {
    private let folder = URL.applicationSupportDirectory
    private var sessionsURL: URL { folder.appending(path: "sessions.json") }
    private var activeURL: URL { folder.appending(path: "active.json") }

    func loadSessions() -> [HoldSession] {
        guard let data = try? Data(contentsOf: sessionsURL) else { return [] }
        if let sessions = try? JSONDecoder().decode([HoldSession].self, from: data) {
            return sessions.sorted { $0.start > $1.start }
        }
        // Unreadable: keep the file aside instead of overwriting someone's history.
        let name = "sessions-unreadable-\(Int(Date.now.timeIntervalSince1970)).json"
        try? FileManager.default.moveItem(at: sessionsURL, to: folder.appending(path: name))
        return []
    }

    func saveSessions(_ sessions: [HoldSession]) {
        write(sessions, to: sessionsURL)
    }

    func loadActive() -> ActiveSession? {
        guard let data = try? Data(contentsOf: activeURL) else { return nil }
        return try? JSONDecoder().decode(ActiveSession.self, from: data)
    }

    func saveActive(_ active: ActiveSession?) {
        if let active {
            write(active, to: activeURL)
        } else {
            try? FileManager.default.removeItem(at: activeURL)
        }
    }

    private func write<T: Encodable>(_ value: T, to url: URL) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
        } catch {
            assertionFailure("Could not save \(url.lastPathComponent): \(error)")
        }
    }
}
