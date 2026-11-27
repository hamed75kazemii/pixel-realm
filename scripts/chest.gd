extends StaticBody2D
## Treasure chest. Walk up and press E (or hit it) to open.

const SHEET := preload("res://assets/world/chest_sheet.png")

var opened := false
var dead := false
var hit_radius := 12.0
var sprite: Sprite2D
var hint: Label
var player: Node2D
var contents: Array = []

func setup(items: Array) -> void:
	contents = items

func _ready() -> void:
	add_to_group("hittable")
	var sh := Sprite2D.new()
	sh.texture = Game.shadow_tex
	sh.scale = Vector2(0.75, 0.3)
	add_child(sh)
	sprite = Sprite2D.new()
	sprite.texture = _frame(0)
	sprite.offset = Vector2(0, -13)
	add_child(sprite)
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(26, 12)
	shape.shape = r
	shape.position = Vector2(0, -5)
	add_child(shape)
	hint = Label.new()
	hint.text = "E"
	var ls := LabelSettings.new()
	ls.font_size = 10
	ls.outline_size = 4
	ls.outline_color = Color(0, 0, 0)
	hint.label_settings = ls
	hint.position = Vector2(-4, -44)
	hint.visible = false
	add_child(hint)

func _frame(row: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = SHEET
	a.region = Rect2(0, row * 32, 32, 32)
	return a

func center() -> Vector2:
	return global_position + Vector2(0, -10)

func _process(_delta: float) -> void:
	if opened:
		return
	if player == null:
		var ps := get_tree().get_nodes_in_group("player")
		if ps.is_empty():
			return
		player = ps[0]
	var near := global_position.distance_to(player.global_position) < 40.0
	hint.visible = near
	if near and Input.is_action_just_pressed("interact"):
		open()

func receive_hit(_info: Dictionary) -> void:
	open()

func open() -> void:
	if opened:
		return
	opened = true
	remove_from_group("hittable")
	hint.visible = false
	sprite.texture = _frame(2)
	Game.play("chest")
	Fx.glow(center(), Color(1, 0.85, 0.4), 80, 0.6)
	var main := get_tree().current_scene
	for id in contents:
		main.spawn_pickup(id, global_position + Vector2(0, 8), true)
