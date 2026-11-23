extends CharacterBody2D

@export var velocidad_cargando: float = 75.0
@export var velocidad_libre: float = 135.0
@export var velocidad_dash: float = 260.0
@export var duracion_dash: float = 0.14

@export var dano_cincel: int = 1
@export var duracion_golpe: float = 0.14
@export var cooldown_cincel: float = 0.30
@export var distancia_cincel: float = 28.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var area_cincel: Area2D = $AreaCincel
@onready var visual_cincel: ColorRect = $AreaCincel/ColorRect

var lleva_cruz: bool = true
var haciendo_dash: bool = false
var tiempo_dash: float = 0.0
var direccion_dash: Vector2 = Vector2.ZERO

var puede_atacar: bool = true
var atacando: bool = false
var direccion_mirada: Vector2 = Vector2.RIGHT

func _ready() -> void:
	if area_cincel:
		area_cincel.monitoring = false
	if visual_cincel:
		visual_cincel.visible = false
	actualizar_direccion_cincel(direccion_mirada)

func _obtener_direccion_wasd() -> Vector2:
	var x: float = 0.0
	var y: float = 0.0

	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
		y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
		y += 1.0

	var dir := Vector2(x, y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	return dir

func _physics_process(delta: float) -> void:
	# 1. Si está haciendo dash, lo impulsamos rápido por un instante
	if haciendo_dash:
		velocity = direccion_dash * velocidad_dash
		tiempo_dash -= delta
		if tiempo_dash <= 0.0:
			haciendo_dash = false
		move_and_slide()
		_actualizar_animacion()
		return

	# 2. Leer movimiento con W, A, S, D (y flechas como respaldo)
	var direccion: Vector2 = _obtener_direccion_wasd()
	var velocidad_actual: float = velocidad_cargando if lleva_cruz else velocidad_libre

	# Mantener la zona del cincel orientada hacia donde camina o mira Cantuña
	actualizar_direccion_cincel(direccion)

	# 3. Dash con Shift
	if Input.is_key_pressed(KEY_SHIFT) and direccion != Vector2.ZERO:
		haciendo_dash = true
		tiempo_dash = duracion_dash
		direccion_dash = direccion.normalized()
		actualizar_direccion_cincel(direccion_dash)
		_actualizar_animacion()
		return

	# 4. Mover a Cantuña
	velocity = direccion * velocidad_actual
	move_and_slide()
	_actualizar_animacion()

func _actualizar_animacion() -> void:
	if velocity.length() < 1.0:
		anim.play("quieto")
		return

	if abs(velocity.x) > abs(velocity.y):
		anim.play("walk_right" if velocity.x > 0.0 else "walk_left")
	else:
		anim.play("walk_down" if velocity.y > 0.0 else "walk_up")

func actualizar_direccion_cincel(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		direccion_mirada = dir.normalized()
	if area_cincel:
		area_cincel.position = direccion_mirada * distancia_cincel
		area_cincel.rotation = direccion_mirada.angle()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("golpe_cincel") and puede_atacar and not atacando:
		golpear_cincel()

func golpear_cincel() -> void:
	atacando = true
	puede_atacar = false

	if visual_cincel:
		visual_cincel.visible = true
	if area_cincel:
		area_cincel.monitoring = true

	await get_tree().create_timer(duracion_golpe).timeout

	if area_cincel:
		for cuerpo in area_cincel.get_overlapping_bodies():
			if cuerpo != self and cuerpo.has_method("recibir_dano"):
				cuerpo.recibir_dano(dano_cincel)
		area_cincel.monitoring = false

	if visual_cincel:
		visual_cincel.visible = false

	atacando = false
	await get_tree().create_timer(cooldown_cincel).timeout
	puede_atacar = true
