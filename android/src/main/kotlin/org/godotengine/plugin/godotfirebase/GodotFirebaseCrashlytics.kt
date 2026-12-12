package org.godotengine.plugin.godotfirebase

import com.google.firebase.FirebaseApp
import com.google.firebase.crashlytics.FirebaseCrashlytics
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

// Collection is disabled in this module's manifest
// (firebase_crashlytics_collection_enabled=false) and switched on only after
// the player's diagnostics consent reaches setCollectionEnabled. Every call is
// a no-op until FirebaseApp has been initialised by GodotFirebaseAuth.configure().
class GodotFirebaseCrashlytics(godot: Godot) : GodotPlugin(godot) {

    override fun getPluginName() = "GodotFirebaseCrashlytics"

    private fun crashlytics(): FirebaseCrashlytics? {
        val context = activity ?: return null
        if (FirebaseApp.getApps(context).isEmpty()) return null
        return FirebaseCrashlytics.getInstance()
    }

    @UsedByGodot
    fun setCollectionEnabled(enabled: Boolean) {
        crashlytics()?.setCrashlyticsCollectionEnabled(enabled)
    }

    @UsedByGodot
    fun setUserId(userId: String) {
        crashlytics()?.setUserId(userId)
    }

    @UsedByGodot
    fun logMessage(message: String) {
        crashlytics()?.log(message)
    }

    @UsedByGodot
    fun recordError(message: String) {
        crashlytics()?.recordException(RuntimeException(message))
    }
}
