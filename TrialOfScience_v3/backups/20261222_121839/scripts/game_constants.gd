class_name GameConstants
extends RefCounted
## Locked M1.5 map scale (4.25x G1 side = ~18x area, 204m Reactor-to-Reactor),
## muted observatory slate/brass palette (anti-slop), calm Compatibility glow,
## jungle monolith obstacle specs, and frozen '?' rule constants.

# --- Compatibility Glow Law (Restrained anti-slop tuning for GLES3) ---
const GLOW_INTENSITY: float = 0.42
const GLOW_HDR_THRESHOLD: float = 1.15
const GLOW_BLOOM: float = 0.08
const MIN_EMISSION_ENERGY: float = 2.15

# --- Frozen Spec Constants ('?' values pending @DESIGN lock) ---
const MATCH_TEAM_SIZE: int = 4
const LANE_COUNT: int = 3
const ELECTRONS_PER_LANE_PER_TEAM: int = 3
const MAX_ELECTRONS_TOTAL: int = 18
const ELECTRON_EVOLVE_SECONDS: float = 90.0
const TOTAL_ELEMENTS: int = 118
const ELEMENT_MAX_TIER: int = 10
const UNLOCK_COST_MASS_MULT: float = 2.0
const MID_BOSS_SPAWN_COUNT: int = 3
const LOADOUT_MIN_SKILLS: int = 20
const LOADOUT_MAX_SKILLS: int = 21
const SCORE_CAPACITOR_Q: int = 2
const SCORE_ACCELERATOR_Q: int = 2
const SCORE_CONTAINMENT_Q: int = 3
const TOWERS_PER_TEAM_Q: int = 9
const TOWER_TOTAL_SCORE_Q: int = 21
const REACTOR_SCORE_Q: int = 5
const STELLAR_PHASE_SECONDS: float = 12.0

# --- Locked 18x Area Diamond Map Geometry (world units ~= meters) ---
const SLAB_TOP_RADIUS: float = 142.0
const SLAB_BOTTOM_RADIUS: float = 149.0
const DIAMOND_FRAME_RADIUS: float = 136.0
const PLAYABLE_SUM_BOUND: float = 124.0
const BASE_Z: float = 102.0
const BASE_TERRACE_RADIUS: float = 22.0
const BASE_TERRACE_HEIGHT: float = 0.90
const SIDE_CORNER_X: float = 106.0
const LANE_WIDTH: float = 9.6
const COVALENT_PLAZA_RADIUS: float = 19.5
const FALLOUT_CLOUD_RADIUS: float = 18.0
const PRISM_PIT_X: float = 56.0
const CAMP_QUAD_X: float = 34.0
const CAMP_QUAD_Z: float = 31.0
const SINGULARITY_POS: Vector3 = Vector3(0.0, 22.0, -162.0)

# --- Hero & Camera Benchmarks (MOBA clarity framing) ---
const HERO_HEIGHT: float = 2.15
const HERO_RADIUS: float = 0.95
const HERO_MOVE_SPEED: float = 11.5
const HERO_START_POS: Vector3 = Vector3(0.0, 0.0, 74.0)
const CAM_PLAY_DIST: float = 34.0
const CAM_OVERVIEW_DIST: float = 228.0
const CAM_MIN_DIST: float = 16.0
const CAM_MAX_DIST: float = 248.0
const CAM_PLAY_PITCH_DEG: float = 49.0
const CAM_OVERVIEW_PITCH_DEG: float = 55.0

# --- Anti-Slop Dark Cosmic Observatory Palette (60/30/10 Value Hierarchy) ---
const BG_COSMIC: Color = Color(0.052, 0.072, 0.125, 1.0)
const AMBIENT_COOL: Color = Color(0.320, 0.375, 0.495, 1.0)
const GROUND_SLATE: Color = Color(0.118, 0.152, 0.215, 1.0)
const GROUND_JUNGLE: Color = Color(0.092, 0.124, 0.180, 1.0)
const LANE_STONE: Color = Color(0.185, 0.232, 0.312, 1.0)
const LANE_CURB: Color = Color(0.285, 0.340, 0.430, 1.0)
const WALL_BASE: Color = Color(0.098, 0.130, 0.195, 1.0)
const WALL_CAP: Color = Color(0.210, 0.265, 0.355, 1.0)
const BRASS_MUTED: Color = Color(0.620, 0.505, 0.305, 1.0)
const ARMOR_CHASSIS: Color = Color(0.200, 0.245, 0.335, 1.0)
const ARMOR_DARK: Color = Color(0.105, 0.135, 0.195, 1.0)
const BAFFLE_TEAL: Color = Color(0.145, 0.355, 0.390, 1.0)

# Controlled Focal Accents (10% screen area - never pure max RGB!)
const TEAM_ALPHA: Color = Color(0.125, 0.745, 0.855, 1.0)
const TEAM_OMEGA: Color = Color(0.845, 0.245, 0.495, 1.0)
const GOLD_ACCENT: Color = Color(0.855, 0.675, 0.295, 1.0)
const PRISM_EMERALD: Color = Color(0.145, 0.790, 0.585, 1.0)
const MYTH_TEAL: Color = Color(0.210, 0.690, 0.750, 1.0)
const SINGULARITY_VIOLET: Color = Color(0.560, 0.295, 0.855, 1.0)
const STAR_MUTED: Color = Color(0.620, 0.720, 0.860, 1.0)


static func make_matte_material(
    color: Color,
    roughness: float = 0.86,
    metallic: float = 0.14,
    tex: Texture2D = null,
    uv_scale: Vector3 = Vector3.ONE
) -> StandardMaterial3D:
    var mat: StandardMaterial3D = StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    mat.albedo_color = color
    mat.roughness = roughness
    mat.metallic = metallic
    if tex != null:
        mat.albedo_texture = tex
        mat.uv1_scale = uv_scale
        mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    return mat


static func make_focal_glow(
    color: Color,
    energy: float = 2.35,
    roughness: float = 0.32
) -> StandardMaterial3D:
    var mat: StandardMaterial3D = StandardMaterial3D.new()
    # Compatibility Glow Law: NEVER UNSHADED; keep modest energy so colors stay rich
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    mat.albedo_color = color.lerp(Color.WHITE, 0.12)
    mat.metallic = 0.12
    mat.roughness = roughness
    mat.emission_enabled = true
    mat.emission = color
    mat.emission_energy_multiplier = maxf(energy, MIN_EMISSION_ENERGY)
    return mat


static func make_alpha_flat(color: Color, alpha: float, tex: Texture2D = null) -> StandardMaterial3D:
    var mat: StandardMaterial3D = StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    mat.albedo_color = Color(color.r, color.g, color.b, alpha)
    mat.roughness = 0.90
    if tex != null:
        mat.albedo_texture = tex
    return mat


static func get_stellar_phases() -> Array[Dictionary]:
    return [
        {"id": "nebula", "color": Color(0.16, 0.74, 0.86), "rim": Color(0.28, 0.44, 0.72), "speed": 1.0},
        {"id": "solar_flare", "color": Color(0.90, 0.59, 0.22), "rim": Color(0.76, 0.46, 0.26), "speed": 1.4},
        {"id": "pulsar", "color": Color(0.64, 0.35, 0.88), "rim": Color(0.48, 0.32, 0.74), "speed": 1.85}
    ]


static func get_team_tower_specs() -> Array[Dictionary]:
    var base_pt: Vector3 = Vector3(0.0, 0.0, BASE_Z)
    var west_pt: Vector3 = Vector3(-SIDE_CORNER_X, 0.0, 0.0)
    var east_pt: Vector3 = Vector3(SIDE_CORNER_X, 0.0, 0.0)
    return [
        {"lane": "mid", "tier": "capacitor", "pos": Vector3(0.0, 0.0, 74.0)},
        {"lane": "mid", "tier": "accelerator", "pos": Vector3(0.0, 0.0, 52.0)},
        {"lane": "mid", "tier": "containment", "pos": Vector3(0.0, 0.0, 30.0)},
        {"lane": "left", "tier": "capacitor", "pos": base_pt.lerp(west_pt, 0.28)},
        {"lane": "left", "tier": "accelerator", "pos": base_pt.lerp(west_pt, 0.54)},
        {"lane": "left", "tier": "containment", "pos": base_pt.lerp(west_pt, 0.79)},
        {"lane": "right", "tier": "capacitor", "pos": base_pt.lerp(east_pt, 0.28)},
        {"lane": "right", "tier": "accelerator", "pos": base_pt.lerp(east_pt, 0.54)},
        {"lane": "right", "tier": "containment", "pos": base_pt.lerp(east_pt, 0.79)}
    ]


static func get_jungle_wall_specs() -> Array[Dictionary]:
    # Symmetric 4-quadrant walls defining authentic MOBA corridors, choke points & Prism alcove cover
    var list: Array[Dictionary] = []
    for sx: float in [-1.0, 1.0]:
        for sz: float in [-1.0, 1.0]:
            list.append({"cx": 19.5 * sx, "cz": 45.0 * sz, "sx": 9.5, "sz": 11.5, "h": 4.2})
            list.append({"cx": 42.0 * sx, "cz": 18.5 * sz, "sx": 11.5, "sz": 7.5, "h": 4.6})
            list.append({"cx": 58.0 * sx, "cz": 36.0 * sz, "sx": 10.5, "sz": 9.5, "h": 3.8})
            list.append({"cx": 26.5 * sx, "cz": 16.5 * sz, "sx": 5.8, "sz": 5.8, "h": 3.4})
    return list


static func get_myth_camp_positions() -> Array[Vector3]:
    return [
        Vector3(-CAMP_QUAD_X, 0.0, CAMP_QUAD_Z),
        Vector3(CAMP_QUAD_X, 0.0, CAMP_QUAD_Z),
        Vector3(-CAMP_QUAD_X, 0.0, -CAMP_QUAD_Z),
        Vector3(CAMP_QUAD_X, 0.0, -CAMP_QUAD_Z)
    ]


static func get_sensor_baffle_positions() -> Array[Vector3]:
    # Subtle sci-fi sight-blocker groves at classic jungle ambush intersections
    return [
        Vector3(-13.5, 0.0, 22.0), Vector3(13.5, 0.0, 22.0),
        Vector3(-13.5, 0.0, -22.0), Vector3(13.5, 0.0, -22.0),
        Vector3(-44.0, 0.0, 8.5), Vector3(44.0, 0.0, -8.5),
        Vector3(-68.0, 0.0, 14.0), Vector3(68.0, 0.0, -14.0)
    ]


static func get_electron_lane_paths(team_sign: float) -> Array[Dictionary]:
    return [
        {"name": "mid", "start": Vector3(0.0, 0.0, 79.0 * team_sign), "end": Vector3(0.0, 0.0, 23.0 * team_sign), "side": Vector3(1.0, 0.0, 0.0)},
        {"name": "left", "start": Vector3(-11.0, 0.0, (BASE_Z - 11.0) * team_sign), "end": Vector3(-SIDE_CORNER_X + 12.0, 0.0, 11.0 * team_sign), "side": Vector3(0.7, 0.0, 0.7 * team_sign)},
        {"name": "right", "start": Vector3(11.0, 0.0, (BASE_Z - 11.0) * team_sign), "end": Vector3(SIDE_CORNER_X - 12.0, 0.0, 11.0 * team_sign), "side": Vector3(-0.7, 0.0, 0.7 * team_sign)}
    ]
