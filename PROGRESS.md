# PROGRESS — NativeTone

> 새 세션에서 "PROGRESS.md 읽고 이어서 해줘" 라고 하면 이 파일부터 읽고 작업을 이어갑니다.
> **세션을 마칠 때마다 아래 '현재 상태 / 다음 할 일 / 최근 세션 로그'를 갱신하세요.**

_최초 생성: 2026-11-26 (자동 수집 정보 기반)_

## 프로젝트 개요
- **설명:** NativeTone  _(출처: README.md)_
- **유형:** iOS
- **경로:** `/Volumes/Data/Project/NativeTone`
- **먼저 읽을 문서:** `README.md`
- **프로젝트·스킴:** `NativeTone.xcodeproj`, 스킴 `NativeTone`(앱)·`NativeToneKeyboard`(키보드 확장)

## 현재 상태
- 1.4.3 출시됨. 1.4.4(빌드 22): 최근 문장 맥락 참고(10분·5개, 설정에서 끄기), 격식 아이콘 서류가방. 2026-12-16 TestFlight 업로드, 기기 확인·심사 제출 안 함.
- 번역 서버: Gemma 4, 오류일 때만 gpt-oss-120b(느리면 기다림). 이 변경은 브랜치에만 있고 main 배포 전.

## 다음 할 일
- [ ] 동시 호출 제거본을 main에 합쳐 배포(운영은 아직 4초 후 동시 호출) — server/worker.mjs `runModel`
- [ ] 빌드 22 기기 확인: 맥락 참고(대명사 이어짐, 되돌리기), 서류가방 아이콘, 괄호 번역 — Shared/Settings.swift `addRecentContext`
- [ ] 1.4.4 제출 전: 맥락 전송을 처리방침·앱 개인정보 답변·스토어 문구·블로그 글에 반영
- [ ] 기기 확인(중국어): 교정 언어 영어에서도 한자 후보, 후보 뜨기 전 스페이스·부호·return, 전각 부호 자판, `xi'an` — Keyboard/KeyboardViewController.swift `typeLatin`/`commitHanzi(then:)`
- [ ] 기기 확인: 타이핑 중 아랫줄 글자가 오른쪽으로 튀지 않는지, 윗줄 단어 후보가 보이고 눌리는지(빌드 20 이후 수정, 업로드 전) — Keyboard/SuggestionBarView.swift `renderCandidates`
- [ ] 기기 확인: 영어 "a "가 "A"로 바뀌지 않는지(바뀌면 자동 대문자·자동 수정 중 어느 설정에서 사라지는지) — KeyboardViewController.swift `autoCorrect`/`updateAutoShift`
- [ ] 1.4.3 심사 결과 확인(거절 시 사유 대응)
- [ ] 기기 확인: 중국어 한자 후보 막대(병음 입력 후 후보 3개, 탭·스페이스 확정, 백스페이스, 언어 전환) — Keyboard/KeyboardViewController.swift `scheduleHanzi`/`commitHanzi`
- [ ] 기기 확인: 동시 번역(괄호) 설정, 오프라인에서 이전 변환 문장 재사용 — Shared/Settings.swift `extraLanguage`/`cachedResult`
- [ ] 오프라인 확장 검토: 온디바이스 번역(Apple Translation, iOS 18+)·사용자 사전
- [ ] 기기 확인: 기록 삭제 확인창, 설정 하위 페이지 이동·값 저장 — App/HistoryPage.swift, App/SettingsPages.swift
- [ ] 기기 확인: 진동 세기 슬라이더 1~5 차이 — App/SettingsPages.swift, Shared/Settings.swift `Haptics`
- [ ] 기기 확인: 키 틈·끝 키 연타 누락, 영어 자동 수정(백스페이스 되돌리기), 영어 자동완성 — Keyboard/KeyButton.swift `KeyAreaView`, KeyboardViewController.swift `updateCandidates`/`autoCorrect`
- [ ] 기기 확인: 한글 자동완성 후보(앱 내장 단어 목록) — Keyboard/KoreanWords.swift
- [ ] 1.2(빌드 13) TestFlight로 기기 확인: 마지막 글자 직후 앱 전송 시 포함되는지, 멈춘 뒤 이어 치기·백스페이스 — Keyboard/KeyboardViewController.swift `scheduleIdleCommit`
- [ ] 한글 조합 새 방식 기기 확인(빌드 12에 포함·심사 중): 빠른 타자 속도, 상단 바에 조합 중 글자 표시, 백스페이스 연타, 자동 교정·↑적용에 마지막 글자 포함 — Keyboard/KeyboardViewController.swift `fieldTarget`/`showLiveComposing`/`finishWord`
- [ ] 기기 확인: 키 크게 보기를 끄면 연속 타자가 빨라지는지, 진동 세기, 스페이스 두 번 마침표 — Keyboard/KeyButton.swift, KeyboardViewController.swift `tapSpace`
- [ ] 구독 그룹 NativeTone-Free 정리(앱에 구독 기능 없음, 제품 ID monthly인데 기간 3개월)

## 주의사항 / 결정된 사항
- Cloudflare Workers Builds는 main에 푸시하면 서버를 자동 배포한다. server/ 수정은 main에도 합쳐야 유지됨(2026-12-13 옛 코드가 배포돼 번역 오류).
- iOS 키보드는 사용 중인 앱을 알 수 없어 맥락은 앱 구분 없이 하나(기기에만 보관).
- Llama 3.3 70B fast는 일본어·한국어 번역에서 뜻 없는 글자를 냄(2026-12-11 확인), 다시 쓰지 말 것. 모델 교체 시 ko·ja·zh를 실제 호출로 확인.
- 번역 서버는 Cloudflare Workers AI(모델은 `NATIVETONE_MODEL`로 교체 가능). DEEPSEEK_API_KEY 시크릿은 더 안 씀(server/server.mjs 로컬용만 남음). 모델이 추론형이라 `enable_thinking:false`·큰 max_tokens 필요.
- 입력은 항상 호스트 입력창에 직접 들어가고, 상단 바는 미러와 제안만 보여 준다(바 전용 버퍼 방식은 글 유실 문제로 폐기).
- 설치·TestFlight 업로드는 Release 빌드(`-configuration Release`, derivedData `/tmp/claude-501/nt-rel`). 업로드용 ExportOptions.plist는 임시 폴더에서 자주 사라지므로 매번 새로 만든다.
- 빌드 번호는 Tools/generate_project.rb의 CURRENT_PROJECT_VERSION. 파일 추가·삭제 후 `ruby Tools/generate_project.rb` 실행.
- 조합 중 음절은 타자가 0.3초 멈추면 입력창에도 들어감(호스트 앱 전송 버튼은 키보드가 감지할 수 없음). 다음 키에서 diff가 그 음절만 지우고 다시 맞춤.
- 한글 조합: 예전엔 키마다 deleteBackward+insertText 두 번이라 한글만 느렸음. marked text 방식은 백스페이스 연타 시 전체 삭제 문제로 폐기. 지금은 조합 중 음절은 상단 바에만 보이고, 입력창에는 완성된 음절만 넣음(AI 꺼짐이면 예전처럼 입력창에 직접). 전체 단어를 바에만 두던 옛 방식(글 유실)과 달리 바에만 있는 것은 한 음절.
- 블루투스(하드웨어) 키보드 입력은 iOS가 서드파티 키보드에 보내지 않음 — 앱으로 고칠 수 없어 안내 문구로만 처리.
- 처리방침: https://outinletter.github.io/privacy-policy/nativetone.html, 지원: …/nativetone-support.html

## 최근 세션 로그
<!-- 최신이 위로. 형식: YYYY-MM-DD — 한 일 / 남은 일 -->
- 2026-12-16 — 지연 대비 대체 모델 추가·배포, main 병합으로 서버 복구, 1.4.4(빌드 22) 맥락·아이콘 TestFlight 업로드 / 기기 확인, 개인정보 문구
- 2026-12-11 — 1.4.3 재제출 / 심사 결과, 번역 서버 간헐 30초 초과(원인 미확인), 기기 확인
- 2026-12-11 — 스크린샷 15장 제작·ASC 교체(Tools/make_screenshots.py, 원본 캡처 Marketing/Screenshots/source) / 재제출
- 2026-12-11 — 1.4.3(빌드 21) 심사 제출 / 결과 대기, 스크린샷(옛 AI 버튼) 교체, 기기 확인
- 2026-12-11 — 1.4.3(빌드 21) 업로드(심사 점검표 빌드 항목 이상 없음) / ASC 로그인 후 문구·빌드 선택·제출
- 2026-12-11 — 톤 이름 "학술"→"격식"(저장값 academic 유지), 아이폰 설치 / ASC 1.4.3 설명·프로모션 텍스트의 "학술"(ko·ja·zh)도 빌드 21 때 바꾸기
- 2026-12-11 — 중국어: 교정 언어와 무관하게 한자 후보, 확정 키 처리, 전각 부호. 처리방침 게시, 아이폰 설치 / 기기 확인, 빌드 21
- 2026-12-11 — 단어 후보가 뜰 때 입력 미리보기가 오른쪽으로 밀리던 것 수정, generic 빌드 OK / 기기 확인, 새 빌드 업로드(ASC에 올린 빌드 20에는 없음)
- 2026-12-11 — 번역 서버 배포, 빌드 20 TestFlight 업로드 / 기기 확인, ASC 빌드 선택·심사 제출
- 2026-12-11 — 영어 "a"→"A" 자동 수정(연락처 이름 대소문자 일치 제외), generic 빌드 OK / 빌드 20·기기 확인
