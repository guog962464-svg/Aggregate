import java.util.Base64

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
    val isolatedNodeRelease =
        providers.gradleProperty("a4IsolatedNodeRelease").orNull == "true"
    val requireIsolatedNpm = providers.gradleProperty("a4RequireIsolatedNpm").orNull == "true"
    require(!requireIsolatedNpm || isolatedNodeRelease) {
        "a4RequireIsolatedNpm requires a4IsolatedNodeRelease"
    }
    if (requireIsolatedNpm) {
        val isolationDefines = providers.gradleProperty("dart-defines").orNull.orEmpty().split(',')
            .filter { it.isNotEmpty() }
            .map { Base64.getDecoder().decode(it).toString(Charsets.UTF_8) }
            .filter { it.startsWith("A4_REQUIRE_ISOLATED_NPM=") }
        require(isolationDefines == listOf("A4_REQUIRE_ISOLATED_NPM=true")) {
            "a4RequireIsolatedNpm requires --dart-define=A4_REQUIRE_ISOLATED_NPM=true"
        }
    }
    require(!a4Node26Probe || (a3Probe && isolatedIntegration)) {
        "The Node 26 candidate requires the isolated A4 integration build"
    }
    require(!isolatedNodeRelease || (a3Probe && isolatedIntegration && a4Node26Probe)) {
        "a4IsolatedNodeRelease requires a3Probe, a4Node26Probe and aggregateIsolatedIntegration"
    }
    ndkVersion = if (a4Node26Probe) "30.0.16248370" else "28.2.13676358"

    sourceSets.configureEach {
        if (name in setOf("debug", "profile", "release")) {
            val withStdio = (name == "debug" && a3Probe) || (name == "release" && isolatedNodeRelease)
            val impl = if (withStdio) "stdio" else "noStdio"
            java.srcDir("src/$impl/kotlin")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        buildConfig = true
    }

    defaultConfig {
        buildConfigField("boolean", "A4_ISOLATED_NODE_RELEASE", "false")
        buildConfigField("boolean", "A4_REQUIRE_ISOLATED_NPM", "false")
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
            buildConfigField("boolean", "A4_ISOLATED_NODE_RELEASE", isolatedNodeRelease.toString())
            buildConfigField("boolean", "A4_REQUIRE_ISOLATED_NPM", requireIsolatedNpm.toString())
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
    if (providers.gradleProperty("a4IsolatedNodeRelease").orNull == "true") {
        add("releaseImplementation", project(":nodebridge"))
    }
}
