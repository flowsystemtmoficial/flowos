import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.flow_os"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    val keystorePropertiesFile = rootProject.file("key.properties")
    val keystoreProperties = Properties()
    if (keystorePropertiesFile.exists()) {
        keystoreProperties.load(keystorePropertiesFile.inputStream())
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as? String
            keyPassword = keystoreProperties["keyPassword"] as? String
            storeFile = keystoreProperties["storeFile"]?.let { rootProject.file(it) }
            storePassword = keystoreProperties["storePassword"] as? String
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Necessário para flutter_local_notifications (lembretes agendados).
        isCoreLibraryDesugaringEnabled = true
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html)
        applicationId = "com.example.flow_os"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    flavorDimensions += "product"

    productFlavors {
        create("autoflow") {
            dimension = "product"
            applicationId = "com.example.flow_os.autoflow"
        }
        create("alinhamento") {
            dimension = "product"
            applicationId = "com.example.flow_os.alinhamento"
        }
        create("corretorlink") {
            dimension = "product"
            applicationId = "com.example.flow_os.corretorlink"
        }
        create("imobgrowth") {
            dimension = "product"
            applicationId = "com.example.flow_os.imobgrowth"
        }
        create("bioflow") {
            dimension = "product"
            applicationId = "com.example.flow_os.bioflow"
        }
        create("grillflow") {
            dimension = "product"
            applicationId = System.getenv("PACKAGE_ID") ?: "com.example.flow_os.grillflow"
        }
        create("barberflow") {
            dimension = "product"
            applicationId = System.getenv("PACKAGE_ID") ?: "com.example.flow_os"
        }
        create("tracker") {
            dimension = "product"
            applicationId = "com.sentinelagps.tracker"
        }
        create("admin") {
            dimension = "product"
            // Sem applicationIdSuffix, assume o ID base (com.example.flow_os)
        }
        create("fitflow") {
            dimension = "product"
            // White Label: lê o package ID da variável de ambiente PACKAGE_ID.
            // Quando não definida (build local padrão), usa o ID do FitFlow oficial.
            // Exemplo de uso no build_client.sh:
            //   export PACKAGE_ID="br.com.titanfit.app"
            //   flutter build appbundle --flavor fitflow ...
            applicationId = System.getenv("PACKAGE_ID") ?: "com.fightflow.fightflow_app"
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// androidx.core 1.19+ exige AGP 9.1+. Fixamos 1.17.0 enquanto o AGP for 9.0.x.
configurations.all {
    resolutionStrategy {
        force("androidx.core:core:1.17.0", "androidx.core:core-ktx:1.17.0")
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
