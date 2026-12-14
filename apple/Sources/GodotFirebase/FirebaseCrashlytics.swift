@preconcurrency import SwiftGodotRuntime
import Foundation
import FirebaseCore
import FirebaseCrashlytics

/// Crash reporting facade for the game. Collection is switched off in the
/// app's Info.plist (FirebaseCrashlyticsCollectionEnabled = NO) and turned on
/// only after the player's diagnostics consent reaches setCollectionEnabled.
@Godot
class GodotFirebaseCrashlytics: Object, @unchecked Sendable {
    @Callable
    func setCollectionEnabled(enabled: Bool) {
        guard FirebaseApp.app() != nil else { return }
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(enabled)
    }

    @Callable
    func setUserId(userId: String) {
        guard FirebaseApp.app() != nil else { return }
        Crashlytics.crashlytics().setUserID(userId)
    }

    @Callable
    func logMessage(message: String) {
        guard FirebaseApp.app() != nil else { return }
        Crashlytics.crashlytics().log(message)
    }

    @Callable
    func recordError(message: String) {
        guard FirebaseApp.app() != nil else { return }
        let error = NSError(
            domain: "GodotFirebase",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
        Crashlytics.crashlytics().record(error: error)
    }
}
