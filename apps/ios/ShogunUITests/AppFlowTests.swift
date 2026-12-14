import XCTest

@MainActor
final class AppFlowTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(dark: Bool = false, accessibilityText: Bool = false) {
        app.launchArguments += ["-shogun-demo"]
        if dark { app.launchArguments += ["-AppleInterfaceStyle", "Dark"] }
        if accessibilityText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        XCTAssertTrue(app.buttons["Library view options"].waitForExistence(timeout: 10))
    }

    private func reveal(_ element: XCUIElement) {
        for _ in 0..<6 {
            if element.isHittable { return }
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "Expected a reachable control: \(element)")
    }

    private func zoom(_ action: String) {
        app.buttons["library.viewOptions"].tap()
        app.buttons["View Options"].tap()
        app.buttons[action].tap()
        app.buttons["library.options.done"].tap()
    }

    func testCustomGridDragRestoresArrangementAfterChangingSort() {
        launch()
        app.buttons["library.viewOptions"].tap()
        app.buttons["Custom"].tap()
        app.buttons["library.options.done"].tap()
        let tiles = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "library.movie."))
        let visible = tiles.allElementsBoundByIndex.filter(\.isHittable)
        XCTAssertGreaterThanOrEqual(visible.count, 2)
        let firstID = visible[0].identifier
        let secondID = visible[1].identifier
        visible[0].press(forDuration: 1)
        let done = app.buttons["library.arrange.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertGreaterThan(done.frame.midY, app.frame.height * 0.65)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Custom grid arranging with bottom Done"
        shot.lifetime = .keepAlways
        add(shot)
        let source = app.descendants(matching: .any).matching(identifier: firstID).firstMatch
        let target = app.descendants(matching: .any).matching(identifier: secondID).firstMatch
        source.press(forDuration: 0.05, thenDragTo: target)
        XCTAssertLessThan(source.frame.midX, target.frame.midX)
        XCTContext.runActivity(named: "Preview destination during held drag") { _ in
            source.press(
                forDuration: 0.8, thenDragTo: target, withVelocity: .slow,
                thenHoldForDuration: 4)
        }
        done.tap()
        XCTAssertTrue(app.tabBars.buttons["Library"].waitForExistence(timeout: 5))
        XCTAssertEqual(tiles.element(boundBy: 0).identifier, secondID)
        app.buttons["library.viewOptions"].tap()
        app.buttons["Title Z–A"].tap()
        app.buttons["Custom"].tap()
        app.buttons["library.options.done"].tap()
        XCTAssertEqual(tiles.element(boundBy: 0).identifier, secondID)
        tiles.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
    }

    func testCustomDropPreviewCrossRowInDarkMode() {
        launch(dark: true)
        app.buttons["library.viewOptions"].tap()
        app.buttons["Custom"].tap()
        app.buttons["library.options.done"].tap()
        let tiles = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "library.movie."))
        let firstID = tiles.element(boundBy: 0).identifier
        let targetID = tiles.element(boundBy: 3).identifier
        tiles.element(boundBy: 0).press(forDuration: 0.5)
        let done = app.buttons["library.arrange.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        let source = app.descendants(matching: .any).matching(identifier: firstID).firstMatch
        let target = app.descendants(matching: .any).matching(identifier: targetID).firstMatch
        XCTAssertGreaterThan(target.frame.minY, source.frame.maxY)
        XCTContext.runActivity(named: "Preview destination across rows in dark mode") { _ in
            source.press(
                forDuration: 0.8, thenDragTo: target, withVelocity: .slow,
                thenHoldForDuration: 4)
        }
        done.tap()
        XCTAssertEqual(tiles.element(boundBy: 3).identifier, firstID)
        tiles.element(boundBy: 3).tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
    }

    func testCustomDragFromBottomEdgeMovesThePressedMovie() {
        launch()
        app.buttons["library.viewOptions"].tap()
        app.buttons["Custom"].tap()
        app.buttons["library.options.done"].tap()
        let tiles = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "library.movie."))
        let source = tiles.element(boundBy: 0)
        let sourceID = source.identifier
        let target = tiles.element(boundBy: 1)
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
            .press(
                forDuration: 0.8,
                thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                withVelocity: .fast, thenHoldForDuration: 0.4)
        app.buttons["library.arrange.done"].tap()
        XCTAssertEqual(tiles.element(boundBy: 1).identifier, sourceID)
    }

    func testCustomGridDoneRequiresOnlyOneTapWithoutDragging() {
        launch()
        app.buttons["library.viewOptions"].tap()
        app.buttons["Custom"].tap()
        app.buttons["library.options.done"].tap()
        let tiles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "library.movie."))
        tiles.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
        app.navigationBars["Movie"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["library.viewOptions"].waitForExistence(timeout: 5))
        tiles.element(boundBy: 0).press(forDuration: 2)
        let done = app.buttons["library.arrange.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(app.tabBars.buttons["Library"].waitForExistence(timeout: 5))
        XCTAssertFalse(done.exists)
        app.buttons["library.viewOptions"].tap()
        XCTAssertTrue(app.buttons["Title Z–A"].waitForExistence(timeout: 3))
        app.buttons["library.options.done"].tap()
        XCTAssertFalse(done.exists)
        tiles.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
        app.navigationBars["Movie"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["library.viewOptions"].waitForExistence(timeout: 5))
    }

    func testCustomGridExitsOnBackgroundAndOtherControls() {
        launch()
        let menu = app.buttons["library.viewOptions"]
        menu.tap()
        app.buttons["Custom"].tap()
        app.buttons["library.options.done"].tap()
        let tiles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "library.movie."))
        let done = app.buttons["library.arrange.done"]
        tiles.element(boundBy: 0).press(forDuration: 1.2)
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        app.staticTexts["6 movies"].tap()
        XCTAssertTrue(app.tabBars.buttons["Library"].waitForExistence(timeout: 5))
        XCTAssertFalse(done.exists)
        tiles.element(boundBy: 0).press(forDuration: 1.2)
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        menu.tap()
        XCTAssertTrue(app.buttons["Title Z–A"].waitForExistence(timeout: 3))
        XCTAssertFalse(done.exists)
        app.buttons["library.options.done"].tap()
        XCTAssertTrue(app.tabBars.buttons["Library"].exists)
    }

    func testOtherSortsDoNotEnterGridArrangingMode() {
        launch()
        for sort in ["Recently Added", "Title A–Z", "Title Z–A"] {
            app.buttons["library.viewOptions"].tap()
            app.buttons[sort].tap()
            app.buttons["library.options.done"].tap()
            let tiles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "library.movie."))
            tiles.element(boundBy: 0).press(forDuration: 1)
            XCTAssertFalse(app.buttons["library.arrange.done"].exists)
            XCTAssertTrue(app.tabBars.buttons["Library"].exists)
            if app.navigationBars["Movie"].exists {
                app.navigationBars["Movie"].buttons.element(boundBy: 0).tap()
            }
        }
    }

    func testLibrarySearchAndViewingDiaryPersistAcrossTabs() {
        launch()
        let query = app.textFields["Search this library"]
        query.tap()
        query.typeText("no matching title")
        XCTAssertFalse(app.buttons["library.movie.arrival-2016"].exists)
        app.buttons["Clear search"].tap()
        query.typeText("Arrival")
        let arrival = app.buttons["library.movie.arrival-2016"]
        XCTAssertTrue(arrival.waitForExistence(timeout: 5))
        arrival.tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))

        let watched = app.switches["Watched"]
        reveal(watched)
        XCTAssertEqual(watched.value as? String, "1")
        watched.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertTrue(watched.waitForExistence(timeout: 3))
        XCTAssertEqual(watched.value as? String, "0")
        watched.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        reveal(app.buttons["Rate 4 of 5 stars"])
        app.buttons["Rate 4 of 5 stars"].tap()
        XCTAssertTrue(app.staticTexts["4 of 5 stars"].exists)
        app.buttons["Clear rating"].tap()
        XCTAssertTrue(app.staticTexts["Not rated"].exists)
        app.buttons["Rate 3 of 5 stars"].tap()
        XCTAssertTrue(app.staticTexts["3 of 5 stars"].exists)

        app.tabBars.buttons["Search"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Arrival")
        app.buttons["search.movie.arrival-2016"].tap()
        reveal(app.staticTexts["3 of 5 stars"])
        XCTAssertTrue(app.staticTexts["3 of 5 stars"].exists)
    }

    func testSearchNoResultsAndProfileInDarkAppearance() {
        launch(dark: true)
        app.tabBars.buttons["Search"].tap()
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("no matching title")
        XCTAssertTrue(app.descendants(matching: .any)["search.empty"].firstMatch.waitForExistence(timeout: 5))
        // Native searchable clear restores the catalog without changing tabs.
        search.buttons.firstMatch.tap()
        search.typeText("1927")
        let metropolis = app.buttons["search.movie.metropolis-1927"]
        XCTAssertTrue(metropolis.waitForExistence(timeout: 5))
        metropolis.tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
        reveal(app.staticTexts["Not rated"])
        XCTAssertTrue(app.staticTexts["Not rated"].exists)

        app.tabBars.buttons["Profile"].tap()
        XCTAssertTrue(app.staticTexts["Demo account"].waitForExistence(timeout: 5))
        reveal(app.staticTexts["All content is local sample data. No account is connected."])
        XCTAssertTrue(app.staticTexts["All content is local sample data. No account is connected."].exists)
    }


    func testDensityMenuAndPinchShareStateAndKeepNavigationUsable() {
        launch()
        let menu = app.buttons["library.viewOptions"]
        XCTAssertEqual(menu.value as? String, "3")
        zoom("Zoom In")
        XCTAssertEqual(menu.value as? String, "2")
        for _ in 0..<3 { zoom("Zoom Out") }
        XCTAssertEqual(menu.value as? String, "5")
        let scroll = app.scrollViews["library.scroll"]
        scroll.pinch(withScale: 2, velocity: 1)
        XCTAssertTrue(app.navigationBars["Movie"].exists == false)
        XCTAssertNotEqual(menu.value as? String, "5")
        zoom("Zoom Out")
        XCTAssertTrue(menu.exists)
        app.buttons["library.movie.arrival-2016"].tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
    }


    func testViewOptionsStayOpenForSortFormatClearAndRepeatedZoom() {
        launch()
        let menu = app.buttons["library.viewOptions"]
        menu.tap()
        app.buttons["Title Z–A"].tap()
        XCTAssertTrue(app.buttons["Title A–Z"].isHittable)
        app.buttons["Formats"].tap()
        app.buttons["DVD"].tap()
        app.buttons["VHS"].tap()
        app.buttons["library.options.clearFilters"].tap()
        XCTAssertTrue(app.buttons["DVD"].isHittable)
        app.buttons["library.options.done"].tap()
        menu.tap()
        app.buttons["View Options"].tap()
        app.buttons["Zoom Out"].tap()
        XCTAssertTrue(app.buttons["Zoom In"].isHittable)
        app.buttons["Zoom Out"].tap()
        XCTAssertTrue(app.staticTexts["5 posters per row"].exists)
        app.buttons["library.options.done"].tap()
        XCTAssertTrue(menu.isHittable)
        XCTAssertEqual(menu.value as? String, "5")
    }

    func testAccessibilityTextKeepsTwoColumns() {
        launch(dark: true, accessibilityText: true)
        let menu = app.buttons["library.viewOptions"]
        XCTAssertEqual(menu.value as? String, "2")
        menu.tap()
        app.buttons["View Options"].tap()
        XCTAssertFalse(app.buttons["Zoom In"].isEnabled)
        XCTAssertFalse(app.buttons["Zoom Out"].isEnabled)
    }

}

@MainActor final class AuthFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var preferencesSuite = ""
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        preferencesSuite = "shogun-ui-\(UUID().uuidString)"
    }
    private func launch(dark: Bool = false, large: Bool = false, extra: [String] = [], selectEmailForm: Bool = true) {
        app.launchEnvironment["SHOGUN_UI_PREFERENCES_SUITE"] = preferencesSuite
        app.launchArguments = ["-shogun-auth-ui"] + extra
        if dark { app.launchArguments += ["-AppleInterfaceStyle", "Dark"] }
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launch(); XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 10))
        if selectEmailForm { selectEmail() }
    }
    private func selectEmail() {
        if !app.textFields["auth.email"].exists {
            let email = app.buttons["auth.emailMethod"]
            reveal(email)
            email.tap()
        }
        XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 5))
    }
    private func goBackToProfile() {
        if #available(iOS 26.0, *) {
            app.navigationBars.buttons["Back"].tap()
        } else {
            app.navigationBars.buttons["Profile"].tap()
        }
    }

    private func selectProfileMore() {
        let more = app.buttons["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        reveal(more)
        more.tap()
    }

    private func reveal(_ element: XCUIElement) {
        for _ in 0..<8 { if element.isHittable { return }; app.swipeUp() }
        XCTAssertTrue(element.isHittable)
    }
    private func fill(_ password: String) {
        let email = app.textFields["auth.email"]; email.tap(); email.typeText("owner@shogun.test")
        let field = app.secureTextFields["auth.password"]; field.tap(); field.typeText(password)
    }
    func testRequiredUsernameRecoversFromLoadAndClaimFailures() {
        launch(extra: ["-username-setup-ui", "-profile-artwork-ui"])
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.staticTexts["Username setup is unavailable"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["library.selector"].exists)
        app.buttons["Try again"].tap()

        let username = app.textFields["username.field"]
        XCTAssertTrue(username.waitForExistence(timeout: 5))
        let save = app.buttons["Save username"]
        XCTAssertFalse(save.isEnabled)
        username.tap()
        username.typeText("fixture_fan")
        save.tap()
        XCTAssertTrue(app.staticTexts["Use 3–24 letters, numbers, or underscores."].waitForExistence(timeout: 5))
        save.tap()
        XCTAssertTrue(app.staticTexts["That username is taken. Try another."].waitForExistence(timeout: 5))

        app.buttons["Generate a username"].tap()
        XCTAssertTrue(app.staticTexts["Username saved"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["@fixture_fan"].exists)
        app.buttons["Continue to Library"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Profile"].tap()
        XCTAssertTrue(app.staticTexts["profile.username"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["profile.username"].label, "@fixture_fan")
    }

    func testUnownedRewatchesUseThreeColumnGridAndShareCover() {
        launch()
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Profile"].tap()

        let logViewing = app.buttons["viewing.add"]
        XCTAssertTrue(logViewing.waitForExistence(timeout: 5))
        for count in 1...3 {
            logViewing.tap()
            let query = app.searchFields["Search movies"]
            XCTAssertTrue(query.waitForExistence(timeout: 5))
            query.tap()
            query.typeText(count == 3 ? "Star Wars" : "Arrival")
            let film = app.buttons[count == 3 ? "viewing.result.11" : "viewing.result.329865"]
            XCTAssertTrue(film.waitForExistence(timeout: 5))
            film.tap()
            XCTAssertTrue(app.descendants(matching: .any)["viewing.date"].firstMatch.exists)
            app.buttons["viewing.save"].tap()
            let entries = app.descendants(matching: .any).matching(identifier: "viewing.entry")
            XCTAssertTrue(entries.firstMatch.waitForExistence(timeout: 10))
            XCTAssertEqual(entries.count, count)
        }
        let layout = app.buttons["viewing.toggleLayout"]
        XCTAssertEqual(layout.label, "Show as grid")
        layout.tap()
        XCTAssertEqual(layout.label, "Show as list")
        let gridEntries = app.descendants(matching: .any).matching(identifier: "viewing.entry")
        XCTAssertEqual(gridEntries.count, 3)
        let firstRow = (0..<3).map { gridEntries.element(boundBy: $0).frame }
        XCTAssertEqual(firstRow[0].minY, firstRow[1].minY, accuracy: 1)
        XCTAssertEqual(firstRow[1].minY, firstRow[2].minY, accuracy: 1)
        XCTAssertLessThan(firstRow[0].minX, firstRow[1].minX)
        XCTAssertLessThan(firstRow[1].minX, firstRow[2].minX)
        let grid = XCTAttachment(screenshot: app.screenshot())
        grid.name = "Watched timeline in grid view"
        grid.lifetime = .keepAlways
        add(grid)
        gridEntries.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Star Wars"].waitForExistence(timeout: 5))
        goBackToProfile()
        gridEntries.element(boundBy: 1).press(forDuration: 1)
        let editViewing = app.buttons["Edit Viewing"]
        XCTAssertTrue(editViewing.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Change cover"].exists)
        XCTAssertEqual(app.staticTexts["viewing.actions.title"].label, "Arrival")
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Watched viewing actions bottom sheet"
        preview.lifetime = .keepAlways
        add(preview)
        editViewing.tap()
        let editor = app.navigationBars["Edit viewing"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Arrival"].exists)
        editor.buttons["Cancel"].tap()
        if !layout.isHittable { app.swipeDown() }
        XCTAssertTrue(layout.isHittable, app.debugDescription)
        layout.tap()
        XCTAssertEqual(layout.label, "Show as grid")
        let entries = app.descendants(matching: .any).matching(identifier: "viewing.entry")
        let trailingEdge = entries.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
        trailingEdge.press(forDuration: 1)
        XCTAssertTrue(editViewing.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Change cover"].exists)
        XCTAssertEqual(app.staticTexts["viewing.actions.title"].label, "Star Wars")
        editViewing.tap()
        app.buttons["viewing.rating"].tap()
        app.buttons["3 stars"].tap()
        app.buttons["viewing.save"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "3 of 5 stars"))
            .firstMatch.waitForExistence(timeout: 5)
            || entries.firstMatch.label.contains("3 of 5 stars"))
        entries.firstMatch.press(forDuration: 1)
        app.buttons["Edit Viewing"].tap()
        app.buttons["viewing.delete"].tap()
        app.sheets.buttons["Delete viewing"].tap()
        let twoViewings = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in entries.count == 2 }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [twoViewings], timeout: 5), .completed)
        entries.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
        let poster = app.descendants(matching: .any)["Poster for Arrival"].firstMatch
        XCTAssertTrue(poster.exists)
        let director = app.descendants(matching: .any)["movie.director"].firstMatch
        reveal(director)
        XCTAssertEqual(director.value as? String, "Denis Villeneuve")
        XCTAssertTrue(app.descendants(matching: .any)["movie.runtime"].firstMatch.exists)
        let actions = app.buttons["movie.actions"]
        actions.tap()
        app.buttons["movie.changeCover"].tap()
        let alternateCover = app.buttons["cover.option.0"]
        XCTAssertTrue(alternateCover.waitForExistence(timeout: 5))
        alternateCover.tap()
        app.buttons["cover.save"].tap()
        XCTAssertTrue(actions.waitForExistence(timeout: 5))
        goBackToProfile()
        entries.firstMatch.tap()
        actions.tap()
        app.buttons["movie.changeCover"].tap()
        XCTAssertTrue(alternateCover.waitForExistence(timeout: 5))
        XCTAssertTrue(alternateCover.isSelected)
        app.navigationBars.buttons["Cancel"].tap()
        app.tabBars.buttons["Library"].tap()
        XCTAssertTrue(app.staticTexts["No movies yet"].waitForExistence(timeout: 5))
    }

    func testOwnedFilmShowsWatchHistoryOnMovieDetails() {
        launch(extra: ["-cover-owned"])
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Profile"].tap()
        app.buttons["viewing.add"].tap()
        let query = app.searchFields["Search movies"]
        XCTAssertTrue(query.waitForExistence(timeout: 5))
        query.tap()
        query.typeText("Arrival")
        let film = app.buttons["viewing.library.30000000-0000-0000-0000-000000000001"]
        XCTAssertTrue(film.waitForExistence(timeout: 5))
        film.tap()
        app.buttons["viewing.rating"].tap()
        app.buttons["4 stars"].tap()
        app.buttons["viewing.save"].tap()
        let entry = app.descendants(matching: .any)["viewing.entry"].firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        app.tabBars.buttons["Library"].tap()
        app.buttons["library.movie.30000000-0000-0000-0000-000000000001"].tap()
        let history = app.staticTexts["Watch history"]
        reveal(history)
        XCTAssertTrue(history.exists)
        XCTAssertTrue(app.staticTexts["4 of 5 stars"].exists)
    }

    func testPersonalRatingPrefillsViewingForOwnedMovie() {
        launch(extra: ["-cover-owned"])
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        let movie = app.buttons["library.movie.30000000-0000-0000-0000-000000000001"]
        XCTAssertTrue(movie.waitForExistence(timeout: 10))
        movie.tap()
        let rate = app.buttons["Rate 3 of 5 stars"]
        reveal(rate)
        rate.tap()
        let saveDiary = app.buttons["collection.saveDiary"]
        reveal(saveDiary)
        XCTAssertTrue(saveDiary.exists)
        saveDiary.tap()
        let diarySaved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: saveDiary)
        XCTAssertEqual(XCTWaiter.wait(for: [diarySaved], timeout: 5), .completed)

        app.tabBars.buttons["Profile"].tap()
        let logViewing = app.buttons["viewing.add"]
        XCTAssertTrue(logViewing.waitForExistence(timeout: 5))
        logViewing.tap()
        let query = app.searchFields["Search movies"]
        XCTAssertTrue(query.waitForExistence(timeout: 5))
        query.tap()
        query.typeText("Arrival")
        let film = app.buttons["viewing.library.30000000-0000-0000-0000-000000000001"]
        XCTAssertTrue(film.waitForExistence(timeout: 5))
        film.tap()
        // Do not touch the rating picker: saving should persist the inherited three stars.
        app.buttons["viewing.save"].tap()
        let entry = app.descendants(matching: .any)["viewing.entry"].firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        XCTAssertTrue(entry.label.contains("3 of 5 stars") || entry.staticTexts["3 of 5 stars"].exists)
    }

    func testLongProfileDisplayNameWrapsAtLargestAccessibilitySize() {
        let name = "Alexandra Montgomery collects international cinema and classic movies with friends"
        app.launchEnvironment["SHOGUN_UI_PROFILE_DISPLAY_NAME"] = name
        launch(large: true, extra: ["-profile-artwork-ui"])
        // The keyboard can cover the sign-in button at this text size.
        fill("valid-password\n")
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Profile"].tap()

        let displayName = app.staticTexts[name]
        XCTAssertTrue(displayName.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(displayName.frame.height, 115, "The display name should occupy multiple lines")
        XCTAssertGreaterThanOrEqual(displayName.frame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(displayName.frame.maxX, app.frame.maxX)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Long profile display name at maximum Dynamic Type"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testProfileArtworkCanBeReframedAndRemoved() {
        launch(extra: ["-profile-artwork-ui"])
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Profile"].tap()
        XCTAssertTrue(app.staticTexts["Artwork Fixture"].waitForExistence(timeout: 10))

        let edit = app.buttons["Edit profile"]
        edit.tap()
        app.buttons["Edit banner"].tap()
        app.buttons["Adjust framing"].tap()
        XCTAssertTrue(app.navigationBars["Adjust banner"].waitForExistence(timeout: 5))
        app.buttons["Apply"].tap()
        XCTAssertTrue(app.navigationBars["Edit Profile"].waitForExistence(timeout: 5))

        app.buttons["Edit profile photo"].tap()
        app.buttons["Remove photo"].tap()
        app.buttons["Edit profile photo"].tap()
        XCTAssertTrue(app.buttons["Choose photo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Remove photo"].exists)
        // Dismiss the photo menu by tapping the navigation bar outside it.
        app.navigationBars["Edit Profile"].staticTexts["Edit Profile"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        edit.tap()
        app.buttons["Edit profile photo"].tap()
        XCTAssertTrue(app.buttons["Choose photo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Remove photo"].exists)
    }

    func testEmailMethodRevealsSignInAndProgressiveSignup() {
        launch(extra: ["-shogun-auth-apple", "-shogun-auth-google"], selectEmailForm: false)
        let emailMethod = app.buttons["auth.emailMethod"]
        let apple = app.buttons["auth.apple"]
        let google = app.buttons["auth.google"]
        XCTAssertFalse(app.textFields["auth.email"].exists)
        XCTAssertFalse(app.buttons["auth.submit"].exists)
        XCTAssertEqual(emailMethod.label, "Sign in with email")
        XCTAssertEqual(emailMethod.frame.width, apple.frame.width, accuracy: 1)
        XCTAssertEqual(emailMethod.frame.midY, google.frame.midY, accuracy: 1)
        XCTAssertGreaterThan(emailMethod.frame.minX, google.frame.maxX)
        let choices = XCTAttachment(screenshot: app.screenshot())
        choices.name = "Apple Google and email method choices"
        choices.lifetime = .keepAlways
        add(choices)
        selectEmail()
        XCTAssertTrue(app.secureTextFields["auth.password"].exists)
        XCTAssertTrue(app.buttons["auth.submit"].exists)
        app.terminate()
        launch(extra: ["-shogun-auth-apple", "-shogun-auth-google"], selectEmailForm: false)
        app.buttons["auth.createAccount"].tap()
        XCTAssertEqual(emailMethod.label, "Sign up with email")
        XCTAssertFalse(app.textFields["auth.email"].exists)
        XCTAssertFalse(app.buttons["auth.submit"].exists)
        selectEmail()
        XCTAssertFalse(app.secureTextFields["auth.password"].exists)
        app.textFields["auth.email"].tap()
        app.textFields["auth.email"].typeText("new@shogun.test")
        XCTAssertTrue(app.secureTextFields["auth.password"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["auth.confirmPassword"].exists)
    }
    func testEmailMethodAndRecoveryInDarkLargeText() {
        launch(dark: true, large: true, extra: ["-shogun-auth-apple", "-shogun-auth-google"], selectEmailForm: false)
        let emailMethod = app.buttons["auth.emailMethod"]
        reveal(emailMethod)
        XCTAssertTrue(emailMethod.isHittable)
        XCTAssertFalse(app.textFields["auth.email"].exists)
        let choices = XCTAttachment(screenshot: app.screenshot())
        choices.name = "Email method choice dark accessibility text"
        choices.lifetime = .keepAlways
        add(choices)
        selectEmail()
        let forgot = app.buttons["auth.forgotPassword"]
        reveal(forgot)
        forgot.tap()
        XCTAssertTrue(app.textFields["auth.email"].exists)
        XCTAssertFalse(emailMethod.exists)
        XCTAssertFalse(app.buttons["auth.apple"].exists)
        XCTAssertFalse(app.buttons["auth.google"].exists)
        XCTAssertEqual(app.buttons["auth.submit"].label, "Send reset link")
    }
    func testLibraryPreferencesSurviveAppRelaunch() {
        launch()
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        let menu = app.buttons["library.viewOptions"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertEqual(menu.value as? String, "3")
        app.scrollViews["library.scroll"].pinch(withScale: 2, velocity: 1)
        let savedDensity = menu.value as? String
        XCTAssertNotNil(savedDensity)
        XCTAssertNotEqual(savedDensity, "3")
        menu.tap()
        app.buttons["Title Z–A"].tap()
        app.buttons["Formats"].tap()
        app.buttons["DVD"].tap()
        app.buttons["library.options.done"].tap()
        let query = app.textFields["Search this library"]
        query.tap()
        query.typeText("temporary search")

        app.terminate()
        launch()
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertEqual(menu.value as? String, savedDensity)
        XCTAssertEqual(query.value as? String, "Search this library")
        XCTAssertTrue(app.buttons["Clear filters"].exists)
        XCTAssertTrue(app.staticTexts["DVD"].exists)
        menu.tap()
        let restoredSort = XCTAttachment(screenshot: app.screenshot())
        restoredSort.name = "Restored Library sort after relaunch"
        restoredSort.lifetime = .keepAlways
        add(restoredSort)
        app.buttons["library.options.done"].tap()
    }

    func testApplePasswordFallbackInDarkLargeText() {
        launch(
            dark: true, large: true,
            extra: [
                "-shogun-auth-google", "-shogun-auth-apple-linked", "-shogun-auth-apple-deletion",
            ])
        reveal(app.buttons["auth.google"])
        app.buttons["auth.google"].tap()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        reveal(app.buttons["auth.deleteAccount"])
        app.buttons["auth.deleteAccount"].tap()
        let fallback = app.buttons["auth.appleDeletionFallback"]
        reveal(fallback)
        fallback.tap()
        let notice = app.staticTexts["auth.appleDeletionFallbackNotice"]
        revealForm(notice)
        XCTAssertTrue(notice.exists)
        let password = app.secureTextFields["auth.deletePassword"]
        // The password row is above the fallback notice and may be offscreen.
        if !password.exists { app.swipeDown() }
        revealForm(password, forTyping: true)
        password.tap()
        password.typeText("valid-password\n")
        let remove = app.buttons["auth.requestDeletion"]
        reveal(remove)
        XCTAssertTrue(remove.isEnabled)
        remove.tap()
        app.buttons["Delete permanently"].tap()
        XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 5))
        XCTAssertTrue(
            app.staticTexts.containing(
                NSPredicate(format: "label CONTAINS %@", "Remove Shogun from Sign in with Apple")
            ).firstMatch.exists)
    }
    func testAppleDeletionPrefersNativeConfirmation() {
        launch(extra: [
            "-shogun-auth-google", "-shogun-auth-apple-linked", "-shogun-auth-apple-deletion",
        ])
        app.buttons["auth.google"].tap()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        reveal(app.buttons["auth.deleteAccount"])
        app.buttons["auth.deleteAccount"].tap()
        XCTAssertTrue(app.staticTexts["auth.deleteAppleIdentity"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.secureTextFields["auth.deletePassword"].exists)
        XCTAssertFalse(app.buttons["Use password instead"].exists)
        app.buttons["auth.requestDeletion"].tap()
        app.buttons["Keep account"].tap()
        XCTAssertTrue(app.buttons["auth.requestDeletion"].exists)
        app.buttons["auth.requestDeletion"].tap()
        app.buttons["Delete permanently"].tap()
        XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 5))
    }
    func testAppleIdentityLinkingRequiresConfirmationAndKeepsCurrentAccount() {
        verifyAppleIdentityLinking()
    }
    func testAppleIdentityLinkingInDarkLargeText() {
        verifyAppleIdentityLinking(dark: true, large: true)
    }
    private func verifyAppleIdentityLinking(dark: Bool = false, large: Bool = false) {
        launch(
            dark: dark, large: large, extra: ["-shogun-auth-google", "-shogun-auth-apple-linking"])
        app.buttons["auth.google"].tap()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        let accountEmail = app.staticTexts["auth.accountEmail"]
        XCTAssertTrue(accountEmail.waitForExistence(timeout: 5))
        let email = accountEmail.label
        let connect = app.buttons["auth.connectApple"]
        reveal(connect)
        connect.tap()
        app.buttons["Cancel"].tap()
        XCTAssertFalse(app.staticTexts["auth.appleConnected"].exists)
        connect.tap()
        app.buttons["Continue with Apple"].tap()
        XCTAssertTrue(app.staticTexts["auth.appleConnected"].waitForExistence(timeout: 5))
        XCTAssertFalse(connect.exists)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Apple connected to existing Shogun account"
        preview.lifetime = .keepAlways
        add(preview)
        for _ in 0..<8 {
            if accountEmail.exists { break }
            app.swipeDown()
        }
        XCTAssertTrue(accountEmail.waitForExistence(timeout: 5))
        XCTAssertEqual(accountEmail.label, email)
    }
    func testAppleLayoutPreviewIsDisabledOnSignInAndSignup() {
        launch(extra: ["-shogun-auth-apple-preview", "-shogun-auth-google"])
        let apple = app.buttons["auth.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 5))
        XCTAssertFalse(apple.isEnabled)
        XCTAssertTrue(app.buttons["auth.google"].isEnabled)
        reveal(app.buttons["auth.createAccount"])
        app.buttons["auth.createAccount"].tap()
        XCTAssertTrue(apple.exists)
        XCTAssertFalse(apple.isEnabled)
        XCTAssertTrue(app.buttons["auth.google"].isEnabled)
        reveal(apple)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Dev layout with disabled Apple sign-in"
        preview.lifetime = .keepAlways
        add(preview)
    }
    func testAppleButtonSignsInFromSignupAndReturnsAfterSignOut() {
        launch(extra: [
            "-shogun-auth-apple", "-shogun-auth-google", "-AppleInterfaceStyle", "Light",
        ])
        let apple = app.buttons["auth.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["auth.emailDivider"].label, "Or log in with")
        XCTAssertLessThan(apple.frame.maxY, app.staticTexts["auth.emailDivider"].frame.minY)
        XCTAssertLessThan(app.staticTexts["auth.emailDivider"].frame.maxY, app.textFields["auth.email"].frame.minY)
        reveal(app.buttons["auth.createAccount"])
        app.buttons["auth.createAccount"].tap()
        XCTAssertEqual(app.staticTexts["auth.emailDivider"].label, "Or sign up with")
        XCTAssertFalse(app.secureTextFields["auth.password"].exists)
        reveal(apple)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Apple and Google sign-in light"
        preview.lifetime = .keepAlways
        add(preview)
        apple.tap()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        reveal(app.buttons["auth.signOut"])
        app.buttons["auth.signOut"].tap()
        XCTAssertTrue(apple.waitForExistence(timeout: 5))
        selectEmail()
        reveal(app.buttons["auth.forgotPassword"])
        app.buttons["auth.forgotPassword"].tap()
        XCTAssertFalse(apple.exists)
    }
    func testAppleButtonIsReachableInDarkLargeText() {
        launch(dark: true, large: true, extra: ["-shogun-auth-apple", "-shogun-auth-google"])
        let apple = app.buttons["auth.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 5))
        reveal(apple)
        XCTAssertTrue(apple.isHittable)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Apple and Google sign-in dark large text"
        preview.lifetime = .keepAlways
        add(preview)
    }
    func testGoogleButtonSignsInAndSignOutReturnsToForm() {
        launch(extra: ["-shogun-auth-google", "-AppleInterfaceStyle", "Light"])
        let google = app.buttons["auth.google"]
        XCTAssertTrue(google.waitForExistence(timeout: 5))
        app.buttons["auth.createAccount"].tap()
        XCTAssertEqual(app.buttons["auth.submit"].label, "Create with Email")
        XCTAssertTrue(google.exists)
        reveal(google)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Google sign-in light"
        preview.lifetime = .keepAlways
        add(preview)
        google.tap()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        XCTAssertEqual(app.staticTexts["auth.accountEmail"].label, "owner@shogun.test")
        reveal(app.buttons["auth.signOut"])
        app.buttons["auth.signOut"].tap()
        XCTAssertTrue(google.waitForExistence(timeout: 5))
    }
    func testGoogleButtonIsReachableInDarkLargeText() {
        launch(dark: true, large: true, extra: ["-shogun-auth-google"])
        let google = app.buttons["auth.google"]
        XCTAssertTrue(google.waitForExistence(timeout: 5))
        reveal(google)
        XCTAssertEqual(google.label, "Sign in with Google")
        XCTAssertEqual(app.staticTexts["auth.emailDivider"].label, "Or log in with")
        XCTAssertTrue(google.isHittable)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Google sign-in dark large text"
        preview.lifetime = .keepAlways
        add(preview)
    }
    func testSignInFailureSuccessAndSignOut() {
        launch(); XCTAssertTrue(app.descendants(matching: .any)["auth.brand"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["auth.emailDivider"].exists)
        XCTAssertFalse(app.buttons["auth.demo"].exists)
        XCTAssertFalse(app.staticTexts["Your movies.\nYour collection."].exists)
        fill("invalid-password"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.staticTexts["auth.error"].waitForExistence(timeout: 5))
        let field = app.secureTextFields["auth.password"]; field.tap(); field.typeText("valid-password"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        let declinePasswordSave = app.buttons["Not Now"]
        if declinePasswordSave.waitForExistence(timeout: 2) { declinePasswordSave.tap() }
        let profile = app.tabBars.buttons["Profile"]
        let profileReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: profile)
        XCTAssertEqual(XCTWaiter.wait(for: [profileReady], timeout: 5), .completed)
        profile.tap()
        selectProfileMore()
        XCTAssertTrue(app.staticTexts["auth.accountEmail"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["auth.accountEmail"].label, "owner@shogun.test")
        reveal(app.buttons["auth.signOut"]); app.buttons["auth.signOut"].tap(); XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 5))
    }
    func testCreateAccountRevealsPasswordsAfterValidEmail() {
        launch(extra: ["-shogun-auth-google", "-AppleInterfaceStyle", "Light"])
        app.buttons["auth.createAccount"].tap()
        XCTAssertFalse(app.secureTextFields["auth.password"].exists)
        XCTAssertFalse(app.secureTextFields["auth.confirmPassword"].exists)
        XCTAssertTrue(app.buttons["auth.google"].exists)
        app.buttons["auth.submit"].tap()
        XCTAssertEqual(app.staticTexts["auth.validation"].label, "Enter a valid email address.")
        let email = app.textFields["auth.email"]
        email.tap()
        email.typeText("not-an-email")
        XCTAssertFalse(app.secureTextFields["auth.password"].exists)
        email.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12))
        email.typeText("owner@shogun.test")
        XCTAssertTrue(app.secureTextFields["auth.password"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["auth.confirmPassword"].exists)
        reveal(app.buttons["auth.backToSignIn"])
        app.buttons["auth.backToSignIn"].tap()
        XCTAssertTrue(app.secureTextFields["auth.password"].exists)
        XCTAssertFalse(app.secureTextFields["auth.confirmPassword"].exists)
    }
    func testCreateAccountConfirmationAndRecovery() {
        launch(dark: true); let create = app.buttons["auth.createAccount"]; reveal(create);
        create.tap()
        fill("new-password")
        app.buttons["auth.submit"].tap();
        XCTAssertTrue(app.staticTexts["auth.validation"].waitForExistence(timeout: 5))
        let confirm = app.secureTextFields["auth.confirmPassword"]; reveal(confirm); confirm.tap();
        confirm.typeText("new-password")
        app.buttons["auth.submit"].tap();
        XCTAssertTrue(app.staticTexts["auth.message"].waitForExistence(timeout: 5))
        let back = app.buttons["auth.backToSignIn"]; reveal(back); back.tap()
        app.buttons["auth.forgotPassword"].tap(); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.staticTexts["auth.message"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["auth.message"].label.contains("If this email"))
    }
    func testCancellationAndBackNavigation() {
        launch(); fill("slow-password"); app.buttons["auth.submit"].tap()
        let cancel = app.buttons["auth.cancel"]; XCTAssertTrue(cancel.waitForExistence(timeout: 5)); reveal(cancel); cancel.tap()
        XCTAssertTrue(app.buttons["auth.submit"].waitForExistence(timeout: 5)); XCTAssertFalse(app.staticTexts["auth.accountEmail"].exists)
        let create = app.buttons["auth.createAccount"]; reveal(create); create.tap()
        let back = app.buttons["auth.backToSignIn"]; reveal(back); back.tap()
        XCTAssertTrue(app.buttons["auth.forgotPassword"].waitForExistence(timeout: 5))
    }
#if SHOGUN_LIVE_AUTH
    func testLiveLocalSignInRelaunchAndSignOut() {
        app.launchArguments = []; app.launch()
        XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 15))
        selectEmail()
        fill("Shogun-local-only-25!"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 10))
        app.terminate(); app.launch()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        XCTAssertEqual(app.staticTexts["auth.accountEmail"].label, "owner@shogun.test")
        reveal(app.buttons["auth.signOut"]); app.buttons["auth.signOut"].tap(); XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 10))
    }
#endif
    func testGoogleAccountDeletionNeedsConfirmationWithoutPassword() {
        launch(extra: ["-shogun-auth-google"])
        app.buttons["auth.google"].tap()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        reveal(app.buttons["auth.deleteAccount"])
        app.buttons["auth.deleteAccount"].tap()
        XCTAssertTrue(app.staticTexts["auth.deleteGoogleIdentity"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.secureTextFields["auth.deletePassword"].exists)
        let request = app.buttons["auth.requestDeletion"]
        reveal(request); request.tap()
        app.alerts.buttons["Keep account"].tap()
        XCTAssertTrue(request.exists)
        request.tap()
        app.alerts.buttons["Delete permanently"].tap()
        XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["auth.message"].label.contains("deleted"))
    }
    func testProfileHeaderAndAccountDeletionConfirmation() {
        launch(); fill("valid-password"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        XCTAssertTrue(app.staticTexts["Shogun account"].exists)
        XCTAssertFalse(app.staticTexts["Signed in"].exists)
        XCTAssertEqual(app.staticTexts["auth.accountEmail"].label, "owner@shogun.test")
        let delete = app.buttons["auth.deleteAccount"]; reveal(delete); delete.tap()
        app.navigationBars.buttons["Cancel"].tap(); XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        let password = app.secureTextFields["auth.deletePassword"]; password.tap(); password.typeText("invalid-password\n")
        let request = app.buttons["auth.requestDeletion"]; reveal(request); request.tap()
        app.alerts.buttons["Delete permanently"].tap()
        XCTAssertTrue(app.staticTexts["auth.deleteError"].waitForExistence(timeout: 5))
        password.tap(); password.typeText("valid-password\n"); reveal(request); request.tap()
        app.alerts.buttons["Delete permanently"].tap()
        XCTAssertTrue(app.buttons["auth.emailMethod"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["auth.message"].label.contains("deleted"))
    }
    func testRecoveryPasswordScreen() {
        app.launchArguments = ["-shogun-auth-ui", "-shogun-auth-recovery", "-AppleInterfaceStyle", "Dark"]
        app.launch()
        let password = app.secureTextFields["auth.newPassword"]
        XCTAssertTrue(password.waitForExistence(timeout: 10)); password.tap(); password.typeText("new-password")
        app.buttons["auth.updatePassword"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
    }
    func testLargeTextAndPasswordVisibility() {
        launch(dark: true, large: true)
        let email = app.textFields["auth.email"]
        email.tap(); email.typeText("large-text@example.com\n")
        // Return advances focus and scrolls the password field into view. A screen-wide
        // swipe here can land on the active keyboard and inject an extra character.
        let password = app.secureTextFields["auth.password"]
        let passwordReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: password)
        XCTAssertEqual(XCTWaiter.wait(for: [passwordReady], timeout: 5), .completed)
        password.tap(); password.typeText("visible-test")
        let toggle = app.buttons["auth.password.visibility"]
        let toggleReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [toggleReady], timeout: 5), .completed)
        toggle.tap()
        XCTAssertEqual(app.textFields["auth.password"].value as? String, "visible-test")
        toggle.tap(); XCTAssertTrue(app.secureTextFields["auth.password"].exists)
        toggle.tap() // Switching forms must restore secure entry even after showing a password.
        let create = app.buttons["auth.createAccount"]; reveal(create); create.tap()
        XCTAssertTrue(app.secureTextFields["auth.password"].exists)
        reveal(app.secureTextFields["auth.confirmPassword"])
        XCTAssertFalse(app.buttons["auth.demo"].exists)
    }
    func testCollectionLoadFailureRetryAndNoLibraryCreation() {
        launch(extra: ["-collection-load-error", "-collection-no-libraries"])
        fill("valid-password"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.staticTexts["collection.error"].waitForExistence(timeout: 5))
        app.buttons["collection.refresh"].tap()
        let create = app.buttons["Create personal library"]
        XCTAssertTrue(create.waitForExistence(timeout: 5)); create.tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["No movies yet"].exists)
    }
    func testCollectionFailedCopySaveKeepsFormThenDiaryPersistsAcrossTabs() {
        launch(extra: ["-collection-save-error"])
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["collection.refresh"].exists)
        app.buttons["Add movie"].tap()
        let queryField = app.textFields["addMovie.search"]
        XCTAssertTrue(queryField.waitForExistence(timeout: 5))
        queryField.tap()
        queryField.typeText("Arrival\n")
        let selected = app.buttons["addMovie.result.329865"]
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        selected.tap()
        let quantity = app.buttons["addMovie.quantity.Blu-ray-Increment"]
        revealForm(quantity)
        quantity.tap()
        let saveMovie = app.buttons["addMovie.save"]
        XCTAssertTrue(saveMovie.waitForExistence(timeout: 5))
        saveMovie.tap()
        XCTAssertTrue(app.staticTexts["collection.error"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Add Movie"].exists)
        app.navigationBars.buttons["Save"].tap()
        let film = app.buttons["library.movie.30000000-0000-0000-0000-000000000001"]
        XCTAssertTrue(film.waitForExistence(timeout: 5))
        film.tap()
        let watched = app.switches["Watched"]
        reveal(watched)
        // The switch's label can be hittable while its toggle is at the trailing edge.
        watched.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(watched.value as? String, "1")
        let star = app.buttons["Rate 4 of 5 stars"]
        reveal(star)
        star.tap()
        let save = app.buttons["collection.saveDiary"]
        reveal(save)
        save.tap()
        XCTAssertTrue(app.staticTexts["4 of 5 stars"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Search"].tap()
        let query = app.searchFields["Search movies"]
        query.tap()
        query.typeText("Arrival")
        let result = app.buttons["discovery.movie.329865"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        let owned = app.buttons["discovery.owned"]
        XCTAssertTrue(owned.waitForExistence(timeout: 5))
        reveal(owned)
        owned.tap()
        XCTAssertTrue(app.staticTexts["4 of 5 stars"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        let watchedFilm = app.descendants(matching: .any)
            .matching(identifier: "profile.watched.30000000-0000-0000-0000-000000000001").firstMatch
        XCTAssertTrue(watchedFilm.waitForExistence(timeout: 5), app.debugDescription)
        watchedFilm.tap()
        XCTAssertTrue(app.navigationBars["Movie"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Arrival"].exists)
    }
    private func revealForm(_ element: XCUIElement, forTyping: Bool = false) {
        let safeTop = app.frame.minY + app.frame.height * 0.25
        let safeBottom = app.frame.minY + app.frame.height * 0.7
        for _ in 0..<18 {
            // Hittable fields can still sit under the navigation bar after keyboard dismissal.
            // Bring the control into the form's clear area before tapping or typing.
            if element.isHittable {
                if !forTyping { return }
                let center = element.frame.midY
                if center >= safeTop && center <= safeBottom { return }
            }
            // Shorten the drag near the typing area to avoid overshooting on small screens.
            let target = (safeTop + safeBottom) / 2
            let distance = element.exists ? (element.frame.midY - target) / app.frame.height : 0.3
            let step = max(-0.3, min(0.3, distance))
            let destination = 0.5 - step
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5))
                .press(
                    forDuration: 0.05,
                    thenDragTo: app.coordinate(
                        withNormalizedOffset: CGVector(dx: 0.94, dy: destination)))
        }
        XCTAssertTrue(element.isHittable)
        if forTyping {
            XCTAssertGreaterThanOrEqual(element.frame.midY, safeTop)
            XCTAssertLessThanOrEqual(element.frame.midY, safeBottom)
        }
    }
    func testManualMovieQuantityAndMetadataInDarkLargeText() {
        launch(dark: true, large: true)
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        app.buttons["Add movie"].tap()
        let manual = app.buttons["addMovie.manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        manual.tap()
        let title = app.textFields["addMovie.title"]
        revealForm(title, forTyping: true)
        title.tap()
        title.typeText("Festival Film")
        app.buttons["addMovie.keyboardDone"].tap()
        let director = app.textFields["addMovie.director"]
        revealForm(director, forTyping: true)
        director.tap()
        director.typeText("A Director")
        app.buttons["addMovie.keyboardDone"].tap()
        let synopsis =
            app.textViews["addMovie.synopsis"].exists
            ? app.textViews["addMovie.synopsis"] : app.textFields["addMovie.synopsis"]
        revealForm(synopsis, forTyping: true)
        synopsis.tap()
        synopsis.typeText("A festival story")
        app.buttons["addMovie.keyboardDone"].tap()
        let genres = app.textFields["addMovie.genres"]
        revealForm(genres, forTyping: true)
        genres.tap()
        genres.typeText("Drama, Mystery")
        app.buttons["addMovie.keyboardDone"].tap()
        let increment = app.buttons["addMovie.quantity.Blu-ray-Increment"]
        revealForm(increment)
        increment.tap()
        increment.tap()
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Manual movie dark large text"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.buttons["addMovie.save"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        let film = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Festival Film"))
            .firstMatch
        reveal(film)
        film.tap()
        XCTAssertTrue(app.staticTexts["Festival Film"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["A festival story"].exists)
        let savedDirector = app.descendants(matching: .any).matching(identifier: "movie.director")
            .firstMatch
        XCTAssertEqual(savedDirector.value as? String, "A Director")
        XCTAssertTrue(app.staticTexts["2 copies"].exists)
        app.buttons["movie.actions"].tap()
        app.buttons["movie.updateCount"].tap()
        let decrease = app.buttons["editCopies.Blu-ray-Decrement"]
        revealForm(decrease)
        decrease.tap()
        let dvd = app.buttons["editCopies.DVD-Increment"]
        dvd.tap()
        app.buttons["editCopies.save"].tap()
        XCTAssertTrue(app.staticTexts["DVD · Blu-ray"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["2 copies"].exists)
    }
    func testAddMovieSearchAndDetailsRetryThenCancel() {
        launch(extra: ["-discovery-error", "-discovery-detail-error"])
        fill("valid-password")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        app.buttons["Add movie"].tap()
        let query = app.textFields["addMovie.search"]
        XCTAssertTrue(query.waitForExistence(timeout: 5))
        query.tap()
        // Let the debounced request fail before retrying. Return submits a second
        // request, which can consume the fixture's one-shot failure on slow runners.
        query.typeText("Arrival")
        let retry = app.buttons["Retry search"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        retry.tap()
        let result = app.buttons["addMovie.result.329865"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        let detailRetry = app.buttons["Retry details"]
        reveal(detailRetry)
        detailRetry.tap()
        let save = app.buttons["addMovie.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        let quantity = app.buttons["addMovie.quantity.Blu-ray-Increment"]
        revealForm(quantity)
        quantity.tap()
        let ready = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: save)
        wait(for: [ready], timeout: 5)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Selected provider movie"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.navigationBars.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["No movies yet"].waitForExistence(timeout: 5))

    }
    func testCollectionDefaultAndCreateLibrary() {
        launch(); fill("valid-password"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        let timeline = app.staticTexts["Timeline"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 5))
        let watched = app.buttons["Watched"]
        let watchedGap = timeline.frame.minY - watched.frame.maxY

        selectProfileMore()
        let libraries = app.staticTexts["Libraries"]
        XCTAssertTrue(libraries.waitForExistence(timeout: 5))
        let moreGap = libraries.frame.minY - app.buttons["More"].frame.maxY
        XCTAssertEqual(watchedGap, moreGap, accuracy: 2)
        XCTAssertFalse(app.staticTexts["Movie information"].exists)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Compact profile - light"
        preview.lifetime = .keepAlways
        add(preview)
        app.buttons["About & credits"].tap()
        XCTAssertTrue(app.staticTexts["This product uses the TMDB API but is not endorsed or certified by TMDB."].waitForExistence(timeout: 5))
        goBackToProfile()
        app.buttons["profile.manageLibraries"].tap()
        let personal = app.buttons["profile.defaultLibrary.20000000-0000-0000-0000-000000000001"]
        personal.tap()
        XCTAssertTrue(personal.waitForExistence(timeout: 5))
        let selected = NSPredicate(format: "value == %@", "Default library")
        expectation(for: selected, evaluatedWith: personal)
        waitForExpectations(timeout: 5)
        let create = app.buttons["Create library"]; reveal(create); create.tap()
        let name = app.textFields["collection.libraryName"]; name.tap(); name.typeText("Family films")
        app.navigationBars.buttons["Create"].tap()
        XCTAssertTrue(app.buttons["Family films"].waitForExistence(timeout: 5))
        app.buttons["Family films"].tap()
        expectation(for: selected, evaluatedWith: app.buttons["Family films"])
        waitForExpectations(timeout: 5)
        goBackToProfile()
        XCTAssertTrue(app.otherElements.containing(.staticText, identifier: "Family films").firstMatch.waitForExistence(timeout: 5))
        app.buttons["profile.manageLibraries"].tap()
        XCTAssertEqual(personal.value as? String, "Select as default")
        XCTAssertEqual(app.buttons["Family films"].value as? String, "Default library")
        goBackToProfile()
        app.buttons["profile.openLibrary.20000000-0000-0000-0000-000000000001"].tap()
        let librarySelector = app.buttons["library.selector"]
        XCTAssertTrue(librarySelector.waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Library"].isSelected)
        XCTAssertTrue(librarySelector.label.contains("My Library"))
        app.tabBars.buttons["Profile"].tap()
        app.buttons["profile.manageLibraries"].tap()
        XCTAssertEqual(app.buttons["Family films"].value as? String, "Default library")
    }

    func testProfileLibraryManagementInDarkLargeText() {
        launch(dark: true, large: true)
        fill("valid-password")
        // Submit with the password keyboard instead of scrolling beneath it.
        app.keyboards.buttons["Go"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        selectProfileMore()
        XCTAssertEqual(app.staticTexts["auth.accountEmail"].label, "owner@shogun.test")
        XCTAssertFalse(app.staticTexts["Movie information"].exists)
        let profile = XCTAttachment(screenshot: app.screenshot())
        profile.name = "Compact profile - dark large text"
        profile.lifetime = .keepAlways
        add(profile)
        let manage = app.buttons["profile.manageLibraries"]
        reveal(manage)
        manage.tap()
        let personal = app.buttons["profile.defaultLibrary.20000000-0000-0000-0000-000000000001"]
        XCTAssertTrue(personal.waitForExistence(timeout: 5))
        reveal(personal)
        personal.tap()
        expectation(for: NSPredicate(format: "value == %@", "Default library"), evaluatedWith: personal)
        waitForExpectations(timeout: 5)
        let picker = XCTAttachment(screenshot: app.screenshot())
        picker.name = "Default library picker - dark large text"
        picker.lifetime = .keepAlways
        add(picker)
    }

    func testLiveDiscoveryBlankSearchPaginationAndDetails() {
        launch(dark: true, large: true); fill("valid-password"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Search"].tap()
        let field = app.searchFields["Search movies"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["discovery.movie.329865"].exists)
        XCTAssertFalse(app.staticTexts["discovery.empty"].exists)
        field.tap()
        field.typeText("Arrival\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        let arrival = app.buttons["discovery.movie.329865"]
        XCTAssertTrue(arrival.waitForExistence(timeout: 5))
        let more = app.buttons["discovery.more"]; reveal(more); more.tap()
        XCTAssertTrue(app.buttons["discovery.movie.11"].waitForExistence(timeout: 5))
        reveal(arrival); arrival.tap()
        XCTAssertTrue(app.scrollViews["discovery.detail"].waitForExistence(timeout: 5))
        let director = app.descendants(matching: .any)["discovery.director"].firstMatch; reveal(director)
        XCTAssertTrue(director.exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(arrival.waitForExistence(timeout: 5))
        field.tap(); field.buttons["Clear text"].tap()
        XCTAssertFalse(arrival.exists)
        field.typeText("no matches")
        XCTAssertTrue(app.descendants(matching: .any)["discovery.empty"].firstMatch.waitForExistence(timeout: 5))
    }
    func testLiveDiscoverySearchAndDetailFailuresRetry() {
        launch(extra: ["-discovery-error", "-discovery-detail-error"])
        fill("valid-password"); app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.buttons["library.selector"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Search"].tap()
        let field = app.searchFields["Search movies"]; field.tap(); field.typeText("Arrival")
        XCTAssertTrue(app.staticTexts["discovery.error"].waitForExistence(timeout: 5))
        app.buttons["discovery.retry"].tap()
        let movie = app.buttons["discovery.movie.329865"]; XCTAssertTrue(movie.waitForExistence(timeout: 5)); movie.tap()
        let error = app.staticTexts["discovery.detailError"]; XCTAssertTrue(error.waitForExistence(timeout: 5)); reveal(error)
        let retry = app.buttons["discovery.detailRetry"]; reveal(retry); retry.tap()
        let director = app.descendants(matching: .any)["discovery.director"].firstMatch; reveal(director)
        XCTAssertTrue(director.waitForExistence(timeout: 5))
    }

}
