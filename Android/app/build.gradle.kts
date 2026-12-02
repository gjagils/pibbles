plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// Google Play upload key: never in the repo (same setup as Hoeveelishet). Without the
// key a release build is debug-signed: fine locally, refused by Google Play.
val uploadStoreFile = file("${System.getProperty("user.home")}/.android-keys/pibbles-upload.jks")
val uploadStorePassword = providers.gradleProperty("PIBBLES_UPLOAD_STORE_PASSWORD").orNull
val uploadKeyPassword = providers.gradleProperty("PIBBLES_UPLOAD_KEY_PASSWORD").orNull
val hasUploadKey = uploadStoreFile.exists() && uploadStorePassword != null && uploadKeyPassword != null

// Version and build: edited by scripts/version.py (docs/versies.md), not by hand.
// appCode = 1.000.000 * major + 10.000 * minor + 100 * build; a local build on a
// phone adds -PappInternal=N (0.2 build 2.1) and so counts up from the last upload.
val appVersion = "0.1"
val appBuild = 4
val appCode = 10400
val appInternal = (findProperty("appInternal") as String?)?.toInt() ?: 0

android {
    namespace = "app.pibbles.android"
    compileSdk = 37

    defaultConfig {
        applicationId = "app.pibbles"
        minSdk = 28
        targetSdk = 36
        // versionCode must go up with every upload to Google Play; versionName is what
        // the store shows ("0.2"), a local build says which one it is ("0.2 (2.1)")
        versionCode = appCode + appInternal
        versionName = if (appInternal == 0) appVersion else "$appVersion ($appBuild.$appInternal)"
    }

    signingConfigs {
        if (hasUploadKey) {
            create("upload") {
                storeFile = uploadStoreFile
                storePassword = uploadStorePassword
                keyAlias = "upload"
                keyPassword = uploadKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // No R8 yet: Skip reflects on generated classes (as in Hoeveelishet)
            isMinifyEnabled = false
            signingConfig = if (hasUploadKey) signingConfigs.getByName("upload") else signingConfigs.getByName("debug")
        }
    }

    buildFeatures {
        compose = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation("pibbles.ui:PibblesUI") {
        // Skip exports its test runner transitively; keep it out of the app
        exclude(group = "androidx.test")
        exclude(group = "androidx.test.ext")
        exclude(group = "androidx.test.espresso")
    }
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("androidx.activity:activity-ktx:1.9.3")
}
