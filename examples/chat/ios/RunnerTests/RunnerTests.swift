import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  func testStandaloneIdentifier() {
    XCTAssertEqual(Bundle.main.bundleIdentifier, "dev.natively.example.chat")
  }
}
