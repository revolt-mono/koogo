import Darwin

enum MemoryMeasurement {
  static func allocatedHeapBytes() -> Int {
    var statistics = malloc_statistics_t()
    malloc_zone_statistics(malloc_default_zone(), &statistics)
    return statistics.size_in_use
  }
}
