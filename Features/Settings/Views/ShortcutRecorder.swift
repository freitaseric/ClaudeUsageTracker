import AppKit
import SwiftUI

/// Botão que grava um novo atalho de teclado ao ser clicado.
struct ShortcutRecorder: View {
    @Binding var shortcut: HotKeyShortcut

    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            isRecording ? stopRecording() : startRecording()
        } label: {
            Text(isRecording ? "Pressione o atalho…" : shortcut.displayString)
                .monospacedDigit()
                .frame(minWidth: 130)
        }
        .buttonStyle(.bordered)
        .tint(isRecording ? .accentColor : nil)
        .onDisappear(perform: stopRecording)
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // esc cancela
                stopRecording()
                return nil
            }
            if let captured = HotKeyShortcut.from(event: event) {
                shortcut = captured
                stopRecording()
            }
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}
