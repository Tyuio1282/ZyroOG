
import SwiftUI
import Supabase

private enum ZyroAdminStyle {
    static let background = Color(red: 0.035, green: 0.045, blue: 0.075)
    static let card = Color(red: 0.075, green: 0.09, blue: 0.13)
    static let accent = Color(red: 0.0, green: 0.78, blue: 1.0)
    static let muted = Color.white.opacity(0.58)
}

@MainActor
final class StaffAccess: ObservableObject {
    @Published private(set) var isAuthorizedStaff = false
    @Published private(set) var displayRole = "Not verified"

    func applyVerifiedRole(_ role: String?) {
        let normalized = role?.lowercased()
        isAuthorizedStaff = normalized == "admin" ||
            normalized == "moderator" ||
            normalized == "support"
        displayRole = isAuthorizedStaff ? (role ?? "Staff") : "Not verified"
    }

    func clearSession() {
        isAuthorizedStaff = false
        displayRole = "Not verified"
    }
}

@MainActor
final class ZyroAuthModel: ObservableObject {
    private let client = SupabaseClient(
        supabaseURL: SupabaseConfig.projectURL,
        supabaseKey: SupabaseConfig.publishableKey
    )

    @Published var email = ""
    @Published var password = ""
    @Published var newPassword = ""
    @Published private(set) var isSignedIn = false
    @Published private(set) var signedInEmail = ""
    @Published var status = ""
    @Published private(set) var isLoading = false
    @Published var isResettingPassword = false

    func restoreSession() async {
        do {
            let session = try await client.auth.session
            signedInEmail = session.user.email ?? ""
            isSignedIn = true
        } catch {
            isSignedIn = false
            signedInEmail = ""
        }
    }

    func handleIncomingURL(_ url: URL) async {
        guard url.scheme == "zyroog" else { return }

        do {
            try await client.auth.session(from: url)
            isResettingPassword = true
            status = "Enter your new password."
        } catch {
            status = "The reset link is invalid or expired. Request another one."
        }
    }

    func signUp() async {
        guard validInput else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let response = try await client.auth.signUp(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )

            if let session = response.session {
                signedInEmail = session.user.email ?? email
                isSignedIn = true
                status = "Your Zyro account has been created."
            } else {
                status = "Check your email to confirm your account."
            }
        } catch {
            status = error.localizedDescription
        }
    }

    func signIn() async {
        guard validInput else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let session = try await client.auth.signIn(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )

            signedInEmail = session.user.email ?? email
            isSignedIn = true
            status = "Successfully signed in."
        } catch {
            status = error.localizedDescription
        }
    }

    func resetPassword() async {
        guard !email.isEmpty else {
            status = "Enter your email address first."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            try await client.auth.resetPasswordForEmail(
                email.trimmingCharacters(in: .whitespacesAndNewlines),
                redirectTo: URL(string: "zyroog://reset-password")
            )
            status = "If an account exists, a password reset email will be sent."
        } catch {
            status = error.localizedDescription
        }
    }

    func updatePassword() async {
        guard newPassword.count >= 6 else {
            status = "Your new password must be at least 6 characters."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            try await client.auth.update(user: UserAttributes(password: newPassword))
            password = ""
            newPassword = ""
            isResettingPassword = false
            isSignedIn = true
            status = "Your password has been updated."
        } catch {
            status = error.localizedDescription
        }
    }

    func signOut() async {
        isLoading = true
        defer { isLoading = false }

        do {
            try await client.auth.signOut()
            isSignedIn = false
            signedInEmail = ""
            password = ""
            status = "You have signed out."
        } catch {
            status = error.localizedDescription
        }
    }

    private var validInput: Bool {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)

        guard cleanEmail.contains("@"), password.count >= 6 else {
            status = "Enter a valid email and a password of at least 6 characters."
            return false
        }

        return true
    }
}

struct AccountView: View {
    @StateObject private var auth = ZyroAuthModel()

    var body: some View {
        NavigationStack {
            ZStack {
                ZyroAdminStyle.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("ZYRO ACCOUNT")
                                .font(.largeTitle.weight(.black))
                                .tracking(1.5)
                                .foregroundStyle(.white)

                            Text("Your account. Your Zyro.")
                                .foregroundStyle(ZyroAdminStyle.muted)
                        }

                        VStack(alignment: .leading, spacing: 15) {
                            if auth.isResettingPassword {
                                Text("CREATE NEW PASSWORD")
                                    .font(.headline)
                                    .foregroundStyle(.white)

                                SecureField("New password", text: $auth.newPassword)
                                    .padding(14)
                                    .background(.white.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .foregroundStyle(.white)

                                Button {
                                    Task { await auth.updatePassword() }
                                } label: {
                                    accountButton("Update Password", icon: "key.fill")
                                }
                                .disabled(auth.isLoading)

                            } else if auth.isSignedIn {
                                Label("SIGNED IN", systemImage: "checkmark.shield.fill")
                                    .font(.headline)
                                    .foregroundStyle(ZyroAdminStyle.accent)

                                Text(auth.signedInEmail)
                                    .foregroundStyle(.white)

                                Button {
                                    Task { await auth.signOut() }
                                } label: {
                                    accountButton("Sign Out", icon: "rectangle.portrait.and.arrow.right")
                                }
                                .disabled(auth.isLoading)

                            } else {
                                Text("Sign in or create your Zyro account")
                                    .font(.headline)
                                    .foregroundStyle(.white)

                                TextField("Email address", text: $auth.email)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.emailAddress)
                                    .autocorrectionDisabled()
                                    .padding(14)
                                    .background(.white.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .foregroundStyle(.white)

                                SecureField("Password", text: $auth.password)
                                    .padding(14)
                                    .background(.white.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .foregroundStyle(.white)

                                Button {
                                    Task { await auth.signIn() }
                                } label: {
                                    accountButton("Sign In", icon: "person.fill")
                                }
                                .disabled(auth.isLoading)

                                Button {
                                    Task { await auth.signUp() }
                                } label: {
                                    accountButton("Create Account", icon: "person.badge.plus")
                                }
                                .disabled(auth.isLoading)

                                Button("Forgot Password?") {
                                    Task { await auth.resetPassword() }
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ZyroAdminStyle.accent)
                                .disabled(auth.isLoading)
                            }

                            if auth.isLoading {
                                ProgressView()
                                    .tint(ZyroAdminStyle.accent)
                            }

                            if !auth.status.isEmpty {
                                Text(auth.status)
                                    .font(.footnote)
                                    .foregroundStyle(ZyroAdminStyle.accent)
                            }
                        }
                        .padding(18)
                        .background(
                            ZyroAdminStyle.card,
                            in: RoundedRectangle(cornerRadius: 18)
                        )

                        Text("Staff access is separately verified by Zyro's server.")
                            .font(.caption)
                            .foregroundStyle(ZyroAdminStyle.muted)
                    }
                    .padding(16)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            await auth.restoreSession()
        }
        .onOpenURL { url in
            Task {
                await auth.handleIncomingURL(url)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func accountButton(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(15)
            .background(
                ZyroAdminStyle.accent,
                in: RoundedRectangle(cornerRadius: 12)
            )
    }
}

struct StaffDashboardView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                ZyroAdminStyle.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("STAFF CONTROL CENTER")
                                .font(.title2.weight(.black))
                                .tracking(1)
                                .foregroundStyle(.white)

                            Text("Internal tools and moderation")
                                .font(.caption)
                                .foregroundStyle(ZyroAdminStyle.muted)
                        }

                        HStack(spacing: 10) {
                            metric("USERS", icon: "person.2.fill")
                            metric("REPORTS", icon: "flag.fill")
                            metric("ALERTS", icon: "bell.badge.fill")
                        }

                        NavigationLink {
                            StaffUsersView()
                        } label: {
                            staffRow("User management",
                                     detail: "Review accounts and account status",
                                     icon: "person.2")
                        }

                        NavigationLink {
                            StaffReportsView()
                        } label: {
                            staffRow("Reports and tickets",
                                     detail: "Review user-submitted reports",
                                     icon: "tray.full")
                        }

                        NavigationLink {
                            StaffAuditView()
                        } label: {
                            staffRow("Staff audit log",
                                     detail: "Review administrative actions",
                                     icon: "doc.text.magnifyingglass")
                        }

                        Text("Backend connection required. No live user data or account actions are enabled yet.")
                            .font(.caption)
                            .foregroundStyle(ZyroAdminStyle.muted)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                ZyroAdminStyle.card,
                                in: RoundedRectangle(cornerRadius: 14)
                            )
                    }
                    .padding(16)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    private func metric(_ title: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: icon)
                .foregroundStyle(ZyroAdminStyle.accent)

            Text("—")
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text(title)
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(ZyroAdminStyle.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            ZyroAdminStyle.card,
            in: RoundedRectangle(cornerRadius: 14)
        )
    }

    private func staffRow(_ title: String, detail: String, icon: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(ZyroAdminStyle.accent)
                .frame(width: 38, height: 38)
                .background(
                    ZyroAdminStyle.accent.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 11)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)

                Text(detail)
                    .font(.caption)
                    .foregroundStyle(ZyroAdminStyle.muted)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(ZyroAdminStyle.muted)
        }
        .padding(14)
        .background(
            ZyroAdminStyle.card,
            in: RoundedRectangle(cornerRadius: 15)
        )
    }
}

private struct StaffEmptyState: View {
    let title: String
    let detail: String
    let icon: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 38))
                .foregroundStyle(ZyroAdminStyle.accent)

            Text(title)
                .font(.headline)
                .foregroundStyle(.white)

            Text(detail)
                .font(.caption)
                .foregroundStyle(ZyroAdminStyle.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(
            ZyroAdminStyle.card,
            in: RoundedRectangle(cornerRadius: 18)
        )
    }
}

struct StaffUsersView: View {
    var body: some View {
        ZStack {
            ZyroAdminStyle.background.ignoresSafeArea()
            StaffEmptyState(
                title: "User management",
                detail: "Connect the verified staff API to search accounts, review account status and issue secure password-reset links.",
                icon: "person.2"
            )
            .padding(16)
        }
        .navigationTitle("Users")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }
}

struct StaffReportsView: View {
    var body: some View {
        ZStack {
            ZyroAdminStyle.background.ignoresSafeArea()
            StaffEmptyState(
                title: "Reports and tickets",
                detail: "Reports will appear here once the reporting service and staff permissions are connected.",
                icon: "tray.full"
            )
            .padding(16)
        }
        .navigationTitle("Reports")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }
}

struct StaffAuditView: View {
    var body: some View {
        ZStack {
            ZyroAdminStyle.background.ignoresSafeArea()
            StaffEmptyState(
                title: "Audit log",
                detail: "Verified administrative actions will be recorded by the backend and shown here.",
                icon: "doc.text.magnifyingglass"
            )
            .padding(16)
        }
        .navigationTitle("Audit log")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }
}

struct LockedStaffView: View {
    var body: some View {
        ZStack {
            ZyroAdminStyle.background.ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(ZyroAdminStyle.accent)

                Text("STAFF ACCESS LOCKED")
                    .font(.title3.weight(.black))
                    .tracking(1)
                    .foregroundStyle(.white)

                Text("Staff tools only appear after Zyro's server verifies an authorized staff role.")
                    .font(.subheadline)
                    .foregroundStyle(ZyroAdminStyle.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(28)
        }
        .preferredColorScheme(.dark)
    }
}
