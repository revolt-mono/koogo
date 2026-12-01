import Foundation

struct ProviderUpstreamAccess: Sendable {
  init(lookup: @escaping @Sendable () async throws -> (Data, URLResponse)) {
    self.lookup = lookup
  }

  enum Denial: String, Error, Encodable {
    case restrictedRegion
    case unknownRegion

    var message: String {
      switch self {
      case .restrictedRegion: "Provider access paused in this region."
      case .unknownRegion: "Provider access paused. Region unknown."
      }
    }
  }

  static let live = ProviderUpstreamAccess {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForResource = 2
    configuration.httpAdditionalHeaders = ["User-Agent": "Koogo"]
    // A new session cannot reuse an open connection from the previous route.
    let session = URLSession(configuration: configuration)
    defer { session.finishTasksAndInvalidate() }
    return try await session.data(from: URL(string: "https://api.ip.sb/geoip")!)
  }

  func denial() async -> Denial? {
    guard
      let (data, response) = try? await lookup(),
      (response as? HTTPURLResponse)?.statusCode == 200,
      let countryCode = try? JSONDecoder().decode(CountryResponse.self, from: data).countryCode,
      NSLocale.isoCountryCodes.contains(countryCode)
    else { return .unknownRegion }
    return countryCode == "CN" ? .restrictedRegion : nil
  }

  private struct CountryResponse: Decodable {
    let countryCode: String

    private enum CodingKeys: String, CodingKey {
      case countryCode = "country_code"
    }
  }

  private let lookup: @Sendable () async throws -> (Data, URLResponse)
}
