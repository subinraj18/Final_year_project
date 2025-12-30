plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.example.pill_project"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "29.0.13599879"

    defaultConfig {
        applicationId = "com.example.pill_project"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // ✅ Enable multidex
        multiDexEnabled = true
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Using debug signing for now so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // ✅ Enable Java 17 + desugaring
    compileOptions {
        isCoreLibraryDesugaringEnabled  = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.multidex:multidex:2.0.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
    implementation(platform("com.google.firebase:firebase-bom:32.7.0"))
    implementation("com.google.firebase:firebase-messaging")
    implementation("com.google.firebase:firebase-analytics")
}
// FILE: android/app/build.gradle.kts
// Paste this at the very bottom, replacing the previous fix

// FILE: android/app/build.gradle.kts
// Add this to the very bottom of the file

configurations.all {
    resolutionStrategy {
        eachDependency {
            // Fix 1: Force Browser to a version compatible with your AGP
            if (requested.group == "androidx.browser") {
                useVersion("1.8.0")
            }

            // Fix 2: Force Core & Core-KTX to a stable version
            if (requested.group == "androidx.core") {
                useVersion("1.13.1")
            }

            // Fix 3: Force Activity to a stable version
            if (requested.group == "androidx.activity") {
                useVersion("1.9.3")
            }
        }
    }
}