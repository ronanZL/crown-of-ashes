"""Round-trip real saves produced by earlier sources in a private folder."""
import subprocess
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from setup import EXE

SCRIPT = """extends SceneTree
class Isolated extends "res://memory/chronicle.gd":
    func _directory() -> String:
        return OS.get_cmdline_user_args()[0]


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var args := OS.get_cmdline_user_args()
    var scene := preload("res://scenes/start.tscn").instantiate()
    root.add_child(scene)
    var game = scene.session
    var book := Isolated.new()
    game.campaign.book = book
    game.instant = true
    await process_frame
    var last := int(args[1])
    if args[2]=="write":
        game.begin_chapter(0)
        game.rng.seed = 47
        game.campaign.seed_value = 47
        if last>0:
            game.begin_chapter(1)
            game.begin_chapter(2)
            game.begin_chapter(last)
        game.action("skip_lines")
        var before: Dictionary = game.snapshot()
        book.record(before)
        if book.save_slot("manual_09",before)!=OK:
            push_error(book.last_error)
            quit(1)
            return
    else:
        var state := book.load_slot("manual_09")
        if state.get("chapter",-1)!=last or state.get("seed_value",0)!=47 or not book.can_undo():
            push_error(book.last_error)
            quit(1)
            return
        game.restore(state,"检查旧档")
        var original := book.undo()
        if original!=state or game.campaign.chapter!=last or game.rng.state!=state.rng_state:
            push_error("旧战局或回溯不一致")
            quit(1)
            return
        game.restore(original,"恢复旧档")
        var saved: Dictionary = game.snapshot()
        if book.save_slot("manual_10",saved)!=OK or book.load_slot("manual_10")!=saved:
            push_error("转换后回写失败")
            quit(1)
            return
    print("UPGRADE_OK ",args[2]," ",last)
    quit()
"""


def launch(game, args, marker):
    result = subprocess.run([EXE["godot"], "--headless", "--path", game, *args],
                            capture_output=True, cwd=ROOT, timeout=90)
    message = (result.stdout + result.stderr).decode("utf8", "replace")
    if result.returncode or "ERROR:" in message or marker not in message:
        raise SystemExit(message[-1500:])


for rev, chapter in [("e26498c", 0), ("bc7a603", 4), ("fa0f9f4", 5), ("4f1a937", 5),
                     ("ed96c06", 5), ("04b0d78", 5), ("b276f73", 5), ("fbdfa06", 5),
                     ("7746fb3", 5), ("a7f324c", 5), ("967d621", 5), ("ff4a92b", 5), ("8730e22", 5)]:
    with tempfile.TemporaryDirectory(dir=ROOT / "builds", prefix="旧版本回归 ") as temp:
        path = Path(temp)
        old = path / "previous.zip"
        subprocess.run(["git", "archive", "--format=zip", "-o", old, rev, "game"],
                       cwd=ROOT, check=True)
        with ZipFile(old) as archive:
            archive.extractall(path)
        script = path / "upgrade.gd"
        script.write_text(SCRIPT, encoding="utf8")
        launch(path / "game", ["--import"], "")
        for phase in ("write", "read"):
            launch((path if phase=="write" else ROOT) / "game",
                   ["--script", script, "--quit-after", "200", "--", path.as_posix(),
                    str(chapter), phase], "UPGRADE_OK")
        print("UPGRADE_OK", rev, chapter)
