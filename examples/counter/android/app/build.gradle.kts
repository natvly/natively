plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.natively.counter"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion
    buildFeatures { compose = true }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.natively.counter"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles("proguard-rules.pro")
        }
    }

    sourceSets {
        getByName("debug").java.srcDir("../../../../tool/native_navigation_probe/shared")
        getByName("main") {
            res.srcDir("../../../../native/android/src/main/res")
            java.srcDirs(
                "src/main/kotlin",
                "src/main/java",
                "../../../../native/android/src/main/kotlin"
            )
        }
        getByName("test") {
            java.srcDirs(
                "src/test/kotlin",
                "src/test/java"
            )
        }
    }

    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            isReturnDefaultValues = true
            all {
                it.systemProperty("robolectric.graphicsMode", "NATIVE")
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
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

apply(from = "../../../../native/android/refresh-dependencies.gradle")

dependencies {
    // ADR-0023: the production host uses FragmentActivity/FragmentManager.
    implementation("androidx.activity:activity:1.10.1")
    implementation("androidx.fragment:fragment:1.9.1")
    implementation("androidx.transition:transition:1.5.1")
    implementation("com.google.android.material:material:1.14.0")
    // ADR-0047: official Expressive menus, bounded to native popup internals.
    implementation("androidx.compose.material3:material3:1.5.0-beta02")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("junit:junit:4.13.2")
}

tasks.matching { it.name == "packageDebugUnitTestForUnitTest" }.configureEach {
    dependsOn(tasks.matching { it.name == "copyFlutterAssetsDebug" })
}
