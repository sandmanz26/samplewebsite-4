import AppKit
import Carbon.HIToolbox
import SwiftUI

/// A click-to-record shortcut field for the Settings window.
struct ShortcutRecorder: View {
    let title: String
    @Binding var combo: KeyCombo?

    @State private var isRecording = false

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Button {
                isRecording.toggle()
            } label: {
                Text(isRecording ? "Press keys…" : (combo?.displayString ?? "Not set"))
                    .frame(minWidth: 110)
                    .monospaced()
            }
            .buttonStyle(.bordered)
            .tint(isRecording ? .accentColor : nil)
            .background(RecorderCatcher(isRecording: $isRecording, combo: $combo))

            Button {
                combo = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .disabled(combo == nil)
            .help("Clear this shortcut")
        }
    }
}

/// Invisible AppKit view that installs a local key monitor while recording.
private struct RecorderCatcher: NSViewRepresentable {
    @Binding var isRecording: Bool
    @Binding var combo: KeyCombo?

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.isRecording = isRecording
        context.coordinator.onCapture = { captured in
            combo = captured
            isRecording = false
        }
        context.coordinator.onCancel = { isRecording = false }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.teardown()
    }

    final class Coordinator {
        var onCapture: ((KeyCombo) -> Void)?
        var onCancel: (() -> Void)?
        private var monitor: Any?

        var isRecording = false {
            didSet {
                guard isRecording != oldValue else { return }
                isRecording ? install() : teardown()
            }
        }

        private func install() {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                if event.keyCode == UInt16(kVK_Escape) {
                    self.onCancel?()
                    return nil
                }
                if let combo = KeyCombo.from(event: event) {
                    self.onCapture?(combo)
                    return nil
                }
                // Swallow modifier-less keys so they do not leak into the UI.
                return nil
            }
        }

        func teardown() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        deinit { teardown() }
    }
}
