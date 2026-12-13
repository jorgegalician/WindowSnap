import Cocoa
import Carbon.HIToolbox

let debugEnabled = ProcessInfo.processInfo.environment["WINDOWSNAP_DEBUG"] != nil

// MARK: - Actions

struct Action {
    let id: String
    let title: String
    let rect: (CGFloat, CGFloat, CGFloat, CGFloat) // x,y,w,h as fractions, origin top-left
    let defKey: Int
}

let ctrlOpt = UInt32(controlKey | optionKey)
let validModMask = UInt32(controlKey | optionKey | shiftKey | cmdKey)
let requiredModMask = UInt32(controlKey | optionKey | cmdKey)
let hotKeySignature = OSType(0x534E4150)

let actions: [Action] = [
    Action(id: "left",   title: "Left Half",   rect: (0, 0, 0.5, 1), defKey: kVK_LeftArrow),
    Action(id: "right",  title: "Right Half",  rect: (0.5, 0, 0.5, 1), defKey: kVK_RightArrow),
    Action(id: "top",    title: "Top Half",    rect: (0, 0, 1, 0.5), defKey: kVK_UpArrow),
    Action(id: "bottom", title: "Bottom Half", rect: (0, 0.5, 1, 0.5), defKey: kVK_DownArrow),
    Action(id: "tl", title: "Top Left",     rect: (0, 0, 0.5, 0.5), defKey: kVK_ANSI_O),
    Action(id: "tr", title: "Top Right",    rect: (0.5, 0, 0.5, 0.5), defKey: kVK_ANSI_P),
    Action(id: "bl", title: "Bottom Left",  rect: (0, 0.5, 0.5, 0.5), defKey: kVK_ANSI_L),
    Action(id: "br", title: "Bottom Right", rect: (0.5, 0.5, 0.5, 0.5), defKey: kVK_ANSI_Semicolon), // Ñ on Spanish layouts
    Action(id: "v1", title: "Left Third",   rect: (0, 0, 1.0/3, 1), defKey: kVK_ANSI_H),
    Action(id: "v2", title: "Center Third", rect: (1.0/3, 0, 1.0/3, 1), defKey: kVK_ANSI_J),
    Action(id: "v3", title: "Right Third",  rect: (2.0/3, 0, 1.0/3, 1), defKey: kVK_ANSI_K),
    Action(id: "h1", title: "Top Third",    rect: (0, 0, 1, 1.0/3), defKey: kVK_ANSI_Y),
    Action(id: "h2", title: "Middle Third", rect: (0, 1.0/3, 1, 1.0/3), defKey: kVK_ANSI_U),
    Action(id: "h3", title: "Bottom Third", rect: (0, 2.0/3, 1, 1.0/3), defKey: kVK_ANSI_I),
    Action(id: "full", title: "Full Screen", rect: (0, 0, 1, 1), defKey: kVK_Return),
]
let groups: [(String, ClosedRange<Int>)] = [("Halves", 0...3), ("Quadrants", 4...7), ("Vertical Thirds (left → right)", 8...10), ("Horizontal Thirds (top → bottom)", 11...13), ("Maximize", 14...14)]

// MARK: - Shortcut storage

struct Shortcut: Equatable { var key: Int; var mods: UInt32 }

var shortcuts: [Shortcut] = []
let defaults = UserDefaults.standard

func loadShortcuts() {
    let saved = defaults.dictionary(forKey: "shortcuts") ?? [:]
    shortcuts = actions.map { a in
        if let s = saved[a.id] as? [Int], s.count == 2,
           UInt16(exactly: s[0]) != nil,
           let rawMods = UInt32(exactly: s[1]) {
            let mods = rawMods & validModMask
            if mods & requiredModMask != 0 {
                return Shortcut(key: s[0], mods: mods)
            }
        }
        return Shortcut(key: a.defKey, mods: ctrlOpt)
    }
}
func saveShortcuts() {
    var d: [String: [Int]] = [:]
    for (i, a) in actions.enumerated() { d[a.id] = [shortcuts[i].key, Int(shortcuts[i].mods)] }
    defaults.set(d, forKey: "shortcuts")
}

// MARK: - Key display

let fKeyNames: [Int: String] = [
    kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
    kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
    kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
    kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
]

func currentKeyboardLayoutData() -> Data? {
    func layoutData(from src: TISInputSource?) -> Data? {
        guard let src = src,
              let ptr = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        return Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
    }
    return layoutData(from: TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue())
        ?? layoutData(from: TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue())
}

func keyName(_ code: Int, layoutData: Data? = nil, kbdType: UInt32? = nil) -> String {
    switch code {
    case kVK_LeftArrow: return "←"; case kVK_RightArrow: return "→"
    case kVK_UpArrow: return "↑"; case kVK_DownArrow: return "↓"
    case kVK_Return: return "↩"; case kVK_ANSI_KeypadEnter: return "⌤"
    case kVK_Space: return "Space"; case kVK_Tab: return "⇥"
    case kVK_Delete: return "⌫"; case kVK_ForwardDelete: return "⌦"
    case kVK_Escape: return "⎋"
    case kVK_Home: return "↖"; case kVK_End: return "↘"
    case kVK_PageUp: return "⇞"; case kVK_PageDown: return "⇟"
    default: break
    }
    if let f = fKeyNames[code] { return f }
    guard let keyCode = UInt16(exactly: code),
          let data = layoutData ?? currentKeyboardLayoutData() else { return "#\(code)" }
    var dead: UInt32 = 0
    var len = 0
    var chars = [UniChar](repeating: 0, count: 4)
    let status = data.withUnsafeBytes { raw -> OSStatus in
        guard let base = raw.baseAddress else { return OSStatus(paramErr) }
        let layout = base.assumingMemoryBound(to: UCKeyboardLayout.self)
        return UCKeyTranslate(layout, keyCode, UInt16(kUCKeyActionDisplay), 0,
                              kbdType ?? UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                              &dead, 4, &len, &chars)
    }
    if status != noErr || len == 0 { return "#\(code)" }
    let str = String(utf16CodeUnits: chars, count: len)
    if str.unicodeScalars.allSatisfy({ $0.value < 0x20 || $0.value == 0x7F }) { return "#\(code)" }
    return str.uppercased()
}

func modString(_ m: UInt32) -> String {
    var s = ""
    if m & UInt32(controlKey) != 0 { s += "⌃" }
    if m & UInt32(optionKey) != 0 { s += "⌥" }
    if m & UInt32(shiftKey) != 0 { s += "⇧" }
    if m & UInt32(cmdKey) != 0 { s += "⌘" }
    return s
}
func describe(_ s: Shortcut, layoutData: Data? = nil, kbdType: UInt32? = nil) -> String {
    modString(s.mods) + keyName(s.key, layoutData: layoutData, kbdType: kbdType)
}

func carbonMods(_ f: NSEvent.ModifierFlags) -> UInt32 {
    var m: UInt32 = 0
    if f.contains(.control) { m |= UInt32(controlKey) }
    if f.contains(.option) { m |= UInt32(optionKey) }
    if f.contains(.shift) { m |= UInt32(shiftKey) }
    if f.contains(.command) { m |= UInt32(cmdKey) }
    return m
}

// MARK: - Window manipulation (Accessibility)

func axRaw(_ el: AXUIElement, _ attr: String) -> CFTypeRef? {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
    return v
}
func axElement(_ el: AXUIElement, _ attr: String) -> AXUIElement? {
    guard let v = axRaw(el, attr), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
    return (v as! AXUIElement)
}
func axAXValue(_ el: AXUIElement, _ attr: String) -> AXValue? {
    guard let v = axRaw(el, attr), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
    return (v as! AXValue)
}
func axBool(_ el: AXUIElement, _ attr: String) -> Bool? {
    guard let v = axRaw(el, attr), CFGetTypeID(v) == CFBooleanGetTypeID() else { return nil }
    return CFBooleanGetValue((v as! CFBoolean))
}

func readSize(_ win: AXUIElement) -> CGSize? {
    var s = CGSize.zero
    guard let sv = axAXValue(win, kAXSizeAttribute), AXValueGetValue(sv, .cgSize, &s) else { return nil }
    return s
}
func readPosition(_ win: AXUIElement) -> CGPoint? {
    var p = CGPoint.zero
    guard let pv = axAXValue(win, kAXPositionAttribute), AXValueGetValue(pv, .cgPoint, &p) else { return nil }
    return p
}

func place(_ a: Action) {
    if debugEnabled { NSLog("WindowSnap place %@ trusted=%d front=%@", a.id, AXIsProcessTrusted() ? 1 : 0, NSWorkspace.shared.frontmostApplication?.localizedName ?? "nil") }
    guard AXIsProcessTrusted() else { requestAccessibility(); return }
    guard let app = NSWorkspace.shared.frontmostApplication,
          app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
    let axApp = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(axApp, 0.5)
    guard let win = axElement(axApp, kAXFocusedWindowAttribute) ?? axElement(axApp, kAXMainWindowAttribute) else { return }
    AXUIElementSetMessagingTimeout(win, 0.5)
    if axBool(win, "AXFullScreen") == true { return }

    guard let primary = NSScreen.screens.first else { return }
    let primaryH = primary.frame.height
    let curPos = readPosition(win)
    let curSize = readSize(win)

    let screen: NSScreen
    if let pos = curPos, let size = curSize, size.width > 0, size.height > 0 {
        let winRect = NSRect(x: pos.x, y: primaryH - pos.y - size.height, width: size.width, height: size.height)
        screen = NSScreen.screens
            .map { s -> (NSScreen, CGFloat) in
                let inter = s.frame.intersection(winRect)
                return (s, inter.isNull ? 0 : inter.width * inter.height)
            }
            .filter { $0.1 > 0 }
            .max(by: { $0.1 < $1.1 })?.0 ?? NSScreen.main ?? primary
    } else {
        screen = NSScreen.main ?? primary
    }

    let vf = screen.visibleFrame
    let topY = primaryH - vf.maxY // top of visible frame in AX coords

    let (fx, fy, fw, fh) = a.rect
    let x1 = (vf.minX + vf.width * fx).rounded()
    let x2 = (vf.minX + vf.width * (fx + fw)).rounded()
    let y1 = (topY + vf.height * fy).rounded()
    let y2 = (topY + vf.height * (fy + fh)).rounded()
    var newPos = CGPoint(x: x1, y: y1)
    var newSize = CGSize(width: x2 - x1, height: y2 - y1)

    let disabledEnhancedUI = axBool(axApp, "AXEnhancedUserInterface") == true
        && AXUIElementSetAttributeValue(axApp, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) == .success
    defer {
        if disabledEnhancedUI {
            AXUIElementSetAttributeValue(axApp, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        }
    }

    @discardableResult
    func setSize() -> AXError {
        guard let v = AXValueCreate(.cgSize, &newSize) else { return .failure }
        return AXUIElementSetAttributeValue(win, kAXSizeAttribute as CFString, v)
    }
    @discardableResult
    func setPos() -> AXError {
        guard let v = AXValueCreate(.cgPoint, &newPos) else { return .failure }
        return AXUIElementSetAttributeValue(win, kAXPositionAttribute as CFString, v)
    }

    let needsShrink = curSize.map { newSize.width < $0.width || newSize.height < $0.height } ?? true
    let needsGrow = curSize.map { newSize.width > $0.width || newSize.height > $0.height } ?? true

    if needsShrink && setSize() == .cannotComplete { return }
    if setPos() == .cannotComplete { return }
    if needsGrow && setSize() == .cannotComplete { return }

    // Clamp position inside visibleFrame if the app enforced a larger minimum window size.
    if let actual = readSize(win), actual.width > newSize.width || actual.height > newSize.height {
        let clampedX = min(max(newPos.x, vf.minX), max(vf.minX, vf.maxX - actual.width))
        let clampedY = min(max(newPos.y, topY), max(topY, topY + vf.height - actual.height))
        if clampedX != newPos.x || clampedY != newPos.y {
            newPos = CGPoint(x: clampedX, y: clampedY)
            setPos()
        }
    }
}

var axPromptShown = false
func requestAccessibility() {
    guard !axPromptShown else { return }
    axPromptShown = true
    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    _ = AXIsProcessTrustedWithOptions(opts)
}

// MARK: - Hotkeys (Carbon; needs no extra permission, near-zero CPU)

var hotKeyRefs: [EventHotKeyRef?] = []
var failedHotKeys: Set<Int> = []

func registerHotKeys() {
    unregisterHotKeys()
    failedHotKeys.removeAll()
    for (i, s) in shortcuts.enumerated() {
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: hotKeySignature, id: UInt32(i))
        let st = RegisterEventHotKey(UInt32(s.key), s.mods, id, GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref)
        if debugEnabled { NSLog("WindowSnap reg %d key=%d mods=%d st=%d", i, s.key, s.mods, st) }
        if st != noErr { failedHotKeys.insert(i) }
        hotKeyRefs.append(ref)
    }
}
func unregisterHotKeys() {
    for r in hotKeyRefs { if let r = r { UnregisterEventHotKey(r) } }
    hotKeyRefs.removeAll()
}
func canRegisterHotKey(_ s: Shortcut) -> Bool {
    var ref: EventHotKeyRef?
    let id = EventHotKeyID(signature: hotKeySignature, id: UInt32(actions.count + 1))
    let st = RegisterEventHotKey(UInt32(s.key), s.mods, id, GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref)
    if let r = ref { UnregisterEventHotKey(r) }
    return st == noErr
}

func installHandler() {
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), { _, ev, _ in
        var id = EventHotKeyID()
        let st = GetEventParameter(ev, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
        guard st == noErr, id.signature == hotKeySignature, Int(id.id) < actions.count else {
            return OSStatus(eventNotHandledErr)
        }
        place(actions[Int(id.id)])
        return noErr
    }, 1, &spec, nil, nil)
}

// MARK: - App

final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    var statusItem: NSStatusItem!
    var statusMenu: NSMenu!
    var recorderWindow: NSWindow?
    var monitor: Any?

    func applicationDidFinishLaunching(_ n: Notification) {
        loadShortcuts()
        installHandler()
        registerHotKeys()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let img = NSImage(systemSymbolName: "rectangle.split.2x2", accessibilityDescription: "WindowSnap") {
            img.isTemplate = true
            statusItem.button?.image = img
        } else { statusItem.button?.title = "▦" }
        statusMenu = NSMenu()
        statusMenu.delegate = self
        statusItem.menu = statusMenu
        NSApp.mainMenu = mainMenu()
        if !AXIsProcessTrusted() { requestAccessibility() }
    }

    func mainMenu() -> NSMenu {
        let m = NSMenu(), app = NSMenuItem(), sub = NSMenu()
        sub.addItem(withTitle: "Quit WindowSnap", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        app.submenu = sub; m.addItem(app); return m
    }

    func populateMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        let layoutData = currentKeyboardLayoutData()
        let kbdType = UInt32(LMGetKbdType())
        for (gi, g) in groups.enumerated() {
            if gi > 0 { menu.addItem(.separator()) }
            let h = NSMenuItem(title: g.0, action: nil, keyEquivalent: ""); h.isEnabled = false
            menu.addItem(h)
            for i in g.1 {
                let conflict = failedHotKeys.contains(i)
                let label = describe(shortcuts[i], layoutData: layoutData, kbdType: kbdType)
                let suffix = conflict ? " ⚠" : ""
                let it = NSMenuItem(title: "\(actions[i].title)\t\(label)\(suffix)", action: #selector(change(_:)), keyEquivalent: "")
                it.target = self; it.tag = i
                it.toolTip = conflict
                    ? "Shortcut is unavailable (used by another app). Click to change."
                    : "Click to change shortcut"
                menu.addItem(it)
            }
        }
        menu.addItem(.separator())
        let hint = NSMenuItem(title: "Click an item to change its shortcut", action: nil, keyEquivalent: ""); hint.isEnabled = false
        menu.addItem(hint)
        let reset = NSMenuItem(title: "Reset Shortcuts to Defaults", action: #selector(resetAll), keyEquivalent: ""); reset.target = self
        menu.addItem(reset)
        let axTitle = AXIsProcessTrusted() ? "Accessibility: Granted ✓" : "⚠ Accessibility Permission…"
        let ax = NSMenuItem(title: axTitle, action: #selector(openAX), keyEquivalent: ""); ax.target = self
        menu.addItem(ax)
        menu.addItem(.separator())
        let q = NSMenuItem(title: "Quit WindowSnap", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        menu.addItem(q)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        populateMenu(menu)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func applicationDidResignActive(_ n: Notification) {
        endRecording(restoreFocus: false)
    }
    func windowDidResignKey(_ n: Notification) {
        endRecording(restoreFocus: false)
    }
    func windowWillClose(_ n: Notification) {
        endRecording(restoreFocus: true)
    }

    @objc func resetAll() {
        endRecording(restoreFocus: false)
        defaults.removeObject(forKey: "shortcuts"); loadShortcuts(); registerHotKeys()
    }
    @objc func openAX() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // Shortcut recorder
    @objc func change(_ item: NSMenuItem) {
        endRecording(restoreFocus: false)
        let idx = item.tag
        guard idx >= 0 && idx < actions.count else { return }
        unregisterHotKeys() // so existing combos reach our key monitor
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 110),
                            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.title = "Change Shortcut"
        panel.level = .floating
        panel.delegate = self
        let label = NSTextField(wrappingLabelWithString: "Press the new shortcut for “\(actions[idx].title)”.\nInclude ⌃, ⌥ or ⌘. Esc to cancel.")
        label.alignment = .center
        label.frame = NSRect(x: 20, y: 25, width: 320, height: 60)
        panel.contentView?.addSubview(label)
        panel.center()
        recorderWindow = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self = self else { return e }
            if debugEnabled { NSLog("WindowSnap rec key=%d flags=%lu", e.keyCode, e.modifierFlags.rawValue) }
            if e.keyCode == UInt16(kVK_Escape) { self.endRecording(restoreFocus: true); return nil }
            let mods = carbonMods(e.modifierFlags.intersection(.deviceIndependentFlagsMask))
            if mods & requiredModMask == 0 { NSSound.beep(); return nil }
            let new = Shortcut(key: Int(e.keyCode), mods: mods)
            if let other = shortcuts.firstIndex(of: new), other != idx {
                label.stringValue = "\(describe(new)) is already used by “\(actions[other].title)”.\nPress another shortcut, or Esc to cancel."
                NSSound.beep(); return nil
            }
            if !canRegisterHotKey(new) {
                label.stringValue = "\(describe(new)) is already used by another app.\nPress another shortcut, or Esc to cancel."
                NSSound.beep(); return nil
            }
            shortcuts[idx] = new
            saveShortcuts()
            self.endRecording(restoreFocus: true)
            return nil
        }
    }

    func endRecording(restoreFocus: Bool) {
        guard monitor != nil || recorderWindow != nil else { return }
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        if let w = recorderWindow {
            w.delegate = nil
            w.orderOut(nil)
            recorderWindow = nil
        }
        registerHotKeys()
        if restoreFocus { NSApp.hide(nil) }
    }
}

let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
