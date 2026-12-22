class_name GameConstants
extends RefCounted
## Shared palette, Compatibility Glow Law material factories,
## frozen game-rule defaults ('?' flagged for @DESIGN), and arena coordinates.

# --- Compatibility Glow Law (VERIFIED FOR GODOT 4.8 GLES3) ---
const GLOW_INTENSITY: float = 0.90
const GLOW_HDR_THRESHOLD: float = 0.88
const GLOW_BLOOM: float = 0.22
const MIN_EMISSION_ENERGY: float = 2.2
const DEFAULT_NEON_ENERGY: float = 3.0

# --- Frozen Spec Constants ('?' values remain editable until @DESIGN locks math) ---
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

# Structure scoring placeholders ('?' — pending @DESIGN balance lock)
const SCORE_CAPACITOR_Q: int = 2
const SCORE_ACCELERATOR_Q: int = 2
const SCORE_CONTAINMENT_Q: int = 3
const TOWERS_PER_TEAM_Q: int = 9
const TOWER_TOTAL_SCORE_Q: int = 21
const REACTOR_SCORE_Q: int = 5

# --- Visual Cycle Preview ---
const STELLAR_PHASE_SECONDS: float = 10.0

# --- Diamond Arena Spatial Layout ---
const DIAMOND_FRAME_RADIUS: float = 32.0
const SLAB_TOP_RADIUS: float = 33.4
const SLAB_BOTTOM_RADIUS: float = 34.8
const BASE_Z: float = 24.2
const SIDE_CORNER_X: float = 26.2
const COVALENT_PLAZA_RADIUS: float = 5.6
const FALLOUT_CLOUD_RADIUS: float = 4.35
const PRISM_PIT_X: float = 14.2
const CAMP_QUAD_X: float = 8.4
const CAMP_QUAD_Z: float = 7.6
const SINGULARITY_POS: Vector3 = Vector3(0.0, 10.5, -42.5)

# --- Dark Cosmic Neon Palette ---
const BG_COSMIC: Color = Color(0.015, 0.020, 0.055, 1.0)
const AMBIENT_COSMIC: Color = Color(0.130, 0.165, 0.310, 1.0)
const SLAB_OBSIDIAN: Color = Color(0.045, 0.062, 0.125, 1.0)
const SLAB_INNER_DECK: Color = Color(0.068, 0.095, 0.185, 1.0)
const SLAB_SUB_RING: Color = Color(0.095, 0.130, 0.255, 1.0)
const ARMOR_CHASSIS: Color = Color(0.115, 0.145, 0.245, 1.0)
const ARMOR_DARK: Color = Color(0.060, 0.078, 0.145, 1.0)
const GRID_RIB: Color = Color(0.110, 0.205, 0.360, 1.0)

const TEAM_ALPHA: Color = Color(0.000, 0.898, 1.000, 1.0)
const TEAM_OMEGA: Color = Color(1.000, 0.231, 0.604, 1.0)
const NEUTRAL_GOLD: Color = Color(1.000, 0.785, 0.255, 1.0)
const PRISM_EMERALD: Color = Color(0.180, 1.000, 0.735, 1.0)
const MYTH_TEAL: Color = Color(0.240, 0.820, 0.860, 1.0)
const SINGULARITY_VIOLET: Color = Color(0.685, 0.285, 1.000, 1.0)
const FRAME_INDIGO: Color = Color(0.320, 0.480, 1.000, 1.0)
const STAR_COLOR: Color = Color(0.760, 0.890, 1.000, 1.0)

# --- Camera Rig Defaults ---
const CAM_START_TARGET: Vector3 = Vector3(0.0, 0.6, 0.0)
const CAM_START_DIST: float = 52.0
const CAM_MIN_DIST: float = 16.0
const CAM_MAX_DIST: float = 70.0
const CAM_START_PITCH_DEG: float = 41.5
const CAM_START_YAW_DEG: float = 0.0
const CAM_PAN_BOUND: float = 28.0


static func make_neon_material(
    color: Color,
    energy: float = DEFAULT_NEON_ENERGY,
    roughness: float = 0.22
) -> StandardMaterial3D:
    var mat: StandardMaterial3D = StandardMaterial3D.new()
    # Compatibility Glow Law: NEVER use SHADING_MODE_UNSHADED
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    mat.albedo_color = color.lerp(Color.WHITE, 0.30)
    mat.metallic = 0.08
    mat.roughness = roughness
    mat.emission_enabled = true
    mat.emission = color
    mat.emission_energy_multiplier = maxf(energy, MIN_EMISSION_ENERGY)
    return mat


static func make_matte_material(
    color: Color,
    roughness: float = 0.64,
    metallic: float = 0.38
) -> StandardMaterial3D:
    var mat: StandardMaterial3D = StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    mat.albedo_color = color
    mat.metallic = metallic
    mat.roughness = roughness
    return mat


static func make_cloud_dome_material(
    color: Color,
    alpha: float = 0.11,
    energy: float = 2.4
) -> StandardMaterial3D:
    var mat: StandardMaterial3D = StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    mat.cull_mode = BaseMaterial3D.CULL_BACK
    mat.albedo_color = Color(color.r, color.g, color.b, alpha)
    mat.roughness = 0.35
    mat.emission_enabled = true
    mat.emission = color
    mat.emission_energy_multiplier = maxf(energy, MIN_EMISSION_ENERGY)
    return mat


static func get_stellar_phases() -> Array[Dictionary]:
    return [
        {
            "id": "nebula",
            "color": Color(0.180, 0.860, 1.000, 1.0),
            "rim": Color(0.160, 0.360, 0.880, 1.0),
            "speed": 1.0
        },
        {
            "id": "solar_flare",
            "color": Color(1.000, 0.680, 0.180, 1.0),
            "rim": Color(0.880, 0.420, 0.160, 1.0),
            "speed": 1.45
        },
        {
            "id": "pulsar",
            "color": Color(0.790, 0.310, 1.000, 1.0),
            "rim": Color(0.580, 0.220, 0.920, 1.0),
            "speed": 2.05
        }
    ]


static func get_team_tower_specs() -> Array[Dictionary]:
    # 9 tower slots per team (3 lanes x 3 tiers) — types match frozen spec labels
    # Final per-type counts & score weights stay flagged '?' for @DESIGN tuning
    var left_start: Vector3 = Vector3(0.0, 0.0, BASE_Z)
    var left_end: Vector3 = Vector3(-SIDE_CORNER_X, 0.0, 0.0)
    var right_end: Vector3 = Vector3(SIDE_CORNER_X, 0.0, 0.0)
    return [
        {"lane": "mid", "tier": "capacitor", "pos": Vector3(0.0, 0.0, 19.0)},
        {"lane": "mid", "tier": "accelerator", "pos": Vector3(0.0, 0.0, 13.7)},
        {"lane": "mid", "tier": "containment", "pos": Vector3(0.0, 0.0, 8.6)},
        {"lane": "left", "tier": "capacitor", "pos": left_start.lerp(left_end, 0.24)},
        {"lane": "left", "tier": "accelerator", "pos": left_start.lerp(left_end, 0.50)},
        {"lane": "left", "tier": "containment", "pos": left_start.lerp(left_end, 0.76)},
        {"lane": "right", "tier": "capacitor", "pos": left_start.lerp(right_end, 0.24)},
        {"lane": "right", "tier": "accelerator", "pos": left_start.lerp(right_end, 0.50)},
        {"lane": "right", "tier": "containment", "pos": left_start.lerp(right_end, 0.76)}
    ]


static func get_electron_lane_paths(team_sign: float) -> Array[Dictionary]:
    # 3 tiered electrons per lane per team (18 max total)
    var bz: float = BASE_Z * team_sign
    var mid_a: Vector3 = Vector3(0.0, 0.68, 18.2 * team_sign)
    var mid_b: Vector3 = Vector3(0.0, 0.68, 7.6 * team_sign)
    var left_base: Vector3 = Vector3(-2.6, 0.68, (BASE_Z - 2.3) * team_sign)
    var left_tip: Vector3 = Vector3(-SIDE_CORNER_X + 2.8, 0.68, 2.5 * team_sign)
    var right_base: Vector3 = Vector3(2.6, 0.68, (BASE_Z - 2.3) * team_sign)
    var right_tip: Vector3 = Vector3(SIDE_CORNER_X - 2.8, 0.68, 2.5 * team_sign)
    return [
        {"name": "mid", "start": mid_a, "end": mid_b, "side": Vector3(1.0, 0.0, 0.0)},
        {"name": "left", "start": left_base, "end": left_tip, "side": Vector3(0.68, 0.0, 0.73 * team_sign)},
        {"name": "right", "start": right_base, "end": right_tip, "side": Vector3(-0.68, 0.0, 0.73 * team_sign)},
        {"name": "_anchor", "start": Vector3(0.0, 0.0, bz), "end": Vector3(0.0, 0.0, bz), "side": Vector3.ZERO}
    ]


static func get_myth_camp_positions() -> Array[Vector3]:
    return [
        Vector3(-CAMP_QUAD_X, 0.04, CAMP_QUAD_Z),
        Vector3(CAMP_QUAD_X, 0.04, CAMP_QUAD_Z),
        Vector3(-CAMP_QUAD_X, 0.04, -CAMP_QUAD_Z),
        Vector3(CAMP_QUAD_X, 0.04, -CAMP_QUAD_Z)
    ]
