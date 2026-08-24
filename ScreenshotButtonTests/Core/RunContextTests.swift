import Testing

@testable import ScreenshotButton

@Suite("RunContext")
struct RunContextTests {
    @Test("Detects an XCTest-hosted launch", arguments: [
        "XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier",
    ])
    func detectsTestHostLaunch(key: String) {
        #expect(RunContext.isRunningTests(environment: [key: "/some/path"]))
    }

    @Test("A normal app launch is not a test run")
    func normalLaunchIsNotATestRun() {
        #expect(RunContext.isRunningTests(environment: ["HOME": "/Users/someone"]) == false)
    }

    @Test("This very test run is detected as a test run")
    func currentProcessIsATestRun() {
        #expect(RunContext.isRunningTests())
    }
}
