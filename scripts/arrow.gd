extends Node2D
## Arrow (hero's bow and skeleton archers). Pierce = passes through enemies.

const TEX := preload("res://assets/fx/arrow.png")

var team := "player"
var vel := Vector2.ZERO
var damage := 7.0
var pierce := false
var life := 1.6
var source: Node = null
var hit := {}
var sprite: Sprite2D
var trail_t := 0.0

func setup(t: String, dir: Vector2, speed: float, dmg: float, piercing: bool) -> void:
	team = t
	vel = dir.normalized() * speed
	damage = dmg
	pierce = piercing

func _ready() -> void:
	z_index = 30
	sprite = Sprite2D.new()
	sprite.texture = TEX
	sprite.rotation = vel.angle()
	if pierce:
		sprite.modulate = Color(1.6, 1.4, 0.8)
	add_child(sprite)

func _physics_process(delta: float) -> void:
	position += vel * delta
	life -= delta
	if pierce:
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.02
			Fx.glow(global_position, Color(1, 0.85, 0.4), 10, 0.15)
	if life <= 0.0:
		_stick()
		return
	var targets: Array
	if team == "player":
		targets = get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("breakable")
	else:
		targets = get_tree().get_nodes_in_group("player")
	for t in targets:
		if not is_instance_valid(t) or hit.has(t) or t.get("dead") or not t.visible:
			continue
		var r: float = 12.0 if t.get("hit_radius") == null else t.hit_radius
		if global_position.distance_to(t.center()) < r:
			hit[t] = true
			t.receive_hit({"damage": damage, "from": global_position - vel.normalized() * 20.0, "knock": 160.0 if not pierce else 260.0, "heavy": pierce, "source": source})
			Game.play("arrow_hit", 0.15, -4)
			if not pierce:
				queue_free()
				return

func _stick() -> void:
	set_physics_process(false)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)
