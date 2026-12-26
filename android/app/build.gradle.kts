import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

val googleTestAdmobAppId = "ca-app-pub-3940256099942544~3347511713"
val configuredAdmobAppId =
    (project.findProperty("ADMOB_APP_ID_ANDROID") as String?)?.trim()
        ?: System.getenv("ADMOB_APP_ID_ANDROID")?.trim()
        ?: ""

android {
    namespace = "com.dillia.dillia"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    defaultConfig {
        applicationId = "com.dillia.dillia"
        // minSdk 24: purchases_flutter (Android 7.0 / API 24),
        // google_mobile_ads, flutter_tts ve Firebase eklentileri en az 24 ister.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        manifestPlaceholders["appName"] = "Dillia"
        manifestPlaceholders["admobAppId"] =
            configuredAdmobAppId.ifEmpty { googleTestAdmobAppId }
    }

    buildTypes {
        debug {
            isMinifyEnabled = false
        }
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                // key.properties yokken yalnizca yerel gelistirme bayragi aciksa
                // debug anahtarina duser; CI/yayin derlemesi imzasiz cikmaz.
                val allowDebugSign =
                    (project.findProperty("allowDebugSignRelease") as String?) == "true"
                if (allowDebugSign) {
                    logger.warn(
                        "UYARI: android/key.properties bulunamadi, allowDebugSignRelease=true ile imzalaniyor."
                    )
                    signingConfig = signingConfigs.getByName("debug")
                } else {
                    logger.warn(
                        "UYARI: Yayin imzasi icin android/key.properties yapilandirilmalidir (key.properties.example dosyasina bakin)."
                    )
                }
            }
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
