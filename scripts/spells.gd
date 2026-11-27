class_name Spells
## Potion magic. Each potion is consumed to cast one spell.

const ProjectileScript := preload("res://scripts/projectile.gd")

static func color(id: String) -> Color:
	match id:
		"potion_fire": return Color(1.0, 0.55, 0.2)
		"potion_frost": return Color(0.5, 0.8, 1.0)
		"potion_storm": return Color(1.0, 0.95, 0.4)
		"potion_heal": return Color(0.45, 1.0, 0.5)
	return Color.WHITE

static func cast(id: String, caster: Actor) -> void:
	match id:
		"potion_fire": fireball(caster)
		"potion_frost": frost_nova(caster)
		"potion_storm": chain_lightning(caster)
		"potion_heal": heal(caster)

static func enemies() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_nodes_in_group("enemy").filter(func(e): return is_instance_valid(e) and not e.dead and e.visible)

## Fireball: flies straight, explodes on impact (area damage + big knockback).
static func fireball(caster: Actor) -> void:
	Game.play("fire_cast")
	var p := ProjectileScript.new()
	p.setup("player", caster.facing, 270.0, 0.0, Color(1.0, 0.5, 0.15), 9.0)
	p.explode_radius = 52.0
	p.explode_damage = 26.0
	p.source = caster
	p.global_position = caster.global_position + Vector2(0, -18) + caster.facing * 14.0
	Fx.layer().add_child(p)

## Frost Nova: damages and freezes every enemy around you.
static func frost_nova(caster: Actor) -> void:
	Game.play("frost")
	var c := caster.global_position + Vector2(0, -8)
	Fx.burst(c, Color(0.6, 0.9, 1.0), 110, 0.45, 4)
	Fx.burst(c, Color(1, 1, 1), 80, 0.35, 2)
	Fx.glow(c, Color(0.35, 0.6, 0.9), 150, 0.5)
	Fx.sparks(c, Color(0.75, 0.95, 1.0), 30, 200)
	for e in enemies():
		if e.global_position.distance_to(caster.global_position) < 115.0:
			e.receive_hit({"damage": 8.0, "from": caster.global_position, "knock": 120.0, "heavy": false, "source": caster})
			e.freeze(3.0)
	Game.shake(3.0)

## Chain Lightning: jumps between up to 5 enemies.
static func chain_lightning(caster: Actor) -> void:
	Game.play("lightning")
	var from := caster.center()
	var hit: Array = []
	var pool := enemies()
	for i in 5:
		var best = null
		var best_d := 230.0 if i == 0 else 150.0
		for e in pool:
			if hit.has(e):
				continue
			var d := from.distance_to(e.center())
			if d < best_d:
				best_d = d
				best = e
		if best == null:
			break
		Fx.bolt(from, best.center(), Color(1.0, 0.95, 0.45))
		Fx.glow(best.center(), Color(1, 1, 0.6), 50, 0.3)
		best.receive_hit({"damage": 22.0, "from": from, "knock": 60.0, "heavy": false, "source": caster, "stun": 0.5})
		hit.append(best)
		from = best.center()
	if hit.is_empty():
		var end := caster.center() + caster.facing * 120.0
		Fx.bolt(caster.center(), end, Color(1.0, 0.95, 0.45))
	Game.shake(4.0)

static func heal(caster: Actor) -> void:
	Game.play("heal")
	caster.heal_hp(45.0)
	Fx.glow(caster.center(), Color(0.4, 1.0, 0.5), 90, 0.8)
	Fx.sparks(caster.center(), Color(0.6, 1.0, 0.6), 20, 90)
	Fx.burst(caster.global_position, Color(0.5, 1, 0.6), 40, 0.5, 2)
