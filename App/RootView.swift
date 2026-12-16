import SwiftUI
import UIKit

/// Two pages in a tab bar (Liquid Glass on iOS 26+): settings and history.
struct RootView: View {
    @StateObject private var history = HistoryStore()
    @Environment(\.scenePhase) private var scenePhase

    @State private var uiLanguage = AppSettings.uiLanguage
    @State private var tone = AppSettings.tone
    @State private var saveHistory = AppSettings.saveHistory
    @State private var targetLanguage = AppSettings.targetLanguage
    @State private var extraLanguage = AppSettings.extraLanguage

    var body: some View {
        TabView {
            NavigationStack {
                content
                    .toolbar(.hidden, for: .navigationBar)
            }
            .tabItem { Label(L("설정", "Settings"), systemImage: "gearshape") }

            NavigationStack {
                HistoryPage(history: history)
            }
            .tabItem { Label(L("기록", "History"), systemImage: "clock.arrow.circlepath") }
        }
    }

    private var content: some View {
        List {
            header
            setupSection
            generalSection
            keyboardSection
            historySection
            privacySection
        }
        .scrollContentBackground(.hidden)
        .background(Theme.paper.ignoresSafeArea())
        .listStyle(.insetGrouped)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { history.importKeyboardResults() }
        }
        .onChange(of: uiLanguage) {
            AppSettings.uiLanguage = $1
            NotificationCenter.default.post(name: .uiLanguageChanged, object: nil)
        }
        .onChange(of: tone) { AppSettings.tone = $1 }
        .onChange(of: targetLanguage) { AppSettings.targetLanguage = $1 }
        .onChange(of: extraLanguage) { AppSettings.extraLanguage = $1 }
        .onChange(of: saveHistory) { AppSettings.saveHistory = $1 }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Theme.eyebrow("NativeTone")
            Text(L("문장의 품격을 높입니다", "Precision in every sentence."))
                .font(Theme.serif(30, .semibold))
                .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(Theme.gold).frame(width: 36, height: 2)
            Text(L("어떤 앱에서든 한국어·일본어·중국어·영어로 입력하면 자연스러운 원어민 영어로 바꿔 드려요.", "Type in Korean, Japanese, Chinese or English in any app and get natural, native-sounding English."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var setupSection: some View {
        Section {
            NavigationLink { SetupGuidePage() } label: {
                Label(L("키보드 설정 방법", "How to set up the keyboard"), systemImage: "questionmark.circle")
            }
        }
        .listRowBackground(Theme.surface)
    }

    private var generalSection: some View {
        Section {
            Picker(L("앱 언어", "App language"), selection: $uiLanguage) {
                ForEach(AppLanguage.allCases) { Text($0.nativeName).tag($0) }
            }
            Picker(L("교정 언어", "Rewrite language"), selection: $targetLanguage) {
                ForEach(TargetLanguage.allCases) { Text($0.nativeName).tag($0) }
            }
            Picker(L("동시 번역 (괄호)", "Also translate (in parentheses)"), selection: $extraLanguage) {
                Text(L("없음", "Off")).tag(TargetLanguage?.none)
                ForEach([TargetLanguage.japanese, .chinese, .korean]) { Text($0.nativeName).tag(Optional($0)) }
            }
            Picker(L("기본 톤", "Default tone"), selection: $tone) {
                ForEach(Tone.allCases) { Text($0.label).tag($0) }
            }
        } header: {
            Theme.eyebrow(L("일반", "General"))
        } footer: {
            Text(L("입력한 문장이 선택한 언어의 자연스러운 원어민 표현으로 바뀌어요.", "Your text is rewritten as natural, native-sounding text in the selected language."))
        }
        .listRowBackground(Theme.surface)
    }

    private var keyboardSection: some View {
        Section {
            NavigationLink { InputLanguagesPage() } label: {
                Label(L("입력 언어", "Input languages"), systemImage: "globe")
            }
            NavigationLink { TypingPage() } label: {
                Label(L("입력·교정", "Typing & rewriting"), systemImage: "text.badge.checkmark")
            }
            NavigationLink { KeyFeedbackPage() } label: {
                Label(L("자판·진동", "Layout & haptics"), systemImage: "keyboard")
            }
        } header: {
            Theme.eyebrow(L("키보드", "Keyboard"))
        }
        .listRowBackground(Theme.surface)
    }

    private var historySection: some View {
        Section {
            Toggle(L("기록 저장", "Save history"), isOn: $saveHistory)
        } header: {
            Theme.eyebrow(L("기록", "History"))
        } footer: {
            Text(L("변환된 문장만 이 기기에 저장해요. 입력한 원문은 저장하지 않아요.", "Only the converted sentence is saved, on this device. Your original text is never saved."))
        }
        .listRowBackground(Theme.surface)
    }

    private var privacySection: some View {
        Section {
            Text(L("교정할 때는 지금 쓰는 문장과, 맥락 참고를 켜 둔 경우 10분 안에 적용한 문장을 서버로 전송해요. 자동 교정이 켜져 있으면 입력을 멈출 때 전송돼요. 키 입력은 저장하거나 기록하지 않고, 비밀번호 입력창에서는 키보드가 자동으로 꺼져요.", "The current sentence is sent for rewriting, plus sentences you applied in the last 10 minutes when recent context is on; with auto-suggest on, it is sent when you pause. Keystrokes are never stored, and the keyboard turns off automatically in password fields."))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Link(L("개인정보 처리방침", "Privacy policy"), destination: URL(string: "https://outinletter.github.io/privacy-policy/nativetone.html")!)
            Link(L("지원", "Support"), destination: URL(string: "https://outinletter.github.io/privacy-policy/nativetone-support.html")!)
        } header: {
            Theme.eyebrow(L("개인정보", "Privacy"))
        }
        .listRowBackground(Theme.surface)
    }
}
