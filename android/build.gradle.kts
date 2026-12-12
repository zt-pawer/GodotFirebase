plugins {
    id("com.android.library") version "8.7.3"
    id("org.jetbrains.kotlin.android") version "2.2.0"
}

// The Android exporter strips any .gdextension config declaring
// android_aar_plugin = true from the main project PCK (it expects the AAR
// itself to carry it). Copy the canonical demo copy into this module's own
// assets so it ends up bundled in the .aar and merged into the final APK.
val pluginAssetsDir = layout.buildDirectory.dir("generated/assets/godotFirebasePlugin")

tasks.register<Copy>("copyGdextensionConfigToAssets") {
    from(layout.projectDirectory.file("../demo/addons/GodotFirebase/godot_firebase.gdextension"))
    into(pluginAssetsDir.map { it.dir("addons/GodotFirebase") })
}

android {
    namespace = "org.godotengine.plugin.godotfirebase"
    compileSdk = 34
    ndkVersion = "28.0.12674087"

    defaultConfig {
        minSdk = 24
        targetSdk = 34

        ndk {
            abiFilters.add("arm64-v8a")
        }
    }

    externalNativeBuild {
        cmake {
            path = file("CMakeLists.txt")
            version = "4.1.2"
        }
    }

    buildTypes {
        debug {
        }
        release {
            isMinifyEnabled = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }

    sourceSets {
        getByName("main") {
            assets.srcDir(pluginAssetsDir)
        }
    }
}

tasks.named("preBuild") {
    dependsOn("copyGdextensionConfigToAssets")
}

dependencies {
    compileOnly("org.godotengine:godot:4.7.1.stable")

    // No com.google.gms.google-services plugin: this is a library module, not
    // an application module, and Godot's exported Android project is
    // generated at export time, not available at plugin-build time. Instead,
    // configure() reads google-services.json directly at runtime (mirroring
    // how the iOS side parses GoogleService-Info.plist directly) and builds
    // FirebaseOptions manually -- see GodotFirebaseAuth.kt.
    implementation(platform("com.google.firebase:firebase-bom:34.16.0"))
    implementation("com.google.firebase:firebase-auth")
    implementation("com.google.firebase:firebase-appcheck-playintegrity")
    implementation("com.google.firebase:firebase-appcheck-debug")
    implementation("com.google.firebase:firebase-crashlytics")
    implementation("com.google.firebase:firebase-crashlytics-ndk")
}

// Copies build outputs into the demo's addon bin/ dir, matching the paths
// referenced by godot_firebase.gdextension and GodotFirebaseExportPlugin.gd.
val demoAddonBinDir = layout.projectDirectory.dir("../demo/addons/GodotFirebase/bin/android")

listOf("debug", "release").forEach { variant ->
    val variantCapitalized = variant.replaceFirstChar { it.uppercase() }

    tasks.register<Copy>("copy${variantCapitalized}AARToDemoAddons") {
        dependsOn("assemble$variantCapitalized")
        from(layout.buildDirectory.file("outputs/aar/GodotFirebase-$variant.aar"))
        into(demoAddonBinDir.dir(variant))
    }

    tasks.register<Copy>("copy${variantCapitalized}SharedLibs") {
        dependsOn("merge${variantCapitalized}NativeLibs")
        from(layout.buildDirectory.dir("intermediates/merged_native_libs/$variant/merge${variantCapitalized}NativeLibs/out/lib/arm64-v8a")) {
            include("libGodotFirebase.so")
        }
        into(demoAddonBinDir.dir("$variant/arm64-v8a"))
    }
}

tasks.register("copyToDemoAddons") {
    dependsOn(
        "copyDebugAARToDemoAddons",
        "copyReleaseAARToDemoAddons",
        "copyDebugSharedLibs",
        "copyReleaseSharedLibs",
    )
}
