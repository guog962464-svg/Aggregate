# semver installation fixture

`semver-7.8.6.tgz` is the unchanged [npm registry archive](https://registry.npmjs.org/semver/-/semver-7.8.6.tgz) for semver 7.8.6. Its ISC license and copyright notice are in `package/LICENSE` inside the archive.

The Flutter host test checks its pinned SHA-512 integrity before extracting it into a temporary directory. It then verifies the same lock metadata and installed file tree as the Android device test. The archive is test data only. It is not a Flutter asset, is never executed by this test, and is not an install source for the Android app.
