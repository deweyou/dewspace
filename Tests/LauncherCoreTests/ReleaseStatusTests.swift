import Foundation
import Testing

@testable import DewSpace

@Test func localUpdateCheckUsesReleaseBuildNumber() throws {
  let feed = Data("""
    <rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
      <channel><item>
        <sparkle:version>10</sparkle:version>
        <sparkle:shortVersionString>0.2.0</sparkle:shortVersionString>
      </item></channel>
    </rss>
    """.utf8)
  #expect(try ReleaseStatus.read(feed, status: 200, installed: "9") == .available("0.2.0"))
  #expect(try ReleaseStatus.read(feed, status: 200, installed: "10") == .current)
  #expect(try ReleaseStatus.read(feed, status: 200, installed: "11") == .current)
}

@Test func localUpdateCheckDistinguishesMissingFeedFromErrors() throws {
  #expect(try ReleaseStatus.read(Data(), status: 404, installed: "1") == .unpublished)
  for status in [403, 429, 500, 200] {
    #expect(throws: URLError.self) {
      try ReleaseStatus.read(Data("<rss/>".utf8), status: status, installed: "1")
    }
  }
}
