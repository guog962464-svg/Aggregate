package io.github.guog962464.aggregate

import android.content.Context
import android.system.Os
import android.system.OsConstants
import org.json.JSONObject
import java.io.File
import java.nio.ByteBuffer
import java.security.MessageDigest

/** Seals the installed 7.8.6 module bytes against the pinned npm tarball. */
internal object InstalledSemverSnapshot {
    private const val treeDigest = "bb28bf905fdc91e63f995e123253b99f833a1b1b835fcf6b8ad839fe59c72dfb"
    private const val treeBytes = 118657
    private const val treeFiles = 54

    fun read(app: Context, packageId: String, bin: String): String {
        require(packageId.length <= 128 && packageId.matches(Regex("[0-9]+-[a-f0-9]{8}")) && bin == "semver")
        val store = File(app.filesDir.canonicalFile, "a4-user-packages")
        val registry = readObject(File(store, "packages.json"))
        val ids = registry.getJSONArray("packageIds")
        require(registry.optInt("schemaVersion") == 1 && ids.length() <= 128 &&
            (0 until ids.length()).any { ids.optString(it) == packageId })
        val version = File(store, "versions/$packageId")
        val metadata = readObject(File(version, "aggregate-cli.json"))
        require(metadata.optString("packageSpec") == "semver@7.8.6" &&
            metadata.optJSONObject("binFiles")?.optString(bin) == "bin/semver.js")
        val root = File(version, "install/node_modules/semver")
        val modules = JSONObject()
        val rows = sortedMapOf<String, String>()
        var remaining = treeBytes

        for (file in root.walkTopDown().maxDepth(8).onEnter {
            require(it.canonicalFile == it)
            true
        }) {
            if (file.isDirectory) continue
            require(rows.size < treeFiles)
            val name = file.relativeTo(root).invariantSeparatorsPath
            val bytes = readBounded(file, remaining)
            remaining -= bytes.size
            rows[name] = sha256(bytes)
            if (name.endsWith(".js") || name.endsWith(".json")) {
                modules.put(name, Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes)).toString())
            }
        }
        require(rows.size == treeFiles && remaining == 0)
        val identity = rows.entries.joinToString("") { (name, digest) -> "$digest  $name\n" }
        require(sha256(identity.toByteArray()) == treeDigest)
        val loader = app.assets.open("a4-isolated-semver-loader.js").bufferedReader().use { it.readText() }
        return "const fixtureFiles = $modules;\n$loader"
    }

    private fun readObject(file: File): JSONObject =
        JSONObject(readBounded(file, 128 * 1024).toString(Charsets.UTF_8))

    private fun readBounded(file: File, maxBytes: Int): ByteArray {
        require(file.canonicalFile == file)
        val fd = Os.open(file.path, OsConstants.O_RDONLY or OsConstants.O_NOFOLLOW or
            OsConstants.O_NONBLOCK or OsConstants.O_CLOEXEC, 0)
        try {
            require(OsConstants.S_ISREG(Os.fstat(fd).st_mode))
            val data = ByteArray(maxBytes + 1)
            var size = 0
            while (size < data.size) {
                val count = Os.read(fd, data, size, data.size - size)
                if (count == 0) break
                size += count
            }
            require(size <= maxBytes)
            return data.copyOf(size)
        } finally {
            Os.close(fd)
        }
    }

    private fun sha256(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
}
