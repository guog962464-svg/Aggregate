import org.gradle.api.file.DirectoryProperty
import org.gradle.api.file.FileSystemOperations
import org.gradle.api.tasks.InputDirectory
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.TaskAction
import javax.inject.Inject

plugins {
    id("com.android.library")
}

android {
    namespace = "io.github.guog962464.aggregate.nodebridge"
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
    require(!a4Node26Probe || (a3Probe && (isolatedIntegration || productNodeCandidate))) {
        "The Node 26 candidate requires the isolated A4 integration build or an explicit product candidate"
    }
    require(!isolatedNodeRelease || (a3Probe && isolatedIntegration && a4Node26Probe)) {
        "a4IsolatedNodeRelease requires a3Probe, a4Node26Probe and aggregateIsolatedIntegration"
    }
    val node26InputRoot = providers.gradleProperty("a4Node26InputRoot").orNull
    require(!a4Node26Probe || !node26InputRoot.isNullOrBlank()) {
        "a4Node26InputRoot must point to the hash-verified Node 26 candidate inputs"
    }
    val node26Root = node26InputRoot?.let(::file)
    require(!a4Node26Probe || File(node26Root, "jniLibs/arm64-v8a/libnode.so").isFile) {
        "Node 26 candidate libnode.so was not found under a4Node26InputRoot"
    }
    require(!a4Node26Probe || File(node26Root, "jniLibs/arm64-v8a/libc++_shared.so").isFile) {
        "Node 26 candidate libc++_shared.so was not found under a4Node26InputRoot"
    }
    require(!a4Node26Probe || File(node26Root, "source/node-v26.14.0/src/node.h").isFile) {
        "Node 26 source headers were not found under a4Node26InputRoot"
    }
    ndkVersion = if (a4Node26Probe) "30.0.16248370" else "28.2.13676358"
    val allProbeAbis = providers.gradleProperty("a3ProbeAllAbis").orNull == "true"
    require(!a4Node26Probe || !allProbeAbis) {
        "The Node 26 candidate currently supports only its verified arm64 ABI"
    }
    if (a4Node26Probe) {
        gradle.taskGraph.whenReady {
            val nodeRuntimeTasks = allTasks.filter {
                it.path.startsWith(":app:") || it.path.startsWith(":nodebridge:") ||
                    it.path.startsWith(":nodeprobe:")
            }
            val disallowedTasks = nodeRuntimeTasks.filter {
                val release = it.name.contains("Release", ignoreCase = true)
                // Release ART/Startup Profile tasks are part of assembleRelease.
                val profile = !release && it.name.contains("Profile", ignoreCase = true)
                val permittedRelease = nodeRelease && !it.path.startsWith(":nodeprobe:")
                (profile || (release && !permittedRelease)) &&
                    !it.name.contains("Debug", ignoreCase = true) && it.name != "preProfileBuild"
            }
            require(disallowedTasks.isEmpty()) {
                "The Node 26 candidate requires Debug or an explicit Release candidate; " +
                    "disallowed tasks: ${disallowedTasks.joinToString { it.path }}"
            }
        }
    }

    if (a4Node26Probe) {
        sourceSets.getByName("main").jniLibs.setSrcDirs(
            listOf(File(node26Root, "jniLibs")),
        )
        val node26Assets = File(node26Root, "assets")
        require(File(node26Assets, "a4-node26-notices/Node-v26.14.0-LICENSE.txt").isFile) {
            "Prepare the Node 26 inputs with their matching LICENSE and NOTICE assets"
        }
        val assets = sourceSets.getByName("main").assets
        if (productNodeCandidate) {
            assets.setSrcDirs(emptyList<String>())
        } else {
            assets.srcDir(node26Assets)
        }
    } else if (allProbeAbis) {
        sourceSets.getByName("main").jniLibs.srcDir("src/allAbis/jniLibs")
    }

    buildFeatures {
        aidl = true
        buildConfig = true
    }

    defaultConfig {
        minSdk = 24
        buildConfigField("boolean", "A4_NODE26_PROBE", a4Node26Probe.toString())
        buildConfigField("boolean", "A4_ISOLATED_NODE_RELEASE", "false")
        buildConfigField("boolean", "A4_NODE_PRODUCT_CANDIDATE", "false")
        buildConfigField("boolean", "A4_REQUIRE_ISOLATED_NPM", "false")
        ndk {
            abiFilters += if (allProbeAbis) {
                listOf("arm64-v8a", "armeabi-v7a", "x86_64")
            } else {
                listOf("arm64-v8a")
            }
        }
        externalNativeBuild {
            cmake {
                cppFlags += "-std=c++20"
                if (a4Node26Probe) {
                    arguments += listOf(
                        "-DA4_NODE26_INPUT_ROOT=${node26Root!!.absolutePath}",
                    )
                }
            }
        }
    }

    buildTypes {
        release {
            buildConfigField("boolean", "A4_ISOLATED_NODE_RELEASE", isolatedNodeRelease.toString())
            buildConfigField("boolean", "A4_NODE_PRODUCT_CANDIDATE", productNodeCandidate.toString())
            buildConfigField("boolean", "A4_REQUIRE_ISOLATED_NPM", requireIsolatedNpm.toString())
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }
}

if (providers.gradleProperty("a4NodeProductCandidate").orNull == "true") {
    val inputRoot = file(providers.gradleProperty("a4Node26InputRoot").get())
    val productAssets = tasks.register<StageNodeProductAssets>("stageNodeProductAssets") {
        runtimeAssets.set(layout.projectDirectory.dir("src/main/assets"))
        noticeAssets.set(File(inputRoot, "assets"))
        outputDirectory.set(layout.buildDirectory.dir("generated/nodeProductAssets"))
    }
    androidComponents.onVariants(androidComponents.selector().withBuildType("release")) { variant ->
        variant.sources.assets?.addGeneratedSourceDirectory(productAssets, StageNodeProductAssets::outputDirectory)
    }
}

abstract class StageNodeProductAssets @Inject constructor(private val files: FileSystemOperations) : DefaultTask() {
    @get:InputDirectory
    abstract val runtimeAssets: DirectoryProperty

    @get:InputDirectory
    abstract val noticeAssets: DirectoryProperty

    @get:OutputDirectory
    abstract val outputDirectory: DirectoryProperty

    @TaskAction
    fun stage() {
        files.sync {
            from(runtimeAssets) {
                include(
                    "a4-isolated-cli-loader.js",
                    "a4-user-package-probe.js",
                    "a4-npm-manifest.json",
                    "a4-npm-cli/**",
                    "a4-npm-generated/**",
                    "nodejs-mobile-static-licenses/**",
                )
            }
            from(noticeAssets) { include("a4-node26-notices/**") }
            into(outputDirectory)
        }
    }
}

dependencies {
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20180813")
}
