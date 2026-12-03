import XCTest

/// O app vive só na barra de menus (MenuBarExtra), sem janela principal.
final class MenuBarUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-UITestMode"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app.terminate()
        app = nil
    }

    private func openMenuBarPanel() throws -> XCUIElement {
        let statusItem = app.statusItems.firstMatch
        guard statusItem.waitForExistence(timeout: 5) else {
            // Em algumas versões do macOS o item do MenuBarExtra não aparece na árvore de
            // acessibilidade (ou foi ocultado em Ajustes > Barra de Menus).
            throw XCTSkip("Item da barra de menus não acessível via XCUITest neste sistema")
        }
        statusItem.click()

        let title = app.staticTexts["Claude Usage"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Painel da barra de menus não abriu")
        return title
    }

    @MainActor
    func testLaunchesWithoutOpeningTheLoginWindow() {
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        XCTAssertFalse(app.windows["Conectar Claude"].exists)
    }

    @MainActor
    func testExposesStandardAppMenus() {
        XCTAssertTrue(app.menuBars.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.menuBarItems["ClaudeUsageTracker"].exists)
        XCTAssertTrue(app.menuBarItems["Window"].exists)
    }

    @MainActor
    func testPanelShowsHeaderAndControls() throws {
        _ = try openMenuBarPanel()

        XCTAssertTrue(app.staticTexts["Última atualização"].exists)
        XCTAssertTrue(app.staticTexts["Claude Pro"].exists)
        XCTAssertTrue(app.buttons["Conectar Claude"].exists)
    }

    @MainActor
    func testPanelShowsAConnectionStatus() throws {
        _ = try openMenuBarPanel()

        let statuses = ["Aguardando", "Atualizando", "Conectado", "Erro na conexão", "Sessão expirada"]
        let visible = statuses.filter { app.staticTexts[$0].exists }
        XCTAssertFalse(visible.isEmpty, "Nenhum status de conexão visível")
    }

    @MainActor
    func testConnectButtonOpensLoginWindow() throws {
        _ = try openMenuBarPanel()

        app.buttons["Conectar Claude"].click()

        XCTAssertTrue(app.windows["Conectar Claude"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPanelShowsStubbedUsageWithCountdown() throws {
        _ = try openMenuBarPanel()

        XCTAssertTrue(app.staticTexts["Conectado"].waitForExistence(timeout: 5))

        let countdown = NSPredicate(format: "label BEGINSWITH 'Reinicia em'")
        let texts = app.staticTexts.matching(countdown)
        XCTAssertTrue(texts.firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testRefreshButtonChangesStatusAwayFromWaiting() throws {
        _ = try openMenuBarPanel()

        let refresh = app.buttons["Atualizar dados"]
        XCTAssertTrue(refresh.waitForExistence(timeout: 5))
        refresh.click()

        // "Aguardando" também aparece como placeholder da última atualização, então
        // verificamos que algum status pós-atualização surgiu.
        let anyStatus = ["Atualizando", "Conectado"].contains { app.staticTexts[$0].waitForExistence(timeout: 5) }
        XCTAssertTrue(anyStatus)
    }
}
