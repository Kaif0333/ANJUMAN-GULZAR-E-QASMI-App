import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing config. `android/key.properties` is git-ignored and is written
// by CI from secrets. When it is absent (a fresh clone, or a debug build) we fall
// back to the debug keystore so `flutter run --release` still works locally.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseSigning = keystorePropertiesFile.exists()
if (hasReleaseSigning) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "org.anjumangulzareqasmi.app"

    // Pinned explicitly, NOT inherited from the Flutter tool.
    // Google Play requires targetSdk 36 for all new apps and updates from
    // 31 Aug 2026 — see docs/16-RESEARCH-FINDINGS.md §A1.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    // AGP 9 disables generated resources by default; the per-flavor app_name
    // resValue below fails configuration without this.
    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "org.anjumangulzareqasmi.app"
        // Flutter 3.44 defaults to minSdk 24, which already clears the 23 floor
        // that firebase_auth requires. Tracking the tool's default keeps us
        // aligned with what Flutter tests against; pin a literal here only if a
        // dependency ever demands higher.
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Two flavors, two Firebase projects. See docs/03-ARCHITECTURE.md.
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
            resValue("string", "app_name", "AGQ Dev")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Anjuman Gulzar-e-Qasmi")
        }
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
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
