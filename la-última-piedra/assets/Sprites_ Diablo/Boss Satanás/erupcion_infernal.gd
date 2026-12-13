
class_name ErupcionInfernal
extends Area2D

signal erupcion_terminada

@export var dano: int = 2
@export var tiempo_aviso: float = 2.0
@export var tiempo_crater: float = 2.0
@export var animacion_erupcion: String = "default"

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var colision: CollisionShape2D = $CollisionShape2D

var activa: bool = false
var jugadores_golpeados: Array[int] = []

func _ready() -> void:
	visible = false
	monitoring = false
	monitorable = false
	colision.disabled = true

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func iniciar(posicion: Vector2) -> void:
	global_position = posicion
	jugadores_golpeados.clear()

	activa = true
	visible = true
	monitoring = false
	monitorable = false
	colision.set_deferred("disabled", true)

	if not anim.sprite_frames.has_animation(animacion_erupcion):
		push_error("No existe la animación: " + animacion_erupcion)
		terminar()
		return

	var cantidad_frames: int = anim.sprite_frames.get_frame_count(animacion_erupcion)

	if cantidad_frames < 4:
		push_error("La erupción necesita al menos 4 sprites.")
		terminar()
		return

	# FASE 1: AVISO
	anim.stop()
	anim.animation = animacion_erupcion
	anim.frame = 0
	anim.frame_progress = 0.0

	await get_tree().create_timer(tiempo_aviso).timeout

	if not activa:
		return

	# FASE 2: ERUPCIÓN
	anim.play(animacion_erupcion)
	anim.frame = 1
	anim.frame_progress = 0.0

	while activa and anim.frame < 3:
		var frame_anterior: int = anim.frame
		await anim.frame_changed

		if not activa:
			return

		# Si la animación vuelve al inicio por tener Loop activado,
		# detenemos el proceso para evitar repetir la erupción.
		if anim.frame <= frame_anterior:
			break

	# FASE 3: CRÁTER
	if not activa:
		return

	anim.pause()
	anim.frame = 3

	monitoring = false
	monitorable = false
	colision.set_deferred("disabled", true)

	await get_tree().create_timer(tiempo_crater).timeout

	if not activa:
		return

	terminar()


func _process(_delta: float) -> void:
	if not activa:
		return

	var debe_danar: bool = anim.frame == 1 or anim.frame == 2

	monitoring = debe_danar
	monitorable = debe_danar
	colision.set_deferred("disabled", not debe_danar)


func _on_body_entered(body: Node2D) -> void:
	if not activa:
		return

	if not body.is_in_group("jugador"):
		return

	if anim.frame != 1 and anim.frame != 2:
		return

	var id_jugador: int = body.get_instance_id()

	if jugadores_golpeados.has(id_jugador):
		return

	jugadores_golpeados.append(id_jugador)

	if body.has_method("recibir_dano"):
		body.recibir_dano(dano)
		print("¡Cantuña recibió daño de una erupción infernal!")


func terminar() -> void:
	if not activa:
		return

	activa = false
	monitoring = false
	monitorable = false
	colision.set_deferred("disabled", true)

	visible = false
	anim.stop()

	erupcion_terminada.emit()


func cancelar() -> void:
	activa = false
	monitoring = false
	monitorable = false
	colision.set_deferred("disabled", true)

	visible = false
	anim.stop()
