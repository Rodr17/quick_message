import java.util.Properties
import java.io.FileInputStream
import groovy.json.JsonSlurper

plugins {
    id("com.android.application")
    id("kotlin-android")

    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    
    id("com.google.gms.google-services")
}

dependencies {
  coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")

  // FileProvider para entregar el APK de actualización al instalador
  implementation("androidx.core:core-ktx:1.15.0")

  // Import the Firebase BoM
  implementation(platform("com.google.firebase:firebase-bom:34.8.0"))


  // TODO: Add the dependencies for Firebase products you want to use
  // When using the BoM, don't specify versions in Firebase dependencies
  implementation("com.google.firebase:firebase-analytics")


  // Add the dependencies for any other desired Firebase products
  // https://firebase.google.com/docs/android/setup#available-libraries

  implementation("com.google.firebase:firebase-perf")
  // implementation("com.google.firebase:firebase-auth-ktx")
  // implementation("com.google.firebase:firebase-firestore-ktx")
  // implementation("com.google.firebase:firebase-storage-ktx")
}

//  Si no existe, el build de release firma con la debug key
//  (útil para desarrollo local sin haber generado keystore aún).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.burojuridico.quickmessage"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // Navigation SDK includes its own extended Maps SDK; exclude the standalone one
    // to avoid duplicate class errors with google_maps_flutter.
    configurations.all {
        exclude(group = "com.google.android.gms", module = "play-services-maps")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.burojuridico.quickmessage"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion // Navigation SDK requires API 23+
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")

                val storeFilePath = keystoreProperties.getProperty("storeFile")
                storeFile = storeFilePath?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    // Entornos: prod (quick-message-dc139, mismo paquete que ya tienen los
    // conductores) y dev (app-d2d-qm, se instala junto a prod). Cada uno trae
    // su google-services.json en src/<flavor>/; la clave de Maps se lee de ahí.
    flavorDimensions += "entorno"
    productFlavors {
        create("prod") {
            dimension = "entorno"
            manifestPlaceholders["appLabel"] = "Quick Message D2D"
            manifestPlaceholders["mapsApiKey"] = firebaseAndroidApiKey("prod")
        }
        create("dev") {
            dimension = "entorno"
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
            manifestPlaceholders["appLabel"] = "QM D2D (dev)"
            manifestPlaceholders["mapsApiKey"] = firebaseAndroidApiKey("dev")
        }
    }

    buildTypes {
        release {
            // Si key.properties existe, firma con la keystore real.
            // Si no, firma con debug key (modo compat para desarrollo local).
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")

                isMinifyEnabled = true
                isShrinkResources = true
                proguardFiles(
                    getDefaultProguardFile("proguard-android-optimize.txt"),
                    "proguard-rules.pro"
                )
            } else {
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }

    applicationVariants.all {
        val variant = this
        outputs.all {
            val output = this as com.android.build.gradle.internal.api.BaseVariantOutputImpl
            val abi = output.getFilter(com.android.build.OutputFile.ABI)
            val abiName = if (abi != null) "-$abi" else ""
            
            output.outputFileName = "QuickMessage-v${variant.versionName}$abiName.apk"
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_1_8
    }
}

/**
 * Clave Android de Firebase del flavor (src/<flavor>/google-services.json).
 * Es la misma que usa Maps SDK / Navigation SDK; así no queda escrita en el
 * AndroidManifest ni en el código.
 */
fun firebaseAndroidApiKey(flavor: String): String {
    val archivo = file("src/$flavor/google-services.json")
    if (!archivo.exists()) return ""
    @Suppress("UNCHECKED_CAST")
    val json = JsonSlurper().parse(archivo) as Map<String, Any>
    @Suppress("UNCHECKED_CAST")
    val cliente = (json["client"] as List<Map<String, Any>>).first()
    @Suppress("UNCHECKED_CAST")
    return ((cliente["api_key"] as List<Map<String, Any>>).first()["current_key"] as String)
}
