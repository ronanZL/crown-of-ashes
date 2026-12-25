"""Launch and verify the Crown of Ashes Windows toolchain."""
import argparse
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
from setup import EXE

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
BUILD = ROOT / "builds/windows/CrownOfAshes.exe"
ENGINE = EXE["godot"]
LOGS = ROOT / "builds/logs"


def run(label, command, marker=None):
    LOGS.mkdir(parents=True, exist_ok=True)
    log = LOGS / (label + ".txt")
    result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=180,
                            creationflags=subprocess.CREATE_NO_WINDOW)
    log.write_bytes(result.stdout)
    output = result.stdout.decode("utf8", errors="replace")
    if result.returncode or "ERROR:" in output or (marker and marker not in output):
        raise SystemExit(f"FAILED: {log}\n{output[-1500:]}")
    print("PASS", label, next((line for line in output.splitlines() if marker and marker in line), ""))


def suites():
    return [
        ("combat", "combat/test_combat.gd", "0 failures"),
        ("match", "integration/test_match.gd", "MATCH_OK"),
        ("map", "map/test_board.gd", " failures=0"),
        ("hud", "ui/check.gd", "HUD failures: 0"),
        ("art", "art/preview.gd", "Loaded "),
        ("trial", "integration/play_trial.gd", "TRIAL_OK"),
        ("controls", "integration/controls.gd", "CONTROLS_OK"),
        ("impact", "integration/impact.gd", "IMPACT_OK"),
        ("chapters", "chapters/test_chapters.gd", "0 failures"),
        ("memory", "memory/test_chronicle.gd", "0 failures"),
        ("growth", "progression/test_growth.gd", "0 failures"),
        ("campaign_art", "campaign_art/check.gd", "Checked both fields"),
        ("vanguard", "vanguard/preview.gd", "Vanguard OK"),
        ("scenery", "scenery/check.gd", "Scenery checks passed"),
        ("m13_board", "m13_board/check.gd", "M13 board failures=0"),
        ("stage", "m13_duel/sample.gd", "STAGE_OK"),
        ("handbook", "guide/handbook.gd", "failed=false"),
        ("orders", "integration/orders.gd", "ORDERS_OK"),
        ("replay", "m13_replay/replay.gd", "M13_REPLAY_OK"),
        ("cursor15", "m15_cursor/check.gd", "M15 cursor failures=0"),
        ("threat15", "m15_threat/check.gd", "M15_THREAT_OK"),
        ("forecast15", "m15_forecast/check.gd", "M15 forecast failures=0"),
        ("ai15", "m15_ai/check.gd", "M15_AI_OK"),
        ("duel15", "m15_duel/check.gd", "M15_DUEL_OK"),
        ("status15", "m15_status/check.gd", "M15_STATUS_OK"),
        ("actors15", "m15_actors/check.gd", "M15_ACTORS_OK"),
        ("direction15", "integration/m15_direction.gd", "M15_DIRECTION_OK"),
        ("environment15", "m15_environment/check.gd", "M15_ENVIRONMENT_PASS"),
        ("director15", "m15_director/check.gd", "M15_DIRECTOR_PASS"),
        ("story15", "integration/m15_story.gd", "M15_STORY_OK"),
        ("forge15", "m15_forge/check.gd", "M15_FORGE_OK"),
        ("growth15", "m15_growth/check.gd", "M15_GROWTH PASS"),
        ("m15_orders", "integration/m15_orders.gd", "M15_ORDERS_OK"),
        ("handheld", "integration/handheld.gd", "HANDHELD_OK"),
        ("footer", "m14_footer/check.gd", "M14 footer failures=0"),
        ("cards", "m14_cards/check.gd", "M14 cards failures=0"),
        ("screen", "m14_screen/check.gd", "M14_SCREEN_OK"),
        ("context", "m14_context/check.gd", "M14 context PASS"),
        ("pad", "m14_pad/check.gd", "M14 pad errors = 0"),
        ("campaign", "integration/campaign.gd", "CAMPAIGN_OK"),
        ("frontier_art", "frontier_art/verify.gd", "distinct frames 348"),
        ("arts", "arts/test_arts.gd", "0 failures"),
        ("camp", "camp/state.gd", "failures 0"),
        ("camp_view", "camp/view.gd", "failures 0"),
        ("careers", "careers/test_careers.gd", "0 failures"),
        ("operations", "operations/test_operations.gd", "failures=0"),
        ("branches", "integration/branches.gd", "BRANCHES_OK"),
        ("frontier", "integration/frontier.gd", "FRONTIER_OK"),
        ("gear", "gear/equipment.gd", "failures 0"),
        ("economy", "gear/economy.gd", "failures 0"),
        ("gear_view", "gear/view.gd", "failures 0"),
        ("march", "march/test_march.gd", "errors=0"),
        ("world", "atlas_world/verify.gd", "7 fields, 2100 cells"),
        ("finale_art", "atlas_world/finale.gd", "18 fields, 5400 cells"),
        ("personal", "personal/test_personal.gd", "0 failures"),
        ("consequences","council/test_consequences.gd","errors=0"),
        ("later_arts","later_arts/test_later.gd","0 failures"),
        ("spells","spells/state.gd","failures 0"),
        ("spell_field","spells/field.gd","failures 0"),
        ("epilogue","epilogue/matrix.gd","failures 0"),
        ("ending_view","epilogue/view.gd","failures 0"),
        ("map_commands", "hero_battle/test_map_commands.gd","0 failures"),
        ("release_controls","integration/release_controls.gd","RELEASE_CONTROLS_OK"),
        ("hero_battle","hero_battle/test_hero_battle.gd","0 failures"),
        ("full_run","integration/full_run.gd","FULL_RUN_OK"),
        ("field_commands","integration/field_commands.gd","FIELD_COMMANDS_OK"),
        ("politics","politics/test_politics.gd","politics PASS"),
        ("spell_commands","spells/commands.gd","failures 0"),
        ("bridge","android_bridge/check.gd","ANDROID_BRIDGE_OK"),
        ("remap","remap/check.gd","remap errors = 0"),
        ("pair_command","pair_command/test_pair_command.gd","0 failures"),
        ("mobile","mobile/check.gd","MOBILE errors=0"),
        ("missions","integration/missions.gd","MISSIONS_OK"),
        ("council_play","integration/council_play.gd","COUNCIL_PLAY_OK"),
        ("finale_play","integration/finale_play.gd","FINALE_PLAY_OK"),
        ("march_play", "integration/march_play.gd", "MARCH_PLAY_OK"),
        ("supplies", "integration/supplies.gd", "SUPPLIES_OK"),
        ("bonds", "bonds/test_bonds.gd", "0 failures"),
        ("arsenal", "arsenal/state.gd", "failures 0"),
        ("career_view", "arsenal/view.gd", "failures 0"),
        ("portraits", "portraits/verify.gd", "Portraits 204"),
        ("optional", "optional/routes.gd", "failures 0"),
        ("council", "council/test_council.gd", "errors=0"),
        ("personal_view", "personal/test_panel.gd", "0 failures"),
        ("extra_art", "extra/verify.gd", "14 maps, 4200 cells"),
        ("collection", "collection/state.gd", "failures 0"),
        ("collection_view", "collection/view.gd", "failures 0"),
        ("support_view", "bonds/test_panel.gd", "0 failures"),
        ("duos", "bonds/test_duos.gd", "0 failures"),
        ("finale", "finale/test_finale.gd", "errors=0"),
        ("company", "integration/company.gd", "COMPANY_OK"),
        ("roster", "company_roster/test_roster.gd", "0 failures"),
    ]


def extended_suites():
    return [
        ("counter19","m19d_arena/check.gd","M19D_ARENA failures=0"),
        ("formation19","m19e/check.gd","M19E_OK"),
        ("lab19","m19e_lab/check.gd","M19E lab failures=0"),
        ("defense19","m19d/check.gd","M19D_OK 90"),
        ("travel19","m19c1/check.gd","M19C1_TRAVEL_OK"),
        ("play19","m19c1_play/check.gd","M19C1_PLAY_OK 194"),
        ("fx19","m19c1_fx/check.gd","m19c1_fx headless PASS"),
        ("styles19","m19c/check.gd","M19C_OK 30"),
        ("weapons19","m19b/check.gd","M19B_OK cases=88"),
        ("rig19","m19_runtime/check.gd","M19_RUNTIME_OK real"),
        ("arena19","m19_arena/check.gd","M19_ARENA failures=0"),
        ("actors19","m19_pipeline/check.gd","M19A_OK"),
        ("edge18d","m18d/check.gd","M18D_OK"),
        ("stance18d","m18d/stance.gd","STANCE_GAME_OK"),
        ("prince18c","m18c/check.gd","M18C_OK"),
        ("cast18b","m18b_finish/cast.gd","M18B_CAST_OK"),
        ("portraits18b1","m18b_art1/check.gd","M18B_ART1 failures=0"),
        ("portraits18b2","m18b_art2/check.gd","M18B_ART2 failures=0"),
        ("portraits18b3","m18b_art3/check.gd","M18-B art3 failures: 0"),
        ("portraits18b4","m18b_art4/check.gd","M18B_ART4 frames=72 failures=0"),
        ("turn18b","m18b_turn/check.gd","M18B_TURN_OK"),
        ("growth18b","m18b_growth/check.gd","M18B_GROWTH PASS"),
        ("overlap18b","m18b_finish/overlap.gd","M18B_OVERLAP_OK"),
        ("finish18b","m18b_finish/check.gd","M18B_FINISH_OK"),
        ("cast18","m18_cast/check.gd","M18_CAST failures=0"),
        ("reel18","m18_cast/reel.gd","M18_REEL_OK"),
        ("stance18","m18_stance/check.gd","M18_STANCE_OK"),
        ("theatre18","m18_theatre/check.gd","M18_THEATRE failures=0"),
        ("exchange17","integration/m17_exchange.gd","M17_EXCHANGE_OK"),
        ("pose17","m17_pose/check.gd","M17_POSE_OK"),
        ("reactions17","m17_reactions/check.gd","M17_REACTIONS_OK"),
        ("tempo17","m17_tempo/check.gd","M17_TEMPO_OK"),
        ("arena17","m17_arena/check.gd","M17_ARENA failures=0"),
        ("battle_input","integration/battle_input.gd","BATTLE_INPUT_OK"),
        ("play16","integration/m16_play.gd","M16_PLAY_OK"),
        ("screen16","m16_mobile/campaign.gd","M16_CAMPAIGN_SCREEN_OK","--mobile","--test-settings"),
        ("platform15","m15_platform/check.gd","M15_PLATFORM_OK","--mobile","--test-settings"),
        ("mobile_scene","integration/release_controls.gd","RELEASE_CONTROLS_OK","--mobile"),
        ("m13_touch","m13_touch/check.gd","M13_TOUCH_OK","--mobile"),
        *[("run_"+r,"integration/full_run.gd","FULL_RUN_OK","--branch-"+r) for r in "BCS"],
        ("map16","m16_map/check.gd","M16_MAP_PASS"),
        ("actor16","m16_actor/check.gd","failures=0"),
        ("camera16","m16_camera/check.gd","M16 camera failures=0"),
        ("hud16","m16_hud/check.gd","M16_HUD_OK"),
        ("ui16","m16_ui/check.gd","M16_UI_OK"),
        ("duel16","m16_duel/check.gd","M16_DUEL_OK"),
        ("story16","m16_story/check.gd","M16_STORY_PASS"),
        ("camp16","m16_camp/check.gd","failed 0"),
        ("touch16","m16_camp/touch.gd","M16_TOUCH_OK","--mobile","--test-settings"),
        ("deploy16","m16_deploy/check.gd","failures=0"),
        ("ai16","m16_ai/check.gd","M16_AI_OK"),
        ("mobile16","m16_mobile/check.gd","M16_MOBILE errors=0","--mobile","--test-settings"),
        *[(s+"16","m16_qa/"+s+".gd","M16_"+s+"_OK") for s in ["routes","units","sources"]],
    ]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["run", "editor", "build", "test", "blender", "krita", "sprite"])
    action = parser.parse_args().action
    if action in ["blender", "krita", "sprite"]:
        subprocess.Popen([EXE[action]], cwd=ROOT)
        return
    cmd = [ENGINE, "--path", GAME]
    if action in ("run", "editor"):
        if action == "run" and not (GAME / ".godot/imported").exists():
            run("first-import", cmd + ["--headless", "--import"])
        subprocess.Popen(cmd + (["--editor"] if action == "editor" else []), cwd=ROOT)
        return
    BUILD.parent.mkdir(parents=True, exist_ok=True)
    if action == "test":
        run("blender", [EXE["blender"], "-b", "--factory-startup", "--python-exit-code",
                        "1", "-P", ROOT / "tests/blender_smoke.py"], "COA_BLENDER_OK")
        run("libresprite", [EXE["sprite"], "--version"], "LibreSprite 1.3")
        with TemporaryDirectory(dir=ROOT / "builds") as work:
            png = Path(work) / "krita-test.png"
            run("krita", [EXE["krita"], "--export", f"--export-filename={png}",
                          ROOT / "builds/blender-test.png"])
            if not png.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"):
                raise SystemExit("Krita export failed")
    run("import", cmd + ["--headless", "--import"])
    if action == "test":
        for label, suite, marker, *args in suites() + extended_suites():
            flags = ["--", *args] if args else []
            run(label, cmd + ["--headless", "--fixed-fps", "60", "--script", f"../tests/{suite}",
                              "--quit-after", "4800", *flags], marker)
    smoke = ["--audio-driver", "Dummy", "--quit-after", "60", "--", "--smoke"]
    run("headless", cmd + ["--headless", *smoke], "COA_SMOKE_OK")
    old_time = BUILD.stat().st_mtime_ns if BUILD.exists() else 0
    run("export", cmd + ["--headless", "--export-release", "Windows Desktop", BUILD.as_posix()])
    if not BUILD.is_file() or not BUILD.with_suffix(".pck").is_file() or BUILD.stat().st_mtime_ns == old_time:
        raise SystemExit("No new executable produced")
    run("windows", [BUILD, *smoke], "COA_SMOKE_OK Windows")
    print(BUILD)


if __name__ == "__main__":
    main()
