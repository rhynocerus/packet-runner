extends Node3D
## RIW Packet Runner 2.5D | P20 | Adaptador visual Meshy
## Mantiene la interfaz de Oscar; nunca altera posición, física o colisión
## del nodo jugador. Las animaciones se derivan en memoria del GLB original.

const MODEL: PackedScene = preload("res://assets/models/rhino/meshy/RIW_Rino_PacketRunner_1K_6Animaciones.glb")
const JUMP_TIME := 0.80
const LAND_TIME := 0.24
const STEER_ANGLE := 55.0
const STEER_RESPONSE := 9.0
const SAMPLE_FPS := 30.0
@export var visual_scale: float = 1.0
@export var facing_degrees: float = 0.0
@export var ground_offset: float = 0.0

var running := false
var airborne := false
var _walking := false
var _hero := false
var _steer_target := 0.0
var _steer := 0.0
var _level_cheer := false
var _cheer_left := 0.0
var _cheer_duration := 1.0
var _land_left := 0.0
var _pivot: Node3D
var _anim: AnimationPlayer
var _active := ""
var _lib: AnimationLibrary

func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.name = "RinoVisualPivot"
	add_child(_pivot)
	_pivot.scale = Vector3.ONE * visual_scale
	_pivot.position.y = ground_offset
	var model := MODEL.instantiate() as Node3D
	model.name = "RinoMeshy"
	_pivot.add_child(model)
	for node in model.find_children("*", "AnimationPlayer", true, false):
		_anim = node as AnimationPlayer
		break
	if not is_instance_valid(_anim):
		push_error("RIW P20: falta AnimationPlayer")
		return
	for clip in ["Idle", "Walking", "Running", "Jump", "Jump_Run", "Victory"]:
		if not _anim.has_animation(clip):
			push_error("RIW P20: falta clip " + clip)
			_anim = null
			return
	_lib = AnimationLibrary.new()
	# Las animaciones fuente no se alteran: biblioteca local derivada.
	_make_clip("Idle", "Idle", 0.0, 2.0, true)
	_make_clip("Walking", "Walking", 0.0, 1.033333, true)
	_make_clip("Running", "Running", 0.0, 0.633333, true)
	_make_clip("Air", "Jump", 0.43, 1.20, false)
	_make_clip("Landing", "Jump_Run", 0.30, 0.65, false)
	_make_clip("CheerShort", "Victory", 0.0, 1.15, false)
	_make_clip("CheerLevel", "Victory", 0.0, 2.20, false)
	_make_clip("Hero", "Victory", 3.82, 3.87, false)
	_anim.add_animation_library("riw_p20", _lib)
	_resolve_animation()
	print("RIW P20: Rino Meshy listo. Clips fuente: ", _anim.get_animation_list())

func _make_clip(name: String, source_name: String, start: float, finish: float, loop: bool) -> void:
	var source := _anim.get_animation(source_name)
	finish = minf(finish, source.length)
	var duration := maxf(finish - start, 0.033333)
	var clip := Animation.new()
	clip.length = duration
	clip.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var steps := maxi(1, int(ceil(duration * SAMPLE_FPS)))
	for i in range(source.get_track_count()):
		var type := source.track_get_type(i)
		if type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var track := clip.add_track(type)
		var track_path := source.track_get_path(i)
		clip.track_set_path(track, track_path)
		clip.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		var hips := str(track_path).ends_with("mixamorig_Hips")
		for j in range(steps + 1):
			var t := duration * float(j) / float(steps)
			var sample := clampf(start + t, 0.0, source.length)
			match type:
				Animation.TYPE_POSITION_3D:
					var v := source.position_track_interpolate(i, sample)
					if hips:
						# Coordenadas del rig Meshy en cm; evita sumar desplazamiento
						# horizontal y altura del salto a la física del juego.
						v.x = 2.0 + (v.x - 2.0) * 0.22
						v.z = -3.1 + (v.z + 3.1) * 0.22
						if name == "Air":
							v.y = 87.0 + (v.y - 87.0) * 0.15
						elif name.begins_with("Cheer") or name == "Hero":
							v.y = 87.0 + (v.y - 87.0) * 0.55
					clip.position_track_insert_key(track, t, v)
				Animation.TYPE_ROTATION_3D:
					clip.rotation_track_insert_key(track, t, source.rotation_track_interpolate(i, sample))
				Animation.TYPE_SCALE_3D:
					clip.scale_track_insert_key(track, t, source.scale_track_interpolate(i, sample))
	clip.resource_name = name
	_lib.add_animation(name, clip)

func _play(name: String, duration: float = 0.0, blend: float = 0.12, restart: bool = false) -> void:
	if not is_instance_valid(_anim) or not is_instance_valid(_lib):
		return
	if _active == name and not restart:
		return
	var full := StringName("riw_p20/" + name)
	var speed := 1.0
	if duration > 0.0:
		speed = _lib.get_animation(name).length / duration
	if restart and _active == name:
		_anim.stop(true)
	_active = name
	_anim.play(full, blend, speed)

func _resolve_animation(restart_cheer: bool = false) -> void:
	if airborne:
		_play("Air", JUMP_TIME, 0.045)
	elif _cheer_left > 0.0:
		var name := "CheerShort" if _cheer_duration <= 1.2 else "CheerLevel"
		_play(name, maxf(_cheer_left, 0.1), 0.10, restart_cheer)
	elif _hero:
		_play("Hero", 0.0, 0.16)
	elif running and _land_left > 0.0:
		_play("Landing", LAND_TIME, 0.05)
	elif running:
		_play("Walking" if _walking else "Running", 0.0, 0.12)
	else:
		_play("Idle", 0.0, 0.16)

func set_running(value: bool) -> void:
	var previous := running
	running = value
	if value:
		_walking = false
		# Reinicio desde menú: el nodo ya está en el suelo.
		if not previous and airborne and position.y <= 0.005:
			airborne = false
			_land_left = 0.0
			_active = ""
		elif not previous and airborne and is_instance_valid(_anim):
			_anim.play(StringName("riw_p20/Air"), 0.0, _lib.get_animation("Air").length / JUMP_TIME)
	elif not _hero:
		_land_left = 0.0
		if airborne and is_instance_valid(_anim):
			_anim.pause()
			return
		_cheer_left = 0.0
		_level_cheer = false
	_resolve_animation()

func set_walking(value: bool) -> void:
	# Disponible para P24; la intro original no necesita llamarlo aún.
	_walking = value
	running = value
	_resolve_animation()

func set_airborne(value: bool) -> void:
	if airborne == value:
		return
	airborne = value
	if value:
		_land_left = 0.0
		_active = ""
	else:
		_land_left = LAND_TIME if running else 0.0
	_resolve_animation()

func set_steering(value: float) -> void:
	_steer_target = clampf(value, -1.0, 1.0)

func set_hero_pose(value: bool) -> void:
	_hero = value
	_resolve_animation()

func celebrate(duration: float = 1.2) -> void:
	if _level_cheer and _cheer_left > 0.0:
		return
	_cheer_duration = maxf(duration, 0.2)
	_cheer_left = _cheer_duration
	_resolve_animation(true)

func celebrate_level(duration: float = 1.85) -> void:
	_level_cheer = true
	_cheer_duration = maxf(duration, 0.2)
	_cheer_left = _cheer_duration
	_resolve_animation(true)

func _process(delta: float) -> void:
	if not is_instance_valid(_pivot) or not is_instance_valid(_anim):
		return
	if airborne and not running:
		if position.y > 0.005:
			return
		airborne = false
		_active = ""
		_resolve_animation()
	_steer = lerpf(_steer, _steer_target, clampf(delta * STEER_RESPONSE, 0.0, 1.0))
	var turn := 0.0
	var hop := 0.0
	if _level_cheer and _cheer_left > 0.0 and not airborne:
		var phase := clampf(1.0 - _cheer_left / _cheer_duration, 0.0, 1.0)
		var wave := sin(phase * PI)
		turn = 165.0 * wave
		hop = 0.07 * wave
	_pivot.rotation.y = deg_to_rad(facing_degrees + _steer * STEER_ANGLE + turn)
	_pivot.position.y = ground_offset + hop
	var old_cheer := _cheer_left
	var old_land := _land_left
	_cheer_left = maxf(_cheer_left - delta, 0.0)
	_land_left = maxf(_land_left - delta, 0.0)
	if old_cheer > 0.0 and _cheer_left <= 0.0:
		_level_cheer = false
		_resolve_animation()
	if old_land > 0.0 and _land_left <= 0.0:
		_resolve_animation()

func riw_current_clip() -> String:
	return _active
