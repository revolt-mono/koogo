import Foundation

@main
enum KoogoMain {
  static func main() async {
    let arguments = CommandLine.arguments
    do {
      var output: Data
      if arguments.contains("--report") {
        output = try await SystemReport.generate()
      } else if let flag = arguments.firstIndex(of: "--benchmark") {
        let home = arguments.dropFirst(flag + 1).first.map { URL(filePath: $0, directoryHint: .isDirectory) }
          ?? FileManager.default.homeDirectoryForCurrentUser
        output = try await UsageBenchmark.run(home: home)
      } else {
        KoogoApp.main()
        return
      }
      output.append(0x0A)
      FileHandle.standardOutput.write(output)
    } catch {
      FileHandle.standardError.write(Data("failed: \(error)\n".utf8))
      exit(1)
    }
  }
}
