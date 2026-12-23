extends RefCounted
## RIW P21-P22: visual-only integration of the approved Cyber-Savanna catalog.
const ACACIA := preload("res://assets/models/cyber_savanna/PR-A01_Acacia_principal.glb")
const ACACIA_YOUNG := preload("res://assets/models/cyber_savanna/PR-A02_Acacia_joven.glb")
const ROCKS := preload("res://assets/models/cyber_savanna/PR-A03_Rocas_y_vegetacion.glb")
const PACKET := preload("res://assets/models/cyber_savanna/PR-A04_Paquete_de_datos.glb")
const MALWARE := preload("res://assets/models/cyber_savanna/PR-A05_Malware.glb")
const SHIELD := preload("res://assets/models/cyber_savanna/PR-A06_Escudo.glb")
const BOOST := preload("res://assets/models/cyber_savanna/PR-A07_Boost_de_velocidad.glb")
const TOWER := preload("res://assets/models/cyber_savanna/PR-A08_Torre_de_comunicaciones.glb")
const CLOUD := preload("res://assets/models/cyber_savanna/PR-A09_Nube_estilizada.glb")
const PICKUP_VISUAL := preload("res://scripts/3d/cyber_savanna/riw_pickup_visual.gd")

static func _model(root: Node3D, scene: PackedScene, size: Vector3, yaw: float = 0.0) -> Node3D:
	var visual := scene.instantiate() as Node3D
	visual.scale = size
	visual.rotation.y = yaw
	root.add_child(visual)
	return visual


static func _side_root(x: float, z: float, near: float, far: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(signf(x) * lerpf(near, far, clampf((absf(x) - 3.7) / 2.0, 0.0, 1.0)), 0.0, z)
	root.set_meta("riw_side_min", near)
	root.set_meta("riw_side_max", far)
	return root


static func acacia(x: float, z: float, rand: RandomNumberGenerator) -> Node3D:
	var young := rand.randf() < 0.40
	var root := _side_root(x, z, 6.0 if young else 7.0, 7.9 if young else 8.7)
	root.name = "AcaciaJoven" if young else "AcaciaPrincipal"
	var scene: PackedScene = ACACIA_YOUNG if young else ACACIA
	var size := Vector3(2.4, 2.6, 2.4) if young else Vector3(3.75, 4.4, 3.75)
	_model(root, scene, size, rand.randf_range(0.0, TAU))
	return root


static func tower(x: float, z: float, rand: RandomNumberGenerator) -> Node3D:
	var root := _side_root(x, z, 6.1, 7.8)
	root.name = "TorreComunicaciones"
	_model(root, TOWER, Vector3(2.8, 3.9, 2.8), rand.randf_range(-0.45, 0.45))
	return root


static func rocks(x: float, z: float, small: bool, rand: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "RocasVegetacion"
	root.set_meta("riw_ground_visual", true)
	root.position = Vector3(signf(x) * maxf(absf(x), 5.3), 0.0, z)
	var size := rand.randf_range(0.32, 0.55) if small else rand.randf_range(0.55, 0.85)
	_model(root, ROCKS, Vector3.ONE * size, rand.randf_range(0.0, TAU))
	return root


static func _cloud_variation(root: Node3D, rand: RandomNumberGenerator) -> void:
	var far := bool(root.get_meta("riw_far"))
	var y := rand.randf_range(7.5, 10.1) if far else rand.randf_range(5.1, 7.2)
	root.position.y = y
	root.position.z = rand.randf_range(-39.0, -26.0) if far else rand.randf_range(-22.0, -12.0)
	var size := rand.randf_range(4.8, 8.3) if far else rand.randf_range(3.3, 6.5)
	root.scale = Vector3.ONE * size
	root.rotation.y = rand.randf_range(-0.25, 0.25)
	root.set_meta("riw_cloud_y", y)
	root.set_meta("riw_cloud_time", rand.randf_range(0.0, TAU))
	root.set_meta("riw_cloud_drift", rand.randf_range(0.07, 0.15) if far else rand.randf_range(0.18, 0.32))


static func cloud(index: int, rand: RandomNumberGenerator, material: Material) -> Node3D:
	var root := Node3D.new()
	root.name = "CyberCloud%02d" % index
	var far := index >= 5
	root.set_meta("riw_far", far)
	root.position.x = -17.5 + float(index % 5) * 8.5 + rand.randf_range(-1.6, 1.6)
	_cloud_variation(root, rand)
	var visual := _model(root, CLOUD, Vector3.ONE)
	for descendant in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := descendant as MeshInstance3D
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


static func advance_cloud(root: Node3D, delta: float, rand: RandomNumberGenerator) -> void:
	var elapsed := float(root.get_meta("riw_cloud_time")) + delta
	root.set_meta("riw_cloud_time", elapsed)
	root.position.x += delta * float(root.get_meta("riw_cloud_drift"))
	root.position.y = float(root.get_meta("riw_cloud_y")) + sin(elapsed * 0.22) * 0.11
	if root.position.x > 23.0:
		root.position.x = -23.0
		_cloud_variation(root, rand)


static func attach_pickup(item: Node3D, kind: String) -> void:
	var adapter := PICKUP_VISUAL.new()
	adapter.name = "RIWPickupVisual"
	match kind:
		"packet":
			adapter.model_scene = PACKET
			adapter.kind = PICKUP_VISUAL.Kind.PACKET
			adapter.visual_scale = 0.72
		"shield":
			adapter.model_scene = SHIELD
			adapter.kind = PICKUP_VISUAL.Kind.SHIELD
			adapter.visual_scale = 0.78
		"boost":
			adapter.model_scene = BOOST
			adapter.kind = PICKUP_VISUAL.Kind.BOOST
			adapter.visual_scale = 0.76
		"malware":
			adapter.model_scene = MALWARE
			adapter.kind = PICKUP_VISUAL.Kind.MALWARE
			adapter.visual_scale = 0.80
		_:
			adapter.free()
			push_error("RIW: tipo de coleccionable desconocido: " + kind)
			return
	var cinematic := item.name == "CinematicDemoItem"
	adapter.spin_enabled = not cinematic
	adapter.bob_enabled = not cinematic
	item.add_child(adapter)
	item.set_meta("riw_new_visual", true)
