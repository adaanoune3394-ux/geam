class_name DataLoader
extends RefCounted
## Loads balance_config.json, periodic_table.json, events_catalog.json, and i18n JSON.

const STARTER_Z_LIST: Array[int] = [1, 6, 7, 8, 9, 11, 17, 26, 29, 35, 43, 92]

var balance: Dictionary = {}
var elements_by_z: Dictionary = {}
var starter_elements: Array[Dictionary] = []
var reaction_rules: Array[Dictionary] = []
var stellar_cycles: Array[Dictionary] = []
var i18n: Dictionary = {}


func load_all() -> void:
    balance = _read_json_dict("res://data/balance_config.json")
    i18n = _read_json_dict("res://data/en.json")

    var pt: Dictionary = _read_json_dict("res://data/periodic_table.json")
    for item: Variant in (pt.get("elements", []) as Array):
        if typeof(item) == TYPE_DICTIONARY:
            var d: Dictionary = item as Dictionary
            elements_by_z[int(d.get("z", 0))] = d

    for z: int in STARTER_Z_LIST:
        if elements_by_z.has(z):
            starter_elements.append(elements_by_z[z] as Dictionary)

    var ev: Dictionary = _read_json_dict("res://data/events_catalog.json")
    for r: Variant in (ev.get("reaction_rules", []) as Array):
        if typeof(r) == TYPE_DICTIONARY:
            reaction_rules.append(r as Dictionary)
    for sc: Variant in (ev.get("stellar_cycles", []) as Array):
        if typeof(sc) == TYPE_DICTIONARY:
            stellar_cycles.append(sc as Dictionary)


func get_element_tags(el: Dictionary) -> Array[String]:
    var tags: Array[String] = []
    var role_s: String = str(el.get("role", ""))
    if role_s != "":
        tags.append(role_s)
    if str(el.get("sym", "")) == "N":
        tags.append("inert_gas")
    for p: Variant in (el.get("props", []) as Array):
        var ps: String = str(p)
        if not tags.has(ps):
            tags.append(ps)
    return tags


func find_reaction(primed: Array[String], incoming: Array[String]) -> Dictionary:
    if primed.is_empty() or incoming.is_empty():
        return {}
    for rule: Dictionary in reaction_rules:
        var a: String = str(rule.get("a", ""))
        var b: String = str(rule.get("b", ""))
        if b == "any_reaction" or a == "any_reaction":
            continue
        if (primed.has(a) and incoming.has(b)) or (primed.has(b) and incoming.has(a)):
            return rule
    # Fallback synergy: Catalyst Echo when hitting primed target with catalytic element
    if incoming.has("catalytic"):
        for rule: Dictionary in reaction_rules:
            if str(rule.get("id", "")) == "catalyst_echo":
                return rule
    return {}


func _read_json_dict(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        push_warning("Missing JSON: " + path)
        return {}
    var raw: String = FileAccess.open(path, FileAccess.READ).get_as_text()
    var parsed: Variant = JSON.parse_string(raw)
    if typeof(parsed) == TYPE_DICTIONARY:
        return parsed as Dictionary
    return {}
