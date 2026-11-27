extends Node2D
## Main menu: Continue / New game / Chapters / Armory (skins & weapons) / Settings / Quit.

const SettingsPanel := preload("res://scripts/settings_panel.gd")

var ui: CanvasLayer
var main_box: VBoxContainer
var panel: Control
var preview: AnimatedSprite2D
var preview_w_bg: AnimatedSprite2D
var preview_w_fg: AnimatedSprite2D
var title_nodes: Array = []

func _ready() -> void:
	Game.play_music("res://assets/music/theme_lost_village.ogg", -8.0)
	var bg := ColorRect.new()
	bg.size = Vector2(640, 360)
	bg.color = Color(0.04, 0.03, 0.07)
	add_child(bg)
	var moon := Sprite2D.new()
	moon.texture = Game.glow_tex
	moon.position = Vector2(500, 80)
	moon.scale = Vector2(3.5, 3.5)
	moon.modulate = Color(0.9, 0.25, 0.3, 0.55)
	add_child(moon)
	var trees := Node2D.new()
	add_child(trees)
	for i in 14:
		var s := Sprite2D.new()
		s.texture = load("res://assets/world/%s.png" % ["pine1", "pine2", "dead", "oak3"].pick_random())
		s.position = Vector2(i * 50 - 10 + randf_range(-10, 10), 330 + randf_range(-10, 20))
		s.modulate = Color(0.08, 0.06, 0.12)
		s.scale = Vector2.ONE * randf_range(0.9, 1.3)
		trees.add_child(s)
	var flies := CPUParticles2D.new()
	flies.amount = 50
	flies.lifetime = 6.0
	flies.preprocess = 6.0
	flies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	flies.emission_rect_extents = Vector2(320, 180)
	flies.position = Vector2(320, 180)
	flies.gravity = Vector2(0, -6)
	flies.spread = 180.0
	flies.initial_velocity_min = 3.0
	flies.initial_velocity_max = 12.0
	flies.color = Color(1.0, 0.5, 0.35, 0.8)
	add_child(flies)

	# hero preview
	preview_w_bg = AnimatedSprite2D.new()
	preview = AnimatedSprite2D.new()
	preview_w_fg = AnimatedSprite2D.new()
	for s in [preview_w_bg, preview, preview_w_fg]:
		s.position = Vector2(470, 250)
		s.scale = Vector2(2, 2)
		s.offset = Vector2(0, -28)
		add_child(s)
	_update_preview()

	ui = CanvasLayer.new()
	add_child(ui)
	var title := UI.label("PIXEL REALM", 34, UI.GOLD)
	title.position = Vector2(40, 34)
	ui.add_child(title)
	var sub := UI.label("Curse of the Crimson Count", 12, Color(0.85, 0.5, 0.5))
	sub.position = Vector2(44, 78)
	ui.add_child(sub)
	title_nodes = [title, sub]
	main_box = VBoxContainer.new()
	main_box.theme = UI.theme()
	main_box.position = Vector2(44, 112)
	main_box.add_theme_constant_override("separation", 7)
	ui.add_child(main_box)
	_build_main()
	var credit := UI.label("Art: LPC contributors (OGA-BY / CC-BY-SA) · see Credits", 8, Color(0.55, 0.5, 0.6))
	credit.position = Vector2(44, 340)
	ui.add_child(credit)

func _build_main() -> void:
	for c in main_box.get_children():
		c.queue_free()
	if Game.has_save():
		var ch: Dictionary = Chapters.LIST[Game.chapter]
		main_box.add_child(UI.button("Continue — %s" % ch["place"], func(): Game.load_game(); Game.goto("res://scenes/level.tscn"), 220))
	main_box.add_child(UI.button("New game", _new_game, 220))
	main_box.add_child(UI.button("Chapters", _chapters, 220))
	main_box.add_child(UI.button("Armory (skins & weapons)", _armory, 220))
	main_box.add_child(UI.button("Settings & Controls", _settings, 220))
	if not Game.touch_mode:
		main_box.add_child(UI.button("Quit", func(): get_tree().quit(), 220))
	await get_tree().process_frame
	if main_box.get_child_count() > 0:
		main_box.get_child(0).grab_focus()

func _titles(on: bool) -> void:
	for t in title_nodes:
		t.visible = on

func _close_panel() -> void:
	_titles(true)
	if panel:
		panel.queue_free()
		panel = null
	main_box.visible = true
	_build_main()

func _new_game() -> void:
	if Game.has_save() and Game.unlocked > 1:
		_confirm("Start a new game? Chapter progress will reset\n(coins, skins and settings are kept).", func():
			var coins := Game.count("coin")
			Game.new_game()
			Game.counts["coin"] = coins
			Game.save_game()
			Game.goto("res://scenes/level.tscn"))
	else:
		Game.new_game()
		Game.goto("res://scenes/level.tscn")

func _confirm(text: String, yes: Callable) -> void:
	main_box.visible = false
	panel = PanelContainer.new()
	panel.theme = UI.theme()
	panel.position = Vector2(150, 120)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(UI.label(text, 11))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var y := UI.button("Yes", yes, 100)
	h.add_child(y)
	h.add_child(UI.button("Cancel", _close_panel, 100))
	v.add_child(h)
	ui.add_child(panel)
	y.grab_focus()

func _chapters() -> void:
	main_box.visible = false
	_titles(false)
	panel = PanelContainer.new()
	panel.theme = UI.theme()
	panel.position = Vector2(44, 40)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	v.add_child(UI.label("CHAPTERS", 16, UI.GOLD))
	var first: Button
	for i in Chapters.LIST.size():
		var ch: Dictionary = Chapters.LIST[i]
		var locked := i >= Game.unlocked
		var b := UI.button(("[locked]  " if locked else "") + ch["title"], func():
			Game.load_game()
			Game.chapter = i
			Game.goto("res://scenes/level.tscn"), 300)
		b.disabled = locked
		v.add_child(b)
		if first == null and not locked:
			first = b
	v.add_child(UI.button("Back", _close_panel, 300))
	ui.add_child(panel)
	if first:
		first.grab_focus()

func _armory() -> void:
	main_box.visible = false
	_titles(false)
	panel = PanelContainer.new()
	panel.theme = UI.theme()
	panel.position = Vector2(30, 14)
	ui.add_child(panel)
	_fill_armory()

func _fill_armory() -> void:
	for c in panel.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UI.label("ARMORY", 16, UI.GOLD))
	var coins := UI.label("     Coins: %d" % Game.count("coin"), 11, Color(1, 0.85, 0.4))
	head.add_child(coins)
	v.add_child(head)
	v.add_child(UI.label("Skins", 11, UI.GOLD))
	var first: Button
	for id in Game.SKINS:
		var s: Dictionary = Game.SKINS[id]
		var owned := Game.skins_owned.has(id)
		var label: String = s["name"]
		if Game.skin == id:
			label += "   - equipped"
		elif owned:
			label += "   (owned — equip)"
		else:
			label += "   buy: %d coins" % s["price"]
		var b := UI.button(label, func(): _skin_pressed(id), 280)
		b.disabled = not owned and Game.count("coin") < s["price"]
		b.focus_entered.connect(func(): _update_preview(id))
		v.add_child(b)
		if first == null:
			first = b
	v.add_child(UI.label("Starting weapon (more are earned through the story)", 11, UI.GOLD))
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 4)
	for w in Game.WEAPON_ORDER:
		var owned := Game.weapons_owned.has(w)
		var b := UI.button(("» " if Game.weapon == w else "") + (w.capitalize() if owned else "???"), func():
			Game.weapon = w
			Game.save_game()
			_update_preview()
			_fill_armory(), 54)
		b.disabled = not owned
		wrow.add_child(b)
	v.add_child(wrow)
	v.add_child(UI.button("Back", _close_panel, 280))
	if first:
		first.grab_focus()

func _skin_pressed(id: String) -> void:
	if not Game.skins_owned.has(id):
		if not Game.take("coin", Game.SKINS[id]["price"]):
			return
		Game.skins_owned.append(id)
		Game.play("chest")
	Game.skin = id
	Game.save_game()
	_update_preview()
	_fill_armory()

func _update_preview(skin_id: String = "") -> void:
	var sk := skin_id if skin_id != "" else Game.skin
	var anims := {"walk": {"fps": 10, "loop": true, "from": 1}}
	preview.sprite_frames = LpcAnim.build("res://assets/characters/" + sk, anims)
	preview_w_bg.sprite_frames = LpcAnim.build("res://assets/characters/weapons/" + Game.weapon, anims, "_bg")
	preview_w_fg.sprite_frames = LpcAnim.build("res://assets/characters/weapons/" + Game.weapon, anims, "_fg")
	for s in [preview_w_bg, preview, preview_w_fg]:
		if s.sprite_frames.has_animation("walk_2"):
			s.visible = true
			s.play("walk_2")
			s.frame = 0
		else:
			s.visible = false

func _settings() -> void:
	main_box.visible = false
	_titles(false)
	preview.visible = false
	var sp := SettingsPanel.new()
	sp.back.connect(func(): main_box.visible = true; _titles(true); _update_preview(); _build_main())
	ui.add_child(sp)
