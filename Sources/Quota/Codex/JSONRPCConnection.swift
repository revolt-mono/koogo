import Foundation

struct JSONRPCConnection: ~Copyable {
  init(_ streams: consuming ToolStreams) {
    self.streams = streams
    decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .secondsSince1970
  }

  mutating func request<Value: Decodable>(
    _ method: String,
    params: some Encodable?,
  ) async throws -> Value {
    let id = nextID
    nextID += 1
    try await send(Request(id: id, method: method, params: params))
    return try await streams.first { line in
      let header = try decoder.decode(Header.self, from: line)
      guard header.method == nil, header.id == id else { return nil }
      return try decoder.decode(Response<Value>.self, from: line).result
    }
  }

  func notify(_ method: String) async throws {
    try await send(Notification(method: method))
  }

  private var streams: ToolStreams
  private let decoder: JSONDecoder
  private var nextID = 1

  private func send(_ message: some Encodable) async throws {
    var data = try JSONEncoder().encode(message)
    data.append(0x0A)
    try await streams.write(data)
  }
}

extension JSONRPCConnection {
  private struct Request<Params: Encodable>: Encodable {
    let id: Int
    let method: String
    let params: Params?
  }

  private struct Notification: Encodable {
    let method: String
  }

  private struct Header: Decodable {
    let id: Int?
    let method: String?
  }

  private struct Response<Value: Decodable>: Decodable {
    init(from decoder: any Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      if container.contains(.error) {
        throw ToolFailure.rpc(code: try container.decode(RemoteError.self, forKey: .error).code)
      }
      result = try container.decode(Value.self, forKey: .result)
    }

    let result: Value

    private enum CodingKeys: CodingKey {
      case result
      case error
    }

    private struct RemoteError: Decodable {
      let code: Int
    }
  }
}
