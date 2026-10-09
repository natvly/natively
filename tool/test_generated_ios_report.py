#!/usr/bin/env python3
"""Focused regression checks for the generated XCTest report owner."""

from test_generated_ios import selection_outcome


def main():
    passed = {"result": "Passed", "totalTestCount": 1, "passedTests": 1,
              "failedTests": 0, "skippedTests": 0}
    skipped = {"result": "Skipped", "totalTestCount": 1, "passedTests": 0,
               "failedTests": 0, "skippedTests": 1}
    # Recorded shape of the failed GitHub native selection; counts matched.
    failed = {"result": "Failed", "totalTestCount": 54, "passedTests": 47,
              "failedTests": 1, "skippedTests": 6,
              "testFailures": [{"failureText": "XCTAssertGreaterThan: 0 > 0"}]}
    cases = [
        ("passed selection", 1, 0, passed, None, "PASS"),
        ("existing opt-in skip", 1, 0, skipped, None, "SKIP"),
        ("GitHub native failure", 54, 65, failed, None, "FAIL"),
        ("failure with zero subprocess exit", 54, 0, failed, None, "FAIL"),
        ("inventory mismatch", 2, 0, passed, None, "FAIL"),
        ("subprocess failure", 1, 65, passed, None, "FAIL"),
        ("unavailable result parser", 1, 0, {}, "xcresulttool failed", "BLOCKED"),
    ]
    for name, expected, exit_code, data, error, status in cases:
        result = selection_outcome(name, "main.dart", expected, exit_code, data, error)
        assert result["status"] == status, result
        assert result["failures"] == data.get("testFailures", []), result
        print(f"PASS: {name}")


if __name__ == "__main__":
    main()
