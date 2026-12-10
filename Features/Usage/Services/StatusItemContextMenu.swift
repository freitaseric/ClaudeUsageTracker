import AppKit

/// Roteia ações do menu de contexto (AppKit) para a camada SwiftUI.
@MainActor
enum AppActions {
    static var openWindow: ((String) -> Void)?
    static var refresh: (() -> Void)?

    static func show(window id: String) {
        NSApp.activate()
        openWindow?(id)
    }
}

/// Menu exibido ao clicar com o botão direito no item da barra de menus.
@MainActor
enum StatusItemContextMenu {
    private static var monitor: Any?

    static func install() {
        guard monitor == nil else {
            return
        }

        monitor = NSEvent.addLocalMonitorForEvents(matching: .rightMouseDown) { event in
            guard let window = event.window,
                  String(describing: type(of: window)).contains("NSStatusBarWindow"),
                  let view = window.contentView
            else {
                return event
            }

            NSMenu.popUpContextMenu(makeMenu(), with: event, for: view)
            return nil
        }
    }

    private static func makeMenu() -> NSMenu {
        let menu = NSMenu()

        menu.addItem(item("Abrir painel", systemImage: "chart.bar.fill") {
            MenuBarPanelOpener.toggle()
        })
        menu.addItem(item("Atualizar agora", systemImage: "arrow.clockwise") {
            AppActions.refresh?()
        })
        menu.addItem(.separator())
        menu.addItem(item("Conectar Claude", systemImage: "person.crop.circle.badge.checkmark") {
            AppActions.show(window: "claude-login")
        })
        menu.addItem(item("Ajustes…", systemImage: "gearshape", key: ",") {
            AppActions.show(window: "settings")
        })
        menu.addItem(.separator())
        menu.addItem(item("Sair do Claude Usage", systemImage: "power", key: "q") {
            NSApp.terminate(nil)
        })

        return menu
    }

    private static func item(
        _ key: String,
        systemImage: String,
        key shortcut: String = "",
        action: @escaping () -> Void
    ) -> NSMenuItem {
        let target = MenuAction(action)
        let item = NSMenuItem(title: L10n.string(key), action: #selector(MenuAction.run), keyEquivalent: shortcut)
        item.target = target
        item.representedObject = target // mantém o alvo vivo enquanto o menu existir
        item.image = NSImage(systemSymbolName: systemImage, accessibilityDescription: nil)
        return item
    }
}

private final class MenuAction: NSObject {
    private let handler: () -> Void

    init(_ handler: @escaping () -> Void) {
        self.handler = handler
    }

    @objc func run() {
        handler()
    }
}
