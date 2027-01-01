extends SceneTree

const MANIFEST_PATH: String = "res://assets/hd/manifest.json"
const DECAL_MANIFEST_PATH: String = "res://assets/hd/decals/manifest.json"


func _initialize() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH) or not FileAccess.file_exists(DECAL_MANIFEST_PATH):
		print("HD_PACK_FAIL: missing HD manifest")
		quit(1)
		return
	var paths: Array[String] = [
		"res://assets/hd/models/doctor_office.glb",
		"res://assets/hd/models/overturned_guard_chair.glb",
		"res://assets/hd/models/electrical_panel_s09.glb",
		"res://assets/hd/models/nurse_station.glb",
		"res://assets/hd/models/instrument_trolley.glb",
		"res://assets/hd/audio/ward_roomtone_hq.wav",
		"res://assets/hd/audio/electrical_buzz_hq.wav",
		"res://assets/hd/audio/fluorescent_drone_hq.wav",
		"res://assets/hd/audio/basement_hum_hq.wav",
		"res://assets/hd/decals/sign_ward9.png",
		"res://assets/hd/decals/sign_security.png",
		"res://assets/hd/decals/sign_exam.png",
		"res://assets/hd/decals/sign_s09_warning.png",
		"res://assets/hd/decals/decal_water_leak.png",
		"res://assets/hd/decals/decal_floor_grime.png",
		"res://assets/hd/decals/decal_scratch_marks.png",
		"res://assets/hd/decals/decal_s09_wall_note.png",
	]
	var surfaces: PackedStringArray = [
		"hospital_wall",
		"concrete_floor",
		"old_tiles",
		"medical_steel",
		"dark_wood",
		"dirty_fabric",
		"basement_wet_concrete",
	]
	var maps: PackedStringArray = ["albedo", "normal_gl", "roughness", "ao"]
	for surface: String in surfaces:
		for map_name: String in maps:
			var base: String = "res://assets/hd/textures/" + surface + "/" + map_name
			var found: bool = false
			for extension: String in [".png", ".jpg"]:
				var candidate: String = base + extension
				if ResourceLoader.exists(candidate):
					paths.append(candidate)
					found = true
					break
			if not found:
				print("HD_PACK_FAIL: missing PBR " + base)
				quit(1)
				return
	for path: String in paths:
		if not ResourceLoader.exists(path):
			print("HD_PACK_FAIL: missing " + path)
			quit(1)
			return
		var resource: Resource = ResourceLoader.load(path)
		if resource == null:
			print("HD_PACK_FAIL: unloadable " + path)
			quit(1)
			return
		resource = null
	print("HD_PACK_OK")
	quit(0)
