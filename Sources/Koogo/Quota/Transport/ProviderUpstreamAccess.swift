import Foundation

struct ProviderUpstreamAccess: Sendable {
  enum Denial: String, Error, Encodable {
    case restrictedRegion
    case unknownRegion
  }

  static let live = ProviderUpstreamAccess {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForResource = 2
    configuration.httpAdditionalHeaders = ["User-Agent": "Koogo"]
    // A new session cannot reuse an open connection from the previous route.
    let session = URLSession(configuration: configuration)
    defer { session.finishTasksAndInvalidate() }
    let reply = try? await session.data(from: URL(string: "https://api.ip.sb/geoip")!)
    return denial(for: reply)
  }

  let denial: @Sendable () async -> Denial?

  static func denial(for reply: (Data, URLResponse)?) -> Denial? {
    guard
      let (data, response) = reply,
      (response as? HTTPURLResponse)?.statusCode == 200
    else { return .unknownRegion }

    guard
      let countryCode = try? JSONDecoder().decode(CountryResponse.self, from: data).countryCode,
      NSLocale.isoCountryCodes.contains(countryCode)
    else { return .unknownRegion }

    if ["CN", "HK", "MO"].contains(countryCode) {
      return .restrictedRegion
    }
    return nil
  }

  private struct CountryResponse: Decodable {
    let countryCode: String

    private enum CodingKeys: String, CodingKey {
      case countryCode = "country_code"
    }
  }
}
