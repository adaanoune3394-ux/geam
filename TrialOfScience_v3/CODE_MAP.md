# CODE_MAP - Trial of Science (v3.0)

- res://main.tscn -> Single Node3D main scene
- res://scripts/main.gd -> Bootstrap, Compatibility glow, lights, camera, input + MobileTouchHud mount + touch MOUSE_BUTTON_LEFT guard
- res://scripts/mobile_touch_hud.gd -> Mobile-first multi-touch left thumbstick, right thumb-arc skill cluster (>=64px), iPhone safe-area padding, top-left Minimap layout
- res://scripts/arena_builder.gd -> Procedural slate/shadow textures, MultiMesh stars/asteroids, Diamond 3-lane arena, towers, reactors, covalent core
- res://scripts/hero_controller.gd -> WASD + RMB + mobile analog move, HP/Energy, EXP/Gold, radioactive aura
- res://scripts/combat_gym.gd -> 1v1 bot, mid electrons (18 max cap), T1->T10 evolution, Fallout Cloud isolation, Net Diff
- res://scripts/gym_hud.gd -> Top HUD bar (Alpha | Net Diff | Omega | Timer | Tier | Cycle | FPS | Mute), Reaction Toast
- res://scripts/minimap_hud.gd -> Interactive vector Diamond minimap (top-left mobile placement)
- res://scripts/data_loader.gd -> JSON catalog loader + catalytic reaction matcher
- res://scripts/sfx_manager.gd -> Procedural PCM16 AudioStreamWAV + Master limiter + Geiger cue
- res://scripts/game_constants.gd -> Arena dimensions, palette, balance helpers
- res://data/*.json -> en.json, balance_config.json, periodic_table.json, events_catalog.json