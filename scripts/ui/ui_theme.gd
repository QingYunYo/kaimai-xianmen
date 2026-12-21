extends RefCounted
## 全局视觉令牌：墨青灵脉 × 仙门卷册。菜单、HUD 与对话框共用同一主题，
## 避免各界面各自散落颜色/字号/边框。新增界面只引用这里的令牌即可保持一致。

const COL_BG := Color(0.035, 0.066, 0.075, 1.0)
const COL_PANEL := Color(0.047, 0.102, 0.118, 1.0)
const COL_PANEL_HIGH := Color(0.075, 0.157, 0.176, 1.0)
const COL_BORDER := Color(0.56, 0.47, 0.30, 1.0)
const COL_GOLD := Color(0.96, 0.82, 0.50, 1.0)
const COL_ACCENT := Color(0.44, 0.86, 0.80, 1.0)
const COL_TEXT := Color(0.92, 0.95, 0.92, 1.0)
const COL_TEXT_DIM := Color(0.62, 0.73, 0.73, 1.0)
const COL_DANGER := Color(0.90, 0.44, 0.38, 1.0)
const FONT_NAMES: Array[String] = [
	"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Micro Hei", "sans-serif",
]


static func make_flat(bg: Color, border: Color, width: int = 1, radius: int = 3, margin_h: float = 6.0, margin_v: float = 3.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	return sb


## 不透明面板样式：HUD 面板用它盖住下方地图，杜绝“看得见却点不到/选不了”的错觉。
static func make_panel_style(alpha: float = 1.0, border_color: Color = COL_BORDER, margin_h: float = 10.0, margin_v: float = 9.0) -> StyleBoxFlat:
	var bg := COL_PANEL
	bg.a = alpha
	return make_flat(bg, border_color, 1, 4, margin_h, margin_v)


static func make_backdrop_style() -> StyleBoxFlat:
	# 留白以 125% 界面缩放为上限校核：640×360 基准视口在 125% 下仅剩 512×288 逻辑像素。
	var sb := make_flat(COL_BG, COL_BORDER, 1, 6, 18.0, 14.0)
	sb.bg_color = Color(0.035, 0.066, 0.075, 0.985)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	return sb


static func make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONT_NAMES)
	theme.default_font = font
	theme.default_font_size = 12

	theme.set_stylebox("normal", "Button", make_flat(COL_PANEL_HIGH, COL_BORDER, 1, 3))
	theme.set_stylebox("hover", "Button", make_flat(Color(0.10, 0.215, 0.235, 1.0), COL_GOLD, 1, 3))
	theme.set_stylebox("pressed", "Button", make_flat(Color(0.085, 0.19, 0.20, 1.0), COL_GOLD, 2, 3))
	theme.set_stylebox("disabled", "Button", make_flat(Color(0.055, 0.085, 0.09, 1.0), Color(0.30, 0.35, 0.34, 1.0), 1, 3))
	theme.set_stylebox("focus", "Button", make_flat(Color(0, 0, 0, 0), COL_ACCENT, 2, 3))
	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", COL_GOLD)
	theme.set_color("font_pressed_color", "Button", COL_GOLD)
	theme.set_color("font_focus_color", "Button", COL_TEXT)
	theme.set_color("font_disabled_color", "Button", Color(0.48, 0.56, 0.55, 1.0))
	theme.set_font_size("font_size", "Button", 12)

	theme.set_stylebox("panel", "PanelContainer", make_panel_style())
	theme.set_stylebox("panel", "Panel", make_panel_style())
	theme.set_stylebox("panel", "ScrollContainer", make_panel_style(1.0, COL_BORDER, 9.0, 9.0))
	theme.set_stylebox("panel", "TooltipPanel", make_flat(COL_BG, COL_GOLD, 1, 3, 8.0, 5.0))
	theme.set_color("font_color", "TooltipLabel", COL_TEXT)
	theme.set_color("font_color", "Label", COL_TEXT)
	theme.set_color("font_color", "CheckBox", COL_TEXT)
	theme.set_color("font_color", "CheckButton", COL_TEXT)
	theme.set_font_size("font_size", "Label", 12)

	theme.set_stylebox("background", "ProgressBar", make_flat(COL_BG, COL_BORDER, 1, 2, 0.0, 0.0))
	theme.set_stylebox("fill", "ProgressBar", make_flat(COL_ACCENT, COL_ACCENT, 0, 2, 0.0, 0.0))
	theme.set_color("font_color", "ProgressBar", COL_TEXT)

	theme.set_stylebox("panel", "PopupMenu", make_flat(COL_PANEL, COL_BORDER, 1, 4, 6.0, 6.0))
	theme.set_color("font_color", "PopupMenu", COL_TEXT)
	theme.set_stylebox("panel", "AcceptDialog", make_panel_style())
	theme.set_color("font_color", "AcceptDialog", COL_TEXT)
	theme.set_color("title_color", "Window", COL_GOLD)
	theme.set_stylebox("panel", "Window", make_flat(COL_PANEL, COL_BORDER, 1, 4, 8.0, 8.0))
	return theme


## 菜单大按钮的统一尺寸（主菜单、暂停菜单、设置返回共用）。
static func make_menu_button(text: String, min_width: float = 236.0, min_height: float = 34.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(min_width, min_height)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	return button


static func make_title_label(text: String, size: int = 30) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", COL_GOLD)
	return label


static func make_hint_label(text: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", COL_TEXT_DIM)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
