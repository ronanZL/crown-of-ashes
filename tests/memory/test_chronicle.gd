extends SceneTree

const Trial = preload("res://core/contracts/trial.gd")
const Combat = preload("res://core/combat/combat.gd")
var checks := 0
var failures := 0


class TestBook extends "res://memory/chronicle.gd":
    var root: String

    func _init(folder: String) -> void:
        root = folder

    func _directory() -> String:
        return root


func _init() -> void:
    var folder := OS.get_environment("TEMP").replace("\\", "/").path_join(
        "ashes-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
    if not folder.is_absolute_path() or DirAccess.dir_exists_absolute(folder) \
            or DirAccess.make_dir_absolute(folder) != OK:
        push_error("无法隔离存档目录")
        quit(1)
        return
    var book := TestBook.new(folder)
    _slots(book)
    _replay(book)
    _damage(book)
    for name: String in DirAccess.get_files_at(folder):
        DirAccess.remove_absolute(folder.path_join(name))
    _check(DirAccess.remove_absolute(folder) == OK, "清理隔离目录")
    print("memory: %d checks, %d failures" % [checks, failures])
    quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func _state(turn: int = 1) -> Dictionary:
    var army := Trial.roster()
    army[3].pos = Vector2i(3, 5)
    var cells: Array[Vector2i] = [Vector2i(0, 1)]
    return {
        "chapter": 0, "turn": turn, "army": army, "average": 1,
        "seed_value": 9223372036854775807, "rng_state": -8164365841093123456,
        "flags": {Vector2i(1, 2): [{"saved": false}]}, "cells": cells,
        "inventory": {1: [14, 2]}, "streams": {"loot": [71, 3]},
        "visibility": [PackedByteArray([1, 0, 1])],
    }


func _slots(book: TestBook) -> void:
    _check(book.load_slot("suspend").is_empty() and book.last_error != "", "空槽")
    var slots := ["suspend", "auto_1", "auto_2", "auto_3"]
    for i: int in range(1, 13):
        slots.append("manual_%02d" % i)
    for i: int in slots.size():
        _check(book.save_slot(slots[i], _state(i + 1)) == OK, slots[i])
    for i: int in slots.size():
        var loaded := book.load_slot(slots[i])
        _check(loaded == _state(i + 1) and loaded.cells.is_typed() and book.last_error == "", slots[i])
    for slot: String in ["", "manual_1", "manual_00", "manual_13", "auto_4", "../auto_1",
            "user://suspend", "suspend\n", "C:\\suspend", "auto_1.sav"]:
        _check(book.save_slot(slot, _state()) != OK and book.last_error != "", "禁止写入 " + slot)
        _check(book.load_slot(slot).is_empty() and book.last_error != "", "禁止读取 " + slot)
    var bad := _state()
    bad.flags.extra = [RefCounted.new()]
    _check(book.save_slot("auto_1", bad) != OK, "拒绝嵌套对象")
    bad.erase("rng_state")
    bad.flags.clear()
    _check(book.save_slot("auto_1", bad) != OK and book.load_slot("auto_1") == _state(2), "缺少随机进度")


func _fight(state: Dictionary) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = state.seed_value
    rng.state = state.rng_state
    var events := Combat.resolve(state.army[0], state.army[3], Trial.ROWS, rng)
    state.rng_state = rng.state
    return events


func _replay(book: TestBook) -> void:
    book.reset()
    _check(book.remaining == 5 and not book.can_undo(), "默认余额")
    book.reset(3)
    book.record(_state())
    var state := _state(2)
    book.record(state)
    var events := _fight(state)
    var after: int = state.rng_state
    _check(not events.is_empty() and after != _state().rng_state, "实际交战推进随机流")
    state.army[0].hp = 0
    state.flags[Vector2i(1, 2)][0].saved = true
    state.inventory[1][0] -= 1
    state.cells.clear()
    state.visibility[0][0] = 0
    state.streams.loot[1] += 1
    _check(book.save_slot("suspend", state) == OK, "存储战败前后状态")
    var fresh := TestBook.new(book.root)
    _check(fresh.load_slot("suspend") == state and fresh.can_undo(), "新实例读档")
    var restored := fresh.undo()
    _check(restored == _state(2) and fresh.remaining == 2, "完整回滚并扣费")
    _check(_fight(restored) == events and restored.rng_state == after, "同一交战不能重抽")
    fresh.record(_state(9))
    _check(fresh.save_slot("suspend", restored) == OK, "保存新分支")
    _check(book.load_slot("suspend") == restored and book.remaining == 2, "读档恢复余额")
    _check(book.undo() == _state(9) and book.remaining == 1, "丢弃旧分支")
    _check(book.undo() == _state() and book.remaining == 0, "多次回溯不恢复余额")
    book.record(state)
    _check(not book.can_undo() and book.undo().is_empty() and book.remaining == 0, "用尽次数")
    book.reset(1)
    book.record(_state())
    book.record(_state(3))
    _check(book.undo() == _state(3) and not book.can_undo(), "保留最近边界")
    book.reset(0)
    book.record(state)
    _check(not book.can_undo(), "禁用回溯")
    _check(book.save_slot("auto_3", state) == OK and fresh.load_slot("auto_3") == state
        and fresh.remaining == 0 and not fresh.can_undo(), "零余额读档")
    book.reset()
    book.record(_state())
    var village := _state()
    village.chapter = 1
    village.flags.bruno = true
    book.record(village)
    _check(book.save_slot("manual_12", village) == OK and fresh.load_slot("manual_12") == village
        and fresh.undo() == village and not fresh.can_undo(), "第一章回溯不能跨战斗")
    book.reset()


func _write(path: String, bytes: PackedByteArray) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    _check(file != null and file.store_buffer(bytes), "写入测试样本")
    file.close()


func _damage(book: TestBook) -> void:
    var path := book.root.path_join("manual_01.sav")
    book.record(_state(4))
    _check(book.save_slot("manual_01", _state(5)) == OK, "第二次保存")
    _check(book.save_slot("manual_01", _state(6)) == OK, "轮换备份")
    var bytes := FileAccess.get_file_as_bytes(path)
    var damaged := bytes.duplicate()
    damaged[40] ^= 1
    _write(path, damaged)
    _check(book.load_slot("manual_01") == _state(5) and book.can_undo(), "校验失败恢复备份")
    _check(book.save_slot("manual_01", _state(7)) == OK, "损坏后重存")
    DirAccess.remove_absolute(path)
    _check(book.load_slot("manual_01") == _state(5), "主档丢失时仍有完整备份")
    for offset: int in [4, 8, 12]:
        var future := bytes.duplicate()
        future.encode_u32(offset, 100)
        _write(path, future)
        _check(book.load_slot("manual_01").is_empty() and book.last_error != "", "未来版本拒绝读取")
        _check(book.save_slot("manual_01", _state()) != OK and FileAccess.get_file_as_bytes(path) == future,
            "禁止覆盖新版本")
    var newer := FileAccess.get_file_as_bytes(path)
    _write(path + ".bak", newer)
    _write(path, bytes)
    _check(book.save_slot("manual_01", _state()) != OK and FileAccess.get_file_as_bytes(path + ".bak") == newer,
        "不能轮换未来版本备份")
    _write(path + ".bak", damaged)
    _write(path, bytes.slice(0, 9))
    _check(book.load_slot("manual_01").is_empty() and book.last_error != "", "双份损坏")
    _check(book.remaining == 5 and book.undo() == _state(4), "读档失败不修改内存")
    var invalid := book._encode({"current": _state(), "history": [{}], "remaining": 1})
    _write(path, invalid)
    _check(book.load_slot("manual_01").is_empty(), "摘要正确但历史无效")
    _write(path, bytes)
    DirAccess.make_dir_absolute(path + ".tmp")
    _check(book.save_slot("manual_01", _state()) != OK and FileAccess.get_file_as_bytes(path) == bytes,
        "临时文件创建失败保留原档")
    DirAccess.remove_absolute(path + ".tmp")
