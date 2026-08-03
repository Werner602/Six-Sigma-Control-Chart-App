import XCTest
@testable import ControlChartAppUI

final class InvestigationModelTests: XCTestCase {

    func test_fiveWhyLeg_defaultsAreEmpty() {
        let leg = FiveWhyLeg()
        XCTAssertTrue(leg.problem.isEmpty)
        XCTAssertEqual(leg.whys.count, 5)
        XCTAssertTrue(leg.whys.allSatisfy { $0.isEmpty })
        XCTAssertTrue(leg.rootCause.isEmpty)
        XCTAssertFalse(leg.isComplete)
    }

    func test_fiveWhyLeg_completeWhenAllFilled() {
        var leg = FiveWhyLeg()
        leg.problem = "Temperature spike"
        leg.whys = ["A", "B", "C", "D", "E"]
        leg.rootCause = "Coolant pump failed"
        XCTAssertTrue(leg.isComplete)
    }

    func test_fiveWhyLeg_incompleteWhenWhysMissing() {
        var leg = FiveWhyLeg()
        leg.problem = "Spike"
        leg.whys = ["A", "B", "", "D", "E"]
        leg.rootCause = "Pump failed"
        XCTAssertFalse(leg.isComplete)
    }

    func test_threeLeggedFiveWhy_defaultsAreEmpty() {
        let inv = ThreeLeggedFiveWhy()
        XCTAssertFalse(inv.isComplete)
        XCTAssertTrue(inv.correctiveActions.isEmpty)
    }

    func test_threeLeggedFiveWhy_completeWhenAllLegsDone() {
        let fullLeg = { () -> FiveWhyLeg in
            var leg = FiveWhyLeg()
            leg.problem = "X"
            leg.whys = ["A", "B", "C", "D", "E"]
            leg.rootCause = "Y"
            return leg
        }

        let inv = ThreeLeggedFiveWhy(
            failure: fullLeg(),
            detection: fullLeg(),
            systemic: fullLeg(),
            correctiveActions: [CorrectiveAction(text: "Replace pump"), CorrectiveAction(text: "Add inspection")]
        )
        XCTAssertTrue(inv.isComplete)
    }

    func test_jsonRoundTrip() {
        let fullLeg = { () -> FiveWhyLeg in
            var leg = FiveWhyLeg()
            leg.problem = "Motor failed"
            leg.whys = ["Overheated", "No cooling", "Pump off", "Power lost", "Trip set wrong"]
            leg.rootCause = "Incorrect trip setting"
            return leg
        }

        let original = ThreeLeggedFiveWhy(
            failure: fullLeg(),
            detection: fullLeg(),
            systemic: fullLeg(),
            correctiveActions: [CorrectiveAction(text: "Action 1", owner: "Werner", email: "w@example.com", dueDate: Date(timeIntervalSince1970: 1_750_000_000 + 86_400))]
        )

        let json = original.toJSONString()
        let restored = ThreeLeggedFiveWhy.fromJSONString(json)

        XCTAssertEqual(original, restored)
    }

    func test_legacyStringActions_areMigrated() {
        // Older app versions stored actions as plain strings.
        let legacyJSON = """
        {
          "failure": {"problem": "", "whys": ["", "", "", "", ""], "rootCause": ""},
          "detection": {"problem": "", "whys": ["", "", "", "", ""], "rootCause": ""},
          "systemic": {"problem": "", "whys": ["", "", "", "", ""], "rootCause": ""},
          "correctiveActions": ["Replace pump", "Add inspection"]
        }
        """

        let inv = ThreeLeggedFiveWhy.fromJSONString(legacyJSON)
        XCTAssertEqual(inv.correctiveActions.count, 2)
        XCTAssertEqual(inv.correctiveActions[0].text, "Replace pump")
        XCTAssertEqual(inv.correctiveActions[0].owner, "")
        XCTAssertEqual(inv.correctiveActions[0].email, "")
        XCTAssertNil(inv.correctiveActions[0].dueDate)
    }

    func test_actionEmailValidation() {
        XCTAssertTrue(CorrectiveAction(text: "x", owner: "", email: "werner@example.com").hasValidEmail)
        XCTAssertFalse(CorrectiveAction(text: "x", owner: "", email: "not-an-email").hasValidEmail)
        XCTAssertFalse(CorrectiveAction(text: "x", owner: "", email: "").hasValidEmail)
    }

    func test_jsonRoundTrip_fromEmptyJSON() {
        let restored = ThreeLeggedFiveWhy.fromJSONString("{}")
        XCTAssertFalse(restored.isComplete)
        XCTAssertTrue(restored.failure.problem.isEmpty)
    }

    func test_jsonRoundTrip_fromMalformedJSON() {
        let restored = ThreeLeggedFiveWhy.fromJSONString("not json")
        XCTAssertFalse(restored.isComplete)
    }
}
