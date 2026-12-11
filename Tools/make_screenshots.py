#!/usr/bin/env python3
"""App Store 스크린샷(매거진형, 언어별 5장). 실행: python3 Tools/make_screenshots.py (macOS 글꼴, Pillow 필요)
Marketing/Screenshots/source 의 실기기 캡처에서 AI 버튼을 지우고 예문만 바꿔 그린다.
예문 번역은 번역 서버의 실제 출력(2026-12-11)이다."""
import os, unicodedata
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Marketing', 'Screenshots')
SYS = '/System/Library/Fonts'
def sysfont(name):
    want = unicodedata.normalize('NFC', name)
    return os.path.join(SYS, next(f for f in os.listdir(SYS) if unicodedata.normalize('NFC', f) == want))
MYUNGJO = f'{SYS}/Supplemental/AppleMyungjo.ttf'
FACES = {
    'sf': (f'{SYS}/SFNS.ttf', 0), 'ny': (f'{SYS}/NewYork.ttf', 0), 'nyi': (f'{SYS}/NewYorkItalic.ttf', 0),
    'ko': (f'{SYS}/AppleSDGothicNeo.ttc', 0), 'koS': (MYUNGJO, 0), 'koB': (MYUNGJO, 0),
    'ja': (sysfont('ヒラギノ角ゴシック W3.ttc'), 0), 'jaS': (sysfont('ヒラギノ明朝 ProN.ttc'), 2), 'jaB': (sysfont('ヒラギノ明朝 ProN.ttc'), 0),
    'zh': (f'{SYS}/Hiragino Sans GB.ttc', 0), 'zhS': (f'{SYS}/Supplemental/Songti.ttc', 1), 'zhB': (f'{SYS}/Supplemental/Songti.ttc', 6),
}
_cache = {}
def font(key, size):
    if (key, size) not in _cache:
        path, index = FACES[key]
        _cache[key, size] = ImageFont.truetype(path, size, index=index)
    return _cache[key, size]

def script(ch, lang):
    o = ord(ch)
    if 0x1100 <= o <= 0x11FF or 0x3130 <= o <= 0x318F or 0xAC00 <= o <= 0xD7AF: return 'ko'
    if 0x3040 <= o <= 0x30FF: return 'ja'
    if 0x3000 <= o <= 0x9FFF or 0xFF00 <= o <= 0xFFEF: return lang if lang in ('ja', 'zh') else 'zh'
    return None

def runs(text, lang, latin, cjk, size):
    """글자별 글꼴. cjk: '' 본문 고딕, 'S' 제목 명조, 'B' 본문 명조."""
    out = []
    for ch in text:
        s = script(ch, lang)
        f = font(s + cjk, size) if s else font('sf' if ch == '↑' else latin, size)
        if out and out[-1][1] is f: out[-1][0] += ch
        else: out.append([ch, f])
    return out

def width(text, lang, latin, cjk, size):
    return sum(f.getlength(t) for t, f in runs(text, lang, latin, cjk, size))

def write(d, x, y, text, size, fill, lang, latin='sf', cjk='', stroke=0):
    """y는 글자의 기준선."""
    for t, f in runs(text, lang, latin, cjk, size):
        d.text((x, y), t, font=f, fill=fill, anchor='ls', stroke_width=stroke, stroke_fill=fill)
        x += f.getlength(t)
    return x

def wrap(text, maxw, lang, latin, cjk, size):
    spaced = not any(script(ch, lang) in ('ja', 'zh') for ch in text)   # 라틴·한글은 낱말 단위
    units, joiner = (text.split(' '), ' ') if spaced else (list(text), '')
    lines, cur = [], ''
    for u in units:
        cand = cur + joiner + u if cur else u
        if cur and width(cand, lang, latin, cjk, size) > maxw and u not in '。、，？！?.':
            lines.append(cur); cur = u
        else: cur = cand
    return lines + [cur]

PAPER, INK, GREY, RULE = (244, 239, 230), (22, 23, 28), (104, 100, 94), (196, 186, 170)
GOLD, ACCENT, NAVY = (201, 168, 106), (150, 106, 40), (18, 30, 56)
M = 96                       # 지면 여백
W, H = 1290, 2796
SCREEN = (86, 765, 1204, 2580)   # source 캡처 안의 화면
BAR_Y, KEYS_END = 1616, 2380

L = {
 'ko': {'edition': '한국어판', 'src': '오늘 회의 시간 좀 늦춰도 될까요?',
   'casual': 'Can we push the meeting back a bit today?', 'formal': "Would it be possible to postpone today's meeting time?",
   'gloss': '오늘 회의 시간 좀 늦춰도 될까요?',
   'tones': ('캐주얼', '격식'), 'typed': '내가 쓴 말',
   'others': [('English', 'Can we push the meeting back a bit today?'), ('日本語', '今日の会議、ちょっと遅らせてもいい？'),
              ('中文', '今天的会议能稍微往后挪一下吗？'), ('Español', '¿Podemos retrasar un poco la reunión de hoy?')],
   'pages': [('쓰기', ['한국어로 쓰면,', '원어민 영어로'], '입력을 멈추면 키보드 위에 자연스러운 영어가 나타나요.'),
             ('적용', ['마음에 들면', '↑ 한 번'], '문장이 바로 바뀌고, 되돌리기도 한 번이면 돼요.'),
             ('톤', ['친구에게도,', '거래처에도'], '캐주얼과 격식, 상황에 맞는 말투를 고르세요.'),
             ('동시 번역', ['영어 옆에', '내 말도 함께'], '동시 번역(괄호)을 켜면 뜻을 확인하며 보낼 수 있어요.'),
             ('언어', ['영어만이', '아니에요'], '바꿀 언어는 다섯 가지 중에서 고를 수 있어요.')]},
 'ja': {'edition': '日本語版', 'src': '今日の打ち合わせ、少し遅らせてもいいですか？',
   'casual': "Is it okay if we push today's meeting back a little bit?", 'formal': "Would it be possible to postpone today's meeting slightly?",
   'gloss': '今日のミーティング、ちょっと後ろにずらしても大丈夫かな？',
   'tones': ('カジュアル', 'フォーマル'), 'typed': '入力した文',
   'others': [('English', "Is it okay if we push today's meeting back a little bit?"), ('한국어', '오늘 회의 조금만 미뤄도 돼?'),
              ('中文', '今天的会议能稍微往后推一下吗？'), ('Español', '¿Podemos retrasar un poco la reunión de hoy?')],
   'pages': [('書く', ['日本語で書けば、', '自然な英語に'], '入力を止めると、キーボードの上に英語が表示されます。'),
             ('反映', ['気に入ったら', '↑ をタップ'], '文がすぐ置き換わり、元に戻すのもワンタップ。'),
             ('トーン', ['友だちにも、', '取引先にも'], 'カジュアルとフォーマル、場面に合う口調を選べます。'),
             ('同時翻訳', ['英文の横に、', '日本語も一緒に'], 'かっこ翻訳をオンにすると、意味を確かめて送れます。'),
             ('言語', ['英語だけじゃ', 'ありません'], '変換先の言語は5つから選べます。')]},
 'zh': {'edition': '中文版', 'src': '今天的会议可以晚一点开始吗？',
   'casual': "Can we start today's meeting a bit later?", 'formal': "Would it be possible to postpone the start of today's meeting to a later time?",
   'gloss': '咱们今天的会能晚点开始吗？',
   'tones': ('休闲', '正式'), 'typed': '你写的话',
   'others': [('English', "Can we start today's meeting a bit later?"), ('한국어', '오늘 회의 좀 늦게 시작해도 돼?'),
              ('日本語', '今日の会議、ちょっと遅めに始めてもいい？'), ('Español', '¿Podemos empezar la reunión un poco más tarde hoy?')],
   'pages': [('书写', ['用中文书写，', '变成地道英文'], '停止输入后，键盘上方就会显示自然的英文。'),
             ('应用', ['满意的话，', '点一下 ↑'], '句子立即替换，撤销也只需一下。'),
             ('语气', ['对朋友，', '也对客户'], '休闲与正式，按场合选择语气。'),
             ('括号翻译', ['英文旁边，', '附上中文'], '开启括号翻译，确认意思后再发送。'),
             ('语言', ['不只是', '英文'], '改写语言有五种可选。')]},
}

# ---------- 기기 화면 ----------
def fit_tail(text, maxw, lang, size):
    if width(text, lang, 'sf', '', size) <= maxw: return text
    while width('...' + text, lang, 'sf', '', size) > maxw: text = text[1:]
    return '...' + text

def screen(lang, state, note, suggestion='', typed=''):
    """state 'suggest': 제안이 떠 있고 ↑ 활성. 'applied': 적용 뒤(되돌리기, ↑ 비활성)."""
    src1 = Image.open(f'{ROOT}/source/{lang}-1.png').convert('RGB')
    src2 = Image.open(f'{ROOT}/source/{lang}-2.png').convert('RGB')
    im = (src1 if state == 'suggest' else src2).copy()
    d = ImageDraw.Draw(im)
    # 노트 본문
    d.rectangle((100, 920, 1195, 1360), fill=(0, 0, 0))
    y = 1012
    lines = [l for para in note for l in wrap(para, 980, lang, 'sf', '', 46)]
    for line in lines:
        end = write(d, 154, y, line, 46, (226, 226, 228), lang); y += 74
    d.rectangle((end + 4, y - 74 - 44, end + 9, y - 74 + 14), fill=(224, 170, 10))
    # 윗줄: AI 버튼 없이 [제안][되돌리기][↑]
    undo = src2.crop((880, 1618, 972, 1710))
    d.rectangle((200, 1620, 1088, 1708), fill=NAVY)
    if state == 'suggest':
        line = Image.new('RGB', (860, 80), NAVY)
        write(ImageDraw.Draw(line), 0, 55, suggestion, 44, GOLD, lang)
        im.paste(line, (216, 1623))
    else:
        im.paste(undo, (986, 1617))
    # 아랫줄: 입력 중인 글
    d.rectangle((200, 1712, 1200, 1796), fill=NAVY)
    end = write(d, 216, 1767, fit_tail(typed, 900, lang, 43), 43, (255, 255, 255), lang)
    d.rectangle((end + 3, 1729, end + 8, 1778), fill=GOLD)
    return im

def rounded(im, radius):
    mask = Image.new('L', (im.width * 2, im.height * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.width * 2 - 1, im.height * 2 - 1), radius * 2, fill=255)
    out = im.convert('RGBA'); out.putalpha(mask.resize(im.size, Image.LANCZOS))
    return out

def place(page, im, x, y, radius=96):
    shadow = Image.new('RGBA', page.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 26, x + im.width, y + im.height + 26), radius, fill=(40, 28, 12, 90))
    page.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(34)))
    page.alpha_composite(rounded(im, radius), (x, y))

# ---------- 지면 ----------
def masthead(d, lang, n, dark):
    ink, rule = (PAPER, (70, 68, 66)) if dark else (INK, RULE)
    write(d, M, 140, 'NativeTone', 58, ink, lang, latin='nyi', stroke=1)
    right = f'{L[lang]["edition"]}   {n:02d} / 05'
    write(d, W - M - width(right, lang, 'ny', 'B', 32), 138, right, 32, ink, lang, latin='ny', cjk='B')
    d.rectangle((M, 178, W - M, 182), fill=ink)
    d.rectangle((M, 190, W - M, 191), fill=rule)

def headline(d, lang, n, dark=False):
    kicker, title, deck = L[lang]['pages'][n - 1]
    ink, grey, accent = (PAPER, (170, 164, 154), GOLD) if dark else (INK, GREY, ACCENT)
    write(d, M, 292, kicker, 38, accent, lang, cjk='S', latin='ny')
    d.rectangle((M + width(kicker, lang, 'ny', 'S', 38) + 28, 279, W - M, 280), fill=accent)
    size = 138
    while max(width(t, lang, 'ny', 'S', size) for t in title) > W - 2 * M: size -= 4
    for i, t in enumerate(title):
        write(d, M - 4, 458 + i * 168, t, size, accent if i == 1 else ink, lang, latin='ny', cjk='S', stroke=3 if lang == 'ko' else 1)   # AppleMyungjo는 굵기가 하나
    size = 42
    while width(deck, lang, 'ny', 'B', size) > W - 2 * M: size -= 2
    write(d, M, 722, deck, size, grey, lang, latin='ny', cjk='B')

def paragraph(d, x, y, text, size, lead, maxw, fill, lang, latin='ny', cjk='B'):
    for line in wrap(text, maxw, lang, latin, cjk, size):
        write(d, x, y, line, size, fill, lang, latin=latin, cjk=cjk, stroke=0); y += lead
    return y

def keyboard(lang, suggestion, typed):
    return screen(lang, 'suggest', [typed], suggestion, typed).crop((SCREEN[0], BAR_Y, SCREEN[2], KEYS_END))

def render(lang, n):
    c = L[lang]; dark = n == 4
    page = Image.new('RGBA', (W, H), (INK if dark else PAPER) + (255,))
    d = ImageDraw.Draw(page)
    masthead(d, lang, n, dark)
    headline(d, lang, n, dark)
    if n in (1, 2, 4):
        if n == 1:
            shot = screen(lang, 'suggest', [c['src']], c['casual'], c['src'])
        elif n == 2:
            shot = screen(lang, 'applied', [c['casual']], typed=c['casual'])
        else:
            sent = f'{c["casual"]} ({c["gloss"]})'
            shot = screen(lang, 'applied', [sent], typed=sent)
        place(page, shot.crop(SCREEN), (W - (SCREEN[2] - SCREEN[0])) // 2, 832)
    elif n == 3:
        d.rectangle((M, 812, W - M, 813), fill=RULE)
        write(d, M, 884, c['typed'], 34, GREY, lang, latin='ny', cjk='B')
        paragraph(d, M, 954, c['src'], 48, 68, W - 2 * M, INK, lang)
        y = 1092
        for label, text in zip(c['tones'], (c['casual'], c['formal'])):
            d.rectangle((M, y, W - M, y + 3), fill=INK)
            write(d, M, y + 80, label, 44, ACCENT, lang, latin='ny', cjk='S')
            paragraph(d, M, y + 182, text, 66, 84, W - 2 * M, INK, lang, latin='nyi')
            y += 420
        place(page, keyboard(lang, c['casual'], c['src']), 86, 1960, 44)
    else:
        y = 812
        for name, text in c['others']:
            d.rectangle((M, y, W - M, y + 2), fill=INK)
            own = {'日本語': 'ja', '中文': 'zh', '한국어': 'ko'}.get(name, lang)   # 그 언어의 글꼴로
            write(d, M, y + 68, name, 36, ACCENT, own, latin='ny', cjk='S')
            paragraph(d, M, y + 146, text, 52, 66, W - 2 * M, INK, own)
            y += 284
        place(page, keyboard(lang, c['casual'], c['src']), 86, 1990, 44)
    return page.convert('RGB')

if __name__ == '__main__':
    for lang in L:
        for n in range(1, 6):
            im = render(lang, n)
            im.save(f'{ROOT}/iPhone-6.9in_1290x2796/{lang}-{n}.png')
            small = im.resize((1206, round(H * 1206 / W)), Image.LANCZOS)   # 1206x2615
            canvas = Image.new('RGB', (1206, 2622), small.getpixel((2, small.height - 2)))
            canvas.paste(small, (0, 0))
            canvas.save(f'{ROOT}/iPhone-6.3in_1206x2622/{lang}-{n}.png')
    sheet = Image.new('RGB', (5 * 430 + 6 * 16, 3 * 932 + 4 * 16), (120, 120, 120))
    for row, lang in enumerate(L):
        for n in range(1, 6):
            im = Image.open(f'{ROOT}/iPhone-6.9in_1290x2796/{lang}-{n}.png').resize((430, 932), Image.LANCZOS)
            sheet.paste(im, (16 + (n - 1) * 446, 16 + row * 948))
    sheet.save(os.path.join(os.environ.get('SHEET_DIR', '/tmp'), 'sheet.png'))
    print('ok')
