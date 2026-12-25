plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.paparazzi)
}

android {
    namespace = "ge.autopass.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "ge.autopass.app"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
        // Debug builds can point at another server: ./gradlew assembleDebug -PautopassServer=https://staging.autopass.ge
        buildConfigField("String", "SERVER", "\"https://autopass.ge\"")
        // One CPU type only, for a smaller file to share: -Pabi=arm64-v8a (nearly every phone today).
        (project.findProperty("abi") as String?)?.let { ndk { abiFilters += it } }
    }

    // The Autopass signing key (2026-12-18). The keystore and its password never go into the repository: pass
    // -PautopassKeystore=/path/autopass-release.jks -PautopassKeystorePassword=... (or put them in ~/.gradle/gradle.properties).
    // https://autopass.ge/.well-known/assetlinks.json names this key, so only APKs signed with it open the
    // https://autopass.ge/i/... sign-in links straight in the app. Without the properties builds keep the debug key.
    val keystore = project.findProperty("autopassKeystore") as String?
    val autopassKey = keystore?.let {
        signingConfigs.create("autopass") {
            storeFile = file(it)
            storePassword = project.findProperty("autopassKeystorePassword") as String?
            keyAlias = (project.findProperty("autopassKeyAlias") as String?) ?: "autopass"
            keyPassword = storePassword
        }
    }

    buildTypes {
        debug {
            autopassKey?.let { signingConfig = it }
            val server = (project.findProperty("autopassServer") as String?) ?: "https://autopass.ge"
            buildConfigField("String", "SERVER", "\"$server\"")
        }
        release {
            autopassKey?.let { signingConfig = it }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    testOptions {
        unitTests.isReturnDefaultValues = true
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime)
    implementation(libs.androidx.lifecycle.viewmodel)
    implementation(libs.androidx.security.crypto)
    implementation(libs.androidx.splashscreen)
    implementation(libs.androidx.biometric)
    implementation(libs.androidx.fragment)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons)
    implementation(libs.compose.ui.tooling.preview)
    debugImplementation(libs.compose.ui.tooling)
    implementation(libs.okhttp)
    implementation(libs.coroutines.android)
    implementation(libs.lottie.compose)
    implementation(libs.coil.compose)
    implementation(libs.coil.svg)
    implementation(libs.maplibre)
    implementation(libs.camera.camera2)
    implementation(libs.camera.lifecycle)
    implementation(libs.camera.view)
    implementation(libs.mlkit.barcode)
    implementation(libs.mlkit.text)
    testImplementation(libs.junit)
    testImplementation(libs.json)
}
