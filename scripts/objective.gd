extends StaticBody2D
## Mission objects: Moonstone shrine (activate), villager (rescue),
## blood barrel / blood crystal (destroy).

var kind := "shrine"
var done := false
var dead := false
var hit_radius := 14.0
var hp := 30.0
var sprite: Node2D
var light: PointLight2D
var hint: Label
var player: Node2D

func setup(k: String) -> void:
	kind = k

func _ready() -> void:
	add_to_group("objective")
	var sh := Sprite2D.new()
	sh.texture = Game.shadow_tex
	sh.scale = Vector2(0.8, 0.35)
	add_child(sh)
	match kind:
		"shrine":
			var s := Sprite2D.new()
			s.texture = load("res://assets/world/rock_big2.png")
			s.offset = Vector2(0, -28)
			s.modulate = Color(0.55, 0.6, 0.75)
			sprite = s
			_solid(Vector2(40, 14))
			_hint("Relight")
		"villager":
			var a := AnimatedSprite2D.new()
			a.sprite_frames = LpcAnim.build("res://assets/characters/villager", {"walk": {"fps": 10, "loop": true, "from": 1}, "hurt": {"fps": 6}})
			a.offset = Vector2(0, -28)
			a.animation = "hurt_0"
			a.frame = 0
			sprite = a
			_hint("Rescue")
			var cry := create_tween().set_loops()
			cry.tween_interval(randf_range(2.0, 4.0))
			cry.tween_callback(func(): if not done: Fx.text(global_position + Vector2(0, -40), "Help!", Color(1, 0.95, 0.7)))
		"blood_barrel":
			var s := Sprite2D.new()
			var at := AtlasTexture.new()
			at.atlas = load("res://assets/world/barrel_sheet.png")
			at.region = Rect2(0, 0, 32, 48)
			s.texture = at
			s.offset = Vector2(0, -21)
			s.modulate = Color(1.0, 0.45, 0.45)
			s.scale = Vector2(1.25, 1.25)
			sprite = s
			add_to_group("hittable")
			hp = 30.0
			_solid(Vector2(26, 12))
		"crystal":
			var s := Sprite2D.new()
			s.texture = load("res://assets/fx/crystal.png")
			s.offset = Vector2(0, -20)
			s.scale = Vector2(1.3, 1.3)
			sprite = s
			add_to_group("hittable")
			hp = 45.0
			hit_radius = 18.0
			_solid(Vector2(26, 12))
	add_child(sprite)
	light = PointLight2D.new()
	light.texture = Game.glow_tex
	light.texture_scale = 2.5
	light.energy = 0.0 if kind == "shrine" else 0.6
	light.color = Color(1, 0.15, 0.2) if kind in ["blood_barrel", "crystal"] else Color(0.5, 0.75, 1.0)
	light.position = Vector2(0, -20)
	add_child(light)
	if kind in ["blood_barrel", "crystal"]:
		var tw := create_tween().set_loops()
		tw.tween_property(light, "energy", 0.3, 0.6)
		tw.tween_property(light, "energy", 0.8, 0.6)

func _solid(size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	shape.shape = r
	shape.position = Vector2(0, -size.y / 2.0)
	add_child(shape)

func _hint(text: String) -> void:
	hint = Label.new()
	var ls := LabelSettings.new()
	ls.font_size = 9
	ls.outline_size = 4
	ls.outline_color = Color.BLACK
	hint.label_settings = ls
	hint.position = Vector2(-22, -66)
	hint.visible = false
	hint.set_meta("text", text)
	add_child(hint)

func center() -> Vector2:
	return global_position + Vector2(0, -16)

func _process(_delta: float) -> void:
	if done or hint == null:
		return
	if player == null:
		var ps := get_tree().get_nodes_in_group("player")
		if ps.is_empty():
			return
		player = ps[0]
	var near := global_position.distance_to(player.global_position) < 44.0
	hint.visible = near
	hint.text = "%s [%s]" % [hint.get_meta("text"), Game.prompt("interact")]
	if near and (Input.is_action_just_pressed("interact") or (kind == "villager" and global_position.distance_to(player.global_position) < 26.0)):
		_complete()

func receive_hit(info: Dictionary) -> void:
	if done:
		return
	if kind == "shrine":
		_complete()
		return
	if kind == "villager":
		return
	hp -= info["damage"]
	Game.play("hit", 0.15, -4)
	Fx.sparks(center(), Color(1, 0.2, 0.3), 8, 120)
	var tw := create_tween()
	tw.tween_property(sprite, "position:x", 2.0, 0.04)
	tw.tween_property(sprite, "position:x", 0.0, 0.05)
	if hp <= 0.0:
		_complete()

func _complete() -> void:
	if done:
		return
	done = true
	remove_from_group("objective")
	remove_from_group("hittable")
	if hint:
		hint.visible = false
	var main := get_tree().current_scene
	match kind:
		"shrine":
			Game.play("frost")
			light.energy = 1.4
			light.texture_scale = 4.0
			sprite.modulate = Color(0.8, 1.2, 1.6)
			Fx.burst(center(), Color(0.6, 0.85, 1.0), 60, 0.6, 3)
			Fx.sparks(center(), Color(0.7, 0.9, 1.0), 24, 140)
			Fx.text(center(), "Moonstone lit", Color(0.7, 0.9, 1.0))
		"villager":
			Game.play("heal", 0.1, -6)
			Fx.text(center(), "Thank you!", Color(0.7, 1, 0.7))
			var a: AnimatedSprite2D = sprite
			var away := (global_position - player.global_position).normalized()
			a.play("walk_%d" % (3 if away.x > 0 else 1))
			collision_layer = 0
			var tw := create_tween()
			tw.tween_property(self, "position", position + away * 160.0, 2.0)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 2.0)
			tw.tween_callback(queue_free)
			main.spawn_pickup("potion_heal", global_position, true)
		"blood_barrel", "crystal":
			Game.play("explosion")
			Game.shake(7.0)
			Fx.glow(center(), Color(1, 0.2, 0.25), 160, 0.6)
			Fx.blood_spray(center(), Vector2.UP, Color(0.75, 0.05, 0.1), 30, 220)
			for i in 4:
				Fx.splat(global_position + Vector2(randf_range(-30, 30), randf_range(-10, 14)), Color(0.7, 0.04, 0.08), i == 0)
			Fx.gibs(center(), global_position.y, Color(0.6, 0.05, 0.1) if kind == "blood_barrel" else Color(0.9, 0.2, 0.3), 6)
			for e in get_tree().get_nodes_in_group("enemy"):
				if is_instance_valid(e) and not e.dead and e.global_position.distance_to(global_position) < 60.0:
					e.receive_hit({"damage": 20.0, "from": global_position, "knock": 300.0, "heavy": true})
			queue_free()
	main.on_objective_progress()
