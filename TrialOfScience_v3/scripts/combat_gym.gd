class_name CombatGym
extends Node3D
## Gate G2 Test Gym: 1v1 Mid-Lane combat slice with real elemental reactions,
## Rival Bot AI, 3v3 evolving Mid electrons (keeps 18 total cap), Mid towers,
## strict Fallout Cloud team isolation, and Net Diff scoring.

signal reaction_triggered(title_en: String, title_ar: String, color: Color)
signal score_changed(alpha_pts: int, omega_pts: int, net_diff: int)

const GC := preload("res://scripts/game_constants.gd")

var _data: RefCounted
var _sfx: Node
var _hero: Node3D
var _shadow_mat: StandardMaterial3D

var alpha_score: int = 0
var omega_score: int = 0
var electron_tier: int = 1
var evolve_timer: float = 0.0
var evolve_interval: float = 90.0

var cooldowns: Dictionary = {"basic": 0.0, "s1": 0.0, "s2": 0.0, "ult": 0.0}
var active_element_idx: int = 0

var _bot: Dictionary = {}
var _units: Array[Dictionary] = []
var _towers: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _geiger_timer: float = 0.0
var _wave_respawn_a: float = 0.0
var _wave_respawn_o: float = 0.0

var _bolt_mesh: SphereMesh
var _ring_mesh: TorusMesh


func setup(data_loader: RefCounted, sfx_node: Node, hero_node: Node3D, arena_node: Node3D) -> void:
    _data = data_loader
    _sfx = sfx_node
    _hero = hero_node
    _shadow_mat = arena_node.get_shadow_material()
    evolve_interval = float(_data.balance.get("electrons", {}).get("evolve_interval_seconds", 90.0))

    # Hide static mid-lane preview orbs so live combat keeps exact 18 electron cap (3/lane/team)
    for e_entry: Dictionary in arena_node._electron_entries:
        var sp: Vector3 = e_entry["start"]
        if absf(sp.x) < 2.0:
            (e_entry["node"] as Node3D).visible = false

    _bolt_mesh = SphereMesh.new()
    _bolt_mesh.radius = 0.52
    _bolt_mesh.height = 1.04
    _bolt_mesh.radial_segments = 8
    _bolt_mesh.rings = 6

    _ring_mesh = TorusMesh.new()
    _ring_mesh.inner_radius = 1.4
    _ring_mesh.outer_radius = 1.95
    _ring_mesh.rings = 24
    _ring_mesh.ring_segments = 6

    _spawn_bot()
    _spawn_mid_tower(1, Vector3(0.0, 0.0, 60.0))
    _spawn_mid_tower(-1, Vector3(0.0, 0.0, -60.0))
    _spawn_mid_wave(1)
    _spawn_mid_wave(-1)
    _apply_hero_element()
    score_changed.emit(0, 0, 0)


func get_active_element() -> Dictionary:
    if _data.starter_elements.is_empty():
        return {"z": 1, "sym": "H", "en": "Hydrogen", "role": "gas", "rad": false, "props": ["volatile"]}
    return _data.starter_elements[active_element_idx % _data.starter_elements.size()]


func cycle_element(step: int = 1) -> Dictionary:
    if _data.starter_elements.is_empty():
        return {}
    active_element_idx = posmod(active_element_idx + step, _data.starter_elements.size())
    _apply_hero_element()
    _sfx.play_sfx("switch", 1.0 + 0.04 * float(active_element_idx))
    return get_active_element()


func force_evolve_tier() -> int:
    if electron_tier < 10:
        electron_tier += 1
        evolve_timer = 0.0
        for u: Dictionary in _units:
            _apply_tier_stats(u)
        _sfx.play_sfx("ko", 1.15)
    return electron_tier


func cast_action(kind: String, aim_world: Vector3) -> void:
    if not _hero.alive or float(cooldowns.get(kind, 0.0)) > 0.0:
        return
    var el: Dictionary = get_active_element()
    var col: Color = _role_color(str(el.get("role", "gas")), bool(el.get("rad", false)))
    var tags: Array[String] = _data.get_element_tags(el)
    var base_dir: Vector3 = _compute_aim_dir(aim_world)

    match kind:
        "basic":
            cooldowns["basic"] = 0.34
            _spawn_bolt(1, _hero.position + Vector3(0.0, 1.4, 0.0), base_dir, 36.0, 58.0, 0.9, col, tags, false)
            _sfx.play_sfx("shot", 1.0)
        "s1":
            if not _hero.spend_energy(18.0): return
            cooldowns["s1"] = 2.2
            for spread: float in [-0.16, 0.0, 0.16]:
                _spawn_bolt(1, _hero.position + Vector3(0.0, 1.4, 0.0), base_dir.rotated(Vector3.UP, spread), 34.0, 92.0, 1.1, col, tags, false)
            _sfx.play_sfx("shot", 0.85)
        "s2":
            if not _hero.spend_energy(26.0): return
            cooldowns["s2"] = 3.6
            var burst_pos: Vector3 = _hero.position + base_dir * 12.0
            burst_pos.y = 0.35
            _spawn_burst(burst_pos, col, 4.8)
            _aoe_damage(1, burst_pos, 9.5, 130.0, tags, col)
            _sfx.play_sfx("reaction", 1.1)
        "ult":
            if not _hero.spend_energy(42.0): return
            cooldowns["ult"] = 7.5
            _spawn_burst(_hero.position + Vector3(0.0, 0.4, 0.0), col, 8.5)
            _aoe_damage(1, _hero.position, 17.5, 220.0, tags, col)
            _sfx.play_sfx("reaction", 0.78)
            if bool(el.get("rad", false)):
                _sfx.play_sfx("geiger", 1.05)


func update_gym(delta: float) -> void:
    for k: String in cooldowns.keys():
        cooldowns[k] = maxf(float(cooldowns[k]) - delta, 0.0)

    var el: Dictionary = get_active_element()
    if bool(el.get("rad", false)) and _hero.alive:
        _geiger_timer -= delta
        if _geiger_timer <= 0.0:
            _geiger_timer = randf_range(0.55, 1.15)
            _sfx.play_sfx("geiger", randf_range(0.92, 1.12))

    # Electron tier evolution (every 90s from balance_config.json)
    evolve_timer += delta
    if evolve_timer >= evolve_interval and electron_tier < 10:
        force_evolve_tier()

    _update_bot(delta)
    _update_units(delta)
    _update_towers(delta)
    _update_bolts(delta)
    _update_bursts(delta)

    if _count_team_units(1) == 0:
        _wave_respawn_a += delta
        if _wave_respawn_a >= 3.5:
            _wave_respawn_a = 0.0
            _spawn_mid_wave(1)
    if _count_team_units(-1) == 0:
        _wave_respawn_o += delta
        if _wave_respawn_o >= 3.5:
            _wave_respawn_o = 0.0
            _spawn_mid_wave(-1)


func _spawn_bot() -> void:
    var root: Node3D = Node3D.new()
    root.position = Vector3(0.0, 0.0, -34.0)
    var body: CapsuleMesh = CapsuleMesh.new()
    body.radius = 0.56
    body.height = 1.92
    root.add_child(_mk(body, GC.make_matte_material(Color(0.36, 0.16, 0.28), 0.52, 0.28), Vector3(0.0, 1.05, 0.0)))
    var visor: BoxMesh = BoxMesh.new()
    visor.size = Vector3(0.6, 0.2, 0.25)
    root.add_child(_mk(visor, GC.make_focal_glow(GC.TEAM_OMEGA, 2.35), Vector3(0.0, 1.74, 0.45)))
    var sh: PlaneMesh = PlaneMesh.new()
    sh.size = Vector2(3.2, 3.2)
    root.add_child(_mk(sh, _shadow_mat, Vector3(0.0, 0.14, 0.0)))
    var hp_fill: MeshInstance3D = _attach_hp_bar(root, 3.1, 2.6, GC.TEAM_OMEGA)
    add_child(root)
    _bot = {
        "node": root, "hp_fill": hp_fill, "team": -1, "hp": 850.0, "max_hp": 850.0,
        "alive": true, "respawn": 0.0, "fire_cd": 1.2, "primed": ([] as Array[String]),
        "prime_t": 0.0, "bot_idx": 0
    }


func _spawn_mid_tower(team: int, pos: Vector3) -> void:
    var root: Node3D = Node3D.new()
    root.position = pos
    var col: Color = GC.TEAM_ALPHA if team > 0 else GC.TEAM_OMEGA
    var hp_fill: MeshInstance3D = _attach_hp_bar(root, 7.6, 4.2, col)
    var ring: TorusMesh = TorusMesh.new()
    ring.inner_radius = 16.2
    ring.outer_radius = 16.55
    ring.rings = 36
    ring.ring_segments = 6
    root.add_child(_mk(ring, GC.make_alpha_flat(col, 0.22), Vector3(0.0, 0.18, 0.0)))
    add_child(root)
    _towers.append({
        "node": root, "pos": pos, "hp_fill": hp_fill, "team": team,
        "hp": 1400.0, "max_hp": 1400.0, "alive": true, "fire_cd": 0.6,
        "score_val": int(_data.balance.get("structures", {}).get("per_team", {}).get("containment", {}).get("score_value", 3))
    })


func _spawn_mid_wave(team: int) -> void:
    var col: Color = GC.TEAM_ALPHA if team > 0 else GC.TEAM_OMEGA
    var start_z: float = 52.0 if team > 0 else -52.0
    var max_lane: int = int(_data.balance.get("electrons", {}).get("per_lane_per_team", 3))
    for i: int in range(max_lane):
        var root: Node3D = Node3D.new()
        root.position = Vector3((float(i) - 1.0) * 3.0, 0.0, start_z + float(team) * float(i) * 1.4)
        var orb: SphereMesh = SphereMesh.new()
        orb.radius = 0.72 + 0.09 * float(i)
        orb.height = orb.radius * 2.0
        orb.radial_segments = 10
        orb.rings = 8
        var mesh_n: MeshInstance3D = _mk(orb, GC.make_focal_glow(col, 2.30), Vector3(0.0, 1.05, 0.0))
        root.add_child(mesh_n)
        var sh: PlaneMesh = PlaneMesh.new()
        sh.size = Vector2(2.4, 2.4)
        root.add_child(_mk(sh, _shadow_mat, Vector3(0.0, 0.12, 0.0)))
        var hp_fill: MeshInstance3D = _attach_hp_bar(root, 2.35, 1.6, col)
        add_child(root)
        var u: Dictionary = {
            "node": root, "orb": mesh_n, "hp_fill": hp_fill, "team": team,
            "hp": 180.0, "max_hp": 180.0, "atk": 18.0, "base_r": 1.0 + 0.08 * float(i),
            "fire_cd": 0.6 + 0.2 * float(i), "alive": true, "cloud_buffed": false,
            "primed": ([] as Array[String]), "prime_t": 0.0
        }
        _apply_tier_stats(u)
        _units.append(u)


func _apply_tier_stats(u: Dictionary) -> void:
    var ecfg: Dictionary = _data.balance.get("electrons", {})
    var step: float = float(electron_tier - 1)
    var hp_m: float = 1.0 + step * (float(ecfg.get("hp_growth_per_tier_pct", 16.0)) * 0.01)
    var atk_m: float = 1.0 + step * (float(ecfg.get("atk_growth_per_tier_pct", 14.0)) * 0.01)
    var sc_m: float = 1.0 + step * (float(ecfg.get("scale_growth_per_tier_pct", 3.5)) * 0.01)
    u["max_hp"] = 180.0 * hp_m
    u["hp"] = u["max_hp"]
    u["atk"] = 18.0 * atk_m
    var orb: Node3D = u["orb"] as Node3D
    orb.scale = Vector3.ONE * (float(u["base_r"]) * sc_m)


func _update_bot(delta: float) -> void:
    if not bool(_bot["alive"]):
        _bot["respawn"] = float(_bot["respawn"]) - delta
        if float(_bot["respawn"]) <= 0.0:
            _bot["alive"] = true
            _bot["hp"] = _bot["max_hp"]
            (_bot["node"] as Node3D).visible = true
            (_bot["node"] as Node3D).position = Vector3(0.0, 0.0, -38.0)
            (_bot["hp_fill"] as MeshInstance3D).scale.x = 1.0
        return
    _decay_prime(_bot, delta)
    var bn: Node3D = _bot["node"] as Node3D
    var target_p: Vector3 = _hero.position if _hero.alive else Vector3(0.0, 0.0, 0.0)
    var dist: float = bn.position.distance_to(target_p)
    var hp_ratio: float = float(_bot["hp"]) / float(_bot["max_hp"])
    if hp_ratio < 0.28:
        bn.position.z = lerpf(bn.position.z, -58.0, clampf(delta * 1.4, 0.0, 1.0))
    elif dist > 16.0:
        var dir: Vector3 = (target_p - bn.position).normalized()
        bn.position += Vector3(dir.x, 0.0, dir.z) * 7.5 * delta
    elif dist < 10.0:
        bn.position.z -= 4.5 * delta
    bn.position.x = clampf(bn.position.x, -10.0, 10.0)
    bn.position.z = clampf(bn.position.z, -62.0, 48.0)
    bn.rotation.y = atan2(-(target_p.x - bn.position.x), -(target_p.z - bn.position.z))
    _bot["fire_cd"] = float(_bot["fire_cd"]) - delta
    if float(_bot["fire_cd"]) <= 0.0 and dist < 24.0 and _hero.alive:
        _bot["fire_cd"] = 1.65
        var bdir: Vector3 = (target_p - bn.position).normalized()
        var bot_tags: Array[String] = ["corrosive", "volatile"]
        _spawn_bolt(-1, bn.position + Vector3(0.0, 1.35, 0.0), bdir, 26.0, 34.0, 1.0, GC.TEAM_OMEGA, bot_tags, false)


func _update_units(delta: float) -> void:
    var fcfg: Dictionary = _data.balance.get("fallout_cloud", {})
    var hp_b: float = 1.0 + float(fcfg.get("hp_bonus_pct", 12.0)) * 0.01
    var atk_b: float = 1.0 + float(fcfg.get("atk_bonus_pct", 10.0)) * 0.01
    for i: int in range(_units.size() - 1, -1, -1):
        var u: Dictionary = _units[i]
        if not bool(u["alive"]):
            (u["node"] as Node3D).queue_free()
            _units.remove_at(i)
            continue
        _decay_prime(u, delta)
        var un: Node3D = u["node"] as Node3D
        var team: int = int(u["team"])
        # Strict Fallout Cloud Team Isolation: buffs ONLY its own team's electrons
        var own_base: Vector3 = Vector3(0.0, 0.0, GC.BASE_Z * float(team))
        var in_own_cloud: bool = un.position.distance_to(own_base) <= GC.FALLOUT_CLOUD_RADIUS
        u["cloud_buffed"] = in_own_cloud
        var mult_atk: float = atk_b if in_own_cloud else 1.0
        if in_own_cloud:
            u["hp"] = minf(float(u["hp"]) + 10.0 * hp_b * delta, float(u["max_hp"]))

        var enemy_pos: Vector3 = _find_nearest_enemy_pos(team, un.position, 22.0)
        if enemy_pos == Vector3.INF:
            var goal_z: float = -58.0 if team > 0 else 58.0
            var step_dir: float = signf(goal_z - un.position.z)
            un.position.z += step_dir * 6.0 * delta
        else:
            var d: float = un.position.distance_to(enemy_pos)
            if d > 8.5:
                var dir: Vector3 = (enemy_pos - un.position).normalized()
                un.position += Vector3(dir.x, 0.0, dir.z) * 5.8 * delta
            u["fire_cd"] = float(u["fire_cd"]) - delta
            if float(u["fire_cd"]) <= 0.0 and d <= 14.0:
                u["fire_cd"] = 1.25
                var bcol: Color = GC.TEAM_ALPHA if team > 0 else GC.TEAM_OMEGA
                _spawn_bolt(team, un.position + Vector3(0.0, 1.0, 0.0), (enemy_pos - un.position).normalized(), 22.0, float(u["atk"]) * mult_atk, 0.65, bcol, [], true)


func _update_towers(delta: float) -> void:
    for t: Dictionary in _towers:
        if not bool(t["alive"]): continue
        t["fire_cd"] = float(t["fire_cd"]) - delta
        if float(t["fire_cd"]) > 0.0: continue
        var team: int = int(t["team"])
        var target: Vector3 = _find_nearest_enemy_pos(team, t["pos"], 16.5)
        if target != Vector3.INF:
            t["fire_cd"] = 1.35
            var col: Color = GC.TEAM_ALPHA if team > 0 else GC.TEAM_OMEGA
            _spawn_bolt(team, (t["pos"] as Vector3) + Vector3(0.0, 6.2, 0.0), (target - (t["pos"] as Vector3)).normalized(), 28.0, 68.0, 1.15, col, ["conductive"], true)


func _update_bolts(delta: float) -> void:
    for i: int in range(_bolts.size() - 1, -1, -1):
        var b: Dictionary = _bolts[i]
        var bn: Node3D = b["node"] as Node3D
        b["life"] = float(b["life"]) - delta
        bn.position += (b["vel"] as Vector3) * delta
        var hit: bool = false
        var team: int = int(b["team"])
        var dmg: float = float(b["dmg"])
        var tags: Array[String] = b["tags"]
        var col: Color = b["col"]

        if team > 0:
            if bool(_bot["alive"]) and _dist_xz(bn.position, (_bot["node"] as Node3D).position) < 1.9:
                _damage_bot(dmg, tags, col)
                hit = true
            if not hit:
                for u: Dictionary in _units:
                    if int(u["team"]) < 0 and bool(u["alive"]) and _dist_xz(bn.position, (u["node"] as Node3D).position) < 1.7:
                        _damage_unit(u, dmg, tags, col)
                        hit = true
                        break
            if not hit:
                for t: Dictionary in _towers:
                    if int(t["team"]) < 0 and bool(t["alive"]) and _dist_xz(bn.position, t["pos"]) < 3.6:
                        _damage_tower(t, dmg)
                        hit = true
                        break
        else:
            if _hero.alive and _dist_xz(bn.position, _hero.position) < 1.7:
                if _hero.take_damage(dmg):
                    _add_score(-1, 1)
                hit = true
            if not hit:
                for u: Dictionary in _units:
                    if int(u["team"]) > 0 and bool(u["alive"]) and _dist_xz(bn.position, (u["node"] as Node3D).position) < 1.7:
                        _damage_unit(u, dmg, tags, col)
                        hit = true
                        break
            if not hit:
                for t: Dictionary in _towers:
                    if int(t["team"]) > 0 and bool(t["alive"]) and _dist_xz(bn.position, t["pos"]) < 3.6:
                        _damage_tower(t, dmg)
                        hit = true
                        break

        if hit or float(b["life"]) <= 0.0:
            bn.queue_free()
            _bolts.remove_at(i)


func _update_bursts(delta: float) -> void:
    for i: int in range(_bursts.size() - 1, -1, -1):
        var br: Dictionary = _bursts[i]
        br["t"] = float(br["t"]) + delta
        var k: float = float(br["t"]) / 0.42
        var node: Node3D = br["node"] as Node3D
        if k >= 1.0:
            node.queue_free()
            _bursts.remove_at(i)
        else:
            node.scale = Vector3.ONE * (0.4 + k * float(br["radius"]))


func _aoe_damage(team: int, center: Vector3, radius: float, dmg: float, tags: Array[String], col: Color) -> void:
    if team > 0:
        if bool(_bot["alive"]) and _dist_xz(center, (_bot["node"] as Node3D).position) <= radius:
            _damage_bot(dmg, tags, col)
        for u: Dictionary in _units:
            if int(u["team"]) < 0 and bool(u["alive"]) and _dist_xz(center, (u["node"] as Node3D).position) <= radius:
                _damage_unit(u, dmg, tags, col)
        for t: Dictionary in _towers:
            if int(t["team"]) < 0 and bool(t["alive"]) and _dist_xz(center, t["pos"]) <= radius:
                _damage_tower(t, dmg * 0.65)


func _damage_bot(dmg: float, tags: Array[String], col: Color) -> void:
    var bonus: float = _resolve_reaction(_bot, tags, (_bot["node"] as Node3D).position, col)
    _bot["hp"] = maxf(float(_bot["hp"]) - (dmg + bonus), 0.0)
    (_bot["hp_fill"] as MeshInstance3D).scale.x = clampf(float(_bot["hp"]) / float(_bot["max_hp"]), 0.02, 1.0)
    if float(_bot["hp"]) <= 0.0:
        _bot["alive"] = false
        _bot["respawn"] = 5.0
        (_bot["node"] as Node3D).visible = false
        _hero.exp_pts += 120
        _hero.gold += 85
        _add_score(1, 2)
        _sfx.play_sfx("ko", 1.0)


func _damage_unit(u: Dictionary, dmg: float, tags: Array[String], col: Color) -> void:
    var bonus: float = _resolve_reaction(u, tags, (u["node"] as Node3D).position, col)
    u["hp"] = maxf(float(u["hp"]) - (dmg + bonus), 0.0)
    (u["hp_fill"] as MeshInstance3D).scale.x = clampf(float(u["hp"]) / float(u["max_hp"]), 0.02, 1.0)
    if float(u["hp"]) <= 0.0:
        u["alive"] = false
        if int(u["team"]) < 0:
            _hero.exp_pts += 35
            _hero.gold += 22


func _damage_tower(t: Dictionary, dmg: float) -> void:
    t["hp"] = maxf(float(t["hp"]) - dmg, 0.0)
    (t["hp_fill"] as MeshInstance3D).scale.x = clampf(float(t["hp"]) / float(t["max_hp"]), 0.02, 1.0)
    if float(t["hp"]) <= 0.0:
        t["alive"] = false
        (t["node"] as Node3D).visible = false
        _spawn_burst(t["pos"], GC.GOLD_ACCENT, 10.0)
        _sfx.play_sfx("reaction", 0.72)
        _add_score(1 if int(t["team"]) < 0 else -1, int(t["score_val"]))


func _resolve_reaction(target: Dictionary, incoming: Array[String], pos: Vector3, col: Color) -> float:
    if incoming.is_empty(): return 0.0
    var primed: Array[String] = target["primed"]
    var rule: Dictionary = _data.find_reaction(primed, incoming)
    if not rule.is_empty():
        primed.clear()
        target["prime_t"] = 0.0
        _spawn_burst(pos + Vector3(0.0, 0.6, 0.0), col, 5.2)
        _sfx.play_sfx("reaction", randf_range(0.92, 1.12))
        if str(rule.get("id", "")) == "radiation_bloom" or str(rule.get("id", "")) == "heavy_fission":
            _sfx.play_sfx("geiger", 0.95)
        if str(rule.get("id", "")) == "catalyst_echo":
            _hero.energy = minf(_hero.energy + 18.0, _hero.max_energy)
        reaction_triggered.emit(str(rule.get("en", "Reaction")), str(rule.get("ar", "")), col)
        return 95.0
    for tag: String in incoming:
        if not primed.has(tag):
            primed.append(tag)
    target["prime_t"] = 6.0
    return 0.0


func _decay_prime(target: Dictionary, delta: float) -> void:
    if float(target["prime_t"]) > 0.0:
        target["prime_t"] = float(target["prime_t"]) - delta
        if float(target["prime_t"]) <= 0.0:
            (target["primed"] as Array[String]).clear()


func _spawn_bolt(team: int, start_p: Vector3, dir: Vector3, speed: float, dmg: float, sz: float, col: Color, tags: Array[String], quiet: bool) -> void:
    var n: MeshInstance3D = _mk(_bolt_mesh, GC.make_focal_glow(col, 2.45), start_p)
    n.scale = Vector3.ONE * sz
    add_child(n)
    var d: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized()
    if d.length_squared() < 0.01: d = Vector3(0.0, 0.0, -1.0)
    _bolts.append({"node": n, "team": team, "vel": d * speed, "dmg": dmg, "tags": tags, "col": col, "life": 1.4})
    if not quiet: pass


func _spawn_burst(pos: Vector3, col: Color, radius: float) -> void:
    var n: MeshInstance3D = _mk(_ring_mesh, GC.make_focal_glow(col, 2.55), pos)
    add_child(n)
    _bursts.append({"node": n, "t": 0.0, "radius": radius})


func _find_nearest_enemy_pos(team: int, from: Vector3, max_range: float) -> Vector3:
    var best_d: float = max_range
    var best_p: Vector3 = Vector3.INF
    if team > 0 and bool(_bot["alive"]):
        var d: float = _dist_xz(from, (_bot["node"] as Node3D).position)
        if d < best_d: best_d = d; best_p = (_bot["node"] as Node3D).position
    elif team < 0 and _hero.alive:
        var dh: float = _dist_xz(from, _hero.position)
        if dh < best_d: best_d = dh; best_p = _hero.position
    for u: Dictionary in _units:
        if int(u["team"]) != team and bool(u["alive"]):
            var du: float = _dist_xz(from, (u["node"] as Node3D).position)
            if du < best_d: best_d = du; best_p = (u["node"] as Node3D).position
    for t: Dictionary in _towers:
        if int(t["team"]) != team and bool(t["alive"]):
            var dt: float = _dist_xz(from, t["pos"])
            if dt < best_d: best_d = dt; best_p = t["pos"]
    return best_p


func _compute_aim_dir(aim_world: Vector3) -> Vector3:
    var d: Vector3 = aim_world - _hero.position
    d.y = 0.0
    if d.length_squared() < 0.25:
        return Vector3(-sin(_hero.rotation.y), 0.0, -cos(_hero.rotation.y))
    return d.normalized()


func _add_score(team: int, pts: int) -> void:
    if team > 0: alpha_score += pts
    else: omega_score += pts
    score_changed.emit(alpha_score, omega_score, alpha_score - omega_score)


func _count_team_units(team: int) -> int:
    var n: int = 0
    for u: Dictionary in _units:
        if int(u["team"]) == team and bool(u["alive"]): n += 1
    return n


func _apply_hero_element() -> void:
    var el: Dictionary = get_active_element()
    _hero.apply_element_visual(_role_color(str(el.get("role", "gas")), bool(el.get("rad", false))), bool(el.get("rad", false)))


func _role_color(role: String, is_rad: bool) -> Color:
    if is_rad: return Color(0.70, 0.94, 0.24)
    match role:
        "solid": return Color(0.88, 0.68, 0.30)
        "liquid": return Color(0.18, 0.72, 0.94)
        "plasma": return Color(0.74, 0.36, 0.96)
        _: return Color(0.20, 0.86, 0.68)


func _attach_hp_bar(parent: Node3D, y: float, w: float, col: Color) -> MeshInstance3D:
    var bg: QuadMesh = QuadMesh.new()
    bg.size = Vector2(w + 0.14, 0.28)
    var bm: StandardMaterial3D = StandardMaterial3D.new()
    bm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    bm.albedo_color = Color(0.06, 0.08, 0.12)
    parent.add_child(_mk(bg, bm, Vector3(0.0, y, 0.0)))
    var fg: QuadMesh = QuadMesh.new()
    fg.size = Vector2(w, 0.20)
    var fm: StandardMaterial3D = StandardMaterial3D.new()
    fm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    fm.albedo_color = col
    fm.emission_enabled = true
    fm.emission = col
    fm.emission_energy_multiplier = 1.5
    var fill: MeshInstance3D = _mk(fg, fm, Vector3(0.0, y, 0.02))
    parent.add_child(fill)
    return fill


func _mk(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
    var n: MeshInstance3D = MeshInstance3D.new()
    n.mesh = mesh
    n.material_override = mat
    n.position = pos
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return n


func _dist_xz(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()
