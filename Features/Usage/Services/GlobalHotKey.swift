import AppKit
import Carbon.HIToolbox

/// Atalho global (⌃⌥⌘U) que abre/fecha o painel da barra de menus.
@MainActor
enum GlobalHotKey {
    private static var hotKeyRef: EventHotKeyRef?
    private static var handlerRef: EventHandlerRef?
    private static var action: (@MainActor () -> Void)?

    static func register(action: @escaping @MainActor () -> Void) {
        guard hotKeyRef == nil else {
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

        RegisterEventHotKey(
            UInt32(kVK_ANSI_U),
            UInt32(controlKey | optionKey | cmdKey),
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
