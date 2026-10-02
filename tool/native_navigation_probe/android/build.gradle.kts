plugins { id("com.android.application") version "9.1.0" }
android {
    namespace = "com.natively.probe"
    compileSdk = 36
    sourceSets.getByName("main").java.srcDir("../shared")
    defaultConfig {
        applicationId = "com.natively.probe"
        minSdk = 24
        targetSdk = 36
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
dependencies {
    implementation("androidx.activity:activity:1.10.1")
    implementation("androidx.fragment:fragment:1.8.9")
    implementation("androidx.transition:transition:1.5.1")
    implementation("com.google.android.material:material:1.13.0")
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("junit:junit:4.13.2")
}
