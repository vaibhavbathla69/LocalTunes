import XCTest

final class NavigationTests: XCTestCase {
    @MainActor
    func testEmptyLibraryNavigationAndPlaylistCreation() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-test-isolated-library")
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 15))
        capture(app, name: "01-Home")
        app.buttons["home.search"].tap()
        XCTAssertTrue(app.textFields["localSearchField"].waitForExistence(timeout: 5))
        app.buttons["search.dismissKeyboard"].tap()
        app.tabBars.buttons["Library"].tap()
        XCTAssertTrue(app.buttons["Import music"].waitForExistence(timeout: 5))
        capture(app, name: "02-Library")
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["localSearchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("A song")
        XCTAssertTrue(app.staticTexts["No matches"].waitForExistence(timeout: 5))
        capture(app, name: "08-VisibleSearch")
        app.buttons["search.dismissKeyboard"].tap()
        app.tabBars.buttons["Playlists"].tap()
        app.buttons["Create playlist"].tap()
        let alert = app.alerts["New playlist"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.textFields.firstMatch.typeText("Evening listening")
        alert.buttons["Create"].tap()
        XCTAssertTrue(app.staticTexts["Evening listening"].waitForExistence(timeout: 5))
        capture(app, name: "03-Playlists")
        app.staticTexts["Evening listening"].tap()
        XCTAssertTrue(app.buttons["Add songs"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Home"].tap()
        app.buttons["Open settings"].tap()
        XCTAssertTrue(app.staticTexts["Indexed audio"].waitForExistence(timeout: 5))
        capture(app, name: "04-Settings")
    }

    @MainActor
    func testImportedAudioPlaybackQueueAndLyrics() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        capture(app, name: "09-HomeWithArtwork")
        app.tabBars.buttons["Search"].tap()
        let search = app.textFields["localSearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        capture(app, name: "14-SearchBrowse")
        search.tap(); search.typeText("reference CI")
        XCTAssertTrue(app.buttons["song.CI reference tone"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["song.CI second tone"].exists)
        capture(app, name: "10-SearchResults")
        app.buttons["search.dismissKeyboard"].tap()
        app.tabBars.buttons["Library"].tap()
        app.buttons["Albums"].tap()
        XCTAssertTrue(app.buttons["collection.album.After Hours"].waitForExistence(timeout: 5))
        capture(app, name: "13-AlbumGrid")
        app.buttons["Songs"].tap()
        let song = app.buttons["song.CI reference tone"]
        XCTAssertTrue(song.waitForExistence(timeout: 10))
        song.tap()
        XCTAssertTrue(app.buttons["miniPlayer"].waitForExistence(timeout: 10))
        capture(app, name: "11-LibraryWithMiniPlayer")
        app.buttons["miniPlayer"].tap()
        let control = app.buttons["nowPlaying.playPause"]
        XCTAssertTrue(control.waitForExistence(timeout: 5))
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Pause'"), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 10), .completed)
        control.tap()
        let paused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Play'"), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [paused], timeout: 5), .completed)
        capture(app, name: "05-NowPlaying")
        if !app.buttons["nowPlaying.lyrics"].isHittable { app.swipeUp() }
        app.buttons["nowPlaying.lyrics"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Music stays with you'")).firstMatch.waitForExistence(timeout: 5))
        capture(app, name: "06-Lyrics")
        app.buttons["Done"].tap()
        if !app.buttons["nowPlaying.queue"].isHittable { app.swipeUp() }
        app.buttons["nowPlaying.queue"].tap()
        XCTAssertTrue(app.navigationBars["Queue"].waitForExistence(timeout: 5))
        capture(app, name: "07-Queue")
        app.buttons["Done"].tap()
        app.buttons["nowPlaying.next"].tap()
        let nextTrack = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'CI second tone'"), object: app.staticTexts["nowPlaying.title"])
        XCTAssertEqual(XCTWaiter.wait(for: [nextTrack], timeout: 5), .completed)
        capture(app, name: "12-CoolAlbumGradient")
        app.buttons["Close Now Playing"].tap()
        app.tabBars.buttons["Search"].tap()
        XCTAssertTrue(app.textFields["localSearchField"].isHittable)
        XCTAssertTrue(app.buttons["miniPlayer"].isHittable)
    }

    @MainActor
    func testAlbumPageFromLibraryAndNowPlayingUsesTrackOrder() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio", "--ui-test-seed-album", "--ui-test-long-playback"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        app.buttons["Albums"].tap()
        let album = app.buttons["collection.album.After Hours"]
        XCTAssertTrue(album.waitForExistence(timeout: 5))
        album.tap()
        let first = app.buttons["album.track.CI Zulu opener"]
        let second = app.buttons["album.track.CI reference tone"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(second.exists)
        XCTAssertLessThan(first.frame.minY, second.frame.minY, "Track 1 must precede track 2 even when its title sorts later.")
        capture(app, name: "15-AlbumPage")
        app.buttons["album.play"].tap()
        XCTAssertTrue(app.buttons["miniPlayer"].waitForExistence(timeout: 5))
        app.buttons["miniPlayer"].tap()
        XCTAssertTrue(app.staticTexts["nowPlaying.title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["nowPlaying.title"].label, "CI Zulu opener")
        app.buttons["nowPlaying.queue"].tap()
        XCTAssertTrue(app.staticTexts["queue.empty"].waitForExistence(timeout: 5))
        let source = app.staticTexts["queue.source"]
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        XCTAssertTrue(source.label.contains("After Hours"))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'queue.source.entry.'")).count, 1)
        capture(app, name: "46-SeparateAlbumQueue")
        app.navigationBars["Queue"].buttons["Done"].tap()
        app.buttons["nowPlaying.album"].tap()
        XCTAssertTrue(app.buttons["player.album.reorder"].waitForExistence(timeout: 5))
        capture(app, name: "16-AlbumFromPlayer")
        app.buttons["player.album.reorder"].tap()
        XCTAssertTrue(app.buttons["album.order.save"].waitForExistence(timeout: 5))
        capture(app, name: "17-ReorderAlbum")
        app.buttons["album.order.cancel"].tap()
        app.buttons["album.done"].tap()
        app.buttons["nowPlaying.next"].tap()
        let nextTrack = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'CI reference tone'"), object: app.staticTexts["nowPlaying.title"])
        XCTAssertEqual(XCTWaiter.wait(for: [nextTrack], timeout: 5), .completed)
    }

    @MainActor
    func testDiscoveryCustomizationFiltersArtistAndStats() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio"]
        app.launch()
        XCTAssertTrue(app.buttons["home.customize"].waitForExistence(timeout: 20))
        app.buttons["home.customize"].tap()
        XCTAssertTrue(app.switches["home.section.mostPlayedSongs"].waitForExistence(timeout: 5))
        app.switches["home.section.mostPlayedSongs"].coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).tap()
        XCTAssertEqual(app.switches["home.section.mostPlayedSongs"].value as? String, "0")
        capture(app, name: "18-CustomizeHome")
        app.buttons["home.customize.save"].tap()
        app.buttons["home.customize"].tap()
        XCTAssertEqual(app.switches["home.section.mostPlayedSongs"].value as? String, "0")
        app.buttons["home.customize.save"].tap()
        app.buttons["Open settings"].tap()
        XCTAssertTrue(app.buttons["settings.playback"].waitForExistence(timeout: 5))
        app.buttons["settings.playback"].tap()
        XCTAssertTrue(app.switches["playback.balancing"].waitForExistence(timeout: 5))
        capture(app, name: "19-PlaybackSettings")
        app.navigationBars.buttons["Settings"].tap()
        app.buttons["settings.stats"].tap()
        XCTAssertTrue(app.staticTexts["Listening time"].waitForExistence(timeout: 5))
        capture(app, name: "20-ListeningStats")
        app.tabBars.buttons["Search"].tap()
        app.buttons["search.filters"].tap()
        let year = app.textFields["search.filter.year"]
        XCTAssertTrue(year.waitForExistence(timeout: 5))
        year.tap(); year.typeText("2024")
        capture(app, name: "21-SearchFilters")
        app.buttons["search.filter.apply"].tap()
        let libraryTabReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: app.tabBars.buttons["Library"])
        XCTAssertEqual(XCTWaiter.wait(for: [libraryTabReady], timeout: 10), .completed)
        XCTAssertTrue(app.buttons["song.CI reference tone"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["song.CI second tone"].exists)
        app.tabBars.buttons["Library"].tap()
        app.buttons["Artists"].tap()
        app.buttons["collection.artist.LocalTunes Studio"].tap()
        XCTAssertTrue(app.navigationBars["LocalTunes Studio"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Top songs"].exists)
        capture(app, name: "22-Artist")
        app.tabBars.buttons["Playlists"].tap()
        app.buttons["smart.mostPlayed"].tap()
        XCTAssertTrue(app.navigationBars["Most played"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSongSwipeEditorAndSleepTimer() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        let song = app.buttons["song.CI reference tone"]
        XCTAssertTrue(song.waitForExistence(timeout: 5))
        song.swipeLeft()
        XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
        capture(app, name: "23-SwipeActions")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.buttons["miniPlayer"].waitForExistence(timeout: 5))
        app.buttons["miniPlayer"].tap()
        XCTAssertTrue(app.buttons["nowPlaying.playPause"].waitForExistence(timeout: 5))
        capture(app, name: "26-PlayerBeforeOptions")
        let optionsReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: app.buttons["nowPlaying.options"])
        XCTAssertEqual(XCTWaiter.wait(for: [optionsReady], timeout: 5), .completed)
        app.buttons["nowPlaying.options"].tap()
        app.buttons["Sleep timer"].tap()
        XCTAssertTrue(app.buttons["sleep.endOfSong"].waitForExistence(timeout: 5))
        capture(app, name: "24-SleepTimer")
        app.buttons["sleep.endOfSong"].tap()
        app.buttons["nowPlaying.options"].tap()
        app.buttons["Sleep timer (on)"].tap()
        XCTAssertTrue(app.buttons["sleep.cancel"].waitForExistence(timeout: 5))
        app.buttons["sleep.cancel"].tap()
        app.buttons["nowPlaying.options"].tap()
        app.buttons["Edit details"].tap()
        XCTAssertTrue(app.textFields["song.edit.title"].waitForExistence(timeout: 5))
        capture(app, name: "25-EditSong")
        app.buttons["song.edit.save"].tap()
        XCTAssertTrue(app.staticTexts["nowPlaying.title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["nowPlaying.title"].label, "CI reference tone")
    }

    @MainActor
    func testHomeUsesAlbumHistoryThenSongsStatsAndRecentImports() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio", "--ui-test-seed-history"]
        app.launch()
        XCTAssertTrue(app.buttons["home.recent.album.After Hours"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["Recently played albums"].exists)
        XCTAssertFalse(app.buttons["Liked songs"].exists)
        capture(app, name: "27-HomeAlbumHistory")
        scrollTo(app.staticTexts["Most played songs"], app: app)
        XCTAssertTrue(app.buttons["home.popular.CI second tone"].exists)
        scrollTo(app.buttons["home.stats"], app: app)
        capture(app, name: "28-HomeSongsAndStats")
        app.buttons["home.stats"].tap()
        XCTAssertTrue(app.staticTexts["Listening time"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Listen Now"].tap()
        scrollTo(app.staticTexts["Recently added"], app: app)
        XCTAssertTrue(app.tabBars.buttons["Playlists"].exists)
    }

    @MainActor
    func testRightSwipeAddsToQueueWithoutReplacingOrPausingCurrentTrack() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        app.buttons["song.CI reference tone"].tap()
        XCTAssertTrue(app.buttons["miniPlayer"].waitForExistence(timeout: 5))
        let row = app.buttons["song.CI second tone"]
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).press(forDuration: 0.05, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)))
        capture(app, name: "29-RightSwipeQueue")
        app.buttons["miniPlayer"].tap()
        XCTAssertTrue(app.staticTexts["nowPlaying.title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["nowPlaying.title"].label, "CI reference tone")
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Pause'"), object: app.buttons["nowPlaying.playPause"])
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 5), .completed)
        app.buttons["nowPlaying.queue"].tap()
        let count = app.descendants(matching: .any).matching(identifier: "queue.count").firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.label.lowercased(), "1 track")
        capture(app, name: "30-QueueAfterRightSwipe")
    }

    @MainActor
    func testFeaturedArtistsShareSongsAndDuplicateNamesCanMerge() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio", "--ui-test-seed-artists"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        app.buttons["Artists"].tap()
        let travis = app.buttons["collection.artist.Travis Scott"]
        scrollTo(travis, app: app)
        travis.tap()
        XCTAssertTrue(app.buttons["song.CI Travis collab"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["song.CI Travis solo"].exists)
        capture(app, name: "31-PrimaryArtistWithFeatures")
        app.navigationBars.buttons["Library"].tap()
        let guest = app.buttons["collection.artist.The Weeknd"]
        scrollTo(guest, app: app)
        guest.tap()
        XCTAssertTrue(app.buttons["song.CI Travis collab"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["song.CI Weeknd solo"].exists)
        capture(app, name: "32-FeaturedArtist")
        app.navigationBars.buttons["Library"].tap()
        let frank = app.buttons["collection.artist.Frank Ocean"]
        for _ in 0..<5 { if frank.isHittable { break }; app.swipeDown() }
        XCTAssertTrue(frank.isHittable)
        frank.tap()
        app.buttons["artist.merge"].tap()
        let alias = app.buttons["artist.merge.FrankOcean"]
        XCTAssertTrue(alias.waitForExistence(timeout: 5))
        alias.tap()
        app.buttons["Merge artist"].tap()
        XCTAssertTrue(app.buttons["song.CI Frank alias"].waitForExistence(timeout: 5))
        capture(app, name: "33-MergedArtist")
        app.navigationBars.buttons["Library"].tap()
        let removed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.buttons["collection.artist.FrankOcean"])
        XCTAssertEqual(XCTWaiter.wait(for: [removed], timeout: 5), .completed)
    }

    @MainActor
    private func scrollTo(_ element: XCUIElement, app: XCUIApplication) {
        for _ in 0..<7 { if element.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(element.isHittable)
    }

    @MainActor
    func testEditorialDesignInLightAndDarkAppearance() throws {
        for appearance in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio", "--ui-test-seed-history", "--ui-test-" + appearance]
            app.launch()
            XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
            XCTAssertEqual(app.tabBars.buttons.count, 5)
            capture(app, name: "34-Home-" + appearance)
            app.tabBars.buttons["Browse"].tap()
            XCTAssertTrue(app.navigationBars["Browse"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["In your collection"].waitForExistence(timeout: 5))
            capture(app, name: "35-Browse-" + appearance)
            app.tabBars.buttons["Library"].tap()
            let song = app.buttons["song.CI reference tone"]
            XCTAssertTrue(song.waitForExistence(timeout: 5))
            song.tap()
            XCTAssertTrue(app.buttons["miniPlayer"].waitForExistence(timeout: 10))
            capture(app, name: "36-Library-" + appearance)
            app.terminate()
        }
    }

    @MainActor
    func testStorageAudioDetailsAndAnnualStats() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        app.buttons["Open settings"].tap()
        app.buttons["Storage and import cleanup"].tap()
        let remove = app.buttons["Remove verified originals"]
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        XCTAssertFalse(remove.isEnabled)
        capture(app, name: "37-StorageReview")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["settings.stats"].tap()
        app.buttons["This year"].tap()
        XCTAssertTrue(app.buttons["Share recap"].waitForExistence(timeout: 5))
        capture(app, name: "38-AnnualStats")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Library"].tap()
        let song = app.buttons["song.CI reference tone"]
        XCTAssertTrue(song.waitForExistence(timeout: 5))
        song.press(forDuration: 1)
        app.buttons["Audio details"].tap()
        XCTAssertTrue(app.navigationBars["Audio details"].waitForExistence(timeout: 5))
        let depth = app.descendants(matching: .any).matching(identifier: "audio.bitDepth").firstMatch
        XCTAssertTrue(depth.waitForExistence(timeout: 5))
        XCTAssertEqual(depth.value as? String, "16-bit")
        capture(app, name: "39-AudioDetails")
        app.buttons["Done"].tap()
    }

    @MainActor
    func testQueueCanBeReorderedWhileMusicKeepsPlaying() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio", "--ui-test-long-playback", "--ui-test-seed-queue"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["miniPlayer"].waitForExistence(timeout: 5))
        app.buttons["miniPlayer"].tap()
        XCTAssertTrue(app.buttons["nowPlaying.playPause"].waitForExistence(timeout: 5))
        app.buttons["nowPlaying.playPause"].tap()
        app.buttons["nowPlaying.queue"].tap()
        XCTAssertTrue(app.navigationBars["Queue"].waitForExistence(timeout: 5))
        app.buttons["queue.edit"].tap()
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'queue.manual.entry.'"))
        XCTAssertEqual(rows.count, 2)
        let firstID = rows.element(boundBy: 0).identifier
        let secondID = rows.element(boundBy: 1).identifier
        let handles = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'reorder'"))
        XCTAssertTrue(handles.element(boundBy: 1).waitForExistence(timeout: 5))
        // Freeze the screen points before the drag. A live "first handle" query
        // can switch to the dragged row as the collection view reorders it.
        let startFrame = handles.element(boundBy: 1).frame
        let destinationFrame = rows.element(boundBy: 0).frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: startFrame.midX, dy: startFrame.midY))
        let destination = origin.withOffset(CGVector(dx: startFrame.midX, dy: destinationFrame.minY + 2))
        start.press(forDuration: 0.5, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.4)
        let orderIsVisible = NSPredicate { _, _ in
            let first = app.buttons[firstID], second = app.buttons[secondID]
            return first.exists && second.exists && first.isHittable && second.isHittable && second.frame.minY < first.frame.minY
        }
        let reordered = XCTNSPredicateExpectation(predicate: orderIsVisible, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [reordered], timeout: 5), .completed, "Queue move: \(String(describing: app.collectionViews["queue.list"].value))")
        capture(app, name: "44-LiveQueueEditing")
        app.buttons["queue.edit"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: orderIsVisible, object: app)], timeout: 5), .completed, "Order must remain after finishing editing")
        app.buttons["queue.clear"].tap()
        XCTAssertTrue(app.staticTexts["queue.empty"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'queue.manual.entry.'")).count, 0)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'queue.source.entry.'")).count, 1)
        capture(app, name: "45-ClearedManualQueue")
        app.navigationBars["Queue"].buttons["Done"].tap()
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Pause'"), object: app.buttons["nowPlaying.playPause"])
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 5), .completed)
        XCTAssertEqual(app.staticTexts["nowPlaying.title"].label, "CI reference tone")
    }

    @MainActor
    func testLastSongScrollsAboveMiniPlayer() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio", "--ui-test-long-list", "--ui-test-long-playback"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Library"].tap()
        app.buttons["song.CI reference tone"].tap()
        let mini = app.buttons["miniPlayer"]
        XCTAssertTrue(mini.waitForExistence(timeout: 5))
        let last = app.buttons["song.CI ZZZ last"]
        for _ in 0..<12 {
            if last.exists && last.isHittable && last.frame.maxY + 8 < mini.frame.minY { break }
            app.collectionViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(last.isHittable)
        XCTAssertLessThan(last.frame.maxY + 8, mini.frame.minY)
        capture(app, name: "47-LastSongAbovePlayer")
    }

    @MainActor
    func testPersonalListeningToolsAndAppearance() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-isolated-library", "--ui-test-seed-audio"]
        app.launch()
        XCTAssertTrue(app.buttons["home.search"].waitForExistence(timeout: 20))
        app.buttons["Open settings"].tap()
        let appearance = app.buttons["Appearance"]; scrollTo(appearance, app: app); appearance.tap()
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 5))
        capture(app, name: "40-Appearance")
        app.tabBars.buttons["Library"].tap()
        app.buttons["song.CI reference tone"].tap()
        XCTAssertTrue(app.buttons["miniPlayer"].waitForExistence(timeout: 5))
        app.buttons["miniPlayer"].tap()
        app.buttons["nowPlaying.options"].tap()
        app.buttons["Bookmarks & A-B repeat"].tap()
        XCTAssertTrue(app.buttons["Bookmark current position"].waitForExistence(timeout: 5))
        app.buttons["Bookmark current position"].tap()
        let bookmarkName = app.alerts["Bookmark"].textFields.firstMatch
        bookmarkName.tap(); bookmarkName.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (bookmarkName.value as? String)?.count ?? 0)); bookmarkName.typeText("Bridge")
        app.alerts["Bookmark"].buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Bridge"].waitForExistence(timeout: 5))
        capture(app, name: "41-Bookmarks")
        app.buttons["Done"].tap()
        if !app.buttons["nowPlaying.lyrics"].isHittable { app.swipeUp() }
        app.buttons["nowPlaying.lyrics"].tap()
        let lyricOptions = app.buttons["lyrics.options"]
        XCTAssertTrue(lyricOptions.waitForExistence(timeout: 5))
        lyricOptions.tap()
        app.buttons["Synchronize or adjust timing"].tap()
        XCTAssertTrue(app.navigationBars["Lyrics timing"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Save"].isEnabled)
        capture(app, name: "42-LyricsTiming")
        app.buttons["Save"].tap()
        app.buttons["Done"].tap()
        app.buttons["Close Now Playing"].tap()
        app.tabBars.buttons["Playlists"].tap()
        app.buttons["Custom mixes"].tap()
        app.buttons["Create smart mix"].tap()
        app.textFields["Mix name"].tap(); app.textFields["Mix name"].typeText("Evening mix")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Evening mix"].waitForExistence(timeout: 5))
        app.buttons["Evening mix"].tap()
        XCTAssertTrue(app.navigationBars["Evening mix"].waitForExistence(timeout: 5))
        capture(app, name: "43-CustomMix")
    }

    @MainActor
    private func capture(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
