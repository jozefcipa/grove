import AppKit

// Writing a patch to a git that already exited must be an error, not a fatal signal.
signal(SIGPIPE, SIG_IGN)

let app = NSApplication.shared
MainActor.assumeIsolated {
  let delegate = AppDelegate()
  app.delegate = delegate
  app.setActivationPolicy(.regular)
  app.run()
}
