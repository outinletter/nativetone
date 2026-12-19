# PROGRESS — NativeTone

> 새 세션에서 "PROGRESS.md 읽고 이어서 해줘"라고 하면 이 파일부터 읽고 이어갑니다. 세션을 마칠 때 '현재 상태 / 다음 할 일 / 최근 변경'을 갱신합니다.
> 원본 전체 이력: `/Volumes/Data/Project/_backup/progress_20261217/NativeTone_PROGRESS.md`

## 프로젝트 개요
- iOS 번역 키보드 · `/Volumes/Data/Project/NativeTone` · `NativeTone.xcodeproj`, 스킴 `NativeTone`(앱)·`NativeToneKeyboard`(키보드 확장) · 먼저 읽을 문서 `README.md`

## 현재 상태 (2026-12-19 기준)
- 1.4.3 출시됨. **1.4.4(빌드 22, 맥락 참고·서류가방 아이콘) 12-17 심사 제출·대기**(자동 출시), 처리방침 갱신 게시. 기기 확인 안 됨.
- 일본어 입력 보강(다음 버전, 빌드 번호 미증가·기기 확인 전): 이모지 추천(한자 아님, 기기 내 사전), 로마자 표 보강. 12-19 커밋·푸시.
- 번역 서버(main 배포): 번역 Gemma 4, 한자 후보 gpt-oss-120b, 다른 모델은 오류일 때만 대체. 번역이 가끔 20~30초 초과(원인 미확인).

## 다음 할 일
- [ ] 일본어 기기 확인: 가나로 "ありがとう" 입력 시 이모지 3개가 윗줄에 뜨고 탭하면 글 뒤에 들어가는지(AI 제안이 뜨면 윗줄이 바뀌어 사라짐), 로마자 `dhisuku`·`xa`·`vu`·`konna`·`nihon`+스페이스(ん) — `Keyboard/JapaneseEmoji.swift`, `LatinComposer.swift Romaji`
- [ ] 일본어 남은 보완: 가나→한자 변환 후보(서버 또는 기기 내 사전), 학습·사용자 사전, 顔文字 키, 작성 중 커서 이동
- [ ] 1.4.4 심사 결과 확인. 블로그 글·`Marketing/app-store` 문구에 맥락 전송 반영
- [ ] 빌드 22 기기 확인: 맥락 참고(대명사 이어짐·되돌리기), 서류가방 아이콘, 괄호 번역 — `Shared/Settings.swift addRecentContext`
- [ ] 중국어: 교정 언어 영어에서도 한자 후보, 후보 전 스페이스·부호·return, 전각 부호 자판, `xi'an`, 후보 막대(3개·탭/스페이스 확정·백스페이스) — `Keyboard/KeyboardViewController.swift typeLatin/commitHanzi/scheduleHanzi`
- [ ] 키보드 입력: 아랫줄 글자 튐·윗줄 후보 눌림(`SuggestionBarView.renderCandidates`), 영어 "a "→"A" 변환, 키 틈·끝 키 연타 누락, 영어 자동 수정(백스페이스 되돌리기)·자동완성, 한글 자동완성(`KoreanWords.swift`), 키 크게 보기 끄면 연타 속도, 스페이스 두 번 마침표
- [ ] 한글 조합(빌드 12~13): 빠른 타자·상단 바 조합 글자·백스페이스 연타·마지막 글자 포함, 멈춘 뒤 이어 치기(`scheduleIdleCommit`)
- [ ] 설정: 기록 삭제 확인창, 하위 페이지 값 저장, 진동 세기 1~5, 동시 번역(괄호)·오프라인 재사용(`Settings.swift extraLanguage/cachedResult`)
- [ ] 오프라인 확장 검토(Apple Translation iOS 18+·사용자 사전), 구독 그룹 NativeTone-Free 정리(제품 ID monthly인데 기간 3개월)

## 주의사항 / 결정된 사항
- Cloudflare Workers Builds는 main 푸시 시 서버를 자동 배포 → `server/` 수정은 main에도 합쳐야 유지(12-13 옛 코드가 배포돼 번역 오류 났음). 번역은 Workers AI(`NATIVETONE_MODEL`로 교체), 추론형이라 `enable_thinking:false`·큰 max_tokens 필요. DEEPSEEK_API_KEY는 더 안 씀.
- Llama 3.3 70B fast는 일본어·한국어에서 뜻 없는 글자를 내므로 쓰지 않음. 모델 교체 시 ko·ja·zh를 실제 호출로 확인.
- iOS 키보드는 사용 중인 앱을 알 수 없어 맥락은 앱 구분 없이 하나(기기에만 보관). 블루투스 키보드 입력은 서드파티 키보드에 전달되지 않아 안내 문구로만 처리.
- 입력은 항상 호스트 입력창에 직접 들어가고 상단 바는 미러·제안만 표시(바 전용 버퍼는 글 유실로 폐기). 한글 조합: 조합 중 음절은 바에만, 입력창에는 완성 음절만(marked text 방식은 백스페이스 연타 문제로 폐기). 조합 음절은 0.3초 멈추면 입력창에도 들어감.
- 설치·TestFlight 업로드는 Release 빌드, ExportOptions.plist는 임시 폴더에서 자주 사라져 매번 새로 생성. 빌드 번호는 `Tools/generate_project.rb`의 CURRENT_PROJECT_VERSION, 파일 추가·삭제 후 `ruby Tools/generate_project.rb` 실행.
- 톤 이름 "학술"→"격식"(저장값 academic 유지). 처리방침 https://outinletter.github.io/privacy-policy/nativetone.html, 지원 …/nativetone-support.html

## 최근 변경
- 2026-12-19 — 일본어 이모지 추천·로마자 표 보강(nn 처리, 끝 n→ん) / 기기 확인, 한자 변환 후보
- 2026-12-17 — 처리방침 게시, 1.4.4 심사 제출 / 심사 결과·기기 확인
- 2026-12-16 — 중국어 재검증·한자 후보 gpt-oss-120b 배포, 지연 대비 대체 모델·main 병합으로 서버 복구, 1.4.4(22) 업로드

## 이전 이력 요약
- 12-11: 1.4.3(21) 업로드·제출·재제출, 스크린샷 15장 제작(`Tools/make_screenshots.py`), 톤 이름 변경, 번역 서버 간헐 지연 확인
