import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/macos/host/host_device_signature_verifier.dart';

import '../integration_test/macos_android_host_setup_fixture_test.dart'
    show registerHostSetupFixture;

void main() {
  final verifier = Platform.environment['AGGREGATE_FIXTURE_SIGNATURE_VERIFIER'];
  if (!Platform.isMacOS || verifier == null) {
    throw StateError('Run the Mac loopback fixture with --headless');
  }
  registerHostSetupFixture(_FixtureSignatureVerifier(verifier));
}

final class _FixtureSignatureVerifier implements HostDeviceSignatureVerifier {
  const _FixtureSignatureVerifier(this.executable);

  final String executable;

  @override
  Future<bool> verify({
    required List<int> publicKeySpki,
    required List<int> message,
    required List<int> signatureDer,
  }) async {
    final process = await Process.start(executable, const []);
    final output = process.stdout.drain<void>();
    final errors = process.stderr.drain<void>();
    process.stdin.write(
      jsonEncode({
        'publicKeySpki': base64Encode(publicKeySpki),
        'message': base64Encode(message),
        'signature': base64Encode(signatureDer),
      }),
    );
    await process.stdin.close();
    final exitCode = await process.exitCode;
    await output;
    await errors;
    return exitCode == 0;
  }
}
