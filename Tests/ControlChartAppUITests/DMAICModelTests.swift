import XCTest
@testable import ControlChartAppUI

final class DMAICModelTests: XCTestCase {

    func test_defaultDMAIC_isNotComplete() {
        let dmaic = DMAICContent()
        XCTAssertFalse(dmaic.isComplete)
    }

    func test_completeDMAIC() {
        var dmaic = DMAICContent()
        dmaic.define.fields = ["problem": "a", "goal": "b", "scope": "c"]
        dmaic.measure.fields = ["baseline": "d", "data_collection": "e"]
        dmaic.analyze.fields = ["root_cause": "f", "tools_used": "g"]
        dmaic.improve.fields = ["solutions": "h", "implementation_plan": "i"]
        dmaic.control.fields = ["monitoring_plan": "j", "response_plan": "k"]
        XCTAssertTrue(dmaic.isComplete)
    }

    func test_jsonRoundTrip() {
        var dmaic = DMAICContent()
        dmaic.define.fields["problem"] = "Motor keeps failing"
        dmaic.define.fields["goal"] = "Reduce failures by 50%"

        let json = dmaic.toJSONString()
        let restored = DMAICContent.fromJSONString(json)

        XCTAssertEqual(restored.define.fields["problem"], "Motor keeps failing")
        XCTAssertEqual(restored.define.fields["goal"], "Reduce failures by 50%")
    }

    func test_jsonRoundTrip_fromEmpty() {
        let restored = DMAICContent.fromJSONString("{}")
        XCTAssertFalse(restored.isComplete)
    }
}
