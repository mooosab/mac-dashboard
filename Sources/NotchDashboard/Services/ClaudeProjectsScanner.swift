import Foundation

/// Ein Ordner, in dem mit Claude Code gearbeitet wurde.
struct CodeProject: Identifiable, Equatable, Sendable {
    let path: String
    let lastActive: Date
    var id: String { path }
    var name: String { URL(fileURLWithPath: path).lastPathComponent }
}

/// Findet Code-Projekte über die Session-Dateien von Claude Code.
///
/// Aufbau von ~/.claude/projects/:
///   -Users-name-mein-projekt/      ← Ordnername = kodierter Pfad (nicht eindeutig umkehrbar!)
///       <session-id>.jsonl         ← eine Zeile JSON pro Nachricht, enthält "cwd"
/// Deshalb lesen wir den echten Pfad aus dem Feld "cwd" der neuesten Session-Datei,
/// und die letzte Aktivität aus deren Änderungsdatum.
@MainActor
@Observable
final class ClaudeProjectsScanner {
    /// Alle gefundenen Projekte (neueste zuerst), unabhängig vom Zeitraum.
    private(set) var all: [CodeProject] = []
    /// Zeitraum für "aktiv" in Tagen (einstellbar ab Phase 5).
    var activeDays = 7

    @ObservationIgnored private var isScanning = false

    /// Projekte der letzten `activeDays` Tage.
    func recent(now: Date) -> [CodeProject] {
        let limit = Double(activeDays) * 24 * 60 * 60
        return all.filter { now.timeIntervalSince($0.lastActive) <= limit }
    }

    func project(at path: String) -> CodeProject? {
        all.first { $0.path == path }
    }

    /// Neu einlesen (im Hintergrund, damit die UI nicht hängt).
    func refresh() {
        guard !isScanning else { return }
        isScanning = true
        Task {
            let result = await Self.scan()
            all = result
            isScanning = false
        }
    }

    /// Öffnet den Ordner in VS Code.
    func openInVSCode(_ project: CodeProject) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-a", "Visual Studio Code", project.path]
        do {
            try process.run()
        } catch {
            print("VS Code konnte nicht geöffnet werden: \(error)")
        }
    }

    // MARK: - Einlesen (läuft NICHT auf dem Main-Thread)

    /// `@concurrent` = läuft auf einem Hintergrund-Thread.
    @concurrent
    nonisolated private static func scan() async -> [CodeProject] {
        let fm = FileManager.default
        let root = fm.homeDirectoryForCurrentUser.appending(path: ".claude/projects")
        guard let folders = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else {
            return []
        }

        var lastActiveByPath: [String: Date] = [:]

        for folder in folders {
            guard let files = try? fm.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: [.contentModificationDateKey]
            ) else { continue }

            // Session-Dateien, neueste zuerst.
            let sessions: [(url: URL, modified: Date)] = files
                .filter { $0.pathExtension == "jsonl" }
                .compactMap { url in
                    let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                    return date.map { (url, $0) }
                }
                .sorted { $0.modified > $1.modified }

            guard let newest = sessions.first else { continue }

            // "cwd" aus einer der neuesten Sessions lesen.
            guard let cwd = sessions.prefix(3).lazy.compactMap({ readWorkingDirectory(from: $0.url) }).first,
                  fm.fileExists(atPath: cwd) else { continue }

            lastActiveByPath[cwd] = max(lastActiveByPath[cwd] ?? .distantPast, newest.modified)
        }

        return lastActiveByPath
            .map { CodeProject(path: $0.key, lastActive: $0.value) }
            .sorted { $0.lastActive > $1.lastActive }
    }

    /// Liest die ersten ~256 KB einer Session-Datei und sucht die erste Zeile mit "cwd".
    nonisolated private static func readWorkingDirectory(from url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 256 * 1024) else { return nil }

        for line in data.split(separator: UInt8(ascii: "\n")) {
            if let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
               let cwd = object["cwd"] as? String, !cwd.isEmpty {
                return cwd
            }
        }
        return nil
    }
}
