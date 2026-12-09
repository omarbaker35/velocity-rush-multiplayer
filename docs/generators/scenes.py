"""Generates all Role 1 .tscn scenes."""
import os, sys, json
sys.path.insert(0, os.path.dirname(__file__))
from tscn import *

ROOT = sys.argv[1]
def P(*a): return os.path.join(ROOT, *a)
ICON = lambda n: f'res://assets/art/icons/icon_{n}.png'

def anim(scene, sid, name, length, loop, tracks):
    lines = [f'[sub_resource type="Animation" id="{sid}"]', f'resource_name = "{name}"', f'length = {length}']
    if loop: lines.append('loop_mode = 1')
    for i, (path, times, values) in enumerate(tracks):
        lines += [f'tracks/{i}/type = "value"', f'tracks/{i}/imported = false', f'tracks/{i}/enabled = true',
                  f'tracks/{i}/path = NodePath("{path}")', f'tracks/{i}/interp = 1', f'tracks/{i}/loop_wrap = true',
                  f'tracks/{i}/keys = {{', '"times": PackedFloat32Array(' + ', '.join(str(t) for t in times) + '),',
                  '"transitions": PackedFloat32Array(' + ', '.join('1' for _ in times) + '),', '"update": 0,',
                  '"values": [' + ', '.join(v(x) for x in values) + ']', '}']
    scene.raw_sub('\n'.join(lines))
    return sid

def library(scene, sid, anims):
    body = ',\n'.join(f'&"{n}": SubResource("{a}")' for n, a in anims)
    scene.raw_sub(f'[sub_resource type="AnimationLibrary" id="{sid}"]\n_data = {{\n{body}\n}}')
    return Raw(f'{{\n&"": SubResource("{sid}")\n}}')

def tex(s, path): return s.res('Texture2D', path)
def icon_rect(s, parent, name, icon, size=24, unique=False, **extra):
    props = c(custom_minimum_size=V2(size, size), size_flags_vertical=CENTER, texture=tex(s, ICON(icon)), expand_mode=1, stretch_mode=5)
    props.update(extra)
    return s.node(name, 'TextureRect', parent, props, unique=unique)
def label(s, parent, name, text, var=None, unique=False, **extra):
    props = c(text=text)
    if var: props['theme_type_variation'] = SN(var)
    props.update(extra)
    return s.node(name, 'Label', parent, props, unique=unique)
def button(s, parent, name, text, var=None, icon=None, unique=True, **extra):
    props = c(text=text)
    if var: props['theme_type_variation'] = SN(var)
    if icon: props['icon'] = tex(s, ICON(icon))
    props.update(extra)
    return s.node(name, 'Button', parent, props, unique=unique)
def spacer(s, parent, name='Spacer', h=True):
    return s.node(name, 'Control', parent, c(size_flags_horizontal=EXPAND) if h else c(size_flags_vertical=EXPAND))
def script(s, path): return s.res('Script', path)
def theme(s): return s.res('Theme', THEME)

# =====================================================================
def menu_background():
    s = Scene()
    root = s.node('MenuBackground', 'Control', None, full(mouse_filter=2, texture_filter=1, script=script(s, 'res://scripts/ui/components/menu_background.gd')))
    for n, f in [('Sky', 'bg_sky'), ('Mountains', 'bg_mountains'), ('Hills', 'bg_hills')]:
        extra = {}
        if n != 'Sky':  # wider so the drift tween never shows an edge
            extra = dict(offset_left=-40.0, offset_right=40.0)
        s.node(n, 'TextureRect', '.', fill(mouse_filter=2, texture=tex(s, f'res://assets/art/backgrounds/{f}.png'), expand_mode=1, stretch_mode=6, **extra))
    s.node('SpeedLines', 'TextureRect', '.', fill(offset_right=1280.0, mouse_filter=2, modulate=C('FFFFFF', 0.55),
                                                 texture=tex(s, 'res://assets/art/backgrounds/speed_lines.png'), stretch_mode=1))
    s.node('Sparkles', 'TextureRect', '.', fill(mouse_filter=2, texture=tex(s, 'res://assets/art/backgrounds/sparkle_tile.png'), stretch_mode=1))
    a = anim(s, 'Animation_speed_lines', 'speed_lines', 0.8, True, [('SpeedLines:position', [0, 0.8], [V2(0, 0), V2(-640, 0)])])
    s.node('AnimationPlayer', 'AnimationPlayer', '.', {'libraries': library(s, 'AnimationLibrary_bg', [('speed_lines', a)])})
    s.write(P('scenes/ui/components/MenuBackground.tscn'))

def player_card():
    s = Scene()
    s.node('PlayerCard', 'PanelContainer', None, dict(custom_minimum_size=V2(210, 280), offset_right=210.0, offset_bottom=280.0,
           theme_type_variation=SN('CardPanel'), texture_filter=1, script=script(s, 'res://scripts/ui/components/player_card.gd')))
    vb = s.node('VBox', 'VBoxContainer', '.', c(theme_override_constants__separation=8))
    top = s.node('TopRow', 'HBoxContainer', vb, c())
    hb = s.node('HostBadge', 'HBoxContainer', top, c(theme_override_constants__separation=4), unique=True)
    icon_rect(s, hb, 'CrownIcon', 'crown', 22)
    label(s, hb, 'HostLabel', 'HOST', 'BadgeLabel')
    spacer(s, top)
    label(s, top, 'YouTag', 'YOU', 'BadgeLabel', unique=True, theme_override_colors__font_color=C('3FE0FF'))
    s.node('Avatar', 'TextureRect', vb, c(custom_minimum_size=V2(104, 104), size_flags_horizontal=CENTER,
           texture=tex(s, 'res://assets/art/avatars/avatar_1_blue.png'), expand_mode=1, stretch_mode=5), unique=True)
    s.node('ColorBar', 'ColorRect', vb, c(custom_minimum_size=V2(0, 6), color=C('2E8BFF')), unique=True)
    label(s, vb, 'NameLabel', 'Player', 'NameLabel', unique=True, horizontal_alignment=1, text_overrun_behavior=3, clip_text=True)
    row = s.node('StatusRow', 'HBoxContainer', vb, c(alignment=1, theme_override_constants__separation=6))
    s.node('ReadyIcon', 'TextureRect', row, c(custom_minimum_size=V2(22, 22), size_flags_vertical=CENTER, texture=tex(s, ICON('cross')),
           expand_mode=1, stretch_mode=5), unique=True)
    label(s, row, 'ReadyLabel', 'NOT READY', 'HUDCaption', unique=True)
    label(s, vb, 'ConnectionLabel', 'CONNECTED', 'MutedLabel', unique=True, horizontal_alignment=1)
    fix_overrides(s)
    s.write(P('scenes/ui/components/PlayerCard.tscn'))

def fix_overrides(s):
    # property names cannot contain '/' as python kwargs -> we used '__'
    s.nodes = [n.replace('theme_override_constants__', 'theme_override_constants/')
                .replace('theme_override_colors__', 'theme_override_colors/')
                .replace('theme_override_font_sizes__', 'theme_override_font_sizes/')
                .replace('theme_override_styles__', 'theme_override_styles/')
                .replace('theme_override_fonts__', 'theme_override_fonts/') for n in s.nodes]

def opponent_row():
    s = Scene()
    s.node('OpponentRow', 'PanelContainer', None, dict(custom_minimum_size=V2(260, 0), offset_right=260.0, offset_bottom=40.0, mouse_filter=2,
           theme_type_variation=SN('RowPanel'), texture_filter=1, script=script(s, 'res://scripts/ui/components/opponent_row.gd')))
    hb = s.node('HBox', 'HBoxContainer', '.', c(theme_override_constants__separation=8))
    label(s, hb, 'PositionLabel', '2ND', 'HUDCaption', unique=True, custom_minimum_size=V2(44, 0))
    s.node('Avatar', 'TextureRect', hb, c(custom_minimum_size=V2(28, 28), size_flags_vertical=CENTER, expand_mode=1, stretch_mode=5,
           texture=tex(s, 'res://assets/art/avatars/avatar_2_magenta.png')), unique=True)
    label(s, hb, 'NameLabel', 'Rival', 'NameLabel', unique=True, size_flags_horizontal=EXPAND, clip_text=True, text_overrun_behavior=3,
          theme_override_font_sizes__font_size=14)
    icon_rect(s, hb, 'RingIcon', 'ring', 18)
    label(s, hb, 'RingsLabel', '0', 'HUDCaption', unique=True, custom_minimum_size=V2(30, 0))
    label(s, hb, 'StatusLabel', '0%', 'HUDCaption', unique=True, custom_minimum_size=V2(48, 0), horizontal_alignment=2)
    fix_overrides(s)
    s.write(P('scenes/ui/components/OpponentRow.tscn'))

def leaderboard_row():
    s = Scene()
    s.node('LeaderboardRow', 'PanelContainer', None, dict(custom_minimum_size=V2(0, 56), offset_right=640.0, offset_bottom=56.0,
           theme_type_variation=SN('RowPanel'), texture_filter=1, script=script(s, 'res://scripts/ui/components/leaderboard_row.gd')))
    hb = s.node('HBox', 'HBoxContainer', '.', c(theme_override_constants__separation=12))
    label(s, hb, 'PositionLabel', '1ST', 'HUDValue', unique=True, custom_minimum_size=V2(80, 0), theme_override_font_sizes__font_size=24, vertical_alignment=1)
    s.node('Trophy', 'TextureRect', hb, c(custom_minimum_size=V2(28, 28), size_flags_vertical=CENTER, expand_mode=1, stretch_mode=5,
           texture=tex(s, ICON('trophy'))), unique=True)
    s.node('Avatar', 'TextureRect', hb, c(custom_minimum_size=V2(40, 40), size_flags_vertical=CENTER, expand_mode=1, stretch_mode=5,
           texture=tex(s, 'res://assets/art/avatars/avatar_1_blue.png')), unique=True)
    label(s, hb, 'NameLabel', 'Player', 'NameLabel', unique=True, size_flags_horizontal=EXPAND, clip_text=True, text_overrun_behavior=3)
    label(s, hb, 'TimeLabel', '00:00.00', 'HUDValue', unique=True, custom_minimum_size=V2(150, 0), theme_override_font_sizes__font_size=16, horizontal_alignment=2)
    icon_rect(s, hb, 'RingIcon', 'ring', 22)
    label(s, hb, 'RingsLabel', '0', 'HUDValue', unique=True, custom_minimum_size=V2(50, 0), theme_override_font_sizes__font_size=16)
    fix_overrides(s)
    s.write(P('scenes/ui/components/LeaderboardRow.tscn'))

def chat_bubble():
    s = Scene()
    s.node('ChatBubble', 'HBoxContainer', None, dict(offset_right=360.0, offset_bottom=60.0, size_flags_horizontal=EXPAND,
           theme_override_constants__separation=0, script=script(s, 'res://scripts/ui/components/chat_bubble.gd')))
    s.node('LeftSpacer', 'Control', '.', c(size_flags_horizontal=EXPAND, mouse_filter=2))
    b = s.node('Bubble', 'PanelContainer', '.', c(size_flags_horizontal=EXPAND, size_flags_stretch_ratio=5.0, theme_type_variation=SN('BubbleCoach')))
    vb = s.node('VBox', 'VBoxContainer', b, c(theme_override_constants__separation=2))
    label(s, vb, 'SenderLabel', 'COACH VELO', 'SubHeaderLabel', unique=True)
    label(s, vb, 'TextLabel', 'Message', None, unique=True, autowrap_mode=3, theme_override_font_sizes__font_size=15)
    s.node('RightSpacer', 'Control', '.', c(size_flags_horizontal=EXPAND, mouse_filter=2))
    fix_overrides(s)
    s.write(P('scenes/ui/components/ChatBubble.tscn'))

# =====================================================================
def settings():
    s = Scene()
    s.node('Settings', 'Control', None, full(texture_filter=1, process_mode=3, theme=theme(s), script=script(s, 'res://scripts/ui/settings_menu.gd')))
    s.node('Dim', 'ColorRect', '.', fill(color=C('0B1030', 0.75)))
    panel = s.node('SettingsPanel', 'PanelContainer', '.', centered(640, 600), unique=True)
    vb = s.node('VBox', 'VBoxContainer', panel, c(theme_override_constants__separation=10))
    tr = s.node('TitleRow', 'HBoxContainer', vb, c(alignment=1))
    icon_rect(s, tr, 'GearIcon', 'gear', 36)
    label(s, tr, 'Title', 'SETTINGS', 'HeaderLabel')
    label(s, vb, 'AudioHeader', 'AUDIO', 'SubHeaderLabel')
    grid = s.node('AudioGrid', 'GridContainer', vb, c(columns=4))
    for key, text in [('Master', 'MASTER'), ('Music', 'MUSIC'), ('Sfx', 'EFFECTS')]:
        icon_rect(s, grid, f'{key}Icon', 'volume', 24)
        label(s, grid, f'{key}Label', text, 'HUDCaption', custom_minimum_size=V2(110, 0))
        s.node(f'{key}Slider', 'HSlider', grid, c(custom_minimum_size=V2(0, 28), size_flags_horizontal=EXPAND, size_flags_vertical=CENTER,
               max_value=100.0, step=1.0, value=80.0), unique=True)
        label(s, grid, f'{key}Value', '80%', 'HUDCaption', unique=True, custom_minimum_size=V2(64, 0), horizontal_alignment=2)
    label(s, vb, 'DisplayHeader', 'DISPLAY', 'SubHeaderLabel')
    s.node('FullscreenCheck', 'CheckButton', vb, c(text='Fullscreen'), unique=True)
    s.node('VsyncCheck', 'CheckButton', vb, c(text='V-Sync', button_pressed=True), unique=True)
    s.node('ShakeCheck', 'CheckButton', vb, c(text='Screen shake', button_pressed=True), unique=True)
    label(s, vb, 'PlayerHeader', 'PLAYER', 'SubHeaderLabel')
    nr = s.node('NameRow', 'HBoxContainer', vb, c())
    label(s, nr, 'NameLabel', 'NAME', 'HUDCaption', custom_minimum_size=V2(110, 0), vertical_alignment=1)
    s.node('NameEdit', 'LineEdit', nr, c(size_flags_horizontal=EXPAND, placeholder_text='Your racer name', max_length=16), unique=True)
    s.node('Gap', 'Control', vb, c(custom_minimum_size=V2(0, 8)))
    br = s.node('Buttons', 'HBoxContainer', vb, c())
    button(s, br, 'ResetButton', 'RESET', 'GhostButton')
    spacer(s, br)
    button(s, br, 'BackButton', 'BACK', 'PrimaryButton', 'back')
    fix_overrides(s)
    s.write(P('scenes/ui/Settings.tscn'))

def main_menu():
    s = Scene()
    s.node('MainMenu', 'Control', None, full(texture_filter=1, theme=theme(s), script=script(s, 'res://scripts/ui/main_menu.gd')))
    s.node('Background', None, '.', fill(), instance=s.res('PackedScene', 'res://scenes/ui/components/MenuBackground.tscn'))
    s.node('Logo', 'TextureRect', '.', anchored(0.5, 0.0, 0.5, 0.42, -280, 20, 280, 0, pivot_offset=V2(280, 130),
           texture=tex(s, 'res://assets/art/logo/velocity_rush_logo.png'), expand_mode=1, stretch_mode=5), unique=True)
    panel = s.node('MenuPanel', 'PanelContainer', '.', anchored(0.5, 0.44, 0.5, 0.44, -210, 0, 210, 330, gv=1), unique=True)
    vb = s.node('Buttons', 'VBoxContainer', panel, c(theme_override_constants__separation=14))
    button(s, vb, 'SinglePlayerButton', 'SINGLE PLAYER', 'PrimaryButton', 'play', custom_minimum_size=V2(0, 58))
    button(s, vb, 'MultiplayerButton', 'MULTIPLAYER', None, 'join', custom_minimum_size=V2(0, 58))
    button(s, vb, 'SettingsButton', 'SETTINGS', None, 'gear', custom_minimum_size=V2(0, 58))
    button(s, vb, 'ExitButton', 'EXIT GAME', 'DangerButton', 'exit', custom_minimum_size=V2(0, 58))
    label(s, '.', 'Footer', "Velocity Rush  •  Group 4  •  UI/UX: Rua'a Saleh  •  Arrow keys + Enter to select", 'MutedLabel', unique=True,
          **anchored(0, 1, 1, 1, 0, -36, 0, -10, gv=0), horizontal_alignment=1)
    a = anim(s, 'Animation_logo_idle', 'logo_idle', 2.4, True,
             [('Logo:scale', [0, 1.2, 2.4], [V2(1, 1), V2(1.035, 1.035), V2(1, 1)]),
              ('Logo:rotation', [0, 0.6, 1.8, 2.4], [0.0, 0.012, -0.012, 0.0])])
    s.node('LogoAnimation', 'AnimationPlayer', '.', {'libraries': library(s, 'AnimationLibrary_menu', [('logo_idle', a)])}, unique=True)
    s.node('Settings', None, '.', {'visible': False}, instance=s.res('PackedScene', 'res://scenes/ui/Settings.tscn'), unique=True)
    fix_overrides(s)
    # Footer label: the helper put layout_mode=2 first; anchored() overrides it to 1 (dict order keeps last value)
    s.write(P('scenes/ui/MainMenu.tscn'))

def lobby():
    s = Scene()
    s.node('Lobby', 'Control', None, full(texture_filter=1, theme=theme(s), script=script(s, 'res://scripts/ui/lobby.gd')))
    s.node('Background', None, '.', fill(), instance=s.res('PackedScene', 'res://scenes/ui/components/MenuBackground.tscn'))
    s.node('Dim', 'ColorRect', '.', fill(mouse_filter=2, color=C('0B1030', 0.35)))
    top = s.node('TopBar', 'PanelContainer', '.', anchored(0, 0, 1, 0, 0, 0, 0, 72, gv=1, theme_type_variation=SN('TopBarPanel')))
    th = s.node('HBox', 'HBoxContainer', top, c(theme_override_constants__separation=18))
    button(s, th, 'BackButton', 'BACK', 'GhostButton', 'back')
    label(s, th, 'Title', 'MULTIPLAYER LOBBY', 'HeaderLabel', vertical_alignment=1)
    spacer(s, th)
    badge = s.node('StatusBadge', 'PanelContainer', th, c(theme_type_variation=SN('HUDPanel'), size_flags_vertical=CENTER), unique=True)
    bh = s.node('HBox', 'HBoxContainer', badge, c(theme_override_constants__separation=8))
    s.node('StatusDot', 'ColorRect', bh, c(custom_minimum_size=V2(12, 12), size_flags_vertical=CENTER, color=C('9AA3D6')), unique=True)
    icon_rect(s, bh, 'WifiIcon', 'wifi', 24)
    label(s, bh, 'StatusLabel', 'OFFLINE', 'HUDCaption', unique=True)

    # ---- connect (host / join) panel
    cp = s.node('ConnectPanel', 'PanelContainer', '.', centered(900, 470, dy=30), unique=True)
    cv = s.node('VBox', 'VBoxContainer', cp, c(theme_override_constants__separation=14))
    label(s, cv, 'Header', 'JOIN THE RACE', 'HeaderLabel', horizontal_alignment=1)
    nr = s.node('NameRow', 'HBoxContainer', cv, c())
    icon_rect(s, nr, 'UserIcon', 'user', 28)
    label(s, nr, 'NameCaption', 'YOUR NAME', 'HUDCaption', custom_minimum_size=V2(150, 0), vertical_alignment=1)
    s.node('NameEdit', 'LineEdit', nr, c(size_flags_horizontal=EXPAND, placeholder_text='Enter your racer name', max_length=16), unique=True)
    cols = s.node('Columns', 'HBoxContainer', cv, c(size_flags_vertical=EXPAND, theme_override_constants__separation=20))
    # host card
    hc = s.node('HostCard', 'PanelContainer', cols, c(size_flags_horizontal=EXPAND, theme_type_variation=SN('CardPanel')))
    hv = s.node('VBox', 'VBoxContainer', hc, c(theme_override_constants__separation=10))
    hr = s.node('HeaderRow', 'HBoxContainer', hv, c())
    icon_rect(s, hr, 'Icon', 'host', 32)
    label(s, hr, 'Header', 'HOST GAME', 'HeaderLabel', theme_override_font_sizes__font_size=24, vertical_alignment=1)
    label(s, hv, 'Help', 'Create a room. Friends join with your IP address.', 'MutedLabel', autowrap_mode=3)
    r1 = s.node('MaxRow', 'HBoxContainer', hv, c())
    label(s, r1, 'Caption', 'MAX PLAYERS', 'HUDCaption', custom_minimum_size=V2(140, 0), vertical_alignment=1)
    s.node('MaxPlayersOption', 'OptionButton', r1, c(size_flags_horizontal=EXPAND, theme_override_font_sizes__font_size=16), unique=True)
    r2 = s.node('PortRow', 'HBoxContainer', hv, c())
    label(s, r2, 'Caption', 'PORT', 'HUDCaption', custom_minimum_size=V2(140, 0), vertical_alignment=1)
    s.node('HostPortEdit', 'LineEdit', r2, c(size_flags_horizontal=EXPAND, placeholder_text='7000', max_length=5), unique=True)
    spacer(s, hv, h=False)
    button(s, hv, 'HostButton', 'HOST GAME', 'PrimaryButton', 'host')
    # join card
    jc = s.node('JoinCard', 'PanelContainer', cols, c(size_flags_horizontal=EXPAND, theme_type_variation=SN('CardPanel')))
    jv = s.node('VBox', 'VBoxContainer', jc, c(theme_override_constants__separation=10))
    jr = s.node('HeaderRow', 'HBoxContainer', jv, c())
    icon_rect(s, jr, 'Icon', 'join', 32)
    label(s, jr, 'Header', 'JOIN GAME', 'HeaderLabel', theme_override_font_sizes__font_size=24, vertical_alignment=1)
    label(s, jv, 'Help', "Type the host's IP address (same Wi-Fi / LAN).", 'MutedLabel', autowrap_mode=3)
    r3 = s.node('IpRow', 'HBoxContainer', jv, c())
    label(s, r3, 'Caption', 'IP ADDRESS', 'HUDCaption', custom_minimum_size=V2(140, 0), vertical_alignment=1)
    s.node('IpEdit', 'LineEdit', r3, c(size_flags_horizontal=EXPAND, placeholder_text='192.168.1.20', max_length=64), unique=True)
    r4 = s.node('PortRow', 'HBoxContainer', jv, c())
    label(s, r4, 'Caption', 'PORT', 'HUDCaption', custom_minimum_size=V2(140, 0), vertical_alignment=1)
    s.node('JoinPortEdit', 'LineEdit', r4, c(size_flags_horizontal=EXPAND, placeholder_text='7000', max_length=5), unique=True)
    spacer(s, jv, h=False)
    button(s, jv, 'JoinButton', 'JOIN GAME', None, 'join')
    label(s, cv, 'ConnectError', '', 'ErrorLabel', unique=True, horizontal_alignment=1, autowrap_mode=3)

    # ---- connecting panel
    kp = s.node('ConnectingPanel', 'PanelContainer', '.', centered(520, 240), unique=True)
    kv = s.node('VBox', 'VBoxContainer', kp, c(alignment=1, theme_override_constants__separation=16))
    icon_rect(s, kv, 'WifiIcon', 'wifi', 64, size_flags_horizontal=CENTER)
    label(s, kv, 'ConnectingLabel', 'Connecting...', 'HUDCaption', unique=True, horizontal_alignment=1, autowrap_mode=3)
    label(s, kv, 'Hint', 'Waiting for the network...', 'MutedLabel', horizontal_alignment=1)
    button(s, kv, 'CancelConnectButton', 'CANCEL', 'GhostButton', size_flags_horizontal=CENTER)

    # ---- room panel
    rp = s.node('RoomPanel', 'PanelContainer', '.', anchored(0, 0, 1, 1, 40, 92, -40, -20), unique=True)
    rv = s.node('VBox', 'VBoxContainer', rp, c(theme_override_constants__separation=10))
    rh = s.node('HeaderRow', 'HBoxContainer', rv, c())
    icon_rect(s, rh, 'FlagIcon', 'flag', 32)
    label(s, rh, 'RoomTitle', 'YOUR ROOM', 'HeaderLabel', unique=True, vertical_alignment=1)
    spacer(s, rh)
    mr = s.node('RoomMaxRow', 'HBoxContainer', rh, c(), unique=True)
    label(s, mr, 'Caption', 'MAX', 'HUDCaption', vertical_alignment=1)
    s.node('RoomMaxPlayersOption', 'OptionButton', mr, c(custom_minimum_size=V2(170, 0), theme_override_font_sizes__font_size=16), unique=True)
    label(s, rh, 'PlayerCountLabel', '1 / 4 PLAYERS', 'HUDValue', unique=True, theme_override_font_sizes__font_size=24, vertical_alignment=1)
    label(s, rv, 'AddressLabel', '', 'MutedLabel', unique=True)
    sc = s.node('CardScroll', 'ScrollContainer', rv, c(size_flags_vertical=EXPAND, horizontal_scroll_mode=0))
    s.node('PlayerCards', 'HFlowContainer', sc, c(size_flags_horizontal=EXPAND, size_flags_vertical=EXPAND, alignment=1), unique=True)
    label(s, rv, 'WaitingLabel', 'WAITING FOR PLAYERS...', 'HUDCaption', unique=True, horizontal_alignment=1)
    bb = s.node('BottomRow', 'HBoxContainer', rv, c())
    button(s, bb, 'DisconnectButton', 'LEAVE ROOM', 'DangerButton', 'exit')
    spacer(s, bb)
    button(s, bb, 'ReadyButton', 'NOT READY', 'ReadyToggle', 'cross', toggle_mode=True, custom_minimum_size=V2(230, 0))
    button(s, bb, 'StartRaceButton', 'START RACE', 'PrimaryButton', 'flag', disabled=True)

    toast = s.node('Toast', 'PanelContainer', '.', anchored(0.5, 1, 0.5, 1, -320, -96, 320, -36, gv=0, theme_type_variation=SN('InfoPanel'), mouse_filter=2), unique=True)
    label(s, toast, 'ToastLabel', '', None, unique=True, horizontal_alignment=1, autowrap_mode=3)
    s.node('MockBackend', 'Node', '.', dict(script=script(s, 'res://scripts/ui/mock/mock_lobby_backend.gd')))
    fix_overrides(s)
    s.write(P('scenes/ui/Lobby.tscn'))

def hud():
    s = Scene()
    s.node('HUD', 'Control', None, full(mouse_filter=2, texture_filter=1, theme=theme(s), script=script(s, 'res://scripts/ui/hud.gd')))
    tl = s.node('TopLeft', 'PanelContainer', '.', anchored(0, 0, 0, 0, 20, 16, 340, 96, gh=1, gv=1, mouse_filter=2, theme_type_variation=SN('HUDPanel')))
    th = s.node('HBox', 'HBoxContainer', tl, c())
    s.node('PlayerAvatar', 'TextureRect', th, c(custom_minimum_size=V2(56, 56), size_flags_vertical=CENTER, expand_mode=1, stretch_mode=5,
           texture=tex(s, 'res://assets/art/avatars/avatar_1_blue.png')), unique=True)
    tv = s.node('VBox', 'VBoxContainer', th, c(theme_override_constants__separation=0))
    label(s, tv, 'PlayerName', 'Player', 'NameLabel', unique=True)
    sr = s.node('StatsRow', 'HBoxContainer', tv, c(theme_override_constants__separation=8))
    icon_rect(s, sr, 'RingIcon', 'ring', 28, unique=True, pivot_offset=V2(14, 14))
    label(s, sr, 'RingsValue', '000', 'HUDValue', unique=True)
    lb = s.node('LivesBox', 'HBoxContainer', sr, c(theme_override_constants__separation=4), unique=True)
    s.node('Gap', 'Control', lb, c(custom_minimum_size=V2(10, 0)))
    icon_rect(s, lb, 'LifeIcon', 'life', 28)
    label(s, lb, 'LivesValue', 'x3', 'HUDValue', unique=True)

    tc = s.node('TopCenter', 'PanelContainer', '.', anchored(0.5, 0, 0.5, 0, -140, 16, 140, 92, gv=1, mouse_filter=2, theme_type_variation=SN('HUDPanel')))
    tcv = s.node('VBox', 'VBoxContainer', tc, c(theme_override_constants__separation=0, alignment=1))
    trow = s.node('TimeRow', 'HBoxContainer', tcv, c(alignment=1))
    icon_rect(s, trow, 'TimerIcon', 'timer', 28)
    label(s, trow, 'TimeValue', '00:00.00', 'HUDValue', unique=True)
    pb = s.node('PositionBox', 'HBoxContainer', tcv, c(alignment=1), unique=True)
    icon_rect(s, pb, 'TrophyIcon', 'trophy', 20)
    label(s, pb, 'PositionValue', '1ST/4', 'HUDValue', unique=True, theme_override_font_sizes__font_size=24)

    trr = s.node('TopRight', 'HBoxContainer', '.', anchored(1, 0, 1, 0, -300, 16, -20, 76, gh=0, gv=1, alignment=2))
    button(s, trr, 'CoachButton', 'COACH', 'HUDButton', 'robot', tooltip_text='Ask the AI coach (chat)')
    button(s, trr, 'PauseButton', '', 'HUDButton', 'pause', tooltip_text='Menu (Esc)', custom_minimum_size=V2(56, 56))

    rp = s.node('RaceProgress', 'Control', '.', anchored(0.25, 0, 0.62, 0, 0, 100, 0, 134, gv=1,
                script=script(s, 'res://scripts/ui/components/race_progress_bar.gd')), unique=True)

    op = s.node('OpponentsPanel', 'PanelContainer', '.', anchored(1, 0, 1, 0, -310, 92, -20, 120, gh=0, gv=1, mouse_filter=2,
                theme_type_variation=SN('HUDPanel')), unique=True)
    ov = s.node('VBox', 'VBoxContainer', op, c(theme_override_constants__separation=6))
    orow = s.node('Header', 'HBoxContainer', ov, c())
    icon_rect(s, orow, 'FlagIcon', 'flag', 20)
    label(s, orow, 'Title', 'RIVALS', 'HUDCaption')
    s.node('OpponentList', 'VBoxContainer', ov, c(theme_override_constants__separation=6), unique=True)

    bl = s.node('BottomLeft', 'PanelContainer', '.', anchored(0, 1, 0, 1, 20, -104, 380, -20, gh=1, gv=0, mouse_filter=2, theme_type_variation=SN('HUDPanel')))
    bv = s.node('VBox', 'VBoxContainer', bl, c(theme_override_constants__separation=4))
    br = s.node('Row', 'HBoxContainer', bv, c())
    icon_rect(s, br, 'SpeedIcon', 'speed', 28)
    label(s, br, 'Caption', 'SPEED', 'HUDCaption', vertical_alignment=1)
    label(s, br, 'BoostLabel', 'BOOST!', 'BadgeLabel', unique=True, vertical_alignment=1)
    spacer(s, br)
    label(s, br, 'SpeedValue', '000', 'HUDValue', unique=True)
    s.node('SpeedBar', 'ProgressBar', bv, c(custom_minimum_size=V2(320, 18), theme_type_variation=SN('SpeedBar'), show_percentage=False), unique=True)

    label(s, '.', 'CenterMessage', 'GO!', 'CountdownLabel', unique=True, **centered(900, 220), horizontal_alignment=1, vertical_alignment=1, mouse_filter=2)
    a1 = anim(s, 'Animation_ring_pulse', 'ring_pulse', 0.35, False,
              [('TopLeft/HBox/VBox/StatsRow/RingIcon:scale', [0, 0.1, 0.35], [V2(1, 1), V2(1.6, 1.6), V2(1, 1)]),
               ('TopLeft/HBox/VBox/StatsRow/RingsValue:modulate', [0, 0.1, 0.35], [C('FFFFFF'), Raw('Color(1.5, 1.3, 0.4, 1)'), C('FFFFFF')])])
    a2 = anim(s, 'Animation_life_lost', 'life_lost', 0.6, False,
              [('TopLeft:modulate', [0, 0.1, 0.3, 0.6], [C('FFFFFF'), Raw('Color(2, 0.4, 0.4, 1)'), C('FFFFFF'), C('FFFFFF')]),
               ('TopLeft/HBox/VBox/StatsRow/LivesBox:scale', [0, 0.15, 0.6], [V2(1, 1), V2(1.3, 1.3), V2(1, 1)])])
    s.node('HUDAnimation', 'AnimationPlayer', '.', {'libraries': library(s, 'AnimationLibrary_hud', [('ring_pulse', a1), ('life_lost', a2)])}, unique=True)
    fix_overrides(s)
    s.write(P('scenes/ui/HUD.tscn'))

def pause():
    s = Scene()
    s.node('Pause', 'Control', None, full(process_mode=3, texture_filter=1, theme=theme(s), script=script(s, 'res://scripts/ui/pause_menu.gd')))
    s.node('Dim', 'ColorRect', '.', fill(color=C('0B1030', 0.6)), unique=True)
    pp = s.node('PausePanel', 'PanelContainer', '.', centered(440, 540), unique=True)
    vb = s.node('VBox', 'VBoxContainer', pp, c(theme_override_constants__separation=14))
    label(s, vb, 'PauseTitle', 'PAUSED', 'TitleLabel', unique=True, horizontal_alignment=1)
    label(s, vb, 'ModeNote', 'Game paused', 'MutedLabel', unique=True, horizontal_alignment=1, autowrap_mode=3)
    for n, t, var, ic in [('ResumeButton', 'RESUME', 'PrimaryButton', 'play'), ('SettingsButton', 'SETTINGS', None, 'gear'),
                          ('CoachButton', 'AI COACH', None, 'robot'), ('QuitButton', 'QUIT TO MENU', 'DangerButton', 'exit')]:
        button(s, vb, n, t, var, ic, custom_minimum_size=V2(0, 54))
    label(s, vb, 'Hint', 'Esc = resume', 'MutedLabel', horizontal_alignment=1)
    s.node('Settings', None, '.', {'visible': False}, instance=s.res('PackedScene', 'res://scenes/ui/Settings.tscn'), unique=True)
    fix_overrides(s)
    s.write(P('scenes/ui/Pause.tscn'))

def game_over():
    s = Scene()
    s.node('GameOver', 'Control', None, full(texture_filter=1, theme=theme(s), script=script(s, 'res://scripts/ui/game_over.gd')))
    s.node('Background', None, '.', fill(), instance=s.res('PackedScene', 'res://scenes/ui/components/MenuBackground.tscn'))
    s.node('Dim', 'ColorRect', '.', fill(mouse_filter=2, color=C('0B1030', 0.45)))
    rp = s.node('ResultsPanel', 'PanelContainer', '.', centered(780, 580), unique=True)
    vb = s.node('VBox', 'VBoxContainer', rp, c(theme_override_constants__separation=12))
    label(s, vb, 'ResultTitle', 'RACE COMPLETE!', 'TitleLabel', unique=True, horizontal_alignment=1)
    label(s, vb, 'ResultSubtitle', '', 'MutedLabel', unique=True, horizontal_alignment=1)
    sb = s.node('SingleResults', 'VBoxContainer', vb, c(size_flags_vertical=EXPAND, theme_override_constants__separation=16), unique=True)
    s.node('Stars', 'HBoxContainer', sb, c(alignment=1), unique=True)
    g = s.node('StatsGrid', 'GridContainer', sb, c(size_flags_horizontal=CENTER, columns=3, theme_override_constants__h_separation=18))
    for ic, cap, val in [('timer', 'TIME', 'TimeValue'), ('ring', 'RINGS', 'RingsValue'), ('life', 'LIVES LEFT', 'LivesValue'), ('star', 'BEST TIME', 'BestValue')]:
        icon_rect(s, g, f'{val}Icon', ic, 32)
        label(s, g, f'{val}Caption', cap, 'HUDCaption', custom_minimum_size=V2(170, 0), vertical_alignment=1)
        label(s, g, val, '0', 'HUDValue', unique=True, custom_minimum_size=V2(220, 0), horizontal_alignment=2)
    mb = s.node('MultiResults', 'VBoxContainer', vb, c(size_flags_vertical=EXPAND, visible=False), unique=True)
    hr = s.node('HeaderRow', 'HBoxContainer', mb, c(theme_override_constants__separation=12))
    s.node('Pad', 'Control', hr, c(custom_minimum_size=V2(12, 0)))
    label(s, hr, 'Pos', 'POS', 'SubHeaderLabel', custom_minimum_size=V2(132, 0))
    label(s, hr, 'Player', 'PLAYER', 'SubHeaderLabel', size_flags_horizontal=EXPAND)
    label(s, hr, 'Time', 'TIME', 'SubHeaderLabel', custom_minimum_size=V2(150, 0), horizontal_alignment=2)
    label(s, hr, 'Rings', 'RINGS', 'SubHeaderLabel', custom_minimum_size=V2(96, 0), horizontal_alignment=2)
    s.node('LeaderboardRows', 'VBoxContainer', mb, c(theme_override_constants__separation=8), unique=True)
    bt = s.node('Buttons', 'HBoxContainer', vb, c(alignment=1, theme_override_constants__separation=16))
    button(s, bt, 'RetryButton', 'RETRY', 'PrimaryButton', 'play')
    button(s, bt, 'LobbyButton', 'BACK TO LOBBY', 'PrimaryButton', 'join')
    button(s, bt, 'MenuButton', 'MAIN MENU', None, 'back')
    fix_overrides(s)
    s.write(P('scenes/ui/GameOver.tscn'))

def coach_chat():
    s = Scene()
    s.node('CoachChat', 'Control', None, full(mouse_filter=2, process_mode=3, texture_filter=1, theme=theme(s),
           script=script(s, 'res://scripts/ui/coach_chat.gd')))
    w = s.node('ChatWindow', 'PanelContainer', '.', anchored(1, 0, 1, 1, -420, 90, -20, -20, gh=0), unique=True)
    vb = s.node('VBox', 'VBoxContainer', w, c(theme_override_constants__separation=10))
    hd = s.node('Header', 'HBoxContainer', vb, c())
    icon_rect(s, hd, 'RobotIcon', 'robot', 40)
    tb = s.node('TitleBox', 'VBoxContainer', hd, c(size_flags_horizontal=EXPAND, theme_override_constants__separation=0))
    label(s, tb, 'Title', 'COACH VELO', 'HeaderLabel', theme_override_font_sizes__font_size=24)
    sr = s.node('StatusRow', 'HBoxContainer', tb, c(theme_override_constants__separation=6))
    s.node('StatusDot', 'ColorRect', sr, c(custom_minimum_size=V2(10, 10), size_flags_vertical=CENTER, color=C('3DDC6B')), unique=True)
    label(s, sr, 'StatusLabel', 'ONLINE', 'HUDCaption', unique=True)
    button(s, hd, 'CloseButton', '', 'HUDButton', 'cross', tooltip_text='Close (Esc)', custom_minimum_size=V2(48, 48), size_flags_vertical=CENTER)
    ob = s.node('OfflineBanner', 'PanelContainer', vb, c(theme_type_variation=SN('InfoPanel')), unique=True)
    label(s, ob, 'OfflineLabel', 'AI coach is offline.', None, unique=True, autowrap_mode=3, theme_override_font_sizes__font_size=14)
    eb = s.node('ErrorBanner', 'PanelContainer', vb, c(theme_type_variation=SN('ErrorPanel')), unique=True)
    eh = s.node('HBox', 'HBoxContainer', eb, c())
    label(s, eh, 'ErrorLabel', 'Something went wrong.', None, unique=True, size_flags_horizontal=EXPAND, autowrap_mode=3, theme_override_font_sizes__font_size=14)
    button(s, eh, 'RetryButton', 'RETRY', 'GhostButton', size_flags_vertical=CENTER)
    ms = s.node('MessageScroll', 'ScrollContainer', vb, c(size_flags_vertical=EXPAND, horizontal_scroll_mode=0), unique=True)
    s.node('MessageList', 'VBoxContainer', ms, c(size_flags_horizontal=EXPAND, theme_override_constants__separation=10), unique=True)
    tr = s.node('TypingRow', 'HBoxContainer', vb, c(), unique=True)
    icon_rect(s, tr, 'Dots', 'chat', 20)
    label(s, tr, 'TypingLabel', 'Coach Velo is thinking', 'MutedLabel', unique=True)
    sg = s.node('Suggestions', 'HFlowContainer', vb, c(theme_override_constants__h_separation=6, theme_override_constants__v_separation=6), unique=True)
    for i, t in enumerate(['How do I go faster?', 'Tips for this level', 'How do boost pads work?']):
        button(s, sg, f'Chip{i + 1}', t, 'ChipButton', unique=False)
    ir = s.node('InputRow', 'HBoxContainer', vb, c(theme_override_constants__separation=8))
    s.node('MessageInput', 'LineEdit', ir, c(size_flags_horizontal=EXPAND, placeholder_text='Ask the coach...', max_length=200), unique=True)
    button(s, ir, 'SendButton', 'SEND', 'PrimaryButton', theme_override_font_sizes__font_size=16)
    label(s, vb, 'CharCount', '0/200', 'MutedLabel', unique=True, horizontal_alignment=2, theme_override_font_sizes__font_size=12)
    s.node('MockCoach', 'Node', '.', dict(script=script(s, 'res://scripts/ui/mock/mock_coach_responder.gd')))
    fix_overrides(s)
    s.write(P('scenes/ui/CoachChat.tscn'))

def race_preview():
    s = Scene()
    s.node('RacePreview', 'Node2D', None, dict(texture_filter=1, script=script(s, 'res://scripts/ui/mock/race_preview.gd')))
    s.node('Level', None, '.', dict(enable_test_tools=False), instance=s.res('PackedScene', 'res://scenes/levels/DemoLevel.tscn'))
    ui = s.node('UILayer', 'CanvasLayer', '.', dict(layer=10))
    s.node('HUD', None, ui, {}, instance=s.res('PackedScene', 'res://scenes/ui/HUD.tscn'), unique=True)
    s.node('Pause', None, ui, {}, instance=s.res('PackedScene', 'res://scenes/ui/Pause.tscn'), unique=True)
    s.node('CoachChat', None, ui, {}, instance=s.res('PackedScene', 'res://scenes/ui/CoachChat.tscn'), unique=True)
    s.write(P('scenes/ui/RacePreview.tscn'))

def ui_preview():
    s = Scene()
    s.node('UIPreview', 'Control', None, full(texture_filter=1, theme=theme(s), script=script(s, 'res://scripts/ui/ui_preview.gd')))
    s.node('Bg', 'ColorRect', '.', fill(color=C('05081C')))
    hb = s.node('HBox', 'HBoxContainer', '.', fill(theme_override_constants__separation=0))
    sb = s.node('Sidebar', 'PanelContainer', hb, c(custom_minimum_size=V2(270, 0), theme_type_variation=SN('TopBarPanel')))
    sc = s.node('Scroll', 'ScrollContainer', sb, c(horizontal_scroll_mode=0))
    vb = s.node('VBox', 'VBoxContainer', sc, c(size_flags_horizontal=EXPAND, theme_override_constants__separation=8))
    label(s, vb, 'Title', 'UI PREVIEW', 'HeaderLabel', theme_override_font_sizes__font_size=24)
    label(s, vb, 'Sub', 'Role 1 test bench - MOCK data only', 'MutedLabel', autowrap_mode=3)
    label(s, vb, 'ScreensHeader', 'SCREENS', 'SubHeaderLabel')
    s.node('ScreenButtons', 'VBoxContainer', vb, c(theme_override_constants__separation=6), unique=True)
    label(s, vb, 'MockHeader', 'MOCK DATA', 'SubHeaderLabel')
    s.node('MockButtons', 'VBoxContainer', vb, c(theme_override_constants__separation=6), unique=True)
    label(s, vb, 'FrameHeader', 'FRAME SIZE (RESPONSIVE)', 'SubHeaderLabel')
    s.node('FrameButtons', 'VBoxContainer', vb, c(theme_override_constants__separation=6), unique=True)
    label(s, vb, 'LogLabel', '', 'MutedLabel', unique=True, autowrap_mode=3)
    st = s.node('Stage', 'Control', hb, c(size_flags_horizontal=EXPAND, clip_contents=True), unique=True)
    frame_style = s.sub('StyleBoxFlat', 'StyleBoxFlat_frame', {'bg_color': C('0B1030'), 'border_width_left': 2, 'border_width_top': 2,
                        'border_width_right': 2, 'border_width_bottom': 2, 'border_color': C('3FE0FF', 0.5)})
    s.node('Frame', 'Panel', st, dict(layout_mode=0, offset_right=1010.0, offset_bottom=720.0, clip_contents=True,
           theme_override_styles__panel=frame_style), unique=True)
    fix_overrides(s)
    s.write(P('scenes/ui/UIPreview.tscn'))

def demo_level():
    data = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tilemap_data.json')))
    s = Scene()
    ts = s.res('TileSet', 'res://assets/tiles/velocity_tileset.tres')
    s.node('DemoLevel', 'Node2D', None, dict(texture_filter=1, script=script(s, 'res://scripts/levels/demo_level.gd')))
    for n, f, sc in [('SkyLayer', 'bg_sky', 0.05), ('MountainLayer', 'bg_mountains', 0.2), ('HillLayer', 'bg_hills', 0.45)]:
        layer = s.node(n, 'Parallax2D', '.', dict(scroll_scale=V2(sc, 0), repeat_size=V2(1280, 0), repeat_times=3, z_index=-10))
        s.node('Sprite', 'Sprite2D', layer, dict(scale=V2(2, 2), texture=tex(s, f'res://assets/art/backgrounds/{f}.png'), centered=False))
    s.node('Ground', 'TileMapLayer', '.', dict(tile_map_data=Raw(data['GROUND']), tile_set=ts))
    s.node('Decoration', 'TileMapLayer', '.', dict(tile_map_data=Raw(data['DECORATION']), tile_set=ts, collision_enabled=False))
    s.node('Hazards', 'TileMapLayer', '.', dict(tile_map_data=Raw(data['HAZARDS']), tile_set=ts))
    s.node('TestBalls', 'Node2D', '.', {})
    s.node('LevelCamera', 'Camera2D', '.', dict(position=V2(640, 408), script=script(s, 'res://scripts/levels/level_camera.gd')))
    il = s.node('TestInfo', 'CanvasLayer', '.', dict(layer=5))
    ip = s.node('InfoPanel', 'PanelContainer', il, dict(offset_left=12.0, offset_top=12.0, offset_right=900.0, offset_bottom=60.0,
                mouse_filter=2, theme=theme(s), theme_type_variation=SN('HUDPanel')))
    label(s, ip, 'TileInfoLabel', 'Tile info', None, unique=True, theme_override_font_sizes__font_size=13)
    fix_overrides(s)
    s.write(P('scenes/levels/DemoLevel.tscn'))

if __name__ == '__main__':
    for f in [menu_background, player_card, opponent_row, leaderboard_row, chat_bubble, settings, main_menu, lobby, hud,
              pause, game_over, coach_chat, race_preview, ui_preview, demo_level]:
        f(); print('wrote', f.__name__)
