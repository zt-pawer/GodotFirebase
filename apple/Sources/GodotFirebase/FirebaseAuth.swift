@preconcurrency import SwiftGodotRuntime
import Foundation
import StoreKit
#if os(iOS)
import UIKit
#endif
import FirebaseCore
import FirebaseAuth

@Godot
class GodotFirebaseAuth: Object, @unchecked Sendable {
    @Signal var sign_in_success: SignalWithArguments<String>
    @Signal var sign_in_failed: SignalWithArguments<String>
    @Signal var sign_out_success: SimpleSignal
    @Signal var sign_out_failed: SignalWithArguments<String>
    @Signal var link_success: SignalWithArguments<String>
    @Signal var link_failed: SignalWithArguments<String>
    @Signal var custom_token_sign_in_success: SignalWithArguments<String>
    @Signal var custom_token_sign_in_failed: SignalWithArguments<String>
    @Signal var id_token_success: SignalWithArguments<String>
    @Signal var id_token_failed: SignalWithArguments<String>
    @Signal var environment_resolved: SignalWithArguments<String>
    @Signal var environment_failed: SignalWithArguments<String>
    @Signal var manage_subscriptions_failed: SignalWithArguments<String>

    private var _isConfigured = false

    @Callable
    func configure() {
        _ = configureWithPlist(plistName: "GoogleService-Info")
    }

    @Callable
    func configureWithPlist(plistName: String) -> Bool {
        guard !_isConfigured else { return true }
        let name = plistName.isEmpty ? "GoogleService-Info" : plistName
        let mainBundle = Bundle.main
        let frameworkBundle = Bundle(for: GodotFirebaseAuth.self)
        let plistPath = mainBundle.path(forResource: name, ofType: "plist")
                     ?? frameworkBundle.path(forResource: name, ofType: "plist")
        guard let plistPath, let options = FirebaseOptions(contentsOfFile: plistPath) else {
            // Never silently fall back to the default GoogleService-Info.plist when an
            // explicit non-default plist (e.g. GoogleService-Info-dev) was requested.
            if name == "GoogleService-Info" {
                FirebaseApp.configure()
                _isConfigured = true
                return true
            }
            return false
        }
        FirebaseApp.configure(options: options)
        _isConfigured = true
        return true
    }

    @Callable
    func resolveStoreEnvironment() {
        Task { [weak self] in
            do {
                let result = try await AppTransaction.shared
                switch result {
                case .verified(let appTx):
                    let env = appTx.environment.rawValue
                    DispatchQueue.main.async {
                        self?.environment_resolved.emit(env)
                    }
                case .unverified(_, let error):
                    let msg = "Unverified AppTransaction: \(error.localizedDescription)"
                    DispatchQueue.main.async {
                        self?.environment_failed.emit(msg)
                    }
                }
            } catch {
                let msg = error.localizedDescription
                DispatchQueue.main.async {
                    self?.environment_failed.emit(msg)
                }
            }
        }
    }

    @Callable
    func showManageSubscriptions() -> Bool {
        #if os(iOS)
        guard let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else {
            return false
        }
        Task { @MainActor [weak self] in
            do {
                try await AppStore.showManageSubscriptions(in: windowScene)
            } catch {
                self?.manage_subscriptions_failed.emit(error.localizedDescription)
            }
        }
        return true
        #else
        return false
        #endif
    }

    @Callable
    func isConfigured() -> Bool { return _isConfigured }

    @Callable
    func isUserSignedIn() -> Bool {
        guard FirebaseApp.app() != nil else { return false }
        return Auth.auth().currentUser != nil
    }

    @Callable
    func getCurrentUserUid() -> String {
        guard FirebaseApp.app() != nil else { return "" }
        return Auth.auth().currentUser?.uid ?? ""
    }

    @Callable
    func signInAnonymously() {
        guard FirebaseApp.app() != nil else { sign_in_failed.emit("Firebase not configured"); return }
        Auth.auth().signInAnonymously { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.sign_in_failed.emit(msg) }
                else if let uid { self.sign_in_success.emit(uid) }
                else { self.sign_in_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func signOut() {
        guard FirebaseApp.app() != nil else { sign_out_failed.emit("Firebase not configured"); return }
        do {
            try Auth.auth().signOut()
            sign_out_success.emit()
        } catch {
            sign_out_failed.emit(error.localizedDescription)
        }
    }

    @Callable
    func signInWithCustomToken(customToken: String) {
        guard FirebaseApp.app() != nil else { custom_token_sign_in_failed.emit("Firebase not configured"); return }
        Auth.auth().signIn(withCustomToken: customToken) { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.custom_token_sign_in_failed.emit(msg) }
                else if let uid { self.custom_token_sign_in_success.emit(uid) }
                else { self.custom_token_sign_in_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func getIdToken(forceRefresh: Bool) {
        guard FirebaseApp.app() != nil else { id_token_failed.emit("Firebase not configured"); return }
        guard let user = Auth.auth().currentUser else { id_token_failed.emit("No user signed in"); return }
        user.getIDTokenForcingRefresh(forceRefresh) { [weak self] token, error in
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.id_token_failed.emit(msg) }
                else if let token { self.id_token_success.emit(token) }
                else { self.id_token_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func signInWithApple(idToken: String, rawNonce: String) {
        guard FirebaseApp.app() != nil else { sign_in_failed.emit("Firebase not configured"); return }
        let credential = OAuthProvider.credential(providerID: .apple, idToken: idToken, rawNonce: rawNonce)
        Auth.auth().signIn(with: credential) { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.sign_in_failed.emit(msg) }
                else if let uid { self.sign_in_success.emit(uid) }
                else { self.sign_in_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func linkWithApple(idToken: String, rawNonce: String) {
        guard let currentUser = Auth.auth().currentUser else { link_failed.emit("No user signed in"); return }
        let credential = OAuthProvider.credential(providerID: .apple, idToken: idToken, rawNonce: rawNonce)
        currentUser.link(with: credential) { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.link_failed.emit(msg) }
                else if let uid { self.link_success.emit(uid) }
                else { self.link_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func signInWithGoogle(idToken: String, accessToken: String) {
        guard FirebaseApp.app() != nil else { sign_in_failed.emit("Firebase not configured"); return }
        let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: accessToken)
        Auth.auth().signIn(with: credential) { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.sign_in_failed.emit(msg) }
                else if let uid { self.sign_in_success.emit(uid) }
                else { self.sign_in_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func linkWithGoogle(idToken: String, accessToken: String) {
        guard let currentUser = Auth.auth().currentUser else { link_failed.emit("No user signed in"); return }
        let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: accessToken)
        currentUser.link(with: credential) { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.link_failed.emit(msg) }
                else if let uid { self.link_success.emit(uid) }
                else { self.link_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func signInWithFacebook(accessToken: String) {
        guard FirebaseApp.app() != nil else { sign_in_failed.emit("Firebase not configured"); return }
        let credential = FacebookAuthProvider.credential(withAccessToken: accessToken)
        Auth.auth().signIn(with: credential) { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.sign_in_failed.emit(msg) }
                else if let uid { self.sign_in_success.emit(uid) }
                else { self.sign_in_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func linkWithFacebook(accessToken: String) {
        guard let currentUser = Auth.auth().currentUser else { link_failed.emit("No user signed in"); return }
        let credential = FacebookAuthProvider.credential(withAccessToken: accessToken)
        currentUser.link(with: credential) { [weak self] result, error in
            let uid = result?.user.uid
            let msg = error?.localizedDescription
            DispatchQueue.main.async {
                guard let self else { return }
                if let msg { self.link_failed.emit(msg) }
                else if let uid { self.link_success.emit(uid) }
                else { self.link_failed.emit("Unknown error") }
            }
        }
    }

    @Callable
    func signInWithGameCenter() {
        guard FirebaseApp.app() != nil else { sign_in_failed.emit("Firebase not configured"); return }
        GameCenterAuthProvider.getCredential { [weak self] credential, error in
            let credentialMsg = error?.localizedDescription
            guard let credential else {
                let msg = credentialMsg ?? "Failed to retrieve Game Center credential"
                DispatchQueue.main.async { self?.sign_in_failed.emit(msg) }
                return
            }
            Auth.auth().signIn(with: credential) { result, error in
                let uid = result?.user.uid
                let msg = error?.localizedDescription
                DispatchQueue.main.async {
                    guard let self else { return }
                    if let msg { self.sign_in_failed.emit(msg) }
                    else if let uid { self.sign_in_success.emit(uid) }
                    else { self.sign_in_failed.emit("Unknown error") }
                }
            }
        }
    }

    @Callable
    func linkWithGameCenter() {
        guard let currentUser = Auth.auth().currentUser else { link_failed.emit("No user signed in"); return }
        GameCenterAuthProvider.getCredential { [weak self] credential, error in
            let credentialMsg = error?.localizedDescription
            guard let credential else {
                let msg = credentialMsg ?? "Failed to retrieve Game Center credential"
                DispatchQueue.main.async { self?.link_failed.emit(msg) }
                return
            }
            currentUser.link(with: credential) { result, error in
                let uid = result?.user.uid
                let msg = error?.localizedDescription
                DispatchQueue.main.async {
                    guard let self else { return }
                    if let msg { self.link_failed.emit(msg) }
                    else if let uid { self.link_success.emit(uid) }
                    else { self.link_failed.emit("Unknown error") }
                }
            }
        }
    }

    @Callable
    func signInWithPlayGames(serverAuthCode: String) {
        sign_in_failed.emit("Play Games sign-in is not available on iOS/macOS")
    }

    @Callable
    func linkWithPlayGames(serverAuthCode: String) {
        link_failed.emit("Play Games sign-in is not available on iOS/macOS")
    }
}
