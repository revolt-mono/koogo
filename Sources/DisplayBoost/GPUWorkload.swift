import Metal

/// macos lowers the gpu clock between frames, so small back-to-back jobs hold the clock up.
enum GPUWorkload {
  @concurrent
  static func run() async throws {
    guard
      let device = MTLCreateSystemDefaultDevice(),
      let queue = device.makeMTL4CommandQueue(),
      let allocator = device.makeCommandAllocator(),
      let commandBuffer = device.makeCommandBuffer(),
      let values = device.makeBuffer(
        length: threads * MemoryLayout<Float>.stride,
        options: .storageModePrivate,
      ),
      let function = try await device.makeLibrary(source: source, options: nil)
        .makeFunction(name: "work")
    else { throw MetalUnavailable() }
    let pipeline = try await device.makeComputePipelineState(function: function)

    let residency = try device.makeResidencySet(descriptor: MTLResidencySetDescriptor())
    residency.addAllocation(values)
    residency.commit()
    queue.addResidencySet(residency)

    let tableDescriptor = MTL4ArgumentTableDescriptor()
    tableDescriptor.maxBufferBindCount = 1
    let arguments = try device.makeArgumentTable(descriptor: tableDescriptor)
    arguments.setAddress(values.gpuAddress, index: 0)

    while !Task.isCancelled {
      allocator.reset()
      commandBuffer.beginCommandBuffer(allocator: allocator)
      guard let encoder = commandBuffer.makeComputeCommandEncoder() else {
        throw MetalUnavailable()
      }
      encoder.setComputePipelineState(pipeline)
      encoder.setArgumentTable(arguments)
      encoder.dispatchThreads(
        threadsPerGrid: MTLSize(width: threads, height: 1, depth: 1),
        threadsPerThreadgroup: MTLSize(width: 256, height: 1, depth: 1),
      )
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

  private static let threads = 2048

  private static let source = """
    #include <metal_stdlib>
    using namespace metal;

    kernel void work(device float *values [[buffer(0)]], uint index [[thread_position_in_grid]]) {
      float value = values[index];
      for (uint i = 0; i < 4; i++) {
        value = sin(value) * cos(value) + 0.001f;
      }
      values[index] = value;
    }
    """
}
