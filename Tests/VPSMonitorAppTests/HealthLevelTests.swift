import XCTest
@testable import VPSMonitorApp

final class HealthLevelTests: XCTestCase {
    func testAggregationTakesWorstLevel() {
        let levels: [HealthLevel] = [.healthy, .warning, .healthy]
        XCTAssertEqual(levels.aggregated(), .warning)
    }

    func testEmptySequenceAggregatesToLoading() {
        let levels: [HealthLevel] = []
        XCTAssertEqual(levels.aggregated(), .loading)
    }
}
