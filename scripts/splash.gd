extends Node2D
## Splash screen: blood-red moon rises, title slashes in, then the main menu.

var t := 0.0
var done := false
var title: Label
var sub: Label
var moon: Sprite2D
var slash: Line2D

func _ready() -> void:
	var bg := ColorRect.new()
	bg.size = Vector2(640, 360)
	bg.color = Color(0.02, 0.01, 0.03)
	add_child(bg)
	moon = Sprite2D.new()
	moon.texture = Game.glow_tex
	moon.position = Vector2(320, 260)
	moon.scale = Vector2(5, 5)
	moon.modulate = Color(0.85, 0.1, 0.18, 0.0)
	add_child(moon)
	var bats := CPUParticles2D.new()
	bats.amount = 30
	bats.lifetime = 3.0
	bats.position = Vector2(320, 200)
	bats.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	bats.emission_sphere_radius = 40.0
	bats.direction = Vector2(0, -1)
	bats.spread = 70.0
	bats.gravity = Vector2(0, -20)
	bats.initial_velocity_min = 30.0
	bats.initial_velocity_max = 80.0
	bats.scale_amount_min = 2.0
	bats.scale_amount_max = 3.5
	bats.color = Color(0.08, 0.02, 0.06)
	add_child(bats)
	var layer := CanvasLayer.new()
	add_child(layer)
	title = UI.label("PIXEL REALM", 40, UI.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(640, 50)
	title.position = Vector2(0, 130)
	title.modulate.a = 0.0
	layer.add_child(title)
	sub = UI.label("CURSE OF THE CRIMSON COUNT", 12, Color(0.9, 0.45, 0.45))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(640, 20)
	sub.position = Vector2(0, 182)
	sub.modulate.a = 0.0
	layer.add_child(sub)
	var credit := UI.label("made with Godot  ·  art by the LPC community", 8, Color(0.5, 0.45, 0.55))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit.size = Vector2(640, 14)
	credit.position = Vector2(0, 335)
	layer.add_child(credit)
	slash = Line2D.new()
	slash.width = 3.0
	slash.default_color = Color(1, 0.95, 0.8)
	slash.points = PackedVector2Array([Vector2(120, 170), Vector2(120, 170)])
	slash.modulate.a = 0.0
	layer.add_child(slash)

	var tw := create_tween()
	tw.tween_property(moon, "modulate:a", 0.7, 1.2)
	tw.parallel().tween_property(moon, "position:y", 160.0, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func(): Game.play("swing_heavy", 0.0); slash.modulate.a = 1.0)
	tw.tween_method(func(x): slash.points = PackedVector2Array([Vector2(120, 172), Vector2(x, 160)]), 120.0, 520.0, 0.18)
	tw.tween_callback(func(): Game.play("hit_heavy", 0.0); title.modulate.a = 1.0; title.scale = Vector2(1.06, 1.06))
	tw.tween_property(slash, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(sub, "modulate:a", 1.0, 0.8)
	tw.tween_interval(1.6)
	tw.tween_callback(_go)

func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch):
		_go()

func _go() -> void:
	if done:
		return
	done = true
	Game.goto("res://scenes/menu.tscn")
