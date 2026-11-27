extends Enemy
## Data-driven regular enemy. Melee types chase + telegraphed strike; archers keep their
## distance and shoot. Stats come from TYPES.

enum G { WANDER, CHASE, WINDUP, ATTACK, RECOVER }
const ArrowScript := preload("res://scripts/arrow.gd")

const TYPES := {
	"zombie":          {"hp": 34.0, "poise": 10.0, "speed": 36.0, "dmg": 14.0, "reach": 40.0, "anim": "slash", "hit": 3, "windup": 0.5, "blood": Color(0.72, 0.08, 0.06), "groan": true},
	"goblin":          {"hp": 24.0, "poise": 6.0, "speed": 70.0, "dmg": 9.0, "reach": 34.0, "anim": "slash", "hit": 3, "windup": 0.32, "blood": Color(0.35, 0.55, 0.1)},
	"wolfman":         {"hp": 40.0, "poise": 12.0, "speed": 78.0, "dmg": 13.0, "reach": 38.0, "anim": "slash", "hit": 3, "windup": 0.35, "blood": Color(0.7, 0.05, 0.05)},
	"skeleton_archer": {"hp": 26.0, "poise": 6.0, "speed": 40.0, "dmg": 10.0, "reach": 190.0, "anim": "shoot", "hit": 9, "windup": 0.0, "blood": Color(0.85, 0.85, 0.8), "ranged": true},
	"bandit":          {"hp": 32.0, "poise": 8.0, "speed": 66.0, "dmg": 11.0, "reach": 36.0, "anim": "slash", "hit": 3, "windup": 0.34, "blood": Color(0.7, 0.05, 0.05)},
	"skeleton":        {"hp": 30.0, "poise": 9.0, "speed": 50.0, "dmg": 12.0, "reach": 44.0, "anim": "slash", "hit": 3, "windup": 0.42, "blood": Color(0.85, 0.85, 0.8)},
	"pirate":          {"hp": 36.0, "poise": 10.0, "speed": 62.0, "dmg": 13.0, "reach": 46.0, "anim": "slash", "hit": 3, "windup": 0.38, "blood": Color(0.7, 0.05, 0.05)},
	"skeleton_pirate": {"hp": 28.0, "poise": 8.0, "speed": 58.0, "dmg": 11.0, "reach": 36.0, "anim": "slash", "hit": 3, "windup": 0.36, "blood": Color(0.85, 0.85, 0.8)},
}

var kind := "zombie"
var T: Dictionary
var gs := G.WANDER
var t := 0.0
var wander_dir := Vector2.ZERO
var groan_t := 3.0
var struck := false
var speed := 40.0
var strafe := 1.0

func setup(k: String) -> void:
	kind = k

func _ready() -> void:
	T = TYPES[kind]
	var anims := {"walk": {"fps": 7.0 + T["speed"] / 12.0, "loop": true, "from": 1},
		T["anim"]: {"fps": 22 if T.get("ranged") else 13},
		"hurt": {"fps": 8}}
	init_enemy(LpcAnim.build("res://assets/characters/" + kind, anims), T["hp"], T["poise"])
	blood = T["blood"]
	speed = T["speed"] * randf_range(0.88, 1.12)
	loot = [["coin", 1.0, 1, 3], ["potion_fire", 0.1, 1, 1], ["potion_frost", 0.08, 1, 1], ["potion_storm", 0.07, 1, 1], ["potion_heal", 0.12, 1, 1]]
	set_facing(Vector2.from_angle(randf() * TAU))
	play("walk")
	sprite.frame = randi() % 8
	strafe = 1.0 if randf() < 0.5 else -1.0

func _physics_process(delta: float) -> void:
	if dead:
		velocity = knock
		apply_knock(delta)
		move_and_slide()
		return
	if tick_status(delta):
		move_physics(Vector2.ZERO, delta, 900.0)
		return
	t += delta
	var d := dist_to_player()
	var to := (player.global_position - global_position) if player else Vector2.ZERO
	match gs:
		G.WANDER:
			if t > 2.0:
				t = 0.0
				wander_dir = Vector2.ZERO if randf() < 0.4 else Vector2.from_angle(randf() * TAU)
			if wander_dir != Vector2.ZERO:
				set_facing(wander_dir)
				play("walk")
			else:
				sprite.pause()
			move_physics(wander_dir * speed * 0.45, delta)
			if d < 240.0 and not player.dead:
				_aggro()
		G.CHASE:
			if player.dead or d > 460.0:
				gs = G.WANDER
				return
			set_facing(to)
			play("walk")
			var want := to.normalized()
			if T.get("ranged"):
				want = to.normalized() * (1.0 if d > 170.0 else (-1.0 if d < 110.0 else 0.0)) + to.normalized().orthogonal() * strafe * 0.7
			move_physics(want.normalized() * speed * (1.0 if T.get("ranged") else 1.25), delta)
			if T.get("groan"):
				groan_t -= delta
				if groan_t <= 0.0:
					_groan()
			if d < T["reach"] and t > 0.4:
				_windup()
		G.WINDUP:
			move_physics(Vector2.ZERO, delta, 900.0)
			if t >= T["windup"]:
				gs = G.ATTACK
				t = 0.0
				struck = false
				sprite.play()
				if not T.get("ranged"):
					velocity += facing * 140.0
		G.ATTACK:
			move_physics(Vector2.ZERO, delta, 500.0)
			if not struck and sprite.frame >= T["hit"]:
				struck = true
				if T.get("ranged"):
					_shoot()
				else:
					strike(T["reach"] + 8.0, 130.0, T["dmg"], 230.0)
			if not sprite.is_playing():
				gs = G.RECOVER
				t = 0.0
		G.RECOVER:
			move_physics(Vector2.ZERO, delta, 900.0)
			play("walk")
			sprite.pause()
			if t >= (0.9 if T.get("ranged") else 0.6):
				gs = G.CHASE
				t = 0.0
				strafe = -strafe if randf() < 0.4 else strafe

func _aggro() -> void:
	gs = G.CHASE
	t = 0.0
	if T.get("groan"):
		_groan()

func _windup() -> void:
	gs = G.WINDUP
	t = 0.0
	set_facing(player.global_position - global_position)
	play(T["anim"], true)
	if not T.get("ranged"):
		sprite.pause()
		sprite.frame = 1
		telegraph(true)

func _shoot() -> void:
	var a := ArrowScript.new()
	var dir := (player.center() - (global_position + Vector2(0, -20))).normalized()
	a.setup("enemy", dir, 300.0, T["dmg"], false)
	a.source = self
	a.global_position = global_position + Vector2(0, -20) + dir * 12.0
	get_tree().current_scene.add_child(a)
	Game.play("bow", 0.15, -8)

func _groan() -> void:
	groan_t = randf_range(3.5, 7.0)
	var d := dist_to_player()
	if d < 320.0:
		Game.play("zombie_groan", 0.2, lerp(-6.0, -22.0, d / 320.0))

func on_stagger() -> void:
	if gs == G.WINDUP or gs == G.ATTACK:
		telegraph(false)
		gs = G.RECOVER
		t = 0.0

func on_hit(_info: Dictionary) -> void:
	if gs == G.WANDER:
		_aggro()

func die() -> void:
	if kind == "zombie":
		Game.play("zombie_die", 0.15, -4)
	super.die()
	get_tree().current_scene.on_enemy_killed(self)
