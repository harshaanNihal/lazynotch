import AppKit
import Carbon.HIToolbox

/// Types text at the cursor by pasting it, then gives the pasteboard back.
@MainActor
final class VoiceInserter {
    /// nspasteboard.org marks: clipboard managers, lazyNotch's own history included, leave these alone.
    static let markers = ["org.nspasteboard.TransientType", "org.nspasteboard.ConcealedType"]
    static let restoreDelay: Duration = .milliseconds(400)

    private typealias Items = [[(NSPasteboard.PasteboardType, Data)]]

    private let pasteboard: NSPasteboard
    private let sendPaste: () -> Void
    private let sleep: (Duration) async throws -> Void
    /// What to put back, and the change count of the write it replaces.
    private var saved: (items: Items, changeCount: Int)?

    /// No defaults: only `VoiceStore.shared` may hand it the real pasteboard and keyboard.
    init(pasteboard: NSPasteboard, sendPaste: @escaping () -> Void, sleep: @escaping (Duration) async throws -> Void) {
        self.pasteboard = pasteboard
        self.sendPaste = sendPaste
        self.sleep = sleep
    }

    func paste(_ text: String) {
        // A second paste before the restore would otherwise save our own first text as the user's.
        let items = saved?.changeCount == pasteboard.changeCount ? saved?.items ?? [] : snapshot()
        let mine = write(text)
        saved = (items, mine)
        sendPaste()
        Task { [weak self, sleep] in
            try? await sleep(Self.restoreDelay)
            self?.restore(ifStill: mine)
        }
    }

    /// Leaves the text on the pasteboard for the user to paste.
    func copy(_ text: String) {
        saved = nil
        _ = write(text)
    }

    private func write(_ text: String) -> Int {
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        for marker in Self.markers { item.setData(Data(), forType: .init(marker)) }
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
        return pasteboard.changeCount
    }

    private func snapshot() -> Items {
        (pasteboard.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }
        }
    }

    private func restore(ifStill changeCount: Int) {
        guard let saved, saved.changeCount == changeCount else { return }
        self.saved = nil
        // Something else was copied meanwhile; that is now the user's clipboard.
        guard pasteboard.changeCount == changeCount else { return }
        pasteboard.clearContents()
        pasteboard.writeObjects(saved.items.map { types in
            let item = NSPasteboardItem()
            for (type, data) in types { item.setData(data, forType: type) }
            return item
        })
    }

    /// ⌘V as the current layout types it, with Command and nothing else.
    static func sendCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let key = pasteKeyCode()
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Falls back to the ASCII layout for scripts without a "v" (Cyrillic, kana), then to the US position.
    static func pasteKeyCode() -> CGKeyCode {
        for source in [TISCopyCurrentKeyboardLayoutInputSource(), TISCopyCurrentASCIICapableKeyboardLayoutInputSource()] {
            if let source = source?.takeRetainedValue(), let code = keyCode(typing: "v", in: source) { return code }
        }
        return CGKeyCode(kVK_ANSI_V)
    }

    private static func keyCode(typing character: String, in source: TISInputSource) -> CGKeyCode? {
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes -> CGKeyCode? in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            // Translated with Command held: "Dvorak - QWERTY ⌘" moves keys only then.
            return (0..<CGKeyCode(128)).first { code in
                var deadKeys: UInt32 = 0
                var length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layout, code, UInt16(kUCKeyActionDown), UInt32(cmdKey >> 8), UInt32(LMGetKbdType()),
                    OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters
                )
                return status == noErr && String(utf16CodeUnits: characters, count: length) == character
            }
        }
    }
}
