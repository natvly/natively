#!/usr/bin/env python3
"""Run every generated RunnerTest with its app fixture and runtime ownership.

Native-only tests share one launch; application tests each get a fresh launch.
Selections partition the full source inventory, so no test is silently omitted.
The public CLI owns Dart compilation and link configuration; xcodebuild owns
native compilation and XCTest execution. Result bundles are kept on failure.
"""

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

# These tests operate on the live Dart app, rather than an isolated native host.
# Each may change routes, dispatchers, editors or retirement state irreversibly.
FIXTURES = {
    "main.dart": [
        "testSceneHasOneVisibleNativelyRootAndOneRuntimeOwner",
        "testCounterUIKitRoundTripRetainsObjects",
        "testNavigationSheetSynchronousDartPreparation",
    ],
    "navigation_policy_main.dart": [
        "testPublicRouterPolicyApplicationRuntime",
        "testBrowsingActivityGuardedNestedSheetUsesNativePresenter",
        "testBrowsingActivityReplacesCommittedSheetWithPage",
        "testBrowsingActivityWaitsForActiveSheetDismissal",
    ],
    "navigation_router_main.dart": [
        "testPublicRouterPresentationApplicationRuntime",
        "testPublicRouterProductPopRetainsStoreActions",
        "testWarmBrowsingActivityRetainsPresenterThroughQueryAndNativeBack",
        "testWarmBrowsingActivityRetainsNativeEditorComposition",
    ],
    "navigation_retirement_main.dart": [
        "testMountedSiblingRetirementKeepsNativeEditorAndOwner",
        "testMountedFocusedRetiredEditorReleasesNativeOwnership",
        "testMountedRetirementInitialRouteAcceptsNativeHit",
        "testMountedRetiredEditorCanDeliverLateNativeInputAfterA2Mounts",
        "testMountedProgrammaticPageRetirementDisposesEachRouteOnce",
        "testMountedPublicationRecoversOneWithheldPublishedEvent",
        "testMountedRetirementRecreatesAWhileOldOwnerIsHeld",
    ],
    "navigation_nested_retirement_main.dart": [
        "testMountedNestedParentRetiresChildNativeOwnerFirst",
    ],
    "navigation_sheet_retirement_sibling_main.dart": [
        "testMountedRetiredSheetTerminalAfterA2Mounts",
    ],
    "navigation_modal_main.dart": ["testNativeOverlayApplicationRuntime"],
    "navigation_sheet_main.dart": [
        "testSheetContentTracksNativeDetentResize",
        "testSheetSequenceDetentThenOverlay",
        "testSheetSequenceOverlayThenDetent",
    ],
    "navigation_suffix_acceptance_main.dart": ["testSuffixRemovalApplicationRuntime"],
    "navigation_public_main.dart": ["testPublicNavigationApplicationRuntime"],
    "navigation_interactive_acceptance_main.dart": [
        "testPublicNativeSwipeCommitAndCancellation",
    ],
}


def selection_outcome(name, entry, expected, exit_code, data, summary_error=None):
    """Keep XCTest failures, inventory failures and unavailable results distinct."""
    outcome = {
        "selection": name, "entrypoint": entry, "exit": exit_code,
        "expected": expected, "actual": data.get("totalTestCount"),
        "passed": data.get("passedTests"), "failed": data.get("failedTests"),
        "skipped": data.get("skippedTests"),
        "failures": data.get("testFailures", []),
    }
    if summary_error:
        outcome.update(status="BLOCKED", reason=f"Cannot read XCTest results: {summary_error}")
    elif exit_code or data.get("failedTests", 0) or data.get("result") not in ("Passed", "Skipped"):
        outcome.update(status="FAIL", reason="XCTest execution failed")
    elif data.get("totalTestCount") != expected:
        outcome.update(status="FAIL", reason="Selected test inventory does not match")
    else:
        # Existing opt-in skips remain accepted, but are never reported as passes.
        outcome["status"] = "SKIP" if data.get("skippedTests") == expected else "PASS"
    return outcome


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", default=os.environ.get("NATIVELY_ACCEPTANCE_APP"))
    parser.add_argument("--simulator", default=os.environ.get("NATIVELY_IOS_SIMULATOR"))
    parser.add_argument("--results", default=os.environ.get("NATIVELY_IOS_RESULTS"))
    parser.add_argument("--only", action="append", help="Rerun a named test or native group")
    parser.add_argument("--list", action="store_true", help="Validate and print fixture selection")
    args = parser.parse_args()
    if not args.app or (not args.list and not args.simulator):
        parser.error("--app and --simulator (or their environment variables) are required")

    repo = Path(__file__).resolve().parent.parent
    app = Path(args.app).resolve()
    source = app / "ios/RunnerTests/RunnerTests.swift"
    inventory = re.findall(r"^\s*func (test\w+)\(", source.read_text(), re.MULTILINE)
    mapped = [test for tests in FIXTURES.values() for test in tests]
    if len(set(mapped)) != len(mapped) or not set(mapped) <= set(inventory):
        parser.error("Fixture map contains duplicate or missing RunnerTests")
    native = sorted(set(inventory) - set(mapped))
    groups = [("main.dart", "native", native)]
    groups += [(entry, test, [test]) for entry, tests in FIXTURES.items() for test in tests]
    if args.only:
        unknown = set(args.only) - {name for _, name, _ in groups}
        if unknown:
            parser.error(f"Unknown selections: {sorted(unknown)}")
        groups = [group for group in groups if group[1] in args.only]
    for entry, name, tests in groups:
        print(f"{name}: lib/{entry} ({len(tests)} tests)", flush=True)
    if args.list:
        return 0

    results = Path(args.results or app / "build/ios-acceptance").resolve()
    results.mkdir(parents=True, exist_ok=True)
    # URI tests deliver NSUserActivity directly; no live domain association is
    # claimed. Supply the existing fixture's app-owned allowlist through the CLI.
    shutil.copyfile(repo / "examples/counter/natively_links.json", app / "natively_links.json")
    common = [
        "-workspace", str(app / "ios/Runner.xcworkspace"),
        "-scheme", "Runner",
        "-destination", f"platform=iOS Simulator,id={args.simulator}",
        "-parallel-testing-enabled", "NO",
    ]
    built = None
    outcomes = []

    def run(command, name):
        print(f"Running {name}", flush=True)
        log = results / f"{name}.log"
        with log.open("w") as output:
            status = subprocess.run(
                command, cwd=app, stdout=output, stderr=subprocess.STDOUT
            ).returncode
        if status:
            print("\n".join(log.read_text(errors="replace").splitlines()[-35:]), flush=True)
        return status

    for entry, name, tests in groups:
        # Recovery instrumentation is already owned by the retirement fixture.
        define = (
            ["--dart-define=NATIVELY_GATE_E_RECOVERY=true"]
            if entry == "navigation_retirement_main.dart" else []
        )
        if built != entry:
            status = run([str(repo / "bin/natively"), "build", "ios", "--debug", "--simulator",
                          "-t", f"lib/{entry}", *define], f"build-{entry}")
            if not status:
                status = run(["xcodebuild", "build-for-testing", *common], f"build-tests-{entry}")
            if status:
                outcomes.append({"selection": name, "status": "FAIL", "phase": "build",
                                 "exit": status, "reason": "Fixture build failed"})
                break
            built = entry
        bundle = results / f"{name}.xcresult"
        selection = [f"-only-testing:RunnerTests/RunnerTests/{test}" for test in tests]
        status = run(["xcodebuild", "test-without-building", *common, *selection,
                      "-resultBundlePath", str(bundle)], name)
        summary = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "summary",
                                  "--path", str(bundle)], capture_output=True, text=True)
        summary_error = None
        data = {}
        try:
            if summary.returncode:
                summary_error = summary.stderr.strip() or f"xcresulttool exited {summary.returncode}"
            else:
                data = json.loads(summary.stdout)
                if not isinstance(data, dict):
                    raise ValueError("XCTest summary is not a JSON object")
        except ValueError as error:
            data = {}
            summary_error = str(error)
        (results / f"{name}.json").write_text(json.dumps(data, indent=2) + "\n")
        # A successful command that selected zero tests is not acceptance.
        outcomes.append(selection_outcome(name, entry, len(tests), status, data, summary_error))
        print(outcomes[-1], flush=True)
        for failure in data.get("testFailures", []):
            print(f"FAIL {failure.get('testIdentifierString')}: {failure.get('failureText')}",
                  flush=True)
    (results / "outcomes.json").write_text(json.dumps(outcomes, indent=2) + "\n")
    complete = len(outcomes) == len(groups)
    successful = all(item["status"] in ("PASS", "SKIP") for item in outcomes)
    print("\nFinal acceptance outcomes:", flush=True)
    for item in outcomes:
        print(f"{item['status']}: {item['selection']} "
              f"(pass={item.get('passed')}, fail={item.get('failed')}, "
              f"skip={item.get('skipped')}) {item.get('reason', '')}", flush=True)
    print(f"Acceptance {'PASS' if complete and successful else 'FAIL'}; results: {results}",
          flush=True)
    return 0 if complete and successful else 1


if __name__ == "__main__":
    sys.exit(main())
