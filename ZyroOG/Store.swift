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
    var buildsDir: URL { docs.appendingPathComponent("Builds", isDirectory: true) }
    var exportsDir: URL { docs.appendingPathComponent("Exports", isDirectory: true) }
    var libURL: URL { docs.appendingPathComponent("library.json") }

    init() {
        docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: buildsDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: exportsDir, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: libURL),
           let list = try? JSONDecoder().decode([BuildRecord].self, from: d) {
            records = list
        }
    }

    func save() {
        if let d = try? JSONEncoder().encode(records) { try? d.write(to: libURL) }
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
        let pats = ["Release-(\\d+\\.\\d+(?:\\.\\d+)?)", "Fortnite_(\\d+\\.\\d+(?:\\.\\d+)?)", "v(\\d+\\.\\d+(?:\\.\\d+)?)"]
        for p in pats {
            if let r = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]),
               let m = r.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
               let rr = Range(m.range(at: 1), in: name) { return String(name[rr]) }
        }
        return "0"
    }

    func importIPA(url: URL) {
        let sc = url.startAccessingSecurityScopedResource()
        defer { if sc { url.stopAccessingSecurityScopedResource() } }
        do {
            let name = url.lastPathComponent
            let fn = String(UUID().uuidString.prefix(8)) + "_" + name
            let dst = buildsDir.appendingPathComponent(fn)
            try FileManager.default.copyItem(at: url, to: dst)
            let ver = Library.detectVersion(name)
            let rec = BuildRecord(title: name.replacingOccurrences(of: ".ipa", with: ""),
                                  version: ver, season: Library.seasonFor(ver), sourceFile: fn)
            records.insert(rec, at: 0); save()
            toast = "Imported \(rec.title) · \(rec.season)"
        } catch { toast = "Import failed: \(error.localizedDescription)" }
    }

    func download(_ e: CatalogEntry) {
        guard dl[e.version] != true else { return }
        dl[e.version] = true
        Task {
            do {
                let (tmp, _) = try await URLSession.shared.download(from: e.driveURL)
                let size = (try? FileManager.default.attributesOfItem(atPath: tmp.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard size > 50_000_000 else {
                    throw NSError(domain: "Zyro", code: 1, userInfo: [NSLocalizedDescriptionKey: "Drive sent a confirm page, not the IPA — open the link in Safari once, or hit GET again"])
                }
                let fn = "Fortnite_\(e.version)_\(UUID().uuidString.prefix(4)).ipa"
                try FileManager.default.moveItem(at: tmp, to: buildsDir.appendingPathComponent(fn))
                let rec = BuildRecord(title: "Fortnite \(e.version)", version: e.version, season: e.season, sourceFile: fn)
                records.insert(rec, at: 0); save()
                toast = "Downloaded \(e.version) ✓ — go to Library → Patch"
            } catch { toast = "Download failed: \(error.localizedDescription)" }
            dl[e.version] = false
        }
    }

    func patch(_ rec: BuildRecord) {
        busy[rec.id] = "Patching…"
        let src = buildsDir.appendingPathComponent(rec.sourceFile)
        let opts = PatchOptions(version: rec.version, season: rec.season,
                                extraArgs: UserDefaults.standard.string(forKey: "extraArgs") ?? "",
                                serverNote: UserDefaults.standard.string(forKey: "serverNote") ?? "")
        let exp = exportsDir
        Task.detached(priority: .userInitiated) {
            do {
                let res = try Patcher.patch(ipa: src, opts: opts, exportsDir: exp)
                await MainActor.run {
                    if let i = self.records.firstIndex(where: { $0.id == rec.id }) {
                        self.records[i].patchedFile = res.outputURL.lastPathComponent
                        self.records[i].scheme = res.scheme
                        self.records[i].bundleID = res.bundleID
                        self.save()
                    }
                    self.busy[rec.id] = nil
                    self.toast = "Patched → \(res.outputURL.lastPathComponent) · sign it, then Launch"
                }
            } catch {
                await MainActor.run {
                    self.busy[rec.id] = nil
                    self.toast = "Patch failed: \(error.localizedDescription)"
                }
            }
        }
    }

    func launch(_ rec: BuildRecord, done: @escaping (Bool) -> Void) {
        guard let s = rec.scheme, let u = URL(string: s + "://") else { done(false); return }
        UIApplication.shared.open(u, options: [:]) { ok in done(ok) }
    }

    func delete(_ rec: BuildRecord) {
        try? FileManager.default.removeItem(at: buildsDir.appendingPathComponent(rec.sourceFile))
        if let p = rec.patchedFile { try? FileManager.default.removeItem(at: exportsDir.appendingPathComponent(p)) }
        records.removeAll { $0.id == rec.id }; save()
    }
}
