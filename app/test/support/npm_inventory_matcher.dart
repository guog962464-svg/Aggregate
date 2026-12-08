import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher matchesInstalledReceipt(InstalledNpmPackage receipt) =>
    isA<InstalledNpmPackage>()
        .having((p) => p.id.value, 'package ID', receipt.id.value)
        .having((p) => p.spec.toJson(), 'package spec', receipt.spec.toJson())
        .having((p) => p.bins, 'package bins', unorderedEquals(receipt.bins));
