import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/npm_inventory_matcher.dart';

void main() {
  InstalledNpmPackage package(List<String> bins) => InstalledNpmPackage(
    id: const NpmPackageId('installed-package'),
    spec: const NpmPackageSpec(name: 'semver', version: '7.8.6'),
    bins: bins,
  );

  final receipt = package(['semver', 'second']);
  test('installed inventory may reorder the same bins', () {
    expect(package(['second', 'semver']), matchesInstalledReceipt(receipt));
  });
  test('installed inventory must not omit a bin from the receipt', () {
    expect(package(['semver']), isNot(matchesInstalledReceipt(receipt)));
  });
  test('installed inventory must not add a bin to the receipt', () {
    expect(
      package(['semver', 'second', 'extra']),
      isNot(matchesInstalledReceipt(receipt)),
    );
  });
}
