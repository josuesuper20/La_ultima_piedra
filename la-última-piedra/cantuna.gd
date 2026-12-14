extends CharacterBody2D

signal vida_actualizada(vida_actual: int, vida_maxima: int)
signal cordura_actualizada(cordura_actual: float, cordura_maxima: float)
signal carga_cruz_actualizada(carga_actual: int, carga_maxima: int)

@export var velocidad_cargando: float = 75.0
@export var velocidad_libre: float = 135.0
@export var velocidad_dash: float = 260.0
@export var duracion_dash: float = 0.14

@export var vida_maxima: int = 6
@export var tiempo_invencible: float = 0.6
@export var inmune_al_mover_cruz: bool = true
@export var color_dano_cantuna: Color = Color(1.0, 0.3, 0.3, 0.55)
@export var color_emborrachera_cantuna: Color = Color(0.75, 0.55, 1.0, 0.85)
@export var multiplicador_empuje: float = 1.0

@export var iniciar_cordura_activa: bool = false
@export var cordura_maxima: float = 10.0
@export var velocidad_perdida_cordura: float = 1.0
@export var tiempo_perdida_cordura: float = 2.5
@export var distancia_segura_cruz: float = 100.0
@export var recuperacion_cordura: float = 0.5
@export var ruta_cordura: NodePath

@export var duracion_oscurecer: float = 1.1
@export var tiempo_mensaje_alma: float = 1.8

@export var dano_cincel: int = 1
@export var duracion_golpe: float = 0.22
@export var cooldown_cincel: float = 0.25
@export var distancia_cincel: float = 28.0
@export var usar_color_rect_cincel: bool = false

# Configuración del ataque especial en área con la cruz
@export var carga_cruz_maxima: int = 5
@export var iniciar_carga_cruz_llena: bool = true
@export var tiempo_recarga_cruz: float = 2.0
@export var dano_ataque_cruz: int = 5
@export var radio_ataque_cruz: float = 115.0
@export var duracion_ataque_cruz: float = 0.75
@export var empuje_ataque_cruz: float = 220.0
@export var offset_cruz_attack: Vector2 = Vector2.ZERO

@export var tecla_soltar_cruz: Key = KEY_Q
@export var distancia_soltar_cruz: float = 14.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var area_cincel: Area2D = $AreaCincel
@onready var visual_cincel: ColorRect = $AreaCincel/ColorRect
@onready var interfaz_cordura = get_node_or_null(ruta_cordura)

var vida: int = 6
var invencible: bool = false
var esta_muerto: bool = false
var en_cinematica: bool = false
var secuencia_muerte_iniciada: bool = false
var reiniciando: bool = false

var emborrachado: bool = false
var tiempo_emborrachera: float = 0.0
var velocidad_empuje: Vector2 = Vector2.ZERO

var lleva_cruz: bool = false
var cruz_actual: Node = null
var cruz_en_suelo: Node = null
var animando_cruz: bool = false
var atacando_cruz: bool = false
var _omitir_anim_cruz: bool = false

var carga_cruz_actual: int = 5
var _tiempo_carga_cruz: float = 0.0

var haciendo_dash: bool = false
var tiempo_dash: float = 0.0
var direccion_dash: Vector2 = Vector2.ZERO

var puede_atacar: bool = true
var atacando: bool = false
var direccion_mirada: Vector2 = Vector2.RIGHT

var cordura_actual: float = 10.0
var cordura_activa: bool = false
var tiempo_sin_proteccion: float = 0.0
var esta_iluminado: bool = false

var zonas_recuperacion: int = 0
var tiempo_recuperacion: float = 0.0

var _escala_base_anim: Vector2 = Vector2.ONE
var _offset_base_anim: Vector2 = Vector2.ZERO
var _flip_v_base_anim: bool = false
var _flip_h_base_anim: bool = false


func _ready() -> void:
	if get_tree() and get_tree().has_meta("reiniciando_escena"):
		get_tree().set_meta("reiniciando_escena", false)

	vida = vida_maxima
	add_to_group("jugador")
	vida_actualizada.emit(vida, vida_maxima)

	if anim:
		_escala_base_anim = anim.scale if anim.scale != Vector2.ZERO else Vector2.ONE
		_offset_base_anim = anim.offset
		_flip_v_base_anim = anim.flip_v
		_flip_h_base_anim = anim.flip_h

	_ocultar_pantallas_muerte()

	cordura_actual = cordura_maxima
	if iniciar_cordura_activa:
		cordura_activa = true
	cordura_actualizada.emit(cordura_actual, cordura_maxima)

	carga_cruz_actual = carga_cruz_maxima if iniciar_carga_cruz_llena else 0
	carga_cruz_actualizada.emit(carga_cruz_actual, carga_cruz_maxima)

	if area_cincel:
		area_cincel.monitoring = false

	if visual_cincel:
		visual_cincel.visible = false

	_actualizar_cincel_hacia_mouse()
	_reproducir_animacion_segura("quieto")

	if interfaz_cordura:
		interfaz_cordura.actualizar_cordura(int(cordura_actual))

	_restaurar_estado_entre_escenas()


func _debe_abortar_corrutina() -> bool:
	if reiniciando or not is_inside_tree():
		return true
	var arbol := get_tree()
	if arbol == null:
		return true
	if arbol.has_meta("reiniciando_escena") and arbol.get_meta("reiniciando_escena", false):
		return true
	return false


func _sincronizar_transform_animacion(nombre_anim: String) -> void:
	if not anim:
		return

	anim.visible = true
	anim.scale = _escala_base_anim
	anim.flip_v = _flip_v_base_anim
	anim.flip_h = _flip_h_base_anim

	if nombre_anim.begins_with("cruz_attack"):
		anim.offset = _offset_base_anim + offset_cruz_attack
	else:
		anim.offset = _offset_base_anim


func _restaurar_estado_entre_escenas() -> void:
	if _debe_abortar_corrutina():
		return

	var arbol := get_tree()
	if not arbol:
		return

	await arbol.process_frame
	if _debe_abortar_corrutina() or esta_muerto:
		return

	if arbol.has_meta("cantuna_cordura_activa"):
		cordura_activa = arbol.get_meta("cantuna_cordura_activa", cordura_activa)

	if arbol.has_meta("cantuna_cordura_actual"):
		cordura_actual = clampf(arbol.get_meta("cantuna_cordura_actual", cordura_maxima), 0.0, cordura_maxima)

	cordura_actualizada.emit(cordura_actual, cordura_maxima)
	if interfaz_cordura:
		interfaz_cordura.actualizar_cordura(int(cordura_actual))

	if arbol.has_meta("cantuna_carga_cruz"):
		carga_cruz_actual = clampi(arbol.get_meta("cantuna_carga_cruz", carga_cruz_maxima), 0, carga_cruz_maxima)
		carga_cruz_actualizada.emit(carga_cruz_actual, carga_cruz_maxima)

	if not bool(arbol.get_meta("cantuna_lleva_cruz", false)):
		return

	_omitir_anim_cruz = true
	var cruz_escena: Node = _buscar_cruz_en_escena()
	if cruz_escena == null and arbol.current_scene != null and ResourceLoader.exists("res://cruz_recogible.tscn"):
		var escena_cruz := load("res://cruz_recogible.tscn") as PackedScene
		if escena_cruz != null:
			cruz_escena = escena_cruz.instantiate()
			arbol.current_scene.add_child(cruz_escena)

	if cruz_escena != null and is_instance_valid(cruz_escena):
		if cruz_escena.has_method("_on_body_entered") and not lleva_cruz:
			cruz_escena._on_body_entered(self)

		cruz_escena.visible = false
		if cruz_escena is Area2D:
			cruz_escena.set_deferred("monitoring", false)
		for hijo in cruz_escena.get_children():
			if hijo is CollisionShape2D or hijo is CollisionPolygon2D:
				hijo.set_deferred("disabled", true)

		if not lleva_cruz:
			recoger_cruz(cruz_escena, false)
		elif cruz_actual == null:
			cruz_actual = cruz_escena
			_actualizar_animacion()
	else:
		recoger_cruz(null, false)
	_omitir_anim_cruz = false


func _buscar_cruz_en_escena() -> Node:
	if _debe_abortar_corrutina():
		return null
	var arbol := get_tree()
	if not arbol or not arbol.current_scene:
		return null

	for nodo in arbol.current_scene.find_children("*", "", true, false):
		if nodo.has_method("soltar_en"):
			return nodo

	return arbol.current_scene.find_child("CruzRecogible", true, false)


func _reproducir_anim_accion_cruz(nombre_preferido: String, respaldo: String = "") -> float:
	if not anim or not anim.sprite_frames:
		return 0.0

	var anim_elegida: String = ""
	if anim.sprite_frames.has_animation(nombre_preferido):
		anim_elegida = nombre_preferido
	elif respaldo != "" and anim.sprite_frames.has_animation(respaldo):
		anim_elegida = respaldo

	if anim_elegida == "":
		push_warning("No se encontró la animación: " + nombre_preferido)
		return 0.0

	_sincronizar_transform_animacion(anim_elegida)
	anim.stop()
	anim.animation = anim_elegida
	anim.frame = 0
	anim.play(anim_elegida)

	var frame_count: int = anim.sprite_frames.get_frame_count(anim_elegida)
	var fps: float = anim.sprite_frames.get_animation_speed(anim_elegida)
	if frame_count > 0 and fps > 0.0:
		return float(frame_count) / fps

	return 0.4


func _sumar_carga_cruz(cantidad: int) -> void:
	if carga_cruz_actual >= carga_cruz_maxima:
		return
	carga_cruz_actual = clampi(carga_cruz_actual + cantidad, 0, carga_cruz_maxima)
	carga_cruz_actualizada.emit(carga_cruz_actual, carga_cruz_maxima)
	if not _debe_abortar_corrutina():
		get_tree().set_meta("cantuna_carga_cruz", carga_cruz_actual)


func recoger_cruz(nodo_cruz: Node = null, reproducir_anim: bool = true) -> void:
	if lleva_cruz or animando_cruz or atacando_cruz:
		return

	lleva_cruz = true
	cruz_actual = nodo_cruz
	atacando = false
	haciendo_dash = false

	if not _debe_abortar_corrutina():
		get_tree().set_meta("cantuna_lleva_cruz", true)
		get_tree().set_meta("cantuna_carga_cruz", carga_cruz_actual)

	if reproducir_anim and not _omitir_anim_cruz:
		animando_cruz = true
		velocity = Vector2.ZERO
		var duracion: float = _reproducir_anim_accion_cruz("cruz_retirar")
		if duracion > 0.0 and not _debe_abortar_corrutina():
			await get_tree().create_timer(duracion).timeout

		if _debe_abortar_corrutina() or esta_muerto:
			return

		animando_cruz = false

	if velocity.length() < 1.0:
		_reproducir_animacion_segura("quieto")
	else:
		_actualizar_animacion()


func soltar_cruz() -> void:
	if not lleva_cruz or animando_cruz or atacando_cruz:
		return

	animando_cruz = true
	atacando = false
	haciendo_dash = false
	velocity = Vector2.ZERO

	var duracion: float = _reproducir_anim_accion_cruz("cruz_colcar", "cruz_colocar")
	if duracion > 0.0 and not _debe_abortar_corrutina():
		await get_tree().create_timer(duracion).timeout

	if _debe_abortar_corrutina() or esta_muerto:
		return

	lleva_cruz = false
	if not _debe_abortar_corrutina():
		get_tree().set_meta("cantuna_lleva_cruz", false)

	var posicion_soltar: Vector2 = global_position + direccion_mirada * distancia_soltar_cruz

	if cruz_actual and is_instance_valid(cruz_actual) and cruz_actual.has_method("soltar_en"):
		cruz_en_suelo = cruz_actual
		cruz_actual.soltar_en(posicion_soltar)

	cruz_actual = null
	animando_cruz = false

	if velocity.length() < 1.0:
		_reproducir_animacion_segura("quieto")
	else:
		_actualizar_animacion()


func _resolver_animacion(nombre_base: String) -> String:
	if lleva_cruz and anim and anim.sprite_frames:
		var anim_cruz := "cruz_" + nombre_base

		if anim.sprite_frames.has_animation(anim_cruz):
			return anim_cruz

	return nombre_base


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

	if emborrachado:
		dir = -dir

	if dir.length() > 1.0:
		dir = dir.normalized()

	return dir


func aplicar_emborrachera(duracion: float) -> void:
	if esta_muerto or atacando_cruz or reiniciando:
		return

	emborrachado = true
	tiempo_emborrachera = max(tiempo_emborrachera, duracion)

	if not invencible:
		modulate = color_emborrachera_cantuna


func _actualizar_estado_emborrachera(delta: float) -> void:
	if not emborrachado:
		return

	tiempo_emborrachera -= delta
	if tiempo_emborrachera <= 0.0:
		emborrachado = false
		tiempo_emborrachera = 0.0
		if not invencible and not esta_muerto:
			modulate = Color.WHITE


func _actualizar_cincel_hacia_mouse() -> void:
	var mouse_pos: Vector2 = get_global_mouse_position()
	var hacia_mouse: Vector2 = mouse_pos - global_position

	if hacia_mouse.length() > 0.001:
		direccion_mirada = hacia_mouse.normalized()

	if area_cincel:
		area_cincel.position = direccion_mirada * distancia_cincel
		area_cincel.rotation = direccion_mirada.angle()


func _obtener_nombre_ataque_4_lados() -> String:
	if abs(direccion_mirada.x) > abs(direccion_mirada.y):
		return "attack_right" if direccion_mirada.x >= 0.0 else "attack_left"

	return "attack_down" if direccion_mirada.y >= 0.0 else "attack_up"


func _reproducir_animacion_segura(nombre_anim: String) -> void:
	if atacando_cruz or animando_cruz or reiniciando:
		return
	if not anim or not anim.sprite_frames:
		return

	var anim_final: String = _resolver_animacion(nombre_anim)

	if anim.sprite_frames.has_animation(anim_final):
		_sincronizar_transform_animacion(anim_final)
		if anim.animation != anim_final or not anim.is_playing():
			anim.play(anim_final)


func _physics_process(delta: float) -> void:
	if esta_muerto or reiniciando:
		return

	_actualizar_estado_emborrachera(delta)

	if en_cinematica:
		velocity = Vector2.ZERO
		velocidad_empuje = Vector2.ZERO
		haciendo_dash = false
		move_and_slide()
		if not animando_cruz and not atacando_cruz:
			_reproducir_animacion_segura("quieto")
		return

	if animando_cruz or atacando_cruz:
		velocity = Vector2.ZERO if atacando_cruz else velocidad_empuje
		velocidad_empuje = velocidad_empuje.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		return

	if not atacando:
		_actualizar_cincel_hacia_mouse()

	if haciendo_dash:
		velocity = direccion_dash * velocidad_dash + velocidad_empuje
		velocidad_empuje = velocidad_empuje.move_toward(Vector2.ZERO, 900.0 * delta)
		tiempo_dash -= delta

		if tiempo_dash <= 0.0:
			haciendo_dash = false

		move_and_slide()
		_actualizar_animacion()
		return

	var direccion: Vector2 = _obtener_direccion_wasd()
	var velocidad_actual: float = velocidad_cargando if lleva_cruz else velocidad_libre

	if Input.is_key_pressed(KEY_SHIFT) and direccion != Vector2.ZERO:
		haciendo_dash = true
		tiempo_dash = duracion_dash
		direccion_dash = direccion.normalized()
		_actualizar_animacion()
		return

	velocity = direccion * velocidad_actual + velocidad_empuje
	velocidad_empuje = velocidad_empuje.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	_actualizar_animacion()


func _actualizar_animacion() -> void:
	if atacando or en_cinematica or animando_cruz or atacando_cruz or reiniciando:
		return

	if not anim:
		return

	if velocity.length() < 1.0:
		_reproducir_animacion_segura("quieto")
		return

	if abs(velocity.x) > abs(velocity.y):
		_reproducir_animacion_segura("walk_right" if velocity.x > 0.0 else "walk_left")
	else:
		_reproducir_animacion_segura("walk_down" if velocity.y > 0.0 else "walk_up")


func _unhandled_input(event: InputEvent) -> void:
	if reiniciando:
		return

	if esta_muerto:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
			var arbol := get_tree()
			if arbol:
				reiniciando = true
				arbol.set_meta("reiniciando_escena", true)
				set_process(false)
				set_physics_process(false)
				set_process_unhandled_input(false)
				arbol.reload_current_scene()
		return

	if en_cinematica or animando_cruz or atacando_cruz:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == tecla_soltar_cruz and lleva_cruz:
			soltar_cruz()
			return

	var pulso_ataque_cruz: bool = (
		event.is_action_pressed("golpe_cincel")
		or (InputMap.has_action("ataque_cruz") and event.is_action_pressed("ataque_cruz"))
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	)

	if lleva_cruz and pulso_ataque_cruz:
		if carga_cruz_actual >= carga_cruz_maxima:
			ejecutar_ataque_cruz()
		return

	if event.is_action_pressed("golpe_cincel") and puede_atacar and not atacando and not lleva_cruz:
		golpear_cincel()


# ATAQUE ESPECIAL EN ÁREA CON LA CRUZ (5 DE DAÑO + INMUNIDAD)

func ejecutar_ataque_cruz() -> void:
	if not lleva_cruz or esta_muerto or animando_cruz or atacando_cruz or reiniciando:
		return
	if carga_cruz_actual < carga_cruz_maxima:
		return

	atacando_cruz = true
	atacando = false
	haciendo_dash = false
	velocity = Vector2.ZERO
	velocidad_empuje = Vector2.ZERO

	carga_cruz_actual = 0
	_tiempo_carga_cruz = 0.0
	carga_cruz_actualizada.emit(carga_cruz_actual, carga_cruz_maxima)
	if not _debe_abortar_corrutina():
		get_tree().set_meta("cantuna_carga_cruz", carga_cruz_actual)

	_actualizar_cincel_hacia_mouse()

	var modulate_previo: Color = modulate
	modulate = Color(1.25, 1.18, 0.85, 1.0)

	var anim_cruz_ataque: String = "cruz_attack"
	if anim and anim.sprite_frames:
		var dir_nombre := "cruz_attack_" + ("right" if direccion_mirada.x >= 0.0 else "left")
		if abs(direccion_mirada.y) > abs(direccion_mirada.x):
			dir_nombre = "cruz_attack_" + ("down" if direccion_mirada.y >= 0.0 else "up")
		if anim.sprite_frames.has_animation(dir_nombre):
			anim_cruz_ataque = dir_nombre

	var duracion_anim: float = _reproducir_anim_accion_cruz(anim_cruz_ataque, "cruz_quieto")
	var duracion_total: float = max(duracion_anim, duracion_ataque_cruz)

	if _debe_abortar_corrutina():
		atacando_cruz = false
		_sincronizar_transform_animacion("quieto")
		modulate = modulate_previo
		return

	var tiempo_impacto: float = min(0.25, duracion_total * 0.45)
	await get_tree().create_timer(tiempo_impacto).timeout

	if _debe_abortar_corrutina() or esta_muerto:
		atacando_cruz = false
		_sincronizar_transform_animacion("quieto")
		return

	_mostrar_onda_cruz()
	_aplicar_dano_area_cruz()

	var tiempo_restante: float = max(0.1, duracion_total - tiempo_impacto)
	await get_tree().create_timer(tiempo_restante).timeout

	if _debe_abortar_corrutina():
		return

	atacando_cruz = false
	_sincronizar_transform_animacion("quieto")
	if not esta_muerto:
		modulate = color_emborrachera_cantuna if emborrachado else Color.WHITE
		_actualizar_animacion()


func _aplicar_dano_area_cruz() -> void:
	if _debe_abortar_corrutina():
		return
	var arbol := get_tree()
	if not arbol or not arbol.current_scene:
		return

	var golpeados: Array[Node] = []

	for nodo in arbol.current_scene.find_children("*", "", true, false):
		if nodo == self or is_ancestor_of(nodo):
			continue

		if nodo is Area2D and nodo.is_in_group("hurtbox_diablo"):
			var padre_enemigo: Node = nodo.get_parent()
			if padre_enemigo is Node2D:
				if (padre_enemigo as Node2D).global_position.distance_to(global_position) <= radio_ataque_cruz:
					_aplicar_dano_objetivo_cruz(padre_enemigo, golpeados)
		elif nodo is Node2D and nodo.has_method("recibir_dano"):
			if (nodo as Node2D).global_position.distance_to(global_position) <= radio_ataque_cruz:
				_aplicar_dano_objetivo_cruz(nodo, golpeados)


func _aplicar_dano_objetivo_cruz(objetivo: Node, golpeados: Array[Node]) -> void:
	if objetivo == null or objetivo == self or not is_instance_valid(objetivo):
		return
	if golpeados.has(objetivo) or not objetivo.has_method("recibir_dano"):
		return

	golpeados.append(objetivo)
	if objetivo.get_method_argument_count("recibir_dano") >= 2 and objetivo is Node2D:
		var dir: Vector2 = ((objetivo as Node2D).global_position - global_position).normalized()
		if dir == Vector2.ZERO:
			dir = direccion_mirada
		objetivo.recibir_dano(dano_ataque_cruz, dir * empuje_ataque_cruz)
	else:
		objetivo.recibir_dano(dano_ataque_cruz)


func _mostrar_onda_cruz() -> void:
	if _debe_abortar_corrutina():
		return
	var padre: Node = get_parent() if get_parent() != null else self

	var onda := Polygon2D.new()
	onda.top_level = true
	onda.z_as_relative = false
	onda.z_index = 20
	onda.global_position = global_position
	onda.color = Color(1.0, 0.88, 0.45, 0.36)
	onda.polygon = _crear_puntos_circulo(Vector2.ZERO, 14.0, 36)
	padre.add_child(onda)

	var anillo := Line2D.new()
	anillo.top_level = true
	anillo.z_as_relative = false
	anillo.z_index = 21
	anillo.global_position = global_position
	anillo.width = 5.0
	anillo.default_color = Color(1.0, 0.96, 0.72, 0.95)
	padre.add_child(anillo)

	var tw := create_tween()
	tw.tween_method(
		func(progreso: float) -> void:
			var radio_actual: float = lerpf(14.0, radio_ataque_cruz, progreso)
			var pts := _crear_puntos_circulo(Vector2.ZERO, radio_actual, 36)
			if is_instance_valid(onda):
				onda.global_position = global_position
				onda.polygon = pts
				onda.color.a = 0.36 * (1.0 - progreso)
			if is_instance_valid(anillo):
				anillo.global_position = global_position
				var pts_linea := pts.duplicate()
				if pts_linea.size() > 0:
					pts_linea.append(pts_linea[0])
				anillo.points = pts_linea
				anillo.default_color.a = 0.95 * (1.0 - progreso)
				anillo.width = 5.0 * (1.0 - 0.5 * progreso),
		0.0,
		1.0,
		0.32
	)
	tw.tween_callback(func() -> void:
		if is_instance_valid(onda):
			onda.queue_free()
		if is_instance_valid(anillo):
			anillo.queue_free()
	)


func _crear_puntos_circulo(centro: Vector2, radio: float, lados: int = 36) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in range(lados):
		var ang: float = (float(i) / float(lados)) * TAU
		puntos.append(centro + Vector2(cos(ang) * radio, sin(ang) * radio))
	return puntos


func golpear_cincel() -> void:
	if lleva_cruz or esta_muerto or animando_cruz or atacando_cruz or reiniciando:
		return

	atacando = true
	puede_atacar = false

	_actualizar_cincel_hacia_mouse()

	var anim_ataque: String = _obtener_nombre_ataque_4_lados()
	_reproducir_animacion_segura(anim_ataque)

	if visual_cincel:
		visual_cincel.visible = usar_color_rect_cincel

	if area_cincel:
		area_cincel.monitoring = true

	var tiempo_espera: float = duracion_golpe

	if anim and anim.sprite_frames and anim.sprite_frames.has_animation(anim_ataque):
		var frame_count: int = anim.sprite_frames.get_frame_count(anim_ataque)
		var fps: float = anim.sprite_frames.get_animation_speed(anim_ataque)

		if frame_count > 0 and fps > 0.0:
			tiempo_espera = float(frame_count) / fps

	if _debe_abortar_corrutina():
		return

	await get_tree().create_timer(tiempo_espera).timeout

	if _debe_abortar_corrutina() or esta_muerto:
		return

	if area_cincel:
		var objetivos_golpeados: Array[Node] = []

		for area in area_cincel.get_overlapping_areas():
			if area.is_in_group("hurtbox_diablo"):
				var diablo := area.get_parent()
				if diablo != null and diablo != self and not objetivos_golpeados.has(diablo) and diablo.has_method("recibir_dano"):
					objetivos_golpeados.append(diablo)
					diablo.recibir_dano(dano_cincel)

		for cuerpo in area_cincel.get_overlapping_bodies():
			if cuerpo != self and not objetivos_golpeados.has(cuerpo) and cuerpo.has_method("recibir_dano"):
				objetivos_golpeados.append(cuerpo)
				cuerpo.recibir_dano(dano_cincel)

		if objetivos_golpeados.size() > 0:
			_sumar_carga_cruz(1)

		area_cincel.monitoring = false

	if visual_cincel:
		visual_cincel.visible = false

	atacando = false
	_actualizar_animacion()

	if _debe_abortar_corrutina():
		return

	await get_tree().create_timer(cooldown_cincel).timeout

	if _debe_abortar_corrutina() or esta_muerto:
		return

	puede_atacar = true


# SISTEMA DE VIDA

func recibir_dano(cantidad: int, empuje: Vector2 = Vector2.ZERO) -> void:
	if esta_muerto or invencible or atacando_cruz or reiniciando or (inmune_al_mover_cruz and animando_cruz):
		return

	vida = max(vida - cantidad, 0)
	vida_actualizada.emit(vida, vida_maxima)

	if empuje != Vector2.ZERO:
		velocidad_empuje = empuje * multiplicador_empuje

	print("Cantuña recibió ", cantidad, " de daño. Vida restante: ", vida, "/", vida_maxima)

	if vida <= 0:
		emborrachado = false
		tiempo_emborrachera = 0.0
		velocidad_empuje = Vector2.ZERO
		modulate = Color.WHITE
		morir()
		return

	invencible = true
	modulate = color_dano_cantuna

	if _debe_abortar_corrutina():
		return

	await get_tree().create_timer(tiempo_invencible).timeout

	if _debe_abortar_corrutina():
		return

	if not esta_muerto:
		if emborrachado:
			modulate = color_emborrachera_cantuna
		else:
			modulate = Color.WHITE

	invencible = false


func recuperar_vida(cantidad: int) -> void:
	if esta_muerto:
		return

	vida = min(vida + cantidad, vida_maxima)
	vida_actualizada.emit(vida, vida_maxima)

	print("Cantuña recuperó vida: ", vida, "/", vida_maxima)


func aumentar_vida_maxima(cantidad: int) -> void:
	if esta_muerto:
		return

	vida_maxima += cantidad
	vida += cantidad
	vida_actualizada.emit(vida, vida_maxima)

	print("Vida máxima aumentada: ", vida, "/", vida_maxima)


# SISTEMA DE MUERTE

func _buscar_nodo(nombre_nodo: String) -> Node:
	if _debe_abortar_corrutina():
		return null
	var arbol := get_tree()
	if not arbol:
		return null

	var escena_actual: Node = arbol.current_scene

	if escena_actual:
		var nodo := escena_actual.find_child(nombre_nodo, true, false)

		if nodo:
			return nodo

	return arbol.root.find_child(nombre_nodo, true, false)


func _ocultar_pantallas_muerte() -> void:
	var fondo := _buscar_nodo("FondoNegro") as CanvasItem
	var texto_alma := _buscar_nodo("TextoAlma") as CanvasItem
	var texto_muerte := _buscar_nodo("TextoMuerte") as CanvasItem

	if fondo:
		fondo.visible = false
		fondo.modulate = Color(1.0, 1.0, 1.0, 0.0)

		if fondo is ColorRect:
			(fondo as ColorRect).color = Color.BLACK

	if texto_alma:
		texto_alma.visible = false
		texto_alma.modulate = Color.WHITE

	if texto_muerte:
		texto_muerte.visible = false
		texto_muerte.modulate = Color.WHITE


func _secuencia_muerte() -> void:
	if secuencia_muerte_iniciada or _debe_abortar_corrutina():
		return

	secuencia_muerte_iniciada = true

	var fondo := _buscar_nodo("FondoNegro") as CanvasItem
	var texto_alma := _buscar_nodo("TextoAlma") as Label
	var texto_muerte := _buscar_nodo("TextoMuerte") as Label

	if fondo:
		var pantalla_muerte := fondo.get_parent() as CanvasLayer

		if pantalla_muerte:
			pantalla_muerte.layer = 10

		if fondo is ColorRect:
			(fondo as ColorRect).color = Color.BLACK

		fondo.visible = true
		fondo.modulate.a = 0.0

	if texto_alma:
		texto_alma.text = "Perdiste tu alma"
		texto_alma.modulate = Color.WHITE
		texto_alma.visible = true

	if texto_muerte:
		texto_muerte.visible = false

	if fondo:
		var tween := create_tween()
		tween.tween_property(fondo, "modulate:a", 1.0, duracion_oscurecer)
		await tween.finished

	if _debe_abortar_corrutina():
		return

	if texto_alma:
		texto_alma.visible = false

	await get_tree().create_timer(tiempo_mensaje_alma).timeout

	if _debe_abortar_corrutina():
		return

	if texto_muerte:
		if texto_muerte.text.strip_edges() == "":
			texto_muerte.text = "Has muerto - Pulsa R para reintentar"

		texto_muerte.modulate = Color.WHITE
		texto_muerte.visible = true


func morir() -> void:
	if esta_muerto:
		return

	esta_muerto = true
	animando_cruz = false
	atacando_cruz = false
	emborrachado = false
	tiempo_emborrachera = 0.0
	velocidad_empuje = Vector2.ZERO
	velocity = Vector2.ZERO
	_sincronizar_transform_animacion("quieto")

	if not _debe_abortar_corrutina():
		var pantalla_muerte = get_tree().get_first_node_in_group("pantalla_muerte")
		if pantalla_muerte:
			pantalla_muerte.show()
			pantalla_muerte.layer = 200

	set_physics_process(false)

	if area_cincel:
		area_cincel.monitoring = false

	if visual_cincel:
		visual_cincel.visible = false

	_secuencia_muerte()


# SISTEMA DE CORDURA

func activar_cordura() -> void:
	if cordura_activa:
		return

	cordura_activa = true
	if not _debe_abortar_corrutina():
		get_tree().set_meta("cantuna_cordura_activa", true)
	print("La cordura de Cantuña ha comenzado a disminuir.")


func _process(delta: float) -> void:
	if esta_muerto or reiniciando:
		return

	if lleva_cruz and not atacando_cruz and carga_cruz_actual < carga_cruz_maxima:
		_tiempo_carga_cruz += delta
		if _tiempo_carga_cruz >= tiempo_recarga_cruz:
			_tiempo_carga_cruz -= tiempo_recarga_cruz
			_sumar_carga_cruz(1)
	else:
		_tiempo_carga_cruz = 0.0

	if not cordura_activa:
		return

	if zonas_recuperacion > 0:
		tiempo_recuperacion += delta

		if tiempo_recuperacion >= recuperacion_cordura:
			tiempo_recuperacion -= recuperacion_cordura
			cordura_actual = min(cordura_actual + 1.0, cordura_maxima)
			cordura_actualizada.emit(cordura_actual, cordura_maxima)
			if not _debe_abortar_corrutina():
				get_tree().set_meta("cantuna_cordura_actual", cordura_actual)

			if interfaz_cordura:
				interfaz_cordura.actualizar_cordura(int(cordura_actual))

		tiempo_sin_proteccion = 0.0
		return

	if not esta_protegido():
		tiempo_sin_proteccion += delta

		if tiempo_sin_proteccion >= tiempo_perdida_cordura:
			tiempo_sin_proteccion -= tiempo_perdida_cordura
			cordura_actual = max(cordura_actual - 1.0, 0.0)
			cordura_actualizada.emit(cordura_actual, cordura_maxima)
			if not _debe_abortar_corrutina():
				get_tree().set_meta("cantuna_cordura_actual", cordura_actual)

			print("CORDURA ACTUAL: ", cordura_actual)

			if interfaz_cordura:
				interfaz_cordura.actualizar_cordura(int(cordura_actual))

			if cordura_actual <= 0.0:
				morir()
	else:
		tiempo_sin_proteccion = 0.0


func esta_protegido() -> bool:
	if esta_iluminado:
		return true

	if lleva_cruz:
		return true

	if cruz_en_suelo and is_instance_valid(cruz_en_suelo):
		var distancia: float = global_position.distance_to(cruz_en_suelo.global_position)

		if distancia <= distancia_segura_cruz:
			return true

	return false


func entrar_zona_cordura() -> void:
	zonas_recuperacion += 1
	tiempo_recuperacion = 0.0


func salir_zona_cordura() -> void:
	zonas_recuperacion = max(zonas_recuperacion - 1, 0)
	tiempo_recuperacion = 0.0


func protegido_por_cruz_en_suelo() -> bool:
	if cruz_en_suelo and is_instance_valid(cruz_en_suelo):
		var distancia: float = global_position.distance_to(
			cruz_en_suelo.global_position
		)

		return distancia <= distancia_segura_cruz

	return false


func _exit_tree() -> void:
	reiniciando = true
	set_process(false)
	set_physics_process(false)
