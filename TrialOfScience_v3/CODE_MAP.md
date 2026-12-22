# Trial of Science - Code Map (Studio OS v3.0 / M1.5 Map Lock)

## Environment & Glow Law (Locked)
- Engine: Godot v4.8.stable (Standard, Typed GDScript, NO .NET) | Renderer: gl_compatibility
- Hardware: Intel(R) UHD Graphics | 8 GB RAM | 60 FPS target | Encoding: UTF-8 without BOM
- Active Glow ONLY: glow_enabled=true, glow_intensity=0.42, glow_hdr_threshold=1.15, glow_bloom=0.08
- Focal emissive materials: SHADING_MODE_PER_PIXEL, emission >= 2.2 (ground/walls matte, NO glow)

## Locked Map Scale (18x Area Benchmark)
- Outer Diamond Radius: 142.0 units (4.25x G1 side length = 18.06x total floor area)
- Mid Lane Reactor-to-Reactor: 204.0 units (matches classic 3-lane MOBA benchmark)
- Lane Width: 9.6 units | Base High-Ground Terrace: elevated +1.0 with ramps
- Jungle: 16 beveled slate monolith walls, 4 myth camp alcoves, 2 sunken Catalytic Prism pits, 8 sensor baffles

## Active Files
| File | Responsibility |
| :--- | :--- |
| project.godot | Compatibility renderer, main_scene=res://main.tscn, 1280x720 stretch |
| main.tscn | Single Node3D root scene (zero fake uid://) |
| scripts/game_constants.gd | 18x scale layout, muted anti-slop palette, wall colliders, frozen '?' spec flags |
| scripts/arena_builder.gd | Procedural slate & blob-shadow textures, MultiMesh asteroids/stars, walls, lanes, towers, prisms, 18 electrons |
| scripts/hero_controller.gd | Test hero silhouette (2.1m scale ref), RMB/WASD movement, wall sliding, waypoint ping |
| scripts/minimap_hud.gd | Vector Diamond minimap (lanes, walls, towers, prisms, electrons, hero, cam click) |
| scripts/main.gd | Calm glow env, 2 light rig, MOBA camera follow/free/overview (V), 3-phase cycle, clean HUD |
| data/en.json | Minimal non-slop HUD strings (RTL-ready for future res://data/ar.json) |
| ASSET_CREDITS.md | Original/CC0/licensed IP log |

## Frozen Rules Index (100% Preserved - '?' Pending @DESIGN)
- 4v4 Diamond 3-Lane | Roles: Solid/Liquid/Gas/Plasma | Cultural avatars/labs (equal stats)
- Living Covalent Bond + 3-phase Stellar Cycles | Periodic Table (118 elements, cost=2x mass, T1-T10)
- Towers: Capacitor(2?) + Accelerator(2?) + Containment(3?) = 9/team (21?), Reactor(5?)
- Net Diff anti-win-trade (loser keeps positive) | Fallout Cloud buffs own team's 3 electrons ONLY
- Electrons: 3/lane/team = 18 max, evolve T1->T10 every 1:30 | Economy: EXP + Gold + capped Energy
- Loadout: Basic + Skill1 + Skill2 + Ult + Switch (20-21 skills) | Unlock: Spin/Badges/? drops (NO P2W)
- Jungle: Debunked myths + non-religious folklore + Proof Cards | Mid Boss 3x: Catalytic Prism | End Boss: Singularity Collider

## Milestone 2 Data Catalogs (@DESIGN Lock — Files on Disk, Pending G2 Engine Wiring)
- `data/balance_config.json`: Resolves all '?' flags (3+3+3=9 towers=21 pts, Reactor 5 pts + win, Net Diff, 18 electrons, T1-T10/90s, 20-21 loadout, NO P2W).
- `data/periodic_table.json`: All 118 IUPAC-verified elements, real atomic mass, unlock cost = 2x mass, matter role synergy, 37 radioactive legends, 15 heavy secrets (Z>=104), EN/AR names.
- `data/events_catalog.json`: 8-property schema, 12 catalytic reactions, 3 Stellar Cycles, 4 Covalent Bond evolutions, 6 secular debunked-myth Proof Cards, Catalytic Prism 3x, Singularity Collider.

## Gate G2 Test Gym Active Modules
- `scripts/data_loader.gd`: Loads balance/periodic_table/events JSON + real reaction lookup.
- `scripts/sfx_manager.gd`: Procedural WAV SFX + Master AudioEffectLimiter + Mute/Volume.
- `scripts/combat_gym.gd`: 1v1 Bot, 3v3 Mid electrons (18 cap preserved), T1-T10 evolution, Mid Towers, Net Diff, 12 starter elements.
- `scripts/gym_hud.gd`: Minimal top score/Net Diff bar, Mute/Volume, Reaction Toast, clickable action tray.
