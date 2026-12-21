import java.util.Properties

plugins {
    id("com.android.application")
    // Apply the Flutter Gradle plugin after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyPropertiesFile = rootProject.file("key.properties")
val releaseKeyProperties = Properties().apply {
    if (releaseKeyPropertiesFile.isFile) {
        releaseKeyPropertiesFile.inputStream().use { load(it) }
    }
}
val requiredReleaseSigningProperties = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val missingReleaseSigningProperties = requiredReleaseSigningProperties.filter {
    releaseKeyProperties.getProperty(it).isNullOrBlank()
}
val releaseStoreFile = releaseKeyProperties.getProperty("storeFile")
    ?.takeIf { it.isNotBlank() }
    ?.let { rootProject.file(it) }
if (releaseKeyPropertiesFile.isFile &&
    (missingReleaseSigningProperties.isNotEmpty() || releaseStoreFile?.isFile != true)
) {
    throw GradleException(
        "Invalid android/key.properties: provide non-empty storeFile, storePassword, " +
            "keyAlias and keyPassword, and ensure storeFile exists.",
    )
}

android {
    namespace = "io.github.calmcrow.liumo"
    ndkVersion = "28.1.13356709"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.calmcrow.liumo"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseKeyPropertiesFile.isFile) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = releaseKeyProperties.getProperty("storePassword")
                keyAlias = releaseKeyProperties.getProperty("keyAlias")
                keyPassword = releaseKeyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (!releaseKeyPropertiesFile.isFile) {
                throw GradleException(
                    "Release signing is not configured. Create android/key.properties with " +
                        "storeFile, storePassword, keyAlias and keyPassword.",
                )
            }
            signingConfig = signingConfigs.getByName("release")
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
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
