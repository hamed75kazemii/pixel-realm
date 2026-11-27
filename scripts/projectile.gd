extends Node2D
## Glowing projectile (fireball, Dracula's blood bolts). Hits by distance check.

var team := "player"
var vel := Vector2.ZERO
var damage := 10.0
var radius := 8.0
var color := Color.WHITE
var life := 2.5
var explode_radius := 0.0
var explode_damage := 0.0
var glow_sprite: Sprite2D
var trail: CPUParticles2D
var source: Node = null

func setup(t: String, dir: Vector2, speed: float, dmg: float, c: Color, r: float) -> void:
	team = t
	vel = dir.normalized() * speed
	damage = dmg
	color = c
	radius = r

func _ready() -> void:
	z_index = 30
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_sprite = Sprite2D.new()
	glow_sprite.texture = Game.glow_tex
	glow_sprite.modulate = color
	glow_sprite.scale = Vector2.ONE * (radius * 3.2 / 64.0)
	glow_sprite.material = add
	add_child(glow_sprite)
	var core := Sprite2D.new()
	core.texture = Game.glow_tex
	core.scale = Vector2.ONE * (radius * 1.2 / 64.0)
	core.material = add
	add_child(core)
	trail = CPUParticles2D.new()
	trail.amount = 24
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.direction = -vel.normalized()
	trail.spread = 25.0
	trail.initial_velocity_min = 10.0
	trail.initial_velocity_max = 30.0
	trail.gravity = Vector2.ZERO
	trail.scale_amount_min = 2.0
	trail.scale_amount_max = 3.5
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	trail.color_ramp = g
	trail.material = add
	add_child(trail)

func _physics_process(delta: float) -> void:
	position += vel * delta
	life -= delta
	glow_sprite.scale = Vector2.ONE * (radius * 3.2 / 64.0) * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.03))
	if life <= 0.0:
		_end()
		return
	var group := "enemy" if team == "player" else "player"
	for t in get_tree().get_nodes_in_group(group):
		if is_instance_valid(t) and not t.dead and t.visible and global_position.distance_to(t.center()) < radius + 10.0:
			_impact(t)
			return
	# breakables stop fireballs too
	if team == "player":
		for b in get_tree().get_nodes_in_group("breakable"):
			if is_instance_valid(b) and global_position.distance_to(b.center()) < radius + 10.0:
				_impact(b)
				return

func _impact(target: Node) -> void:
	if explode_radius > 0.0:
		Game.play("explosion")
		Game.shake(6.0)
		Fx.glow(global_position, color, explode_radius * 3.0, 0.45)
		Fx.burst(global_position, color, explode_radius, 0.35, 4)
		Fx.sparks(global_position, color, 26, 220)
		var group := "enemy" if team == "player" else "player"
		var hit_list: Array = get_tree().get_nodes_in_group(group) + get_tree().get_nodes_in_group("breakable")
		for t in hit_list:
			if is_instance_valid(t) and not t.get("dead") and global_position.distance_to(t.center()) < explode_radius + 10.0:
				t.receive_hit({"damage": explode_damage, "from": global_position, "knock": 340.0, "heavy": true, "source": source})
		Game.hitstop(0.08)
	else:
		target.receive_hit({"damage": damage, "from": global_position, "knock": 180.0, "heavy": false, "source": source})
		Fx.sparks(global_position, color, 10, 120)
	queue_free()

func _end() -> void:
	Fx.glow(global_position, color, radius * 4.0, 0.25)
	queue_free()
