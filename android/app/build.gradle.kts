import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // Firebase: lee android/app/google-services.json (Fase 9).
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma de release: si existe android/key.properties (no versionado, ver
// android/.gitignore) se firma con esa clave; si no, el release cae a la
// firma de debug para que la app siempre compile en cualquier máquina.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) {
        FileInputStream(file).use { load(it) }
    }
}
val hasReleaseKeystore = keystoreProperties.containsKey("keyAlias")

android {
    namespace = "com.awachipipi.gastos"
    // flutter_local_notifications 23+ exige compileSdk 37 como mínimo.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Requerido por flutter_local_notifications (desugaring de java.time).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.awachipipi.gastos"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://docs.flutter.dev/deployment/android#reference-the-build-number)
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = rootProject.file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                // Sin clave de release disponible: se firma con la de debug
                // para que la app siempre compile (no publicar así).
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
