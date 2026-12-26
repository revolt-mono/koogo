enum CodexUsagePricing {
  static func charge(model logged: ModelID, speed: CodexSpeed, tokens: CodexTokenUsage) -> UsageCharge {
    guard let index = prices.index(forKey: aliases[logged] ?? logged) else {
      return .unpriced(logged)
    }
    let (model, price) = prices[index]
    guard let standardCost = price.rates.cost(of: tokens) else {
      return .unpriced(logged)
    }

    // codex logs the selected speed even for models without that speed; those requests are priced at standard.
    let percent = price.speedPercents[speed, default: 100]
    return .priced(standardCost.scaled(by: percent, over: 100), model: model)
  }

  static func displayName(of model: ModelID) -> String? {
    prices[model]?.displayName
  }

  private struct Rates: Sendable {
    init(input: UInt64, cachedInput: UInt64, output: UInt64, supportsCacheWrite: Bool) {
      self.input = Picodollars(nanodollars: input)
      self.cachedInput = Picodollars(nanodollars: cachedInput)
      self.output = Picodollars(nanodollars: output)
      self.supportsCacheWrite = supportsCacheWrite
    }

    private(set) var input: Picodollars
    private(set) var cachedInput: Picodollars
    private(set) var output: Picodollars
    let supportsCacheWrite: Bool

    var longContext: Rates {
      var rates = self
      rates.input = input * 2
      rates.cachedInput = cachedInput * 2
      rates.output = output.scaled(by: 3, over: 2)
      return rates
    }

    func cost(of tokens: CodexTokenUsage) -> Picodollars? {
      guard tokens.cacheWrite == 0 || supportsCacheWrite else {
        return nil
      }
      let cacheWrite = input.scaled(by: 5, over: 4)
      return input * tokens.uncachedInput + cachedInput * tokens.cachedInput + cacheWrite * tokens.cacheWrite
        + output * tokens.output
    }
  }

  private enum ContextRates: Sendable {
    case flat(Rates)
    case tiered(Rates)

    func cost(of tokens: CodexTokenUsage) -> Picodollars? {
      switch self {
      case .flat(let rates):
        rates.cost(of: tokens)
      case .tiered(let rates):
        (tokens.input > longContextThreshold ? rates.longContext : rates).cost(of: tokens)
      }
    }
  }

  private struct ModelPrice: Sendable {
    let displayName: String
    let rates: ContextRates
    /// gpt 6.2 ultrafast uses the regular price, not the promotion ending 2027-02-28.
    let speedPercents: [CodexSpeed: UInt64]
  }

  private static let longContextThreshold: UInt64 = 272_000

  /// https://developers.openai.com/api/docs/pricing
  private static let prices: [ModelID: ModelPrice] = [
    "gpt-6.3-astra": ModelPrice(
      displayName: "GPT 6.3 Astra",
      rates: .tiered(Rates(input: 8_000, cachedInput: 400, output: 40_000, supportsCacheWrite: true)),
      speedPercents: [.fast: 200],
    ),
    "gpt-6.2-astra": ModelPrice(
      displayName: "GPT 6.2 Astra",
      rates: .tiered(Rates(input: 8_000, cachedInput: 400, output: 40_000, supportsCacheWrite: true)),
      speedPercents: [.fast: 200, .ultrafast: 600],
    ),
    "gpt-6.2-sol": ModelPrice(
      displayName: "GPT 6.2 Sol",
      rates: .tiered(Rates(input: 2_000, cachedInput: 100, output: 10_000, supportsCacheWrite: true)),
      speedPercents: [.fast: 200, .ultrafast: 600],
    ),
    "gpt-6.1-sol": ModelPrice(
      displayName: "GPT 6.1 Sol",
      rates: .tiered(Rates(input: 2_000, cachedInput: 100, output: 10_000, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200, .ultrafast: 600],
    ),
    "gpt-6.1-terra": ModelPrice(
      displayName: "GPT 6.1 Terra",
      rates: .tiered(Rates(input: 1_000, cachedInput: 50, output: 5_000, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-6-astra": ModelPrice(
      displayName: "GPT 6 Astra",
      rates: .tiered(Rates(input: 10_000, cachedInput: 1_000, output: 50_000, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200, .ultrafast: 600],
    ),
    "gpt-6-sol": ModelPrice(
      displayName: "GPT 6 Sol",
      rates: .tiered(Rates(input: 2_000, cachedInput: 200, output: 10_000, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-6-luna": ModelPrice(
      displayName: "GPT 6 Luna",
      rates: .tiered(Rates(input: 100, cachedInput: 10, output: 500, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-daybreak-blue-latest": ModelPrice(
      displayName: "Daybreak Blue",
      rates: .tiered(Rates(input: 5_000, cachedInput: 500, output: 30_000, supportsCacheWrite: true)),
      speedPercents: [:],
    ),
    "gpt-5.6-sol": ModelPrice(
      displayName: "GPT 5.6 Sol",
      rates: .tiered(Rates(input: 5_000, cachedInput: 500, output: 30_000, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-5.6-terra": ModelPrice(
      displayName: "GPT 5.6 Terra",
      rates: .tiered(Rates(input: 2_000, cachedInput: 200, output: 12_000, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-5.6-luna": ModelPrice(
      displayName: "GPT 5.6 Luna",
      rates: .tiered(Rates(input: 200, cachedInput: 20, output: 1_200, supportsCacheWrite: true)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-5.5": ModelPrice(
      displayName: "GPT 5.5",
      rates: .tiered(Rates(input: 5_000, cachedInput: 500, output: 30_000, supportsCacheWrite: false)),
      speedPercents: [.flex: 50, .fast: 250],
    ),
    "gpt-5.4": ModelPrice(
      displayName: "GPT 5.4",
      rates: .tiered(Rates(input: 2_500, cachedInput: 250, output: 15_000, supportsCacheWrite: false)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-5.4-mini": ModelPrice(
      displayName: "GPT 5.4 Mini",
      rates: .flat(Rates(input: 750, cachedInput: 75, output: 4_500, supportsCacheWrite: false)),
      speedPercents: [.flex: 50, .fast: 200],
    ),
    "gpt-5.3-codex": ModelPrice(
      displayName: "GPT 5.3 Codex",
      rates: .flat(Rates(input: 1_750, cachedInput: 175, output: 14_000, supportsCacheWrite: false)),
      speedPercents: [.fast: 200],
    ),
  ]

  private static let aliases: [ModelID: ModelID] = ["gpt-5.6": "gpt-5.6-sol"]
}
