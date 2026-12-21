import Foundation

struct GitError: Error, CustomStringConvertible {
  let args: [String]
  let status: Int32
  let stderr: String

  var description: String {
    let message = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
    return message.isEmpty ? "git \(args.first ?? "") failed (exit \(status))" : message
  }
}

/// Thin async wrapper over the `git` CLI. Every other file in Git/ builds on `run`.
enum Git {
  private static let executable = URL(fileURLWithPath: "/usr/bin/git")

  private static let environment: [String: String] = {
    var env = ProcessInfo.processInfo.environment
    // Background `status` must never take index.lock away from the user's own git commands.
    env["GIT_OPTIONAL_LOCKS"] = "0"
    env["GIT_TERMINAL_PROMPT"] = "0"
    env["LC_MESSAGES"] = "C"
    return env
  }()

  /// Runs git in `dir` off the main thread and returns stdout.
  /// `okCodes` lists exit codes that are not failures (`diff --no-index` exits 1 on differences).
  @discardableResult
  static func run(
    _ args: [String], in dir: String, input: Data? = nil, okCodes: Set<Int32> = [0]
  ) async throws -> Data {
    try await withCheckedThrowingContinuation { continuation in
      DispatchQueue.global(qos: .userInitiated).async {
        continuation.resume(with: Result { try runSync(args, in: dir, input: input, okCodes: okCodes) })
      }
    }
  }

  static func text(_ args: [String], in dir: String) async throws -> String {
    String(decoding: try await run(args, in: dir), as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private final class Box: @unchecked Sendable { var data = Data() }

  private static func runSync(
    _ args: [String], in dir: String, input: Data?, okCodes: Set<Int32>
  ) throws -> Data {
    let process = Process()
    process.executableURL = executable
    // Literal pathspecs: a file called `[x].txt` or `*.md` must not be treated as a glob.
    process.arguments = ["-c", "core.quotepath=off", "--literal-pathspecs"] + args
    process.currentDirectoryURL = URL(fileURLWithPath: dir)
    process.environment = environment

    let stdout = Pipe(), stderr = Pipe(), stdin = Pipe()
    process.standardOutput = stdout
    process.standardError = stderr
    process.standardInput = input == nil ? FileHandle.nullDevice : stdin
    try process.run()

    if let input {
      DispatchQueue.global().async {
        try? stdin.fileHandleForWriting.write(contentsOf: input)
        try? stdin.fileHandleForWriting.close()
      }
    }
    // Drain stderr concurrently so a chatty git can't fill the pipe and deadlock.
    let errBox = Box(), group = DispatchGroup()
    group.enter()
    DispatchQueue.global().async {
      errBox.data = stderr.fileHandleForReading.readDataToEndOfFile()
      group.leave()
    }
    let data = stdout.fileHandleForReading.readDataToEndOfFile()
    group.wait()
    process.waitUntilExit()

    guard okCodes.contains(process.terminationStatus) else {
      throw GitError(
        args: args, status: process.terminationStatus,
        stderr: String(decoding: errBox.data, as: UTF8.self))
    }
    return data
  }
}
