extends RefCounted

# 每类只计一次。章三的帝国征粮并非王子本人的强征命令。
const POWER := {
    "forced_levy":"强征粮草", "council_threat":"威慑议会",
    "military_expanded":"扩张军权", "forbidden_magic":"授权禁术",
}
const REFORM := {
    "transfer_verified":"验证灾害转移", "valley_ready":"谷地疏散准备",
    "ridge_ready":"山脊疏散准备", "local_autonomy":"支持地方自治",
}
const PAPERS := {"eighth_ruins":"白榆证词", "eighth_archive":"王都副本", "eighth_history":"古代回忆"}
const TOWERS := {"tower_abbey":"修道院", "tower_elm":"白榆城", "tower_capital":"王都", "tower_forest":"森林"}
const SEALS := {
    "kingdom_support":"王国护证", "empire_support":"帝国救村", "church_support":"教国救囚",
    "federation_support":"联邦保商路", "nord_support":"诺德保猎场",
}
const ROUTES := {"A":"复仇的王冠","B":"染血的黎明","C":"无王之国","S":"群星之约"}


static func _section(flags: Dictionary, keys: Dictionary, target: int) -> Dictionary:
    var done := []
    var todo := []
    for key: String in keys:
        var earned: bool = flags.get(key,false)
        if key == "church_support":
            earned = earned or flags.get("prisoners_saved",false)
        if earned:
            done.append(keys[key])
        else:
            todo.append(keys[key])
    return {"count":done.size(),"required":target,"done":done,"remaining":todo,"met":done.size() >= target}


static func checklist(flags: Dictionary) -> Dictionary:
    var papers := _section(flags,PAPERS,3)
    var towers := _section(flags,TOWERS,3)
    return {
        "power":_section(flags,POWER,2), "reform":_section(flags,REFORM,4),
        "papers":papers, "towers":towers, "seals":_section(flags,SEALS,3),
        "research_open":papers.met and towers.met,
        "plan":flags.get("shared_plan",false),
        "executor":flags.get("shared_executor","") in ["engineers","mist","personal"],
        "proposed":flags.get("sharing_proposed",false),
    }


static func _need(group: Dictionary, label: String) -> String:
    return "%s %d/%d，可补%s" % [label,group.count,group.required,"、".join(group.remaining)]


static func eligibility(flags: Dictionary) -> Dictionary:
    var state := checklist(flags)
    var gaps := {"A":[], "B":[], "C":[], "S":[]}
    if not state.power.met:
        gaps.B.append(_need(state.power,"强权行为"))
    if not state.reform.met:
        gaps.C.append("、".join(state.reform.remaining))
    for key: String in ["papers","towers","seals"]:
        if not state[key].met:
            gaps.S.append(_need(state[key],{"papers":"第八人资料","towers":"圣塔调查","seals":"书面支持"}[key]))
    if not state.plan:
        gaps.S.append("完成改造方案")
    if not state.executor:
        gaps.S.append("指定执行人")
    var result := {}
    for code: String in ROUTES:
        var missing: Array = gaps[code]
        var ready := missing.is_empty()
        if code == "S" and not state.proposed:
            missing.append("在议会上主动提出共担")
        result[code] = {"name":ROUTES[code],"ready":ready,"eligible":missing.is_empty(),"missing":missing}
    return result


static func summary(flags: Dictionary, route: String) -> String:
    var row: Dictionary = eligibility(flags)[route]
    var status := "已具备资格" if row.eligible else "；".join(row.missing)
    return row.name + "　" + status


static func can_retire(flags: Dictionary) -> bool:
    return flags.get("roland_rank","") in ["A","A★","S"] and flags.get("purges_stopped",false)


static func warning(flags: Dictionary, route: String) -> String:
    match route:
        "A": return "废止儿童献祭，保留王权，北境仍须承担魔力损耗。"
        "B":
            var line := "莉赛特将离队领导反抗军。" if flags.get("joined_18",false) and not flags.get("dead_18",false) else "地方代表将组织反抗军。"
            if flags.get("joined_02",false) and not flags.get("dead_02",false):
                line += "拒还紧急军权将使罗兰隐退或叛离。"
            return line
        "C": return "停塔后各地自治。王位将被废除，疏散队须立即出发。"
        "S": return "王室放弃特权与专属力量，五方限制魔法、共担灾害。"
    return ""
