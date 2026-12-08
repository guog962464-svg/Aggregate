import java.util.Base64
import java.util.zip.ZipFile
import org.gradle.api.artifacts.component.ModuleComponentIdentifier
import org.gradle.api.attributes.Attribute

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
    val productNodeCandidate = providers.gradleProperty("a4NodeProductCandidate").orNull == "true"
    val nodeRelease = isolatedNodeRelease || productNodeCandidate
    require(!productNodeCandidate ||
        (a3Probe && a4Node26Probe && requireIsolatedNpm && !isolatedIntegration && !isolatedNodeRelease)) {
        "a4NodeProductCandidate requires a3Probe, a4Node26Probe and a4RequireIsolatedNpm without integration flags"
    }
    require(!requireIsolatedNpm || nodeRelease) {
        "a4RequireIsolatedNpm requires an isolated Release or product candidate"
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
    require(!a4Node26Probe || (a3Probe && (isolatedIntegration || productNodeCandidate))) {
        "The Node 26 candidate requires the isolated A4 integration build or an explicit product candidate"
    }
    require(!isolatedNodeRelease || (a3Probe && isolatedIntegration && a4Node26Probe)) {
        "a4IsolatedNodeRelease requires a3Probe, a4Node26Probe and aggregateIsolatedIntegration"
    }
    ndkVersion = if (a4Node26Probe) "30.0.16248370" else "28.2.13676358"

    if (productNodeCandidate) {
        gradle.taskGraph.whenReady {
            require(allTasks.none {
                it.path.startsWith(":app:") &&
                    it.name in setOf("assembleDebug", "bundleDebug", "packageDebug", "installDebug")
            }) { "a4NodeProductCandidate supports Release builds only" }
        }
    }

    sourceSets.configureEach {
        if (name in setOf("debug", "profile", "release")) {
            val withStdio = (name == "debug" && a3Probe && !productNodeCandidate) || (name == "release" && nodeRelease)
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
        buildConfigField("boolean", "A4_NODE_PRODUCT_CANDIDATE", "false")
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
            if (isolatedIntegration || productNodeCandidate) {
                // The npm runtime needs the private launcher extracted as a file.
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
            buildConfigField("boolean", "A4_NODE_PRODUCT_CANDIDATE", productNodeCandidate.toString())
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
    if (providers.gradleProperty("a3Probe").orNull == "true" &&
        providers.gradleProperty("a4NodeProductCandidate").orNull != "true") {
        add("debugImplementation", project(":nodebridge"))
    }
    if (providers.gradleProperty("a4IsolatedNodeRelease").orNull == "true" ||
        providers.gradleProperty("a4NodeProductCandidate").orNull == "true") {
        add("releaseImplementation", project(":nodebridge"))
    }
}


// These upstream AAR root entries are not automatically packaged as assets.
abstract class StageMlKitNotices : DefaultTask() {
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val barcodeAar: ConfigurableFileCollection

    @get:OutputDirectory
    abstract val outputDirectory: DirectoryProperty

    @TaskAction
    fun stage() {
        val target = outputDirectory.dir("third-party-notices/ml-kit-barcode-scanning").get().asFile
        target.mkdirs()
        ZipFile(barcodeAar.singleFile).use { aar ->
            for (name in listOf("third_party_licenses.json", "third_party_licenses.txt")) {
                val entry = requireNotNull(aar.getEntry(name)) { "Barcode scanning AAR lacks $name" }
                require(!entry.isDirectory && entry.size > 0) { "Invalid barcode scanning notice: $name" }
                aar.getInputStream(entry).use { input ->
                    target.resolve(name).outputStream().use { input.copyTo(it) }
                }
            }
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        val barcodeAar = variant.runtimeConfiguration.incoming.artifactView {
            attributes.attribute(Attribute.of("artifactType", String::class.java), "aar")
            componentFilter { id ->
                id is ModuleComponentIdentifier &&
                    id.group == "com.google.mlkit" && id.module == "barcode-scanning"
            }
        }.files
        val stageNotices = tasks.register<StageMlKitNotices>("stageReleaseMlKitNotices") {
            this.barcodeAar.from(barcodeAar)
            outputDirectory.set(layout.buildDirectory.dir("generated/mlKitNotices/${variant.name}"))
        }
        variant.sources.assets?.addGeneratedSourceDirectory(stageNotices, StageMlKitNotices::outputDirectory)
    }
}
