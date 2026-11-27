extends CanvasLayer
## In-game HUD: HP & stamina, weapon, spells (with live key/button prompts), coins,
## mission tracker + compass arrow, boss bar, messages, death screen.

const W := 640
const H := 360

var hp_fill: ColorRect
var hp_lag: ColorRect
var hp_label: Label
var st_fill: ColorRect
var slots: HBoxContainer
var weapon_box: Control
var coin_label: Label
var obj_label: Label
var arrow: Polygon2D
var boss_box: Control
var boss_name: Label
var boss_fill: ColorRect
var boss_lag: ColorRect
var msg: Label
var msg_tw: Tween
var death: Control
var player: Node
var last_pad := false

func _ready() -> void:
	layer = 20
	var frame := _rect(self, Vector2(10, 10), Vector2(150, 12), Color(0.04, 0.03, 0.06, 0.9))
	hp_lag = _rect(frame, Vector2(1, 1), Vector2(148, 10), Color(0.95, 0.85, 0.85))
	hp_fill = _rect(frame, Vector2(1, 1), Vector2(148, 10), Color(0.8, 0.12, 0.15))
	hp_label = UI.label("", 9)
	hp_label.position = Vector2(14, 9)
	add_child(hp_label)
	var sframe := _rect(self, Vector2(10, 25), Vector2(120, 7), Color(0.04, 0.03, 0.06, 0.9))
	st_fill = _rect(sframe, Vector2(1, 1), Vector2(118, 5), Color(0.55, 0.85, 0.3))

	weapon_box = Control.new()
	weapon_box.position = Vector2(10, 38)
	add_child(weapon_box)

	var cbox := HBoxContainer.new()
	cbox.position = Vector2(W - 64, 8)
	var ci := TextureRect.new()
	ci.texture = Game.icon("coin")
	cbox.add_child(ci)
	coin_label = UI.label("0", 12)
	cbox.add_child(coin_label)
	add_child(cbox)

	obj_label = UI.label("", 11, Color(1, 0.92, 0.7))
	obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_label.position = Vector2(0, 8)
	obj_label.size = Vector2(W, 16)
	add_child(obj_label)
	arrow = Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(10, 0), Vector2(-6, -7), Vector2(-3, 0), Vector2(-6, 7)])
	arrow.color = Color(1, 0.85, 0.4, 0.9)
	add_child(arrow)

	slots = HBoxContainer.new()
	slots.add_theme_constant_override("separation", 6)
	add_child(slots)

	boss_box = Control.new()
	boss_box.visible = false
	add_child(boss_box)
	boss_name = UI.label("", 10, Color(1, 0.75, 0.75))
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name.position = Vector2(0, H - 74)
	boss_name.size = Vector2(W, 14)
	boss_box.add_child(boss_name)
	var bframe := _rect(boss_box, Vector2(W / 2.0 - 160, H - 60), Vector2(320, 8), Color(0.05, 0.02, 0.05, 0.9))
	boss_lag = _rect(bframe, Vector2(1, 1), Vector2(318, 6), Color(1, 0.9, 0.9))
	boss_fill = _rect(bframe, Vector2(1, 1), Vector2(318, 6), Color(0.65, 0.06, 0.15))

	msg = UI.label("", 12)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.position = Vector2(0, 262)
	msg.size = Vector2(W, 20)
	add_child(msg)

	Game.inventory_changed.connect(_refresh_items)
	Game.weapon_changed.connect(_refresh_items)
	Game.message.connect(show_message)
	_refresh_items()

func bind_player(p: Node) -> void:
	player = p
	p.stats_changed.connect(_refresh_stats)
	_refresh_stats()

func _process(delta: float) -> void:
	hp_lag.size.x = move_toward(hp_lag.size.x, hp_fill.size.x, 60.0 * delta)
	boss_lag.size.x = move_toward(boss_lag.size.x, boss_fill.size.x, 80.0 * delta)
	if last_pad != Game.using_pad:
		last_pad = Game.using_pad
		_refresh_items()
	_compass()

func _compass() -> void:
	arrow.visible = false
	if player == null or player.dead:
		return
	var best = null
	var bd := INF
	for o in get_tree().get_nodes_in_group("objective"):
		if is_instance_valid(o) and not o.get("dead"):
			var d: float = o.global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = o
	if best == null or bd < 150.0:
		return
	var dir: Vector2 = (best.global_position - player.global_position).normalized()
	var c := Vector2(W / 2.0, H / 2.0)
	arrow.position = c + Vector2(dir.x * (W / 2.0 - 30), dir.y * (H / 2.0 - 40))
	arrow.rotation = dir.angle()
	arrow.visible = true
	arrow.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006)

func _refresh_stats() -> void:
	if player == null:
		return
	hp_fill.size.x = 148.0 * player.hp / player.max_hp
	hp_label.text = "%d / %d" % [ceil(player.hp), player.max_hp]
	st_fill.size.x = 118.0 * player.stamina / player.max_stamina
	st_fill.color = Color(0.55, 0.85, 0.3) if player.stamina > 25.0 else Color(0.95, 0.6, 0.2)

func _refresh_items() -> void:
	coin_label.text = " %d" % Game.count("coin")
	for c in weapon_box.get_children():
		c.queue_free()
	var wp := _panel(Vector2(0, 0), Vector2(34, 34), UI.GOLD)
	var wi := TextureRect.new()
	wi.texture = Game.icon(Game.weapon)
	wi.position = Vector2(3, 3)
	wp.add_child(wi)
	weapon_box.add_child(wp)
	var wl := UI.label(Game.WEAPONS[Game.weapon]["name"], 9)
	wl.position = Vector2(40, 4)
	weapon_box.add_child(wl)
	if Game.weapons_owned.size() > 1:
		var sw := UI.label("[%s] switch" % Game.prompt("switch_weapon"), 8, Color(0.7, 0.7, 0.75))
		sw.position = Vector2(40, 18)
		weapon_box.add_child(sw)
	for c in slots.get_children():
		c.queue_free()
	for i in 4:
		slots.add_child(_slot(Game.SPELL_ORDER[i], "spell_%d" % (i + 1)))
	var width := 4 * 34 + 3 * 6
	slots.position = Vector2((W - width) / 2.0, H - 42)
	if Game.touch_mode:
		slots.position = Vector2(12, H - 42)

func _slot(id: String, action: String) -> Control:
	var n := Game.count(id)
	var p := _panel(Vector2.ZERO, Vector2(34, 34), Spells.color(id) if n > 0 else Color(0.35, 0.35, 0.4))
	var icon := TextureRect.new()
	icon.texture = Game.icon(id)
	icon.position = Vector2(5, 4)
	icon.modulate.a = 1.0 if n > 0 else 0.3
	p.add_child(icon)
	var k := UI.label(Game.prompt(action), 8)
	k.position = Vector2(2, -2)
	p.add_child(k)
	var c := UI.label(str(n), 9)
	c.position = Vector2(24, 21)
	p.add_child(c)
	return p

func set_objective(text: String, done: int, total: int) -> void:
	obj_label.text = text if total == 0 else "%s  %d / %d" % [text, done, total]

func show_boss(boss: Node, title: String) -> void:
	boss_box.visible = true
	boss_name.text = title
	boss.hp_changed.connect(func(h, m): boss_fill.size.x = 318.0 * h / m)

func show_message(text: String) -> void:
	msg.text = text
	msg.modulate.a = 1.0
	if msg_tw:
		msg_tw.kill()
	msg_tw = create_tween()
	msg_tw.tween_interval(2.6)
	msg_tw.tween_property(msg, "modulate:a", 0.0, 0.6)

func show_death() -> void:
	death = ColorRect.new()
	death.color = Color(0.12, 0.0, 0.02, 0.8)
	death.size = Vector2(W, H)
	death.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(death)
	var v := VBoxContainer.new()
	v.theme = UI.theme()
	v.position = Vector2(240, 120)
	v.add_theme_constant_override("separation", 8)
	death.add_child(v)
	v.add_child(UI.label("YOU DIED", 24, Color(0.9, 0.2, 0.2)))
	var retry := UI.button("Try again", func(): Game.goto("res://scenes/level.tscn"))
	v.add_child(retry)
	v.add_child(UI.button("Main menu", func(): Game.goto("res://scenes/menu.tscn")))
	retry.grab_focus()

func _panel(pos: Vector2, size: Vector2, border: Color) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.custom_minimum_size = size
	p.size = size
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.05, 0.09, 0.85)
	st.border_color = border
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", st)
	return p

func _rect(parent: Node, pos: Vector2, size: Vector2, c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.position = pos
	r.size = size
	parent.add_child(r)
	return r
