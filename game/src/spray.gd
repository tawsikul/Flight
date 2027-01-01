extends Node3D
## Water thrown up where a wing tip rips through the sea: a tall plume, and foam that stays behind on the water.
var plume: CPUParticles3D; var foam: CPUParticles3D

static var blob: GradientTexture2D
## a soft round puff, bright in the middle
static func _blob() -> GradientTexture2D:
	if blob == null:
		var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		blob = GradientTexture2D.new(); blob.gradient = g; blob.fill = GradientTexture2D.FILL_RADIAL; blob.fill_from = Vector2(0.5, 0.5); blob.fill_to = Vector2(0.5, 0.0); blob.width = 64; blob.height = 64
	return blob

static func _mat(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(1, 1, 1, alpha); m.albedo_texture = _blob()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_receive_shadows = true; return m

func _ready() -> void:
	top_level = true
	plume = CPUParticles3D.new(); plume.amount = 260; plume.lifetime = 1.5; plume.local_coords = false; plume.emitting = false; plume.direction = Vector3(0, 1, 0); plume.spread = 28; plume.gravity = Vector3(0, -9.8, 0)
	plume.initial_velocity_min = 5; plume.initial_velocity_max = 14; plume.scale_amount_min = 0.8; plume.scale_amount_max = 2.2; plume.damping_min = 0.6; plume.damping_max = 1.4
	var grow := Curve.new(); grow.add_point(Vector2(0, 0.35)); grow.add_point(Vector2(0.3, 1.0)); grow.add_point(Vector2(1, 1.6)); plume.scale_amount_curve = grow
	var fade := Gradient.new(); fade.offsets = PackedFloat32Array([0, 0.15, 1]); fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)]); plume.color_ramp = fade
	var q := QuadMesh.new(); q.size = Vector2(1.6, 1.6); q.material = _mat(0.75); plume.mesh = q; add_child(plume)
	foam = CPUParticles3D.new(); foam.amount = 120; foam.lifetime = 3.2; foam.local_coords = false; foam.emitting = false; foam.direction = Vector3(0, 1, 0); foam.spread = 80; foam.gravity = Vector3(0, -1.5, 0)
	foam.initial_velocity_min = 0.3; foam.initial_velocity_max = 1.6; foam.scale_amount_min = 1.5; foam.scale_amount_max = 3.5; foam.color_ramp = fade
	var q2 := QuadMesh.new(); q2.size = Vector2(1.8, 1.8); q2.material = _mat(0.45); foam.mesh = q2; add_child(foam)

## at: where the tip is in the water, v: how fast the plane goes there (m/s), going: which way (flat)
func feed(on: bool, at: Vector3, v: float, going: Vector3) -> void:
	plume.emitting = on; foam.emitting = on
	if not on: return
	global_position = at; var k := clampf(v / 70.0, 0.25, 2.2)
	plume.direction = (Vector3(0, 1, 0) + going * 0.55).normalized(); plume.initial_velocity_min = 5 * k; plume.initial_velocity_max = 15 * k; plume.scale_amount_max = 2.2 * (0.7 + 0.5 * k)
