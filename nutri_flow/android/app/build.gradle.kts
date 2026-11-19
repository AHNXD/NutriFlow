import java.util.Properties

plugins {
    id("com.android.application")
    // Kotlin: android.builtInKotlin=false (gradle.properties), so the Flutter
    // Gradle plugin applies kotlin-android itself, as in Flutter's template.
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties (git-ignored; see
// key.properties.example). Debug builds never read it. A release build
// without it stops with a message instead of being signed with the debug
// key, which anyone with the Android SDK has.
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties =
    Properties().apply {
        if (keyPropertiesFile.isFile) keyPropertiesFile.inputStream().use { load(it) }
    }
val releaseKeyNames = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val releaseKeyStore = keyProperties.getProperty("storeFile")?.let { rootProject.file(it) }

/** Why the release key cannot be used, or null when it can. */
val releaseSigningProblem: String? =
    when {
        !keyPropertiesFile.isFile ->
            "${keyPropertiesFile.path} is missing."
        releaseKeyNames.any { keyProperties.getProperty(it).isNullOrBlank() } ->
            "${keyPropertiesFile.path} must set " +
                releaseKeyNames.filter { keyProperties.getProperty(it).isNullOrBlank() }
                    .joinToString() + "."
        releaseKeyStore?.isFile != true ->
            "the keystore named by storeFile in ${keyPropertiesFile.path} " +
                "does not exist (${releaseKeyStore?.path})."
        else -> null
    }

android {
    namespace = "com.techtoc.nutriflow"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The Play Store identity: it can never change once published.
        // (The iOS bundle id is com.TechToc.nutriFlow; the stores do not
        // need the two to match.)
        applicationId = "com.techtoc.nutriflow"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (releaseSigningProblem == null) {
                storeFile = releaseKeyStore
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Never the debug key: without key.properties the release build
            // fails (below) rather than produce an APK signed with it.
            signingConfig =
                if (releaseSigningProblem == null) signingConfigs.getByName("release") else null
            // R8 code shrinking and resource shrinking (Flutter's default,
            // stated here so it is not lost by accident). Dart code is
            // obfuscated separately: flutter build ... --obfuscate
            // --split-debug-info=<dir> (see nutri_flow/README.md).
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

// Only when a release artifact is actually being built: configuring the
// project (flutter build apk --debug, IDE sync) works without the key.
gradle.taskGraph.whenReady {
    val buildsRelease =
        allTasks.any { task ->
            task.project == project &&
                Regex("^(assemble|bundle|package|sign|install)Release.*").matches(task.name)
        }
    if (buildsRelease && releaseSigningProblem != null) {
        throw GradleException(
            "Release signing is not set up: $releaseSigningProblem\n" +
                "Copy android/key.properties.example to android/key.properties and fill " +
                "it in with the upload keystore (see the comments in that file). Release " +
                "builds are never signed with the debug key.",
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
