plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.swapp_v2"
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
        applicationId = "com.example.swapp_v2"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        getByName("release") {
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    packaging {
        resources {
            pickFirsts += listOf(
                "lib/armeabi-v7a/libc++_shared.so",
                "lib/arm64-v8a/libc++_shared.so"
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation(files("libs/API3_READER-release-2.0.5.238.aar"))
    implementation(files("libs/API3_ASCII-release-2.0.5.238.aar"))
    implementation(files("libs/API3_CMN-release-2.0.5.238.aar"))
    implementation(files("libs/API3_INTERFACE-release-2.0.5.238.aar"))
    implementation(files("libs/API3_TRANSPORT-release-2.0.5.238.aar"))
    implementation(files("libs/API3_NGE-protocolrelease-2.0.5.238.aar"))
    implementation(files("libs/API3_NGE-Transportrelease-2.0.5.238.aar"))
    implementation(files("libs/API3_NGEUSB-Transportrelease-2.0.5.238.aar"))
    implementation(files("libs/BarcodeScannerLibrary.aar"))
    implementation(files("libs/API3_ZIOTC-release-2.0.5.238.aar"))
    implementation(files("libs/API3_ZIOTCTRANSPORT-release-2.0.5.238.aar"))
}