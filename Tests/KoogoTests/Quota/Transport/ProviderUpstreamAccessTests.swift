import Foundation
import Testing

@testable import Quota

struct ProviderUpstreamAccessTests {
  @Test
  func `only a successful lookup in a permitted region authorizes a provider`() throws {
    let url = try #require(URL(string: "https://geo.example/"))
    func denial(_ body: String, status: Int = 200) throws -> ProviderUpstreamAccess.Denial? {
      let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
      return ProviderUpstreamAccess.denial(for: (Data(body.utf8), response))
    }

    func country(_ code: String) -> String {
      #"{"country_code":"\#(code)"}"#
    }

    for code in ["CN", "HK", "MO"] {
      #expect(try denial(country(code)) == .restrictedRegion)
    }
    for code in ["SG", "TW"] {
      #expect(try denial(country(code)) == nil)
    }
    for code in ["XX", "T1", "001", "EU", "cn", " SG"] {
      #expect(try denial(country(code)) == .unknownRegion)
    }

    #expect(ProviderUpstreamAccess.denial(for: nil) == .unknownRegion)
    #expect(try denial(country("SG"), status: 429) == .unknownRegion)
    for body in ["<html>Sign in</html>", #"{"country_code":null}"#, #"{"country":"SG"}"#] {
      #expect(try denial(body) == .unknownRegion)
    }
  }
}
