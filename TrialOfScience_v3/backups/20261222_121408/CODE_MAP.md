# Trial of Science — Code Map (Studio OS v3.0)

## 1. Environment (Verified & Locked)
- Engine: Godot v4.8.stable.official.6b1d9928d (Standard, Typed GDScript, NO .NET)
- Renderer: OpenGL 3.3 Compatibility (`gl_compatibility`)
- Hardware Target: Intel(R) UHD Graphics | 8 GB RAM | 60 FPS target
- Encoding: UTF-8 without BOM

## 2. Compatibility Glow Law (NEVER VIOLATE)
- `glow_enabled = true` works natively in Compatibility mode.
- Ignored properties (DO NOT rely on): `glow_levels`, `glow_blend_mode`, `glow_strength`.
- Active glow controls ONLY: `glow_intensity`, `glow_hdr_threshold`, `glow_bloom`.
- Emissive `StandardMaterial3D` MUST use `BaseMaterial3D.SHADING_MODE_PER_PIXEL` (NEVER `UNSHADED`).
- `emission_energy_multiplier` MUST be `>= 2.0` (`2.6–3.8` for crisp neon bloom).

## 3. Architecture & Active Files (Milestone 1 — Gate G1)
| File | Role |
| :--- | :--- |
| `project.godot` | Compatibility renderer, `run/main_scene="res://main.tscn"`, 1280x720 canvas stretch |
| `main.tscn` | Single Node3D root scene (zero fake `uid://`, programmatic child construction) |
| `scripts/game_constants.gd` | Palette, Glow Law material factory, frozen spec constants (`?` flags preserved), lane geometry |
| `scripts/arena_builder.gd` | Builds Diamond 3-Lane Neon Arena, 18 towers, 2 Reactors, Fallout domes, Covalent Bond, Prisms, 18 electrons, starfield, Singularity horizon |
| `scripts/main.gd` | WorldEnvironment glow setup, 2 light rig, smooth isometric camera, Stellar Cycle loop, minimal RTL-ready HUD |
| `data/en.json` | Starter i18n strings (`meta.dir` ready for future `res://data/ar.json` RTL swap) |
| `ASSET_CREDITS.md` | Commercial IP hygiene log (original / CC0 / licensed ONLY) |

## 4. Frozen Game Rules Index (100% Preserved — `?` Pending @DESIGN)
- Genre & Map: 4v4 Diamond 3-Lane MOBA (Stylized 3D Dark Cosmic Neon)
- Pre-Match Roles: 4 Matter States (`Solid` / `Liquid` / `Gas` / `Plasma`)
- Avatars & Lab Themes: Cultural Scientist + matching Lab theme (100% EQUAL STATS, cosmetic only)
- Core Identity: Living Covalent Bond evolving under 3-phase Stellar Cycles
- Structures: Capacitor (`2?`) + Accelerator (`2?`) + Containment (`3?`) = `9` towers per team (`21?`), Reactor (`5?` guaranteed winner)
- Scoring: Net Diff cancels win-trading; LOSER keeps positive Net Diff
- Fallout Cloud: Buffs ONLY its own team's 3 tiered electrons (strict team isolation)
- Electrons (Minions): 3 per lane per team (`3 x 3 x 2 = 18` max). Evolve `T1 -> T10` every `1:30` (HP + ATK + slight size growth)
- Match Economy: EXP + Gold (Lab gear) + capped Energy
- Loadout: Basic + Skill1 + Skill2 + Ult + Switch tray (`20–21` brought skills)
- Jungle Camps: Debunked science myths & non-religious folklore ONLY + educational Proof Cards
- Mid Boss (3x): Catalytic Prism
- End Boss: Singularity Collider (Supernova push + Fallout Cloud neutralize + Tower EMP)
- Roster: All 118 Chemical Elements (`unlock cost = 2x Atomic Mass`, Tiers `1–10`)
- Unlock Sources (NO P2W): Spin / Badges / Match `?` drops
- Radioactive Legends: Special visual Aura + Geiger counter cue
- Heavy Elements: Secret heavy element powers
- Ethics: Zero P2W, zero secrets, debunked myths & non-religious folklore only

## 5. Planned Milestone 2 Roadmap (Next Step after Gate G1 Approval)
- `@DESIGN` Periodic Table Catalog (`res://data/elements_*.json` or split safely <= 1,000 lines) with Search-verified real atomic masses
- `@DESIGN` Events Catalog (3-phase Stellar Cycles, Living Covalent Bond evolutions, 8–15 reaction rules, Proof Cards, Catalytic Prism 3x, Singularity Collider)
- `@BUILDER` Gate G2 Test Gym: 1v1 lane combat prototype, 12 starter elements, moving units, camera focus, Geiger audio cue + AudioEffectLimiter
