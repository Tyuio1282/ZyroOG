import SwiftUI
import UniformTypeIdentifiers

let ipaType = UTType(filenameExtension: "ipa") ?? .data

struct Toast: View {
    let text: String
    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(.footnote)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 8)
                .padding(.horizontal, 12)
        }
    }
}

struct CatalogView: View {
    @EnvironmentObject var lib: Library
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("iOS builds under Chapter 3. GET → Patch → sign the exported IPA → Launch. The app patches --skippatchcheck, renames each build and gives it its own launch scheme so versions stack like Eon.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(Catalog.all) { e in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Fortnite \(e.version)").font(.headline)
                            Text(e.season).font(.caption.bold()).foregroundStyle(.cyan)
                            Text(e.note).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            lib.download(e)
                        } label: {
                            if lib.dl[e.version] == true { ProgressView().frame(width: 44) }
                            else { Text("GET").bold() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Zyro OG · Builds")
            .overlay(alignment: .bottom) { Toast(text: lib.toast) }
        }
    }
}

struct LibraryView: View {
    @EnvironmentObject var lib: Library
    @State private var importing = false
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { importing = true } label: {
                        Label("Import .ipa from Files", systemImage: "plus.circle.fill")
                    }
                }
                Section("My builds") {
                    ForEach(lib.records) { r in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(r.title).font(.headline)
                            Text("\(r.season) · v\(r.version)").font(.caption).foregroundStyle(.cyan)
                            if let p = r.patchedFile {
                                Text("Patched: \(p)").font(.caption2).foregroundStyle(.green)
                                Text("id \(r.bundleID ?? "")").font(.caption2).foregroundStyle(.secondary)
                            }
                            HStack(spacing: 14) {
                                Button("Patch → Zyro") { lib.patch(r) }
                                Button("Launch") {
                                    lib.launch(r) { ok in
                                        DispatchQueue.main.async {
                                            lib.toast = ok ? "Opened \(r.title) ✓" : "Not installed yet — sign + install the IPA first"
                                        }
                                    }
                                }
                                if let p = r.patchedFile {
                                    ShareLink(item: lib.exportsDir.appendingPathComponent(p)) { Text("Share IPA") }
                                }
                            }
                            .font(.footnote).buttonStyle(.bordered)
                            if let msg = lib.busy[r.id] { HStack { ProgressView(); Text(msg).font(.caption) } }
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete { idx in
                        let victims = idx.map { lib.records[$0] }
                        victims.forEach { lib.delete($0) }
                    }
                }
            }
            .navigationTitle("Library")
            .fileImporter(isPresented: $importing, allowedContentTypes: [ipaType]) { res in
                if case .success(let url) = res { lib.importIPA(url: url) }
            }
            .overlay(alignment: .bottom) { Toast(text: lib.toast) }
        }
    }
}

struct SetupView: View {
    @AppStorage("extraArgs") var extraArgs = ""
    @AppStorage("serverNote") var serverNote = "Epic legacy · Google login"
    var body: some View {
        NavigationStack {
            Form {
                Section("Extra launch flags (appended on Patch)") {
                    TextField("-nothreading -nosound", text: $extraArgs)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section("Server note (saved as zyro_server.txt)") {
                    TextField("EZFN 12.61 · Era 7.40 · Epic legacy", text: $serverNote)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section("How to run a build") {
                    Text("1. Builds → GET 13.40.1 (or Import any Fortnite iOS .ipa)\n2. Library → Patch → Zyro\n3. Share IPA → sign in Sideloadly / Feather / ESign\n4. First boot: blue screen → Wi-Fi OFF → wait for TAP TO START → Wi-Fi ON\n5. Log in with Google (Epic legacy login path), then Launch here anytime.")
                        .font(.footnote)
                }
                Section("Why 13.40.1?") {
                    Text("Public iOS IPAs stop at 13.40.1 (Ch2 S3) and resume at 31.00 — there is no leaked 17.x iOS build. 13.40.1 is the newest iOS game under Chapter 3.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Setup")
        }
    }
}
