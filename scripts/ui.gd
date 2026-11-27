class_name UI
## Shared look for menus: dark panels, gold accents, readable outlined text.

const GOLD := Color(0.95, 0.78, 0.38)
const INK := Color(0.05, 0.04, 0.07)

static var _theme: Theme

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 12
	var normal := _box(Color(0.1, 0.08, 0.13, 0.95), Color(0.45, 0.38, 0.28))
	var hover := _box(Color(0.18, 0.14, 0.2, 0.98), GOLD)
	var pressed := _box(Color(0.28, 0.2, 0.12, 1.0), GOLD)
	var disabled := _box(Color(0.08, 0.07, 0.09, 0.8), Color(0.25, 0.25, 0.28))
	for s in [["normal", normal], ["hover", hover], ["pressed", pressed], ["focus", hover], ["disabled", disabled]]:
		t.set_stylebox(s[0], "Button", s[1])
	t.set_color("font_color", "Button", Color(0.92, 0.9, 0.85))
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.5))
	t.set_constant("outline_size", "Label", 4)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Button", 3)
	t.set_color("font_outline_color", "Button", INK)
	var panel := _box(Color(0.06, 0.05, 0.09, 0.94), Color(0.4, 0.33, 0.24))
	panel.set_content_margin_all(12)
	t.set_stylebox("panel", "PanelContainer", panel)
	var grab := StyleBoxFlat.new()
	grab.bg_color = GOLD
	grab.set_corner_radius_all(3)
	t.set_stylebox("slider", "HSlider", _box(Color(0.15, 0.13, 0.18), Color(0.3, 0.28, 0.32)))
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	_theme = t
	return t

static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(1)
	b.set_corner_radius_all(4)
	b.set_content_margin_all(5)
	b.content_margin_left = 10
	b.content_margin_right = 10
	return b

static func label(text: String, size: int = 12, color: Color = Color(0.92, 0.9, 0.85)) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = 4 if size < 20 else 6
	ls.outline_color = INK
	l.label_settings = ls
	return l

static func button(text: String, cb: Callable, min_w: float = 160.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 24)
	b.pressed.connect(func(): Game.play("ui", 0.05, -4); cb.call())
	b.focus_entered.connect(func(): Game.play("ui", 0.05, -14))
	return b

static func circle_texture(radius: int, fill: Color, border: Color) -> ImageTexture:
	var img := Image.create(radius * 2, radius * 2, false, Image.FORMAT_RGBA8)
	for y in radius * 2:
		for x in radius * 2:
			var d := Vector2(x - radius + 0.5, y - radius + 0.5).length()
			if d <= radius - 2:
				img.set_pixel(x, y, fill)
			elif d <= radius:
				img.set_pixel(x, y, border)
	return ImageTexture.create_from_image(img)
