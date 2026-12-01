import Foundation
import Testing

@testable import Koogo

struct ProviderUpstreamAccessTests {
  @Test
  func `only a successful lookup with a known country can authorize a provider`() throws {
    let url = try #require(URL(string: "https://geo.example/"))
    func denial(_ body: String, status: Int = 200) throws -> ProviderUpstreamAccess.Denial? {
      let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
      return ProviderUpstreamAccess.denial(for: (Data(body.utf8), response))
    }

    #expect(ProviderUpstreamAccess.denial(for: nil) == .unknownRegion)
    #expect(try denial(#"{"country":"China","country_code":"CN"}"#) == .restrictedRegion)
    for (status, body) in [
      (429, #"{"country_code":"SG"}"#),
      (200, "<html>Sign in</html>"),
      (200, #"{"country_code":null}"#),
      (200, #"{"country":"SG"}"#),
    ] + ["XX", "T1", "001", "EU", "cn", " SG"].map({ (200, #"{"country_code":"\#($0)"}"#) }) {
      #expect(try denial(body, status: status) == .unknownRegion)
    }
    for country in ["SG", "HK", "MO", "TW"] {
      #expect(try denial(#"{"country_code":"\#(country)"}"#) == nil)
    }
  }
}
