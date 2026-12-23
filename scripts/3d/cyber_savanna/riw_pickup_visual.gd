extends Node3D
## Visual-only animation adapter. Attach to a child of the original pickup.
## Never drive the gameplay node, collider, position, or collection logic.
enum Kind { STATIC, PACKET, MALWARE, SHIELD, BOOST }
@export var model_scene: PackedScene
@export var kind: Kind = Kind.STATIC
@export var spin_enabled := true
@export var bob_enabled := true
@export var visual_scale := 1.0

var _visual: Node3D
var _time := 0.0
var _phase := 0.0

func _ready() -> void:
	if model_scene == null:
		set_process(false)
		return
	_visual = model_scene.instantiate() as Node3D
	if _visual == null:
		set_process(false)
		return
	add_child(_visual)
	_visual.scale = Vector3.ONE * visual_scale
	# Different phases, without consuming the game's RNG state.
	_phase = float(get_instance_id() % 101) * TAU / 101.0
	if kind == Kind.MALWARE:
		for node in _visual.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			if player.has_animation("Patitas"):
				var clip := player.get_animation("Patitas")
				clip.loop_mode = Animation.LOOP_LINEAR
				player.play("Patitas")
				break
	set_process(kind != Kind.STATIC)

func _process(delta: float) -> void:
	if not is_instance_valid(_visual):
		return
	_time += delta
	var t := _time + _phase
	match kind:
		Kind.PACKET:
			if spin_enabled:
				_visual.rotation.y = t * 1.35
				_visual.rotation.z = sin(t * 1.9) * 0.075
			if bob_enabled:
				_visual.position.y = sin(t * 2.1) * 0.055 * visual_scale
		Kind.MALWARE:
			# Leg animation is embedded in the GLB as morph targets.
			# Small local body sway, not a physical displacement.
			if spin_enabled:
				_visual.rotation.y = sin(t * 2.0) * 0.16
				_visual.rotation.z = sin(t * 5.0) * 0.045
			if bob_enabled:
				_visual.position.y = sin(t * 5.0) * 0.018 * visual_scale
		Kind.SHIELD:
			if spin_enabled:
				_visual.rotation.y = t * 0.95
			if bob_enabled:
				_visual.position.y = sin(t * 2.0) * 0.045 * visual_scale
		Kind.BOOST:
			if spin_enabled:
				_visual.rotation.y = t * 1.65
				_visual.rotation.z = sin(t * 2.4) * 0.08
			if bob_enabled:
				_visual.position.y = sin(t * 2.6) * 0.06 * visual_scale
