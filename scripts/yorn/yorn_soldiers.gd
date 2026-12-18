## Spawns kingdom soldiers: a people look (armour from looks.json) plus its weapon in the right hand.
## Usage:  var s := YornSoldiers.spawn(people, "varrow_hammer")        # random variant 1-6
##         var s := YornSoldiers.spawn(people, "saelith_bowman", 3)     # a fixed variant
## `people` is your People node (scripts/people/people.gd). Types: varrow_shieldman, varrow_hammer, saelith_lancer, saelith_bowman.
## saelith_lancer looks have "mounted": true; seat them on a mount_courser with MountHorse.
class_name YornSoldiers

static func spawn(people: Node, type: String, variant := 0) -> Node3D:
	if variant <= 0: variant = randi_range(1, 6)
	var id := "%s_%d" % [type, variant]
	var root: Node3D = people.build(id)
	var L: Dictionary = root.get_meta("look", {})
	if L.has("weapon"):
		var w := WeaponBuilder.build(L.weapon)
		var skel: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var b := BoneAttachment3D.new(); b.name = "slot_weapon"; b.bone_name = "hand.R"
		skel.add_child(b); b.add_child(w)
		w.rotation_degrees = Vector3(-90, 0, 0)   # weapon +Y (blade up) to the hand's grip axis; adjust if your grip clip differs
	root.set_meta("kingdom", L.get("kingdom", ""))
	return root
