import XCTest
@testable import NativelyIos

final class NativeThemeTests: XCTestCase {
    func testAccentOnlyAndInvalidDeclarations() throws {
        let palette = try XCTUnwrap(NativelyThemePalette.decode("[1,1,4279665482,null]"))
        XCTAssertEqual(palette.brightness, 1)
        XCTAssertEqual(palette.accent, 0xff16834a)
        XCTAssertNil(palette.roles)
        for encoded in ["[]", "[2,1,null,null]", "[true,1,null,null]",
                        "[1,2,null,null]", "[1,1,-1,null]",
                        "[1,1,4294967296,null]", "[1,1,1.5,null]",
                        "[1,1,null,{}]", "[1,1,null,null,0,0]"] {
            XCTAssertNil(NativelyThemePalette.decode(encoded), encoded)
        }
    }
}

#if canImport(UIKit)
import UIKit

final class NativeSelectedIconTests: XCTestCase {
    @MainActor
    func testStandalonePersistentSearchMetadataComposesAndRejectsWrongVersions() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Requires iOS 26 UIKit Search") }
        let items = #"[1,true,false,[["Home","house",null,true],["Search","magnifyingglass",null,true]],"#
        let declaration = items + #"{"version":18,"iosAutomaticallyActivatesSearch":false,"iosMinimizeBehavior":"onScrollDown","iosPrimaryScroll":7,"iosBottomAccessoryRoot":9,"iosBadgeAppearance":{"foregroundColor":1}}]"#
        let settings = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(declaration))
        XCTAssertEqual(natively_ios_standalone_persistent_search_version(), 1)
        XCTAssertTrue(settings.persistentSearch)
        XCTAssertEqual(settings.primaryScroll, 7)
        XCTAssertEqual(settings.accessoryRoot, 9)
        XCTAssertEqual(settings.badgeAppearance?.foregroundColor, 1)
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(declaration, osMajorVersion: 25))

        let ordinary = items + #"{"version":3,"iosMinimizeBehavior":"onScrollDown"}]"#
        XCTAssertEqual(NativelyNavigationBarView.Configuration.decode(ordinary)?.persistentSearch, false)
        for invalid in [
            #"{"version":7,"iosAutomaticallyActivatesSearch":false}]"#,
            #"{"version":18,"iosAutomaticallyActivatesSearch":true}]"#,
            #"{"version":18,"iosAutomaticallyActivatesSearch":0}]"#,
            #"{"version":18,"iosAutomaticallyActivatesSearch":null}]"#,
            #"{"version":18,"iosMinimizeBehavior":"onScrollDown"}]"#,
        ] {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(items + invalid), invalid)
        }
    }


    @MainActor
    func testBarPaintMetadataComposesWithTheLegacyAccessoryAndBadge() throws {
        let standalone = #"[0,true,false,[["Home","house",null,true],["Saved","bookmark",null,true]],"#
        let paired = #"[0,[[1,"Home","house",null],[2,"Saved","bookmark",null]],"#
        let standard = #""standard":{"backgroundColor":4294901760}"#
        let valid = #"{"version":17,"iosBottomAccessoryRoot":9,"iosBadgeAppearance":{"foregroundColor":1},"iosBarAppearance":{"# +
            standard + "}}]"
        let bar = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(standalone + valid, osMajorVersion: 18))
        let shell = try XCTUnwrap(NativelyTabShellView.Configuration.decode(paired + valid, osMajorVersion: 18))
        XCTAssertEqual(bar.barAppearance?.standard?.backgroundColor, 0xffff0000)
        XCTAssertEqual(shell.barAppearance, bar.barAppearance)
        XCTAssertEqual(bar.badgeAppearance?.foregroundColor, 1)
        XCTAssertEqual(shell.badgeAppearance?.foregroundColor, 1)
        XCTAssertTrue(bar.overlapsLegacyAccessory)
        XCTAssertTrue(shell.overlapsLegacyAccessory)
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + valid, osMajorVersion: 17))
        XCTAssertNil(NativelyTabShellView.Configuration.decode(paired + valid, osMajorVersion: 26))

        let edge = #"{"version":17,"iosBarAppearance":{"scrollEdge":{"separatorColor":255}}}]"#
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + edge, osMajorVersion: 18))
        XCTAssertEqual(NativelyTabShellView.Configuration.decode(paired + edge, osMajorVersion: 18)?
            .barAppearance?.scrollEdge?.separatorColor, 255)

        for invalid in [
            #"{"version":17,"iosBarAppearance":{}}]"#,
            #"{"version":17,"iosBarAppearance":{"standard":{}}}]"#,
            #"{"version":17,"iosBarAppearance":{"standard":{"backgroundColor":true}}}]"#,
            #"{"version":17,"iosBarAppearance":{"standard":{"separatorColor":1.5}}}]"#,
            #"{"version":17,"iosBarAppearance":{"standard":{"separatorColor":4294967296}}}]"#,
            #"{"version":17,"iosBarAppearance":{"standard":{"separatorColor":null}}}]"#,
            #"{"version":17,"iosBarAppearance":{"standard":{"foregroundColor":123}}}]"#,
            #"{"version":15,"iosBarAppearance":{"standard":{"backgroundColor":1}}}]"#,
            #"{"version":17,"badges":[null,null]}]"#,
        ] {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + invalid, osMajorVersion: 18))
            XCTAssertNil(NativelyTabShellView.Configuration.decode(paired + invalid, osMajorVersion: 18))
        }
    }

    @MainActor
    func testBarPaintKeepsPartialDefaultsAndRestoresAnExactNilEdge() throws {
        let bar = UITabBar()
        let stock = UITabBarAppearance()
        stock.backgroundColor = .yellow
        stock.shadowColor = .gray
        bar.standardAppearance = stock
        bar.scrollEdgeAppearance = nil

        let styling = NativelyTabBarStyling()
        let blue = NativelyTabBarAppearance.Paint(backgroundColor: 0xff0000ff, separatorColor: nil)
        let redLine = NativelyTabBarAppearance.Paint(backgroundColor: nil, separatorColor: 0xffff0000)
        styling.apply(.init(standard: blue, scrollEdge: redLine), to: bar)

        XCTAssertEqual(bar.standardAppearance.backgroundColor, UIColor.blue)
        XCTAssertEqual(bar.standardAppearance.shadowColor, UIColor.gray)
        XCTAssertEqual(bar.scrollEdgeAppearance?.backgroundColor?.cgColor.alpha ?? 0, 0)
        XCTAssertEqual(bar.scrollEdgeAppearance?.shadowColor, UIColor.red)
        XCTAssertNil(bar.scrollEdgeAppearance?.backgroundEffect)

        styling.apply(.init(standard: nil, scrollEdge: redLine), to: bar)
        XCTAssertEqual(bar.standardAppearance.backgroundColor, UIColor.yellow)
        let newBar = UITabBar()
        styling.apply(.init(standard: blue, scrollEdge: nil), to: newBar)
        XCTAssertNil(bar.scrollEdgeAppearance)
        XCTAssertEqual(bar.standardAppearance.shadowColor, UIColor.gray)
        XCTAssertEqual(newBar.standardAppearance.backgroundColor, UIColor.blue)
        styling.apply(nil, to: newBar)
        XCTAssertNotEqual(newBar.standardAppearance.backgroundColor, UIColor.blue)
    }

    func testBadgeMetadataPreservesExistingPolicyValidation() throws {
        let standalone = #"[0,true,false,[["Home","house",null,true],["Saved","bookmark",null,true]],"#
        let paired = #"[0,[[11,"Home","house",null],[12,"Saved","bookmark",null]],"#
        let valid = #"{"version":15,"iosBottomAccessoryRoot":23,"iosBadgeAppearance":{"backgroundColor":4278190335}}]"#
        let bar = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(standalone + valid, osMajorVersion: 18))
        let shell = try XCTUnwrap(NativelyTabShellView.Configuration.decode(paired + valid, osMajorVersion: 18))
        XCTAssertTrue(bar.overlapsLegacyAccessory)
        XCTAssertTrue(shell.overlapsLegacyAccessory)
        XCTAssertEqual(bar.accessoryRoot, 23)
        XCTAssertEqual(shell.accessoryRoot, 23)
        XCTAssertEqual(bar.badgeAppearance?.backgroundColor, 0xff0000ff)
        XCTAssertEqual(shell.badgeAppearance?.backgroundColor, 0xff0000ff)
        for body in [
            #"{"version":15,"badges":["8",null]}]"#,
            #"{"version":15,"iosBadgeAppearance":{}}]"#,
            #"{"version":15,"iosBadgeAppearance":{"foregroundColor":false}}]"#,
            #"{"version":15,"iosBadgeAppearance":{"foregroundColor":null}}]"#,
            #"{"version":15,"iosBadgeAppearance":{"foregroundColor":1.5}}]"#,
            #"{"version":15,"iosBadgeAppearance":{"foregroundColor":4294967296}}]"#,
            #"{"version":15,"iosBadgeAppearance":{"foregroundColor":-1}}]"#,
            #"{"version":15,"iosBadgeAppearance":{"invalid":1}}]"#,
            #"{"version":13,"iosBadgeAppearance":{"foregroundColor":0}}]"#,
            #"{"version":15,"iosBottomAccessoryRoot":0,"iosBadgeAppearance":{"foregroundColor":0}}]"#,
        ] {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + body, osMajorVersion: 18))
            XCTAssertNil(NativelyTabShellView.Configuration.decode(paired + body, osMajorVersion: 18))
        }
    }

    @MainActor
    func testBadgeDoesNotChangeTheCustomizationRuntimeOrIdiom() throws {
        let standalone = #"[0,true,false,[["Home","house",null,true],["Saved","bookmark",null,true]],"#
        let paired = #"[0,[[11,"Home","house",null],[12,"Saved","bookmark",null]],"#
        let options = """
            {"version":15,"iosMode":"tabSidebar",
             "iosCustomization":{"id":"test.badge.sidebar","destinations":[
                ["home","fixed",false,false],["saved","optional",true,false]]},
             "iosBadgeAppearance":{"foregroundColor":4294967295}}]
            """

        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + options, osMajorVersion: 26))
        XCTAssertNil(NativelyTabShellView.Configuration.decode(paired + options, osMajorVersion: 26))

        if #available(iOS 27.0, *), UIDevice.current.userInterfaceIdiom == .pad {
            let bar = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(standalone + options))
            let shell = try XCTUnwrap(NativelyTabShellView.Configuration.decode(paired + options))
            XCTAssertEqual(bar.customization?.id, "test.badge.sidebar")
            XCTAssertEqual(shell.customization?.id, "test.badge.sidebar")
            XCTAssertEqual(bar.badgeAppearance?.foregroundColor, 0xffffffff)
            XCTAssertEqual(shell.badgeAppearance?.foregroundColor, 0xffffffff)
        } else {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + options))
            XCTAssertNil(NativelyTabShellView.Configuration.decode(paired + options))
        }
    }

    @MainActor
    func testExtendedCustomizationValidatesItsEnvelopeAndGroup() throws {
        let standalone = #"[0,true,false,[["Home","house",null,true],["Vault","lock",null,true]],"#
        let paired = #"[0,[[11,"Home","house",null],[12,"Library","books.vertical",null]],"#
        let placementOptions = """
            {"version":16,"iosMode":"tabSidebar","iosCustomization":{"id":"test.placements",
            "destinations":[["home","fixed",false,false],["vault","sidebarOnly",false,false]]}}]
            """
        let groupOptions = """
            {"version":16,"iosMode":"tabSidebar","iosSidebarGroup":{"destinationIndex":1,
              "sections":[["/library","Library","books.vertical"],["/library/stack","Stack","book"]],
              "selectedSection":1},"iosCustomization":{"id":"test.sections",
              "destinations":[["home","fixed",false,false],["library","automatic",false,false]],
              "sectionVisibility":[[false,false],[true,true]]},
              "iosBadgeAppearance":{"foregroundColor":4294967295}}]
            """
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + placementOptions, osMajorVersion: 26))
        XCTAssertNil(NativelyTabShellView.Configuration.decode(paired + groupOptions, osMajorVersion: 26))
        guard #available(iOS 27.0, *), UIDevice.current.userInterfaceIdiom == .pad else {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(standalone + placementOptions))
            XCTAssertNil(NativelyTabShellView.Configuration.decode(paired + groupOptions))
            return
        }

        let bar = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(standalone + placementOptions))
        XCTAssertEqual(bar.customization?.entries.last?.placement, .sidebarOnly)
        let shell = try XCTUnwrap(NativelyTabShellView.Configuration.decode(paired + groupOptions))
        XCTAssertEqual(shell.sidebarGroup?.selectedSection, 1)
        XCTAssertEqual(shell.customization?.sectionVisibility?.last?.hiddenByDefault, true)
        XCTAssertEqual(shell.badgeAppearance?.foregroundColor, 0xffffffff)

        for (valid, invalid) in [
            ("[false,false],[true,true]", "[true,false],[true,true]"),
            ("[false,false],[true,true]", "[false,false],[false,true]"),
            ("[false,false],[true,true]", "[false,false],[false,false]"),
            ("[false,false],[true,true]", "[false,false],[1,true]"),
            ("[false,false],[true,true]", "[false,false]"),
            ("\"version\":16", "\"version\":15"),
        ] {
            XCTAssertNil(NativelyTabShellView.Configuration.decode(
                paired + groupOptions.replacingOccurrences(of: valid, with: invalid)
            ))
        }
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(
            standalone + placementOptions.replacingOccurrences(of: #""sidebarOnly",false,false"#, with: #""pinned",true,false"#)
        ))
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(
            standalone + placementOptions.replacingOccurrences(of: "\"version\":16", with: "\"version\":14")
        ))
    }

    @MainActor
    func testStandaloneBadgeUpdatesRestoreEachRetainedDefault() throws {
        let bar = NativelyNavigationBarView()
        let prefix = #"[0,true,false,[["Feed","house",null,true],["Saved","bookmark",null,true]],"#
        let baseline = prefix + #"{"version":1,"badges":["8",""]}]"#
        bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(baseline)))
        let item = try XCTUnwrap(bar.items?.first)
        item.badgeColor = .purple
        item.setBadgeTextAttributes([.foregroundColor: UIColor.orange], for: .normal)

        let background = prefix + #"{"version":15,"badges":["8",""],"iosBadgeAppearance":{"backgroundColor":4278190335}}]"#
        bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(background)))
        XCTAssertEqual(item.badgeColor, NativelyTextStyleResolver.resolveColor(0xff0000ff))
        XCTAssertEqual(item.badgeTextAttributes(for: .normal)?[.foregroundColor] as? UIColor, .orange)

        let foreground = prefix + #"{"version":15,"badges":["8",""],"iosBadgeAppearance":{"foregroundColor":4294967040}}]"#
        bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(foreground)))
        XCTAssertEqual(item.badgeColor, .purple)
        XCTAssertEqual(item.badgeTextAttributes(for: .normal)?[.foregroundColor] as? UIColor,
                       NativelyTextStyleResolver.resolveColor(0xffffff00))
        XCTAssertEqual(item.badgeValue, "8")
        XCTAssertEqual(bar.items?.last?.badgeValue, "")

        bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(baseline)))
        XCTAssertTrue(bar.items?.first === item)
        XCTAssertTrue(bar.selectedItem === item)
        XCTAssertEqual(item.badgeColor, .purple)
        XCTAssertEqual(item.badgeTextAttributes(for: .normal)?[.foregroundColor] as? UIColor, .orange)
    }

    @MainActor
    func testStandaloneControllerBadgeStylesThePresentedOrdinaryItems() throws {
        guard #available(iOS 27.0, *), UIDevice.current.userInterfaceIdiom == .phone
        else { throw XCTSkip("Requires an iOS 27 iPhone") }

        let route = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
        window.rootViewController = route
        window.isHidden = false
        defer { window.isHidden = true }

        let bar = NativelyNavigationBarView()
        bar.publicationAllowsAttachment = { true }
        route.view.addSubview(bar)

        let destinations = #"[1,true,false,[["Updates","bell",null,true],["Chats","bubble",null,true]],"#
        let baseline = destinations + #"{"version":3,"badges":["2",null],"iosMinimizeBehavior":"onScrollDown"}]"#
        bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(baseline)))
        bar.updateController(scroll: nil, hasSearch: false, accessory: UIView())
        bar.updateSearchContainment()

        let controller = try XCTUnwrap(route.children.first as? UITabBarController)
        let item = try XCTUnwrap(controller.tabBar.items?.first)
        let independent = try XCTUnwrap(bar.items?.first)
        XCTAssertTrue(item === controller.tabs.first?.viewController?.tabBarItem)
        XCTAssertFalse(item === independent)
        XCTAssertEqual(controller.tabBarMinimizeBehavior, .onScrollDown)
        XCTAssertNotNil(controller.bottomAccessory)
        let originalBackground = item.badgeColor
        let originalText = item.badgeTextAttributes(for: .normal) as NSDictionary?

        let both = destinations + #"{"version":15,"badges":["2",null],"iosMinimizeBehavior":"onScrollDown","iosBadgeAppearance":{"backgroundColor":4278255360,"foregroundColor":4278190080}}]"#
        let paint = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(both))
        bar.configure(paint)
        XCTAssertEqual(item.badgeColor, NativelyTextStyleResolver.resolveColor(0xff00ff00))
        XCTAssertEqual(item.badgeTextAttributes(for: .normal)?[.foregroundColor] as? UIColor,
                       NativelyTextStyleResolver.resolveColor(0xff000000))
        XCTAssertNil(independent.badgeColor)
        XCTAssertEqual(item.badgeValue, "2")
        XCTAssertEqual(controller.selectedIndex, 1)

        bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(baseline)))
        XCTAssertTrue(controller.tabBar.items?.first === item)
        XCTAssertEqual(item.badgeColor, originalBackground)
        XCTAssertEqual(item.badgeTextAttributes(for: .normal) as NSDictionary?, originalText)

        bar.configure(paint)
        bar.detachSearch()
        XCTAssertEqual(item.badgeColor, originalBackground)
        XCTAssertEqual(item.badgeTextAttributes(for: .normal) as NSDictionary?, originalText)
        XCTAssertEqual(independent.badgeColor, NativelyTextStyleResolver.resolveColor(0xff00ff00))
    }

    @MainActor
    func testStandaloneErrorPalettePreservesUIKitBadge() throws {
        let bar = NativelyNavigationBarView()
        let model = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(
            #"[0,true,false,[["Feed","house",null,true],["Saved","bookmark",null,true]],{"version":1,"badges":["8",null]}]"#
        ))
        bar.configure(model)
        let item = try XCTUnwrap(bar.items?.first)
        let color = item.badgeColor
        let text = item.badgeTextAttributes(for: .normal) as NSDictionary?
        let palette = NativelyThemePalette(
            brightness: 1, accent: 0xff0068ff,
            roles: ["error": 0xff006ddb, "onError": 0xffffdb38],
            surface: nil
        )
        bar.applyTheme(palette)
        XCTAssertTrue(bar.items?.first === item)
        XCTAssertEqual(item.badgeValue, "8")
        XCTAssertEqual(item.badgeColor, color)
        XCTAssertEqual(item.badgeTextAttributes(for: .normal) as NSDictionary?, text)
        XCTAssertTrue(bar.selectedItem === item)
    }

    @MainActor
    func testIPadCustomizationPacketRequiresStableOrdinaryIDsAndLanding() throws {
        guard #available(iOS 27.0, *), UIDevice.current.userInterfaceIdiom == .pad
        else { throw XCTSkip("Requires iPadOS 27") }
        let rows = #"[["Feed","house",null,true],["Saved","bookmark",null,true]]"#
        let options = #"""
        {"version":14,"iosMode":"tabSidebar","iosCustomization":{
         "id":"navigation.test.v1","destinations":[["feed","fixed",false,false],["saved","optional",true,true]]}}
        """#
        let value = "[0,true,false,\(rows),\(options)]"
        let customization = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(value)?.customization)
        XCTAssertEqual(customization.entries.map(\.id), ["feed", "saved"])
        XCTAssertTrue(customization.entries[1].hiddenByDefault)
        for (old, replacement) in [
            ("tabSidebar", "tabBar"), ("\"saved\"", "\"feed\""), ("\"fixed\"", "\"movable\""),
            ("\"optional\",true,true", "\"optional\",false,true"), ("14", "13"),
        ] {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(
                value.replacingOccurrences(of: old, with: replacement)
            ))
        }
    }

    @MainActor
    func testHostedPrimaryScrollRequiresVersionElevenAndItsObservation() throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("Requires standalone iOS 27 metadata") }
        let prefix = #"[0,true,false,[["Home","house",null,true],["Calls","phone",null,true]],"#
        let valid = #"{"version":11,"iosMinimizeBehavior":"onScrollDown","iosPrimaryScroll":12,"iosHostedPrimaryScroll":true}]"#
        let decoded = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(prefix + valid))
        XCTAssertTrue(decoded.hostsPrimaryScroll)
        XCTAssertEqual(decoded.primaryScroll, 12)
        for invalid in [valid.replacingOccurrences(of: "11", with: "10"),
                        valid.replacingOccurrences(of: #""iosPrimaryScroll":12,"#, with: ""),
                        valid.replacingOccurrences(of: "onScrollDown", with: "onScrollUp"),
                        valid.replacingOccurrences(of: "true", with: "false"),
                        valid.replacingOccurrences(of: "true", with: "1")] {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(prefix + invalid), invalid)
        }
    }

    @MainActor
    func testHostedScrollRestoresCanonicalSlotAndReportsCurrentAttachment() async throws {
        guard #available(iOS 27.0, *), UIDevice.current.userInterfaceIdiom == .phone else {
            throw XCTSkip("Requires compact iOS 27 UIKit containment")
        }
        continueAfterFailure = false
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let route = UIViewController()
        window.rootViewController = route
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let root = UIView(frame: route.view.bounds)
        route.view.addSubview(root)
        let bar = NativelyNavigationBarView(frame: .zero)
        root.addSubview(bar)
        bar.publicationAllowsAttachment = { true }
        var published: Set<UInt64> = [11]
        bar.hostedScrollAllowsAttachment = { published.contains($0) }
        var reports: [UInt64] = []
        var registered = true
        bar.onHostedScroll = { id in
            guard registered else { return false }
            reports.append(id)
            return true
        }

        let first = NativelyScrollView(frame: root.bounds)
        first.contentInsetAdjustmentBehavior = .automatic
        root.insertSubview(first, at: 0)
        let second = NativelyScrollView(frame: root.bounds)
        second.contentInsetAdjustmentBehavior = .automatic

        func select(_ id: UInt64, scroll: NativelyScrollView) throws {
            let wire = #"[0,true,false,[["Home","house",null,true],["Calls","phone",null,true]],{"version":11,"iosMinimizeBehavior":"onScrollDown","iosPrimaryScroll":\#(id),"iosHostedPrimaryScroll":true}]"#
            bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(wire)))
            bar.updateController(scroll: scroll, hasSearch: false, hostedScrollId: id, hostedRouteRoot: root)
            route.view.layoutIfNeeded()
            bar.reconcileHostedPrimaryScroll()
        }

        func flushReports() async {
            await withCheckedContinuation { continuation in
                DispatchQueue.main.async { continuation.resume() }
            }
        }

        try select(11, scroll: first)
        let pane = try XCTUnwrap((route.children.first as? UITabBarController)?.selectedViewController)
        XCTAssertTrue(first.superview === pane.view)
        await flushReports()
        XCTAssertEqual(reports, [11])

        let routeContainer = try XCTUnwrap(route.view.superview)
        let routeIndex = try XCTUnwrap(routeContainer.subviews.firstIndex(of: route.view))
        route.view.removeFromSuperview()
        XCTAssertNil(first.window)
        XCTAssertTrue(first.superview === pane.view)
        await flushReports()
        XCTAssertEqual(reports, [11])
        routeContainer.insertSubview(route.view, at: routeIndex)

        // An uncommitted candidate in the route cannot acquire placement.
        let staged = NativelyScrollView(frame: root.bounds)
        staged.contentInsetAdjustmentBehavior = .automatic
        root.addSubview(staged)
        try select(12, scroll: staged)
        XCTAssertTrue(staged.superview === root)
        XCTAssertTrue(root.subviews.first === first)
        staged.removeFromSuperview()
        try select(11, scroll: first)
        await flushReports()
        XCTAssertEqual(reports, [11])

        // A structural edit consumes the restored slot. B then replaces A
        // before the queued report, so a stale zero must never follow B.
        bar.restoreHostedPrimaryScroll()
        XCTAssertTrue(root.subviews.first === first)
        XCTAssertEqual(first.frame, root.bounds)
        first.removeFromSuperview()
        root.insertSubview(second, at: 0)
        published = [13]
        try select(13, scroll: second)
        XCTAssertTrue(second.superview === pane.view)
        await flushReports()
        XCTAssertEqual(reports, [11, 13])

        published = []
        try select(11, scroll: first)
        XCTAssertTrue(root.subviews.first === second)
        await flushReports()
        XCTAssertEqual(reports, [11, 13, 0])

        published = [13]
        try select(13, scroll: second)
        await flushReports()
        XCTAssertEqual(reports, [11, 13, 0, 13])
        registered = false
        bar.retireHostedScrollReporting()
        XCTAssertTrue(root.subviews.first === second)
        await flushReports()
        XCTAssertEqual(reports, [11, 13, 0, 13])

        registered = true
        try select(13, scroll: second)
        await flushReports()
        XCTAssertEqual(reports, [11, 13, 0, 13, 13])
        registered = false
        bar.retireHostedScrollReporting()
        bar.removeFromSuperview()
        XCTAssertTrue(root.subviews.first === second)
        await flushReports()
        XCTAssertEqual(reports, [11, 13, 0, 13, 13])
    }

    @MainActor
    func testStandaloneAccessoryRequiresVersionTenAndARootID() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Requires UIKit tab accessory") }
        let rows = #"[["Home","house",null,true],["Calls","phone",null,true]]"#
        let encoded = #"[0,true,false,\#(rows),{"version":10,"iosBottomAccessoryRoot":23,"iosMinimizeBehavior":"onScrollDown","iosPrimaryScroll":41}]"#
        let configuration = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(encoded))
        XCTAssertEqual(configuration.accessoryRoot, 23)
        XCTAssertEqual(configuration.primaryScroll, 41)
        XCTAssertEqual(configuration.minimize, .onScrollDown)
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(encoded.replacingOccurrences(of: "\"version\":10", with: "\"version\":8")))
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(encoded.replacingOccurrences(of: "Root\":23", with: "Root\":0")))
    }

    @MainActor
    func testLegacyAccessoryMetadataTracksTheUIKitRuntime() {
        let standalone = #"[0,true,false,[["Home","house",null,true],["Calls","phone",null,true]],{"version":12,"iosBottomAccessoryRoot":23}]"#
        let paired = #"[0,[[11,"Home","house",null],[12,"Calls","phone",null]],{"version":12,"iosBottomAccessoryRoot":23}]"#
        let bar = NativelyNavigationBarView.Configuration.decode(standalone)
        let shell = NativelyTabShellView.Configuration.decode(paired)

        if #available(iOS 26.0, *) {
            XCTAssertNil(bar)
            XCTAssertNil(shell)
        } else {
            XCTAssertEqual(bar?.accessoryRoot, 23)
            XCTAssertEqual(shell?.accessoryRoot, 23)
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(
                standalone.replacingOccurrences(of: "\"version\":12", with: "\"version\":10")))
            XCTAssertNil(NativelyTabShellView.Configuration.decode(
                paired.replacingOccurrences(of: "\"version\":12", with: "\"version\":8")))
        }
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(
            standalone.replacingOccurrences(of: "Root\":23", with: "Root\":0")))
        XCTAssertNil(NativelyTabShellView.Configuration.decode(
            paired.replacingOccurrences(of: "Root\":23", with: "Root\":true")))
    }

    @MainActor
    func testStandaloneAccessoryResamplesWhenItsSceneActivates() async throws {
        guard #available(iOS 26.0, *), let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }) else {
            throw XCTSkip("Requires a foreground UIKit app scene")
        }
        let window = UIWindow(windowScene: scene)
        let route = UIViewController()
        window.rootViewController = route
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let bar = NativelyNavigationBarView(frame: .zero)
        bar.publicationAllowsAttachment = { true }
        route.view.addSubview(bar)
        let wire = #"[0,true,false,[["Home","house",null,true],["Calls","phone",null,true]],{"version":10,"iosBottomAccessoryRoot":23}]"#
        bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(wire)))

        let host = NativelyIosHost()
        var environmentReady = false
        var attempted = false
        var viewports: [[UInt8]] = []
        bar.environment = { root in
            attempted = true
            return environmentReady ? host.sampleEnvironment(in: root).encodeRoot() : []
        }
        bar.onAccessoryViewport = { viewports.append($0) }
        bar.updateController(scroll: nil, hasSearch: false, accessory: UIView())
        route.view.layoutIfNeeded()

        func flushReports() async {
            await withCheckedContinuation { continuation in
                DispatchQueue.main.async { continuation.resume() }
            }
        }

        await flushReports()
        XCTAssertTrue(attempted)
        XCTAssertTrue(viewports.isEmpty)

        environmentReady = true
        NotificationCenter.default.post(name: UIScene.didActivateNotification, object: scene)
        await flushReports()
        XCTAssertEqual(viewports.count, 1)
        XCTAssertEqual(viewports.first?.first, 0x81)

        NotificationCenter.default.post(name: UIScene.didActivateNotification, object: scene)
        await flushReports()
        XCTAssertEqual(viewports.count, 1)
    }

    @MainActor
    func testPairedSidebarGroupValidatesIdentitySelectionAndOtherOptions() throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("Requires paired iPadOS 27 tab metadata") }
        let tabs = #"[[11,"Home","house",null],[12,"Library","book",null],[13,"Search","magnifyingglass",null]]"#
        let sections = #"[["/library","Overview","book"],["/library/artists","Artists","person"]]"#
        let group = #"{"destinationIndex":1,"sections":\#(sections),"selectedSection":1}"#
        let options = #"{"version":9,"iosMode":"tabSidebar","iosSidebarGroup":\#(group),"iosAutomaticallyActivatesSearch":false,"iosProminentDestinationIndex":0,"iosBottomAccessoryRoot":23}"#
        let valid = "[1,\(tabs),22,\(options)]"
        let configuration = try XCTUnwrap(NativelyTabShellView.Configuration.decode(valid))
        XCTAssertEqual(configuration.sidebarGroup?.identity, ["1", "/library", "/library/artists"])
        XCTAssertEqual(configuration.sidebarGroup?.selectedSection, 1)
        XCTAssertFalse(configuration.automaticallyActivatesSearch)
        XCTAssertEqual(configuration.prominentDestinationIndex, 0)
        XCTAssertEqual(configuration.accessoryRoot, 23)
        XCTAssertEqual(configuration.search, 22)
        XCTAssertEqual(configuration.mode, .tabSidebar)
        for (original, invalid) in [
            (#""version":9"#, #""version":8"#),
            (#""destinationIndex":1"#, #""destinationIndex":2"#),
            (#""destinationIndex":1"#, #""destinationIndex":true"#),
            (#""selectedSection":1"#, #""selectedSection":true"#),
            (#""selectedSection":1"#, #""selectedSection":2"#),
            (#""/library/artists""#, #""/library""#),
            (#""Artists""#, #"" ""#),
            (#""person""#, #""unknown.badge.symbol""#),
            (#""iosMode":"tabSidebar""#, #""iosMode":"tabBar""#)
        ] {
            XCTAssertNil(NativelyTabShellView.Configuration.decode(valid.replacingOccurrences(of: original, with: invalid)))
        }
    }

    @MainActor
    func testSidebarMetadataKeepsPhoneTabsOrdinary() throws {
        guard #available(iOS 27.0, *), UIDevice.current.userInterfaceIdiom == .phone else {
            throw XCTSkip("Requires iOS 27 on iPhone")
        }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let shell = NativelyTabShellView(frame: window.bounds)
        shell.publicationAllowsAttachment = { true }
        owner.view.addSubview(shell)
        let roots = [UIView(), UIView()]
        let wire = #"[1,[[11,"Home","house",null],[12,"Library","book",null]],{"version":9,"iosMode":"tabSidebar","iosSidebarGroup":{"destinationIndex":1,"sections":[["/library","Overview","book"],["/library/artists","Artists","person"]],"selectedSection":1}}]"#
        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(wire)), roots: roots)
        shell.commitSelection()
        let controller = try XCTUnwrap(owner.children.first as? UITabBarController)
        XCTAssertFalse(controller.tabs.contains(where: { $0 is UITabGroup }))
        XCTAssertEqual(controller.selectedTab?.title, "Library")
        XCTAssertTrue(controller.selectedViewController?.view === roots[1].superview)
    }

    @MainActor
    func testSelectedBranchNavigatorBelongsToTheRevealedPairedPane() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let shell = NativelyTabShellView(frame: window.bounds)
        shell.publicationAllowsAttachment = { true }
        owner.view.addSubview(shell)
        let roots = [UIView(), UIView()]
        let destinations = #"[[11,"Overview","house",null],[12,"Account","person",null]]"#
        let initial = try XCTUnwrap(NativelyTabShellView.Configuration.decode("[0,\(destinations)]"))
        shell.configure(initial, roots: roots)
        shell.commitSelection()

        let navigator = UINavigationController(rootViewController: UIViewController())
        let firstPane = try XCTUnwrap(roots[0].superview?.next as? UIViewController)
        firstPane.addChild(navigator)
        firstPane.view.addSubview(navigator.view)
        navigator.didMove(toParent: firstPane)
        XCTAssertTrue(NativelyTabShellView.selectedBranchNavigator(in: owner) === navigator)
        XCTAssertNil(NativelyTabShellView.selectedBranchNavigator(in: firstPane))

        let second = try XCTUnwrap(NativelyTabShellView.Configuration.decode("[1,\(destinations)]"))
        shell.configure(second, roots: roots)
        shell.commitSelection()
        XCTAssertNil(NativelyTabShellView.selectedBranchNavigator(in: owner))

        shell.configure(initial, roots: roots)
        shell.commitSelection()
        XCTAssertTrue(NativelyTabShellView.selectedBranchNavigator(in: owner) === navigator)
        shell.detach()
        XCTAssertNil(NativelyTabShellView.selectedBranchNavigator(in: owner))
    }

    @MainActor
    func testPairedAccessoryRetainsItsUIKitHostAcrossSelection() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Requires UIKit tab accessory") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let shell = NativelyTabShellView(frame: window.bounds)
        shell.publicationAllowsAttachment = { true }
        owner.view.addSubview(shell)
        let roots = [UIView(), UIView()]
        let accessory = UIView()
        let rows = #"[[11,"Home","house",null],[12,"Other","bookmark",null]]"#
        let wire = #"{"version":8,"iosBottomAccessoryRoot":23,"iosMinimizeBehavior":"onScrollDown"}"#
        let first = try XCTUnwrap(NativelyTabShellView.Configuration.decode("[0,\(rows),\(wire)]"))
        shell.configure(first, roots: roots, accessory: accessory)
        shell.commitSelection()
        let controller = try XCTUnwrap(owner.children.first as? UITabBarController)
        let system = try XCTUnwrap(controller.bottomAccessory)
        XCTAssertTrue(accessory.superview === system.contentView)
        XCTAssertTrue(system.contentView.clipsToBounds)
        XCTAssertEqual(first.accessoryRoot, 23)

        let updated = try XCTUnwrap(NativelyTabShellView.Configuration.decode("[1,\(rows),\(wire)]"))
        shell.configure(updated, roots: roots, accessory: accessory)
        shell.commitSelection()
        XCTAssertTrue(controller.bottomAccessory === system)
        XCTAssertTrue(accessory.superview === system.contentView)
        XCTAssertTrue(roots[1].superview === controller.selectedViewController?.view)

        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode("[1,\(rows)]")), roots: roots)
        shell.commitSelection()
        XCTAssertNil(controller.bottomAccessory)
        XCTAssertNil(accessory.superview)
        XCTAssertTrue(roots[1].superview === controller.selectedViewController?.view)
        shell.detach()

        for invalid in [
            #"{"version":7,"iosBottomAccessoryRoot":23}"#,
            #"{"version":8,"iosBottomAccessoryRoot":true}"#,
            #"{"version":8,"iosBottomAccessoryRoot":0}"#,
            #"{"version":8,"iosMinimizeBehavior":"never"}"#,
        ] {
            XCTAssertNil(NativelyTabShellView.Configuration.decode("[0,\(rows),\(invalid)]"), invalid)
        }
    }

    @MainActor
    func testPairedPersistentSearchPublishesWithoutLauncherDismissal() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Requires native Search tabs") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let shell = NativelyTabShellView(frame: window.bounds)
        shell.publicationAllowsAttachment = { true }
        owner.view.addSubview(shell)
        let roots = [UIView(), UIView()]
        let rows = #"[[11,"Home","house",null],[12,"Search","magnifyingglass",null]]"#
        let policy = #"{"version":7,"iosAutomaticallyActivatesSearch":false}"#
        let browse = "[1,\(rows),13,\(policy)]"
        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(browse)), roots: roots)
        let editor = NativelyAppBarSearch(frame: .zero)
        editor.attachToSearchTab(try XCTUnwrap(shell.searchOwner))
        shell.commitSelection()

        let controller = try XCTUnwrap(owner.children.first as? UITabBarController)
        let tab = try XCTUnwrap(controller.selectedTab as? UISearchTab)
        XCTAssertFalse(tab.automaticallyActivatesSearch)
        XCTAssertFalse(editor.controller.isActive)
        XCTAssertFalse(editor.awaitsTabEditorDismissal)
        XCTAssertTrue(roots[1].superview === shell.searchOwner?.view)
        XCTAssertEqual(controller.view.backgroundColor, .clear)
        XCTAssertEqual(roots[0].superview?.backgroundColor, .clear)
        XCTAssertEqual(roots[1].superview?.backgroundColor, .systemBackground)

        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode("[1,\(rows),13]")), roots: roots)
        shell.commitSelection()
        XCTAssertTrue(tab.automaticallyActivatesSearch)
        XCTAssertTrue(controller.selectedTab === tab)
        XCTAssertFalse(editor.awaitsTabEditorDismissal)
        XCTAssertFalse(editor.controller.isActive)
        shell.detach()

        XCTAssertNil(NativelyTabShellView.Configuration.decode("[1,\(rows),\(policy)]"))
        for invalid in [
            #"{"version":5,"iosAutomaticallyActivatesSearch":false}"#,
            #"{"version":7,"iosAutomaticallyActivatesSearch":true}"#,
            #"{"version":7,"iosAutomaticallyActivatesSearch":0}"#,
            #"{"version":7,"iosAutomaticallyActivatesSearch":null}"#,
            #"{"version":7,"badges":[null,"1"]}"#,
        ] {
            XCTAssertNil(NativelyTabShellView.Configuration.decode("[1,\(rows),13,\(invalid)]"), invalid)
        }
    }

    @MainActor
    func testPairedProminenceKeepsNativeTabsAndApplicationSelection() throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("Requires UIKit tab prominence") }
        let rows = #"[[11,"Home","house",null],[12,"Scores","sportscourt",null,"star",null],[13,"Other","bookmark",null]]"#
        for hasSearch in [false, true] {
            let base = "[0,\(rows)\(hasSearch ? ",100" : "")"
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
            let owner = UIViewController()
            window.rootViewController = owner
            window.makeKeyAndVisible()
            defer { window.isHidden = true }

            let shell = NativelyTabShellView(frame: window.bounds)
            shell.publicationAllowsAttachment = { true }
            var intents: [[UInt8]] = []
            shell.emit = { name, bytes in
                if name == "tabIntent" { intents.append(bytes) }
            }
            owner.view.addSubview(shell)
            let roots = [UIView(), UIView(), UIView()]
            shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(base + "]")), roots: roots)
            shell.commitSelection()
            let controller = try XCTUnwrap(owner.children.first as? UITabBarController)
            let tabs = controller.tabs
            XCTAssertEqual(tabs.map(\.identifier).prefix(2), ["11", "12"])
            XCTAssertNotNil(tabs[1].selectedImage)
            XCTAssertNil(controller.prominentTabIdentifier)
            let selected = try XCTUnwrap(controller.selectedViewController)
            let paneViews = roots.map(\.superview)

            for target in [1, 0, nil] as [Int?] {
                let metadata = target.map { #",{"version":5,"iosProminentDestinationIndex":\#($0)}"# } ?? ""
                shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(base + metadata + "]")), roots: roots)
                shell.commitSelection()
                XCTAssertEqual(controller.prominentTabIdentifier, target.map { tabs[$0].identifier })
                XCTAssertTrue(controller.selectedViewController === selected)
                XCTAssertTrue(zip(controller.tabs, tabs).allSatisfy { $0.0 === $0.1 })
                XCTAssertTrue(zip(roots, paneViews).allSatisfy { $0.0.superview === $0.1 })
                XCTAssertTrue(intents.isEmpty)
            }
            XCTAssertFalse(shell.tabBarController(controller, shouldSelectTab: tabs[1]))
            XCTAssertTrue(controller.selectedViewController === selected)
            XCTAssertEqual(intents, [[1]])
            shell.detach()
        }
    }

    @MainActor
    func testPairedProminenceWireValidation() {
        let rows = #"[[11,"Home","house",null],[12,"Scores","star",null]]"#
        let metadata = #"{"version":5,"iosProminentDestinationIndex":1}"#
        if #available(iOS 27.0, *) {
            XCTAssertEqual(NativelyTabShellView.Configuration.decode("[0,\(rows),\(metadata)]")?.prominentDestinationIndex, 1)
            XCTAssertNil(NativelyTabShellView.Configuration.decode("[0,\(rows),99,\(metadata)]"))
        } else {
            XCTAssertNil(NativelyTabShellView.Configuration.decode("[0,\(rows),\(metadata)]"))
        }
        for invalid in [
            #"{"version":2,"iosProminentDestinationIndex":1}"#,
            #"{"version":5,"iosMode":"tabBar"}"#,
            #"{"version":5,"iosProminentDestinationIndex":2}"#,
            #"{"version":5,"iosProminentDestinationIndex":-1}"#,
            #"{"version":5,"iosProminentDestinationIndex":false}"#,
            #"{"version":5,"iosProminentDestinationIndex":0.5}"#,
            #"{"version":5,"iosProminentDestinationIndex":null}"#,
        ] {
            XCTAssertNil(NativelyTabShellView.Configuration.decode("[0,\(rows),\(invalid)]"), invalid)
        }
    }

    @MainActor
    func testPairedPoliciesUseUIKitDefaultsAndRetainTheSelectedPane() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Requires UIKit minimization") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let shell = NativelyTabShellView(frame: window.bounds)
        shell.publicationAllowsAttachment = { true }
        owner.view.addSubview(shell)
        let roots = [UIView(), UIView()]
        let rows = #"[[1,"Home","house",null],[2,"Other","bookmark",null]]"#
        let baseline = "[1,\(rows)]"
        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(baseline)), roots: roots)
        shell.commitSelection()
        let tabs = try XCTUnwrap(owner.children.first as? UITabBarController)
        let pane = try XCTUnwrap(tabs.selectedViewController)
        let stock = UITabBarController()
        XCTAssertEqual(tabs.mode, stock.mode)
        XCTAssertEqual(tabs.tabBarMinimizeBehavior, stock.tabBarMinimizeBehavior)

        let configured = #"[1,\#(rows),{"version":2,"iosMode":"tabSidebar","iosMinimizeBehavior":"onScrollUp"}]"#
        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(configured)), roots: roots)
        shell.commitSelection()
        XCTAssertEqual(tabs.mode, .tabSidebar)
        XCTAssertEqual(tabs.tabBarMinimizeBehavior, .onScrollUp)
        XCTAssertTrue(tabs.selectedViewController === pane)
        XCTAssertTrue(roots[1].superview === pane.view)

        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(baseline)), roots: roots)
        XCTAssertEqual(tabs.mode, stock.mode)
        XCTAssertEqual(tabs.tabBarMinimizeBehavior, stock.tabBarMinimizeBehavior)
        XCTAssertTrue(tabs.selectedViewController === pane)
        shell.detach()

        for options in [
            #"{"version":1,"iosMode":"tabBar"}"#,
            #"{"version":2,"enabled":[true,false]}"#,
            #"{"version":2,"iosMode":"rail"}"#,
            #"{"version":2,"iosMode":false}"#,
            #"{"version":2,"iosMinimizeBehavior":null}"#,
            #"{"version":2,"iosMinimizeBehavior":"up"}"#,
        ] {
            XCTAssertNil(NativelyTabShellView.Configuration.decode("[0,\(rows),\(options)]"), options)
        }
    }

    @MainActor
    func testStandaloneProminencePreservesNativeSelectionWhenOverlayClears() throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("Requires UIKit tab prominence") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let body = UIView(frame: owner.view.bounds)
        let footer = NativelyNavigationBarView(frame: CGRect(x: 0, y: 760, width: 390, height: 84))
        owner.view.addSubview(body)
        owner.view.addSubview(footer)
        footer.publicationAllowsAttachment = { true }
        var intents: [UInt8] = []
        footer.onIntent = { intents.append($0) }

        let rows = #"[["Library","books.vertical",null,true],["Scores","sportscourt",null,true],["Other","bookmark",null,true]]"#
        let initial = "[0,true,false,\(rows)"
        let prominent = #",{"version":6,"iosProminentDestinationIndex":1}]"#
        footer.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(initial + prominent)))
        footer.updateController(scroll: nil, hasSearch: false)
        let controller = try XCTUnwrap(owner.children.first as? UITabBarController)
        let scores = controller.tabs[1]
        XCTAssertEqual(controller.prominentTabIdentifier, scores.identifier)
        XCTAssertEqual(controller.tabBarMinimizeBehavior, .never)
        XCTAssertTrue(controller.selectedTab === controller.tabs[0])
        XCTAssertTrue(body.superview === owner.view)

        XCTAssertEqual(controller.delegate?.tabBarController?(controller, shouldSelectTab: scores), true)
        controller.selectedTab = scores
        XCTAssertEqual(footer.selectedItem?.tag, 1)
        XCTAssertEqual(intents, [1])

        let different = #",{"version":6,"iosProminentDestinationIndex":0}]"#
        footer.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(initial + different)))
        XCTAssertEqual(controller.prominentTabIdentifier, controller.tabs[0].identifier)
        XCTAssertTrue(controller.selectedTab === scores)
        XCTAssertEqual(intents, [1])

        footer.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(initial + "]")))
        footer.updateController(scroll: nil, hasSearch: false)
        XCTAssertTrue(owner.children.isEmpty)
        XCTAssertEqual(footer.selectedItem?.tag, 1)
        XCTAssertEqual(intents, [1])

        footer.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode("[2,true,false,\(rows)]")))
        XCTAssertEqual(footer.selectedItem?.tag, 2)
        XCTAssertEqual(intents, [1])
    }

    @MainActor
    func testStandaloneProminenceWireRequiresVersion6() {
        let prefix = #"[0,true,false,[["Home","house",null,true],["Other","bookmark",null,true]],"#
        let option = #"{"version":6,"iosProminentDestinationIndex":1}]"#
        if #available(iOS 27.0, *) {
            XCTAssertEqual(NativelyNavigationBarView.Configuration.decode(prefix + option)?.prominentDestinationIndex, 1)
        } else {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(prefix + option))
        }
        for invalid in [
            #"{"version":5,"iosProminentDestinationIndex":1}]"#,
            #"{"version":6,"iosProminentDestinationIndex":2}]"#,
            #"{"version":6,"iosProminentDestinationIndex":true}]"#,
            #"{"version":6,"iosProminentDestinationIndex":0,"iosPrimaryScroll":2}]"#,
            #"{"version":6,"iosMode":"tabBar"}]"#,
        ] {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(prefix + invalid), invalid)
        }
    }

    @MainActor
    func testStandaloneInitialSelectionSurvivesControllerReattachment() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Requires a standalone tab controller") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let footer = NativelyNavigationBarView(frame: CGRect(x: 0, y: 760, width: 390, height: 84))
        footer.publicationAllowsAttachment = { true }
        var intents: [UInt8] = []
        footer.onIntent = { intents.append($0) }
        let rows = #"[["Updates","circle.dashed",null,true],["Calls","phone",null,true],["Chats","bubble.left",null,true]]"#
        let options = #"{"version":3,"iosMinimizeBehavior":"onScrollDown"}"#
        footer.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode("[2,true,false,\(rows),\(options)]")))
        footer.updateController(scroll: nil, hasSearch: false)
        XCTAssertTrue(owner.children.isEmpty)

        owner.view.addSubview(footer)
        let controller = try XCTUnwrap(owner.children.first as? UITabBarController)
        let chats = controller.tabs[2]
        XCTAssertTrue(controller.selectedTab === chats)
        XCTAssertEqual(footer.selectedItem?.tag, 2)
        XCTAssertTrue(intents.isEmpty)

        footer.removeFromSuperview()
        XCTAssertTrue(owner.children.isEmpty)
        owner.view.addSubview(footer)
        XCTAssertTrue(owner.children.first === controller)
        XCTAssertTrue(controller.selectedTab === chats)
        XCTAssertTrue(intents.isEmpty)

        footer.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode("[1,true,false,\(rows),\(options)]")))
        XCTAssertTrue(controller.selectedTab === controller.tabs[1])
        XCTAssertTrue(intents.isEmpty)
    }

    @MainActor
    func testStandaloneNativeSelectionAndRemovalRetainItems() throws {
        let view = NativelyNavigationBarView()
        let encoded = "[0,true,false,[[\"Home\",\"house\",null,true,\"checkmark\",null],[\"Other\",\"house\",null,true]]]"
        let model = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(encoded))
        view.configure(model)
        let item = try XCTUnwrap(view.items?.first)
        XCTAssertNotNil(item.selectedImage)
        let second = try XCTUnwrap(view.items?.last)
        view.selectedItem = second
        view.configure(model)
        XCTAssertTrue(view.selectedItem === second, "Unchanged Dart index must not replay native selection")
        XCTAssertTrue(view.items?.first === item)
        let cleared = "[0,true,false,[[\"Home\",\"house\",null,true],[\"Other\",\"house\",null,true]]]"
        view.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(cleared)))
        XCTAssertTrue(view.items?.first === item)
        let reference = UITabBarItem(title: "Home", image: UIImage(systemName: "house"), selectedImage: nil)
        XCTAssertEqual(item.selectedImage, reference.selectedImage)
        XCTAssertTrue(view.selectedItem === second)
        XCTAssertNil(NativelyNavigationBarView.Configuration.decode(encoded.replacingOccurrences(of: "checkmark", with: "natively.invalid.symbol")))
    }

    @MainActor
    func testStandalonePolicyMetadataRequiresExactVersionAndScrollShape() throws {
        guard #available(iOS 26.0, *) else { return }
        let prefix = #"[0,true,false,[["Home","house",null,true],["Other","bookmark",null,true]],"#
        let minimize = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(
            prefix + #"{"version":3,"iosMinimizeBehavior":"onScrollUp","iosPrimaryScroll":12}]"#
        ))
        XCTAssertEqual(minimize.minimize, .onScrollUp)
        XCTAssertEqual(minimize.primaryScroll, 12)
        let sidebar = try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(
            prefix + #"{"version":4,"iosMode":"tabSidebar"}]"#
        ))
        XCTAssertEqual(sidebar.mode, .tabSidebar)
        for options in [
            #"{"version":2,"iosMinimizeBehavior":"never"}"#,
            #"{"version":3,"iosMinimizeBehavior":"never","iosPrimaryScroll":true}"#,
            #"{"version":3,"iosMinimizeBehavior":"never","iosPrimaryScroll":0}"#,
            #"{"version":3,"iosMinimizeBehavior":"never","iosMode":"tabBar"}"#,
            #"{"version":4,"iosMode":"tabSidebar","iosPrimaryScroll":12}"#,
        ] {
            XCTAssertNil(NativelyNavigationBarView.Configuration.decode(prefix + options + "]"), options)
        }
    }

    @MainActor
    func testPairedSelectionUsesRetainedControllerAndItem() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let owner = UIViewController()
        window.rootViewController = owner
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let shell = NativelyTabShellView(frame: window.bounds)
        shell.publicationAllowsAttachment = { true }
        owner.view.addSubview(shell)
        let roots = [UIView(), UIView()]
        let first = "[0,[[1,\"Home\",\"house\",null,\"checkmark\",null],[2,\"Other\",\"house\",null]]]"
        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(first)), roots: roots)
        shell.commitSelection()
        let tabs = try XCTUnwrap(owner.children.compactMap { $0 as? UITabBarController }.first)
        let firstPane = try XCTUnwrap(tabs.selectedViewController)
        XCTAssertEqual(firstPane.view.backgroundColor, .clear)
        let checkRetainedItem: () -> Void
        if #available(iOS 27.0, *) {
            let items = tabs.tabs
            XCTAssertEqual(items.count, 2)
            XCTAssertNotNil(items[0].selectedImage)
            XCTAssertFalse(shell.tabBarController(tabs, shouldSelectTab: items[1]))
            checkRetainedItem = {
                XCTAssertTrue(tabs.selectedTab === items[1])
                XCTAssertTrue(tabs.tabs[0] === items[0])
            }
        } else {
            let controllers = try XCTUnwrap(tabs.viewControllers)
            let item = controllers[0].tabBarItem!
            XCTAssertNotNil(item.selectedImage)
            XCTAssertFalse(shell.tabBarController(tabs, shouldSelect: controllers[1]))
            checkRetainedItem = {
                XCTAssertEqual(tabs.selectedIndex, 1)
                XCTAssertTrue(tabs.viewControllers?[0] === controllers[0])
                XCTAssertTrue(controllers[0].tabBarItem === item)
            }
        }
        XCTAssertTrue(tabs.selectedViewController === firstPane, "A declined intent cannot change selected imagery")
        let second = first.replacingOccurrences(of: "[0,[[", with: "[1,[[")
        shell.configure(try XCTUnwrap(NativelyTabShellView.Configuration.decode(second)), roots: roots)
        shell.commitSelection()
        checkRetainedItem()
        XCTAssertEqual(tabs.selectedViewController?.view.backgroundColor, .clear)
        XCTAssertTrue(roots[0].superview === firstPane.view)
        shell.detach()
    }
}
#endif

#if canImport(UIKit)
final class NativeThemedButtonTests: XCTestCase {
    @MainActor
    func testAmbientTintDoesNotBecomeExplicitForegroundAndClears() throws {
        let theme = try XCTUnwrap(NativelyThemePalette.decode("[1,1,4279665482,null]"))
        for appearance: UInt8 in [1, 4, 9, 10] {
            if appearance >= 9 { guard #available(iOS 26.0, *) else { continue } }
            var input = NativelyMeasurementHost.ButtonConfiguration(title: "Action")
            input.iosAppearance = appearance
            input.nativeTheme = theme
            let button = NativelyMeasurementHost.makeConfiguredButton(input)
            let identity = ObjectIdentifier(button)
            XCTAssertNil(button.configuration?.baseForegroundColor)
            XCTAssertEqual(button.tintColor, NativelyTextStyleResolver.resolveColor(0xff16834a))
            button.isHighlighted = true
            var next = input
            next.nativeTheme = nil
            let template = NativelyMeasurementHost.makeConfiguredButton(next)
            NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: next)
            XCTAssertEqual(ObjectIdentifier(button), identity)
            XCTAssertTrue(button.isHighlighted)
            XCTAssertEqual(button.tintColor, template.tintColor)
            XCTAssertNil(button.configuration?.baseForegroundColor)
        }
    }
}
#endif
