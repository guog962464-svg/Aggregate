// Verify public signing fixtures from the isolated Android host-identity runner.
// Usage: swift verify_android_host_identity_fixture.swift < runner.log
import CryptoKit
import Foundation

private struct Fixture: Decodable {
  let originalPublicKey: Data
  let originalSignature: Data
  let rotatedPublicKey: Data
  let rotatedSignature: Data
}

private enum VerificationFailure: Error {
  case missingOrDuplicateFixture
  case wrongSignatureResult
}

private func verifyFixture() throws {
  let marker = "A5_HOST_IDENTITY_SIGNATURE_FIXTURE "
  var fixture: Fixture?
  while let line = readLine() {
    guard let range = line.range(of: marker) else { continue }
    guard fixture == nil else { throw VerificationFailure.missingOrDuplicateFixture }
    fixture = try JSONDecoder().decode(Fixture.self, from: Data(line[range.upperBound...].utf8))
  }
  guard let fixture else { throw VerificationFailure.missingOrDuplicateFixture }

  let message = Data("aggregate-host-pairing-v1".utf8)
  let tamperedMessage = message + Data([0])
  let originalKey = try P256.Signing.PublicKey(derRepresentation: fixture.originalPublicKey)
  let rotatedKey = try P256.Signing.PublicKey(derRepresentation: fixture.rotatedPublicKey)
  let originalSignature = try P256.Signing.ECDSASignature(derRepresentation: fixture.originalSignature)
  let rotatedSignature = try P256.Signing.ECDSASignature(derRepresentation: fixture.rotatedSignature)

  guard originalKey.isValidSignature(originalSignature, for: message),
        rotatedKey.isValidSignature(rotatedSignature, for: message),
        !originalKey.isValidSignature(rotatedSignature, for: message),
        !rotatedKey.isValidSignature(originalSignature, for: message),
        !originalKey.isValidSignature(originalSignature, for: tamperedMessage),
        !rotatedKey.isValidSignature(rotatedSignature, for: tamperedMessage)
  else { throw VerificationFailure.wrongSignatureResult }
}

do {
  try verifyFixture()
  print("Android fixture: both signatures valid; cross-key and tampered-message checks rejected.")
} catch {
  FileHandle.standardError.write(Data("Android host identity fixture verification failed: \(error)\n".utf8))
  exit(1)
}
