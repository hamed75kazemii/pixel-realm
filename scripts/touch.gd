extends CanvasLayer
## On-screen controls for iPhone / touch devices: virtual stick (left half of the screen)
## and action buttons on the right. Attacks auto-aim at the nearest enemy.

var stick_center := Vector2.ZERO
var stick_touch := -1
var stick_vec := Vector2.ZERO
var base: Sprite2D
var knob: Sprite2D
const R := 34.0

func _ready() -> void:
	layer = 30
	base = Sprite2D.new()
	base.texture = UI.circle_texture(36, Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.35))
	base.visible = false
	add_child(base)
	knob = Sprite2D.new()
	knob.texture = UI.circle_texture(15, Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.6))
	knob.visible = false
	add_child(knob)
	_btn("attack_light", "ATK", Vector2(574, 286), 26, Color(0.9, 0.35, 0.3))
	_btn("attack_heavy", "HVY", Vector2(522, 316), 19, Color(0.95, 0.65, 0.25))
	_btn("dodge", "ROLL", Vector2(610, 232), 19, Color(0.35, 0.7, 1.0))
	_btn("guard", "GRD", Vector2(522, 260), 17, Color(0.6, 0.6, 0.7))
	_btn("switch_weapon", "WPN", Vector2(560, 214), 14, Color(0.8, 0.8, 0.9))
	_btn("interact", "USE", Vector2(612, 178), 13, Color(0.6, 0.9, 0.6))
	var spells := [["spell_1", Color(1, 0.5, 0.2)], ["spell_2", Color(0.5, 0.8, 1)], ["spell_3", Color(1, 0.95, 0.4)], ["spell_4", Color(0.45, 1, 0.5)]]
	for i in 4:
		_btn(spells[i][0], str(i + 1), Vector2(392 + i * 30, 336), 12, spells[i][1])
	_btn("pause", "II", Vector2(616, 52), 12, Color(0.9, 0.9, 0.9))

func _btn(action: String, text: String, pos: Vector2, r: int, c: Color) -> void:
	var b := TouchScreenButton.new()
	b.texture_normal = UI.circle_texture(r, Color(c.r, c.g, c.b, 0.22), Color(c.r, c.g, c.b, 0.75))
	b.texture_pressed = UI.circle_texture(r, Color(c.r, c.g, c.b, 0.5), Color(1, 1, 1, 0.9))
	b.position = pos - Vector2(r, r)
	b.action = action
	b.passby_press = action == "attack_light"
	add_child(b)
	var l := UI.label(text, 9 if r > 14 else 8)
	l.size = Vector2(r * 2, r * 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and stick_touch == -1 and event.position.x < 280:
			stick_touch = event.index
			stick_center = event.position
			base.position = stick_center
			knob.position = stick_center
			base.visible = true
			knob.visible = true
		elif not event.pressed and event.index == stick_touch:
			stick_touch = -1
			base.visible = false
			knob.visible = false
			_apply(Vector2.ZERO)
	elif event is InputEventScreenDrag and event.index == stick_touch:
		var v: Vector2 = event.position - stick_center
		if v.length() > R:
			v = v.normalized() * R
		knob.position = stick_center + v
		_apply(v / R)

func _apply(v: Vector2) -> void:
	stick_vec = v
	for pair in [["move_right", v.x], ["move_left", -v.x], ["move_down", v.y], ["move_up", -v.y]]:
		if pair[1] > 0.15:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
