import Foundation

struct PatchOptions {
    var version: String
    var season: String
    var extraArgs: String = ""
    var serverNote: String = ""
}

struct PatchResult {
    let outputURL: URL
    let bundleID: String
    let scheme: String
}

enum Patcher {
    static func patch(ipa: URL, opts: PatchOptions, exportsDir: URL) throws -> PatchResult {
        let entries = try MiniZip.list(ipa)
        guard let anchor = entries.first(where: { $0.path.hasPrefix("Payload/") && $0.path.contains(".app/") }) else {
            throw ZipError.corrupt("no Payload/*.app inside — pick a Fortnite .ipa")
        }
        let parts = anchor.path.split(separator: "/")
        guard parts.count >= 3 else { throw ZipError.corrupt("bad Payload layout") }
        let app = parts[0] + "/" + parts[1] + "/"

        let digits = opts.version.filter { $0.isNumber }
        let v = digits.isEmpty ? "0" : digits
        let bundle = "com.zyro.og.v" + v
        let scheme = "zyroog" + v

        var modify: [String: Data] = [:]
        var add: [String: Data] = [:]

        // 1) Info.plist — new name, unique bundle id, launch URL scheme, ATS open
        guard let pe = entries.first(where: { $0.path == app + "Info.plist" }) else {
            throw ZipError.corrupt("Info.plist missing")
        }
        let raw = try MiniZip.readData(ipa, entry: pe)
        var fmt = PropertyListSerialization.PropertyListFormat.binary
        guard var info = try PropertyListSerialization.propertyList(from: raw, options: [], format: &fmt) as? [String: Any] else {
            throw ZipError.corrupt("Info.plist unreadable")
        }
        info["CFBundleDisplayName"] = "Zyro \(opts.version) \(opts.season)"
        info["CFBundleName"] = "Zyro \(opts.version)"
        info["CFBundleIdentifier"] = bundle
        info["UIFileSharingEnabled"] = true
        info["LSSupportsOpeningDocumentsInPlace"] = true
        info["ITSAppUsesNonExemptEncryption"] = false
        var ats = (info["NSAppTransportSecurity"] as? [String: Any]) ?? [:]
        ats["NSAllowsArbitraryLoads"] = true
        ats["NSAllowsArbitraryLoadsInWebContent"] = true
        info["NSAppTransportSecurity"] = ats
        var urlTypes = (info["CFBundleURLTypes"] as? [[String: Any]]) ?? []
        urlTypes.append(["CFBundleURLName": bundle, "CFBundleURLSchemes": [scheme]])
        info["CFBundleURLTypes"] = urlTypes
        modify[app + "Info.plist"] = try PropertyListSerialization.data(fromPropertyList: info, format: .binary, options: 0)

        // 2) ue4commandline.txt — skip the update check (the "New Fortnite update" wall)
        let cmdEntry = entries.first(where: {
            let tail = $0.path.dropFirst(app.count)
            return $0.path.hasPrefix(app) && !tail.contains("/") && tail.hasSuffix("ue4commandline.txt")
        })
        var cmd = ""
        if let ce = cmdEntry, let d = try? MiniZip.readData(ipa, entry: ce) {
            cmd = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) ?? ""
        }
        cmd = cmd.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cmd.contains("skippatchcheck") {
            cmd += (cmd.isEmpty ? "" : " ") + "--skippatchcheck -skippatchcheck"
        }
        let extra = opts.extraArgs.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty { cmd += " " + extra }
        modify[app + "ue4commandline.txt"] = Data((cmd + "\n").utf8)

        // 3) stamps the launcher writes for reference
        let stamp: [String: Any] = [
            "schema": "zyro.og.build/1",
            "version": opts.version,
            "season": opts.season,
            "bundle": bundle,
            "scheme": scheme,
            "patchedAt": ISO8601DateFormatter().string(from: Date()),
            "server": opts.serverNote
        ]
        add[app + "zyro_build.json"] = try JSONSerialization.data(withJSONObject: stamp, options: [.prettyPrinted, .sortedKeys])
        if !opts.serverNote.isEmpty { add[app + "zyro_server.txt"] = Data((opts.serverNote + "\n").utf8) }

        try FileManager.default.createDirectory(at: exportsDir, withIntermediateDirectories: true)
        let out = exportsDir.appendingPathComponent("Zyro_\(opts.season)_\(opts.version).ipa")
        try MiniZip.repack(from: ipa, to: out, modify: modify, add: add)
        return PatchResult(outputURL: out, bundleID: bundle, scheme: scheme)
    }
}
