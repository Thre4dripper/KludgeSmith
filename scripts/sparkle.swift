// Update signing for Sparkle (EdDSA / Ed25519), with nothing but CryptoKit.
//
//   swift scripts/sparkle.swift keygen <private-key-file>
//       Creates a key pair. The private key goes to <private-key-file> (keep it secret, e.g. in a
//       password manager and the SPARKLE_PRIVATE_KEY repository secret). The public key is written
//       to scripts/sparkle-public-key.txt, which the build embeds so the app can verify updates.
//
//   SPARKLE_PRIVATE_KEY=<base64> swift scripts/sparkle.swift appcast <zip> <version> <build> <download-url> <notes-url> <out.xml>
//       Signs the release zip and writes the appcast (update feed) that points at it.
import CryptoKit
import Foundation

func fail(_ message: String) -> Never { FileHandle.standardError.write(Data((message + "\n").utf8)); exit(1) }

let args = CommandLine.arguments
guard args.count > 1 else { fail("usage: sparkle.swift keygen <file> | appcast <zip> <version> <build> <url> <notes> <out>") }

switch args[1] {
case "keygen":
    guard args.count == 3 else { fail("usage: sparkle.swift keygen <private-key-file>") }
    let out = URL(fileURLWithPath: args[2])
    guard !FileManager.default.fileExists(atPath: out.path) else { fail("\(out.path) exists; not overwriting a key.") }
    let key = Curve25519.Signing.PrivateKey()
    let secret = key.rawRepresentation.base64EncodedString()
    guard FileManager.default.createFile(atPath: out.path, contents: Data((secret + "\n").utf8),
                                         attributes: [.posixPermissions: 0o600]) else { fail("Couldn't write \(out.path)") }
    let pub = key.publicKey.rawRepresentation.base64EncodedString()
    try! (pub + "\n").write(toFile: "scripts/sparkle-public-key.txt", atomically: true, encoding: .utf8)
    print("Private key → \(out.path) (secret)\nPublic key  → scripts/sparkle-public-key.txt: \(pub)")

case "appcast":
    guard args.count == 8 else { fail("usage: sparkle.swift appcast <zip> <version> <build> <download-url> <notes-url> <out.xml>") }
    let (zip, version, build, url, notes, out) = (args[2], args[3], args[4], args[5], args[6], args[7])
    guard let secret = ProcessInfo.processInfo.environment["SPARKLE_PRIVATE_KEY"],
          let raw = Data(base64Encoded: secret.trimmingCharacters(in: .whitespacesAndNewlines)),
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: raw) else { fail("SPARKLE_PRIVATE_KEY is missing or not a key") }
    guard let archive = FileManager.default.contents(atPath: zip) else { fail("Can't read \(zip)") }
    let signature = try! key.signature(for: archive).base64EncodedString()
    guard key.publicKey.isValidSignature(Data(base64Encoded: signature)!, for: archive) else { fail("Signature check failed") }
    let date = DateFormatter()
    date.locale = Locale(identifier: "en_US_POSIX")
    date.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
    func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    let xml = """
    <?xml version="1.0" encoding="utf-8"?>
    <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
      <channel>
        <title>KludgeSmith</title>
        <item>
          <title>KludgeSmith \(esc(version))</title>
          <pubDate>\(date.string(from: Date()))</pubDate>
          <link>\(esc(notes))</link>
          <sparkle:releaseNotesLink>\(esc(notes))</sparkle:releaseNotesLink>
          <sparkle:version>\(esc(build))</sparkle:version>
          <sparkle:shortVersionString>\(esc(version))</sparkle:shortVersionString>
          <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
          <enclosure url="\(esc(url))" length="\(archive.count)" type="application/octet-stream" sparkle:edSignature="\(signature)"/>
        </item>
      </channel>
    </rss>

    """
    try! xml.write(toFile: out, atomically: true, encoding: .utf8)
    print("appcast → \(out) (\(archive.count) bytes signed)")

default:
    fail("unknown command \(args[1])")
}
