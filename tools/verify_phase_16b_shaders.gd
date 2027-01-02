extends SceneTree

const KEYFRAMES_PATH: String = "res://assets/scares/shaders/keyframes.json"

var _shader_paths: Dictionary[String, String] = {
	"cctv_monitor": "res://assets/scares/shaders/cctv_monitor.gdshader",
	"xray_lightbox": "res://assets/scares/shaders/xray_lightbox.gdshader",
	"frosted_glass_shadow": "res://assets/scares/shaders/frosted_glass_shadow.gdshader",
	"hospital_stain_decal": "res://assets/scares/shaders/hospital_stain_decal.gdshader",
}


func _initialize() -> void:
	var keyframes: Dictionary = _load_json(KEYFRAMES_PATH)
	if keyframes.is_empty():
		_finish(false)
		return

	var required_ids: PackedStringArray = PackedStringArray([
		"SC_1F_01",
		"SC_1F_02",
		"SC_3F_01",
		"SC_2F_01",
		"SC_3F_03",
		"hospital_stain_decal",
	])
	for scare_id: String in required_ids:
		if not keyframes.has(scare_id):
			_finish(false)
			return

	var stain: Variant = keyframes.get("hospital_stain_decal", null)
	if not (stain is Dictionary):
		_finish(false)
		return
	var stain_spec: Dictionary = stain as Dictionary
	if str(stain_spec.get("mesh_type", "")) != "QuadMesh":
		_finish(false)
		return
	if absf(float(stain_spec.get("grounding_offset_m", 0.0)) - 0.003) > 0.000001:
		_finish(false)
		return

	var root: Node3D = Node3D.new()
	root.name = "ShaderCompileVerifier"
	root.add_to_group("phase16b_shader_verify")
	self.root.add_child(root)

	for shader_name: String in _shader_paths.keys():
		var shader_path: String = _shader_paths[shader_name]
		if not ResourceLoader.exists(shader_path):
			root.queue_free()
			_finish(false)
			return
		var shader: Shader = ResourceLoader.load(shader_path) as Shader
		if shader == null:
			root.queue_free()
			_finish(false)
			return

		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = shader
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		var mesh_instance: MeshInstance3D = MeshInstance3D.new()
		mesh_instance.name = shader_name
		mesh_instance.mesh = quad
		mesh_instance.material_override = material
		root.add_child(mesh_instance)

		var parameters: Array = shader.get_shader_uniform_list()
		if parameters.is_empty():
			mesh_instance.queue_free()
			root.queue_free()
			_finish(false)
			return
		for parameter: Variant in parameters:
			if not (parameter is Dictionary):
				mesh_instance.queue_free()
				root.queue_free()
				_finish(false)
				return
			var parameter_data: Dictionary = parameter as Dictionary
			var name: String = str(parameter_data.get("name", ""))
			if name.is_empty():
				mesh_instance.queue_free()
				root.queue_free()
				_finish(false)
				return

	root.queue_free()
	_finish(true)


static func _load_json(path: String) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	var resource: Resource = ResourceLoader.load(path)
	if resource is JSON:
		var json_resource: JSON = resource as JSON
		var data: Variant = json_resource.data
		if data is Dictionary:
			return data as Dictionary
	return {}


func _finish(success: bool) -> void:
	if success:
		print("PHASE16B_SHADERS_OK")
		quit(0)
	else:
		push_error("PHASE16B_SHADERS_FAIL")
		quit(1)
