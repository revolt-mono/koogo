import Testing

@testable import Usage

struct UsageEventIDTests {
  @Test
  func `ids preserve the order and boundaries of logged fields`() {
    func id(_ fields: String...) -> UsageEventID {
      UsageEventID { hasher in
        for field in fields {
          hasher.combine(field)
        }
      }
    }
    let ids = [
      id("ab", "c"),
      id("a", "bc"),
      id("c", "ab"),
      id("abc"),
    ]

    #expect(Set(ids).count == ids.count)
    #expect(id("ab", "c") == id("ab", "c"))
  }
}
