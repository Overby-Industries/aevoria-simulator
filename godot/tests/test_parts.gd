extends RefCounted

## The part catalog and PartAssembler: every part builds, and the parts on a
## hull's fore/aft sockets actually touch the hull they're attached to.

const PartCatalog = preload("res://scripts/part_catalog.gd")
const CameraFraming = preload("res://scripts/camera_framing.gd")

const ROOT_HULLS = ["hull_mk1", "ssto_hull_helga", "tube_rocket_hull_mk1", "drift_hull_mk1"]
const SKIN = {"seed": 1, "frequency": 0.06, "dark_color": "#203040", "base_color": "#607890", "highlight_color": "#c0d0e0"}

var runner

func _assembler() -> PartAssembler:
	var assembler := PartAssembler.new()
	assembler.part_library = PartCatalog.build_demo_catalog()
	runner.add_child(assembler)
	return assembler

func _build(assembler: PartAssembler, hull_id: String, attachments: Array) -> Node3D:
	var blueprint := AssemblyBlueprint.new()
	blueprint.ship_id = "Test"
	blueprint.root_part_id = hull_id
	blueprint.attachments = attachments
	blueprint.skin_recipe = SKIN
	var ship := assembler.assemble(blueprint)
	runner.add_child(ship)
	return ship

func _bounds(node: Node) -> AABB:
	return CameraFraming.compute_bounds([node])["aabb"]

func test_every_part_builds_a_mesh() -> void:
	for part in PartCatalog.build_demo_catalog():
		var node: Node3D = part.build_mesh_node()
		runner.add_child(node)
		runner.check(_bounds(node).has_volume(), "%s has a visible shape" % part.part_id)
		node.free()

func test_drill_and_thruster_touch_every_hull() -> void:
	var assembler := _assembler()
	for hull_id in ROOT_HULLS:
		var bare := _build(assembler, hull_id, [])
		var hull := _bounds(bare)
		bare.free()
		var ship := _build(assembler, hull_id, [
			{"attach_id": "drill", "parent_id": "root", "socket_id": "fore", "part_id": "drill_arm_mk1"},
			{"attach_id": "thruster", "parent_id": "root", "socket_id": "aft", "part_id": "thruster_mk1"},
		])
		var drill := _bounds(ship.get_child(-2))
		var thruster := _bounds(ship.get_child(-1))
		runner.check(drill.intersects(hull), "%s: the drill arm touches the hull" % hull_id)
		runner.check(thruster.intersects(hull), "%s: the thruster touches the hull" % hull_id)
		runner.check(drill.position.z < hull.position.z, "%s: the drill arm reaches past the nose" % hull_id)
		runner.check(hull.size.z > hull.size.y, "%s: the hull lies along its sockets" % hull_id)
		ship.free()
	assembler.free()

## The sockets assume the nose at -18.29 and the tail at +18.29.
func test_helga_model_fits_its_sockets() -> void:
	var assembler := _assembler()
	var ship := _build(assembler, "ssto_hull_helga", [])
	var body := ship.find_child("Body", true, false) as MeshInstance3D
	runner.check(body != null, "the imported model is in use, not the fallback shape")
	if body != null:
		var bounds := _bounds(body)
		runner.check(absf(bounds.position.z + 18.29) < 0.05, "nose at %.2f" % bounds.position.z)
		runner.check(absf(bounds.end.z - 18.29) < 0.05, "tail at %.2f" % bounds.end.z)
		runner.check(absf(_bounds(ship).size.x - 30.48) < 0.1, "wingspan %.2f" % _bounds(ship).size.x)
	ship.free()
	assembler.free()

## Helga's export has no UVs, so its skin has to be projected on.
func test_skin_reaches_meshes_without_uvs() -> void:
	var assembler := _assembler()
	var ship := _build(assembler, "ssto_hull_helga", [
		{"attach_id": "thruster", "parent_id": "root", "socket_id": "aft", "part_id": "thruster_mk1"},
	])
	for mesh_instance in ship.find_children("*", "MeshInstance3D", true, false):
		var material := mesh_instance.material_override as StandardMaterial3D
		runner.check(material != null and material.albedo_texture != null, "%s is skinned" % mesh_instance.name)
		var uvs = mesh_instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		if material != null:
			runner.check_equal(material.uv1_triplanar, uvs == null or uvs.is_empty(), "%s projected" % mesh_instance.name)
	ship.free()
	assembler.free()

## Every mount on the habitat ring has a part that fits it, and each part
## touches the ring from its own side.
func test_habitat_ring_takes_every_service() -> void:
	var assembler := _assembler()
	var bare := _build(assembler, "habitat_ring_mk1", [])
	var ring := _bounds(bare)
	bare.free()
	var mounts = {"power_mount": "power_cell_mk1", "sanitation_mount": "waste_recycler_mk1", "medbay_mount": "medbay_mk1", "comms_mount": "comms_relay_mk1"}
	var library = PartCatalog.build_demo_catalog()
	for socket_id in mounts:
		var part = library.filter(func(candidate): return candidate.part_id == mounts[socket_id])[0]
		var socket = library.filter(func(candidate): return candidate.part_id == "habitat_ring_mk1")[0].sockets.filter(
			func(candidate): return candidate["id"] == socket_id)[0]
		runner.check(socket["accepts"] & (1 << part.category) != 0, "%s takes %s" % [socket_id, part.part_id])
		var ship := _build(assembler, "habitat_ring_mk1", [
			{"attach_id": "part", "parent_id": "root", "socket_id": socket_id, "part_id": part.part_id}])
		runner.check(_bounds(ship.get_child(-1)).intersects(ring), "%s touches the ring" % part.part_id)
		ship.free()
	assembler.free()
