extends Node3D

const ARENA := 44.0
const START_ZOMBIES := 5
const MAX_ZOMBIES := 24
const PLAYER_SPEED := 6.0
const ZOMBIE_SPEED := 2.0
const FIRE_INTERVAL := 0.32
const FIRE_RANGE := 19.0

var player: CharacterBody3D
var camera: Camera3D
var zombies: Array[CharacterBody3D] = []
var move_dir := Vector2.ZERO
var firing := false
var fire_timer := 0.0
var spawn_timer := 0.0
var attack_timer := 0.0
var hp := 100
var kills := 0
var wave := 1
var game_over := false
var hud: Label
var health_label: Label
var message: Label
var restart_button: Button
var ui: CanvasLayer

func _ready() -> void:
	_build_world()
	_build_player()
	_build_ui()
	for i in range(START_ZOMBIES):
		_spawn_zombie()

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.045, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.48, 0.52)
	env.ambient_light_energy = 0.7
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_energy = 1.25
	add_child(sun)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(ARENA, ARENA)
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.12, 0.15, 0.14)
	floor_mat.roughness = 1.0
	floor_mesh.material_override = floor_mat
	ground.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(ARENA, 0.4, ARENA)
	floor_collision.shape = floor_shape
	floor_collision.position.y = -0.2
	ground.add_child(floor_collision)
	add_child(ground)
	# Low perimeter barriers and scattered concrete cover.
	for i in range(4):
		var wall := _make_box(Vector3(ARENA, 1.4, 0.8), Color(0.20, 0.22, 0.23))
		wall.position = Vector3(0, 0.7, -ARENA / 2.0 if i == 0 else ARENA / 2.0) if i < 2 else Vector3(-ARENA / 2.0 if i == 2 else ARENA / 2.0, 0.7, 0)
		if i >= 2:
			wall.scale = Vector3(0.02, 1.0, 1.0)
		add_child(wall)
	for i in range(14):
		var sx := randf_range(1.5, 3.2)
		var sy := randf_range(1.0, 2.5)
		var sz := randf_range(1.5, 3.2)
		var prop := _make_box(Vector3(sx, sy, sz), Color(0.22, 0.24, 0.25))
		prop.position = Vector3(randf_range(-17, 17), sy / 2.0, randf_range(-17, 17))
		add_child(prop)

func _make_box(size: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	return m

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Survivor"
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.75
	body.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.42, 0.78)
	body.material_override = mat
	player.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.75
	collision.shape = shape
	player.add_child(collision)
	player.position = Vector3(0, 0.9, 0)
	add_child(player)
	camera = Camera3D.new()
	camera.position = Vector3(0, 8.5, 10.5)
	camera.rotation_degrees = Vector3(-34, 0, 0)
	camera.current = true
	camera.fov = 68
	player.add_child(camera)

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(root)
	hud = Label.new()
	hud.position = Vector2(22, 18)
	hud.add_theme_font_size_override("font_size", 26)
	hud.text = "ВОЛНА 1   •   УБИЙСТВ: 0"
	root.add_child(hud)
	health_label = Label.new()
	health_label.position = Vector2(22, 58)
	health_label.add_theme_font_size_override("font_size", 22)
	health_label.text = "ЗДОРОВЬЕ: 100"
	root.add_child(health_label)
	var hint := Label.new()
	hint.text = "Двигайся кнопками слева • ОГОНЬ — автонаведение на ближайшего зомби"
	hint.position = Vector2(22, 96)
	hint.add_theme_font_size_override("font_size", 16)
	root.add_child(hint)
	_add_move_button(root, "▲", Vector2(112, -174), Vector2(0, 1))
	_add_move_button(root, "▼", Vector2(112, -54), Vector2(0, -1))
	_add_move_button(root, "◀", Vector2(44, -114), Vector2(-1, 0))
	_add_move_button(root, "▶", Vector2(180, -114), Vector2(1, 0))
	var fire := Button.new()
	fire.text = "ОГОНЬ"
	fire.add_theme_font_size_override("font_size", 22)
	fire.size = Vector2(142, 112)
	fire.anchor_left = 1
	fire.anchor_right = 1
	fire.anchor_top = 1
	fire.anchor_bottom = 1
	fire.position = Vector2(-168, -148)
	fire.button_down.connect(func(): firing = true)
	fire.button_up.connect(func(): firing = false)
	root.add_child(fire)
	message = Label.new()
	message.visible = false
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	message.position = Vector2(-190, -100)
	message.size = Vector2(380, 70)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 34)
	root.add_child(message)
	restart_button = Button.new()
	restart_button.text = "ИГРАТЬ СНОВА"
	restart_button.size = Vector2(220, 64)
	restart_button.set_anchors_preset(Control.PRESET_CENTER)
	restart_button.position = Vector2(-110, 0)
	restart_button.visible = false
	restart_button.pressed.connect(_restart)
	root.add_child(restart_button)

func _add_move_button(parent: Control, caption: String, offset: Vector2, direction: Vector2) -> void:
	var b := Button.new()
	b.text = caption
	b.add_theme_font_size_override("font_size", 25)
	b.size = Vector2(62, 62)
	b.anchor_top = 1
	b.anchor_bottom = 1
	b.position = offset
	b.button_down.connect(func(): _set_move_axis(direction, true))
	b.button_up.connect(func(): _set_move_axis(direction, false))
	parent.add_child(b)

func _set_move_axis(direction: Vector2, pressed: bool) -> void:
	if direction.x != 0:
		move_dir.x = direction.x if pressed else 0.0
	if direction.y != 0:
		move_dir.y = direction.y if pressed else 0.0

func _spawn_zombie() -> void:
	if zombies.size() >= MAX_ZOMBIES or game_over:
		return
	var z := CharacterBody3D.new()
	z.name = "Zombie_%d" % (kills + zombies.size() + randi_range(1, 9999))
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.48
	capsule.height = 1.85
	mesh.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.55, 0.20)
	mesh.material_override = mat
	z.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.48
	shape.height = 1.85
	collision.shape = shape
	z.add_child(collision)
	var angle := randf() * TAU
	var radius := randf_range(14.0, 20.0)
	z.position = Vector3(cos(angle) * radius, 0.95, sin(angle) * radius)
	add_child(z)
	zombies.append(z)

func _process(delta: float) -> void:
	if game_over:
		return
	fire_timer = maxf(0.0, fire_timer - delta)
	spawn_timer += delta
	attack_timer = maxf(0.0, attack_timer - delta)
	if spawn_timer >= maxf(2.0, 8.0 - float(wave) * 0.35) and zombies.size() < MAX_ZOMBIES:
		spawn_timer = 0.0
		_spawn_zombie()
	if firing and fire_timer <= 0.0:
		fire_timer = FIRE_INTERVAL
		_shoot()
	_update_hud()

func _physics_process(delta: float) -> void:
	if game_over:
		return
	var dir := Vector3(move_dir.x, 0, -move_dir.y)
	if Input.is_key_pressed(KEY_W): dir.z -= 1
	if Input.is_key_pressed(KEY_S): dir.z += 1
	if Input.is_key_pressed(KEY_A): dir.x -= 1
	if Input.is_key_pressed(KEY_D): dir.x += 1
	if dir.length() > 0.01:
		dir = dir.normalized()
		player.velocity.x = dir.x * PLAYER_SPEED
		player.velocity.z = dir.z * PLAYER_SPEED
		player.rotation.y = atan2(dir.x, dir.z)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, 22.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, 22.0 * delta)
	player.velocity.y = 0.0
	player.move_and_slide()
	_update_zombies(delta)

func _update_zombies(delta: float) -> void:
	for z in zombies:
		if not is_instance_valid(z):
			continue
		var to_player := player.global_position - z.global_position
		to_player.y = 0
		var distance := to_player.length()
		if distance > 1.25:
			var d := to_player.normalized()
			z.velocity.x = d.x * (ZOMBIE_SPEED + float(wave - 1) * 0.12)
			z.velocity.z = d.z * (ZOMBIE_SPEED + float(wave - 1) * 0.12)
			z.rotation.y = atan2(d.x, d.z)
		else:
			z.velocity.x = 0
			z.velocity.z = 0
			if attack_timer <= 0.0:
				hp -= 8
				attack_timer = 0.8
				if hp <= 0:
					_end_game()
		z.velocity.y = 0
		z.move_and_slide()

func _shoot() -> void:
	var target: CharacterBody3D = null
	var nearest := FIRE_RANGE
	for z in zombies:
		if not is_instance_valid(z):
			continue
		var d := player.global_position.distance_to(z.global_position)
		if d < nearest:
			nearest = d
			target = z
	if target != null:
		zombies.erase(target)
		target.queue_free()
		kills += 1
		if kills > 0 and kills % 10 == 0:
			wave += 1
			for i in range(mini(3, wave)):
				_spawn_zombie()

func _update_hud() -> void:
	hud.text = "ВОЛНА %d   •   УБИЙСТВ: %d   •   ЗОМБИ: %d" % [wave, kills, zombies.size()]
	health_label.text = "ЗДОРОВЬЕ: %d" % hp

func _end_game() -> void:
	game_over = true
	firing = false
	message.text = "ИГРА ОКОНЧЕНА\nУБИЙСТВ: %d" % kills
	message.visible = true
	restart_button.visible = true

func _restart() -> void:
	for z in zombies:
		if is_instance_valid(z):
			z.queue_free()
	zombies.clear()
	player.position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	hp = 100
	kills = 0
	wave = 1
	spawn_timer = 0.0
	attack_timer = 0.0
	game_over = false
	message.visible = false
	restart_button.visible = false
	for i in range(START_ZOMBIES):
		_spawn_zombie()
	_update_hud()
