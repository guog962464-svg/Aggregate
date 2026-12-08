plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.guog962464.aggregate"
    compileSdk = 36
    val a4Node26Probe = providers.gradleProperty("a4Node26Probe").orNull == "true"
    val a3Probe = providers.gradleProperty("a3Probe").orNull == "true"
    val isolatedIntegration =
        providers.gradleProperty("aggregateIsolatedIntegration").orNull == "true"
    require(!a4Node26Probe || (a3Probe && isolatedIntegration)) {
        "The Node 26 candidate is restricted to the isolated A4 Debug integration build"
    }
    ndkVersion = if (a4Node26Probe) "30.0.16248370" else "28.2.13676358"

    sourceSets.configureEach {
        if (name in setOf("debug", "profile", "release")) {
            val impl = if (name == "debug" && a3Probe) "stdio" else "noStdio"
            java.srcDir("src/$impl/kotlin")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.guog962464.aggregate"
        minSdk = 24
        targetSdk = 36
        ndk {
            abiFilters += "arm64-v8a"
        }
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    packaging {
        jniLibs {
            excludes += setOf("**/armeabi-v7a/**", "**/x86/**", "**/x86_64/**")
            if (providers.gradleProperty("aggregateIsolatedIntegration").orNull == "true") {
                // The isolated A4 integration probe launches libnode_cli.so as a
                // private executable; standard product builds leave this property unset.
                useLegacyPackaging = true
            }
        }
    }

    buildTypes {
        debug {
            if (providers.gradleProperty("aggregateIsolatedIntegration").orNull == "true") {
                // Keep Flutter integration-test install/cleanup separate from
                // the user's installed Aggregate app and Android Keystore data.
                applicationIdSuffix = ".integration"
            }
        }
        release {
            if (providers.gradleProperty("aggregateIsolatedIntegration").orNull == "true") {
                // Sign only the isolated cold-start acceptance APK with the
                // local debug key, and keep it separate from the installed app.
                applicationIdSuffix = ".integration"
                signingConfig = signingConfigs.getByName("debug")
            }
            // Product Release artifacts stay unsigned until a production
            // signing key is supplied through a separately managed config.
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

dependencies {
    testImplementation("junit:junit:4.13.2")
    if (providers.gradleProperty("a3Probe").orNull == "true") {
        add("debugImplementation", project(":nodebridge"))
    }
}
