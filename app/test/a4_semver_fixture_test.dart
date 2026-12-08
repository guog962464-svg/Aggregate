import 'dart:convert';
import 'dart:io';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/a4_semver_fixture.dart';

void main() {
  test('checks both lock provenance and the installed semver file tree', () async {
    final files = await Directory.systemTemp.createTemp('a4-semver-');
    addTearDown(() => files.delete(recursive: true));
    const id = NpmPackageId('test-semver');
    final version = Directory(
      '${files.path}/a4-user-packages/versions/${id.value}',
    );
    final install = Directory('${version.path}/install');
    final target = Directory('${install.path}/node_modules/semver');
    await target.create(recursive: true);
    const assets =
        'android/nodebridge/src/main/assets/a4-npm-cli/node_modules/semver';
    final source = Directory(
      Directory(assets).existsSync() ? assets : 'app/$assets',
    );
    await for (final file
        in source
            .list(recursive: true, followLinks: false)
            .where((entry) => entry is File)
            .cast<File>()) {
      final relative = file.path
          .substring(source.path.length)
          .replaceFirst(RegExp('^/'), '');
      final output = File('${target.path}/$relative');
      await output.parent.create(recursive: true);
      await file.copy(output.path);
    }

    const bin = {'semver': 'bin/semver.js'};
    await File('${version.path}/aggregate-cli.json').writeAsString(
      jsonEncode({'packageSpec': 'semver@7.8.6', 'binFiles': bin}),
    );
    final entry = {
      'version': '7.8.6',
      'resolved': 'https://registry.npmjs.org/semver/-/semver-7.8.6.tgz',
      'integrity': semverFixtureIntegrity,
      'bin': bin,
    };
    Future<File> writeLock() => File('${install.path}/package-lock.json')
        .writeAsString(
          jsonEncode({
            'lockfileVersion': 3,
            'packages': {
              '': {
                'dependencies': {'semver': '7.8.6'},
              },
              'node_modules/semver': entry,
            },
          }),
        );
    await writeLock();
    await verifyA4SemverFixture(files, id);

    entry['integrity'] = 'sha512-wrong';
    await writeLock();
    await expectLater(
      verifyA4SemverFixture(files, id),
      throwsA(isA<TestFailure>()),
    );
    entry['integrity'] = semverFixtureIntegrity;
    await writeLock();
    // Same file names, lengths and lockfile; one changed source byte must fail.
    final cli = File('${target.path}/bin/semver.js');
    final bytes = await cli.readAsBytes();
    bytes[0] ^= 1;
    await cli.writeAsBytes(bytes);
    await expectLater(
      verifyA4SemverFixture(files, id),
      throwsA(isA<TestFailure>()),
    );
  });
}
