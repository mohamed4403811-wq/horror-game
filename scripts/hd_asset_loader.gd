class_name HDAssetLoader
extends RefCounted
## Optional HD overrides from res://assets/hd/. Every method falls back silently when absent.

const TEXTURE_ROOT: String = "res://assets/hd/textures/"
const MODEL_ROOT: String = "res://assets/hd/models/"
const AUDIO_ROOT: String = "res://assets/hd/audio/"
const MOUNT_NAME: String = "HDModel"
## Meshes in this group (CCTV screens, LEDs) stay visible when a prop is replaced.
const KEEP_GROUP: StringName = &"hd_keep"

static var _materials: Dictionary[String, StandardMaterial3D] = {}


static func try_load_hd_material(surface_id: String, fallback_mat: StandardMaterial3D, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var metallic: float = fallback_mat.metallic if fallback_mat != null else 0.0
	var key: String = "%s|%s|%.3f" % [surface_id, uv_scale, metallic]
	if _materials.has(key):
		return _materials[key]

	var folder: String = TEXTURE_ROOT + surface_id + "/"
	var albedo: Texture2D = _load_texture(folder + "albedo")
	if albedo == null:
		return fallback_mat

	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = albedo
	material.metallic = metallic
	material.uv1_triplanar = true
	material.uv1_scale = uv_scale

	var normal: Texture2D = _load_texture(folder + "normal_gl")
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal

	var roughness: Texture2D = _load_texture(folder + "roughness")
	if roughness != null:
		material.roughness = 1.0
		material.roughness_texture = roughness
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	var ao: Texture2D = _load_texture(folder + "ao")
	if ao != null:
		material.ao_enabled = true
		material.ao_texture = ao
		material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	_materials[key] = material
	return material


static func try_mount_hd_prop(prop_root: Node3D, prop_id: String, procedural_meshes: Node3D, target_height: float = -1.0) -> bool:
	if prop_root == null:
		return false
	if prop_root.has_node(NodePath(MOUNT_NAME)):
		return true
	var path: String = MODEL_ROOT + prop_id + ".glb"
	if not ResourceLoader.exists(path):
		return false
	var scene: PackedScene = ResourceLoader.load(path) as PackedScene
	if scene == null:
		return false
	var instance: Node = scene.instantiate()
	var model: Node3D = instance as Node3D
	if model == null:
		instance.free()
		return false

	# Measure in the parent's axes so a tipped-over prop_root still grounds correctly.
	var upright: Transform3D = Transform3D(prop_root.transform.basis.orthonormalized(), Vector3.ZERO)
	var boxes: Array[AABB] = []
	_collect_bounds(model, upright, boxes)
	if boxes.is_empty():
		model.free()
		return false
	var bounds: AABB = boxes[0]
	for index: int in range(1, boxes.size()):
		bounds = bounds.merge(boxes[index])

	var factor: float = 1.0
	if target_height > 0.0 and bounds.size.y > 0.0001:
		factor = target_height / bounds.size.y
	var center: Vector3 = bounds.get_center()
	var shift: Vector3 = Vector3(-center.x, -bounds.position.y, -center.z) * factor
	var fit: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * factor), upright.basis.inverse() * shift)

	model.transform = fit * model.transform
	model.name = MOUNT_NAME
	prop_root.add_child(model)
	if procedural_meshes != null:
		_hide_meshes(procedural_meshes, model)
	return true


static func try_load_hd_audio(audio_id: String, fallback_stream: AudioStream) -> AudioStream:
	var path: String = AUDIO_ROOT + audio_id + ".wav"
	if not ResourceLoader.exists(path):
		return fallback_stream
	var stream: AudioStream = ResourceLoader.load(path) as AudioStream
	return stream if stream != null else fallback_stream


static func _load_texture(base_path: String) -> Texture2D:
	for extension: String in [".png", ".jpg"]:
		var path: String = base_path + extension
		if ResourceLoader.exists(path):
			return ResourceLoader.load(path) as Texture2D
	return null


static func _collect_bounds(node: Node, parent_xform: Transform3D, boxes: Array[AABB]) -> void:
	var xform: Transform3D = parent_xform
	var spatial: Node3D = node as Node3D
	if spatial != null:
		xform = parent_xform * spatial.transform
	var mesh_node: MeshInstance3D = node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		boxes.append(xform * mesh_node.get_aabb())
	for child: Node in node.get_children():
		_collect_bounds(child, xform, boxes)


## Hides geometry only: StaticBody3D, collision shapes and lights keep working.
static func _hide_meshes(node: Node, mounted: Node) -> void:
	if node == mounted or node.is_in_group(KEEP_GROUP):
		return
	if node is MeshInstance3D or node is MultiMeshInstance3D or node is CSGShape3D:
		# layers = 0 (not visible = false) so lights or screens parented to a mesh stay on.
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		geometry.layers = 0
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_hide_meshes(child, mounted)
