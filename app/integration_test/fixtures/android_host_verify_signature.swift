import CryptoKit
import Foundation

private struct Request: Decodable {
  let publicKeySpki: Data
  let message: Data
  let signature: Data
}

do {
  let input = FileHandle.standardInput.readDataToEndOfFile()
  let request = try JSONDecoder().decode(Request.self, from: input)
  let key = try P256.Signing.PublicKey(derRepresentation: request.publicKeySpki)
  let signature = try P256.Signing.ECDSASignature(derRepresentation: request.signature)
  exit(key.isValidSignature(signature, for: request.message) ? 0 : 1)
} catch {
  exit(1)
}
