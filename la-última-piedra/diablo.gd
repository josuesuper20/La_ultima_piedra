
extends CharacterBody2D

@export var vida_maxima: int = 3
@export var velocidad_persecucion: float = 85.0
@export var distancia_ataque: float = 34.0
@export var dano_ataque: int = 1
@export var tiempo_preparacion_ataque: float = 0.28
@export var cooldown_ataque: float = 0.75
@export var empuje_al_golpear: float = 110.0

@export var duracion_flash_dano: float = 0.14
@export var color_dano_diablo: Color = Color(1.0, 0.35, 0.35, 1.0)

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var rango_vision: Area2D = $RangoVision
@onready var zona_ataque: Area2D = $ZonaAtaque

var vida: int = 3
var objetivo: Node2D = null
var puede_atacar: bool = true
var preparando_ataque: bool = false
var retroceso: Vector2 = Vector2.ZERO
var recibiendo_flash: bool = false

func _ready() -> void:
	vida = vida_maxima
	if anim and anim.sprite_frames and anim.sprite_frames.has_animation("idle"):
		anim.play("idle")
	if rango_vision:
		rango_vision.body_entered.connect(_on_rango_vision_body_entered)
		rango_vision.body_exited.connect(_on_rango_vision_body_exited)

func _physics_process(delta: float) -> void:
	if vida <= 0:
		return

	if retroceso.length() > 1.0:
		velocity = retroceso
		retroceso = retroceso.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		return

	if preparando_ataque:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if objetivo == null or not is_instance_valid(objetivo):
		velocity = Vector2.ZERO
		move_and_slide()
		if anim and anim.sprite_frames and anim.sprite_frames.has_animation("idle"):
			anim.play("idle")
		return

	var hacia_objetivo: Vector2 = objetivo.global_position - global_position
	var distancia: float = hacia_objetivo.length()

	if distancia > distancia_ataque:
		velocity = hacia_objetivo.normalized() * velocidad_persecucion
		move_and_slide()

		if anim and anim.sprite_frames:
			if hacia_objetivo.x > 0:
				if anim.sprite_frames.has_animation("Caminar_derecha"):
					anim.play("Caminar_derecha")
			elif anim.sprite_frames.has_animation("walk"):
				anim.play("walk")
	else:
		velocity = Vector2.ZERO
		move_and_slide()
		if anim and anim.sprite_frames and anim.sprite_frames.has_animation("idle"):
			anim.play("idle")
		if puede_atacar:
			_iniciar_ataque()

func _on_rango_vision_body_entered(body: Node2D) -> void:
	if body == self:
		return
	if body.name == "Cantuna" or body.is_in_group("jugador"):
		objetivo = body

func _on_rango_vision_body_exited(body: Node2D) -> void:
	if body == objetivo:
		objetivo = null

func _iniciar_ataque() -> void:
	puede_atacar = false
	preparando_ataque = true

	await get_tree().create_timer(tiempo_preparacion_ataque).timeout

	if vida <= 0:
		preparando_ataque = false
		return

	var golpeo_a_alguien: bool = false
	if zona_ataque:
		for cuerpo in zona_ataque.get_overlapping_bodies():
			if cuerpo != self and cuerpo.has_method("recibir_dano"):
				cuerpo.recibir_dano(dano_ataque)
				golpeo_a_alguien = true

	if not golpeo_a_alguien and objetivo != null and is_instance_valid(objetivo):
		if global_position.distance_to(objetivo.global_position) <= distancia_ataque + 10.0 and objetivo.has_method("recibir_dano"):
			objetivo.recibir_dano(dano_ataque)

	if objetivo != null and is_instance_valid(objetivo):
		var direccion_atras: Vector2 = (global_position - objetivo.global_position).normalized()
		retroceso = direccion_atras * empuje_al_golpear

	preparando_ataque = false
	await get_tree().create_timer(cooldown_ataque).timeout
	puede_atacar = true

func recibir_dano(cantidad: int) -> void:
	vida -= cantidad
	print("Diablo recibió ", cantidad, " de daño. Vida restante: ", vida)

	if objetivo != null and is_instance_valid(objetivo):
		retroceso = (global_position - objetivo.global_position).normalized() * 80.0

	if vida <= 0:
		morir()
		return

	recibiendo_flash = true
	modulate = color_dano_diablo
	await get_tree().create_timer(duracion_flash_dano).timeout
	recibiendo_flash = false
	if is_instance_valid(self) and vida > 0:
		modulate = Color(1.0, 1.0, 1.0, 1.0)

func morir() -> void:
	queue_free()
