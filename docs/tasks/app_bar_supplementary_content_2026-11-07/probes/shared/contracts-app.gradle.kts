plugins { id("com.android.application") }
android {
    namespace = "dev.natively.chat.contractsprobe"
    compileSdk = 36
    defaultConfig {
        applicationId = "dev.natively.chat.contractsprobe"
        minSdk = 23
        targetSdk = 36
        versionCode = 1
        versionName = "1"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
