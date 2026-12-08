package io.github.guog962464.aggregate

import android.content.Context
import android.os.ParcelFileDescriptor
import android.system.Os
import android.system.OsConstants
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.nio.ByteBuffer
import java.nio.charset.CharacterCodingException
import java.security.MessageDigest

/** Builds a bounded script from a JavaScript lockfile closure sealed at install. */
internal object InstalledCliSnapshot {
    private const val maxPackages = 96
    private const val maxFiles = 3072
    private const val maxBytes = 24 * 1024 * 1024
    private val packageName = Regex("(?:@[a-z0-9][a-z0-9._~-]*/)?[a-z0-9][a-z0-9._~-]*")
    private val segment = Regex("[a-zA-Z0-9._~-]+")

    private fun lookup(app: Context, packageId: String, bin: String): Pair<File, JSONObject> {
        require(packageId.length <= 128 && packageId.matches(Regex("[0-9]+-[a-f0-9]{8}")) &&
            bin.matches(Regex("[a-z0-9][a-z0-9._-]{0,127}")))
        val store = File(app.filesDir.canonicalFile, "a4-user-packages")
        val registry = readObject(File(store, "packages.json"))
        val ids = registry.getJSONArray("packageIds")
        require(registry.optInt("schemaVersion") == 1 && ids.length() <= 128 &&
            (0 until ids.length()).any { ids.optString(it) == packageId })
        val version = File(store, "versions/$packageId")
        return version to readObject(File(version, "aggregate-cli.json"))
    }

    private fun seal(metadata: JSONObject): JSONObject? {
        // Keep existing pinned semver installs eligible without rewriting them.
        if (metadata.optString("packageSpec") == "semver@7.8.6") {
            return JSONObject().put("schemaVersion", 1).put("files", 54).put("bytes", 118657)
                .put("sha256", "bb28bf905fdc91e63f995e123253b99f833a1b1b835fcf6b8ad839fe59c72dfb")
                .put("bins", JSONObject().put("semver", "bin/semver.js"))
        }
        return metadata.optJSONObject("isolatedCliSeal")
    }

    fun supports(app: Context, packageId: String, bin: String): Boolean {
        val (_, metadata) = lookup(app, packageId, bin)
        return seal(metadata)?.optJSONObject("bins")?.has(bin) == true
    }

    data class Program(val script: String, val modules: String? = null) {
        fun <T> withDescriptors(app: Context, run: (ParcelFileDescriptor, ParcelFileDescriptor?) -> T): T =
            withTemporaryDescriptor(app, script) { scriptFd ->
                val data = modules
                if (data == null) run(scriptFd, null)
                else withTemporaryDescriptor(app, data) { dataFd -> run(scriptFd, dataFd) }
            }

        private fun <T> withTemporaryDescriptor(app: Context, text: String, use: (ParcelFileDescriptor) -> T): T {
            val file = File.createTempFile("a4-worker-", ".tmp", app.cacheDir)
            try {
                file.writeText(text)
                return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use(use)
            } finally {
                file.delete()
            }
        }
    }

    fun read(app: Context, packageId: String, bin: String): Program {
        val (version, metadata) = lookup(app, packageId, bin)
        val seal = requireNotNull(seal(metadata))
        val name = metadata.getString("packageName")
        val entry = seal.getJSONObject("bins").getString(bin)
        val files = seal.getInt("files")
        val bytes = seal.getInt("bytes")
        val schema = seal.optInt("schemaVersion")
        require(schema in 1..3)
        val packages = if (schema >= 2) seal.getJSONObject("packages") else null
        val graph = packages?.keys()?.asSequence()?.toList().orEmpty()
        val rootKey = "node_modules/$name"
        val packageRoots = graph.associateWith { if (schema == 2) "node_modules/$it" else it }
        if (packages != null) {
            val rootVersion = packages.getString(if (schema == 2) name else rootKey)
            require(graph.size in 1..maxPackages && rootVersion == metadata.getString("packageVersion") &&
                packageRoots.values.all { packagePath ->
                    val chain = packagePath.removePrefix("node_modules/").split("/node_modules/")
                    packagePath.startsWith("node_modules/") && chain.size <= 8 &&
                        chain.all { it.matches(packageName) }
                })
        }
        require(name.matches(packageName) &&
            (entry.endsWith(".js") || entry.endsWith(".cjs") || entry.endsWith(".mjs") || File(entry).extension.isEmpty()) &&
            metadata.getJSONObject("binFiles").optString(bin) == entry &&
            files in 1..maxFiles && bytes in 1..maxBytes)
        val root = File(version, "install/node_modules/$name")
        val modules = JSONObject()
        val resources = JSONObject()
        val rows = sortedMapOf<String, String>()
        val prefix = if (packages == null) "" else "node_modules/$name/"
        var remaining = bytes

        fun visit(directory: File, relative: String, depth: Int) {
            require(depth <= 8 && directory.canonicalFile == directory)
            for (file in requireNotNull(directory.listFiles())) {
                require(segment.matches(file.name) && file.canonicalFile == file)
                if (schema == 3 && file.name == "node_modules" && file.isDirectory) continue
                require(file.name != "node_modules")
                val path = relative + file.name
                if (file.isDirectory) {
                    visit(file, "$path/", depth + 1)
                    continue
                }
                require(rows.size < files && !file.name.endsWith(".node") && !file.name.endsWith(".so"))
                val content = readBounded(file, remaining)
                remaining -= content.size
                rows[path] = sha256(content)
                if (path.endsWith(".js") || path.endsWith(".cjs") || path.endsWith(".mjs") || path.endsWith(".json") || path == prefix + entry) {
                    val source = Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(content)).toString()
                    if (path == prefix + entry && File(entry).extension.isEmpty()) {
                        require(source.lineSequence().first() in setOf("#!/usr/bin/env node", "#!/usr/bin/node"))
                    }
                    modules.put(path, source)
                } else if (file.extension in setOf("md", "markdown", "txt")) {
                    try {
                        resources.put(path, Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(content)).toString())
                    } catch (_: CharacterCodingException) {
                        // Non-UTF-8 resources remain in the seal but are not exposed as text.
                    }
                }
            }
        }

        if (packages == null) {
            visit(root, "", 1)
        } else {
            for ((key, packagePath) in packageRoots) {
                val packagePrefix = "$packagePath/"
                visit(File(version, "install/$packagePrefix"), packagePrefix, 1)
                val manifest = JSONObject(modules.getString(packagePrefix + "package.json"))
                val dependency = packagePath.removePrefix("node_modules/").substringAfterLast("/node_modules/")
                require(manifest.optString("name") == dependency &&
                    manifest.optString("version") == packages.getString(key))
            }
        }
        require(rows.size == files && remaining == 0 && modules.has(prefix + entry))
        val identity = rows.entries.joinToString("") { (path, digest) -> "$digest  $path\n" }
        require(sha256(identity.toByteArray()) == seal.getString("sha256"))
        val manifest = JSONObject(modules.getString(prefix + "package.json"))
        require(manifest.optString("name") == name &&
            manifest.optString("version") == metadata.optString("packageVersion"))
        val manifestBin = manifest.opt("bin")
        val declared = when (manifestBin) {
            is String -> manifestBin.takeIf { bin == name.substringAfterLast('/') }
            is JSONObject -> manifestBin.optString(bin).takeIf { it.isNotEmpty() }
            else -> null
        }
        require(declared != null && !File(declared).isAbsolute &&
            File(root, declared).canonicalFile == File(root, entry))
        val loader = app.assets.open("a4-isolated-cli-loader.js").bufferedReader().use { it.readText() }
        val program = "const {modules: fixtureFiles, resources: snapshotResources} = readSnapshotModules();\n" +
            "const graphPackages = ${JSONArray(packageRoots.values.toList())};\n" +
            "const entryPath = ${JSONObject.quote(prefix + entry)};\n$loader"
        require(program.toByteArray().size <= 512 * 1024)
        val moduleData = JSONObject().put("modules", modules).put("resources", resources).toString()
        require(moduleData.toByteArray().size <= 16 * 1024 * 1024)
        return Program(program, moduleData)
    }

    private fun readObject(file: File): JSONObject =
        JSONObject(readBounded(file, 128 * 1024).toString(Charsets.UTF_8))

    private fun readBounded(file: File, maxBytes: Int): ByteArray {
        require(file.canonicalFile == file)
        val fd = Os.open(file.path, OsConstants.O_RDONLY or OsConstants.O_NOFOLLOW or
            OsConstants.O_NONBLOCK or OsConstants.O_CLOEXEC, 0)
        try {
            val stat = Os.fstat(fd)
            require(OsConstants.S_ISREG(stat.st_mode) && stat.st_size in 0L..maxBytes.toLong())
            // Reserve one extra byte to detect growth after fstat without allocating
            // the remaining snapshot budget for each individual file.
            val expectedSize = stat.st_size.toInt()
            val data = ByteArray(expectedSize + 1)
            var size = 0
            while (size < data.size) {
                val count = Os.read(fd, data, size, data.size - size)
                if (count == 0) break
                size += count
            }
            require(size == expectedSize)
            return data.copyOf(expectedSize)
        } finally {
            Os.close(fd)
        }
    }

    private fun sha256(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
}
