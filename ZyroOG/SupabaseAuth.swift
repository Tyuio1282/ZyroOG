
import SwiftUI
import Supabase

@MainActor
final class ZyroAuthModel: ObservableObject {
    private let client = SupabaseClient(
        supabaseURL: SupabaseConfig.projectURL,
        supabaseKey: SupabaseConfig.publishableKey
    )

    @Published var email = ""
    @Published var password = ""
    @Published private(set) var isSignedIn = false
    @Published private(set) var signedInEmail = ""
    @Published var status = ""
    @Published private(set) var isLoading = false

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
                email: email.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            status = "If an account exists, a password reset email will be sent."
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
        let cleanEmail = email.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard cleanEmail.contains("@"), password.count >= 6 else {
            status = "Enter a valid email and a password of at least 6 characters."
            return false
        }

        return true
    }
}
