import 'dart:convert';
import 'dart:typed_data';

import 'package:aggregate/platform/android/android_host_device_identity.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android Host identity signs and rotates in the isolated package',
    (tester) async {
      const identityStore = AndroidHostDeviceIdentity();
      final first = await identityStore.loadOrCreate();
      final second = await identityStore.loadOrCreate();

      expect(first.deviceId, second.deviceId);
      expect(first.publicKeySpki, second.publicKeySpki);
      expect(first.deviceId, matches(RegExp(r'^device-[a-f0-9]{32}$')));

      final message = Uint8List.fromList(
        utf8.encode('aggregate-host-pairing-v1'),
      );
      final firstSignature = await identityStore.sign(message);
      expect(firstSignature.length, inInclusiveRange(64, 80));

      final rotated = await identityStore.rotate();
      expect(rotated.deviceId, isNot(first.deviceId));
      expect(rotated.publicKeySpki, isNot(first.publicKeySpki));
      final persisted = await identityStore.loadOrCreate();
      expect(persisted.deviceId, rotated.deviceId);
      expect(persisted.publicKeySpki, rotated.publicKeySpki);
      final rotatedSignature = await identityStore.sign(message);
      expect(rotatedSignature.length, inInclusiveRange(64, 80));

      // Only public test keys and signatures over the fixed fixture message.
      final fixture = jsonEncode({
        'originalPublicKey': base64Encode(first.publicKeySpki),
        'originalSignature': base64Encode(firstSignature),
        'rotatedPublicKey': base64Encode(rotated.publicKeySpki),
        'rotatedSignature': base64Encode(rotatedSignature),
      });
      debugPrint('A5_HOST_IDENTITY_SIGNATURE_FIXTURE $fixture');

      debugPrint('A5_HOST_IDENTITY_TEST_COMPLETED');
    },
    skip: !const bool.fromEnvironment('A5_HOST_IDENTITY_TEST'),
  );
}
