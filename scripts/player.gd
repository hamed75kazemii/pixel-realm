extends Actor
## The hero. Free 360° aim (mouse / right stick / touch auto-aim), smooth movement,
## 5 weapons with their own move sets, dodge, guard + parry, stamina, potion spells.

signal stats_changed

enum S { MOVE, ATTACK, CHARGE, DODGE, GUARD, CAST, HURT, STUN, DEAD }

const WALK_SPEED := 110.0
const GUARD_SPEED := 38.0
const CHARGE_SPEED := 32.0
const ACCEL := 1500.0
const DECEL := 1100.0
const PARRY_WINDOW := 0.2
const DODGE_TIME := 0.34
const DODGE_IFRAMES := 0.28
const ArrowScript := preload("res://scripts/arrow.gd")

const BODY_ANIMS := {
	"idle": {"fps": 2, "loop": true},
	"walk": {"fps": 13, "loop": true, "from": 1},
	"guard": {"fps": 3, "loop": true},
	"slash": {"fps": 22}, "halfslash": {"fps": 22}, "backslash": {"fps": 26},
	"thrust": {"fps": 22}, "shoot": {"fps": 26},
	"jump": {"fps": 15}, "cast": {"fps": 16}, "hurt": {"fps": 9},
}

## Per-weapon attacks. hit = frame where damage lands (or arrow leaves).
const MOVES := {
	"sword": {
		"light": [
			{"anim": "slash", "hit": 3, "dmg": 6.0, "range": 46.0, "arc": 150.0, "knock": 150.0, "st": 12.0, "lunge": 80.0, "fps": 22},
			{"anim": "halfslash", "hit": 2, "dmg": 6.0, "range": 46.0, "arc": 150.0, "knock": 150.0, "st": 12.0, "lunge": 80.0, "fps": 22},
			{"anim": "slash", "hit": 3, "dmg": 10.0, "range": 50.0, "arc": 170.0, "knock": 280.0, "st": 16.0, "lunge": 130.0, "fps": 20}],
		"heavy": {"anim": "backslash", "hold": 2, "hit": 7, "dmg": 15.0, "range": 58.0, "arc": 250.0, "knock": 360.0, "st": 28.0, "lunge": 150.0, "fps": 26}},
	"katana": {
		"light": [
			{"anim": "slash", "hit": 3, "dmg": 7.0, "range": 50.0, "arc": 140.0, "knock": 120.0, "st": 10.0, "lunge": 110.0, "fps": 28},
			{"anim": "slash", "hit": 3, "dmg": 7.0, "range": 50.0, "arc": 140.0, "knock": 120.0, "st": 10.0, "lunge": 110.0, "fps": 28},
			{"anim": "slash", "hit": 3, "dmg": 11.0, "range": 54.0, "arc": 160.0, "knock": 240.0, "st": 14.0, "lunge": 160.0, "fps": 26}],
		"heavy": {"anim": "slash", "hold": 1, "hit": 3, "dmg": 16.0, "range": 60.0, "arc": 120.0, "knock": 260.0, "st": 26.0, "lunge": 420.0, "fps": 24, "dash": true}},
	"mace": {
		"light": [
			{"anim": "slash", "hit": 3, "dmg": 12.0, "range": 52.0, "arc": 160.0, "knock": 300.0, "st": 18.0, "lunge": 60.0, "fps": 15, "stagger": true},
			{"anim": "slash", "hit": 3, "dmg": 12.0, "range": 52.0, "arc": 160.0, "knock": 300.0, "st": 18.0, "lunge": 60.0, "fps": 15, "stagger": true}],
		"heavy": {"anim": "slash", "hold": 1, "hit": 3, "dmg": 22.0, "range": 64.0, "arc": 220.0, "knock": 420.0, "st": 32.0, "lunge": 120.0, "fps": 16, "quake": true}},
	"spear": {
		"light": [
			{"anim": "thrust", "hit": 4, "dmg": 8.0, "range": 74.0, "arc": 50.0, "knock": 180.0, "st": 12.0, "lunge": 90.0, "fps": 24},
			{"anim": "thrust", "hit": 4, "dmg": 8.0, "range": 74.0, "arc": 50.0, "knock": 180.0, "st": 12.0, "lunge": 90.0, "fps": 24},
			{"anim": "thrust", "hit": 4, "dmg": 12.0, "range": 80.0, "arc": 60.0, "knock": 300.0, "st": 16.0, "lunge": 140.0, "fps": 22}],
		"heavy": {"anim": "thrust", "hold": 2, "hit": 4, "dmg": 18.0, "range": 92.0, "arc": 50.0, "knock": 380.0, "st": 28.0, "lunge": 330.0, "fps": 22, "dash": true}},
	"bow": {
		"light": [{"anim": "shoot", "from": 4, "hit": 9, "dmg": 7.0, "st": 6.0, "fps": 30, "arrow": 430.0}],
		"heavy": {"anim": "shoot", "hold": 8, "hit": 9, "dmg": 10.0, "st": 18.0, "fps": 26, "arrow": 560.0, "pierce": true}},
}

var state := S.MOVE
var state_time := 0.0
var max_stamina := 100.0
var stamina := 100.0
var stamina_delay := 0.0
var invuln := 0.0
var move_vel := Vector2.ZERO
var aim := Vector2.DOWN
var mouse_active := false
var last_mouse := Vector2.ZERO
var combo := 0
var combo_timer := 0.0
var queued := ""
var move: Dictionary = {}
var heavy := false
var hit_done := false
var hit_set := {}
var charge := 0.0
var charged_flash := false
var dodge_dir := Vector2.DOWN
var trail_t := 0.0
var cast_spell := ""
var cast_done := false
var step_t := 0.0
var camera: Camera2D
var shake_amt := 0.0
var charge_glow: Sprite2D
var w_bg: AnimatedSprite2D
var w_fg: AnimatedSprite2D
var aim_marker: Sprite2D

func _ready() -> void:
	add_to_group("player")
	max_hp = 100.0
	hp = 100.0
	body_height = 34.0
	collision_layer = 2
	collision_mask = 1 | 4

	w_bg = AnimatedSprite2D.new()
	w_bg.offset = Vector2(0, -28)
	add_child(w_bg)
	setup_sprite(LpcAnim.build("res://assets/characters/" + Game.skin, BODY_ANIMS))
	move_child(w_bg, sprite.get_index())
	w_fg = AnimatedSprite2D.new()
	w_fg.offset = Vector2(0, -28)
	add_child(w_fg)
	sprite.animation_finished.connect(_on_anim_finished)
	sprite.frame_changed.connect(_sync_weapon)
	sprite.animation_changed.connect(_sync_weapon)
	_load_weapon()
	Game.weapon_changed.connect(_load_weapon)
	play("idle")

	var shape := CollisionShape2D.new()
	var c := CapsuleShape2D.new()
	c.radius = 7
	c.height = 18
	shape.shape = c
	shape.rotation = PI / 2.0
	shape.position = Vector2(0, -4)
	add_child(shape)

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	charge_glow = Sprite2D.new()
	charge_glow.texture = Game.glow_tex
	charge_glow.position = Vector2(0, -16)
	charge_glow.material = add
	charge_glow.visible = false
	add_child(charge_glow)

	aim_marker = Sprite2D.new()
	aim_marker.texture = Game.glow_tex
	aim_marker.scale = Vector2(0.12, 0.12)
	aim_marker.modulate = Color(1, 0.95, 0.7, 0.8)
	aim_marker.material = add
	aim_marker.z_index = 60
	add_child(aim_marker)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)
	Game.shake_requested.connect(func(a): shake_amt = max(shake_amt, a))

func set_camera_limits(size: Vector2) -> void:
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(size.x)
	camera.limit_bottom = int(size.y)

# ======================================================================= weapon layers

func _load_weapon() -> void:
	var folder := "res://assets/characters/weapons/" + Game.weapon
	var specs := {}
	for a in BODY_ANIMS:
		specs[a] = BODY_ANIMS[a]
	w_bg.sprite_frames = LpcAnim.build(folder, specs, "_bg")
	w_fg.sprite_frames = LpcAnim.build(folder, specs, "_fg")
	combo = 0
	_sync_weapon()

func _sync_weapon() -> void:
	if w_fg == null or sprite == null:
		return
	for w in [w_bg, w_fg]:
		var n: StringName = sprite.animation
		if w.sprite_frames and w.sprite_frames.has_animation(n):
			w.visible = true
			if w.animation != n:
				w.animation = n
			w.frame = min(sprite.frame, w.sprite_frames.get_frame_count(n) - 1)
		elif w.sprite_frames and n.begins_with("idle") and w.sprite_frames.has_animation(String(n).replace("idle", "walk")):
			w.visible = true
			w.animation = String(n).replace("idle", "walk")
			w.frame = 0
		elif w.sprite_frames and n.begins_with("guard") and w.sprite_frames.has_animation(String(n).replace("guard", "walk")):
			w.visible = true
			w.animation = String(n).replace("guard", "walk")
			w.frame = 0
		else:
			w.visible = false
		w.modulate = sprite.modulate

# ======================================================================= aim

func _update_aim(input: Vector2) -> void:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	var mp := get_global_mouse_position()
	if mp.distance_to(last_mouse) > 2.0 and not Game.touch_mode:
		mouse_active = true
		last_mouse = mp
	if stick.length() > 0.3:
		aim = stick.normalized()
		mouse_active = false
	elif Game.using_pad or Game.touch_mode:
		var target := _auto_target(180.0) if Game.touch_mode else null
		if target:
			aim = (target.center() - center()).normalized()
		elif input.length() > 0.2:
			aim = input.normalized()
	elif mouse_active:
		var v := mp - center()
		if v.length() > 6.0:
			aim = v.normalized()
	elif input.length() > 0.2:
		aim = input.normalized()
	aim_marker.position = Vector2(0, -16) + aim * 30.0
	aim_marker.visible = Game.weapon == "bow" or mouse_active or stick.length() > 0.3

func _auto_target(radius: float) -> Node:
	var best = null
	var bd := radius
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not e.dead and e.visible:
			var d := global_position.distance_to(e.global_position)
			if d < bd:
				bd = d
				best = e
	return best

func _face_aim() -> void:
	set_facing(aim)

# ======================================================================= loop

func _physics_process(delta: float) -> void:
	_camera_shake(delta)
	if state == S.DEAD:
		velocity = knock
		apply_knock(delta)
		move_and_slide()
		return
	state_time += delta
	invuln = max(0.0, invuln - delta)
	combo_timer = max(0.0, combo_timer - delta)
	_stamina(delta)
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_update_aim(input)

	match state:
		S.MOVE: _state_move(delta, input)
		S.GUARD: _state_guard(delta, input)
		S.ATTACK: _state_attack(delta)
		S.CHARGE: _state_charge(delta, input)
		S.DODGE: _state_dodge(delta)
		S.CAST: _state_cast(delta)
		S.HURT, S.STUN: _state_stunned(delta)

	velocity = move_vel + knock
	apply_knock(delta)
	move_and_slide()
	sprite.modulate.a = 0.55 if invuln > 0.0 and state != S.DODGE and int(invuln * 20.0) % 2 == 0 else 1.0
	_sync_weapon()

func _stamina(delta: float) -> void:
	if stamina_delay > 0.0:
		stamina_delay -= delta
	elif stamina < max_stamina:
		stamina = min(max_stamina, stamina + (12.0 if state == S.GUARD else 42.0) * delta)
		stats_changed.emit()

func _spend(cost: float) -> bool:
	if stamina < cost * 0.5:
		Fx.text(center(), "No stamina", Color(1, 0.85, 0.3))
		return false
	stamina = max(0.0, stamina - cost)
	stamina_delay = 0.55
	stats_changed.emit()
	return true

func _set_state(s: int) -> void:
	state = s
	state_time = 0.0

# ======================================================================= states

func _state_move(delta: float, input: Vector2) -> void:
	var target := input * WALK_SPEED
	move_vel = move_vel.move_toward(target, (ACCEL if input != Vector2.ZERO else DECEL) * delta)
	_face_aim()
	if move_vel.length() > 12.0:
		play("walk")
		# play the walk cycle backwards when backpedalling for a natural look
		sprite.speed_scale = -1.0 if move_vel.dot(aim) < -20.0 else 1.0
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.32
			Game.play("step", 0.2, -14)
	else:
		sprite.speed_scale = 1.0
		play("idle")
	_check_actions(input)

func _check_actions(input: Vector2) -> void:
	if Input.is_action_just_pressed("dodge"):
		_start_dodge(input)
	elif Input.is_action_just_pressed("attack_light"):
		var lights: Array = MOVES[Game.weapon]["light"]
		var i := combo if combo_timer > 0.0 and combo < lights.size() else 0
		_start_attack(lights[i], false, i)
	elif Input.is_action_just_pressed("attack_heavy"):
		_start_charge()
	elif Input.is_action_just_pressed("switch_weapon"):
		Game.cycle_weapon(1)
		Fx.text(center(), Game.WEAPONS[Game.weapon]["name"], Color(0.9, 0.9, 1))
	elif Input.is_action_pressed("guard") and Game.weapon != "bow":
		_set_state(S.GUARD)
		play("guard", true)
	else:
		for i in 4:
			if Input.is_action_just_pressed("spell_%d" % (i + 1)):
				_start_cast(Game.SPELL_ORDER[i])
				break

func _state_guard(delta: float, input: Vector2) -> void:
	move_vel = move_vel.move_toward(input * GUARD_SPEED, ACCEL * delta)
	_face_aim()
	sprite.speed_scale = 1.0
	play("guard")
	if not Input.is_action_pressed("guard"):
		_set_state(S.MOVE)
	elif Input.is_action_just_pressed("dodge"):
		_start_dodge(input)
	elif Input.is_action_just_pressed("attack_light"):
		_start_attack(MOVES[Game.weapon]["light"][0], false, 0)

# --------------------------------------------------------------- attacks

func _start_attack(m: Dictionary, is_heavy: bool, combo_index: int) -> void:
	if not is_heavy and not _spend(m["st"]):
		return
	_face_aim()
	move = m
	heavy = is_heavy
	combo = combo_index + 1
	queued = ""
	hit_done = false
	hit_set.clear()
	_set_state(S.ATTACK)
	sprite.speed_scale = 1.0
	sprite.sprite_frames.set_animation_speed(anim_name(m["anim"]), m["fps"])
	if not is_heavy:
		play(m["anim"], true)
		if m.has("from"):
			sprite.frame = m["from"]
		move_vel = aim * m.get("lunge", 0.0)
	if m.has("arrow"):
		pass
	else:
		Game.play("swing_heavy" if is_heavy or m["dmg"] >= 10.0 else "swing_light", 0.12, -2)

func _state_attack(delta: float) -> void:
	move_vel = move_vel.move_toward(Vector2.ZERO, (900.0 if move.get("dash") else 700.0) * delta)
	if move.get("dash") and heavy and not hit_done:
		_do_hit(move)    # dash strikes hit everything along the path
	if not hit_done and sprite.frame >= move["hit"]:
		hit_done = true
		if move.has("arrow"):
			_fire_arrow()
		else:
			_do_hit(move)
	if Input.is_action_just_pressed("attack_light"):
		queued = "light"
	elif Input.is_action_just_pressed("attack_heavy"):
		queued = "heavy"
	elif Input.is_action_just_pressed("dodge"):
		if hit_done:
			_start_dodge(Input.get_vector("move_left", "move_right", "move_up", "move_down"))
			return
		queued = "dodge"

func _do_hit(m: Dictionary) -> void:
	var dmg: float = m["dmg"]
	var knockf: float = m["knock"]
	if heavy:
		dmg *= 1.0 + charge * 1.2
		knockf *= 1.0 + charge * 0.5
	var origin := global_position + Vector2(0, -14)
	var half_arc := deg_to_rad(m["arc"]) / 2.0
	var hits := 0
	for n in get_tree().get_nodes_in_group("hittable"):
		if not is_instance_valid(n) or hit_set.has(n) or n.get("dead"):
			continue
		var to: Vector2 = n.center() - origin
		var r: float = n.get("hit_radius") if n.get("hit_radius") != null else 12.0
		if to.length() > m["range"] + r:
			continue
		if to.length() > 14.0 and abs(aim.angle_to(to)) > half_arc:
			continue
		hit_set[n] = true
		hits += 1
		n.receive_hit({"damage": dmg, "from": global_position, "knock": knockf, "heavy": heavy or m.get("stagger", false), "source": self})
	if m.get("quake") and heavy:
		Fx.burst(global_position + aim * 30.0, Color(0.9, 0.8, 0.6), 70, 0.4, 3)
		Fx.sparks(global_position + aim * 30.0, Color(0.7, 0.6, 0.45), 20, 160)
		Game.shake(9.0)
	if hits > 0:
		Game.hitstop(0.12 if heavy else 0.06)
		Game.shake(7.0 if heavy else 2.5)

func _fire_arrow() -> void:
	Game.play("bow", 0.1)
	var a := ArrowScript.new()
	var power := 1.0 + (charge * 1.6 if heavy else 0.0)
	a.setup("player", aim, move["arrow"] * (1.0 + charge * 0.3 if heavy else 1.0), move["dmg"] * power, heavy and charge >= 0.95)
	a.source = self
	a.global_position = global_position + Vector2(0, -20) + aim * 14.0
	get_tree().current_scene.add_child(a)

func _start_charge() -> void:
	var m: Dictionary = MOVES[Game.weapon]["heavy"]
	if stamina < m["st"] * 0.5:
		Fx.text(center(), "No stamina", Color(1, 0.85, 0.3))
		return
	_face_aim()
	_set_state(S.CHARGE)
	move = m
	charge = 0.0
	charged_flash = false
	sprite.speed_scale = 1.0
	play(m["anim"], true)
	sprite.pause()
	sprite.frame = m.get("hold", 1)
	charge_glow.visible = true
	if Game.weapon == "bow":
		Game.play("swing_light", 0.0, -12)

func _state_charge(delta: float, input: Vector2) -> void:
	move_vel = move_vel.move_toward(input * CHARGE_SPEED, ACCEL * delta)
	var f := sprite.frame
	_face_aim()
	sprite.animation = anim_name(move["anim"])
	sprite.frame = f
	charge = min(1.0, charge + delta / 0.85)
	charge_glow.scale = Vector2.ONE * (0.4 + charge * 0.6)
	charge_glow.modulate = Color(1.0, 0.75 + charge * 0.25, 0.4 + charge * 0.5, 0.35 + charge * 0.45)
	if charge >= 1.0 and not charged_flash:
		charged_flash = true
		flash(Color(2.5, 2.2, 1.2))
		Fx.burst(center(), Color(1, 0.9, 0.5), 26, 0.25, 2)
		Game.play("parry", 0.05, -10)
	if Input.is_action_just_pressed("dodge"):
		charge_glow.visible = false
		_start_dodge(input)
	elif not Input.is_action_pressed("attack_heavy"):
		_release_heavy()

func _release_heavy() -> void:
	charge_glow.visible = false
	stamina = max(0.0, stamina - move["st"])
	stamina_delay = 0.7
	stats_changed.emit()
	_start_attack(move, true, 0)
	combo = 0
	sprite.play()
	move_vel = aim * move.get("lunge", 0.0) * (1.0 + charge * 0.4)
	if move.get("dash"):
		invuln = 0.25
		Fx.afterimage(self, Color(1, 0.9, 0.6, 0.5))

func _on_anim_finished() -> void:
	match state:
		S.ATTACK:
			var lights: Array = MOVES[Game.weapon]["light"]
			combo_timer = 0.3 if not heavy else 0.0
			var q := queued
			queued = ""
			_set_state(S.MOVE)
			if q == "light":
				var i := combo if (not heavy and combo < lights.size()) else 0
				_start_attack(lights[i], false, i)
			elif q == "heavy":
				_start_charge()
			elif q == "dodge":
				_start_dodge(Input.get_vector("move_left", "move_right", "move_up", "move_down"))
			elif heavy or combo >= lights.size():
				combo = 0
		S.CAST:
			_set_state(S.MOVE)

# --------------------------------------------------------------- dodge

func _start_dodge(input: Vector2) -> void:
	if not _spend(22.0):
		return
	dodge_dir = input.normalized() if input != Vector2.ZERO else aim
	set_facing(dodge_dir)
	_set_state(S.DODGE)
	invuln = DODGE_IFRAMES
	collision_mask = 1
	charge_glow.visible = false
	sprite.speed_scale = 1.0
	play("jump", true)
	Game.play("dodge", 0.1)
	trail_t = 0.0

func _state_dodge(delta: float) -> void:
	var t := state_time / DODGE_TIME
	move_vel = dodge_dir * lerp(340.0, 80.0, t * t)
	trail_t -= delta
	if trail_t <= 0.0:
		trail_t = 0.035
		Fx.afterimage(self, Color(0.5, 0.8, 1.0, 0.45))
	if state_time >= DODGE_TIME:
		collision_mask = 1 | 4
		_set_state(S.MOVE)

# --------------------------------------------------------------- spells

func _start_cast(id: String) -> void:
	if Game.count(id) <= 0:
		Fx.text(center(), "No %s potion" % Game.SPELLS[id]["name"], Color(0.8, 0.8, 0.9))
		return
	if id == "potion_heal" and hp >= max_hp:
		Fx.text(center(), "Health full", Color(0.6, 1, 0.6))
		return
	Game.take(id)
	cast_spell = id
	cast_done = false
	_face_aim()
	_set_state(S.CAST)
	sprite.speed_scale = 1.0
	play("cast", true)
	Fx.glow(center(), Spells.color(id), 60, 0.5)

func _state_cast(delta: float) -> void:
	move_vel = move_vel.move_toward(Vector2.ZERO, ACCEL * delta)
	if not cast_done and sprite.frame >= 4:
		cast_done = true
		facing = aim
		Spells.cast(cast_spell, self)

# --------------------------------------------------------------- getting hit

func receive_hit(info: Dictionary) -> void:
	if state == S.DEAD or invuln > 0.0:
		return
	var from: Vector2 = info["from"]
	var to_attacker := (from - global_position).normalized()
	var frontal := aim.dot(to_attacker) > 0.2
	var dmg: float = info["damage"]

	if state == S.GUARD and frontal:
		if state_time <= PARRY_WINDOW:
			_parry(info.get("source"))
			return
		stamina -= dmg * 1.6
		stamina_delay = 0.9
		knock = -to_attacker * 130.0
		Game.play("block", 0.1)
		Fx.sparks(center() + to_attacker * 10.0, Color(1.0, 0.9, 0.6), 8, 110)
		Game.shake(2.0)
		if stamina <= 0.0:
			stamina = 0.0
			_set_state(S.STUN)
			Fx.text(center(), "GUARD BROKEN", Color(1, 0.4, 0.3))
			flash(Color(2.5, 1.5, 1.0))
		stats_changed.emit()
		return

	hp = max(0.0, hp - dmg)
	invuln = 0.65
	knock = -to_attacker * info.get("knock", 200.0)
	charge_glow.visible = false
	collision_mask = 1 | 4
	_set_state(S.HURT)
	flash(Color(3.0, 0.6, 0.6))
	Fx.number(center(), dmg, Color(1, 0.35, 0.35))
	Fx.blood_spray(center(), -to_attacker, Color(0.7, 0.05, 0.08), 10, 140.0)
	if randf() < 0.6:
		Fx.splat(global_position - to_attacker * randf_range(6, 16), Color(0.7, 0.05, 0.08))
	Game.play("hurt", 0.1)
	Game.shake(6.0)
	Game.hitstop(0.08)
	if Game.using_pad:
		Input.start_joy_vibration(0, 0.4, 0.6, 0.18)
	stats_changed.emit()
	if hp <= 0.0:
		_die()

func _parry(source) -> void:
	invuln = 0.35
	stamina = min(max_stamina, stamina + 20.0)
	Game.play("parry")
	Fx.sparks(center() + aim * 12.0, Color(1.0, 0.95, 0.5), 18, 170)
	Fx.burst(center() + aim * 12.0, Color(1, 0.95, 0.6), 30, 0.3, 2)
	Fx.text(center(), "PARRY!", Color(1, 0.95, 0.4))
	Game.shake(4.0)
	Game.slowmo(0.4, 0.25)
	if source and is_instance_valid(source) and source.has_method("parried"):
		source.parried(self)
	stats_changed.emit()

func _state_stunned(delta: float) -> void:
	move_vel = move_vel.move_toward(Vector2.ZERO, ACCEL * delta)
	var limit := 0.28 if state == S.HURT else 0.9
	if state == S.STUN:
		sprite.pause()
	if state_time >= limit:
		_set_state(S.MOVE)

func heal_hp(amount: float) -> void:
	hp = min(max_hp, hp + amount)
	Fx.number(center(), amount, Color(0.5, 1, 0.5), true)
	stats_changed.emit()

func _die() -> void:
	_set_state(S.DEAD)
	dead = true
	move_vel = Vector2.ZERO
	dir = 0
	sprite.speed_scale = 1.0
	sprite.play("hurt_0")
	died.emit(self)

func _camera_shake(delta: float) -> void:
	if shake_amt > 0.05:
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amt
		shake_amt = move_toward(shake_amt, 0.0, 30.0 * delta)
	else:
		camera.offset = Vector2.ZERO
