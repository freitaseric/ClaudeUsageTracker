import AppKit
import Carbon.HIToolbox

/// Atalho global configurável que abre/fecha o painel da barra de menus.
@MainActor
enum GlobalHotKey {
    private static var hotKeyRef: EventHotKeyRef?
    private static var handlerRef: EventHandlerRef?
    private static var action: (@MainActor () -> Void)?

    static func register(action: @escaping @MainActor () -> Void) {
        guard handlerRef == nil else {
            return
        }
        Self.action = action

        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, _ in
                Task { @MainActor in GlobalHotKey.action?() }
                return noErr
            },
            1,
            &spec,
            nil,
            &handlerRef
        )
    }

    /// Ativa o atalho informado (ou o desativa com `nil`), substituindo o anterior.
    static func update(shortcut: HotKeyShortcut?) {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        guard let shortcut else {
            return
        }

        RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            EventHotKeyID(signature: OSType(0x4355_5452), id: 1),
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }
}

/// Aciona o item do `MenuBarExtra` como se o usuário tivesse clicado nele.
@MainActor
enum MenuBarPanelOpener {
    static func toggle() {
        for window in NSApp.windows where String(describing: type(of: window)).contains("NSStatusBarWindow") {
            if let button = statusButton(in: window.contentView) {
                button.performClick(nil)
                return
            }
        }
    }

    private static func statusButton(in view: NSView?) -> NSButton? {
        guard let view else {
            return nil
        }
        if let button = view as? NSButton {
            return button
        }
        for subview in view.subviews {
            if let found = statusButton(in: subview) {
                return found
            }
        }
        return nil
    }
}
