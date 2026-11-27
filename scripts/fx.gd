class_name Fx
## One-shot visual effects: damage numbers, sparks, rings, afterimages, bolts.

static func layer() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene

static func number(pos: Vector2, value: float, color: Color = Color.WHITE, big: bool = false) -> void:
	var l := Label.new()
	l.text = str(int(round(value)))
	var ls := LabelSettings.new()
	ls.font_size = 14 if big else 10
	ls.font_color = color
	ls.outline_size = 4
	ls.outline_color = Color(0.05, 0.03, 0.08)
	l.label_settings = ls
	l.position = pos + Vector2(randf_range(-8, 2), -10)
	l.z_index = 100
	layer().add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - (22 if big else 16), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.3)
	tw.tween_callback(l.queue_free)

static func text(pos: Vector2, s: String, color: Color) -> void:
	var l := Label.new()
	l.text = s
	var ls := LabelSettings.new()
	ls.font_size = 11
	ls.font_color = color
	ls.outline_size = 4
	ls.outline_color = Color(0.05, 0.03, 0.08)
	l.label_settings = ls
	l.position = pos + Vector2(-20, -16)
	l.z_index = 100
	layer().add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 18, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.45)
	tw.tween_callback(l.queue_free)

static func sparks(pos: Vector2, color: Color, amount: int = 10, speed: float = 120.0) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.z_index = 50
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.35
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color = color
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color.r, color.g, color.b, 0))
	p.color_ramp = g
	layer().add_child(p)
	p.emitting = true
	p.get_tree().create_timer(0.8).timeout.connect(p.queue_free)

static func burst(pos: Vector2, color: Color, radius: float, duration: float = 0.35, width: float = 3.0) -> void:
	var ring := Line2D.new()
	ring.width = width
	ring.default_color = color
	ring.z_index = 40
	ring.position = pos
	layer().add_child(ring)
	var tw := ring.create_tween()
	tw.tween_method(func(r: float): _ring_points(ring, r), 4.0, radius, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, duration)
	tw.tween_callback(ring.queue_free)

static func _ring_points(ring: Line2D, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		pts.append(Vector2(cos(a) * r, sin(a) * r * 0.6))
	ring.points = pts

static func glow(pos: Vector2, color: Color, size: float, duration: float) -> void:
	var s := Sprite2D.new()
	s.texture = Game.glow_tex
	s.modulate = color
	s.position = pos
	s.scale = Vector2(size / 64.0, size / 64.0)
	s.z_index = 45
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	layer().add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, duration)
	tw.tween_callback(s.queue_free)

static func afterimage(actor: Actor, color: Color) -> void:
	var tex := actor.sprite.sprite_frames.get_frame_texture(actor.sprite.animation, actor.sprite.frame)
	var s := Sprite2D.new()
	s.texture = tex
	s.offset = actor.sprite.offset
	s.global_position = actor.global_position
	s.modulate = color
	s.z_index = -1
	layer().add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.25)
	tw.tween_callback(s.queue_free)

static func bolt(a: Vector2, b: Vector2, color: Color) -> void:
	var line := Line2D.new()
	line.width = 2.5
	line.default_color = color
	line.z_index = 60
	var pts := PackedVector2Array([a])
	var steps := 7
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / steps)
		p += (b - a).orthogonal().normalized() * randf_range(-9, 9)
		pts.append(p)
	pts.append(b)
	line.points = pts
	layer().add_child(line)
	var core := line.duplicate() as Line2D
	core.width = 1.0
	core.default_color = Color.WHITE
	layer().add_child(core)
	for l in [line, core]:
		var tw: Tween = l.create_tween()
		tw.tween_property(l, "modulate:a", 0.0, 0.3)
		tw.tween_callback(l.queue_free)

# ------------------------------------------------------------------ gore

const SPLATS := [preload("res://assets/fx/splat0.png"), preload("res://assets/fx/splat1.png"), preload("res://assets/fx/splat2.png"), preload("res://assets/fx/splat3.png")]
const POOL := preload("res://assets/fx/pool.png")
const GIBS := [preload("res://assets/fx/gib0.png"), preload("res://assets/fx/gib1.png"), preload("res://assets/fx/gib2.png")]
static var decals: Array = []

## Directional blood spray flying away from the hit.
static func blood_spray(pos: Vector2, dir: Vector2, color: Color, amount: int = 12, speed: float = 160.0) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.z_index = 55
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.45
	p.direction = dir
	p.spread = 32.0
	p.gravity = Vector2(0, 420)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.6
	var g := Gradient.new()
	g.set_color(0, color.lightened(0.15))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	layer().add_child(p)
	p.emitting = true
	p.get_tree().create_timer(0.9).timeout.connect(p.queue_free)

## Blood stain on the ground that stays for a while.
static func splat(ground: Vector2, color: Color, big: bool = false) -> void:
	var s := Sprite2D.new()
	s.texture = POOL if big else SPLATS.pick_random()
	s.modulate = color
	s.position = ground
	s.flip_h = randf() < 0.5
	s.flip_v = randf() < 0.5
	s.z_index = -15
	layer().add_child(s)
	if big:
		s.scale = Vector2(0.2, 0.2)
		var grow := s.create_tween()
		grow.tween_property(s, "scale", Vector2.ONE, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var tw := s.create_tween()
	tw.tween_interval(30.0)
	tw.tween_property(s, "modulate:a", 0.0, 4.0)
	tw.tween_callback(s.queue_free)
	decals.append(s)
	while decals.size() > 160:
		var old = decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()

## Chunks that fly up, bounce on the ground and stay.
static func gibs(pos: Vector2, ground_y: float, color: Color, n: int) -> void:
	for i in n:
		var s := Sprite2D.new()
		s.texture = GIBS.pick_random()
		s.modulate = color.darkened(randf() * 0.3)
		s.position = pos
		s.z_index = 56
		layer().add_child(s)
		var land := Vector2(pos.x + randf_range(-34, 34), ground_y + randf_range(-10, 12))
		var peak := (pos + land) / 2.0 + Vector2(0, -randf_range(18, 38))
		var t := randf_range(0.35, 0.55)
		var tw := s.create_tween()
		tw.tween_method(func(k: float): s.position = pos.lerp(peak, k).lerp(peak.lerp(land, k), k), 0.0, 1.0, t)
		tw.parallel().tween_property(s, "rotation", randf_range(-8, 8), t)
		tw.tween_callback(func(): s.z_index = -14; splat(land, color))
		tw.tween_property(s, "position:y", land.y - 3, 0.08)
		tw.tween_property(s, "position:y", land.y, 0.08)
		tw.tween_interval(25.0)
		tw.tween_property(s, "modulate:a", 0.0, 3.0)
		tw.tween_callback(s.queue_free)
