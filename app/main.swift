// Bonmot — rephrase or translate selected text with the ChatGPT / Claude apps
// you already use. No API key. Menu bar app + system-wide Services shortcuts.
// MIT License.
import AppKit
import ServiceManagement

let script = Bundle.main.path(forResource: "bonmot", ofType: "sh")
    ?? NSString(string: "~/Documents/synced-ai-workspace/bonmot/app/bonmot.sh").expandingTildeInPath   // fallback when run unbundled
let configDir = NSString(string: "~/.config/bonmot").expandingTildeInPath
let configPath = configDir + "/config"
let promptPath = configDir + "/prompt.txt"
let translatePath = configDir + "/translate-to.txt"
let languages: [(String, String)] = [
    ("French ⇄ English (auto)", "auto"), ("English", "English"), ("French", "French"),
    ("Spanish", "Spanish"), ("German", "German"), ("Italian", "Italian"), ("Portuguese", "Portuguese"),
    ("Dutch", "Dutch"), ("Japanese", "Japanese"), ("Chinese (Simplified)", "Simplified Chinese"),
]

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var item: NSStatusItem!
    let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
    var busy = false { didSet { updateIcon() } }
    var promptWindow: PromptWindow?
    let autoCopyItem = NSMenuItem(title: "Copy Answers Automatically", action: #selector(toggleAutoCopy), keyEquivalent: "")

    func applicationWillFinishLaunching(_ n: Notification) {
        // bonmot://copy-answer?app=<bundle id> — sent by bonmot.sh after opening ChatGPT / Claude
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURL(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
        UserDefaults.standard.register(defaults: ["autoCopy": true])
    }

    @objc func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URLComponents(string: s), url.host == "copy-answer",
              let app = url.queryItems?.first(where: { $0.name == "app" })?.value,
              UserDefaults.standard.bool(forKey: "autoCopy") else { return }
        AnswerCopier.shared.watch(bundleID: app, notify: notify)
    }

    @objc func toggleAutoCopy() {
        let d = UserDefaults.standard
        d.set(!d.bool(forKey: "autoCopy"), forKey: "autoCopy")
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        updateIcon()

        let menu = NSMenu()
        menu.delegate = self
        let header = NSMenuItem(title: "Select text, then press a shortcut:", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        add(menu, "Rephrase in Claude", "c", #selector(claude))
        add(menu, "Rephrase in ChatGPT", "g", #selector(chatgpt))
        add(menu, "Rephrase in Place", "r", #selector(inPlace))
        add(menu, "Translate in Place", "t", #selector(translate))
        menu.addItem(.separator())
        menu.addItem(withTitle: "How to Use…", action: #selector(help), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Prompt…", action: #selector(showPrompt), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Advanced Settings…", action: #selector(editConfig), keyEquivalent: "").target = self
        autoCopyItem.target = self
        menu.addItem(autoCopyItem)
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Bonmot", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q")
        item.menu = menu

        // Keep the system-wide shortcuts (Services) pointing at this copy of the app.
        let d = UserDefaults.standard
        Services.install(bindKeys: !d.bool(forKey: "didFirstRun"))

        // First launch: turn on "Open at Login" and show the help once.
        if !d.bool(forKey: "didFirstRun") {
            d.set(true, forKey: "didFirstRun")
            try? SMAppService.mainApp.register()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.help() }
        }
    }

    func add(_ menu: NSMenu, _ title: String, _ key: String, _ sel: Selector) {
        let m = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        m.keyEquivalentModifierMask = [.control, .option, .command]   // shown as ⌃⌥⌘ reminder
        m.target = self
        menu.addItem(m)
    }

    func menuWillOpen(_ menu: NSMenu) {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        autoCopyItem.state = UserDefaults.standard.bool(forKey: "autoCopy") ? .on : .off
    }

    func updateIcon() {
        item.button?.image = menuBarIcon(thinking: busy)
        item.button?.image?.accessibilityDescription = "Bonmot"
    }

    // MARK: actions

    @objc func claude() { grabText { runScript(["--claude"], $0) } }
    @objc func chatgpt() { grabText { runScript(["--chatgpt"], $0) } }

    @objc func inPlace() { replaceSelection([]) }
    @objc func translate() { replaceSelection(["--translate"]) }

    func replaceSelection(_ args: [String]) {
        grabText { text in
            self.busy = true
            runScript(args, text) { out in
                self.busy = false
                guard let out, !out.isEmpty, out != text else { return }
                self.pasteReplacing(out)
            }
        }
    }

    @objc func help() {
        let a = NSAlert()
        a.messageText = "Bonmot"
        a.informativeText = """
        Bonmot uses the ChatGPT and Claude apps you already have. No API key.

        1. Select some text in any app.
        2. Press a shortcut (or pick it from this menu, or right-click → Services):

        ⌃⌥⌘C  Rephrase in Claude: opens a Claude chat with the prompt ready. Press Enter.
        ⌃⌥⌘G  Rephrase in ChatGPT: the same in ChatGPT.
                When the answer is ready, Bonmot copies it for you: just press ⌘V.
        ⌃⌥⌘R  Rephrase in Place: your text is rewritten where it is (about 5 s, uses your ChatGPT sign-in).
        ⌃⌥⌘T  Translate in Place: French ⇄ English by default (change it in Prompt…).

        ⌃ = Control, ⌥ = Option, ⌘ = Command.
        Using this menu needs Accessibility permission (to copy and paste your selection). Without it, the menu uses the text you copied last.
        If a shortcut does nothing, check System Settings → Keyboard → Keyboard Shortcuts → Services → Text.
        """
        a.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }

    @objc func editConfig() {
        if !FileManager.default.fileExists(atPath: configPath) {
            try? FileManager.default.createDirectory(atPath: configDir, withIntermediateDirectories: true)
            try? configTemplate.write(toFile: configPath, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: configPath))
    }

    @objc func showPrompt() {
        if promptWindow == nil { promptWindow = PromptWindow() }
        NSApp.activate(ignoringOtherApps: true)
        promptWindow?.show()
    }

    @objc func toggleLogin() {
        let s = SMAppService.mainApp
        if s.status == .enabled { try? s.unregister() } else { try? s.register() }
    }

    // MARK: selection & clipboard

    /// Copies the frontmost app's selection with ⌘C; falls back to the clipboard.
    func grabText(_ then: @escaping (String) -> Void) {
        let pb = NSPasteboard.general
        guard AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) else {
            if let s = pb.string(forType: .string), !s.isEmpty { then(s) }
            else { notify("Select text, then use the shortcut — or copy it first.") }
            return
        }
        let saved = savePasteboard()
        let before = pb.changeCount
        // Wait for the menu to close so ⌘C reaches the app you were in.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            self.key(8)   // C
            self.waitForChange(from: before, tries: 20) { changed in
                let text = changed ? pb.string(forType: .string) : nil
                self.restorePasteboard(saved)
                if let text, !text.isEmpty { then(text) }
                else { self.notify("No text selected.") }
            }
        }
    }

    func pasteReplacing(_ text: String) {
        let pb = NSPasteboard.general
        let saved = savePasteboard()
        pb.clearContents()
        pb.setString(text, forType: .string)
        key(9)   // V
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.restorePasteboard(saved) }
    }

    func waitForChange(from count: Int, tries: Int, _ done: @escaping (Bool) -> Void) {
        if NSPasteboard.general.changeCount != count { return done(true) }
        if tries == 0 { return done(false) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            self.waitForChange(from: count, tries: tries - 1, done)
        }
    }

    func key(_ code: CGKeyCode) {
        let src = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)
            e?.flags = .maskCommand
            e?.post(tap: .cghidEventTap)
        }
    }

    func savePasteboard() -> [[NSPasteboard.PasteboardType: Data]] {
        (NSPasteboard.general.pasteboardItems ?? []).map { item in
            var d: [NSPasteboard.PasteboardType: Data] = [:]
            for t in item.types { if let v = item.data(forType: t) { d[t] = v } }
            return d
        }
    }

    func restorePasteboard(_ saved: [[NSPasteboard.PasteboardType: Data]]) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(saved.map { d in
            let i = NSPasteboardItem()
            for (t, v) in d { i.setData(v, forType: t) }
            return i
        })
    }

    func notify(_ msg: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", "on run argv\ndisplay notification (item 1 of argv) with title \"Bonmot\"\nend run", msg]
        try? p.run()
    }
}

// MARK: copy the answer from the ChatGPT / Claude app

/// Watches the app's window through Accessibility until the answer's own "Copy"
/// button appears (it does once the answer is finished), then presses it.
final class AnswerCopier {
    static let shared = AnswerCopier()
    private var generation = 0
    private let marker = "Reply with only the rewritten text."   // ends the prompt bonmot.sh sends

    func watch(bundleID: String, notify: @escaping (String) -> Void) {
        guard AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) else {
            notify("Allow Bonmot in System Settings → Privacy & Security → Accessibility to copy answers automatically.")
            return
        }
        generation += 1
        let gen = generation
        var baseline: Int?
        var lastCount = -1, stableTicks = 0, ticks = 0

        func tick() {
            guard gen == self.generation else { return }        // a newer request replaced this one
            ticks += 1
            guard ticks < 300,                                     // give up after ~5 min
                  let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
            else { return DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: tick) }
            let ax = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetAttributeValue(ax, "AXManualAccessibility" as CFString, kCFBooleanTrue)  // Electron apps
            let (buttons, inOurChat) = Self.scan(ax, marker: self.marker)
            if baseline == nil {
                if ticks < 3 { return DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: tick) }
                baseline = buttons.count                           // the new chat has had time to open
            }
            stableTicks = buttons.count == lastCount ? stableTicks + 1 : 0
            lastCount = buttons.count
            // Only press Copy in the chat that holds Bonmot's prompt (you may have switched chats).
            if inOurChat, buttons.count > baseline!, stableTicks >= 2, let last = buttons.last {
                let pb = NSPasteboard.general
                let before = pb.changeCount
                AXUIElementPerformAction(last, kAXPressAction as CFString)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    let text = pb.changeCount != before ? pb.string(forType: .string) : nil
                    if let text, !text.contains(self.marker) {
                        notify("Answer copied. Press ⌘V to paste it.")
                    } else {                                       // that was your own message: keep waiting
                        baseline = buttons.count
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: tick)
                    }
                }
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: tick)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: tick)
    }

    /// "Copy" buttons (any language) in the app's front window, in on-screen order,
    /// and whether that window shows Bonmot's prompt.
    static func scan(_ app: AXUIElement, marker: String) -> ([AXUIElement], Bool) {
        var found: [AXUIElement] = [], visited = 0, hasMarker = false
        func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
            var v: AnyObject?
            return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
        }
        func walk(_ e: AXUIElement, _ depth: Int) {
            visited += 1
            guard visited < 40000, depth < 80 else { return }
            let role = attr(e, kAXRoleAttribute) as? String
            if !hasMarker, role == (kAXStaticTextRole as String),
               let v = attr(e, kAXValueAttribute) as? String, v.contains(marker) { hasMarker = true }
            if role == (kAXButtonRole as String) {
                let label = [kAXDescriptionAttribute, kAXTitleAttribute, kAXHelpAttribute]
                    .compactMap { attr(e, $0) as? String }.joined(separator: " ").lowercased()
                let isCopy = ["copy", "copier", "copiar", "copia", "kopier", "コピー", "复制", "복사"].contains { label.hasPrefix($0) }
                let isOther = ["link", "lien", "code", "enlace", "codice", "image", "table"].contains { label.contains($0) }
                if isCopy && !isOther { found.append(e) }
            }
            for c in (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] { walk(c, depth + 1) }
        }
        let windows = (attr(app, kAXFocusedWindowAttribute)).map { [$0 as! AXUIElement] }
            ?? ((attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [])
        for w in windows { walk(w, 0) }
        return (found, hasMarker)
    }
}

// MARK: menu bar icon — a fountain-pen nib with a spark (template image, follows light/dark)

func menuBarIcon(thinking: Bool) -> NSImage {
    let img = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
        NSGraphicsContext.current?.saveGraphicsState()
        let t = NSAffineTransform(); t.translateX(by: 9.5, yBy: 9.5); t.rotate(byDegrees: -35); t.concat()
        drawNib(NSPoint(x: 0, y: 0), 15, color: .black, cutColor: nil)
        NSGraphicsContext.current?.restoreGraphicsState()
        if thinking {   // "…" while working
            for x in [14.6, 17.6, 20.6] { NSBezierPath(ovalIn: NSRect(x: x - 0.9, y: 2.2, width: 1.8, height: 1.8)).fill() }
        } else {
            drawSpark(NSPoint(x: 18, y: 4.5), 3.6, color: .black)
        }
        return true
    }
    img.isTemplate = true
    return img
}

// MARK: helper script

/// Runs bonmot.sh with `input` on stdin; `env` adds variables (e.g. BONMOT_STYLE).
func runScript(_ args: [String], _ input: String, env: [String: String] = [:],
               _ done: ((String?) -> Void)? = nil) {
    DispatchQueue.global().async {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = [script] + args
        p.environment = ProcessInfo.processInfo.environment.merging(env) { $1 }
        let inPipe = Pipe(), outPipe = Pipe()
        p.standardInput = inPipe
        p.standardOutput = outPipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { DispatchQueue.main.async { done?(nil) }; return }
        inPipe.fileHandleForWriting.write(input.data(using: .utf8)!)
        try? inPipe.fileHandleForWriting.close()
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let out = String(data: data, encoding: .utf8)
        DispatchQueue.main.async { done?(out) }
    }
}

// MARK: Prompt window

let defaultStyle = """
Rephrase the text so it reads naturally and clearly, as a fluent native speaker would write it. \
Fix grammar, spelling and awkward phrasing. Keep my meaning, tone and voice, keep roughly the same length, \
and keep the same language (do not translate).
"""

let presets: [(String, String)] = [
    ("Natural (default)", defaultStyle),
    ("Professional", "Rewrite the text in a clear, polished, professional tone suitable for work emails and messages. Fix grammar and spelling, remove filler, keep my meaning and the same language (do not translate)."),
    ("Friendly & casual", "Rewrite the text so it sounds friendly, warm and natural, like a message to a colleague I get on with. Fix mistakes, keep my meaning and the same language (do not translate)."),
    ("Shorter & clearer", "Rewrite the text to be shorter and clearer: cut repetition and filler, use simple direct sentences, keep every important point and the same language (do not translate)."),
    ("Fix mistakes only", "Correct only grammar, spelling and punctuation mistakes. Do not change the wording, style or structure otherwise. Keep the same language."),
]

final class PromptWindow: NSObject, NSWindowDelegate {
    let window: NSWindow
    let presetPopup = NSPopUpButton()
    let langPopup = NSPopUpButton()
    let promptView = PromptWindow.textView(editable: true)
    let wishField = NSTextField()
    let sampleView = PromptWindow.textView(editable: true)
    let resultView = PromptWindow.textView(editable: false)
    let spinner = NSProgressIndicator()
    let status = NSTextField(labelWithString: "")

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 700),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        super.init()
        window.title = "Bonmot — Prompt"
        window.isReleasedWhenClosed = false
        window.delegate = self

        presetPopup.addItems(withTitles: presets.map { $0.0 } + ["Custom"])
        presetPopup.target = self; presetPopup.action = #selector(pickPreset)

        wishField.placeholderString = "Describe what you want, e.g. “more formal, for emails to clients, keep it short”"
        let writeBtn = NSButton(title: "Write it for me", target: self, action: #selector(writeForMe))

        sampleView.string = "hi, i wanted to tell you that the meeting of tomorow is moved, we will do it thursday if its ok for you"
        let tryBtn = NSButton(title: "Try it", target: self, action: #selector(tryIt))
        tryBtn.keyEquivalent = "\r"
        spinner.style = .spinning; spinner.controlSize = .small; spinner.isDisplayedWhenStopped = false
        status.textColor = .secondaryLabelColor

        langPopup.addItems(withTitles: languages.map { $0.0 })
        langPopup.target = self; langPopup.action = #selector(pickLanguage)
        let saved = (try? String(contentsOfFile: translatePath, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "auto"
        langPopup.selectItem(at: languages.firstIndex { $0.1 == saved } ?? 0)

        let reset = NSButton(title: "Reset to Default", target: self, action: #selector(resetDefault))
        let save = NSButton(title: "Save", target: self, action: #selector(save))
        save.keyEquivalent = "s"; save.keyEquivalentModifierMask = .command

        let stack = NSStackView(views: [
            Self.label("Style"), presetPopup,
            Self.label("Rephrase prompt (used by ⌃⌥⌘C, ⌃⌥⌘G and ⌃⌥⌘R)"), Self.scroll(promptView, height: 110),
            Self.row([wishField, writeBtn]),
            Self.label("Try it on a sample"), Self.scroll(sampleView, height: 70),
            Self.row([tryBtn, spinner, status]),
            Self.scroll(resultView, height: 90),
            Self.row([reset, NSView(), save]),
            Self.label("Translate in Place (⌃⌥⌘T) translates to"), langPopup,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        for v in stack.arrangedSubviews { v.translatesAutoresizingMaskIntoConstraints = false
            v.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true }
        window.contentView = stack
        load()
    }

    func show() { window.center(); window.makeKeyAndOrderFront(nil) }

    func load() {
        let saved = (try? String(contentsOfFile: promptPath, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        promptView.string = (saved?.isEmpty == false) ? saved! : defaultStyle
        syncPopup()
    }

    func syncPopup() {
        let current = promptView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = presets.firstIndex(where: { $0.1 == current }) { presetPopup.selectItem(at: i) }
        else { presetPopup.selectItem(withTitle: "Custom") }
    }

    @objc func pickPreset() {
        let i = presetPopup.indexOfSelectedItem
        if i < presets.count { promptView.string = presets[i].1 }
    }

    @objc func tryIt() {
        let style = promptView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        busy("Rewriting…")
        runScript([], sampleView.string, env: ["BONMOT_STYLE": style]) { out in
            self.resultView.string = out ?? ""
            self.done(out == nil ? "Failed." : "Done. Not happy? Tweak the prompt and try again.")
        }
    }

    @objc func writeForMe() {
        let wish = wishField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wish.isEmpty else { status.stringValue = "Type what you want first."; return }
        let meta = """
        The user describes how they want an AI to rewrite their own text (emails, messages, notes). \
        Write that rewriting instruction for them: 2 to 4 sentences, addressed to the AI in the imperative, \
        in English, covering tone, length and what to keep (meaning, the user's voice). \
        Unless the user asks for a translation, say to keep the same language as the input. \
        Output only the instruction.
        """
        busy("Writing your prompt…")
        runScript(["--raw"], "Current instruction: \(promptView.string)\n\nWhat I want: \(wish)",
                  env: ["BONMOT_STYLE": meta]) { out in
            if let out, !out.isEmpty { self.promptView.string = out; self.presetPopup.selectItem(withTitle: "Custom") }
            self.done(out == nil ? "Failed." : "New prompt written. Try it, then Save.")
        }
    }

    @objc func pickLanguage() {
        let value = languages[langPopup.indexOfSelectedItem].1
        try? FileManager.default.createDirectory(atPath: (translatePath as NSString).deletingLastPathComponent,
                                                 withIntermediateDirectories: true)
        try? (value + "\n").write(toFile: translatePath, atomically: true, encoding: .utf8)
        status.stringValue = "Translation language saved."
    }

    @objc func resetDefault() { promptView.string = defaultStyle; syncPopup() }

    @objc func save() {
        let text = promptView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        try? FileManager.default.createDirectory(atPath: (promptPath as NSString).deletingLastPathComponent,
                                                 withIntermediateDirectories: true)
        try? (text + "\n").write(toFile: promptPath, atomically: true, encoding: .utf8)
        syncPopup()
        status.stringValue = "Saved. The rephrase shortcuts now use this prompt."
    }

    func busy(_ msg: String) { spinner.startAnimation(nil); status.stringValue = msg }
    func done(_ msg: String) { spinner.stopAnimation(nil); status.stringValue = msg }

    static func textView(editable: Bool) -> NSTextView {
        let t = NSTextView()
        t.isEditable = editable
        t.isRichText = false
        t.font = .systemFont(ofSize: 13)
        t.textContainerInset = NSSize(width: 4, height: 6)
        t.isAutomaticQuoteSubstitutionEnabled = false
        t.autoresizingMask = [.width]
        if !editable { t.backgroundColor = .controlBackgroundColor }
        return t
    }

    static func scroll(_ t: NSTextView, height: CGFloat) -> NSScrollView {
        let s = NSScrollView()
        s.documentView = t
        s.hasVerticalScroller = true
        s.borderType = .bezelBorder
        s.heightAnchor.constraint(greaterThanOrEqualToConstant: height).isActive = true
        return s
    }

    static func label(_ s: String) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.font = .boldSystemFont(ofSize: 12)
        return l
    }

    static func row(_ views: [NSView]) -> NSStackView {
        let r = NSStackView(views: views)
        r.orientation = .horizontal
        r.spacing = 8
        return r
    }
}

// MARK: Services (system-wide right-click menu + keyboard shortcuts)

let configTemplate = """
# Bonmot advanced settings. Uncomment and change what you need.
# The prompt and translation language are set in Bonmot's Prompt window.

# Rephrase / Translate in Place engine:
# ENGINE="chatgpt"        # chatgpt = ChatGPT app sign-in | claude = Claude subscription via Claude Code (run `claude auth login` once)
# CHATGPT_MODEL=""        # empty = the ChatGPT app's default model
# CHATGPT_EFFORT="low"    # low | medium | high
# CLAUDE_MODEL="sonnet"   # sonnet | haiku | opus

"""

enum Services {
    struct Def { let menu: String; let arg: String; let replaces: Bool; let key: String }
    static let defs = [
        Def(menu: "Rephrase in Claude", arg: "--claude", replaces: false, key: "@~^c"),
        Def(menu: "Rephrase in ChatGPT", arg: "--chatgpt", replaces: false, key: "@~^g"),
        Def(menu: "Rephrase in Place", arg: "", replaces: true, key: "@~^r"),
        Def(menu: "Translate in Place", arg: "--translate", replaces: true, key: "@~^t"),
    ]
    static let dir = NSString(string: "~/Library/Services").expandingTildeInPath
    static func path(_ d: Def) -> String { dir + "/Bonmot - \(d.menu).workflow" }

    /// Writes one Automator Quick Action per action, running the bonmot.sh bundled in this app.
    static func install(bindKeys: Bool) {
        let q = "'" + script.replacingOccurrences(of: "'", with: "'\\''") + "'"
        for d in defs {
            let base = path(d) + "/Contents"
            try? FileManager.default.createDirectory(atPath: base, withIntermediateDirectories: true)
            var svc: [String: Any] = [
                "NSMenuItem": ["default": d.menu], "NSMessage": "runWorkflowAsService",
                "NSSendTypes": ["public.utf8-plain-text"], "NSIconName": "NSActionTemplate",
            ]
            if d.replaces { svc["NSReturnTypes"] = ["public.utf8-plain-text"] }
            write(["NSServices": [svc]], to: base + "/Info.plist")
            write(workflow(command: d.arg.isEmpty ? q : q + " " + d.arg, replaces: d.replaces),
                  to: base + "/document.wflow")
        }
        if bindKeys {   // only the first time, so changes made in System Settings are kept
            for d in defs {
                shell("/usr/bin/defaults", "write", "pbs", "NSServicesStatus", "-dict-add",
                      "\"(null) - \(d.menu) - runWorkflowAsService\"",
                      "{ enabled_context_menu = 1; enabled_services_menu = 1; key_equivalent = \"\(d.key)\"; presentation_modes = { ContextMenu = 1; ServicesMenu = 1; }; }")
            }
        }
        shell("/System/Library/CoreServices/pbs", "-flush")
    }

    static func uninstall() {
        for d in defs { try? FileManager.default.removeItem(atPath: path(d)) }
        shell("/System/Library/CoreServices/pbs", "-flush")
    }

    static func write(_ plist: [String: Any], to file: String) {
        if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
            try? data.write(to: URL(fileURLWithPath: file))
        }
    }

    static func shell(_ args: String...) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: args[0])
        p.arguments = Array(args.dropFirst())
        try? p.run(); p.waitUntilExit()
    }

    /// Automator "Run Shell Script" Quick Action that receives text (stdin) and,
    /// for in-place actions, replaces the selection with the script's output.
    static func workflow(command: String, replaces: Bool) -> [String: Any] {
        let out = replaces ? "com.apple.Automator.text" : "com.apple.Automator.nothing"
        func arg(_ i: Int, _ name: String, _ def: Any) -> [String: Any] {
            ["default value": def, "name": name, "required": "0", "type": "0", "uuid": "\(i)"]
        }
        let action: [String: Any] = [
            "AMAccepts": ["Container": "List", "Optional": true, "Types": ["com.apple.cocoa.string"]],
            "AMActionVersion": "2.0.3",
            "AMApplication": ["Automator"],
            "AMParameterProperties": ["COMMAND_STRING": [:], "CheckedForUserDefaultShell": [:],
                                      "inputMethod": [:], "shell": [:], "source": [:]],
            "AMProvides": ["Container": "List", "Types": ["com.apple.cocoa.string"]],
            "ActionBundlePath": "/System/Library/Automator/Run Shell Script.action",
            "ActionName": "Run Shell Script",
            "ActionParameters": ["COMMAND_STRING": command, "CheckedForUserDefaultShell": true,
                                 "inputMethod": 0, "shell": "/bin/zsh", "source": ""],
            "BundleIdentifier": "com.apple.RunShellScript",
            "CFBundleVersion": "2.0.3",
            "CanShowSelectedItemsWhenRun": false,
            "CanShowWhenRun": true,
            "Category": ["AMCategoryUtilities"],
            "Class Name": "RunShellScriptAction",
            "InputUUID": UUID().uuidString, "OutputUUID": UUID().uuidString, "UUID": UUID().uuidString,
            "UnlocalizedApplications": ["Automator"],
            "Keywords": ["Shell", "Script", "Command", "Run", "Unix"],
            "arguments": ["0": arg(0, "inputMethod", 0), "1": arg(1, "CheckedForUserDefaultShell", false),
                          "2": arg(2, "source", ""), "3": arg(3, "COMMAND_STRING", ""),
                          "4": arg(4, "shell", "/bin/sh")],
            "conversionLabel": 0,
            "isViewVisible": 1,
            "location": "309.000000:305.000000",
            "nibPath": "/System/Library/Automator/Run Shell Script.action/Contents/Resources/Base.lproj/main.nib",
        ]
        return [
            "AMApplicationBuild": "534", "AMApplicationVersion": "2.10", "AMDocumentVersion": "2",
            "actions": [["action": action, "isViewVisible": 1]],
            "connectors": [:],
            "workflowMetaData": [
                "applicationBundleIDsByPath": [:], "applicationPaths": [],
                "inputTypeIdentifier": "com.apple.Automator.text", "outputTypeIdentifier": out,
                "presentationMode": 11, "processesInput": false,
                "serviceInputTypeIdentifier": "com.apple.Automator.text", "serviceOutputTypeIdentifier": out,
                "serviceProcessesInput": false, "systemImageName": "NSActionTemplate",
                "useAutomaticInputType": false, "workflowTypeIdentifier": "com.apple.Automator.servicesMenu",
            ],
        ]
    }
}

// MARK: main

if CommandLine.arguments.contains("--uninstall") {   // used by install.sh --uninstall
    Services.uninstall()
    try? SMAppService.mainApp.unregister()
    print("Bonmot shortcuts removed.")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
// Dev aid: BONMOT_SNAPSHOT=/path.png renders the Prompt window to an image and exits.
if let path = ProcessInfo.processInfo.environment["BONMOT_SNAPSHOT"] {
    let w = PromptWindow()
    w.window.appearance = NSAppearance(named: .aqua)
    w.window.contentView?.layoutSubtreeIfNeeded()
    if let v = w.window.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
    exit(0)
}
app.run()
