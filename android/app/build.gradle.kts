import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

val requiredSigningKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val missingSigningKeys = requiredSigningKeys.filter {
    keystoreProperties.getProperty(it).isNullOrBlank()
}
val hasReleaseSigning = keystorePropertiesFile.exists() && missingSigningKeys.isEmpty()

android {
    namespace = "et.gov.mol.safar.safar_driver_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "et.gov.mol.safar.safar_driver_mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                val storeFilePath = keystoreProperties.getProperty("storeFile")
                val storePasswordValue = keystoreProperties.getProperty("storePassword")
                val keyAliasValue = keystoreProperties.getProperty("keyAlias")
                val keyPasswordValue = keystoreProperties.getProperty("keyPassword")
                storeFile = file(requireNotNull(storeFilePath).trim())
                storePassword = requireNotNull(storePasswordValue)
                keyAlias = requireNotNull(keyAliasValue).trim()
                keyPassword = requireNotNull(keyPasswordValue)
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

if (!hasReleaseSigning) {
    val missingDetails = if (!keystorePropertiesFile.exists()) {
        "android/key.properties was not found."
    } else {
        "android/key.properties is missing required value(s): ${missingSigningKeys.joinToString(", ")}."
    }
    val appProjectPath = project.path
    val releaseSigningTaskPattern =
        Regex("^(assemble|bundle|package|install|validateSigning|sign).*Release")
    gradle.taskGraph.whenReady {
        val requestsReleaseBuild = allTasks.any { task ->
            task.project.path == appProjectPath &&
                releaseSigningTaskPattern.containsMatchIn(task.name)
        }
        if (requestsReleaseBuild) {
            throw GradleException(
                "Release build requires signing values in android/key.properties " +
                    "(storeFile, storePassword, keyAlias, keyPassword). $missingDetails " +
                    "Copy android/key.properties.example to android/key.properties and fill in " +
                    "your keystore values."
            )
        }
    }
}

flutter {
    source = "../.."
}
