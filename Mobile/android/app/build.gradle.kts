import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

/**
 * AdMob application ID resolution:
 *   1. Gradle property `-PadmobReleaseAppId=…` (CI override).
 *   2. `admobReleaseAppId=…` in `android/local.properties`.
 *   3. Empty placeholder — Gradle will refuse to build a release APK and ask
 *      for the ID at build time, instead of silently shipping the dev ID.
 *
 * Debug builds always use Google's official sample ID
 * (ca-app-pub-3940256099942544~3347511713) so dev work never serves real ads.
 */
val localPropsFile = rootProject.file("local.properties")
val localProps = Properties()
if (localPropsFile.exists()) {
    localProps.load(FileInputStream(localPropsFile))
}

fun resolveAdMobReleaseId(): String {
    val cli = (project.findProperty("admobReleaseAppId") as String?)?.trim()
    if (!cli.isNullOrEmpty()) return cli
    val fromFile = localProps.getProperty("admobReleaseAppId")?.trim()
    if (!fromFile.isNullOrEmpty()) return fromFile
    return ""
}

android {
    namespace = "com.flux.finance.flux"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.flux.finance.flux"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        debug {
            manifestPlaceholders["admobAppId"] =
                "ca-app-pub-3940256099942544~3347511713"
        }
        release {
            signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            // This block is configured for every build, so only enforce release
            // requirements when a release task was actually requested.
            val isReleaseBuild = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
            if (isReleaseBuild && !keystorePropertiesFile.exists()) {
                logger.warn("WARNING: android/key.properties missing — release is signed with the DEBUG key; Play Store will reject it.")
            }
            val releaseId = resolveAdMobReleaseId()
            if (releaseId.isEmpty() && isReleaseBuild) {
                throw GradleException(
                    "admobReleaseAppId is not set. Provide it via " +
                        "`-PadmobReleaseAppId=ca-app-pub-XXXXX~YYYYY` on the " +
                        "Gradle command line, or in `android/local.properties` " +
                        "as `admobReleaseAppId=ca-app-pub-XXXXX~YYYYY`."
                )
            }
            manifestPlaceholders["admobAppId"] = releaseId.ifEmpty { "ca-app-pub-3940256099942544~3347511713" }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.3")
}
