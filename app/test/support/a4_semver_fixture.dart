import 'dart:convert';
import 'dart:io';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

// Values from the fixed 33,566-byte semver 7.8.6 registry tarball.
// Tree digest input: one UTF-8 "sha256  package-relative-path\n" line per
// regular file, in ascending path order, excluding the tar's package/ prefix.
const semverFixtureIntegrity =
    'sha512-9lpSSU4Mly3mrtruwLs1eLK6+gzbzqeBFwRNjIjE+9LuDpWdYctrQlQ3ej1Ilgi7gknpsTRnPoLP8DpCHqHIJw==';
const _treeDigest =
    'bb28bf905fdc91e63f995e123253b99f833a1b1b835fcf6b8ad839fe59c72dfb';

/// Test-only check of the one trusted semver sample before invoking its bin.
/// Only the Android files directory is allowed to have a system path alias.
Future<void> verifyA4SemverFixture(Directory files, NpmPackageId id) async {
  id.validate();
  final root = await files.resolveSymbolicLinks();
  final version = '$root/a4-user-packages/versions/${id.value}';
  const bin = {'semver': 'bin/semver.js'};
  Future<Map<String, dynamic>> readObject(String path) async {
    final file = File(path);
    expect(await file.resolveSymbolicLinks(), path);
    expect(await file.length(), lessThanOrEqualTo(128 * 1024));
    return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  }

  final metadata = await readObject('$version/aggregate-cli.json');
  expect(metadata['packageSpec'], 'semver@7.8.6');
  expect(metadata['binFiles'], bin);
  final lock = await readObject('$version/install/package-lock.json');
  expect(lock['lockfileVersion'], 3);
  final packages = lock['packages'] as Map;
  expect(packages.keys, unorderedEquals(['', 'node_modules/semver']));
  expect(packages['']['dependencies'], {'semver': '7.8.6'});
  final entry = packages['node_modules/semver'] as Map;
  expect(entry['version'], '7.8.6');
  expect(
    entry['resolved'],
    'https://registry.npmjs.org/semver/-/semver-7.8.6.tgz',
  );
  expect(entry['integrity'], semverFixtureIntegrity);
  expect(entry['bin'], bin);

  final directory = Directory('$version/install/node_modules/semver');
  expect(await directory.resolveSymbolicLinks(), directory.path);
  final rows = <String, Digest>{};
  var totalBytes = 0;
  await for (final entity in directory.list(
    recursive: true,
    followLinks: false,
  )) {
    if (entity is Directory) continue;
    expect(entity, isA<File>(), reason: 'unexpected non-regular fixture entry');
    final file = entity as File;
    expect(file.statSync().type, FileSystemEntityType.file);
    final relative = file.path.substring(directory.path.length + 1);
    totalBytes += await file.length();
    expect(totalBytes, lessThanOrEqualTo(118657));
    expect(rows.length, lessThan(54));
    rows[relative] = await sha256.bind(file.openRead()).single;
  }
  expect(totalBytes, 118657);
  expect(rows.length, 54);
  final paths = rows.keys.toList()..sort();
  final text = paths.map((p) => '${rows[p]}  $p\n').join();
  expect(
    sha256.convert(utf8.encode(text)).toString(),
    _treeDigest,
    reason: 'installed package differs from the verified semver tarball',
  );
}
