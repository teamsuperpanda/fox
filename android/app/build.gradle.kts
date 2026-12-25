plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}
import java.util.Properties
import java.io.FileInputStream

// Load keystore properties from a gitignored properties file (key.properties,
// keystore.properties or local.properties) or from environment variables.
// Signing values are never committed.
val possibleProps = listOf("key.properties", "keystore.properties", "local.properties")
val keystoreProperties = Properties()
val keystorePropertiesFile = possibleProps.map { rootProject.file(it) }.firstOrNull { it.exists() }
if (keystorePropertiesFile != null) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

fun prop(key: String): String? {
    val fromFile = if (keystoreProperties.isEmpty) null else keystoreProperties.getProperty(key)
    if (!fromFile.isNullOrBlank()) return fromFile
    val envKey = System.getenv(key.uppercase())
    if (!envKey.isNullOrBlank()) return envKey
    return null
}

val releaseStoreFile = prop("storeFile") ?: prop("KEYSTORE_PATH")
val releaseStorePassword = prop("storePassword") ?: prop("KEYSTORE_PASSWORD")
val releaseKeyAlias = prop("keyAlias") ?: prop("KEY_ALIAS")
val releaseKeyPassword = prop("keyPassword") ?: prop("KEY_PASSWORD")
// Resolved relative to android/app/, matching the docs.
val releaseKeystoreFile = releaseStoreFile?.let { file(it) }
val hasReleaseSigning = releaseKeystoreFile != null &&
    releaseStorePassword != null &&
    releaseKeyAlias != null &&
    releaseKeyPassword != null

android {
    namespace = "com.teamsuperpanda.fox"
    // Pinned to 37: flutter_local_notifications 23 and androidx.core 1.19 require API 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Application ID for publishing
        applicationId = "com.teamsuperpanda.fox"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            // Only used when every value is present. No repo keystore is picked
            // up implicitly and the debug key is never used for a release.
            if (hasReleaseSigning) {
                storeFile = releaseKeystoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        // Single release block. There used to be two; the first silently signed
        // release builds with the debug key.
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

dependencies {
    // flutter_local_notifications uses Java 8+ APIs such as java.time.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// Fail a release build without a keystore instead of producing an AAB that
// Play rejects, and do it only when a release task actually runs so debug
// builds still work without signing secrets.
tasks.matching {
    it.name == "bundleRelease" || it.name == "assembleRelease"
}.configureEach {
    doFirst {
        if (!hasReleaseSigning) {
            throw GradleException(
                "Release signing is not configured. Add storeFile, storePassword, " +
                    "keyAlias and keyPassword to android/key.properties (gitignored), " +
                    "or set KEYSTORE_PATH, KEYSTORE_PASSWORD, KEY_ALIAS and KEY_PASSWORD. " +
                    "See CONTRIBUTING.md."
            )
        }
        // A storeFile that does not resolve is as unbuildable as a missing one,
        // and Gradle would otherwise fail later with an opaque signing error.
        val keystore = releaseKeystoreFile
        if (keystore != null && !keystore.exists()) {
            throw GradleException(
                "Release keystore not found at ${keystore.absolutePath}. storeFile is " +
                    "resolved relative to android/app/, so ../upload-keystore.jks means " +
                    "android/upload-keystore.jks. See CONTRIBUTING.md."
            )
        }
    }
}
