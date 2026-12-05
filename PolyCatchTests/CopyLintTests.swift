import XCTest
import PolyCatchCore

final class CopyLintTests: XCTestCase {
    func testAllCopyFollowsHouseRules() {
        for line in Copy.all {
            XCTAssertEqual(CopyLint.problems(in: line), [], line)
        }
    }

    func testLintCatchesBadCopy() {
        XCTAssertFalse(CopyLint.problems(in: "A robust fish").isEmpty)
        XCTAssertFalse(CopyLint.problems(in: "Fish \u{2014} big").isEmpty)
        XCTAssertFalse(CopyLint.problems(in: "Nice fish \u{1F41F}").isEmpty)
        XCTAssertTrue(CopyLint.problems(in: "You're gonna love this one").isEmpty)
    }
}
