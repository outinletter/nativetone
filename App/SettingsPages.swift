import SwiftUI
import UIKit

/// How to add and enable the keyboard.
struct SetupGuidePage: View {
    var body: some View {
        List {
            Section {
                step(1, L("설정 앱 열기", "Open Settings"), L("아래 버튼으로 NativeTone 설정을 열어요.", "Use the button below to open NativeTone's settings."))
                step(2, L("키보드 추가", "Add the keyboard"), L("키보드 → NativeTone 을 켜세요.", "Go to Keyboards and turn on NativeTone."))
                step(3, L("전체 접근 허용", "Allow Full Access"), L("교정하려면 인터넷 연결이 필요해서 '전체 접근 허용'을 켜야 해요.", "Rewriting needs the internet, so turn on 'Allow Full Access'."))
                step(4, L("키보드 전환", "Switch keyboards"), L("입력창에서 지구본 키를 길게 눌러 NativeTone 을 선택하세요.", "In a text field, press and hold the globe key and choose NativeTone."))
                step(5, L("음성 입력(마이크)", "Voice input (mic)"),
                     "한국어: 설정 → 일반 → 키보드 → 키보드 → 새로운 키보드 추가에서 한국어를 추가하고, 받아쓰기 켜기가 켜져 있는지 확인하세요. 그다음 NativeTone의 마이크를 누르세요.\n\n" +
                     "日本語: 設定 → 一般 → キーボード → キーボード → 新しいキーボードを追加で日本語を追加し、音声入力をオンにしてください。その後、NativeToneのマイクをタップします。\n\n" +
                     "中文: 设置 → 通用 → 键盘 → 键盘 → 添加新键盘，添加中文键盘，并确认已开启“听写”。然后点击 NativeTone 的麦克风。")
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    Text(L("설정 열기", "Open Settings"))
                }
                .buttonStyle(PrimaryButtonStyle())
                .listRowBackground(Color.clear)
            }
            .listRowBackground(Theme.surface)
        }
        .settingsPage(L("키보드 설정", "Keyboard setup"))
    }

    private func step(_ n: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(Theme.serif(16, .semibold))
                .frame(width: 28, height: 28)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.gold, lineWidth: 1))
                .foregroundStyle(Theme.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Which languages the keyboard types in.
struct InputLanguagesPage: View {
    @State private var inputLanguages = AppSettings.inputLanguages
    @State private var japaneseLayout = AppSettings.japaneseLayout

    var body: some View {
        List {
            Section {
                ForEach(InputLanguage.allCases) { lang in
                    Toggle(lang.nativeName, isOn: Binding(
                        get: { inputLanguages.contains(lang) },
                        set: { on in
                            if on { inputLanguages.insert(lang) } else { inputLanguages.remove(lang) }
                            AppSettings.inputLanguages = inputLanguages
                        }
                    ))
                }
                Picker(L("일본어 자판", "Japanese layout"), selection: $japaneseLayout) {
                    ForEach(JapaneseLayout.allCases) { Text($0.label).tag($0) }
                }
            } footer: {
                Text(L("영어는 항상 사용할 수 있어요. 켠 언어는 키보드의 언어 키로 전환해요. 일본어는 가나(플릭) 또는 로마자, 중국어는 병음(예: nihao)으로 입력해요. 블루투스 키보드를 연결하면 iOS가 서드파티 키보드로 키 입력을 보내지 않아서, 언어는 설정 → 일반 → 키보드에 추가한 Apple 키보드(예: 한국어) 사이에서만 바뀌어요.", "English is always available. Enabled languages are switched with the language key. Type Japanese in kana (flick) or romaji and Chinese in pinyin (e.g. nihao). With a Bluetooth keyboard, iOS doesn't send keystrokes to third-party keyboards, so you can only switch between the Apple keyboards added in Settings → General → Keyboard (e.g. Korean)."))
            }
            .listRowBackground(Theme.surface)
        }
        .onChange(of: japaneseLayout) { AppSettings.japaneseLayout = $1 }
        .settingsPage(L("입력 언어", "Input languages"))
    }
}

/// Rewriting and text-assist options.
struct TypingPage: View {
    @State private var aiEnabled = AppSettings.aiEnabled
    @State private var autoSuggest = AppSettings.autoSuggest
    @State private var useRecentContext = AppSettings.useRecentContext
    @State private var autoComplete = AppSettings.autoComplete
    @State private var autoCorrect = AppSettings.autoCorrect
    @State private var autoCapitalize = AppSettings.autoCapitalize
    @State private var doubleSpacePeriod = AppSettings.doubleSpacePeriod

    var body: some View {
        List {
            Section {
                Toggle(L("AI 교정", "AI rewriting"), isOn: $aiEnabled)
                Toggle(L("입력하면 자동으로 교정", "Auto-suggest while typing"), isOn: $autoSuggest)
                Toggle(L("최근 문장 맥락 참고", "Use recent sentences"), isOn: $useRecentContext)
            } footer: {
                Text(L("자동 교정을 켜면 입력을 멈출 때 현재 문장이 서버로 전송돼요. 중국어 한자 후보는 자동 교정을 꺼도 병음을 전송해요. AI 교정을 끄면 아무것도 보내지 않아요. 최근 문장 맥락을 켜면 10분 안에 적용한 문장(최대 5개)을 함께 보내 말투와 흐름을 맞춰요. 기기에만 보관하고 앱을 구분하지 않아요.", "With auto-suggest on, the current sentence is sent to the server when you pause. Chinese character suggestions send pinyin even with auto-suggest off. With AI rewriting off, nothing is sent. With recent sentences on, up to 5 sentences you applied in the last 10 minutes are sent along to keep tone and flow. They are kept on this device only and are not separated by app."))
            }
            .listRowBackground(Theme.surface)

            Section {
                Toggle(L("단어 자동완성", "Word suggestions"), isOn: $autoComplete)
                Toggle(L("영어 자동 수정", "Auto-correct English"), isOn: $autoCorrect)
                Toggle(L("문장 시작 자동 대문자", "Auto-capitalize sentences"), isOn: $autoCapitalize)
                Toggle(L("스페이스 두 번으로 마침표", "Double-space period"), isOn: $doubleSpacePeriod)
            }
            .listRowBackground(Theme.surface)
        }
        .onChange(of: aiEnabled) { AppSettings.aiEnabled = $1 }
        .onChange(of: useRecentContext) { AppSettings.useRecentContext = $1 }
        .onChange(of: autoSuggest) { AppSettings.autoSuggest = $1 }
        .onChange(of: autoComplete) { AppSettings.autoComplete = $1 }
        .onChange(of: autoCorrect) { AppSettings.autoCorrect = $1 }
        .onChange(of: autoCapitalize) { AppSettings.autoCapitalize = $1 }
        .onChange(of: doubleSpacePeriod) { AppSettings.doubleSpacePeriod = $1 }
        .settingsPage(L("입력·교정", "Typing & rewriting"))
    }
}

/// Keyboard size and key feedback.
struct KeyFeedbackPage: View {
    @State private var keyboardHeight = AppSettings.keyboardHeight
    @State private var showNumberRow = AppSettings.showNumberRow
    @State private var keyPopup = AppSettings.keyPopup
    @State private var haptics = AppSettings.haptics
    @State private var hapticLevel = Double(AppSettings.hapticLevel)

    var body: some View {
        List {
            Section {
                Picker(L("키보드 높이", "Keyboard height"), selection: $keyboardHeight) {
                    ForEach(KeyboardHeight.allCases) { Text($0.label).tag($0) }
                }
                Toggle(L("숫자 키 줄 보이기", "Show number row"), isOn: $showNumberRow)
                Toggle(L("키 누를 때 크게 보기", "Key press preview"), isOn: $keyPopup)
            }
            .listRowBackground(Theme.surface)

            Section {
                Toggle(L("키 입력 진동", "Key haptics"), isOn: $haptics)
                if haptics {
                    VStack(alignment: .leading) {
                        LabeledContent(L("진동 세기", "Haptic strength"), value: "\(Int(hapticLevel))")
                        Slider(value: $hapticLevel, in: 1...5, step: 1) {
                            Text(L("진동 세기", "Haptic strength"))
                        } minimumValueLabel: {
                            Text(L("약", "Low")).font(.footnote)
                        } maximumValueLabel: {
                            Text(L("강", "High")).font(.footnote)
                        }
                        .frame(minHeight: 44)
                    }
                    .onChange(of: hapticLevel) {
                        AppSettings.hapticLevel = Int($1)
                        Haptics.enabled = true
                        Haptics.level = Int($1)
                        Haptics.tap()
                    }
                }
            }
            .listRowBackground(Theme.surface)
        }
        .onChange(of: keyboardHeight) { AppSettings.keyboardHeight = $1 }
        .onChange(of: showNumberRow) { AppSettings.showNumberRow = $1 }
        .onChange(of: keyPopup) { AppSettings.keyPopup = $1 }
        .onChange(of: haptics) { AppSettings.haptics = $1 }
        .settingsPage(L("자판·진동", "Layout & haptics"))
    }
}

extension View {
    /// Shared look of the pages pushed from the settings screen.
    func settingsPage(_ title: String) -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }
}
