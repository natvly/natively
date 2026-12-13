import UIKit
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  @MainActor
  func testApplicationHasANativeRoot() {
    XCTAssertTrue(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .contains { $0.rootViewController is NativelyViewController })
  }
}
