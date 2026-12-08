package io.github.guog962464.aggregate.nodeprobe;

import java.nio.file.Files;
import java.nio.file.Path;
import org.json.JSONArray;
import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertThrows;

public final class NodeProbePackageInventoryTest {
    @Rule public final TemporaryFolder temporary = new TemporaryFolder();
    private static final String ID = "1700000000000-abcdef01";

    private static void write(Path path, String text) throws Exception {
        Files.write(path, text.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    private Path fixture() throws Exception {
        Path data = temporary.newFolder("app").getCanonicalFile().toPath();
        Path store = data.resolve("files/a4-user-packages");
        Path version = Files.createDirectories(store.resolve("versions").resolve(ID));
        write(store.resolve("packages.json"),
                "{\"schemaVersion\":1,\"packageIds\":[\"" + ID + "\"]}");
        write(version.resolve("aggregate-cli.json"),
                "{\"packageName\":\"semver\",\"packageVersion\":\"7.8.6\","
                + "\"packageSpec\":\"semver@7.8.6\",\"packageCliBins\":[\"semver\"]}");
        return data;
    }

    private JSONArray read(Path data) throws Exception {
        return NodeProbeService.readInstalledPackagesCapability(data.toFile(), data.resolve("files").toFile());
    }

    @Test public void readsSameReceiptThroughApplicationDataAlias() throws Exception {
        Path data = fixture();
        Path alias = Files.createSymbolicLink(data.resolveSibling("system-alias"), data);
        JSONArray expected = read(data);
        assertEquals(ID, expected.getJSONObject(0).getJSONObject("id").getString("value"));
        assertEquals(expected.toString(), read(alias).toString());
    }

    @Test public void rejectsRedirectedFilesDirectory() throws Exception {
        Path data = fixture();
        Path files = data.resolve("files");
        Path other = Files.move(files, data.resolveSibling("other-files"));
        Files.createSymbolicLink(files, other);
        assertThrows(IllegalStateException.class, () -> read(data));
    }

    @Test public void rejectsRedirectedPackageStoreUnderValidAlias() throws Exception {
        Path data = fixture();
        Path alias = Files.createSymbolicLink(data.resolveSibling("system-alias"), data);
        Path store = data.resolve("files/a4-user-packages");
        Path other = Files.move(store, data.resolveSibling("other-store"));
        Files.createSymbolicLink(store, other);
        assertThrows(IllegalStateException.class, () -> read(alias));
    }

    @Test public void readsLegacyPointerButRejectsRedirectedPointer() throws Exception {
        Path data = fixture();
        Path store = data.resolve("files/a4-user-packages");
        Files.delete(store.resolve("packages.json"));
        Path pointer = store.resolve("active.json");
        write(pointer, "{\"versionId\":\"" + ID + "\"}");
        assertEquals(1, read(data).length());
        Path other = Files.move(pointer, data.resolveSibling("other-pointer"));
        Files.createSymbolicLink(pointer, other);
        assertThrows(IllegalStateException.class, () -> read(data));
    }

}
