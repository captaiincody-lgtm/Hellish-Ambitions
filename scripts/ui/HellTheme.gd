extends RefCounted
class_name HellTheme
## Shared dark-fantasy UI styling helpers, icon badges, stat chips, and grade stamps.

const COL_BG_DARK := Color(0.06, 0.04, 0.06, 0.95)
const COL_PANEL := Color(0.11, 0.07, 0.10, 0.94)
const COL_PANEL_ALT := Color(0.15, 0.09, 0.12, 0.96)
const COL_CRIMSON := Color(0.76, 0.14, 0.22, 1.0)
const COL_CRIMSON_BRIGHT := Color(0.95, 0.24, 0.30, 1.0)
const COL_EMBER := Color(0.98, 0.56, 0.18, 1.0)
const COL_GOLD := Color(0.98, 0.80, 0.32, 1.0)
const COL_IRON := Color(0.42, 0.36, 0.40, 1.0)
const COL_TEXT := Color(0.94, 0.90, 0.88, 1.0)
const COL_TEXT_DIM := Color(0.70, 0.63, 0.65, 1.0)
const COL_HP_GREEN := Color(0.24, 0.78, 0.40, 1.0)
const COL_TOXIC := Color(0.38, 0.85, 0.52, 1.0)
const COL_ARCANE := Color(0.76, 0.48, 0.98, 1.0)
const COL_XP_CYAN := Color(0.32, 0.80, 0.96, 1.0)

const ICON_HC := "res://assets/art/icons/hc_coin.svg"
const ICON_XP := "res://assets/art/icons/xp_crystal.svg"
const ICON_STR := "res://assets/art/icons/stat_str.svg"
const ICON_AGI := "res://assets/art/icons/stat_agi.svg"
const ICON_INT := "res://assets/art/icons/stat_int.svg"
const ICON_VIT := "res://assets/art/icons/stat_vit.svg"
const ICON_BOSS := "res://assets/art/icons/boss_skull.svg"
const ICON_DEF := "res://assets/art/icons/shield_def.svg"


static func make_panel(
	bg: Color = COL_PANEL,
	border: Color = COL_CRIMSON,
	border_w: int = 2,
	radius: int = 8,
	pad_x: int = 12,
	pad_y: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func style_button(
	btn: Button,
	accent: Color = COL_CRIMSON,
	bg_base: Color = Color(0.18, 0.08, 0.11, 1.0)
) -> void:
	var normal := make_panel(bg_base, accent, 2, 6, 12, 7)
	var hover := make_panel(bg_base.lightened(0.12), accent.lightened(0.18), 2, 6, 12, 7)
	var pressed := make_panel(bg_base.darkened(0.22), COL_EMBER, 2, 6, 12, 7)
	var disabled := make_panel(Color(0.10, 0.09, 0.11, 0.75), Color(0.28, 0.25, 0.28, 0.6), 1, 6, 12, 7)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.46, 0.48, 0.85))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_progress_bar(bar: ProgressBar, fill_col: Color, bg_col: Color = Color(0.08, 0.05, 0.07, 0.95)) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.border_color = Color(0.32, 0.22, 0.26, 1.0)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(5)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(4)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_color_override("font_color", Color.WHITE)


static func make_label(text: String, size: int = 16, col: Color = COL_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	return lbl


static func make_icon_rect(icon_path: String, px_size: int = 22) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(px_size, px_size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(icon_path):
		tr.texture = load(icon_path)
	return tr


static func make_icon_pill(icon_path: String, text: String, accent: Color = COL_GOLD, font_size: int = 15) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", make_panel(Color(0.08, 0.05, 0.08, 0.92), accent.darkened(0.25), 2, 14, 10, 4))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(hb)
	hb.add_child(make_icon_rect(icon_path, font_size + 5))
	var lbl := make_label(text, font_size, accent)
	lbl.name = "ValueLabel"
	hb.add_child(lbl)
	return pc


static func make_stat_chip(title: String, value: String, accent: Color = COL_TEXT) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", make_panel(Color(0.12, 0.07, 0.10, 0.90), Color(0.30, 0.20, 0.26), 1, 6, 8, 4))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	pc.add_child(vb)
	vb.add_child(make_label(title, 11, COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(make_label(value, 15, accent, HORIZONTAL_ALIGNMENT_CENTER))
	return pc


static func make_material_chip(icon_path: String, title: String, value: String, accent: Color = COL_TOXIC) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", make_panel(Color(0.11, 0.06, 0.10, 0.92), accent.darkened(0.32), 1, 7, 8, 5))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	pc.add_child(hb)
	hb.add_child(make_icon_rect(icon_path, 24))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 0)
	hb.add_child(vb)
	vb.add_child(make_label(title, 11, COL_TEXT_DIM))
	vb.add_child(make_label(value, 14, accent))
	return pc


const GRADE_COLORS := {
	"SSS": Color(1.0, 0.24, 0.36),
	"SS":  Color(1.0, 0.78, 0.20),
	"S":   Color(1.0, 0.62, 0.16),
	"A":   Color(0.95, 0.44, 0.22),
	"B":   Color(0.55, 0.82, 0.98),
	"C":   Color(0.68, 0.85, 0.62),
	"D":   Color(0.76, 0.70, 0.72),
	"F":   Color(0.56, 0.48, 0.52)
}


static func make_grade_badge(grade: String, font_size: int = 18) -> PanelContainer:
	var col: Color = GRADE_COLORS.get(grade, COL_IRON)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(54, 34)
	pc.add_theme_stylebox_override("panel", make_panel(Color(0.08, 0.03, 0.06, 0.96), col, 2, 6, 8, 3))
	pc.add_child(make_label(grade if grade != "" else "—", font_size, col, HORIZONTAL_ALIGNMENT_CENTER))
	return pc
