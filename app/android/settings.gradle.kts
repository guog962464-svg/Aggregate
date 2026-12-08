pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.0" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

include(":app")
// Keep the experimental Node runtime out of ordinary Flutter aggregate tasks.
// The separate probe app and its JNI library are included only when explicitly
// requested by a Node probe build or integration test.
if (providers.gradleProperty("a3Probe").orNull == "true") {
    // Flutter invokes an unqualified assembleRelease. Exclude the standalone
    // consumer entirely when building the isolated Node 26 Release application.
    if (providers.gradleProperty("a4IsolatedNodeRelease").orNull != "true" &&
        providers.gradleProperty("a4NodeProductCandidate").orNull != "true") {
        include(":nodeprobe")
    }
    include(":nodebridge")
}
