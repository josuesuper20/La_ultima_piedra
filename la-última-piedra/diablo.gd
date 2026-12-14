extends CharacterBody2D

@export var vida_maxima: int = 3
@export var velocidad_persecucion: float = 85.0
@export var distancia_ataque: float = 48.0
@export var margen_alcance_colision: float = 22.0
@export var dano_ataque: int = 1
@export var tiempo_preparacion_ataque: float = 0.90
@export var cooldown_ataque: float = 2.25
@export var empuje_al_golpear: float = 110.0

@export var duracion_flash_dano: float = 0.14
@export var color_dano_diablo: Color = Color(1.0, 0.35, 0.35, 1.0)
@export var color_aviso_ataque: Color = Color(1.0, 0.78, 0.5, 1.0)

@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var rango_vision: Area2D = get_node_or_null("RangoVision")
@onready var zona_ataque: Area2D = get_node_or_null("ZonaAtaque")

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
		rango_vision.monitoring = true
		if not rango_vision.body_entered.is_connected(_on_rango_vision_body_entered):
			rango_vision.body_entered.connect(_on_rango_vision_body_entered)
		if not rango_vision.body_exited.is_connected(_on_rango_vision_body_exited):
			rango_vision.body_exited.connect(_on_rango_vision_body_exited)

		await get_tree().physics_frame
		if is_instance_valid(rango_vision):
			for cuerpo in rango_vision.get_overlapping_bodies():
				_on_rango_vision_body_entered(cuerpo)

	if zona_ataque:
		zona_ataque.monitoring = true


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
	var alcance_efectivo: float = distancia_ataque + margen_alcance_colision

	if zona_ataque and hacia_objetivo.length_squared() > 0.01:
		zona_ataque.rotation = hacia_objetivo.angle()

	if distancia > alcance_efectivo:
		velocity = hacia_objetivo.normalized() * velocidad_persecucion
		move_and_slide()

		if anim and anim.sprite_frames:
			if hacia_objetivo.x > 0.0:
				if anim.sprite_frames.has_animation("Caminar_derecha"):
					anim.play("Caminar_derecha")
				elif anim.sprite_frames.has_animation("walk"):
					anim.play("walk")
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


func _aplicar_dano_a_objetivo(cuerpo: Node2D) -> void:
	if not is_instance_valid(cuerpo) or not cuerpo.has_method("recibir_dano"):
		return
	var dir_empuje: Vector2 = (cuerpo.global_position - global_position).normalized()
	if cuerpo.get_method_argument_count("recibir_dano") >= 2:
		cuerpo.recibir_dano(dano_ataque, dir_empuje * 120.0)
	else:
		cuerpo.recibir_dano(dano_ataque)


func _iniciar_ataque() -> void:
	puede_atacar = false
	preparando_ataque = true
	if not recibiendo_flash:
		modulate = color_aviso_ataque

	await get_tree().create_timer(tiempo_preparacion_ataque).timeout

	if is_instance_valid(self) and vida > 0 and not recibiendo_flash:
		modulate = Color(1.0, 1.0, 1.0, 1.0)

	if vida <= 0:
		preparando_ataque = false
		return

	var golpeo_a_alguien: bool = false
	if zona_ataque:
		for cuerpo in zona_ataque.get_overlapping_bodies():
			if cuerpo != self and (cuerpo.name == "Cantuna" or cuerpo.is_in_group("jugador")):
				_aplicar_dano_a_objetivo(cuerpo)
				golpeo_a_alguien = true

	if not golpeo_a_alguien and objetivo != null and is_instance_valid(objetivo):
		var alcance_golpe: float = distancia_ataque + margen_alcance_colision + 16.0
		if global_position.distance_to(objetivo.global_position) <= alcance_golpe:
			_aplicar_dano_a_objetivo(objetivo)
			golpeo_a_alguien = true

	if objetivo != null and is_instance_valid(objetivo):
		var direccion_atras: Vector2 = (global_position - objetivo.global_position).normalized()
		retroceso = direccion_atras * empuje_al_golpear

	preparando_ataque = false
	await get_tree().create_timer(cooldown_ataque).timeout
	puede_atacar = true


func recibir_dano(cantidad: int) -> void:
	if vida <= 0:
		return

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
