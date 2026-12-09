"""Wireframes (1280x720) for every Role 1 screen + screen flow diagram (PNG + SVG) + PDF bundle."""
import os, sys
from PIL import Image, ImageDraw, ImageFont
ROOT = sys.argv[1]
OUT = os.path.join(ROOT, 'docs/wireframes')
F = '/usr/share/fonts/truetype/google-fonts/'
SYM = {'←': '<', '✓': 'OK', '✗': 'X', '👑': '[crown]', '●': 'o', '▸ ': '> ', '◯': 'Rings', '♥': 'Lives', '⏱': '[clock]', '🏆': '[trophy]',
       '🤖': '[bot]', '❚❚': 'II', '⚡': '[bolt]', '🔊': '[vol]', '⚙': '[gear]', '🏁': 'FINISH', '◉': 'o', '▶': '>', '▼': 'v', '✕': 'X',
       '📶': '[wifi]', '≥': '>=', '─': '-', '★': '*'}
def clean(t):
    for k, v2 in SYM.items(): t = t.replace(k, v2)
    return t
def font(sz, bold=False): return ImageFont.truetype(F + ('Poppins-Bold.ttf' if bold else 'Poppins-Regular.ttf'), sz)
BG, LINE, FILL, ACC, TXT, NOTE = (245, 246, 250), (60, 66, 90), (226, 229, 238), (46, 139, 255), (30, 34, 50), (255, 122, 26)

class WF:
    def __init__(self, title, subtitle):
        self.im = Image.new('RGB', (1280, 800), BG); self.d = ImageDraw.Draw(self.im)
        self.d.rectangle([0, 0, 1280, 64], fill=(11, 16, 48))
        self.d.text((24, 12), title, font=font(26, True), fill=(255, 201, 60))
        self.d.text((1256, 22), subtitle, font=font(14), fill=(200, 205, 230), anchor='ra')
        self.d.rectangle([0, 64, 1279, 783], outline=LINE, width=2)  # 1280x720 canvas at y+64
        self.d.text((8, 786), '1280 x 720 base resolution  •  boxes = Control nodes, orange = notes/anchors', font=font(11), fill=LINE)
    def box(self, x, y, w, h, label='', fill=FILL, bold=False, dash=False, size=15, color=TXT, radius=8):
        y += 64
        if dash:
            for i in range(x, x + w, 12): self.d.line([i, y, min(i + 6, x + w), y], fill=LINE, width=2); self.d.line([i, y + h, min(i + 6, x + w), y + h], fill=LINE, width=2)
            for i in range(y, y + h, 12): self.d.line([x, i, x, min(i + 6, y + h)], fill=LINE, width=2); self.d.line([x + w, i, x + w, min(i + 6, y + h)], fill=LINE, width=2)
        else:
            self.d.rounded_rectangle([x, y, x + w, y + h], radius=radius, fill=fill, outline=LINE, width=2)
        if label:
            self.d.multiline_text((x + w / 2, y + h / 2), clean(label), font=font(size, bold), fill=color, anchor='mm', align='center')
    def btn(self, x, y, w, h, label, primary=False):
        self.box(x, y, w, h, label, fill=(255, 214, 170) if primary else (210, 225, 250), bold=True, size=14)
    def text(self, x, y, s, size=14, bold=False, color=TXT, anchor='la'):
        self.d.text((x, y + 64), clean(s), font=font(size, bold), fill=color, anchor=anchor)
    def note(self, x, y, s):
        self.d.text((x, y + 64), '> ' + clean(s), font=font(12, True), fill=NOTE)
    def img_x(self, x, y, w, h, label):
        self.box(x, y, w, h, '', fill=(235, 236, 242))
        self.d.line([x, y + 64, x + w, y + h + 64], fill=(170, 175, 195), width=2); self.d.line([x + w, y + 64, x, y + h + 64], fill=(170, 175, 195), width=2)
        self.d.text((x + w / 2, y + h / 2 + 64), label, font=font(13, True), fill=TXT, anchor='mm')
    def save(self, name):
        self.im.save(os.path.join(OUT, name)); return self.im

pages = []
# 1 Main menu
w = WF('01  MAIN MENU  —  MainMenu.tscn', 'MainMenuScreen • scripts/ui/main_menu.gd')
w.img_x(0, 0, 1280, 720, ''); w.text(640, 690, 'MenuBackground (parallax sky / mountains / hills + animated speed lines)', 13, anchor='ma')
w.img_x(360, 20, 560, 280, 'LOGO  (TextureRect, AnimationPlayer "logo_idle")')
w.box(430, 317, 420, 330, '', fill=(235, 238, 248))
for i, (t, p) in enumerate([('▶ SINGLE PLAYER', True), ('MULTIPLAYER', False), ('SETTINGS', False), ('EXIT GAME', False)]):
    w.btn(455, 340 + i * 75, 370, 58, t, p)
w.text(640, 690, '', 1); w.note(860, 340, 'MenuPanel anchored at 44% height, grows down')
w.note(860, 360, 'Buttons stagger in (Tween), hover = scale 1.05 + sound')
w.note(860, 380, 'Exit hidden on Web builds')
w.note(40, 320, 'Logo anchors: top 0 → 42% (shrinks on small screens)')
w.box(0, 684, 1280, 36, 'Footer — group / credits / keyboard hint', fill=(220, 224, 235), size=12, radius=0)
pages.append(w.save('01_main_menu.png'))

# 2 Lobby (choose)
w = WF('02a  LOBBY — HOST / JOIN  —  Lobby.tscn', 'LobbyScreen • scripts/ui/lobby.gd')
w.box(0, 0, 1280, 72, '', fill=(200, 205, 225), radius=0); w.btn(20, 14, 110, 44, '← BACK'); w.text(150, 24, 'MULTIPLAYER LOBBY', 22, True)
w.box(1000, 14, 260, 44, '● 📶 OFFLINE / CONNECTING / HOSTING', size=12)
w.note(990, 80, 'StatusBadge = connection status')
w.box(190, 155, 900, 470, '', fill=(235, 238, 248)); w.text(640, 170, 'JOIN THE RACE', 22, True, anchor='ma')
w.text(220, 220, 'YOUR NAME', 14, True); w.box(380, 212, 680, 40, '[ NameEdit ]', fill=(255, 255, 255))
w.box(220, 270, 420, 290, '', fill=(225, 230, 245)); w.text(240, 285, 'HOST GAME', 18, True)
w.text(240, 320, 'Create a room. Friends join with your IP.', 12); w.text(240, 360, 'MAX PLAYERS', 13, True); w.box(400, 352, 220, 36, '[ 2 / 3 / 4 ▼ ]', fill=(255, 255, 255))
w.text(240, 410, 'PORT', 13, True); w.box(400, 402, 220, 36, '[ 7000 ]', fill=(255, 255, 255)); w.btn(240, 490, 380, 54, 'HOST GAME', True)
w.box(660, 270, 400, 290, '', fill=(225, 230, 245)); w.text(680, 285, 'JOIN GAME', 18, True)
w.text(680, 320, "Type the host's IP address.", 12); w.text(680, 360, 'IP ADDRESS', 13, True); w.box(830, 352, 210, 36, '[ 192.168.1.20 ]', fill=(255, 255, 255))
w.text(680, 410, 'PORT', 13, True); w.box(830, 402, 210, 36, '[ 7000 ]', fill=(255, 255, 255)); w.btn(680, 490, 360, 54, 'JOIN GAME')
w.text(640, 590, 'ConnectError: "Please enter a valid IP address"  (red, panel shakes)', 13, True, color=(200, 40, 60), anchor='ma')
w.note(200, 640, 'Validation in UI only (IP + port). Signals: host_requested(name, port, max) / join_requested(name, ip, port)')
w.note(200, 660, 'Connecting state = ConnectingPanel (message + CANCEL)')
pages.append(w.save('02a_lobby_connect.png'))

# 2b Lobby room
w = WF('02b  LOBBY — ROOM (2–4 PLAYERS)  —  Lobby.tscn', 'PlayerCard.tscn instanced dynamically')
w.box(0, 0, 1280, 72, '', fill=(200, 205, 225), radius=0); w.btn(20, 14, 110, 44, '← BACK'); w.text(150, 24, 'MULTIPLAYER LOBBY', 22, True)
w.box(1000, 14, 260, 44, '● HOSTING', size=13)
w.box(40, 92, 1200, 608, '', fill=(235, 238, 248))
w.text(60, 108, '🏁 YOUR ROOM', 22, True); w.box(760, 102, 220, 36, 'MAX [ 4 PLAYERS ▼ ]', fill=(255, 255, 255), size=12); w.text(1220, 108, '3 / 4 PLAYERS', 18, True, anchor='ra')
w.text(60, 145, 'Share your IP with friends • Port 7000', 12)
cards = [('HOST 👑  Ruaa  (YOU)', 'READY ✓', True), ('MockBot_Zip', 'NOT READY ✗', False), ('MockBot_Dash', 'READY ✓', False), ('OPEN SLOT', 'WAITING...', None)]
for i, (n, st, loc) in enumerate(cards):
    x = 105 + i * 270
    w.box(x, 180, 230, 290, '', fill=(255, 240, 200) if loc else ((240, 241, 246) if loc is None else (225, 230, 245)), dash=loc is None)
    w.img_x(x + 60, 215, 110, 110, 'AVATAR'); w.box(x + 20, 335, 190, 8, '', fill=ACC, radius=2)
    w.text(x + 115, 355, n, 13, True, anchor='ma'); w.text(x + 115, 385, st, 13, True, color=(40, 160, 80) if 'READY ✓' in st else (200, 40, 60), anchor='ma')
    w.text(x + 115, 415, 'PING 45 MS', 11, anchor='ma')
w.note(110, 480, 'HFlowContainer: cards wrap on narrow screens. Exactly max_players cards (2, 3 or 4): players first, then open slots')
w.text(640, 520, 'WAITING FOR READY (2/3)   — pulsing label', 15, True, anchor='ma')
w.btn(60, 620, 220, 56, 'LEAVE ROOM'); w.btn(760, 620, 230, 56, '✗ NOT READY / ✓ READY'); w.btn(1010, 620, 210, 56, 'START RACE', True)
w.note(820, 590, 'START RACE: host only, enabled when ≥2 players and all ready')
pages.append(w.save('02b_lobby_room.png'))

# 3 HUD
w = WF('03  GAMEPLAY HUD  —  HUD.tscn', 'RaceHUD • scripts/ui/hud.gd  (single + multiplayer)')
w.img_x(0, 0, 1280, 720, ''); w.text(640, 560, 'GAME WORLD (TileMapLayer level underneath)', 14, True, color=LINE, anchor='ma')
w.box(20, 16, 320, 80, '', fill=(220, 225, 240)); w.img_x(30, 26, 56, 56, 'AV'); w.text(100, 24, 'Player name', 14, True); w.text(100, 50, '◯ 042    ♥ x3', 20, True)
w.box(500, 16, 280, 76, '⏱ 01:23.45\n🏆 2ND / 4', size=18, bold=True, fill=(220, 225, 240))
w.btn(980, 16, 160, 56, '🤖 COACH'); w.btn(1160, 16, 100, 56, '❚❚')
w.box(320, 100, 474, 34, '●──────●────◉─────●─────🏁  RaceProgress (all racers)', size=12, fill=(240, 242, 250))
w.box(970, 92, 290, 200, '', fill=(220, 225, 240)); w.text(985, 102, 'RIVALS', 14, True)
for i, t in enumerate(['1ST  Zip    ◯40   62%', '3RD  Dash   ◯33   48%', '4TH  Nova   ◯12   DC']):
    w.box(985, 130 + i * 50, 260, 40, t, fill=(245, 246, 252), size=12)
w.note(970, 300, 'Multiplayer only — rows created per opponent (1..3)')
w.text(640, 360, '3 · 2 · 1 · GO!   /  CHECKPOINT!', 40, True, color=(200, 150, 30), anchor='mm')
w.note(500, 400, 'CenterMessage — Tween pop (countdown, messages)')
w.box(20, 616, 360, 84, '', fill=(220, 225, 240)); w.text(35, 626, '⚡ SPEED   BOOST!            187', 15, True); w.box(35, 662, 330, 18, '', fill=(255, 190, 120), radius=4)
w.note(20, 590, 'Speed bar turns gold (BoostBar) above max speed')
w.note(500, 470, 'Single player: RIVALS + position hidden (set_mode)')
pages.append(w.save('03_hud.png'))

# 4 Pause
w = WF('04  PAUSE MENU  —  Pause.tscn', 'PauseMenu • scripts/ui/pause_menu.gd')
w.img_x(0, 0, 1280, 720, 'GAME (dimmed: 60% single / 35% multiplayer)')
w.box(420, 90, 440, 540, '', fill=(235, 238, 248)); w.text(640, 110, 'PAUSED / MENU', 30, True, anchor='ma')
w.text(640, 160, 'MULTIPLAYER: THE RACE KEEPS GOING!', 14, True, color=NOTE, anchor='ma')
for i, (t, p) in enumerate([('▶ RESUME', True), ('SETTINGS', False), ('AI COACH', False), ('QUIT TO MENU', False)]):
    w.btn(450, 210 + i * 80, 380, 56, t, p)
w.text(640, 560, 'Esc = resume', 12, anchor='ma')
w.note(880, 220, 'Single player: get_tree().paused = true')
w.note(880, 240, 'Multiplayer: NEVER pauses the tree — local overlay only')
w.note(880, 260, 'menu_opened / menu_closed signals let Role 2')
w.note(880, 280, 'ignore local input while the menu is open')
w.note(880, 300, 'Settings opens as overlay (Settings.tscn instance)')
pages.append(w.save('04_pause.png'))

# 5 Settings
w = WF('05  SETTINGS  —  Settings.tscn', 'SettingsMenu • scripts/ui/settings_menu.gd')
w.box(320, 60, 640, 600, '', fill=(235, 238, 248)); w.text(640, 80, '⚙ SETTINGS', 30, True, anchor='ma')
w.text(350, 140, 'AUDIO', 13, True, color=LINE)
for i, n in enumerate(['MASTER', 'MUSIC', 'EFFECTS']):
    y = 170 + i * 50; w.text(350, y, '🔊 ' + n, 14, True); w.box(500, y, 330, 22, '◯────────', fill=(255, 255, 255), size=11); w.text(930, y, '80%', 14, True, anchor='ra')
w.text(350, 330, 'DISPLAY', 13, True, color=LINE)
for i, n in enumerate(['Fullscreen  [  ◉]', 'V-Sync  [  ◉]', 'Screen shake  [  ◉]']): w.text(350, 360 + i * 36, n, 15)
w.text(350, 480, 'PLAYER', 13, True, color=LINE); w.text(350, 510, 'NAME', 14, True); w.box(470, 502, 460, 38, '[ Ruaa ]', fill=(255, 255, 255))
w.btn(350, 590, 140, 50, 'RESET'); w.btn(780, 590, 150, 50, '← BACK', True)
w.note(980, 170, 'Ring icon = slider grabber')
w.note(980, 190, 'Saved to user://velocity_rush_settings.cfg')
w.note(980, 210, 'Music / SFX buses created at runtime')
pages.append(w.save('05_settings.png'))

# 6 Game over
w = WF('06  GAME OVER / RESULTS  —  GameOver.tscn', 'GameOverScreen • scripts/ui/game_over.gd')
w.box(250, 70, 780, 580, '', fill=(235, 238, 248)); w.text(640, 85, 'YOU WIN! / 2ND PLACE / RACE COMPLETE!', 26, True, anchor='ma')
w.text(640, 130, 'Final leaderboard - 4 racers', 13, anchor='ma')
w.text(290, 170, 'POS        PLAYER                                    TIME          RINGS', 13, True, color=LINE)
for i, t in enumerate(['1ST 🏆  [AV]  Ruaa (YOU)                 01:19.85        52', '2ND      [AV]  MockBot_Zip               01:21.20        40',
                       '3RD      [AV]  MockBot_Dash              01:28.02        33', 'DNF      [AV]  MockBot_Nova              --:--.--        12']):
    w.box(280, 200 + i * 66, 720, 56, t, fill=(255, 240, 200) if i == 0 else (225, 230, 245), size=13)
w.btn(400, 570, 230, 56, 'BACK TO LOBBY', True); w.btn(650, 570, 230, 56, 'MAIN MENU')
w.note(1040, 200, 'Multiplayer: LeaderboardRow per racer,')
w.note(1040, 220, 'sorted (finished by time, then DNF)')
w.note(1040, 260, 'Single player: ★★★ + TIME / RINGS /')
w.note(1040, 280, 'LIVES / BEST TIME grid, RETRY button')
pages.append(w.save('06_game_over.png'))

# 7 Coach chat
w = WF('07  AI COACH CHAT  —  CoachChat.tscn', 'CoachChat • scripts/ui/coach_chat.gd')
w.img_x(0, 0, 1280, 720, 'GAME / HUD (still visible)')
w.box(860, 90, 400, 610, '', fill=(235, 238, 248))
w.text(880, 105, '🤖 COACH VELO', 20, True); w.text(880, 135, '● ONLINE / THINKING / OFFLINE / ERROR', 11); w.btn(1195, 100, 48, 48, '✕')
w.box(875, 165, 370, 36, 'OfflineBanner: "AI offline - quick tips"', fill=(210, 235, 250), size=11)
w.box(875, 207, 370, 36, 'ErrorBanner: "Timed out"   [RETRY]', fill=(250, 215, 220), size=11)
w.box(875, 255, 290, 64, 'Coach bubble (left)', fill=(225, 230, 245), size=12)
w.box(955, 330, 290, 50, 'Player bubble (right)', fill=(200, 220, 255), size=12)
w.box(875, 390, 290, 64, 'Coach bubble ...', fill=(225, 230, 245), size=12)
w.text(880, 470, 'Coach Velo is thinking...', 12, color=LINE)
w.box(875, 500, 170, 28, 'How do I go faster?', size=11, radius=14); w.box(1052, 500, 150, 28, 'Tips for this level', size=11, radius=14)
w.box(875, 600, 270, 44, '[ Ask the coach... ]', fill=(255, 255, 255)); w.btn(1155, 600, 90, 44, 'SEND', True)
w.text(1245, 655, '0/200', 11, anchor='ra')
w.note(860, 60, 'Slides in from the right (Tween). Scroll = message history (max 60)')
w.note(40, 120, 'Signals for Role 4: message_submitted(text), retry_requested(last)')
w.note(40, 140, 'Methods: set_loading(), add_coach_message(), show_error(), set_offline()')
w.note(40, 160, 'Offline fallback answers with local tips — no network')
pages.append(w.save('07_coach_chat.png'))

# ---------- screen flow ----------
def flow():
    W, H = 1600, 900
    im = Image.new('RGB', (W, H), (11, 16, 48)); d = ImageDraw.Draw(im)
    d.text((40, 24), 'VELOCITY RUSH — SCREEN FLOW', font=font(34, True), fill=(255, 201, 60))
    d.text((40, 74), 'Solid = navigation   •   Dashed = overlay (no scene change)   •   Each screen only emits signals when auto_navigate = false', font=font(16), fill=(154, 163, 214))
    N = {'menu': (120, 380, 'MAIN MENU', (46, 139, 255)), 'settings': (120, 640, 'SETTINGS', (42, 49, 112)),
         'lobby': (520, 210, 'MULTIPLAYER\nLOBBY', (255, 62, 138)), 'race': (920, 380, 'GAMEPLAY\n+ HUD', (61, 220, 107)),
         'pause': (920, 640, 'PAUSE MENU', (255, 122, 26)), 'chat': (1300, 640, 'AI COACH\nCHAT', (63, 224, 255)),
         'over': (1300, 210, 'GAME OVER /\nRESULTS', (255, 201, 60)), 'exit': (120, 160, 'EXIT GAME', (255, 75, 75))}
    BW, BH = 230, 100
    def center(k): x, y, *_ = N[k]; return (x + BW / 2, y + BH / 2)
    def edge(a, b, label, dashed=False, off=0, t=0.5):
        (x1, y1), (x2, y2) = center(a), center(b)
        import math
        dx, dy = x2 - x1, y2 - y1; L = math.hypot(dx, dy); ux, uy = dx / L, dy / L
        # clip to box borders
        def clip(cx, cy, s):
            tx = (BW / 2) / abs(ux) if ux else 1e9; ty = (BH / 2) / abs(uy) if uy else 1e9; t = min(tx, ty) + 6
            return cx + s * ux * t, cy + s * uy * t
        px_, py_ = -uy * off, ux * off
        sx, sy = clip(x1, y1, 1); ex, ey = clip(x2, y2, -1)
        sx += px_; sy += py_; ex += px_; ey += py_
        col = (220, 225, 245)
        if dashed:
            n = int(L / 14)
            for i in range(n):
                t0, t1 = i / n, (i + 0.5) / n
                d.line([sx + (ex - sx) * t0, sy + (ey - sy) * t0, sx + (ex - sx) * t1, sy + (ey - sy) * t1], fill=col, width=3)
        else:
            d.line([sx, sy, ex, ey], fill=col, width=3)
        ah = 14
        d.polygon([(ex, ey), (ex - ux * ah - uy * 7, ey - uy * ah + ux * 7), (ex - ux * ah + uy * 7, ey - uy * ah - ux * 7)], fill=col)
        label = clean(label)
        mx, my = sx + (ex - sx) * t + px_ * 1.6, sy + (ey - sy) * t + py_ * 1.6
        tw = d.textlength(label, font=font(14))
        d.rounded_rectangle([mx - tw / 2 - 8, my - 13, mx + tw / 2 + 8, my + 13], radius=8, fill=(26, 31, 77))
        d.text((mx, my), label, font=font(14), fill=(244, 246, 255), anchor='mm')
    edge('menu', 'race', 'Single Player', off=-14)
    edge('menu', 'lobby', 'Multiplayer', off=-16, t=0.35)
    edge('menu', 'settings', 'Settings', dashed=True)
    edge('menu', 'exit', 'Exit Game')
    edge('lobby', 'race', 'Start Race (host)')
    edge('lobby', 'menu', 'Back / Disconnect', off=-16, t=0.3)
    edge('race', 'pause', 'Esc / II', dashed=True, off=-16, t=0.3)
    edge('pause', 'race', 'Resume', dashed=True, off=-16, t=0.3)
    edge('race', 'chat', 'Coach button', dashed=True)
    edge('pause', 'chat', 'AI Coach', dashed=True)
    edge('pause', 'settings', 'Settings', dashed=True)
    edge('race', 'over', 'Finish / no lives', off=-16, t=0.3)
    edge('over', 'lobby', 'Back to Lobby (MP)')
    edge('over', 'race', 'Retry (SP)', off=-16, t=0.3)
    edge('pause', 'menu', 'Quit to Menu')
    for k, (x, y, t, col) in N.items():
        d.rounded_rectangle([x + 6, y + 8, x + BW + 6, y + BH + 8], radius=14, fill=(5, 8, 28))
        d.rounded_rectangle([x, y, x + BW, y + BH], radius=14, fill=col, outline=(11, 16, 48), width=4)
        d.multiline_text((x + BW / 2, y + BH / 2), t, font=font(20, True), fill=(11, 16, 48), anchor='mm', align='center')
    d.text((40, 860), 'Pause in MULTIPLAYER is a local overlay — the shared race is never paused.', font=font(16, True), fill=(255, 122, 26))
    im.save(os.path.join(ROOT, 'docs/design/screen_flow.png'))
    # simple SVG version (editable)
    svg = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" font-family="Poppins, Arial, sans-serif">',
           f'<rect width="{W}" height="{H}" fill="#0B1030"/>', '<defs><marker id="a" markerWidth="10" markerHeight="10" refX="9" refY="5" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#DCE1F5"/></marker></defs>',
           '<text x="40" y="60" font-size="34" font-weight="700" fill="#FFC93C">VELOCITY RUSH — SCREEN FLOW</text>']
    def svg_edge(a, b, label, dashed=False):
        (x1, y1), (x2, y2) = center(a), center(b)
        svg.append(f'<line x1="{x1:.0f}" y1="{y1:.0f}" x2="{x2:.0f}" y2="{y2:.0f}" stroke="#DCE1F5" stroke-width="3" {"stroke-dasharray=\"10 8\"" if dashed else ""} marker-end="url(#a)"/>')
        svg.append(f'<text x="{(x1 + x2) / 2:.0f}" y="{(y1 + y2) / 2 - 8:.0f}" font-size="15" fill="#F4F6FF" text-anchor="middle">{label}</text>')
    for a, b, l, dsh in [('menu', 'race', 'Single Player', 0), ('menu', 'lobby', 'Multiplayer', 0), ('menu', 'settings', 'Settings', 1), ('menu', 'exit', 'Exit', 0),
                         ('lobby', 'race', 'Start Race', 0), ('race', 'pause', 'Esc', 1), ('race', 'chat', 'Coach', 1), ('pause', 'chat', 'AI Coach', 1),
                         ('pause', 'settings', 'Settings', 1), ('race', 'over', 'Finish', 0), ('over', 'lobby', 'Back to Lobby', 0), ('pause', 'menu', 'Quit', 0)]:
        svg_edge(a, b, l, dsh)
    for k, (x, y, t, col) in N.items():
        svg.append(f'<rect x="{x}" y="{y}" width="{BW}" height="{BH}" rx="14" fill="#{col[0]:02X}{col[1]:02X}{col[2]:02X}" stroke="#0B1030" stroke-width="4"/>')
        for i, line in enumerate(t.split('\n')):
            yy = y + BH / 2 + (i - (len(t.split(chr(10))) - 1) / 2) * 24 + 7
            svg.append(f'<text x="{x + BW / 2}" y="{yy:.0f}" font-size="20" font-weight="700" fill="#0B1030" text-anchor="middle">{line}</text>')
    svg.append('</svg>')
    open(os.path.join(ROOT, 'docs/design/screen_flow.svg'), 'w').write('\n'.join(svg))
    return im

fl = flow()
allp = [fl.resize((1280, 720))] + pages
allp[0].save(os.path.join(OUT, 'Velocity_Rush_Wireframes.pdf'), save_all=True, append_images=allp[1:], resolution=100)
print('wireframes ok', len(pages))
