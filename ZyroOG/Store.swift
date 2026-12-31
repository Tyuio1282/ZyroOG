
import Foundation
import SwiftUI
import UIKit

struct BuildRecord: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var version: String
    var season: String
    var sourceFile: String
    var patchedFile: String?
    var scheme: String?
    var bundleID: String?
    var added = Date()
}

@MainActor
final class Library: ObservableObject {
    @Published var records: [BuildRecord] = []
    @Published var busy: [UUID: String] = [:]
    @Published var dl: [String: Bool] = [:]
    @Published var toast = ""

    let docs: URL

    var buildsDir: URL {
        docs.appendingPathComponent("Builds", isDirectory: true)
    }

    var exportsDir: URL {
        docs.appendingPathComponent("Exports", isDirectory: true)
    }

    var libURL: URL {
        docs.appendingPathComponent("library.json")
    }

    init() {
        docs = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        try? FileManager.default.createDirectory(
            at: buildsDir,
            withIntermediateDirectories: true
        )

        try? FileManager.default.createDirectory(
            at: exportsDir,
            withIntermediateDirectories: true
        )

        if let data = try? Data(contentsOf: libURL),
           let list = try? JSONDecoder().decode(
               [BuildRecord].self,
               from: data
           ) {
            records = list
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: libURL)
        }
    }

    static func seasonFor(_ ver: String) -> String {
        switch Int(Double(ver) ?? 0) {
        case 17: return "Ch2S7"
        case 18: return "Ch2S8"
        case 16: return "Ch2S6"
        case 15: return "Ch2S5"
        case 14: return "Ch2S4"
        case 13: return "Ch2S3"
        case 12: return "Ch2S2"
        case 11: return "Ch2S1"
        default: return "OG"
        }
    }

    static func detectVersion(_ name: String) -> String {
        let patterns = [
            "Release-(\\d+\\.\\d+(?:\\.\\d+)?)",
            "Fortnite_(\\d+\\.\\d+(?:\\.\\d+)?)",
            "v(\\d+\\.\\d+(?:\\.\\d+)?)"
        ]

        for pattern in patterns {
            if let regex = try? NSRegularExpression(
                pattern: pattern,
                options: [.caseInsensitive]
            ),
            let match = regex.firstMatch(
                in: name,
                range: NSRange(name.startIndex..., in: name)
            ),
            let range = Range(match.range(at: 1), in: name) {
                return String(name[range])
            }
        }

        return "0"
    }

    // MARK: - IPA Validation

    private func validateIPA(_ url: URL) throws {
        let entries = try MiniZip.list(url)

        guard let appInfo = entries.first(where: {
            $0.path.hasPrefix("Payload/") &&
            $0.path.hasSuffix(".app/Info.plist")
        }) else {
            throw NSError(
                domain: "Zyro.IPA",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Invalid IPA: no application Info.plist was found."
                ]
            )
        }

        let plistData = try MiniZip.readData(
            url,
            entry: appInfo,
            cap: 4 * 1024 * 1024
        )

        let plist = try PropertyListSerialization.propertyList(
            from: plistData,
            options: [],
            format: nil
        )

        guard let info = plist as? [String: Any],
              let bundleID = info["CFBundleIdentifier"] as? String,
              !bundleID.isEmpty else {
            throw NSError(
                domain: "Zyro.IPA",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Invalid IPA: application bundle identifier is missing."
                ]
            )
        }
    }

    // MARK: - Google Drive Confirmation

    private func confirmationToken(from html: String) -> String? {
        let patterns = [
            #"name=["']confirm["']\s+value=["']([^"']+)["']"#,
            #"value=["']([^"']+)["']\s+name=["']confirm["']"#,
            #"[?&]confirm=([A-Za-z0-9_-]+)"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(
                pattern: pattern,
                options: [.caseInsensitive]
            ) else {
                continue
            }

            let range = NSRange(html.startIndex..., in: html)

            if let match = regex.firstMatch(
                in: html,
                range: range
            ),
            let tokenRange = Range(match.range(at: 1), in: html) {
                return String(html[tokenRange])
            }
        }

        return nil
    }

    private func downloadGoogleDriveFile(
        for entry: CatalogEntry
    ) async throws -> URL {

        let (firstFile, firstResponse) =
            try await URLSession.shared.download(from: entry.driveURL)

        guard let http = firstResponse as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            try? FileManager.default.removeItem(at: firstFile)

            throw NSError(
                domain: "Zyro.Download",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Google Drive returned an unsuccessful response."
                ]
            )
        }

        // First check whether Google Drive already returned the IPA.
        if (try? validateIPA(firstFile)) != nil {
            return firstFile
        }

        // Otherwise inspect the response for a confirmation token.
        let fileSize = (
            try? FileManager.default.attributesOfItem(
                atPath: firstFile.path
            )[.size] as? NSNumber
        )?.int64Value ?? 0

        guard fileSize <= 2_000_000 else {
            try? FileManager.default.removeItem(at: firstFile)

            throw NSError(
                domain: "Zyro.Download",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "The downloaded file is not a valid IPA."
                ]
            )
        }

        let html = (
            try? String(
                contentsOf: firstFile,
                encoding: .utf8
            )
        ) ?? ""

        try? FileManager.default.removeItem(at: firstFile)

        let cookies = HTTPCookieStorage.shared.cookies(
            for: firstResponse.url ?? entry.driveURL
        ) ?? []

        let cookieToken = cookies.first {
            $0.name.hasPrefix("download_warning")
        }?.value

        guard let token = confirmationToken(from: html)
                ?? cookieToken else {
            throw NSError(
                domain: "Zyro.Download",
                code: 3,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Google Drive returned a confirmation page. Automatic confirmation could not be completed."
                ]
            )
        }

        var components = URLComponents(
            string: "https://drive.usercontent.google.com/download"
        )!

        components.queryItems = [
            URLQueryItem(name: "id", value: entry.gid),
            URLQueryItem(name: "export", value: "download"),
            URLQueryItem(name: "confirm", value: token)
        ]

        guard let confirmedURL = components.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: confirmedURL)
        request.timeoutInterval = 300

        let (secondFile, secondResponse) =
            try await URLSession.shared.download(for: request)

        guard let secondHTTP = secondResponse as? HTTPURLResponse,
              (200...299).contains(secondHTTP.statusCode) else {
            try? FileManager.default.removeItem(at: secondFile)

            throw NSError(
                domain: "Zyro.Download",
                code: 4,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Google Drive confirmation download failed."
                ]
            )
        }

        do {
            try validateIPA(secondFile)
            return secondFile
        } catch {
            try? FileManager.default.removeItem(at: secondFile)

            throw NSError(
                domain: "Zyro.Download",
                code: 5,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Google Drive did not return a valid Fortnite IPA. \(error.localizedDescription)"
                ]
            )
        }
    }

    // MARK: - Import IPA

    func importIPA(url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let name = url.lastPathComponent
            let filename =
                String(UUID().uuidString.prefix(8)) + "_" + name

            let destination = buildsDir.appendingPathComponent(filename)

            try FileManager.default.copyItem(
                at: url,
                to: destination
            )

            let version = Library.detectVersion(name)

            let record = BuildRecord(
                title: name.replacingOccurrences(
                    of: ".ipa",
                    with: ""
                ),
                version: version,
                season: Library.seasonFor(version),
                sourceFile: filename
            )

            records.insert(record, at: 0)
            save()

            toast = "Imported \(record.title) · \(record.season)"

        } catch {
            toast = "Import failed: \(error.localizedDescription)"
        }
    }

    // MARK: - Download Fortnite Build

    func download(_ entry: CatalogEntry) {
        guard dl[entry.version] != true else {
            return
        }

        dl[entry.version] = true

        Task {
            defer {
                dl[entry.version] = false
            }

            do {
                let temporaryFile =
                    try await downloadGoogleDriveFile(for: entry)

                let filename =
                    "Fortnite_\(entry.version)_\(UUID().uuidString.prefix(4)).ipa"

                let destination =
                    buildsDir.appendingPathComponent(filename)

                try FileManager.default.moveItem(
                    at: temporaryFile,
                    to: destination
                )

                let record = BuildRecord(
                    title: "Fortnite \(entry.version)",
                    version: entry.version,
                    season: entry.season,
                    sourceFile: filename
                )

                records.insert(record, at: 0)
                save()

                toast =
                    "Downloaded \(entry.version) ✓ — go to Library → Patch"

            } catch {
                toast = "Download failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Patch

    func patch(_ rec: BuildRecord) {
        busy[rec.id] = "Patching…"

        let source = buildsDir.appendingPathComponent(
            rec.sourceFile
        )

        let options = PatchOptions(
            version: rec.version,
            season: rec.season,
            extraArgs: UserDefaults.standard.string(
                forKey: "extraArgs"
            ) ?? "",
            serverNote: UserDefaults.standard.string(
                forKey: "serverNote"
            ) ?? ""
        )

        let exportDirectory = exportsDir

        Task.detached(priority: .userInitiated) {
            do {
                let result = try Patcher.patch(
                    ipa: source,
                    opts: options,
                    exportsDir: exportDirectory
                )

                await MainActor.run {
                    if let index = self.records.firstIndex(
                        where: { $0.id == rec.id }
                    ) {
                        self.records[index].patchedFile =
                            result.outputURL.lastPathComponent

                        self.records[index].scheme = result.scheme
                        self.records[index].bundleID = result.bundleID

                        self.save()
                    }

                    self.busy[rec.id] = nil

                    self.toast =
                        "Patched → \(result.outputURL.lastPathComponent) · sign it, then Launch"
                }

            } catch {
                await MainActor.run {
                    self.busy[rec.id] = nil
                    self.toast =
                        "Patch failed: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Launch

    func launch(
        _ rec: BuildRecord,
        done: @escaping (Bool) -> Void
    ) {
        guard let scheme = rec.scheme,
              let url = URL(string: scheme + "://") else {
            done(false)
            return
        }

        UIApplication.shared.open(
            url,
            options: [:]
        ) { success in
            done(success)
        }
    }

    // MARK: - Delete

    func delete(_ rec: BuildRecord) {
        try? FileManager.default.removeItem(
            at: buildsDir.appendingPathComponent(rec.sourceFile)
        )

        if let patched = rec.patchedFile {
            try? FileManager.default.removeItem(
                at: exportsDir.appendingPathComponent(patched)
            )
        }

        records.removeAll {
            $0.id == rec.id
        }

        save()
    }
}
