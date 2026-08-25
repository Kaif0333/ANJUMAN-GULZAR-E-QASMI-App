import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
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
        // flutter_local_notifications (ADR-0021 D5) uses java.time on the
        // device; desugaring backports it below API 26.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "org.anjumangulzareqasmi.app"
        // minSdk is inherited from flutter.minSdkVersion (24 on Flutter 3.44), which clears the 23
        // floor firebase_auth requires. Documented as 24 in docs/16 §B — do not pin a literal here
        // unless a dependency demands higher.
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
            resValue("string", "app_name", "Anjuman Gulzar E Qasimi")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
