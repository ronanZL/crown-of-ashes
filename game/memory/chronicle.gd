extends RefCounted

# M2 每个行动边界保存全量数据，余额不属于可回溯的战局。
const SLOTS := [
    "manual_01", "manual_02", "manual_03", "manual_04", "manual_05", "manual_06",
    "manual_07", "manual_08", "manual_09", "manual_10", "manual_11", "manual_12",
    "auto_1", "auto_2", "auto_3", "suspend",
]
const MAGIC := 0x414F4343
const SCHEMA := 1
const CONTENT := 1
const BUILD := 4
const LAST_CHAPTER := 19
const HEADER := 16
const DIGEST := 32
const MAX_BYTES := 32 * 1024 * 1024

var remaining: int = 5
var last_error: String = ""
var _history: Array = []


func reset(limit: int = 5) -> void:
    remaining = maxi(0, limit)
    _history.clear()
    last_error = ""


func record(snapshot: Dictionary) -> void:
    last_error = ""
    if remaining == 0:
        return
    if not _valid_snapshot(snapshot):
        last_error = "战局数据无效，无法记录行动。"
        return
    if not _history.is_empty() and _history.back().chapter != snapshot.chapter:
        _history.clear()
    _history.append(snapshot.duplicate(true))
    if _history.size() > remaining:
        _history.pop_front()


func can_rewind(steps: int) -> bool:
    return steps > 0 and steps <= remaining and steps <= _history.size()


func can_undo() -> bool:
    return remaining > 0 and not _history.is_empty()


func undo() -> Dictionary:
    if not can_undo():
        last_error = "没有可回溯的行动。"
        return {}
    remaining -= 1
    last_error = ""
    return _history.pop_back().duplicate(true)


func _directory() -> String:
    return "user://chronicle"


func next_auto() -> String:
    var oldest := "auto_1"
    var stamp := 9223372036854775807
    for slot: String in ["auto_1","auto_2","auto_3"]:
        var path := _directory().path_join(slot + ".sav")
        if not FileAccess.file_exists(path):
            return slot
        var time := FileAccess.get_modified_time(path)
        if time < stamp:
            oldest = slot
            stamp = time
    return oldest


func summary(slot: String) -> String:
    if slot not in SLOTS:
        return "无效"
    var path := _directory().path_join(slot + ".sav")
    last_error = ""
    var data := _read(path)
    if data.is_empty() and last_error.is_empty():
        data = _read(path + ".bak")
    if data.is_empty():
        return "无法读取" if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") else "空"
    var state: Dictionary = data.current
    var title := "序章" if state.chapter == 0 else "第 %d 章" % state.chapter
    if state.has("mission"):
        title = state.mission.story.title
    if state.get("at_camp",false):
        return title + " · 章后整备"
    return "%s · 第 %d 回合" % [title,state.turn]


func archive_exists() -> bool:
    var path := _directory().path_join("archive.sav")
    return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func read_archive() -> Dictionary:
    last_error = ""
    var path := _directory().path_join("archive.sav")
    var data := _read(path)
    if data.is_empty() and last_error.is_empty():
        data = _read(path + ".bak")
    if data.is_empty() and archive_exists() and last_error.is_empty():
        last_error = "无法读取周目档，已保留原件。"
    return data.get("current",{})


func save_slot(slot: String, snapshot: Dictionary) -> Error:
    last_error = ""
    if slot not in SLOTS and slot != "archive":
        return _fail("存档槽无效。", ERR_INVALID_PARAMETER)
    var data := {"current": snapshot, "history": _history, "remaining": remaining}
    if not _valid_data(data):
        return _fail("战局或回溯记录无效。", ERR_INVALID_DATA)
    var err := DirAccess.make_dir_recursive_absolute(_directory())
    if err != OK:
        return _fail("无法创建存档目录。", err)
    var path := _directory().path_join(slot + ".sav")
    var backup := path + ".bak"
    var temp := path + ".tmp"
    var old := _read(path)
    if not last_error.is_empty():
        return ERR_UNAVAILABLE
    _read(backup)
    if not last_error.is_empty():
        return ERR_UNAVAILABLE

    var packet := _encode(data)
    if packet.size() > MAX_BYTES:
        return _fail("存档超出大小限制。", ERR_OUT_OF_MEMORY)
    var file := FileAccess.open(temp, FileAccess.WRITE)
    if file == null:
        return _fail("无法创建临时存档。", FileAccess.get_open_error())
    var written := file.store_buffer(packet)
    file.close()
    if not written or _read(temp) != data:
        DirAccess.remove_absolute(temp)
        return _fail("临时存档校验失败。", ERR_FILE_CORRUPT)

    # 仅用完整主档轮换备份，避免损坏的主档覆盖最后一份可用数据。
    if not old.is_empty():
        err = DirAccess.rename_absolute(path, backup)
        if err != OK:
            DirAccess.remove_absolute(temp)
            return _fail("无法保留上一份存档。", err)
    err = DirAccess.rename_absolute(temp, path)
    if err != OK:
        if not old.is_empty():
            DirAccess.rename_absolute(backup, path)
        DirAccess.remove_absolute(temp)
        return _fail("无法替换存档。", err)
    return OK


func load_slot(slot: String) -> Dictionary:
    last_error = ""
    if slot not in SLOTS:
        last_error = "存档槽无效。"
        return {}
    var path := _directory().path_join(slot + ".sav")
    var data := _read(path)
    if data.is_empty() and last_error.is_empty():
        data = _read(path + ".bak")
    if data.is_empty():
        if last_error.is_empty():
            last_error = "存档已损坏。" if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") else "存档槽为空。"
        return {}
    _history = data.history
    remaining = data.remaining
    return data.current


func _fail(message: String, code: Error) -> Error:
    last_error = message
    return code


# 固定头部可在解析 Variant 之前识别新版本。摘要覆盖头部和整个负载。
func _encode(data: Dictionary) -> PackedByteArray:
    var packet := PackedByteArray()
    packet.resize(HEADER)
    packet.encode_u32(0, MAGIC)
    packet.encode_u32(4, SCHEMA)
    packet.encode_u32(8, CONTENT)
    packet.encode_u32(12, BUILD)
    packet.append_array(var_to_bytes(data))
    packet.append_array(_digest(packet))
    return packet


func _digest(bytes: PackedByteArray) -> PackedByteArray:
    var context := HashingContext.new()
    context.start(HashingContext.HASH_SHA256)
    context.update(bytes)
    return context.finish()


# 缺失和损坏可回退。无法读取或版本不兼容时禁止替换。
func _read(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        last_error = "无法读取存档。"
        return {}
    var size := file.get_length()
    if size < HEADER:
        return {}
    var header := file.get_buffer(HEADER)
    if header.size() != HEADER or header.decode_u32(0) != MAGIC:
        return {}
    if header.decode_u32(4) != SCHEMA or header.decode_u32(8) != CONTENT or header.decode_u32(12) > BUILD:
        last_error = "存档版本不兼容，已保留原文件。"
        return {}
    if size <= HEADER + DIGEST or size > MAX_BYTES:
        return {}
    var payload := file.get_buffer(size - HEADER - DIGEST)
    if file.get_buffer(DIGEST) != _digest(header + payload):
        return {}
    # 默认禁用对象解码，包括嵌套值。
    if not payload.has_encoded_var(0, false):
        return {}
    var data: Variant = bytes_to_var(payload)
    if data is Dictionary and _valid_data(data):
        return data
    return {}


func _valid_data(data: Dictionary) -> bool:
    if not data.get("current") is Dictionary or not _valid_snapshot(data.current):
        return false
    if not data.get("history") is Array or not data.get("remaining") is int:
        return false
    if data.history.size() > data.remaining:
        return false
    for entry: Variant in data.history:
        if not entry is Dictionary or not _valid_snapshot(entry) or entry.chapter != data.current.chapter:
            return false
    return true


func _valid_snapshot(snapshot: Dictionary) -> bool:
    for key: String in ["chapter", "turn", "rng_state", "seed_value", "average"]:
        if not snapshot.get(key) is int:
            return false
    if not snapshot.get("at_camp",false) is bool:
        return false
    if snapshot.get("at_camp",false) and (not snapshot.has("company") or snapshot.chapter < 1):
        return false
    if snapshot.has("company"):
        if not snapshot.company is Dictionary:
            return false
        for key: String in ["members","camp","choices"]:
            if not snapshot.company.get(key) is Dictionary:
                return false
    var valid: bool = snapshot.chapter >= 0 and snapshot.chapter <= LAST_CHAPTER
    if snapshot.has("mission"):
        var m: Variant = snapshot.mission
        if not m is Dictionary or not m.get("base") is Dictionary or not m.get("story") is Dictionary:
            return false
        valid = (snapshot.chapter in range(101,109) or snapshot.chapter in range(111,117)) \
            and not m.base.has("mission") and m.base.get("at_camp",false) and _valid_snapshot(m.base) \
            and m.base.chapter == m.get("cleared") and m.story.get("title") is String \
            and m.get("rate") in [0,50,100] and m.get("token") is String
    return valid and snapshot.get("army") is Array \
        and snapshot.get("flags") is Dictionary and _plain(snapshot)


func _plain(value: Variant, depth: int = 0) -> bool:
    if depth > 64:
        return false
    match typeof(value):
        TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
            return false
        TYPE_DICTIONARY:
            for key: Variant in value:
                if not _plain(key, depth + 1) or not _plain(value[key], depth + 1):
                    return false
        TYPE_ARRAY:
            for item: Variant in value:
                if not _plain(item, depth + 1):
                    return false
    return true
