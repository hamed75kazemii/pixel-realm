extends Node
## Autoload "Game": settings (volume, key/pad bindings), save data, inventory, weapons, skins,
## audio, hitstop/shake, scene changes, platform detection (touch / gamepad).

signal inventory_changed
signal message(text: String)
signal shake_requested(amount: float)
signal weapon_changed

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.cfg"

const SPELLS := {
	"potion_fire":  {"name": "Fireball",        "icon": "res://assets/items/potion_fire.png"},
	"potion_frost": {"name": "Frost Nova",      "icon": "res://assets/items/potion_frost.png"},
	"potion_storm": {"name": "Chain Lightning", "icon": "res://assets/items/potion_storm.png"},
	"potion_heal":  {"name": "Healing Light",   "icon": "res://assets/items/potion_heal.png"},
}
const SPELL_ORDER := ["potion_fire", "potion_frost", "potion_storm", "potion_heal"]

const WEAPONS := {
	"sword":  {"name": "Knight's Sword", "desc": "Balanced 3-hit combo. Heavy: wide charged slash."},
	"bow":    {"name": "Hunter's Bow",   "desc": "Aim anywhere. Tap = quick arrow, hold = piercing power shot."},
	"spear":  {"name": "Warden's Spear", "desc": "Long reach thrusts. Heavy: lunging charge."},
	"mace":   {"name": "Iron Mace",      "desc": "Slow, crushing blows that stagger anything."},
	"katana": {"name": "Sea-Wind Katana", "desc": "Lightning-fast slashes. Heavy: dash strike."},
}
const WEAPON_ORDER := ["sword", "bow", "spear", "mace", "katana"]

const SKINS := {
	"hero_knight":  {"name": "Knight",       "price": 0},
	"hero_ranger":  {"name": "Ranger",       "price": 120},
	"hero_crimson": {"name": "Crimson Guard", "price": 250},
	"hero_shadow":  {"name": "Shadow",       "price": 400},
	"hero_royal":   {"name": "Royal",        "price": 650},
}

## action -> [label, default keys/mouse, default gamepad]
## pad: "b<n>" = joypad button, "a<axis>+" / "a<axis>-" = joypad axis direction
const ACTIONS := {
	"move_up":      ["Move up",        ["k:W", "k:Up"],        ["a1-"]],
	"move_down":    ["Move down",      ["k:S", "k:Down"],      ["a1+"]],
	"move_left":    ["Move left",      ["k:A", "k:Left"],      ["a0-"]],
	"move_right":   ["Move right",     ["k:D", "k:Right"],     ["a0+"]],
	"aim_up":       ["Aim up",         [],                     ["a3-"]],
	"aim_down":     ["Aim down",       [],                     ["a3+"]],
	"aim_left":     ["Aim left",       [],                     ["a2-"]],
	"aim_right":    ["Aim right",      [],                     ["a2+"]],
	"attack_light": ["Light attack",   ["m:1", "k:J"],         ["b2"]],
	"attack_heavy": ["Heavy attack",   ["m:2", "k:K"],         ["b3"]],
	"dodge":        ["Dodge roll",     ["k:Space"],            ["b0"]],
	"guard":        ["Guard / Parry",  ["k:Shift", "k:L"],     ["b10"]],
	"switch_weapon": ["Switch weapon", ["k:Q"],                ["b9"]],
	"spell_1":      ["Spell: Fireball",  ["k:1"],              ["b11"]],
	"spell_2":      ["Spell: Frost Nova", ["k:2"],             ["b14"]],
	"spell_3":      ["Spell: Lightning", ["k:3"],              ["b12"]],
	"spell_4":      ["Spell: Heal",      ["k:4"],              ["b13"]],
	"interact":     ["Interact",       ["k:E"],                ["b1"]],
	"pause":        ["Pause",          ["k:Escape", "k:P"],    ["b6"]],
}
const REBINDABLE := ["move_up", "move_down", "move_left", "move_right", "attack_light", "attack_heavy", "dodge", "guard", "switch_weapon", "spell_1", "spell_2", "spell_3", "spell_4", "interact", "pause"]

var counts := {}
var weapons_owned: Array = ["sword"]
var weapon := "sword"
var skins_owned: Array = ["hero_knight"]
var skin := "hero_knight"
var chapter := 0            # chapter currently being played (0-based)
var unlocked := 1           # chapters unlocked
var bindings := {}          # action -> {"keys": [...], "pad": [...]}
var music_volume := 0.7
var sfx_volume := 0.8
var manifest := {}
var sfx := {}
var players: Array[AudioStreamPlayer] = []
var next_player := 0
var music_player: AudioStreamPlayer
var shadow_tex: Texture2D
var glow_tex: Texture2D
var hitstop_active := false
var using_pad := false
var touch_mode := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_mode = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("ios")
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/manifest.json"))
	_setup_buses()
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	for f in ["block", "break", "chest", "coin", "dodge", "dracula_cast", "explosion", "fire_cast", "frost",
			"heal", "hit", "hit_heavy", "hurt", "lightning", "parry", "potion", "step", "swing_heavy",
			"swing_light", "teleport", "zombie_die", "zombie_groan", "bow", "arrow_hit", "roar", "ui"]:
		if ResourceLoader.exists("res://assets/sfx/%s.wav" % f):
			sfx[f] = load("res://assets/sfx/%s.wav" % f)
	shadow_tex = _radial(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 32)
	glow_tex = _radial(Color(1, 1, 1, 1), Color(1, 1, 1, 0), 64)
	load_settings()
	load_game()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.keycode == KEY_F and event.ctrl_pressed and event.meta_pressed) or (event.keycode == KEY_ENTER and event.alt_pressed):
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and abs(event.axis_value) > 0.4):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		using_pad = false

# ================================================================ audio

func _setup_buses() -> void:
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(max(music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(max(sfx_volume, 0.0001)))

func play_music(path: String, volume_db: float = -8.0) -> void:
	var s = load(path)
	if s is AudioStreamOggVorbis:
		s.loop = true
	if music_player.stream == s and music_player.playing:
		return
	music_player.stream = s
	music_player.volume_db = volume_db
	music_player.play()

func play(name: String, pitch_rand: float = 0.08, volume_db: float = 0.0) -> void:
	if not sfx.has(name):
		return
	var p := players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = sfx[name]
	p.pitch_scale = 1.0 + randf_range(-pitch_rand, pitch_rand)
	p.volume_db = volume_db
	p.play()

# ================================================================ feel

func hitstop(duration: float, scale: float = 0.05) -> void:
	if hitstop_active:
		return
	hitstop_active = true
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	hitstop_active = false

func slowmo(duration: float, scale: float = 0.3) -> void:
	hitstop_active = true
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	hitstop_active = false

func shake(amount: float) -> void:
	shake_requested.emit(amount)

func _radial(inner: Color, outer: Color, size: int) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t

func goto(scene: String) -> void:
	Engine.time_scale = 1.0
	hitstop_active = false
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)

# ================================================================ inventory

func add_item(id: String, amount: int = 1) -> void:
	counts[id] = counts.get(id, 0) + amount
	if id == "coin":
		play("coin", 0.1, -6)
	else:
		play("potion", 0.1)
	inventory_changed.emit()

func count(id: String) -> int:
	return counts.get(id, 0)

func take(id: String, amount: int = 1) -> bool:
	if count(id) < amount:
		return false
	counts[id] -= amount
	inventory_changed.emit()
	return true

func icon(id: String) -> Texture2D:
	if id == "coin":
		return load("res://assets/items/coin.png")
	if WEAPONS.has(id):
		return load("res://assets/items/weapon_%s.png" % id)
	return load(SPELLS[id]["icon"])

func unlock_weapon(w: String) -> void:
	if not weapons_owned.has(w):
		weapons_owned.append(w)
		weapons_owned.sort_custom(func(a, b): return WEAPON_ORDER.find(a) < WEAPON_ORDER.find(b))

func cycle_weapon(step: int = 1) -> void:
	if weapons_owned.size() < 2:
		return
	var i := weapons_owned.find(weapon)
	weapon = weapons_owned[(i + step + weapons_owned.size()) % weapons_owned.size()]
	play("ui", 0.05, -4)
	weapon_changed.emit()

# ================================================================ save / load

func new_game() -> void:
	counts = {"potion_fire": 2, "potion_frost": 1, "potion_storm": 1, "potion_heal": 2, "coin": 0}
	weapons_owned = ["sword"]
	weapon = "sword"
	chapter = 0
	unlocked = 1
	save_game()

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> void:
	var data := {"counts": counts, "weapons": weapons_owned, "weapon": weapon, "skins": skins_owned,
		"skin": skin, "chapter": chapter, "unlocked": unlocked, "version": 3}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not has_save():
		counts = {"potion_fire": 2, "potion_frost": 1, "potion_storm": 1, "potion_heal": 2, "coin": 0}
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	counts = d.get("counts", {})
	for k in counts:
		counts[k] = int(counts[k])
	weapons_owned = d.get("weapons", ["sword"])
	weapon = d.get("weapon", "sword")
	skins_owned = d.get("skins", ["hero_knight"])
	skin = d.get("skin", "hero_knight")
	chapter = int(d.get("chapter", 0))
	unlocked = int(d.get("unlocked", 1))

# ================================================================ settings & bindings

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var ok := cfg.load(SETTINGS_PATH) == OK
	music_volume = cfg.get_value("audio", "music", 0.7) if ok else 0.7
	sfx_volume = cfg.get_value("audio", "sfx", 0.8) if ok else 0.8
	bindings = {}
	for a in ACTIONS:
		var def := {"keys": ACTIONS[a][1].duplicate(), "pad": ACTIONS[a][2].duplicate()}
		if ok and cfg.has_section_key("bindings", a):
			var saved = cfg.get_value("bindings", a)
			if typeof(saved) == TYPE_DICTIONARY:
				def = saved
		bindings[a] = def
	apply_bindings()
	apply_volumes()

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	for a in bindings:
		cfg.set_value("bindings", a, bindings[a])
	cfg.save(SETTINGS_PATH)

func reset_bindings() -> void:
	for a in ACTIONS:
		bindings[a] = {"keys": ACTIONS[a][1].duplicate(), "pad": ACTIONS[a][2].duplicate()}
	apply_bindings()
	save_settings()

func apply_bindings() -> void:
	for a in bindings:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.3)
		InputMap.action_erase_events(a)
		for code in bindings[a]["keys"] + bindings[a]["pad"]:
			var ev := code_to_event(code)
			if ev:
				InputMap.action_add_event(a, ev)

func code_to_event(code: String) -> InputEvent:
	var kind := code.substr(0, 2)
	var v := code.substr(2)
	match kind:
		"k:":
			var e := InputEventKey.new()
			e.physical_keycode = OS.find_keycode_from_string(v)
			return e
		"m:":
			var e := InputEventMouseButton.new()
			e.button_index = int(v)
			return e
	if code.begins_with("b"):
		var e := InputEventJoypadButton.new()
		e.button_index = int(code.substr(1))
		return e
	if code.begins_with("a"):
		var e := InputEventJoypadMotion.new()
		e.axis = int(code.substr(1, code.length() - 2))
		e.axis_value = 1.0 if code.ends_with("+") else -1.0
		return e
	return null

## Turn a captured input event into a binding code. Returns "" if unusable.
func event_to_code(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var kc: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		return "k:" + OS.get_keycode_string(kc)
	if ev is InputEventMouseButton:
		return "m:%d" % ev.button_index
	if ev is InputEventJoypadButton:
		return "b%d" % ev.button_index
	if ev is InputEventJoypadMotion and abs(ev.axis_value) > 0.6:
		return "a%d%s" % [ev.axis, "+" if ev.axis_value > 0 else "-"]
	return ""

const PAD_NAMES := {"b0": "A", "b1": "B", "b2": "X", "b3": "Y", "b4": "View", "b6": "Menu", "b7": "LS", "b8": "RS",
	"b9": "LB", "b10": "RB", "b11": "D-Up", "b12": "D-Down", "b13": "D-Left", "b14": "D-Right",
	"a0-": "LS Left", "a0+": "LS Right", "a1-": "LS Up", "a1+": "LS Down", "a2-": "RS Left", "a2+": "RS Right",
	"a3-": "RS Up", "a3+": "RS Down", "a4+": "LT", "a5+": "RT"}

func code_label(code: String) -> String:
	if code.begins_with("k:"):
		return code.substr(2)
	if code.begins_with("m:"):
		return {"m:1": "Left Click", "m:2": "Right Click", "m:3": "Middle Click"}.get(code, "Mouse " + code.substr(2))
	return PAD_NAMES.get(code, code)

func binding_label(action: String, pad: bool) -> String:
	var list: Array = bindings[action]["pad" if pad else "keys"]
	if list.is_empty():
		return "—"
	return " / ".join(list.map(func(c): return code_label(c)))

func set_binding(action: String, pad: bool, code: String) -> void:
	bindings[action]["pad" if pad else "keys"] = [code]
	apply_bindings()
	save_settings()

## What the prompt for an action should say right now (keyboard or controller).
func prompt(action: String) -> String:
	return binding_label(action, using_pad).split(" / ")[0]
