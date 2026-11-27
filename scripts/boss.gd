extends Enemy
## Chapter boss. Each boss = a stat block + a list of moves:
## combo, thrust, charge, slam, summon, bolts, teleport, pistol. Enrages at 50% HP.

signal engaged(boss: Enemy)
signal hp_changed(hp: float, max_hp: float)

enum B { DORMANT, INTRO, STALK, WINDUP, STRIKE, CHARGE_WIND, CHARGING, DAZED, CAST, VANISH, RECOVER }

const ProjectileScript := preload("res://scripts/projectile.gd")
const GruntScript := preload("res://scripts/grunt.gd")

const BOSSES := {
	"orc_warlord": {"title": "GRUKK THE ORC WARLORD", "hp": 300.0, "poise": 55.0, "speed": 58.0, "scale": 1.45, "dmg": 20.0,
		"blood": Color(0.35, 0.5, 0.1), "moves": ["combo", "combo", "charge", "slam", "summon"], "minion": "goblin", "music": "theme_plain"},
	"minotaur": {"title": "THE HORNED WARDEN", "hp": 380.0, "poise": 65.0, "speed": 62.0, "scale": 1.55, "dmg": 22.0,
		"blood": Color(0.6, 0.05, 0.05), "moves": ["combo", "thrust", "charge", "charge", "slam"], "minion": "wolfman"},
	"frankenstein": {"title": "THE BUTCHER", "hp": 420.0, "poise": 80.0, "speed": 50.0, "scale": 1.5, "dmg": 24.0,
		"blood": Color(0.35, 0.55, 0.2), "moves": ["combo", "thrust", "slam", "slam", "summon", "charge"], "minion": "bandit"},
	"skeleton_captain": {"title": "CAPTAIN BONEHOOK", "hp": 440.0, "poise": 60.0, "speed": 70.0, "scale": 1.5, "dmg": 20.0,
		"blood": Color(0.85, 0.85, 0.8), "moves": ["combo", "pistol", "pistol", "summon", "charge"], "minion": "skeleton_pirate"},
	"dracula": {"title": "COUNT DRACULA", "hp": 600.0, "poise": 70.0, "speed": 66.0, "scale": 1.2, "dmg": 20.0,
		"blood": Color(0.62, 0.03, 0.1), "moves": ["combo", "bolts", "bolts", "teleport", "teleport", "summon"], "minion": "zombie"},
}

var kind := "orc_warlord"
var D: Dictionary
var bs := B.DORMANT
var t := 0.0
var think := 1.4
var enraged := false
var struck := false
var fired := false
var combo_left := 0
var strafe := 1.0
var cur := ""
var charge_dir := Vector2.ZERO
var summon_cd := 0.0
var bats: CPUParticles2D
var aura: Sprite2D
var sc := 1.0

func setup(k: String) -> void:
	kind = k

func _ready() -> void:
	D = BOSSES[kind]
	sc = D["scale"]
	var anims := {"walk": {"fps": 9, "loop": true, "from": 1}, "slash": {"fps": 14}, "thrust": {"fps": 16}, "cast": {"fps": 12}, "hurt": {"fps": 7}}
	init_enemy(LpcAnim.build("res://assets/characters/" + kind, anims), D["hp"], D["poise"])
	show_bar = false
	blood = D["blood"]
	knock_resist = 0.35
	hit_radius = 14.0 * sc
	sprite.scale = Vector2.ONE * sc
	shadow.scale *= sc
	body_height = 34.0 * sc
	bar_root.position.y *= sc
	loot = [["coin", 1.0, 18, 24], ["potion_heal", 1.0, 2, 2], ["potion_fire", 0.7, 1, 2]]
	set_facing(Vector2.DOWN)
	play("walk")
	sprite.pause()

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aura = Sprite2D.new()
	aura.texture = Game.glow_tex
	aura.material = add
	aura.position = Vector2(0, -18 * sc)
	aura.scale = Vector2(1.3, 1.6) * sc
	aura.modulate = Color(D["blood"].r, D["blood"].g * 0.5, D["blood"].b, 0.0)
	aura.z_index = -1
	add_child(aura)

	bats = CPUParticles2D.new()
	bats.emitting = false
	bats.amount = 40
	bats.lifetime = 0.7
	bats.one_shot = true
	bats.explosiveness = 0.85
	bats.local_coords = false
	bats.position = Vector2(0, -20)
	bats.spread = 180.0
	bats.gravity = Vector2(0, -40)
	bats.initial_velocity_min = 60.0
	bats.initial_velocity_max = 150.0
	bats.scale_amount_min = 2.0
	bats.scale_amount_max = 4.0
	bats.color = Color(0.12, 0.05, 0.15)
	add_child(bats)

func _physics_process(delta: float) -> void:
	if enraged:
		aura.modulate.a = 0.45 + 0.2 * sin(Time.get_ticks_msec() * 0.008)
	if dead:
		velocity = knock
		apply_knock(delta)
		move_and_slide()
		return
	if tick_status(delta):
		move_physics(Vector2.ZERO, delta, 900.0)
		return
	t += delta
	summon_cd = max(0.0, summon_cd - delta)
	var d := dist_to_player()
	var to := (player.global_position - global_position) if player else Vector2.ZERO

	match bs:
		B.DORMANT:
			if d < 260.0 and not player.dead:
				_engage()
		B.INTRO:
			move_physics(Vector2.ZERO, delta)
			if t > 1.2:
				bs = B.STALK
				t = 0.0
		B.STALK:
			if player.dead:
				move_physics(Vector2.ZERO, delta)
				return
			set_facing(to)
			play("walk")
			var want := to.normalized() * (1.0 if d > 110.0 else (-0.6 if d < 60.0 else 0.0))
			want += to.normalized().orthogonal() * strafe * 0.55
			move_physics(want * D["speed"] * (1.3 if enraged else 1.0), delta)
			think -= delta
			if think <= 0.0:
				_decide(d)
		B.WINDUP:
			move_physics(Vector2.ZERO, delta, 900.0)
			var wt := 0.75 if cur == "slam" else (0.3 if enraged else 0.42)
			if t >= wt:
				bs = B.STRIKE
				t = 0.0
				struck = false
				sprite.play()
				if cur != "slam":
					velocity += facing * 170.0
		B.STRIKE:
			move_physics(Vector2.ZERO, delta, 500.0)
			var hitf := 4 if cur == "thrust" else 3
			if not struck and sprite.frame >= hitf:
				struck = true
				_land_strike()
			if not sprite.is_playing():
				combo_left -= 1
				if combo_left > 0 and cur == "combo":
					set_facing(player.global_position - global_position)
					_windup("combo")
				else:
					_recover(0.7 if cur == "slam" else 0.55)
		B.CHARGE_WIND:
			move_physics(Vector2.ZERO, delta, 900.0)
			charge_dir = to.normalized()
			set_facing(charge_dir)
			if t >= 0.65:
				bs = B.CHARGING
				t = 0.0
				Game.play("dodge", 0.0, 2)
		B.CHARGING:
			play("walk")
			sprite.speed_scale = 2.5
			velocity = charge_dir * 330.0 * (1.15 if enraged else 1.0)
			move_and_slide()
			if int(t * 30) % 2 == 0:
				Fx.afterimage(self, Color(1, 0.5, 0.4, 0.4))
			if player and not player.dead and global_position.distance_to(player.global_position) < 24.0 * sc:
				player.receive_hit({"damage": D["dmg"] * 1.2, "from": global_position, "knock": 400.0, "source": self})
			if get_slide_collision_count() > 0 and t > 0.15:
				sprite.speed_scale = 1.0
				Game.shake(8.0)
				Game.play("hit_heavy")
				Fx.sparks(center(), Color(0.8, 0.7, 0.5), 18, 160)
				Fx.text(center(), "DAZED", Color(1, 0.9, 0.4))
				bs = B.DAZED
				t = 0.0
			elif t > 0.8:
				sprite.speed_scale = 1.0
				_recover(0.5)
		B.DAZED:
			move_physics(Vector2.ZERO, delta, 900.0)
			sprite.pause()
			if t > 1.4:
				_recover(0.2)
		B.CAST:
			move_physics(Vector2.ZERO, delta, 900.0)
			if not fired and sprite.frame >= 3:
				fired = true
				_cast_effect()
			if not sprite.is_playing():
				_recover(0.5)
		B.VANISH:
			move_physics(Vector2.ZERO, delta, 900.0)
			if t >= 0.55:
				var side := Vector2.from_angle(player.aim.angle() + PI + randf_range(-0.9, 0.9))
				global_position = player.global_position + side * 50.0
				visible = true
				add_to_group("hittable")
				collision_layer = 4
				bats.restart()
				Game.play("teleport", 0.1)
				set_facing(player.global_position - global_position)
				combo_left = 2 if enraged else 1
				_windup("combo")
		B.RECOVER:
			move_physics(Vector2.ZERO, delta, 900.0)
			play("walk")
			sprite.pause()
			if t >= think:
				bs = B.STALK
				t = 0.0
				think = randf_range(0.6, 1.0) if enraged else randf_range(1.0, 1.6)
				strafe = -strafe if randf() < 0.5 else strafe

func _engage() -> void:
	bs = B.INTRO
	t = 0.0
	engaged.emit(self)
	Game.play("roar")
	Game.shake(6.0)
	set_facing(player.global_position - global_position)

func _decide(d: float) -> void:
	var options: Array = D["moves"].duplicate()
	if d > 140.0:
		options.erase("combo")
		options.erase("thrust")
		options.erase("slam")
	if summon_cd > 0.0 or get_tree().get_nodes_in_group("minion").size() >= 3:
		options.erase("summon")
	if options.is_empty():
		options = ["charge"] if D["moves"].has("charge") else (["teleport"] if D["moves"].has("teleport") else ["combo"])
	var m: String = options.pick_random()
	match m:
		"combo":
			combo_left = 3 if enraged else 2
			_windup("combo")
		"thrust", "slam":
			_windup(m)
		"charge":
			cur = "charge"
			bs = B.CHARGE_WIND
			t = 0.0
			play("walk", true)
			sprite.pause()
			telegraph(true)
			Game.play("roar", 0.1, -6)
		"summon", "bolts", "pistol":
			cur = m
			bs = B.CAST
			t = 0.0
			fired = false
			play("cast" if sprite.sprite_frames.has_animation("cast_0") else "slash", true)
			if m == "bolts":
				Game.play("dracula_cast")
		"teleport":
			bs = B.VANISH
			t = 0.0
			bats.restart()
			Game.play("teleport")
			visible = false
			remove_from_group("hittable")
			collision_layer = 0

func _windup(m: String) -> void:
	cur = m
	bs = B.WINDUP
	t = 0.0
	var a := "thrust" if (m == "thrust" and sprite.sprite_frames.has_animation("thrust_0")) else "slash"
	play(a, true)
	sprite.pause()
	sprite.frame = 1
	telegraph(true)
	if m == "slam":
		Fx.text(center() + Vector2(0, -20), "!", Color(1, 0.3, 0.2))

func _land_strike() -> void:
	match cur:
		"combo":
			strike(56.0 * sc * 0.8, 160.0, D["dmg"], 300.0)
		"thrust":
			strike(95.0 * sc * 0.7, 60.0, D["dmg"] * 1.2, 360.0)
		"slam":
			var c := global_position + facing * 20.0
			Fx.burst(c, Color(0.9, 0.75, 0.5), 100, 0.45, 4)
			Fx.sparks(c, Color(0.7, 0.6, 0.45), 30, 200)
			Game.play("explosion", 0.1, -4)
			Game.shake(10.0)
			if player and not player.dead and player.global_position.distance_to(c) < 100.0:
				player.receive_hit({"damage": D["dmg"] * 1.3, "from": c, "knock": 420.0, "source": self})

func _cast_effect() -> void:
	match cur:
		"summon":
			summon_cd = 14.0
			Game.play("roar", 0.2, -8)
			for i in (3 if enraged else 2):
				var p := global_position + Vector2.from_angle(randf() * TAU) * 70.0
				Fx.burst(p, Color(0.8, 0.3, 0.3), 30, 0.4, 2)
				get_tree().current_scene.call_deferred("spawn_enemy", D["minion"], p, true)
		"bolts":
			var count := 5 if enraged else 3
			var base := (player.center() - (global_position + Vector2(0, -20))).angle()
			for i in count:
				var a := base + deg_to_rad(16.0) * (i - (count - 1) / 2.0)
				var p := ProjectileScript.new()
				p.setup("enemy", Vector2.from_angle(a), 210.0 if enraged else 175.0, 12.0, Color(0.9, 0.08, 0.2), 6.0)
				p.source = self
				p.life = 3.0
				p.global_position = global_position + Vector2(0, -20) + Vector2.from_angle(a) * 12.0
				get_tree().current_scene.add_child(p)
		"pistol":
			var shots := 3 if enraged else 2
			for i in shots:
				get_tree().create_timer(i * 0.22).timeout.connect(_pistol_shot)

func _pistol_shot() -> void:
	if dead or player == null:
		return
	var dir := (player.center() - center()).normalized().rotated(randf_range(-0.08, 0.08))
	var muzzle := center() + dir * 22.0
	Fx.glow(muzzle, Color(1, 0.8, 0.4), 40, 0.15)
	Fx.sparks(muzzle, Color(1, 0.9, 0.5), 6, 120)
	Game.play("explosion", 0.2, -10)
	Game.shake(2.0)
	var p := ProjectileScript.new()
	p.setup("enemy", dir, 380.0, 14.0, Color(1.0, 0.85, 0.4), 3.0)
	p.source = self
	p.life = 1.5
	p.global_position = muzzle
	get_tree().current_scene.add_child(p)

func _recover(time: float) -> void:
	bs = B.RECOVER
	t = 0.0
	think = time

func receive_hit(info: Dictionary) -> void:
	if bs == B.DORMANT:
		_engage()
	super.receive_hit(info)
	hp_changed.emit(max(hp, 0.0), max_hp)
	if not enraged and hp > 0.0 and hp < max_hp * 0.5:
		_enrage()

func _enrage() -> void:
	enraged = true
	aura.scale *= 1.3
	Fx.text(center(), "ENRAGED!", Color(1, 0.25, 0.25))
	Fx.burst(center(), Color(0.9, 0.15, 0.2), 90, 0.5, 4)
	Game.play("roar")
	Game.shake(8.0)

func on_stagger() -> void:
	telegraph(false)
	sprite.speed_scale = 1.0
	if bs in [B.WINDUP, B.STRIKE, B.CAST, B.CHARGE_WIND, B.CHARGING]:
		_recover(0.4)

func parried(by) -> void:
	super.parried(by)
	stagger_t = 1.6
	poise = max_poise * 0.4

func die() -> void:
	Game.play("roar", 0.0, 2)
	Game.play("explosion", 0.0, -6)
	if kind == "dracula":
		bats.amount = 80
		bats.restart()
	Fx.glow(center(), D["blood"], 220, 1.2)
	Fx.burst(center(), D["blood"].lightened(0.3), 140, 0.8, 5)
	Game.slowmo(1.0, 0.3)
	hp_changed.emit(0.0, max_hp)
	super.die()
	for m in get_tree().get_nodes_in_group("minion"):
		if is_instance_valid(m) and not m.dead:
			m.receive_hit({"damage": 999.0, "from": global_position, "knock": 300.0, "heavy": true})
	get_tree().current_scene.on_boss_killed(self)
