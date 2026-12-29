import Foundation

extension Date {
  /// the date parsers of foundation and libc stall when every core uses them at once.
  init?(utcTimestamp text: UnsafeRawBufferPointer) {
    let digits = UInt8(ascii: "0")...UInt8(ascii: "9")
    let shape = "0000-00-00T00:00:00.000Z".utf8
    guard
      text.count == shape.count,
      zip(shape, text).allSatisfy({ $0 == digits.lowerBound ? digits ~= $1 : $0 == $1 })
    else {
      return nil
    }
    func number(_ range: Range<Int>) -> Int {
      text[range].reduce(0) { $0 * 10 + Int($1 - digits.lowerBound) }
    }
    let month = number(5..<7)
    let day = number(8..<10)
    let hour = number(11..<13)
    let minute = number(14..<16)
    let second = number(17..<19)
    guard 1...12 ~= month, 1...31 ~= day, hour < 24, minute < 60, second < 60 else {
      return nil
    }
    let monthsSinceMarch = (month + 9) % 12
    let marchYear = monthsSinceMarch < 10 ? number(0..<4) : number(0..<4) - 1
    let leapDays = marchYear / 4 - marchYear / 100 + marchYear / 400
    let days = marchYear * 365 + leapDays + (153 * monthsSinceMarch + 2) / 5 + day - 719_469
    let seconds = ((days * 24 + hour) * 60 + minute) * 60 + second
    self.init(timeIntervalSince1970: Double(seconds) + Double(number(20..<23)) / 1_000)
  }
}
