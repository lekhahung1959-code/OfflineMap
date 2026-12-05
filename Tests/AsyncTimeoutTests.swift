import XCTest
@testable import OfflineMap

final class AsyncTimeoutTests: XCTestCase {
    @MainActor
    func testFastOperationWins() async {
        let value = await AsyncTimeout.run(
            seconds: 0.5,
            operation: {
                try? await Task.sleep(nanoseconds: 10_000_000)
                return 42
            },
            onTimeout: { -1 }
        )
        XCTAssertEqual(value, 42)
    }

    @MainActor
    func testTimeoutWinsAndCancelsOperation() async {
        var observedCancellation = false
        let value = await AsyncTimeout.run(
            seconds: 0.05,
            operation: {
                try? await Task.sleep(nanoseconds: 200_000_000)
                observedCancellation = Task.isCancelled
                return 7
            },
            onTimeout: { 0 }
        )
        XCTAssertEqual(value, 0)
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(observedCancellation)
    }
}
