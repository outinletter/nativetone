import UIKit

final class KeyboardViewController: UIInputViewController {
    private enum Layer { case letters, numbers, symbols }

    private struct Pending {
        let original: String   // exact text (incl. whitespace) of the current line that will be replaced
        let result: RewriteResult
    }

    private static let barHeight: CGFloat = 68
    private static let barOverhang: CGFloat = 17
    private let bar = SuggestionBarView(overhang: KeyboardViewController.barOverhang)
    private let keysStack = UIStackView()
    private let keyArea = KeyAreaView()
    private var layer: Layer = .letters
    private var shifted = false
    private var capsLock = false
    private var letterBases: [(button: KeyButton, base: String)] = []
    private var shiftButton: KeyButton?

    private enum Language { case english, korean, japanese, chinese }
    private var language: Language = .english
    private var availableLanguages: [Language] = []
    private var restoredLanguage = false

    private static func language(named name: String) -> Language? {
        switch name {
        case "english": return .english
        case "korean": return .korean
        case "japanese": return .japanese
        case "chinese": return .chinese
        default: return nil
        }
    }

    private var languageName: String {
        switch language {
        case .english: return "english"
        case .korean: return "korean"
        case .japanese: return "japanese"
        case .chinese: return "chinese"
        }
    }
    private var kanaMode = AppSettings.japaneseLayout == .kana
    private var composer = HangulComposer()
    private var latin = LatinComposer()

    private var aiOn: Bool { AppSettings.aiEnabled }
    /// Korean / Japanese / Chinese letters are composed in a one-word buffer that is mirrored into the host field.
    private var isCompose: Bool { language != .english }
    private var composeText: String {
        switch language {
        case .korean: return composer.text
        case .english, .japanese, .chinese: return latin.text
        }
    }
    private var sourceCode: String? {
        switch language {
        case .english: return nil
        case .korean: return "ko"
        case .japanese: return "ja"
        case .chinese: return "zh"
        }
    }
    private func composeClear() {
        composer.clear(); latin.clear()
        if language == .chinese { cancelHanzi(); bar.candidates = [] }
    }
    private func languages() -> [Language] {
        let on = AppSettings.inputLanguages
        var list: [Language] = [.english]
        if on.contains(.korean) { list.append(.korean) }
        if on.contains(.japanese) { list.append(.japanese) }
        if on.contains(.chinese) { list.append(.chinese) }
        return list
    }
    /// The mic (dictation) key listens in the language of the layout that is showing.
    override var primaryLanguage: String? {
        get {
            switch language {
            case .english: return "en-US"
            case .korean: return "ko-KR"
            case .japanese: return "ja-JP"
            case .chinese: return "zh-CN"
            }
        }
        set { }
    }
    private var heightConstraint: NSLayoutConstraint!
    private weak var numberRow: UIStackView?
    private var keysTop: NSLayoutConstraint!
    /// Vertical gap between key rows.
    private static let rowGap: CGFloat = 7
    private var returnButton: KeyButton?
    private static let shiftedJamo: [String: String] = [
        "ㅂ": "ㅃ", "ㅈ": "ㅉ", "ㄷ": "ㄸ", "ㄱ": "ㄲ", "ㅅ": "ㅆ", "ㅐ": "ㅒ", "ㅔ": "ㅖ",
    ]

    private var tone = AppSettings.tone

    /// The word being composed, exactly as it currently sits in the host field.
    private var shown = ""
    /// Last applied conversion, kept so the undo button can restore the original.
    private var lastApplied: (original: String, result: String)?
    /// Converted sentences already placed in the field (most recent last); they are never re-converted when text is added after them.
    private var appliedTexts: [String] = []
    private var pending: Pending?
    private var task: Task<Void, Never>?
    private var autoTimer: Timer?
    private var cache: [String: RewriteResult] = [:]
    private var lastShiftTap = Date.distantPast

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = KeyboardTheme.background

        bar.translatesAutoresizingMaskIntoConstraints = false
        keysStack.axis = .vertical
        keysStack.spacing = Self.rowGap
        keysStack.distribution = .fillEqually
        keysStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bar)
        keyArea.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyArea)
        keyArea.addSubview(keysStack)

        // The space above the first key row matches the gap between rows.
        keysTop = keysStack.topAnchor.constraint(equalTo: bar.bottomAnchor, constant: Self.rowGap)
        heightConstraint = view.heightAnchor.constraint(equalToConstant: currentHeight())
        heightConstraint.priority = .init(999)
        NSLayoutConstraint.activate([
            heightConstraint,
            // Native-tone strip sits at the very top of the keyboard; the Korean compose buffer is below it.
            bar.topAnchor.constraint(equalTo: view.topAnchor, constant: -Self.barOverhang),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: Self.barHeight + Self.barOverhang),
            keysTop,
            keyArea.topAnchor.constraint(equalTo: bar.bottomAnchor),
            keyArea.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyArea.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            keysStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            keysStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
            keysStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
        ])

        bar.setTone(tone)
        bar.onTrigger = { [weak self] in
            guard let self else { return }
            if self.bar.canPaste { self.pasteFromClipboard() } else { self.triggerRewrite() }
        }
        bar.onPaste = { [weak self] in self?.pasteFromClipboard() }
        bar.onApply = { [weak self] in self?.applySuggestion() }
        bar.onToneTap = { [weak self] in self?.cycleTone() }
        bar.onUndo = { [weak self] in self?.undoApply() }
        bar.onClear = { [weak self] in self?.clearSentence() }
        bar.onCaretTap = { [weak self] in self?.moveHostCursor(to: $0) }
        bar.onWordSelect = { [weak self] in self?.selectWord(at: $0) }
        bar.onSelectAll = { [weak self] in self?.selectAll() }
        bar.onStateChange = { [weak self] in self?.updateReturnLabel() }

        bar.onCandidate = { [weak self] in self?.applyCandidate(at: $0) }
        requestSupplementaryLexicon { [weak self] lexicon in
            DispatchQueue.main.async { self?.lexicon = lexicon }
        }

        rebuildKeys()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        Haptics.enabled = AppSettings.haptics
        Haptics.level = AppSettings.hapticLevel
        KeyButton.popupEnabled = AppSettings.keyPopup
        tone = AppSettings.tone
        bar.setTone(tone)
        bar.autoMode = AppSettings.autoSuggest
        bar.aiEnabled = AppSettings.aiEnabled
        let kana = AppSettings.japaneseLayout == .kana
        if kana != kanaMode {
            kanaMode = kana
            if language == .japanese { rebuildKeys() }
        }
        let langs = languages()
        if langs != availableLanguages {
            availableLanguages = langs
            if !restoredLanguage {
                restoredLanguage = true
                if let saved = Self.language(named: AppSettings.lastLanguage), langs.contains(saved) {
                    language = saved
                    latin.japanese = saved == .japanese
                }
            }
            if !langs.contains(language) {
                language = .english
                composeClear()
            }
            rebuildKeys()
        }
        finishWord()
        clearCandidates()
        lastCorrection = nil
        refreshPasteHint()
        refreshMirror()
        heightConstraint.constant = currentHeight()
        bar.set(.idle)
        updateAutoShift()
    }

    /// The system's screen-edge gestures hold back touches on the outermost keys; deliver them at once.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        finishWord()     // never leave a marked word behind when switching keyboards
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        // Reading the field's text is a slow cross-process call. Skip it for our own keystrokes
        // so fast typing stays smooth; only outside changes (cursor moves, paste, dictation) are checked.
        guard Date() > ownUntil, !syncPending else { return }
        updateAutoShift()
        refreshPasteHint()
        scheduleMirror()
        scheduleCandidates()
        // The cursor was moved (or the field changed) behind our back: the word buffer no longer matches the field.
        if !shown.isEmpty, Date() > ownUntil {
            let before = textDocumentProxy.documentContextBeforeInput ?? ""
            if !before.hasSuffix(shown) { finishWord() }
        }
    }

    // MARK: - Typed-text mirror in the bar

    private var mirrorTimer: Timer?
    private var mirrorText = ""
    private var mirrorCaret = 0
    private var mirrorMovable = true
    /// Selection made by double / triple tap in the bar (host fields cannot be given a selection by a keyboard,
    /// so it is kept here and shown as a highlight). Indices are characters of `mirrorText`.
    private var selection: Range<Int>?

    private func setSelection(_ r: Range<Int>?) {
        selection = r
        bar.setSelection(r)
    }

    private var selectedMirrorText: String? {
        guard let sel = selection, sel.upperBound <= mirrorText.count else { return nil }
        return String(Array(mirrorText)[sel])
    }

    /// Double tap: select the word at `index`.
    private func selectWord(at index: Int) {
        refreshMirror()
        guard mirrorMovable, !mirrorText.isEmpty else { return }
        var found: Range<Int>?
        let text = mirrorText
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .byWords) { _, r, _, stop in
            let lo = text.distance(from: text.startIndex, to: r.lowerBound)
            let hi = text.distance(from: text.startIndex, to: r.upperBound)
            if index >= lo && index <= hi { found = lo..<hi; stop = true }
        }
        finishWord()
        invalidateSuggestion()
        setSelection(found)
        if found != nil { scheduleAutoSuggest() }
    }

    /// Triple tap: select the whole line.
    private func selectAll() {
        refreshMirror()
        guard mirrorMovable, !mirrorText.isEmpty else { return }
        finishWord()
        invalidateSuggestion()
        setSelection(0..<mirrorText.count)
        scheduleAutoSuggest()
    }

    /// Typing, delete or paste over a selection removes it from the field first. Returns true if something was removed.
    @discardableResult
    private func deleteSelection() -> Bool {
        guard let sel = selection else { return false }          // the common case: do nothing, and nothing redraws
        guard sel.upperBound <= mirrorText.count else { setSelection(nil); return false }
        finishWord()
        let offset = sel.upperBound - mirrorCaret
        if offset != 0 {
            ownUntil = Date().addingTimeInterval(0.5)
            liveValid = false; textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
        }
        for _ in 0..<sel.count { ownDelete() }
        var chars = Array(mirrorText)
        chars.removeSubrange(sel)
        mirrorText = String(chars)
        mirrorCaret = sel.lowerBound
        setSelection(nil)
        bar.setComposing(mirrorText, caret: mirrorCaret)
        return true
    }

    /// Reading the field is slow, so the bar catches up a moment after typing pauses.
    private func scheduleMirror() {
        mirrorTimer?.invalidate()
        mirrorTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: false) { [weak self] _ in
            self?.refreshMirror()
        }
    }

    /// Shows the line around the cursor (what is in the host field) with a caret in the bar.
    private func refreshMirror() {
        mirrorTimer?.invalidate()
        let previousMirror = mirrorText
        guard aiOn else {
            mirrorText = ""; mirrorCaret = 0
            setSelection(nil)
            bar.setComposing("", caret: 0)
            return
        }
        flushSync()
        if let sel = textDocumentProxy.selectedText, !sel.isEmpty {
            mirrorText = sel; mirrorCaret = sel.count; mirrorMovable = false
        } else {
            // The whole line around the cursor, so earlier sentences stay visible as more are added.
            let before = textDocumentProxy.documentContextBeforeInput ?? ""
            let after = textDocumentProxy.documentContextAfterInput ?? ""
            let head = before.components(separatedBy: "\n").last ?? ""
            let tail = after.components(separatedBy: "\n").first ?? ""
            mirrorText = head + tail
            mirrorCaret = head.count
            mirrorMovable = true
            liveHead = head; liveTail = tail; liveValid = true
        }
        if mirrorMovable == false { liveValid = false }
        if selection != nil, mirrorText != previousMirror { setSelection(nil) }
        if !pendingSyllable.isEmpty, liveValid {
            showLiveComposing()
        } else {
            bar.setComposing(mirrorText, caret: mirrorCaret)
        }
    }

    /// The x icon: deletes the whole line shown in the bar from the host field.
    private func clearSentence() {
        setSelection(nil)
        autoTimer?.invalidate()
        task?.cancel()
        finishWord()
        refreshMirror()                      // make sure the bar's picture of the sentence is current
        invalidateSuggestion()
        if !mirrorMovable {
            ownDelete()                      // a selection: deleting once removes it all
        } else {
            let tail = mirrorText.count - mirrorCaret
            if tail > 0 {
                ownUntil = Date().addingTimeInterval(0.5)
                liveValid = false; textDocumentProxy.adjustTextPosition(byCharacterOffset: tail)
            }
            for _ in 0..<mirrorText.count { ownDelete() }
        }
        bar.set(.idle)
        updateAutoShift()
        refreshMirror()
    }

    /// A tap on the typed text in the bar moves the cursor in the host field to that spot.
    private func moveHostCursor(to index: Int) {
        guard mirrorMovable else { return }
        if selection != nil { setSelection(nil) }
        let offset = index - mirrorCaret
        guard offset != 0 else { return }
        invalidateSuggestion()
        finishWord()
        ownUntil = Date().addingTimeInterval(0.5)
        liveValid = false; textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
        mirrorCaret = index
        bar.setComposing(mirrorText, caret: index)
    }

    // MARK: - Paste

    /// `hasStrings` does not read the clipboard, so it does not trigger the system paste prompt.
    private func refreshPasteHint() {
        bar.canPaste = aiOn && hasFullAccess && UIPasteboard.general.hasStrings
            && currentLine().isEmpty && (textDocumentProxy.documentContextBeforeInput ?? "").isEmpty
    }

    /// Puts the clipboard text into the field and converts it right away.
    private func pasteFromClipboard() {
        guard hasFullAccess else {
            bar.set(.message(L("설정에서 '전체 접근 허용'을 켜주세요", "Turn on 'Allow Full Access' in Settings")))
            return
        }
        guard let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            bar.set(.message(L("클립보드에 붙여넣을 글이 없어요", "Nothing to paste")))
            return
        }
        guard text.count <= AppConfig.maxInputLength else {
            bar.set(.message(L("글이 너무 길어요", "The text is too long")))
            return
        }
        deleteSelection()
        invalidateSuggestion()
        finishWord()
        ownInsert(text)
        bar.canPaste = false
        scheduleMirror()
        // Give the host a moment to report the new text before reading the sentence back.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.triggerRewrite() }
    }

    // MARK: - Typing straight into the host field

    private var ownUntil = Date.distantPast

    private func ownInsert(_ s: String) {
        ownUntil = Date().addingTimeInterval(0.5)
        textDocumentProxy.insertText(s)
        if liveValid {
            liveHead += s
            if s.contains("\n") { liveHead = liveHead.components(separatedBy: "\n").last ?? "" }
        }
    }

    private func ownDelete() {
        ownUntil = Date().addingTimeInterval(0.5)
        textDocumentProxy.deleteBackward()
        if liveValid { if liveHead.isEmpty { liveValid = false } else { liveHead.removeLast() } }
    }

    /// Shows the line with the composing syllable at the caret in the bar, without reading the field.
    private func showLiveComposing() {
        guard aiOn, liveValid, selection == nil, liveHead.hasSuffix(shown) else { scheduleMirror(); return }
        let head = String(liveHead.dropLast(shown.count)) + composer.committed + pendingSyllable
        bar.setComposing(head + liveTail, caret: head.count)
    }

    /// Makes the host field show the current word buffer. Keys typed within a few milliseconds of each other
    /// are folded into one update, so a fast burst costs one delete/insert round trip instead of one per key.
    private var syncPending = false
    /// The line around the cursor as last read from the field, kept current by our own inserts and deletes
    /// so the bar can show the composing syllable at once without asking the host app.
    private var liveHead = "", liveTail = "", liveValid = false
    private func syncField() {
        guard !syncPending else { return }
        syncPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) { [weak self] in self?.flushSync() }
    }

    /// Applies a pending update now. Everything that reads or edits the field calls this first.
    private func flushSync() {
        guard syncPending else { return }
        syncPending = false
        applyToField(fieldTarget)
    }

    /// Korean with the bar on: the syllable still being composed lives only in the bar, and the field gets
    /// finished syllables only. A key then costs at most one insert, and nothing while a syllable is built.
    private var barComposes: Bool { aiOn && (language == .korean || !composer.isEmpty) }
    private var fieldTarget: String { barComposes ? composer.committed : composeText }
    private var pendingSyllable: String { barComposes ? composer.composing : "" }

    /// Brings the field's copy of the current word (`shown`) to `new` with the fewest deletes and inserts.
    private func applyToField(_ new: String) {
        guard new != shown else { return }
        let old = Array(shown), neu = Array(new)
        var keep = 0
        while keep < old.count, keep < neu.count, old[keep] == neu[keep] { keep += 1 }
        for _ in 0..<(old.count - keep) { ownDelete() }
        let rest = String(neu[keep...])
        if !rest.isEmpty { ownInsert(rest) }
        shown = new
    }

    /// When typing pauses, the syllable shown only in the bar is put into the field too, so tapping the host
    /// app's send button right after the last key does not drop it. The next key's sync takes it back out.
    private var idleCommit: DispatchWorkItem?
    private func scheduleIdleCommit() {
        idleCommit?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.barComposes, !self.composer.composing.isEmpty else { return }
            self.flushSync()
            self.applyToField(self.composer.text)
        }
        idleCommit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    /// The word is done (space, punctuation, return, cursor move, language switch): its text simply stays in the field.
    private func finishWord() {
        if language == .japanese, latin.finalizeN() { syncField() }
        flushSync()
        if !composer.isEmpty { applyToField(composer.text) }   // the syllable shown in the bar goes into the field
        composeClear()
        shown = ""
    }

    /// Height from the app setting, plus room for the Korean compose bar.
    private func currentHeight() -> CGFloat {
        // The taller bar is added on top so the keys keep their size.
        // (rowGap - 4): the top gap grew from 4pt to the row gap; add it so the keys keep their size.
        let base = AppSettings.keyboardHeight.points + (Self.barHeight - 44) + (Self.rowGap - 4)
        // Reserve the row's height on every page so switching to numbers/symbols keeps the keyboard height.
        guard reservesNumberRow else { return base }
        // A shorter extra row (a fraction of a letter row; 4 rows + 3 gaps share the key area) plus its gap.
        let rowHeight = (AppSettings.keyboardHeight.points - 44 - 8 - 3 * Self.rowGap) / 4
        return base + rowHeight * Self.numberRowScale + Self.rowGap
    }

    /// The optional 1–0 row sits above the letters (not on the number/symbol pages or the kana pad).
    /// Height of the 1–0 row relative to a letter row.
    private static let numberRowScale: CGFloat = 0.80

    /// The keyboard keeps room for the number row on every page while the option is on.
    private var reservesNumberRow: Bool {
        AppSettings.showNumberRow && !(language == .japanese && AppSettings.japaneseLayout == .kana)
    }

    private var showsNumberRow: Bool {
        reservesNumberRow
    }

    // MARK: - Rewrite

    /// What a conversion would replace: the selected text, or else the current sentence before the cursor
    /// (everything after the last sentence end or line break, without its leading whitespace).
    private func currentLine() -> String {
        flushSync()
        if let picked = selectedMirrorText { return picked }
        if let sel = textDocumentProxy.selectedText, !sel.isEmpty { return sel }
        let before = (textDocumentProxy.documentContextBeforeInput ?? "") + pendingSyllable
        let after = textDocumentProxy.documentContextAfterInput ?? ""
        return sentenceHead(of: before) + sentenceTail(before: before, after: after)
    }

    /// The rest of the sentence to the right of the cursor, so a sentence edited in the middle is converted whole.
    /// Empty when the cursor already sits after a sentence end.
    private func sentenceTail(before: String, after: String) -> String {
        let enders: Set<Character> = [".", "!", "?", "。", "！", "？"]
        var trimmed = Substring(before)
        while let last = trimmed.last, last == " " || last == "\u{3000}" { trimmed = trimmed.dropLast() }
        if let last = trimmed.last, enders.contains(last) || last == "\n" { return "" }
        if trimmed.isEmpty && !before.isEmpty { return "" }
        var tail = ""
        for ch in after {
            if ch == "\n" { break }
            tail.append(ch)
            if enders.contains(ch) { break }
        }
        return tail
    }

    /// The sentence being typed: everything after the previous sentence end or line break. Sentence-ending marks
    /// and spaces at the very end still belong to it, so "…です。" is converted as a whole instead of vanishing.
    private func sentenceHead(of fullBefore: String) -> String {
        // Text that was already converted stays out of the way: once new text follows it, only the new text
        // counts as the sentence being typed, so converting it never rewrites what was applied earlier.
        var before = fullBefore
        var floor = fullBefore.startIndex
        for t in appliedTexts where !t.isEmpty {
            if let r = fullBefore.range(of: t, options: .backwards),
               r.upperBound < fullBefore.endIndex, r.upperBound > floor {
                floor = r.upperBound
            }
        }
        if floor > fullBefore.startIndex { before = String(fullBefore[floor...]) }
        let enders: Set<Character> = [".", "!", "?", "。", "！", "？"]
        var core = Substring(before)
        while let last = core.last, last != "\n", enders.contains(last) || last == " " || last == "\u{3000}" {
            core = core.dropLast()
        }
        var seg = Substring(before)
        if let i = core.lastIndex(where: { enders.contains($0) || $0 == "\n" }) {
            seg = before[before.index(after: i)...]
        }
        return String(seg.drop(while: { $0 == " " || $0 == "\t" || $0 == "\u{3000}" }))
    }

    /// `auto` = fired by the typing-pause timer (quiet about empty/short input); otherwise by tapping the bar.
    private func triggerRewrite(auto: Bool = false) {
        autoTimer?.invalidate()
        guard aiOn else { return }
        let line = currentLine()
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)

        if auto {
            // Only suggest for something sentence-like, and not for text we already handled.
            let longEnough: Bool
            switch language {
            case .korean, .japanese, .chinese: longEnough = !trimmed.isEmpty // live translation: any pause converts
            case .english: longEnough = trimmed.split(separator: " ").count >= 2
            }
            // Text that was just applied (with its parentheses) must not be converted again.
            guard hasFullAccess, longEnough, !appliedTexts.contains(trimmed),
                  trimmed.count <= AppConfig.maxInputLength else { return }
        } else {
            guard hasFullAccess else {
                bar.set(.message(L("설정에서 '전체 접근 허용'을 켜주세요", "Turn on 'Allow Full Access' in Settings")))
                return
            }
            guard !trimmed.isEmpty else {
                bar.set(.message(L("교정할 문장을 먼저 입력하세요", "Type a sentence first")))
                return
            }
        }

        let selectedTone = tone
        let cacheKey = "fast2|\(AppSettings.targetLanguage.rawValue)|\(AppSettings.extraLanguage?.rawValue ?? "-")|\(sourceCode ?? "en")|\(selectedTone.rawValue)|\(AppSettings.explainLanguage.rawValue)|\(trimmed)"
        task?.cancel()
        pending = nil

        if let cached = cache[cacheKey] ?? AppSettings.cachedResult(for: cacheKey) {
            show(cached, line: line, trimmed: trimmed)
            return
        }

        bar.set(.loading)
        task = Task { [weak self] in
            do {
                let extra = AppSettings.extraLanguage
                async let main = NativeToneClient.shared.rewrite(
                    text: trimmed,
                    tone: selectedTone,
                    context: AppSettings.recentContext,
                    explainLanguage: AppSettings.explainLanguage,
                    fast: true,
                    source: sourceCode
                )
                var r = try await main
                var complete = true
                if let extra, extra != AppSettings.targetLanguage {
                    // Translate the sentence that will be sent, not the original, so both halves say the same thing.
                    // Korean typed by the user needs no round trip: it already is the Korean version.
                    var gloss: String? = extra == .korean && sourceCode == "ko" ? trimmed : nil
                    if gloss == nil {
                        gloss = try? await NativeToneClient.shared.rewrite(
                            text: r.best, tone: selectedTone, context: nil,
                            explainLanguage: AppSettings.explainLanguage,
                            fast: true, source: nil, target: extra).best
                        complete = gloss != nil
                    }
                    if let gloss, gloss != r.best {
                        r = RewriteResult(best: "\(r.best) (\(gloss))", alternatives: r.alternatives, changes: r.changes)
                    }
                }
                guard let self, !Task.isCancelled else { return }
                if self.cache.count > 30 { self.cache.removeAll() }
                if complete {
                    self.cache[cacheKey] = r
                    AppSettings.storeResult(r, for: cacheKey)
                }
                self.show(r, line: line, trimmed: trimmed)
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.bar.set(.message(error.localizedDescription))
            }
        }
    }

    private func show(_ r: RewriteResult, line: String, trimmed: String) {
        guard currentLine() == line else { return }   // typed more while the request was in flight
        if r.best == trimmed {
            pending = nil
            bar.set(.ok(L("이미 자연스러운 문장이에요", "Already sounds natural")))
        } else {
            pending = Pending(original: line, result: r)
            bar.set(.result(r.best))
        }
    }

    /// Replaces the sentence in the host field with the suggestion; the undo button can bring the original back.
    private func applySuggestion() {
        guard let p = pending else { return }
        // Make sure the text hasn't changed since the suggestion was requested.
        guard currentLine() == p.original else {
            pending = nil
            bar.set(.message(L("문장이 바뀌었어요. 바를 다시 탭하세요", "The text changed. Tap the bar again")))
            return
        }
        finishWord()
        if let sel = selection, selectedMirrorText == p.original {
            // Replace the highlighted part only.
            let offset = sel.upperBound - mirrorCaret
            if offset != 0 {
                ownUntil = Date().addingTimeInterval(0.5)
                liveValid = false; textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
            }
            for _ in 0..<sel.count { ownDelete() }
            ownInsert(p.result.best)
            AppSettings.queueKeyboardResult(p.result.best, tone: tone)
            AppSettings.addRecentContext(p.result.best)
            pending = nil
            setSelection(nil)
            bar.set(.idle)
            lastApplied = (p.original, p.result.best)
            bar.setUndoAvailable(true)
            updateAutoShift()
            scheduleMirror()
            return
        }
        let hasSelection = !(textDocumentProxy.selectedText ?? "").isEmpty
        let trailing = String(p.original.reversed().prefix(while: { $0 == " " || $0 == "\n" }).reversed())
        let output = p.result.best + (hasSelection ? "" : trailing)
        if !hasSelection {
            // The sentence may extend to the right of the cursor: step to its end, then replace all of it.
            let tail = sentenceTail(before: textDocumentProxy.documentContextBeforeInput ?? "",
                                    after: textDocumentProxy.documentContextAfterInput ?? "")
            if !tail.isEmpty {
                ownUntil = Date().addingTimeInterval(0.5)
                liveValid = false; textDocumentProxy.adjustTextPosition(byCharacterOffset: tail.count)
            }
            for _ in 0..<p.original.count { ownDelete() }
        }
        ownInsert(output)
        AppSettings.queueKeyboardResult(p.result.best, tone: tone)
        AppSettings.addRecentContext(p.result.best)
        pending = nil
        bar.set(.idle)
        lastApplied = (p.original, output)
        appliedTexts.append(p.result.best)
        if appliedTexts.count > 8 { appliedTexts.removeFirst() }
        bar.setUndoAvailable(true)
        updateAutoShift()
        scheduleMirror()
    }

    private func undoApply() {
        guard let a = lastApplied else { return }
        lastApplied = nil
        bar.setUndoAvailable(false)
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        guard before.hasSuffix(a.result) else { return }
        for _ in 0..<a.result.count { ownDelete() }
        ownInsert(a.original)
        AppSettings.dropLastContext()
        bar.set(.idle)
        updateAutoShift()
        scheduleMirror()
    }

    private func invalidateSuggestion() {
        task?.cancel()
        if lastApplied != nil { lastApplied = nil; bar.setUndoAvailable(false) }
        if pending != nil { pending = nil }
        switch bar.state {
        case .idle: break
        default: bar.set(.idle)
        }
    }

    private func cycleTone() {
        tone = tone.next
        AppSettings.tone = tone
        bar.setTone(tone)
        // Re-run immediately if a suggestion is showing.
        switch bar.state {
        case .result, .ok: triggerRewrite()
        default: break
        }
    }

    /// SmartBoard-style: once typing pauses, a natural version appears above the keys by itself.
    private func scheduleAutoSuggest() {
        scheduleMirror()
        scheduleCandidates()
        autoTimer?.invalidate()
        if hanziMode {
            scheduleHanzi()
            // Pinyin still being chosen, or Chinese into Chinese: nothing to rewrite yet.
            if !pinyinBuffer.isEmpty || AppSettings.targetLanguage == .chinese { return }
        }
        guard aiOn, AppSettings.autoSuggest, hasFullAccess else { return }
        autoTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            self?.triggerRewrite(auto: true)
        }
    }

    // MARK: - Chinese character candidates (pinyin -> hanzi)

    /// Chinese layout: the typed pinyin is converted to characters, offered as candidates above the keys.
    /// With another rewrite language, the characters are then rewritten like any other sentence.
    private var hanziMode: Bool {
        language == .chinese && aiOn && hasFullAccess
    }
    /// Space, punctuation or return pressed before the candidates arrived: the first one is taken when they do.
    private var pendingKey: String?
    private var hanziWork: DispatchWorkItem?
    private var hanziTask: Task<Void, Never>?
    private var hanziFor = ""
    private var hanziCache: [String: [String]] = [:]

    private var pinyinBuffer: String { latin.text.trimmingCharacters(in: .whitespaces) }

    private func cancelHanzi() {
        hanziWork?.cancel(); hanziTask?.cancel()
        hanziFor = ""
        pendingKey = nil
    }

    private var pinyinIsConvertible: Bool {
        let pinyin = pinyinBuffer
        return !pinyin.isEmpty && pinyin.count <= 60 && pinyin.allSatisfy { $0.isASCII && ($0.isLetter || $0 == "'") }
    }

    private func scheduleHanzi(after delay: TimeInterval = 0.25) {
        cancelHanzi()
        let pinyin = pinyinBuffer
        guard pinyinIsConvertible else {
            bar.candidates = []
            return
        }
        if let cached = hanziCache[pinyin] { hanziFor = pinyin; bar.candidates = cached; return }
        bar.candidates = []
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.hanziTask = Task { [weak self] in
                let list = (try? await NativeToneClient.shared.hanzi(pinyin: pinyin)) ?? []
                guard let self, !Task.isCancelled, self.pinyinBuffer == pinyin, !list.isEmpty else { return }
                if self.hanziCache.count > 60 { self.hanziCache.removeAll() }
                self.hanziCache[pinyin] = list
                self.hanziFor = pinyin
                self.bar.candidates = list
                if let key = self.pendingKey { self.commitHanzi(then: key) }
            }
        }
        hanziWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Replaces the typed pinyin in the field with the chosen characters. Returns false when there is nothing to pick.
    @discardableResult
    private func commitHanzi(at index: Int) -> Bool {
        guard hanziMode, index < bar.candidates.count, !hanziFor.isEmpty, hanziFor == pinyinBuffer else { return false }
        let chosen = bar.candidates[index]
        flushSync()
        latin.clear()
        applyToField("")          // takes the pinyin out of the field
        ownInsert(chosen)
        shown = ""
        cancelHanzi()
        bar.candidates = []
        invalidateSuggestion()
        scheduleAutoSuggest()
        return true
    }

    /// Takes the first candidate for a space, punctuation mark or return. Space and return only confirm
    /// (so return does not send the message before the characters were seen); punctuation is typed after.
    @discardableResult
    private func commitHanzi(then key: String) -> Bool {
        guard commitHanzi(at: 0) else { return false }
        if key != " " && key != "\n" {
            ownInsert(key)
            scheduleAutoSuggest()
        }
        return true
    }

    // MARK: - Word suggestions and auto-correct (on device, UITextChecker)

    private let checker = UITextChecker()
    private var lexicon: UILexicon?
    private var candidateWork: DispatchWorkItem?
    private var candidateWord = ""
    /// The last automatic fix, so one backspace right after it brings the typed word back.
    private var lastCorrection: (original: String, inserted: String)?
    /// Words the user restored; they are not corrected again.
    private var keptWords: Set<String> = []

    /// UITextChecker covers English here; it has no Korean (see KoreanWords).
    private var checkerLanguage: String? {
        language == .english && UITextChecker.availableLanguages.contains("en_US") ? "en_US" : nil
    }

    /// Fields that ask for no correction (addresses, codes, user names) are left alone.
    private var allowsWordHelp: Bool {
        if textDocumentProxy.autocorrectionType == .no { return false }
        switch textDocumentProxy.keyboardType {
        case .emailAddress, .URL: return false
        default: return true
        }
    }

    /// The word right before the caret, including a Korean syllable that is so far only in the bar.
    private func currentWord() -> String {
        flushSync()
        var before = textDocumentProxy.documentContextBeforeInput ?? ""
        if language == .korean, !composer.isEmpty, before.hasSuffix(shown) {
            before = String(before.dropLast(shown.count)) + composer.committed + composer.composing
        }
        return String(before.reversed().prefix { $0.isLetter || $0 == "'" || $0 == "’" }.reversed())
    }

    private func clearCandidates() {
        candidateWork?.cancel()
        candidateWord = ""
        bar.candidates = []
    }

    /// Looked up only after a very short pause, so a fast burst of keys costs nothing extra.
    private func scheduleCandidates() {
        candidateWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.updateCandidates() }
        candidateWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
    }

    private func updateCandidates() {
        if hanziMode { return }     // Chinese candidates are managed by scheduleHanzi
        if language == .japanese {
            // Emoji that fit the end of the kana typed so far; they go in after the text when tapped.
            let typed = String(latin.text.prefix(latin.caretIndex))
            guard AppSettings.autoComplete, allowsWordHelp, selection == nil else { clearCandidates(); return }
            let found = JapaneseEmoji.suggestions(endingOf: typed)
            candidateWord = ""
            bar.candidates = found
            return
        }
        let korean = language == .korean
        guard AppSettings.autoComplete, allowsWordHelp, selection == nil, korean || checkerLanguage != nil else { clearCandidates(); return }
        let word = currentWord()
        guard !word.isEmpty else { clearCandidates(); return }
        var found = lexiconMatches(word)
        if korean {
            found += KoreanWords.suggestions(for: word, limit: 2)
        } else if let lang = checkerLanguage {
            let range = NSRange(location: 0, length: word.utf16.count)
            if checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: lang).location != NSNotFound {
                found += (checker.guesses(forWordRange: range, in: word, language: lang) ?? []).prefix(2)
            }
            found += (checker.completions(forPartialWordRange: range, in: word, language: lang) ?? []).prefix(3)
        }
        var list = [word]
        for w in found where !list.contains(w) && list.count < 3 { list.append(w) }
        candidateWord = word
        bar.candidates = list.count > 1 ? list : []
    }

    /// Text replacements and names the user saved on this device.
    private func lexiconMatches(_ word: String) -> [String] {
        let key = word.lowercased()
        return (lexicon?.entries ?? []).filter { $0.userInput.lowercased() == key && $0.documentText != word }.map(\.documentText)
    }

    private func applyCandidate(at index: Int) {
        guard index < bar.candidates.count else { return }
        if language == .chinese { commitHanzi(at: index); return }
        let chosen = bar.candidates[index]
        if language == .japanese {
            finishWord()
            invalidateSuggestion()
            ownInsert(chosen)
            clearCandidates()
            scheduleAutoSuggest()
            return
        }
        finishWord()
        guard currentWord() == candidateWord, !candidateWord.isEmpty else { clearCandidates(); return }
        invalidateSuggestion()
        lastCorrection = nil
        if chosen == candidateWord {
            keptWords.insert(chosen)
        } else {
            for _ in 0..<candidateWord.count { ownDelete() }
            ownInsert(chosen)
        }
        ownInsert(" ")
        clearCandidates()
        updateAutoShift()
        scheduleAutoSuggest()
    }

    /// English only: called before a space or punctuation mark goes in.
    private func autoCorrect(before boundary: String) {
        guard AppSettings.autoCorrect, language == .english, allowsWordHelp,
              [" ", ".", ",", "?", "!", "\n"].contains(boundary), let lang = checkerLanguage else { return }
        let word = currentWord()
        guard !word.isEmpty, !keptWords.contains(word) else { return }
        // Contact names are in the lexicon too: one that differs only in capitals ("A", "Will") must not
        // recapitalize an ordinary word. Real text replacements still apply.
        var fix = lexiconMatches(word).first { $0.lowercased() != word.lowercased() }
        // Capitals inside a word, and one-letter words, are left as typed (names, acronyms).
        if fix == nil, word.count > 1, !word.dropFirst().contains(where: \.isUppercase) {
            let range = NSRange(location: 0, length: word.utf16.count)
            if checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: lang).location != NSNotFound {
                fix = checker.guesses(forWordRange: range, in: word, language: lang)?.first
            }
        }
        guard let fix, fix != word else { return }
        for _ in 0..<word.count { ownDelete() }
        ownInsert(fix)
        lastCorrection = (word, fix + boundary)
    }

    private func undoCorrection() -> Bool {
        guard let c = lastCorrection else { return false }
        lastCorrection = nil
        flushSync()
        guard (textDocumentProxy.documentContextBeforeInput ?? "").hasSuffix(c.inserted) else { return false }
        for _ in 0..<c.inserted.count { ownDelete() }
        ownInsert(c.original)
        keptWords.insert(c.original)
        return true
    }

    // MARK: - Typing

    private func type(_ s: String) {
        deleteSelection()
        lastCorrection = nil
        autoCorrect(before: s)
        if language == .korean { typeKorean(s); return }
        if language == .japanese || language == .chinese { typeLatin(s); return }
        invalidateSuggestion()
        ownInsert(s)
        if shifted && !capsLock { shifted = false; refreshLetters() }
        if s == " " || s == "\n" { updateAutoShift() }
        scheduleAutoSuggest()
    }

    /// Two quick spaces right after a word (English or Korean) become ". ", like the iOS keyboard.
    private var lastSpaceAt = Date.distantPast
    private func tapSpace() {
        let now = Date()
        defer { lastSpaceAt = now }
        if AppSettings.doubleSpacePeriod, now.timeIntervalSince(lastSpaceAt) < 0.45,
           language == .english || language == .korean, selection == nil {
            flushSync()
            let before = textDocumentProxy.documentContextBeforeInput ?? ""
            if before.hasSuffix(" "), let prev = before.dropLast().last, prev.isLetter || prev.isNumber {
                invalidateSuggestion()
                ownDelete()
                ownInsert(". ")
                lastSpaceAt = .distantPast
                updateAutoShift()
                scheduleAutoSuggest()
                return
            }
        }
        type(" ")
    }

    private func backspace() {
        if deleteSelection() { scheduleAutoSuggest(); return }
        invalidateSuggestion()
        if undoCorrection() { updateAutoShift(); scheduleAutoSuggest(); return }
        if isCompose && !composeText.isEmpty {
            if language == .korean { composer.backspace() } else { latin.backspace() }
            syncField()
            if language == .korean { showLiveComposing(); scheduleIdleCommit() }
        } else {
            flushSync()      // a pending word update must reach the field before we delete behind it
            ownDelete()
            updateAutoShift()
        }
        scheduleAutoSuggest()
    }

    private func updateAutoShift() {
        guard language == .english, layer == .letters, !capsLock else { return }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let should = AppSettings.autoCapitalize && (before.isEmpty
            || before.hasSuffix("\n")
            || before.hasSuffix(". ") || before.hasSuffix("! ") || before.hasSuffix("? "))
        if should != shifted { shifted = should; refreshLetters() }
    }

    private func tapShift() {
        let now = Date()
        if now.timeIntervalSince(lastShiftTap) < 0.35 {
            capsLock = true; shifted = true
        } else if capsLock {
            capsLock = false; shifted = false
        } else {
            shifted.toggle()
        }
        lastShiftTap = now
        refreshLetters()
    }

    private func refreshLetters() {
        for (b, base) in letterBases {
            b.setTitle(displayTitle(base), for: .normal)
        }
        shiftButton?.setActive(shifted)
        shiftButton?.setImage(
            UIImage(systemName: capsLock ? "capslock.fill" : (shifted ? "shift.fill" : "shift")),
            for: .normal
        )
    }

    // MARK: - Korean compose mode

    private func displayTitle(_ base: String) -> String {
        if language == .korean { return shifted ? (Self.shiftedJamo[base] ?? base) : base }
        if language != .english { return base.lowercased() }
        return shifted ? base.uppercased() : base.lowercased()
    }

    private func typeKorean(_ s: String) {
        invalidateSuggestion()
        if HangulComposer.isJamo(s), let ch = s.first {
            composer.input(ch)
            syncField()
            showLiveComposing()
            scheduleIdleCommit()
        } else {
            finishWord()
            ownInsert(s)
        }
        if shifted && !capsLock { shifted = false; refreshLetters() }
        scheduleAutoSuggest()
    }

    /// Japanese (romaji) and Chinese (pinyin): letters are composed as one word in the field.
    private func typeLatin(_ s: String) {
        if language == .japanese, s == "'", latin.raw.hasSuffix("n") {   // n' keeps ん apart from the next vowel: kan'i
            invalidateSuggestion()
            latin.input("'")
            syncField()
            scheduleAutoSuggest()
            return
        }
        if hanziMode, !pinyinBuffer.isEmpty, !LatinComposer.isLetter(s) {
            if s == "'" {                              // syllable separator, as in xi'an
                invalidateSuggestion()
                latin.input("'")
                syncField()
                scheduleAutoSuggest()
                return
            }
            if commitHanzi(then: s) { return }
            // Not there yet: wait for them. A second press (offline, no result) leaves the letters as typed.
            if pendingKey == nil, pinyinIsConvertible {
                scheduleHanzi(after: 0)
                pendingKey = s
                return
            }
            cancelHanzi()
            bar.candidates = []
        }
        invalidateSuggestion()
        if LatinComposer.isLetter(s), let ch = s.first {
            latin.input(Character(ch.lowercased()))
            syncField()
        } else {
            finishWord()
            ownInsert(s)
        }
        if shifted && !capsLock { shifted = false; refreshLetters() }
        scheduleAutoSuggest()
    }

    private func toggleLanguage() {
        let list = availableLanguages.isEmpty ? languages() : availableLanguages
        let i = list.firstIndex(of: language) ?? 0
        language = list[(i + 1) % list.count]
        cancelHanzi()
        AppSettings.lastLanguage = languageName
        latin.japanese = language == .japanese
        finishWord()
        invalidateSuggestion()
        autoTimer?.invalidate()
        shifted = false
        capsLock = false
        layer = .letters
        clearCandidates()
        lastCorrection = nil
        heightConstraint.constant = currentHeight()
        bar.set(.idle)
        rebuildKeys()
        updateAutoShift()
    }

    private func tapReturn() {
        type("\n")
    }

    private func updateReturnLabel() {
        returnButton?.setTitle("return", for: .normal)
    }

    // MARK: - Layout

    private func rebuildKeys() {
        keysStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        letterBases = []
        shiftButton = nil
        heightConstraint?.constant = currentHeight()
        keysStack.distribution = .fillEqually

        if language == .japanese && layer == .letters && AppSettings.japaneseLayout == .kana {
            buildKanaKeys()
            return
        }

        let rows: [[String]]
        switch layer {
        case .letters where language == .korean:
            rows = [Array("ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ").map(String.init), Array("ㅁㄴㅇㄹㅎㅗㅓㅏㅣ").map(String.init), Array("ㅋㅌㅊㅍㅠㅜㅡ").map(String.init)]
        case .letters:
            rows = [Array("qwertyuiop").map(String.init), Array("asdfghjkl").map(String.init), Array("zxcvbnm").map(String.init)]
        case .numbers where showsNumberRow:
            // The 1–0 row sits above, so the page gets three symbol rows.
            rows = [["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""], ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="], [".", ",", "?", "!", "'"]]
        case .symbols where showsNumberRow:
            rows = [["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"], ["`", "°", "±", "×", "÷", "≠", "≈", "¢", "₩", "§"], [".", ",", "?", "!", "'"]]
        case .numbers:
            rows = [Array("1234567890").map(String.init), ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""], [".", ",", "?", "!", "'"]]
        case .symbols:
            rows = [["[", "]", "{", "}", "#", "%", "^", "*", "+", "="], ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"], [".", ",", "?", "!", "'"]]
        }

        // Chinese writes with full-width punctuation.
        let keyRows = language == .chinese && layer != .letters
            ? rows.map { $0.map { Self.fullWidth[$0] ?? $0 } }
            : rows

        if showsNumberRow {
            let digits = UIStackView()
            digits.axis = .horizontal; digits.spacing = 5; digits.distribution = .fillEqually
            Array("1234567890").map { makeCharKey(String($0)) }.forEach(digits.addArrangedSubview)
            keysStack.addArrangedSubview(digits)
            numberRow = digits
        } else {
            numberRow = nil
        }

        // Row 1 defines the reference key width (equal fill).
        let row1 = UIStackView()
        row1.axis = .horizontal; row1.spacing = 5; row1.distribution = .fillEqually
        let row1Keys = keyRows[0].map(makeCharKey)
        row1Keys.forEach(row1.addArrangedSubview)
        keysStack.addArrangedSubview(row1)
        let ref = row1Keys[0]

        // Row 2: centered, same width as row-1 keys.
        let row2Keys = keyRows[1].map(makeCharKey)
        let row2 = centeredRow(row2Keys)
        keysStack.addArrangedSubview(row2)
        // Constraints across views need a common ancestor, so activate after the row is in the hierarchy.
        row2Keys.forEach { $0.widthAnchor.constraint(equalTo: ref.widthAnchor).isActive = true }

        // Row 3: [special] chars [delete]
        let leftSpecial: KeyButton
        switch layer {
        case .letters:
            leftSpecial = KeyButton(symbol: "shift", style: .special)
            leftSpecial.onTap = { [weak self] in self?.tapShift() }
            shiftButton = leftSpecial
        case .numbers:
            leftSpecial = KeyButton(title: "#+=", style: .special, fontSize: 16)
            leftSpecial.onTap = { [weak self] in self?.layer = .symbols; self?.rebuildKeys() }
        case .symbols:
            leftSpecial = KeyButton(title: "123", style: .special, fontSize: 16)
            leftSpecial.onTap = { [weak self] in self?.layer = .numbers; self?.rebuildKeys() }
        }
        let delete = KeyButton(symbol: "delete.left", style: .special)
        delete.onRepeat = { [weak self] in self?.backspace() }
        let row3Keys = keyRows[2].map(makeCharKey)
        let row3 = UIStackView(arrangedSubviews: [leftSpecial] + row3Keys + [delete])
        row3.axis = .horizontal; row3.spacing = 5; row3.distribution = .fill
        keysStack.addArrangedSubview(row3) // must be in the hierarchy before cross-view constraints
        // Shift/123 and delete always match in width, so row 3 lines up with row 1 like the iOS keyboard.
        leftSpecial.widthAnchor.constraint(equalTo: delete.widthAnchor).isActive = true
        if layer == .letters {
            row3Keys.forEach { $0.widthAnchor.constraint(equalTo: ref.widthAnchor).isActive = true }
        } else {
            leftSpecial.widthAnchor.constraint(equalTo: ref.widthAnchor, multiplier: 1.5).isActive = true
            // Punctuation keys share the remaining width equally.
            for k in row3Keys.dropFirst() { k.widthAnchor.constraint(equalTo: row3Keys[0].widthAnchor).isActive = true }
        }

        // Bottom row: [123/ABC] [한/EN] [space] [return]  (iOS draws its own globe below the keyboard)
        let letterTitle: String
        switch language {
        case .english: letterTitle = "ABC"
        case .korean: letterTitle = "가나다"
        case .japanese: letterTitle = "あいう"
        case .chinese: letterTitle = "拼音"
        }
        let modeKey = KeyButton(title: layer == .letters ? "123" : letterTitle, style: .special, fontSize: 16)
        modeKey.onTap = { [weak self] in
            guard let self else { return }
            self.layer = self.layer == .letters ? .numbers : .letters
            self.rebuildKeys()
            self.updateAutoShift()
        }
        let langList = availableLanguages.isEmpty ? languages() : availableLanguages
        let langKey = KeyButton(symbol: "globe", style: .special)
        langKey.onTap = { [weak self] in self?.toggleLanguage() }
        let spaceTitle: String
        switch language {
        case .english: spaceTitle = "space"
        case .korean: spaceTitle = "간격"
        case .japanese: spaceTitle = "空白"
        case .chinese: spaceTitle = "空格"
        }
        let space = KeyButton(title: spaceTitle, style: .letter, fontSize: 16)
        space.onTap = { [weak self] in self?.tapSpace() }
        attachSpaceCursor(space)
        let ret = KeyButton(title: "return", style: .special, fontSize: 16)
        ret.onTap = { [weak self] in self?.tapReturn() }
        returnButton = ret
        updateReturnLabel()

        let bottom = UIStackView(arrangedSubviews: langList.count > 1 ? [modeKey, langKey, space, ret] : [modeKey, space, ret])
        bottom.axis = .horizontal; bottom.spacing = 5; bottom.distribution = .fill
        keysStack.addArrangedSubview(bottom)
        if let digits = numberRow {
            // Letter rows stay equal; the number row is a fixed fraction of them.
            keysStack.distribution = .fill
            let rows = keysStack.arrangedSubviews.filter { $0 !== digits }
            rows.dropFirst().forEach { $0.heightAnchor.constraint(equalTo: rows[0].heightAnchor).isActive = true }
            digits.heightAnchor.constraint(equalTo: rows[0].heightAnchor, multiplier: Self.numberRowScale).isActive = true
        }
        modeKey.widthAnchor.constraint(equalTo: ref.widthAnchor, multiplier: 1.4).isActive = true
        if langList.count > 1 { langKey.widthAnchor.constraint(equalTo: ref.widthAnchor, multiplier: 1.2).isActive = true }
        ret.widthAnchor.constraint(equalTo: ref.widthAnchor, multiplier: 2.2).isActive = true

        refreshLetters()
    }

    // MARK: - Japanese kana (12-key flick) layout

    private func makeFlick(_ chars: [String]) -> FlickKey {
        let k = FlickKey(chars: chars)
        k.onCommit = { [weak self] in self?.typeKana($0) }
        return k
    }

    // MARK: - Space bar cursor

    private var cursorRemainder: CGFloat = 0
    private var cursorLastX: CGFloat = 0

    /// Press and hold the space bar, then slide left or right to move the text cursor (like the iOS trackpad).
    private func attachSpaceCursor(_ key: KeyButton) {
        key.triggersOnTouchDown = false      // a long press slides the cursor instead of typing a space
        let g = UILongPressGestureRecognizer(target: self, action: #selector(spaceCursor(_:)))
        g.minimumPressDuration = 0.3
        g.allowableMovement = 10_000
        key.addGestureRecognizer(g)
    }

    @objc private func spaceCursor(_ g: UILongPressGestureRecognizer) {
        let x = g.location(in: view).x
        switch g.state {
        case .began:
            finishWord()                     // finish any composed text first
            cursorLastX = x; cursorRemainder = 0
            if AppSettings.haptics { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
            (g.view as? KeyButton)?.setCursorMode(true)
        case .changed:
            cursorRemainder += x - cursorLastX
            cursorLastX = x
            let step: CGFloat = 9
            let n = Int(cursorRemainder / step)
            if n != 0 {
                cursorRemainder -= CGFloat(n) * step
                ownUntil = Date().addingTimeInterval(0.5)
                liveValid = false; textDocumentProxy.adjustTextPosition(byCharacterOffset: n)
            }
        case .ended, .cancelled, .failed:
            (g.view as? KeyButton)?.setCursorMode(false)
        default:
            break
        }
    }

    private func typeKana(_ s: String) {
        deleteSelection()
        invalidateSuggestion()
        if ["、", "。", "？", "！", "…"].contains(s) {
            finishWord()
            ownInsert(s)
        } else {
            latin.commitLiteral(s)
            syncField()
        }
        scheduleAutoSuggest()
    }

    private func moveCursor(_ offset: Int) {
        guard composeText.isEmpty else { return }
        ownUntil = Date().addingTimeInterval(0.5)
        liveValid = false; textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
    }

    private func buildKanaKeys() {
        func hstack(_ views: [UIView]) -> UIStackView {
            let s = UIStackView(arrangedSubviews: views)
            s.axis = .horizontal; s.spacing = 5; s.distribution = .fillEqually
            return s
        }
        func vstack(_ views: [UIView], fill: Bool = false) -> UIStackView {
            let s = UIStackView(arrangedSubviews: views)
            s.axis = .vertical; s.spacing = Self.rowGap
            s.distribution = fill ? .fill : .fillEqually
            return s
        }

        // Middle: 3 columns of flick keys + bottom row [小゛゜] [わ] [、。?!]
        let kana: [[[String]]] = [
            [["あ", "い", "う", "え", "お"], ["か", "き", "く", "け", "こ"], ["さ", "し", "す", "せ", "そ"]],
            [["た", "ち", "つ", "て", "と"], ["な", "に", "ぬ", "ね", "の"], ["は", "ひ", "ふ", "へ", "ほ"]],
            [["ま", "み", "む", "め", "も"], ["や", "（", "ゆ", "）", "よ"], ["ら", "り", "る", "れ", "ろ"]],
        ]
        var midRows: [UIView] = kana.map { hstack($0.map(makeFlick)) }
        let voicing = KeyButton(title: "小゛゜", style: .special, fontSize: 17)
        voicing.onTap = { [weak self] in
            guard let self else { return }
            self.invalidateSuggestion()
            self.latin.toggleVoicing()
            self.syncField()
            self.scheduleAutoSuggest()
        }
        midRows.append(hstack([voicing, makeFlick(["わ", "を", "ん", "ー", "〜"]), makeFlick(["、", "。", "？", "！", "…"])]))
        let mid = vstack(midRows)

        // Left column: 123, cursor left/right, language switch
        let num = KeyButton(title: "123", style: .special, fontSize: 16)
        num.onTap = { [weak self] in self?.layer = .numbers; self?.rebuildKeys() }
        let left = KeyButton(symbol: "chevron.left", style: .special)
        left.onTap = { [weak self] in self?.moveCursor(-1) }
        let right = KeyButton(symbol: "chevron.right", style: .special)
        right.onTap = { [weak self] in self?.moveCursor(1) }
        let lang = KeyButton(symbol: "globe", style: .special)
        lang.onTap = { [weak self] in self?.toggleLanguage() }
        let leftCol = vstack([num, left, right, lang])

        // Right column: delete, tall space, return
        let del = KeyButton(symbol: "delete.left", style: .special)
        del.onRepeat = { [weak self] in self?.backspace() }
        let space = KeyButton(title: "空白", style: .letter, fontSize: 16)
        space.onTap = { [weak self] in self?.type(" ") }
        attachSpaceCursor(space)
        let ret = KeyButton(title: "return", style: .special, fontSize: 16)
        ret.onTap = { [weak self] in self?.tapReturn() }
        returnButton = ret
        updateReturnLabel()
        let rightCol = vstack([del, space, ret], fill: true)

        let grid = UIStackView(arrangedSubviews: [leftCol, mid, rightCol])
        grid.axis = .horizontal; grid.spacing = 5; grid.distribution = .fill
        keysStack.addArrangedSubview(grid)

        // Constraints across views need the grid in the hierarchy first.
        rightCol.widthAnchor.constraint(equalTo: leftCol.widthAnchor).isActive = true
        mid.widthAnchor.constraint(equalTo: leftCol.widthAnchor, multiplier: 3, constant: 10).isActive = true
        ret.heightAnchor.constraint(equalTo: del.heightAnchor).isActive = true
        space.heightAnchor.constraint(equalTo: del.heightAnchor, multiplier: 2, constant: 10).isActive = true
    }

    private static let fullWidth: [String: String] = [
        ".": "。", ",": "，", "?": "？", "!": "！", "/": "、", ":": "：", ";": "；", "(": "（", ")": "）",
        "\"": "“", "$": "¥", "[": "【", "]": "】", "{": "「", "}": "」", "<": "《", ">": "》", "~": "～",
    ]

    private func makeCharKey(_ ch: String) -> KeyButton {
        let b = KeyButton(title: ch, style: .letter)
        b.onTap = { [weak self, weak b] in
            guard let self else { return }
            self.type(b?.title(for: .normal) ?? ch)
        }
        if layer == .letters { letterBases.append((b, ch)) }
        return b
    }

    private func centeredRow(_ keys: [KeyButton]) -> UIView {
        let container = UIView()
        let stack = UIStackView(arrangedSubviews: keys)
        stack.axis = .horizontal; stack.spacing = 5; stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        return container
    }
}
