# Notes for Review 초안 (1.4, 빌드 16)

App Store Connect > 앱 심사 정보 > 메모에 붙여 넣는다. 심사 연락처는 `/Volumes/Data/Project/APP_SUBMISSION_INFO.md` 값을 쓴다(이 파일에 복사하지 않음).
1번의 화면 녹화는 실기기에서 직접 찍어 첨부 파일에 올리고, 파일명을 [ ] 안에 적는다.

```
1. Screen recording
A screen recording from a real device is attached ([FILENAME.mp4]). It starts at app launch and shows: enabling the NativeTone keyboard (Settings > General > Keyboard > Keyboards > Add New Keyboard > NativeTone > Allow Full Access), typing in another app, tapping the sparkle button to rewrite the sentence, switching tone, the new "Also translate (in parentheses)" setting, and the history screen. The app has no accounts, no user-generated content shared between users, and no in-app purchases.

2. Purpose and audience
NativeTone is a keyboard that helps non-native English speakers chat with friends abroad. Users can type in Korean, Japanese, Chinese or imperfect English, and the keyboard rewrites it as natural, native-sounding English.

3. How to use the main features
No login or demo account is required. Enable the keyboard as described above and turn on "Allow Full Access" (needed to send the current line to our server for rewriting). In any text field, switch to the NativeTone keyboard, type a sentence and tap the sparkle suggestion bar to replace the sentence.
New in 1.4: Settings > General > "Also translate (in parentheses)" (default Off; Japanese, Chinese or Korean). When on, a translation of the user's own sentence in that language is appended in parentheses, e.g. "Hello (こんにちは)", so a friend who does not read English can still understand. It does not translate incoming messages.
Also new in 1.4: results of earlier conversions can be reused offline (stored on the device only, as hashes, and only when "Save history" is on).

4. External services / SDKs
Only the current line is sent over HTTPS to our own proxy (Cloudflare Workers), which processes it with Cloudflare Workers AI to produce the rewrite. The proxy does not store or log user text. No analytics, advertising or tracking SDKs. No third-party SDKs in the app.

5. Regional differences
None. Features and content are the same in all regions.

6. Regulated industries / third-party materials
Not applicable.
```
