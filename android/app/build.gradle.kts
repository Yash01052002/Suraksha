import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// ============================================================
// RELEASE SIGNING CONFIGURATION
// ============================================================

val keystoreProperties = Properties()

val keystorePropertiesFile =
    rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(
        FileInputStream(keystorePropertiesFile)
    )
}

android {
    namespace = "com.example.suraksha"

    compileSdk = 36

    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility =
            JavaVersion.VERSION_17

        targetCompatibility =
            JavaVersion.VERSION_17

        isCoreLibraryDesugaringEnabled =
            true
    }

    defaultConfig {
        applicationId =
            "com.example.suraksha"

        minSdk =
            flutter.minSdkVersion

        targetSdk =
            36

        versionCode =
            flutter.versionCode

        versionName =
            flutter.versionName
    }

    // ========================================================
    // SIGNING CONFIGS
    // ========================================================

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias =
                    keystoreProperties[
                        "keyAlias"
                    ] as String

                keyPassword =
                    keystoreProperties[
                        "keyPassword"
                    ] as String

                storeFile =
                    file(
                        keystoreProperties[
                            "storeFile"
                        ] as String
                    )

                storePassword =
                    keystoreProperties[
                        "storePassword"
                    ] as String
            }
        }
    }

    // ========================================================
    // BUILD TYPES
    // ========================================================

    buildTypes {
        release {
            signingConfig =
                signingConfigs.getByName(
                    "release"
                )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget =
            org.jetbrains.kotlin.gradle.dsl
                .JvmTarget.JVM_17
    }
}

dependencies {
    implementation(
        "com.google.android.gms:play-services-wearable:20.0.1"
    )

    coreLibraryDesugaring(
        "com.android.tools:desugar_jdk_libs:2.1.5"
    )
}

flutter {
    source = "../.."
}