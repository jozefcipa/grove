import Foundation
import Testing

@testable import Grove

@Suite struct ParserTests {
  @Test func statusParsesStagedUnstagedRenamedUntracked() {
    let records = [
      "1 MM N... 100644 100644 100644 aaa bbb both.txt",
      "1 A. N... 000000 100644 100644 000 bbb added.txt",
      "2 R. N... 100644 100644 100644 aaa bbb R100 new name.txt", "old name.txt",
      "? new/file.txt",
      "! ignored.log",
    ]
    let data = Data((records.joined(separator: "\0") + "\0").utf8)
    let status = StatusParser.parse(data)
    #expect(status.staged.map(\.path) == ["both.txt", "added.txt", "new name.txt"])
    #expect(status.staged.last?.oldPath == "old name.txt")
    #expect(status.staged.last?.kind == .renamed)
    #expect(status.unstaged.map(\.path) == ["both.txt", "new/file.txt"])
    #expect(status.unstaged.last?.kind == .untracked)
  }

  @Test func diffParserKeepsCRLFAndNumbers() {
    let patch = "diff --git a/f b/f\nindex 1..2 100644\n--- a/f\n+++ b/f\n@@ -3,2 +3,3 @@ func\n one\r\n-two\n+TWO\n+three\n"
    let diff = DiffParser.parse(Data(patch.utf8))
    #expect(diff.hunks.count == 1)
    let lines = diff.hunks[0].lines
    #expect(lines.map(\.kind) == [.context, .removed, .added, .added])
    #expect(lines[0].text == "one")
    #expect(lines[1].oldNumber == 4)
    #expect(lines[3].newNumber == 5)
    #expect(diff.header == "diff --git a/f b/f\nindex 1..2 100644\n--- a/f\n+++ b/f\n")
    #expect(diff.header + diff.hunks[0].raw == patch)
  }

  @Test func worktreeListSkipsNothingButParsesFields() {
    let text = "worktree /r\nHEAD abc\nbranch refs/heads/main\n\nworktree /r-feat\nHEAD def\ndetached\nprunable gitdir file points to non-existent location\n"
    let entries = WorktreeListParser.parse(text)
    #expect(entries.map(\.path) == ["/r", "/r-feat"])
    #expect(entries[0].branchRef == "refs/heads/main")
    #expect(entries[1].isPrunable)
  }

  @Test func logParserDropsTagsAndHeadArrow() {
    let record = "abc\0p1 p2\0Ann\01700000000\0HEAD -> main, origin/main, tag: v1\0Fix: thing\u{1e}\n"
    let commit = LogParser.parse(Data(record.utf8)).first
    #expect(commit?.refs == ["main", "origin/main"])
    #expect(commit?.parents == ["p1", "p2"])
    #expect(commit?.subject == "Fix: thing")
  }
}

/// Runs the real git against a throwaway repo: hunk-level stage/unstage is the riskiest feature.
@Suite struct HunkStagingTests {
  @Test func stageAndUnstageOneHunk() async throws {
    let dir = NSTemporaryDirectory() + "grove-test-\(UUID().uuidString)"
    try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(atPath: dir) }
    func git(_ args: String...) async throws { try await Git.run(args, in: dir) }

    try await git("init", "-q")
    try await git("config", "user.email", "t@t")
    try await git("config", "user.name", "t")
    let original = (1...40).map { "line \($0)" }.joined(separator: "\n") + "\n"
    try original.write(toFile: dir + "/f.txt", atomically: true, encoding: .utf8)
    try await git("add", ".")
    try await git("commit", "-qm", "init")

    var edited = original.components(separatedBy: "\n")
    edited[1] = "CHANGED 2"
    edited[37] = "CHANGED 38"
    try edited.joined(separator: "\n").write(toFile: dir + "/f.txt", atomically: true, encoding: .utf8)

    let change = FileChange(path: "f.txt", oldPath: nil, kind: .modified, staged: false)
    let unstaged = try await Git.diff(of: change, in: dir)
    #expect(unstaged.hunks.count == 2)

    try await Git.applyHunk(1, of: unstaged, reverse: false, in: dir)
    var status = await Git.status(in: dir)
    #expect(status.staged.map(\.path) == ["f.txt"])
    #expect(status.unstaged.map(\.path) == ["f.txt"])
    let staged = try await Git.diff(of: FileChange(path: "f.txt", oldPath: nil, kind: .modified, staged: true), in: dir)
    #expect(staged.hunks.count == 1)
    #expect(staged.hunks[0].lines.contains { $0.text == "CHANGED 38" })
    #expect(try await Git.diff(of: change, in: dir).hunks.count == 1)

    try await Git.applyHunk(0, of: staged, reverse: true, in: dir)
    status = await Git.status(in: dir)
    #expect(status.staged.isEmpty)

    // Unstaging works before the first commit too.
    let fresh = dir + "/sub"
    try FileManager.default.createDirectory(atPath: fresh, withIntermediateDirectories: true)
    try await Git.run(["init", "-q"], in: fresh)
    try "x\n".write(toFile: fresh + "/a.txt", atomically: true, encoding: .utf8)
    try await Git.stage(["a.txt"], in: fresh)
    try await Git.unstage(["a.txt"], in: fresh)
    let unborn = await Git.status(in: fresh)
    #expect(unborn.staged.isEmpty)
    #expect(unborn.unstaged.map(\.kind) == [.untracked])
  }
}

@Suite struct LinkResolverTests {
  private static let subject = "fix(AB#3300624): keep narrow spaces in native PDFs (#11386)"

  @Test func githubRemoteLinksPullRequests() {
    var settings = LinkSettings.defaults
    settings.rules[0].url = "https://dev.azure.com/acme/_workitems/edit/{1}"  // user's own organisation
    let resolver = LinkResolver(remoteURL: "git@github.com:acme/shop.git", settings: settings)

    let links = resolver.links(in: Self.subject)
    #expect(links.map(\.url.absoluteString) == [
      "https://dev.azure.com/acme/_workitems/edit/3300624",
      "https://github.com/acme/shop/pull/11386",
    ])
    #expect(resolver.commitURL(sha: "abc123")?.absoluteString == "https://github.com/acme/shop/commit/abc123")
  }

  @Test func azureDevOpsRemoteSuppliesOrgAndProject() {
    let resolver = LinkResolver(remoteURL: "git@ssh.dev.azure.com:v3/acme/Platform/infra", settings: .defaults)
    let links = resolver.links(in: Self.subject)
    #expect(links.first?.url.absoluteString == "https://dev.azure.com/acme/_workitems/edit/3300624")
    #expect(links.last?.url.absoluteString == "https://dev.azure.com/acme/Platform/_git/infra/pullrequest/11386")
    #expect(resolver.commitURL(sha: "abc")?.absoluteString == "https://dev.azure.com/acme/Platform/_git/infra/commit/abc")
  }

  @Test func unresolvedPlaceholdersMeanNoLink() {
    // GitHub-hosted: {org} is unknown, so the AB# stays plain text.
    let resolver = LinkResolver(remoteURL: "https://github.com/acme/shop", settings: .defaults)
    #expect(resolver.links(in: Self.subject).map(\.url.absoluteString) == ["https://github.com/acme/shop/pull/11386"])
    #expect(LinkResolver(remoteURL: nil, settings: .defaults).commitURL(sha: "abc") == nil)
  }

  @Test func rangesPointAtTheMatchedText() throws {
    let resolver = LinkResolver(remoteURL: "https://github.com/a/b", settings: .defaults)
    let link = try #require(resolver.links(in: "feat: thing (#7)").first)
    #expect(("feat: thing (#7)" as NSString).substring(with: link.range) == "#7")
  }
}
