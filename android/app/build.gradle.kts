import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Signing keys come from key.properties locally, from env vars on CI.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.hacan359.tonkatsubox"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.hacan359.tonkatsubox"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Release keys come from key.properties locally, env vars on CI.
        // Without either, the release build falls back to the debug key so the
        // APK stays installable (but is not publishable).
        val storePath =
            System.getenv("KEYSTORE_PATH")
                ?: keystoreProperties.getProperty("storeFile", "")

        if (storePath.isNotEmpty()) {
            create("release") {
                storeFile = file(storePath)
                storePassword =
                    System.getenv("KEYSTORE_PASSWORD")
                        ?: keystoreProperties.getProperty("storePassword", "")
                keyAlias =
                    System.getenv("KEY_ALIAS")
                        ?: keystoreProperties.getProperty("keyAlias", "")
                keyPassword =
                    System.getenv("KEY_PASSWORD")
                        ?: keystoreProperties.getProperty("keyPassword", "")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
