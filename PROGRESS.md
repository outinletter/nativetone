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
- 1.4(빌드 16) 배포됨. 1.4.1(빌드 17, 슬랭 삭제·Workers AI·무료) 2026-12-10 심사 제출(영상 없이, 심사 메모 1번에 영상 없음 명시). 심사 대기 중. 가격은 이미 무료.
- 1.4.2(빌드 18, 중국어 한자 후보 막대·병음 번역 개선) 2026-12-10 심사 제출(심사 대기 중, 승인되면 자동 출시, 한·일·중 새 기능 안내·심사 메모 1.4.2 반영). 서버 `/v1/hanzi` 배포됨. 1.4.1은 이미 배포 준비됨(승인 완료). 한자 후보 막대 기기 확인은 아직 안 함.
- 1.3 내용: 키 틈·가장자리 터치, 자동완성·영어 자동 수정, 진동 5단계, 기록 삭제 확인창, 설정 하위 페이지. 빌드 15는 아이폰 설치본과 같은 소스, 기기 확인 남음.

## 다음 할 일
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
- [ ] 1.4 심사 결과 확인, 거절 시 사유 대응
- [ ] 구독 그룹 NativeTone-Free 정리(앱에 구독 기능 없음, 제품 ID monthly인데 기간 3개월)

## 주의사항 / 결정된 사항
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
- 2026-12-10 — 1.4.2(빌드 18) ASC 버전 생성·한/일/중 새 기능 안내·심사 메모 갱신 후 심사 제출(자동 출시 유지) / 심사 결과 대기, 승인 전에 TestFlight 빌드 18로 한자 후보 막대 기기 확인
- 2026-12-10 — 1.4.2(빌드 18) 버전 올림·generic iOS 빌드 통과·아카이브·TestFlight 업로드 / 기기에서 한자 후보 막대 확인, 문제없으면 심사 제출
- 2026-12-10 — 중국어 병음→한자 후보 막대 추가(서버 `/v1/hanzi`, 중국어 레이아웃+재작성 언어 중국어일 때, 후보 탭/스페이스로 첫 후보 확정), 병음 번역 프롬프트 개선, wrangler.toml previews 블록 추가 / Swift 빌드·기기 확인 안 함(Xcode 필요)
- 2026-12-10 — 서버 모델을 Llama 3.3 70B fast로 변경, 처리방침 Workers AI로 수정, 앱 가격 $0.99→무료(즉시), 1.4.1(빌드 17) 업로드·ASC 버전 생성(문구·심사 메모 저장) / 1.4.1 심사 결과 대기, 영상 요청 오면 녹화 첨부
- 2026-12-10 — 슬랭 톤 삭제(저장된 slang은 casual로), 서버를 DeepSeek→Workers AI(gemma-4-26b-a4b-it, `[ai]` 바인딩)로 전환·배포, 기기 설치 / 처리방침(nativetone.html)의 DeepSeek 문구 수정·품질 기기 확인 남음
- 2026-12-07 — 1.4(빌드 16) 심사 제출(새 기능 안내 한·일·중, 심사 메모 1.4 추가) / 심사 결과 대기
- 2026-12-07 — 동시 번역(괄호), 변환 결과 오프라인 재사용(해시 키, 기록 저장 켜짐일 때만, 200개), 1.4(빌드 16) TestFlight 업로드·푸시 / 기기 확인 남음
- 2026-12-04 — 1.3(빌드 15) 업로드·재심사 제출, 커밋·푸시 / 심사 결과·기기 확인 남음
- 2026-12-04 — 기록 삭제 확인창, 설정 화면 분리, 빌드 OK / 미커밋, 기기 확인 남음
- 2026-12-04 — 1.3(빌드 14) 심사 제출, 커밋·푸시 / 심사 결과·기기 확인 남음
- 2026-12-04 — 진동 세기 5단계 슬라이더, 한글 후보 포함 빌드 기기 설치 / 미커밋, 기기 확인 남음
- 2026-12-04 — 연타 누락 대책(키 틈 터치·가장자리 지연), 영어 자동완성·자동 수정, 한글 자동완성(내장 단어 목록) 추가, 빌드 OK(한글 후보 전 버전까지 기기 설치) / 미커밋, 기기 확인 남음
- 2026-11-29 — 1.2(빌드 13) 업로드·심사 제출(한·일·중 새 기능 안내, 심사 메모 1.2로 갱신) / 심사 결과·기기 확인 남음
- 2026-11-29 — 마지막 조합 음절이 앱 전송에서 빠지는 문제: 0.3초 멈춤 시 입력창 반영 추가, 빌드 OK / 미커밋, 기기 확인 남음
- 2026-11-28 — 한글 조합 개선 포함 빌드 12로 1.1 재제출(새 기능 안내·심사 메모 갱신) / 심사 결과 대기
- 2026-11-28 — marked text 폐기(백스페이스 전체 삭제), 조합 중 음절은 상단 바에만 표시 / 설치함, 기기 확인 남음
- 2026-11-28 — 한글만 연속 타자 느림 → 조합 중 단어를 지우기+넣기 대신 marked text 한 번으로 전송 / 설치함, 기기 확인 남음
