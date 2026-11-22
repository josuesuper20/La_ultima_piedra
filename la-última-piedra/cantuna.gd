extends CharacterBody2D

@export var velocidad_cargando: float = 75.0
@export var velocidad_libre: float = 135.0
@export var velocidad_dash: float = 260.0
@export var duracion_dash: float = 0.14

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var lleva_cruz: bool = true
var haciendo_dash: bool = false
var tiempo_dash: float = 0.0
var direccion_dash: Vector2 = Vector2.ZERO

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

	# 2. Leer teclas de movimiento (flechas o WASD si ya las configuraste)
	var direccion: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var velocidad_actual: float = velocidad_cargando if lleva_cruz else velocidad_libre

	# 3. Dash con Shift (usando ui_text_shift o Shift si luego creamos la tecla)
	if Input.is_key_pressed(KEY_SHIFT) and direccion != Vector2.ZERO:
		haciendo_dash = true
		tiempo_dash = duracion_dash
		direccion_dash = direccion.normalized()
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
