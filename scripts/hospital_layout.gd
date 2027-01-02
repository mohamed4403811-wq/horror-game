class_name WardHospitalLayout
extends RefCounted

const FLOOR_IDS: PackedStringArray = ["B1", "1F", "2F", "3F"]
const FLOOR_Y: PackedFloat32Array = [-4.2, 0.0, 4.2, 8.4]
const CEILING_HEIGHT := 3.5
const SLAB_THICKNESS := 0.35
const SHAFT_X0 := 5.0
const SHAFT_X1 := 9.0
const SHAFT_Z0 := -8.0
const SHAFT_Z1 := -4.0
const SHAFT_HOLE_X0 := 5.25
const SHAFT_HOLE_X1 := 8.75
const SHAFT_HOLE_Z0 := -7.75
const SHAFT_HOLE_Z1 := -4.5
const LOBBY_X0 := 4.0
const LOBBY_X1 := 10.0
const LOBBY_Z0 := -4.0
const LOBBY_Z1 := -2.1
const SHAFT_CENTER_X := 7.0
const SHAFT_CENTER_Z := -6.0
const CORRIDOR_EW_HALF := 2.1
const CORRIDOR_NS_HALF := 2.0
const WALL_THICKNESS := 0.2
const STAIR_RUN := 4.34
const STAIR_RISE := 2.1

static func floor_y(floor_id: String) -> float:
	var index := FLOOR_IDS.find(floor_id)
	if index < 0:
		return 0.0
	return float(FLOOR_Y[index])
