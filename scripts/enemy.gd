class_name Enemy
extends Actor
## Shared monster logic: poise & stagger, freeze, hit reactions, telegraphed melee, loot.

var player: Actor
var max_poise := 10.0
var poise := 10.0
var stagger_t := 0.0
var frozen_t := 0.0
var stun_t := 0.0
var hit_radius := 12.0
var blood := Color(0.75, 0.1, 0.1)
var loot: Array = []           # [[id, chance, min, max], ...]
var knock_resist := 1.0
var show_bar := true
var bar_root: Node2D
var bar_fill: ColorRect
var bar_lag: ColorRect
var bar_timer := 0.0

func init_enemy(frames: SpriteFrames, health: float, poise_value: float) -> void:
	add_to_group("enemy")
	add_to_group("hittable")
	max_hp = health
	hp = health
	max_poise = poise_value
	poise = poise_value
	body_height = 34.0
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	setup_sprite(frames)
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 8
	shape.shape = c
	shape.position = Vector2(0, -4)
	add_child(shape)
	_make_bar()

func _make_bar() -> void:
	bar_root = Node2D.new()
	bar_root.position = Vector2(-13, -54)
	bar_root.z_index = 70
	bar_root.modulate.a = 0.0
	add_child(bar_root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.02, 0.05, 0.85)
	bg.size = Vector2(26, 4)
	bar_root.add_child(bg)
	bar_lag = ColorRect.new()
	bar_lag.color = Color(1, 0.95, 0.8)
	bar_lag.position = Vector2(1, 1)
	bar_lag.size = Vector2(24, 2)
	bar_root.add_child(bar_lag)
	bar_fill = ColorRect.new()
	bar_fill.color = Color(0.85, 0.15, 0.15)
	bar_fill.position = Vector2(1, 1)
	bar_fill.size = Vector2(24, 2)
	bar_root.add_child(bar_fill)

func _process(delta: float) -> void:
	if bar_root == null:
		return
	bar_lag.size.x = move_toward(bar_lag.size.x, bar_fill.size.x, 30.0 * delta)
	if bar_timer > 0.0:
		bar_timer -= delta
		bar_root.modulate.a = 1.0
	else:
		bar_root.modulate.a = move_toward(bar_root.modulate.a, 0.0, 2.0 * delta)

func can_act() -> bool:
	return not dead and stagger_t <= 0.0 and frozen_t <= 0.0 and stun_t <= 0.0

## Returns true while the enemy is busy being staggered / frozen / stunned.
func tick_status(delta: float) -> bool:
	if frozen_t > 0.0:
		frozen_t -= delta
		sprite.pause()
		sprite.modulate = Color(0.55, 0.85, 1.4)
		if frozen_t <= 0.0:
			sprite.modulate = base_modulate()
			sprite.play()
	stagger_t = max(0.0, stagger_t - delta)
	stun_t = max(0.0, stun_t - delta)
	poise = min(max_poise, poise + max_poise * 0.15 * delta)
	return not can_act()

func base_modulate() -> Color:
	return Color(0.55, 0.85, 1.4) if frozen_t > 0.0 else Color.WHITE

func receive_hit(info: Dictionary) -> void:
	if dead:
		return
	var dmg: float = info["damage"]
	var heavy: bool = info.get("heavy", false)
	hp -= dmg
	Fx.number(center(), dmg, Color(1, 0.85, 0.3) if heavy else Color.WHITE, heavy)
	flash()
	Game.play("hit_heavy" if heavy else "hit", 0.12)
	var hit_dir: Vector2 = (global_position - info["from"]).normalized()
	Fx.sparks(center(), Color(1, 0.95, 0.8), 4 if heavy else 2, 120)
	Fx.blood_spray(center(), hit_dir, blood, 18 if heavy else 10, 200.0 if heavy else 150.0)
	if randf() < 0.75:
		Fx.splat(global_position + hit_dir * randf_range(8, 22) + Vector2(0, randf_range(-3, 5)), blood)
	if heavy:
		Fx.splat(global_position + hit_dir * randf_range(20, 34), blood)
	if show_bar:
		bar_fill.size.x = 24.0 * max(hp, 0.0) / max_hp
		bar_timer = 3.0
	knock = hit_dir * info.get("knock", 150.0) * knock_resist
	poise -= dmg * (2.2 if heavy else 1.0)
	if info.has("stun"):
		stun_t = max(stun_t, info["stun"])
	if hp <= 0.0:
		die()
		return
	if poise <= 0.0:
		poise = max_poise
		stagger(0.7 if heavy else 0.5)
	on_hit(info)

func stagger(t: float) -> void:
	stagger_t = max(stagger_t, t)
	sprite.pause()
	on_stagger()

func parried(_by) -> void:
	stagger(1.4)
	knock = (global_position - player.global_position).normalized() * 160.0
	Fx.text(center(), "STAGGERED", Color(1, 0.8, 0.3))

func freeze(t: float) -> void:
	frozen_t = max(frozen_t, t)
	on_stagger()

func on_hit(_info: Dictionary) -> void:
	pass

func on_stagger() -> void:
	pass

## Melee strike in a cone in front of the enemy.
func strike(reach: float, arc_deg: float, damage: float, knock_force: float) -> void:
	if player == null or player.dead:
		return
	var to := player.global_position - global_position
	if to.length() <= reach and (to.length() < 10.0 or abs(facing.angle_to(to)) <= deg_to_rad(arc_deg) / 2.0):
		player.receive_hit({"damage": damage, "from": global_position, "knock": knock_force, "source": self})

func telegraph(on: bool) -> void:
	if on:
		var tw := create_tween().set_loops(3)
		tw.tween_property(sprite, "modulate", Color(2.2, 0.7, 0.7), 0.08)
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.08)
	else:
		sprite.modulate = base_modulate()

func die() -> void:
	dead = true
	hp = 0.0
	remove_from_group("hittable")
	collision_layer = 0
	collision_mask = 1
	velocity = Vector2.ZERO
	knock *= 1.6
	if bar_root:
		bar_fill.size.x = 0.0
		bar_timer = 0.6
	# death: white flash → fall over → blood burst & gibs → pool spreads → body darkens and sinks
	sprite.modulate = Color(4, 4, 4)
	dir = 0
	sprite.play("hurt_0")
	Game.hitstop(0.09)
	Game.shake(4.0)
	var dirv := knock.normalized() if knock.length() > 1.0 else Vector2.DOWN
	Fx.blood_spray(center(), dirv, blood, 26, 230.0)
	Fx.blood_spray(center(), Vector2.UP, blood, 14, 160.0)
	Fx.gibs(center(), global_position.y, blood, randi_range(4, 7))
	_drop_loot()
	died.emit(self)
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(1, 1, 1), 0.12)
	tw.tween_interval(0.45)
	tw.tween_callback(func(): Fx.splat(global_position + Vector2(0, -2), blood, true))
	tw.tween_property(sprite, "modulate", Color(0.55, 0.5, 0.5), 0.8)
	tw.tween_interval(0.6)
	tw.tween_property(sprite, "position:y", 6.0, 1.0)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 1.0)
	tw.tween_callback(queue_free)

func _drop_loot() -> void:
	var main := get_tree().current_scene
	for entry in loot:
		if randf() < entry[1]:
			for i in randi_range(entry[2], entry[3]):
				main.spawn_pickup(entry[0], global_position, true)

func dist_to_player() -> float:
	return INF if player == null else global_position.distance_to(player.global_position)

func move_physics(desired: Vector2, delta: float, accel: float = 600.0) -> void:
	var base := velocity - knock
	base = base.move_toward(desired, accel * delta)
	velocity = base + knock
	apply_knock(delta)
	move_and_slide()
