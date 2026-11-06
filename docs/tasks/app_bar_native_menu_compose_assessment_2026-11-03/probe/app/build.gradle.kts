plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

layout.buildDirectory = file("/tmp/natively-compose-menu-assessment/build")

android {
    namespace = "org.natively.assessment.menu"
    compileSdk = 37

    defaultConfig {
        applicationId = "org.natively.assessment.menu"
        minSdk = 24
        targetSdk = 36
        versionCode = 1
        versionName = "probe-only"
    }

    flavorDimensions += "menu"
    productFlavors {
        create("baseline") { dimension = "menu"; applicationIdSuffix = ".baseline" }
        create("expressive") { dimension = "menu"; applicationIdSuffix = ".expressive" }
    }

    buildFeatures { compose = true; buildConfig = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }
}

kotlin { compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 } }

dependencies {
    implementation("androidx.activity:activity:1.10.1")
    implementation("androidx.fragment:fragment:1.9.1")
    implementation("com.google.android.material:material:1.14.0")
    "expressiveImplementation"("androidx.compose.material3:material3:1.5.0-beta02")
    // Compiler-only: this flavor contains no composables and packages no Compose runtime.
    "baselineCompileOnly"("androidx.compose.runtime:runtime:1.12.0")
}
