extends RefCounted

const Frontier = preload("res://core/contracts/frontier.gd")

# 战役中的当代军团与当前作战单位分开。所有可写数据只存纯值。
var members: Dictionary = {}
var camp: Dictionary = {}
var choices: Dictionary = {}


func reset() -> void:
    members = {}
    camp = {}
    choices = {}


func commit_party(chapter: int, army: Array) -> void:
    if chapter < 0 or chapter in Frontier.SPECIAL:
        return
    for unit: Dictionary in army:
        if unit.team == 0 and unit.id >= 1 and unit.id <= 34:
            members[unit.id] = unit.duplicate(true)


func party() -> Array:
    var ids := members.keys()
    ids.sort()
    var result := []
    for id: int in ids:
        result.append(members[id].duplicate(true))
    return result


func snapshot() -> Dictionary:
    return {"members":members.duplicate(true),"camp":camp.duplicate(true),"choices":choices.duplicate(true)}


func restore(state: Dictionary) -> void:
    members = state.get("members",{}).duplicate(true)
    camp = state.get("camp",{}).duplicate(true)
    choices = state.get("choices",{}).duplicate(true)
