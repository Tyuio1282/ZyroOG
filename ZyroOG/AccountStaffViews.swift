
import SwiftUI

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

    // Only call after the server verifies the signed-in user's role.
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

struct AccountView: View {
    @EnvironmentObject private var staff: StaffAccess

    var body: some View {
        NavigationStack {
            ZStack {
                ZyroAdminStyle.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.system(size: 42))
                                .foregroundStyle(ZyroAdminStyle.accent)

                            VStack(alignment: .leading, spacing: 3) {
                                Text("ZYRO ACCOUNT")
                                    .font(.title3.weight(.black))
                                    .tracking(1.5)
                                    .foregroundStyle(.white)

                                Text("Profile and account security")
                                    .font(.caption)
                                    .foregroundStyle(ZyroAdminStyle.muted)
                            }
                        }

                        panel {
                            Label("Sign-in is not connected yet",
                                  systemImage: "lock.shield")
                                .font(.headline)
                                .foregroundStyle(.white)

                            Text("Your Zyro account system will be connected to secure authentication. Account creation, password resets and staff roles will be handled by the server.")
                                .font(.subheadline)
                                .foregroundStyle(ZyroAdminStyle.muted)

                            Label("Staff status: \(staff.displayRole)",
                                  systemImage: "checkmark.shield")
                                .font(.caption.bold())
                                .foregroundStyle(ZyroAdminStyle.accent)
                        }

                        panel {
                            Label("Planned account features",
                                  systemImage: "person.badge.key")
                                .font(.headline)
                                .foregroundStyle(.white)

                            feature("Create and sign in to a Zyro account",
                                    "person.crop.circle.badge.plus")
                            feature("Secure password reset", "key.fill")
                            feature("Manage active sessions", "iphone")
                            feature("View account and app information",
                                    "info.circle")
                        }

                        Text("Account services are not active in this build.")
                            .font(.caption2)
                            .foregroundStyle(ZyroAdminStyle.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 6)
                    }
                    .padding(16)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    private func panel<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 13, content: content)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZyroAdminStyle.card,
                in: RoundedRectangle(cornerRadius: 18)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(.white.opacity(0.06))
            )
    }

    private func feature(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline)
            .foregroundStyle(ZyroAdminStyle.muted)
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

    private func staffRow(
        _ title: String,
        detail: String,
        icon: String
    ) -> some View {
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
