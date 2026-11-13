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
        // Mapbox public token (pk.…): MAPBOX_ACCESS_TOKEN in ~/.gradle/gradle.properties, -PMAPBOX_ACCESS_TOKEN=…
        // or the environment (CI secret). The SDK reads it from the mapbox_access_token string. Without it the
        // branches tab shows the list only.
        val mapsKey = (project.findProperty("MAPBOX_ACCESS_TOKEN") as String?) ?: System.getenv("MAPBOX_ACCESS_TOKEN") ?: ""
        resValue("string", "mapbox_access_token", mapsKey)
        // One CPU type only, for a smaller file to share: -Pabi=arm64-v8a (nearly every phone today).
        (project.findProperty("abi") as String?)?.let { ndk { abiFilters += it } }
        buildConfigField("Boolean", "HAS_MAPS", if (mapsKey.isNotBlank()) "true" else "false")
    }

    buildTypes {
        debug {
            val server = (project.findProperty("autopassServer") as String?) ?: "https://autopass.ge"
            buildConfigField("String", "SERVER", "\"$server\"")
        }
        release {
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
    implementation(libs.mapbox.maps)
    implementation(libs.mapbox.compose)
    implementation(libs.camera.camera2)
    implementation(libs.camera.lifecycle)
    implementation(libs.camera.view)
    implementation(libs.mlkit.barcode)
    implementation(libs.mlkit.text)
    testImplementation(libs.junit)
    testImplementation(libs.json)
}
