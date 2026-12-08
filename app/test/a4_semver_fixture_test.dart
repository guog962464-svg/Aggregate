import 'dart:convert';
import 'dart:io';

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:crypto/crypto.dart';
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
    const fixture = 'test/fixtures/npm/semver-7.8.6.tgz';
    final archive = File(File(fixture).existsSync() ? fixture : 'app/$fixture');
    final digest = await sha512.bind(archive.openRead()).single;
    expect('sha512-${base64Encode(digest.bytes)}', semverFixtureIntegrity);
    final unpack = await Process.run('tar', [
      '-xzf',
      archive.absolute.path,
      '--strip-components=1',
      '-C',
      target.path,
    ]);
    expect(unpack.exitCode, 0, reason: unpack.stderr.toString());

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
