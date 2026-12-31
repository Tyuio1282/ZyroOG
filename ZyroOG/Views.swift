
import SwiftUI
import UniformTypeIdentifiers

let ipaType = UTType(filenameExtension: "ipa") ?? .data

private enum ZyroStyle {
    static let background = Color(red: 0.035, green: 0.045, blue: 0.075)
    static let card = Color(red: 0.075, green: 0.09, blue: 0.13)
    static let accent = Color(red: 0.0, green: 0.78, blue: 1.0)
    static let secondary = Color.white.opacity(0.55)
}

struct Toast: View {
    let text: String

    var body: some View {
        if !text.isEmpty {
            Label(text, systemImage: "info.circle.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 12)
                .padding(.horizontal, 12)
        }
    }
}

private struct ZyroHeader: View {
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13)
                    .fill(
                        LinearGradient(
                            colors: [ZyroStyle.accent, .blue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)

                Image(systemName: "bolt.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("ZYRO")
                    .font(.title2.weight(.black))
                    .tracking(2)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(ZyroStyle.secondary)
            }

            Spacer()

            Circle()
                .fill(.green)
                .frame(width: 8, height: 8)

            Text("READY")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.green)
        }
        .padding(.vertical, 8)
    }
}

private struct SectionTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.white)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(ZyroStyle.secondary)
        }
        .padding(.vertical, 5)
    }
}

struct CatalogView: View {
    @EnvironmentObject var lib: Library

    var body: some View {
        NavigationStack {
            ZStack {
                ZyroStyle.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        ZyroHeader(subtitle: "Legacy build library")

                        VStack(alignment: .leading, spacing: 8) {
                            Text("YOUR NEXT BUILD.")
                                .font(.system(size: 25, weight: .black))
                                .foregroundStyle(.white)

                            Text("Browse available Fortnite versions and add a build to your library.")
                                .font(.subheadline)
                                .foregroundStyle(ZyroStyle.secondary)
                        }

                        HStack(spacing: 10) {
                            Image(systemName: "arrow.down.circle.fill")
                                .foregroundStyle(ZyroStyle.accent)

                            Text("SELECT BUILD")
                                .font(.caption.bold())
                                .tracking(1)

                            Spacer()

                            Text("\(Catalog.all.count) BUILDS")
                                .font(.caption2.bold())
                                .foregroundStyle(ZyroStyle.accent)
                        }
                        .foregroundStyle(.white)

                        ForEach(Catalog.all) { entry in
                            buildCard(entry)
                        }

                        Text("Zyro OG · Build catalog")
                            .font(.caption2)
                            .foregroundStyle(ZyroStyle.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                    }
                    .padding(16)
                }
            }
            .navigationBarHidden(true)
            .overlay(alignment: .bottom) {
                Toast(text: lib.toast)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func buildCard(_ entry: CatalogEntry) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13)
                    .fill(ZyroStyle.accent.opacity(0.12))
                    .frame(width: 48, height: 48)

                Image(systemName: "gamecontroller.fill")
                    .font(.title3)
                    .foregroundStyle(ZyroStyle.accent)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Fortnite \(entry.version)")
                    .font(.headline)
                    .foregroundStyle(.white)

                Text(entry.season)
                    .font(.caption.bold())
                    .foregroundStyle(ZyroStyle.accent)

                Text(entry.note)
                    .font(.caption)
                    .foregroundStyle(ZyroStyle.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button {
                lib.download(entry)
            } label: {
                Group {
                    if lib.dl[entry.version] == true {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Label("GET", systemImage: "arrow.down")
                            .font(.caption.bold())
                    }
                }
                .frame(minWidth: 62, minHeight: 38)
            }
            .buttonStyle(.borderedProminent)
            .tint(ZyroStyle.accent)
            .disabled(lib.dl[entry.version] == true)
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 17)
                .fill(ZyroStyle.card)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 17)
                .strokeBorder(.white.opacity(0.06))
        }
    }
}

struct LibraryView: View {
    @EnvironmentObject var lib: Library
    @State private var importing = false

    var body: some View {
        NavigationStack {
            ZStack {
                ZyroStyle.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ZyroHeader(subtitle: "Your personal builds")

                        SectionTitle(
                            title: "My Library",
                            subtitle: "Manage, patch and launch your imported builds."
                        )

                        Button {
                            importing = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title2)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Import IPA")
                                        .font(.headline)

                                    Text("Choose a Fortnite IPA from Files")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.7))
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .font(.caption.bold())
                            }
                            .foregroundStyle(.white)
                            .padding(16)
                            .background(
                                LinearGradient(
                                    colors: [
                                        Color.blue.opacity(0.85),
                                        ZyroStyle.accent.opacity(0.65)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: RoundedRectangle(cornerRadius: 16)
                            )
                        }
                        .buttonStyle(.plain)

                        HStack {
                            Text("SAVED BUILDS")
                                .font(.caption.bold())
                                .tracking(1)
                                .foregroundStyle(ZyroStyle.secondary)

                            Spacer()

                            Text("\(lib.records.count)")
                                .font(.caption.bold())
                                .foregroundStyle(ZyroStyle.accent)
                        }

                        if lib.records.isEmpty {
                            emptyLibrary
                        } else {
                            ForEach(lib.records) { record in
                                buildRecordCard(record)
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationBarHidden(true)
            .fileImporter(
                isPresented: $importing,
                allowedContentTypes: [ipaType]
            ) { result in
                switch result {
                case .success(let url):
                    lib.importIPA(url: url)

                case .failure(let error):
                    lib.toast = "Import failed: \(error.localizedDescription)"
                }
            }
            .overlay(alignment: .bottom) {
                Toast(text: lib.toast)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var emptyLibrary: some View {
        VStack(spacing: 12) {
            Image(systemName: "shippingbox")
                .font(.system(size: 38))
                .foregroundStyle(ZyroStyle.accent)

            Text("Your library is empty")
                .font(.headline)
                .foregroundStyle(.white)

            Text("Download a build or import an IPA to get started.")
                .font(.caption)
                .foregroundStyle(ZyroStyle.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(30)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(ZyroStyle.card)
        )
    }

    private func buildRecordCard(_ record: BuildRecord) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Image(systemName: "gamecontroller.fill")
                    .foregroundStyle(ZyroStyle.accent)

                VStack(alignment: .leading, spacing: 3) {
                    Text(record.title)
                        .font(.headline)
                        .foregroundStyle(.white)

                    Text("\(record.season) · v\(record.version)")
                        .font(.caption)
                        .foregroundStyle(ZyroStyle.accent)
                }

                Spacer()

                if lib.busy[record.id] != nil {
                    ProgressView()
                        .tint(ZyroStyle.accent)
                }
            }

            if let patched = record.patchedFile {
                Label("Patched: \(patched)", systemImage: "checkmark.circle.fill")
                    .font(.caption2)
                    .foregroundStyle(.green)

                Text("Bundle: \(record.bundleID ?? "Unknown")")
                    .font(.caption2)
                    .foregroundStyle(ZyroStyle.secondary)
                    .textSelection(.enabled)
            } else {
                Text("Not patched yet")
                    .font(.caption)
                    .foregroundStyle(ZyroStyle.secondary)
            }

            if let message = lib.busy[record.id] {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(ZyroStyle.accent)

                    Text(message)
                        .font(.caption)
                        .foregroundStyle(ZyroStyle.secondary)
                }
            }

            Divider()
                .overlay(.white.opacity(0.08))

            HStack(spacing: 8) {
                Button {
                    lib.patch(record)
                } label: {
                    Label("Patch", systemImage: "wrench.and.screwdriver")
                }
                .disabled(lib.busy[record.id] != nil)

                Button {
                    lib.launch(record) { success in
                        DispatchQueue.main.async {
                            lib.toast = success
                                ? "Opened \(record.title)"
                                : "Not installed yet. Sign and install the IPA first."
                        }
                    }
                } label: {
                    Label("Launch", systemImage: "play.fill")
                }

                if let patched = record.patchedFile {
                    ShareLink(
                        item: lib.exportsDir.appendingPathComponent(patched)
                    ) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .font(.caption.bold())
            .buttonStyle(.bordered)
            .tint(ZyroStyle.accent)
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 17)
                .fill(ZyroStyle.card)
        )
        .contextMenu {
            Button(role: .destructive) {
                lib.delete(record)
            } label: {
                Label("Delete build", systemImage: "trash")
            }
        }
    }
}

struct SetupView: View {
    @AppStorage("extraArgs") var extraArgs = ""
    @AppStorage("serverNote") var serverNote = "Epic legacy · Google login"

    var body: some View {
        NavigationStack {
            ZStack {
                ZyroStyle.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        ZyroHeader(subtitle: "Configuration center")

                        SectionTitle(
                            title: "Setup",
                            subtitle: "Configure your Zyro build options."
                        )

                        VStack(alignment: .leading, spacing: 12) {
                            Label("Launch arguments", systemImage: "terminal")
                                .font(.headline)
                                .foregroundStyle(.white)

                            Text("Additional arguments appended when patching.")
                                .font(.caption)
                                .foregroundStyle(ZyroStyle.secondary)

                            TextField(
                                "-nothreading -nosound",
                                text: $extraArgs
                            )
                            .font(.system(.body, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(
                                ZyroStyle.background,
                                in: RoundedRectangle(cornerRadius: 10)
                            )
                        }
                        .padding(15)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(ZyroStyle.card)
                        )

                        VStack(alignment: .leading, spacing: 12) {
                            Label("Server note", systemImage: "server.rack")
                                .font(.headline)
                                .foregroundStyle(.white)

                            Text("Saved inside the Zyro build information.")
                                .font(.caption)
                                .foregroundStyle(ZyroStyle.secondary)

                            TextField(
                                "Server information",
                                text: $serverNote
                            )
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(
                                ZyroStyle.background,
                                in: RoundedRectangle(cornerRadius: 10)
                            )
                        }
                        .padding(15)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(ZyroStyle.card)
                        )

                        VStack(alignment: .leading, spacing: 15) {
                            Label("Build workflow", systemImage: "list.number")
                                .font(.headline)
                                .foregroundStyle(.white)

                            workflowStep(
                                "01",
                                "Choose a build",
                                "Open Builds and press GET, or import an IPA."
                            )

                            workflowStep(
                                "02",
                                "Patch with Zyro",
                                "Open Library and press Patch."
                            )

                            workflowStep(
                                "03",
                                "Sign and install",
                                "Export the patched IPA and use a compatible signing method."
                            )

                            workflowStep(
                                "04",
                                "Launch",
                                "Open the installed app using the Launch button."
                            )
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(ZyroStyle.card)
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            Label("About Zyro", systemImage: "info.circle")
                                .font(.headline)
                                .foregroundStyle(.white)

                            Text("Zyro OG is an independent IPA library and patching interface. Game compatibility, server availability and signing requirements depend on the individual build.")
                                .font(.caption)
                                .foregroundStyle(ZyroStyle.secondary)
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(ZyroStyle.card)
                        )

                        Text("ZYRO OG · CONFIGURATION")
                            .font(.caption2.bold())
                            .tracking(2)
                            .foregroundStyle(ZyroStyle.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }
                    .padding(16)
                }
            }
            .navigationBarHidden(true)
        }
        .preferredColorScheme(.dark)
    }

    private func workflowStep(
        _ number: String,
        _ title: String,
        _ description: String
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(ZyroStyle.accent)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)

                Text(description)
                    .font(.caption)
                    .foregroundStyle(ZyroStyle.secondary)
            }
        }
    }
}
