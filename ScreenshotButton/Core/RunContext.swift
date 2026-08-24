import Foundation

/// Whether this process is an `xcodebuild test` run rather than a real launch.
///
/// Unit tests are hosted in the app target, so `@main` — and every launch side
/// effect it kicks off — runs on each test invocation. Anything that probes a
/// TCC permission has to sit that out: the Accessibility grant is keyed to the
/// binary's code signature, so a freshly built test host is untrusted and macOS
/// shows the "would like to control this computer" prompt on every run.
enum RunContext {
    static func isRunningTests(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> Bool {
        environment["XCTestConfigurationFilePath"] != nil
            || environment["XCTestBundlePath"] != nil
            || environment["XCTestSessionIdentifier"] != nil
    }
}
