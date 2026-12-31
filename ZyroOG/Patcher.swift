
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

        // Find the main app's Info.plist, not an embedded extension.
        guard let mainInfoEntry = entries.first(where: {
            $0.path.hasPrefix("Payload/") &&
            $0.path.hasSuffix(".app/Info.plist") &&
            !$0.path.contains(".app/PlugIns/")
        }) else {
            throw ZipError.corrupt("No main Payload/*.app/Info.plist found")
        }

        let app = String(mainInfoEntry.path.dropLast("Info.plist".count))

        let digits = opts.version.filter { $0.isNumber }
        let v = digits.isEmpty ? "0" : digits
        let bundle = "com.zyro.og.v" + v
        let scheme = "zyroog" + v

        var modify: [String: Data] = [:]
        var add: [String: Data] = [:]

        // Read the original main app Info.plist.
        let raw = try MiniZip.readData(ipa, entry: mainInfoEntry)

        var format = PropertyListSerialization.PropertyListFormat.binary
        guard var info = try PropertyListSerialization.propertyList(
            from: raw,
            options: [],
            format: &format
        ) as? [String: Any] else {
            throw ZipError.corrupt("Main Info.plist unreadable")
        }

        let originalBundle = info["CFBundleIdentifier"] as? String ?? ""

        // 1. Patch the main app Info.plist.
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

        // Replace this Zyro scheme if it was already added by an earlier patch.
        var urlTypes = (info["CFBundleURLTypes"] as? [[String: Any]]) ?? []
        urlTypes.removeAll {
            let schemes = $0["CFBundleURLSchemes"] as? [String] ?? []
            return schemes.contains(where: { $0.hasPrefix("zyroog") })
        }
        urlTypes.append([
            "CFBundleURLName": bundle,
            "CFBundleURLSchemes": [scheme]
        ])
        info["CFBundleURLTypes"] = urlTypes

        modify[mainInfoEntry.path] = try PropertyListSerialization.data(
            fromPropertyList: info,
            format: .binary,
            options: 0
        )

        // 2. Update embedded app-extension bundle identifiers.
        // Apple expects an extension's bundle ID to use the parent app's ID as its prefix.
        let extensionInfoEntries = entries.filter {
            $0.path.hasPrefix(app) &&
            $0.path.hasSuffix(".appex/Info.plist")
        }

        for extensionEntry in extensionInfoEntries {
            let extensionRaw = try MiniZip.readData(ipa, entry: extensionEntry)

            var extensionFormat = PropertyListSerialization.PropertyListFormat.binary
            guard var extensionInfo = try PropertyListSerialization.propertyList(
                from: extensionRaw,
                options: [],
                format: &extensionFormat
            ) as? [String: Any] else {
                throw ZipError.corrupt("Extension Info.plist unreadable: \(extensionEntry.path)")
            }

            let oldExtensionID = extensionInfo["CFBundleIdentifier"] as? String ?? ""

            let suffix: String
            if !originalBundle.isEmpty &&
                oldExtensionID.hasPrefix(originalBundle + ".") {
                suffix = String(oldExtensionID.dropFirst(originalBundle.count + 1))
            } else if let lastPart = oldExtensionID.split(separator: ".").last {
                suffix = String(lastPart)
            } else {
                suffix = "Extension"
            }

            let newExtensionID = bundle + "." + suffix
            extensionInfo["CFBundleIdentifier"] = newExtensionID

            modify[extensionEntry.path] = try PropertyListSerialization.data(
                fromPropertyList: extensionInfo,
                format: .binary,
                options: 0
            )
        }

        // 3. Update ue4commandline.txt.
        let cmdEntry = entries.first(where: {
            let tail = $0.path.dropFirst(app.count)
            return $0.path.hasPrefix(app) &&
                !tail.contains("/") &&
                tail.hasSuffix("ue4commandline.txt")
        })

        var cmd = ""
        if let entry = cmdEntry,
           let data = try? MiniZip.readData(ipa, entry: entry) {
            cmd = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .isoLatin1)
                ?? ""
        }

        cmd = cmd.trimmingCharacters(in: .whitespacesAndNewlines)

        if !cmd.contains("skippatchcheck") {
            cmd += (cmd.isEmpty ? "" : " ") + "--skippatchcheck -skippatchcheck"
        }

        let extra = opts.extraArgs.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            cmd += " " + extra
        }

        modify[app + "ue4commandline.txt"] = Data((cmd + "\n").utf8)

        // 4. Add Zyro build information.
        let stamp: [String: Any] = [
            "schema": "zyro.og.build/1",
            "version": opts.version,
            "season": opts.season,
            "bundle": bundle,
            "scheme": scheme,
            "patchedAt": ISO8601DateFormatter().string(from: Date()),
            "server": opts.serverNote
        ]

        add[app + "zyro_build.json"] = try JSONSerialization.data(
            withJSONObject: stamp,
            options: [.prettyPrinted, .sortedKeys]
        )

        if !opts.serverNote.isEmpty {
            add[app + "zyro_server.txt"] = Data((opts.serverNote + "\n").utf8)
        }

        // 5. Export the patched IPA.
        try FileManager.default.createDirectory(
            at: exportsDir,
            withIntermediateDirectories: true
        )

        let output = exportsDir.appendingPathComponent(
            "Zyro_\(opts.season)_\(opts.version).ipa"
        )

        try MiniZip.repack(
            from: ipa,
            to: output,
            modify: modify,
            add: add
        )

        return PatchResult(
            outputURL: output,
            bundleID: bundle,
            scheme: scheme
        )
    }
}
