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
    /// Letzte Dateiänderung in verknüpften Ordnern (auch ohne Claude Code).
    private(set) var folderActivity: [String: Date] = [:]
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

    /// Letzte Aktivität eines Ordners: das Neuere aus Claude-Code-Session und Dateiänderung.
    func lastActivity(for path: String) -> Date? {
        [project(at: path)?.lastActive, folderActivity[path]].compactMap { $0 }.max()
    }

    /// Neu einlesen (im Hintergrund, damit die UI nicht hängt).
    /// `linkedPaths`: verknüpfte Ordner eigener Projekte – deren Dateien werden zusätzlich geprüft.
    func refresh(linkedPaths: [String] = []) {
        guard !isScanning else { return }
        isScanning = true
        Task {
            let result = await Self.scan()
            var activity: [String: Date] = [:]
            for path in Set(linkedPaths) {
                if let date = await Self.newestFileDate(in: path) {
                    activity[path] = date
                }
            }
            all = result
            folderActivity = activity
            isScanning = false
        }
    }

    /// Öffnet ein Code-Projekt in VS Code.
    func openInVSCode(_ project: CodeProject) {
        openInVSCode(path: project.path)
    }

    /// Öffnet einen beliebigen Ordner in VS Code.
    func openInVSCode(path: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-a", "Visual Studio Code", path]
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

    /// Jüngstes Änderungsdatum einer Datei im Ordner (im Hintergrund).
    @concurrent
    nonisolated private static func newestFileDate(in path: String) async -> Date? {
        findNewestFileDate(in: path)
    }

    /// Durchsucht den Ordner nach der zuletzt geänderten Datei.
    /// Große Hilfsordner (Build-Ergebnisse, Abhängigkeiten) und versteckte Dateien
    /// werden übersprungen – sie sagen nichts darüber, wann DU zuletzt gearbeitet hast.
    nonisolated private static func findNewestFileDate(in path: String) -> Date? {
        let skip: Set<String> = ["node_modules", "build", "dist", "DerivedData", "venv", "__pycache__", "Pods"]
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isDirectoryKey]
        guard let enumerator = FileManager.default.enumerator(
            at: URL(fileURLWithPath: path),
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants] // versteckt = z. B. .git, .build
        ) else { return nil }

        var newest: Date?
        var checked = 0
        while let url = enumerator.nextObject() as? URL {
            checked += 1
            if checked > 5000 { break } // Obergrenze, damit riesige Ordner nicht ewig dauern
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            if values.isDirectory == true {
                if skip.contains(url.lastPathComponent) { enumerator.skipDescendants() }
                continue
            }
            if let date = values.contentModificationDate, date > (newest ?? .distantPast) {
                newest = date
            }
        }
        return newest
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
