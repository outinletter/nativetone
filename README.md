# NativeTone

비영어권 사용자가 쓴 영어를 자연스러운 문장으로 바꿔주는 iOS 앱 + 키보드 확장.

- Bundle ID: `com.addvalue.nativetone` (키보드: `com.addvalue.nativetone.keyboard`)
- App Group: `group.com.addvalue.nativetone`
- iOS 17+, SwiftUI, 키보드는 UIKit

## 구조
```
App/        본 앱 (교정 / 기록 / 설정 / 키보드 안내)
Keyboard/   키보드 확장 (QWERTY + 제안 바·↑ 적용 + 톤 전환)
Shared/     앱·키보드 공용 (모델, 설정, 서버 클라이언트)
server/     번역 프록시: worker.mjs(배포, Cloudflare Workers AI) · server.mjs(로컬 개발용)
Tools/      generate_project.rb  → NativeTone.xcodeproj 생성
```

## 실행
1. 프록시 서버
   ```bash
   cd server
   MOCK=1 node server.mjs                     # API 키 없이 테스트
   ANTHROPIC_API_KEY=sk-... node server.mjs   # 실제 Claude 호출 (기본 claude-haiku-5-5)
   ```
2. 프로젝트 파일은 폴더 구조를 바꾼 뒤 `ruby Tools/generate_project.rb` 로 다시 생성합니다.
3. Xcode에서 `NativeTone` 스킴 실행. 실기기는 Signing & Capabilities 에서 Team 을 지정하고 두 타깃 모두 App Groups 를 켜세요.
4. 서버 주소는 앱 설정이 아니라 `Shared/Settings.swift` 의 `AppConfig.defaultBaseURL` 에 고정돼 있습니다.

## 키보드 켜기
설정 → 일반 → 키보드 → 키보드 → 새로운 키보드 추가 → NativeTone → **전체 접근 허용** 켜기.
입력창에서 🌐 로 전환 → 입력하다 멈추면 윗줄에 제안 → ↑ 버튼을 누르면 문장이 교체됩니다.

## 프라이버시 원칙
- 현재 문장(또는 선택한 글)만 전송. 자동 제안(기본 켜짐)이면 입력을 멈출 때, 아니면 제안 바를 탭할 때
- 중국어 한자 후보를 쓸 때는 자동 제안 설정과 관계없이 입력 중인 병음 전송 (AI 교정을 끄면 아무것도 보내지 않음)
- 서버는 사용자 텍스트를 저장·로그하지 않음
- 기록은 기기 로컬에만 저장

## 남은 작업
- 앱 아이콘, App Store 개인정보 항목, 프록시 배포(Cloudflare Workers 등)와 인증
- 키보드: 변경점 팝업, 키 팝업/햅틱, 더블 스페이스 마침표
- v2: 다국어 설명 확장, 표현 퀴즈, 내 말투 학습
