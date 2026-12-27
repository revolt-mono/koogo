import Metal

/// macos lowers the gpu clock unless jobs run back to back, and jobs much longer than 10 µs delay frames.
enum GPUWorkload {
  @concurrent
  static func run() async throws {
    guard
      let device = MTLCreateSystemDefaultDevice(),
      let queue = device.makeMTL4CommandQueue(),
      let allocator = device.makeCommandAllocator(),
      let commandBuffer = device.makeCommandBuffer(),
      let function = try await device.makeLibrary(source: source, options: nil)
        .makeFunction(name: "work")
    else { throw MetalUnavailable() }
    let pipeline = try await device.makeComputePipelineState(function: function)
    let singleThread = MTLSize(width: 1, height: 1, depth: 1)

    while !Task.isCancelled {
      allocator.reset()
      commandBuffer.beginCommandBuffer(allocator: allocator)
      guard let encoder = commandBuffer.makeComputeCommandEncoder() else {
        throw MetalUnavailable()
      }
      encoder.setComputePipelineState(pipeline)
      encoder.dispatchThreads(threadsPerGrid: singleThread, threadsPerThreadgroup: singleThread)
      encoder.endEncoding()
      commandBuffer.endCommandBuffer()

      try await withCheckedThrowingContinuation {
        (completion: CheckedContinuation<Void, any Error>) in
        let options = MTL4CommitOptions()
        options.addFeedbackHandler { feedback in
          if let error = feedback.error {
            completion.resume(throwing: error)
          } else {
            completion.resume()
          }
        }
        queue.commit([commandBuffer], options: options)
      }
    }
  }

  private struct MetalUnavailable: Error { }

  private static let source =
    "kernel void work() { for (volatile uint i = 0; i < 100; i++) { } }"
}
