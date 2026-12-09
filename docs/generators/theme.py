"""Generates res://assets/art/theme/velocity_rush_theme.tres (Godot 4 Theme resource)."""
import os, sys
ROOT = sys.argv[1]

def col(h, a=1.0):
    h = h.lstrip('#'); r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return f'Color({r:.3f}, {g:.3f}, {b:.3f}, {a:.3f})'

P = dict(navy='0B1030', indigo='1A1F4D', panel='2A3170', blue='2E8BFF', cyan='3FE0FF', gold='FFC93C',
         orange='FF7A1A', magenta='FF3E8A', green='3DDC6B', red='FF4B4B', white='F4F6FF', muted='9AA3D6')

ext, subs, items = [], [], []
def E(typ, path):
    i = f'{len(ext) + 1}_res'; ext.append(f'[ext_resource type="{typ}" path="{path}" id="{i}"]'); return f'ExtResource("{i}")'

def SB(name, bg=None, a=1.0, border=0, border_col=None, bottom=None, radius=8, margins=(12, 8, 12, 8),
       shadow=None, shadow_size=0, shadow_off=(0, 0), skew=0.0, draw_center=True, expand=0, radii=None):
    L = [f'[sub_resource type="StyleBoxFlat" id="{name}"]']
    m = margins
    L += [f'content_margin_left = {m[0]}.0', f'content_margin_top = {m[1]}.0', f'content_margin_right = {m[2]}.0', f'content_margin_bottom = {m[3]}.0']
    if bg: L.append(f'bg_color = {col(P.get(bg, bg), a)}')
    if not draw_center: L.append('draw_center = false')
    if skew: L.append(f'skew = Vector2({skew}, 0)')
    if border:
        b = bottom if bottom is not None else border
        L += [f'border_width_left = {border}', f'border_width_top = {border}', f'border_width_right = {border}', f'border_width_bottom = {b}']
        bc = border_col or 'navy'
        L.append(f'border_color = {col(P.get(bc if isinstance(bc, str) else bc[0], bc if isinstance(bc, str) else bc[0]), 1.0 if isinstance(bc, str) else bc[1])}')
    r = radii or (radius,) * 4
    L += [f'corner_radius_top_left = {r[0]}', f'corner_radius_top_right = {r[1]}', f'corner_radius_bottom_right = {r[2]}', f'corner_radius_bottom_left = {r[3]}']
    if expand:
        L += [f'expand_margin_left = {expand}.0', f'expand_margin_top = {expand}.0', f'expand_margin_right = {expand}.0', f'expand_margin_bottom = {expand}.0']
    if shadow:
        L += [f'shadow_color = {col(P.get(shadow[0], shadow[0]), shadow[1])}', f'shadow_size = {shadow_size}', f'shadow_offset = Vector2({shadow_off[0]}, {shadow_off[1]})']
    L.append('anti_aliasing = false')
    subs.append('\n'.join(L)); return f'SubResource("{name}")'

def EMPTY(name):
    subs.append(f'[sub_resource type="StyleBoxEmpty" id="{name}"]'); return f'SubResource("{name}")'

def I(k, v): items.append(f'{k} = {v}')

f_body = E('FontFile', 'res://assets/fonts/Poppins-Regular.ttf')
f_bold = E('FontFile', 'res://assets/fonts/Poppins-Bold.ttf')
f_pix = E('FontFile', 'res://assets/fonts/velocity_pixel.ttf')
f_disp = E('FontFile', 'res://assets/fonts/ArchivoBlack-Regular.ttf')
t_ring = E('Texture2D', 'res://assets/art/icons/icon_ring.png')

BTN_M = (20, 10, 20, 12)
def button_set(prefix, normal_bg, hover_bg, pressed_bg, font_hover='white', border_hover='cyan'):
    n = SB(f'{prefix}_normal', normal_bg, border=3, bottom=6, border_col='navy', radius=8, margins=BTN_M, skew=0.08,
           shadow=('navy', 0.5), shadow_size=0, shadow_off=(0, 0))
    h = SB(f'{prefix}_hover', hover_bg, border=3, bottom=6, border_col=border_hover, radius=8, margins=BTN_M, skew=0.08,
           shadow=(border_hover, 0.35), shadow_size=10)
    p = SB(f'{prefix}_pressed', pressed_bg, border=3, bottom=3, border_col='navy', radius=8, margins=(20, 13, 20, 9), skew=0.08)
    d = SB(f'{prefix}_disabled', 'indigo', a=0.7, border=3, bottom=6, border_col='panel', radius=8, margins=BTN_M, skew=0.08)
    return n, h, p, d

# ---------------- base ----------------
I('default_font', f_body); I('default_font_size', 18)

# Button
n, h, p, d = button_set('btn', 'panel', 'blue', 'indigo')
focus = SB('btn_focus', draw_center=False, border=3, border_col='gold', radius=10, margins=(0, 0, 0, 0), expand=3, skew=0.08)
for k, v in [('normal', n), ('hover', h), ('pressed', p), ('disabled', d), ('focus', focus), ('hover_pressed', p)]:
    I(f'Button/styles/{k}', v)
I('Button/fonts/font', f_pix); I('Button/font_sizes/font_size', 24)
for k, c in [('font_color', 'white'), ('font_hover_color', 'white'), ('font_focus_color', 'white'), ('font_pressed_color', 'gold'),
             ('font_hover_pressed_color', 'gold'), ('font_disabled_color', 'muted'), ('icon_normal_color', 'white'),
             ('icon_hover_color', 'white'), ('icon_pressed_color', 'gold'), ('icon_disabled_color', 'muted')]:
    I(f'Button/colors/{k}', col(P[c], 0.55 if 'disabled' in k else 1.0))
I('Button/colors/font_outline_color', col(P['navy'])); I('Button/constants/outline_size', 4)
I('Button/constants/h_separation', 12)

def variation(name, base, styles=None, colors=None, font=None, size=None, consts=None):
    I(f'{name}/base_type', f'&"{base}"')
    for k, v in (styles or {}).items(): I(f'{name}/styles/{k}', v)
    for k, v in (colors or {}).items(): I(f'{name}/colors/{k}', v)
    if font: I(f'{name}/fonts/font', font)
    if size: I(f'{name}/font_sizes/font_size', size)
    for k, v in (consts or {}).items(): I(f'{name}/constants/{k}', v)

n, h, p, d = button_set('primary', 'orange', 'gold', 'BF4F0A', border_hover='white')
variation('PrimaryButton', 'Button', dict(normal=n, hover=h, pressed=p, disabled=d, hover_pressed=p),
          dict(font_hover_color=col(P['navy']), font_hover_pressed_color=col(P['navy']), icon_hover_color=col(P['navy'])))
n, h, p, d = button_set('danger', 'B8263A', 'red', '7A1426', border_hover='white')
variation('DangerButton', 'Button', dict(normal=n, hover=h, pressed=p, disabled=d, hover_pressed=p))
gn = SB('ghost_normal', 'panel', a=0.0, border=2, border_col=('muted', 0.6), radius=8, margins=(14, 8, 14, 8))
gh = SB('ghost_hover', 'panel', a=0.9, border=2, border_col='cyan', radius=8, margins=(14, 8, 14, 8))
gp = SB('ghost_pressed', 'indigo', border=2, border_col='cyan', radius=8, margins=(14, 9, 14, 7))
variation('GhostButton', 'Button', dict(normal=gn, hover=gh, pressed=gp, disabled=gn, hover_pressed=gp), size=16)
ib_n = SB('icon_btn_normal', 'navy', a=0.75, border=2, border_col=('white', 0.25), radius=10, margins=(8, 8, 8, 8))
ib_h = SB('icon_btn_hover', 'blue', border=2, border_col='cyan', radius=10, margins=(8, 8, 8, 8), shadow=('cyan', 0.35), shadow_size=8)
ib_p = SB('icon_btn_pressed', 'indigo', border=2, border_col='cyan', radius=10, margins=(8, 9, 8, 7))
variation('HUDButton', 'Button', dict(normal=ib_n, hover=ib_h, pressed=ib_p, hover_pressed=ib_p, disabled=ib_n), size=16)
ch_n = SB('chip_normal', 'panel', border=1, border_col='blue', radius=14, margins=(10, 4, 10, 4))
ch_h = SB('chip_hover', 'blue', border=1, border_col='cyan', radius=14, margins=(10, 4, 10, 4))
variation('ChipButton', 'Button', dict(normal=ch_n, hover=ch_h, pressed=ch_n, hover_pressed=ch_h, disabled=ch_n), font=f_body, size=13,
          consts=dict(outline_size=0))
rdy_n = SB('ready_normal', 'B8263A', border=3, bottom=6, border_col='navy', radius=8, margins=BTN_M, skew=0.08)
rdy_p = SB('ready_pressed', '1E9E4A', border=3, bottom=6, border_col='navy', radius=8, margins=BTN_M, skew=0.08)
rdy_h = SB('ready_hover', 'red', border=3, bottom=6, border_col='white', radius=8, margins=BTN_M, skew=0.08)
rdy_hp = SB('ready_hover_pressed', 'green', border=3, bottom=6, border_col='white', radius=8, margins=BTN_M, skew=0.08)
variation('ReadyToggle', 'Button', dict(normal=rdy_n, pressed=rdy_p, hover=rdy_h, hover_pressed=rdy_hp))

# Panels
panel = SB('panel_main', 'indigo', a=0.94, border=3, border_col='blue', radius=16, margins=(28, 24, 28, 24),
           shadow=('000000', 0.45), shadow_size=16, shadow_off=(0, 8))
I('PanelContainer/styles/panel', panel); I('Panel/styles/panel', panel)
variation('CardPanel', 'PanelContainer', dict(panel=SB('panel_card', 'panel', border=2, border_col=('blue', 0.6), radius=12, margins=(14, 14, 14, 14))))
variation('CardPanelLocal', 'PanelContainer', dict(panel=SB('panel_card_local', 'panel', border=3, border_col='gold', radius=12, margins=(14, 14, 14, 14),
                                                             shadow=('gold', 0.25), shadow_size=10)))
variation('CardPanelEmpty', 'PanelContainer', dict(panel=SB('panel_card_empty', 'navy', a=0.5, border=2, border_col=('muted', 0.35), radius=12, margins=(14, 14, 14, 14))))
variation('HUDPanel', 'PanelContainer', dict(panel=SB('panel_hud', 'navy', a=0.72, border=2, border_col=('white', 0.15), radius=10, margins=(14, 8, 14, 8), skew=0.06)))
variation('ErrorPanel', 'PanelContainer', dict(panel=SB('panel_error', '4A1028', a=0.95, border=2, border_col='red', radius=10, margins=(14, 10, 14, 10))))
variation('InfoPanel', 'PanelContainer', dict(panel=SB('panel_info', '10305A', a=0.95, border=2, border_col='cyan', radius=10, margins=(14, 10, 14, 10))))
variation('TopBarPanel', 'PanelContainer', dict(panel=SB('panel_topbar', 'navy', a=0.85, radius=0, margins=(24, 12, 24, 12))))
variation('BubblePlayer', 'PanelContainer', dict(panel=SB('bubble_player', 'blue', radii=(14, 14, 4, 14), margins=(14, 8, 14, 10))))
variation('BubbleCoach', 'PanelContainer', dict(panel=SB('bubble_coach', 'panel', border=1, border_col='cyan', radii=(14, 14, 14, 4), margins=(14, 8, 14, 10))))
variation('BubbleSystem', 'PanelContainer', dict(panel=SB('bubble_system', 'navy', a=0.6, radius=8, margins=(10, 4, 10, 4))))
variation('RowPanel', 'PanelContainer', dict(panel=SB('panel_row', 'panel', a=0.85, radius=8, margins=(12, 6, 12, 6))))
variation('RowPanelLocal', 'PanelContainer', dict(panel=SB('panel_row_local', '3A3070', border=2, border_col='gold', radius=8, margins=(12, 6, 12, 6))))

# Labels
I('Label/colors/font_color', col(P['white']))
I('Label/colors/font_outline_color', col(P['navy']))
I('Label/colors/font_shadow_color', col('000000', 0.4))
def label_var(name, font, size, color, outline=0, shadow=0, outline_col='navy'):
    variation(name, 'Label', colors=dict(font_color=col(P[color]), font_outline_color=col(P[outline_col])), font=font, size=size,
              consts=dict(outline_size=outline, shadow_offset_x=shadow, shadow_offset_y=shadow))
label_var('TitleLabel', f_pix, 48, 'gold', outline=10, shadow=4)
label_var('HeaderLabel', f_pix, 32, 'cyan', outline=6, shadow=2)
label_var('SubHeaderLabel', f_pix, 16, 'muted', outline=0)
label_var('HUDValue', f_pix, 32, 'white', outline=6, shadow=2)
label_var('HUDCaption', f_pix, 16, 'cyan', outline=4)
label_var('BadgeLabel', f_pix, 16, 'gold', outline=4)
label_var('CountdownLabel', f_pix, 128, 'gold', outline=16, shadow=6, outline_col='magenta')
label_var('NameLabel', f_bold, 18, 'white')
label_var('MutedLabel', f_body, 14, 'muted')
label_var('ErrorLabel', f_bold, 16, 'red')
label_var('SuccessLabel', f_bold, 16, 'green')
label_var('DisplayLabel', f_disp, 28, 'white', outline=4)

# LineEdit
le_n = SB('lineedit_normal', 'navy', border=2, border_col='panel', radius=8, margins=(12, 8, 12, 8))
le_f = SB('lineedit_focus', draw_center=False, border=2, border_col='cyan', radius=8, margins=(12, 8, 12, 8))
le_r = SB('lineedit_readonly', 'indigo', border=2, border_col='panel', radius=8, margins=(12, 8, 12, 8))
I('LineEdit/styles/normal', le_n); I('LineEdit/styles/focus', le_f); I('LineEdit/styles/read_only', le_r)
I('LineEdit/colors/font_color', col(P['white'])); I('LineEdit/colors/font_placeholder_color', col(P['muted'], 0.7))
I('LineEdit/colors/caret_color', col(P['cyan'])); I('LineEdit/colors/selection_color', col(P['blue'], 0.5))
I('LineEdit/font_sizes/font_size', 18)
I('SpinBox/base_type', '&"Range"') if False else None

# Slider
I('HSlider/styles/slider', SB('slider_track', 'navy', border=2, border_col='panel', radius=6, margins=(0, 4, 0, 4)))
I('HSlider/styles/grabber_area', SB('slider_fill', 'blue', radius=6, margins=(0, 4, 0, 4)))
I('HSlider/styles/grabber_area_highlight', SB('slider_fill_hl', 'cyan', radius=6, margins=(0, 4, 0, 4)))
I('HSlider/icons/grabber', t_ring); I('HSlider/icons/grabber_highlight', t_ring)

# ProgressBar
I('ProgressBar/styles/background', SB('progress_bg', 'navy', a=0.85, border=2, border_col=('white', 0.2), radius=6, margins=(0, 0, 0, 0)))
I('ProgressBar/styles/fill', SB('progress_fill', 'cyan', radius=6, margins=(0, 0, 0, 0)))
I('ProgressBar/fonts/font', f_pix); I('ProgressBar/font_sizes/font_size', 16)
variation('SpeedBar', 'ProgressBar', dict(fill=SB('speed_fill', 'orange', radius=4, margins=(0, 0, 0, 0), skew=0.25),
                                          background=SB('speed_bg', 'navy', a=0.85, border=2, border_col=('white', 0.2), radius=4, margins=(0, 0, 0, 0), skew=0.25)))
variation('BoostBar', 'ProgressBar', dict(fill=SB('boost_fill', 'gold', radius=4, margins=(0, 0, 0, 0), skew=0.25,
                                                    shadow=('gold', 0.5), shadow_size=8),
                                          background=SB('boost_bg', 'navy', a=0.85, border=2, border_col=('white', 0.2), radius=4, margins=(0, 0, 0, 0), skew=0.25)))

# Scrollbars
I('VScrollBar/styles/scroll', SB('scroll_track', 'navy', a=0.5, radius=4, margins=(4, 4, 4, 4)))
I('VScrollBar/styles/grabber', SB('scroll_grab', 'panel', radius=4, margins=(4, 4, 4, 4)))
I('VScrollBar/styles/grabber_highlight', SB('scroll_grab_hl', 'blue', radius=4, margins=(4, 4, 4, 4)))
I('VScrollBar/styles/grabber_pressed', SB('scroll_grab_pr', 'cyan', radius=4, margins=(4, 4, 4, 4)))

# PopupMenu / OptionButton list
I('PopupMenu/styles/panel', SB('popup_panel', 'indigo', border=2, border_col='blue', radius=8, margins=(6, 6, 6, 6)))
I('PopupMenu/styles/hover', SB('popup_hover', 'blue', radius=6, margins=(8, 4, 8, 4)))
I('PopupMenu/fonts/font', f_pix); I('PopupMenu/font_sizes/font_size', 16)
I('PopupMenu/colors/font_color', col(P['white'])); I('PopupMenu/colors/font_hover_color', col(P['navy']))

# CheckButton / CheckBox text
for t in ('CheckButton', 'CheckBox'):
    I(f'{t}/fonts/font', f_body); I(f'{t}/font_sizes/font_size', 18)
    I(f'{t}/colors/font_color', col(P['white'])); I(f'{t}/colors/font_hover_color', col(P['cyan']))
    I(f'{t}/colors/font_pressed_color', col(P['white'])); I(f'{t}/colors/font_hover_pressed_color', col(P['cyan']))
    I(f'{t}/styles/normal', EMPTY(f'{t}_empty'))
    I(f'{t}/styles/hover', EMPTY(f'{t}_empty_h'))
    I(f'{t}/styles/pressed', EMPTY(f'{t}_empty_p'))
    I(f'{t}/styles/hover_pressed', EMPTY(f'{t}_empty_hp'))
    I(f'{t}/styles/focus', SB(f'{t}_focus', draw_center=False, border=2, border_col='gold', radius=6, margins=(0, 0, 0, 0), expand=2))

# Tooltip
I('TooltipPanel/styles/panel', SB('tooltip_panel', 'navy', border=2, border_col='cyan', radius=6, margins=(10, 6, 10, 6)))
I('TooltipLabel/colors/font_color', col(P['white'])); I('TooltipLabel/font_sizes/font_size', 14)

# Containers default separation
I('BoxContainer/constants/separation', 12); I('VBoxContainer/constants/separation', 12); I('HBoxContainer/constants/separation', 12)
I('GridContainer/constants/h_separation', 12); I('GridContainer/constants/v_separation', 10)
I('HFlowContainer/constants/h_separation', 16); I('HFlowContainer/constants/v_separation', 16)
I('MarginContainer/constants/margin_left', 0)

items = [x for x in items if x]
out = [f'[gd_resource type="Theme" format=3]', ''] + ext + [''] + ['\n\n'.join(subs), '', '[resource]', 'resource_name = "VelocityRushTheme"'] + items + ['']
os.makedirs(os.path.join(ROOT, 'assets/art/theme'), exist_ok=True)
open(os.path.join(ROOT, 'assets/art/theme/velocity_rush_theme.tres'), 'w').write('\n'.join(out))
print('theme ok', len(subs), 'styleboxes', len(items), 'items')
