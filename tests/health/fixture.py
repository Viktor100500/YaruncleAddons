"""Turns the prototype's item table (ref/proto/app2.js) and BHS tables into the stub game data."""
import json
import re
from pathlib import Path
try:
    from lupa.luajit21 import LuaRuntime
except ImportError:  # no LuaJIT in the macOS wheels
    from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[2]
APP = (ROOT / "research/healing-menu/prototype/app2.js").read_text(encoding="utf-8")
ITEMS = {}
for m in re.finditer(r"^(\w+):(\[.*?\])(?:,|\};)$", APP, re.M):
    ITEMS[m[1]] = json.loads(m[2])
SEC = {"ai": "medkit", "mil": "medkit_army", "sci": "medkit_scientic", "surv": "survival_kit", "stim": "stimpack", "army": "stimpack_army",
       "stimS": "stimpack_scientic", "morph": "morphine", "sal": "salicidic_acid", "anal": "analgetic", "adren": "adrenalin", "aqua": "akvatab",
       "tet": "tetanus", "band": "bandage", "tourn": "jgut", "anab": "drug_anabiotic", "coag": "drug_coagulant", "chlor": "antibio_chlor",
       "anti": "drug_antidot", "sulfa": "antibio_sulfad", "reb": "rebirth", "yad": "yadylin", "coke": "cocaine"}


def sec(k):
    return SEC.get(k, k)


def config(k):
    name, _, _, _, e = ITEMS[k]
    c = {"title": name}
    t = e.get("dur", 0)
    for a, b in (("hp", "health"), ("rad", "radiation"), ("bleed", "bleeding"), ("st", "power")):
        if a in e:
            c[f"boost_{b}_restore"], t = e[a][0], e[a][1]
    for a, b in (("rad", "boost_radiation_protection"), ("psy", "boost_telepat_protection"), ("chem", "boost_chemburn_protection"), ("phys", "boost_wound_immunity")):
        if a in e.get("def", {}):
            c[b] = e["def"][a]
    if "w" in e:
        c["boost_max_weight"] = e["w"]
    if t:
        c["boost_time"] = t
    for a, b, q in (("hp", "health", 100), ("food", "satiety", 100), ("thirst", "thirstiness", 10), ("sleep", "sleepiness", 20), ("dizz", "alcohol", 100)):
        if a in e.get("d", {}):
            c["eat_" + b] = e["d"][a] / q
    return c


STATS = {
    "boost_time": (1, "ui_inv_effect_time", "ui_inv_seconds"),
    "boost_health_restore": (1000, "ui_inv_health", "st_perc"),
    "boost_radiation_restore": (23204, "ui_inv_radiation", "st_msv_sec"),
    "eat_satiety": (100, "ui_inv_satiety", "st_perc"),
    "eat_thirstiness": (-12.5, "ui_inv_thirst", "st_perc"),
    "eat_sleepiness": (-100 * 2000 / 8750, "ui_inv_sleep", "st_perc"),
    "boost_power_restore": (100000, "ui_inv_power", "st_microg"),
    "boost_bleeding_restore": (150000, "ui_inv_bleeding", "st_ml_min"),
    "boost_radiation_protection": (14285.7, "ui_inv_outfit_radiation_protection", "st_perc"),
    "boost_telepat_protection": (247.5, "ui_inv_outfit_telepatic_protection", "st_perc"),
    "boost_chemburn_protection": (1250, "ui_inv_outfit_chemical_burn_protection", "st_perc"),
    "boost_max_weight": (1, "ui_inv_outfit_additional_weight", "st_kg"),
}
GAME_STRINGS = {"ui_inv_effect_time": "Время действия", "ui_inv_health": "Восст. здоровья", "ui_inv_radiation": "Радиация", "ui_inv_satiety": "Насыщение",
                "ui_inv_thirst": "Вода", "ui_inv_sleep": "Сонливость", "ui_inv_power": "Выносливость", "ui_inv_bleeding": "Заживление ран",
                "ui_inv_outfit_radiation_protection": "Радиозащита", "ui_inv_outfit_telepatic_protection": "Пси-защита",
                "ui_inv_outfit_chemical_burn_protection": "Химзащита", "ui_inv_outfit_additional_weight": "Грузоподъёмность",
                "ui_inv_seconds": "секунд", "st_perc": "%", "st_msv_sec": "мЗв/сек", "st_microg": "мкг адрен", "st_ml_min": "мл/мин", "st_kg": "кг"}


def bhs_tables():
    """First-aid and post-heal points per body part, as listed in the prototype's item table."""
    med, help_ = {}, {}
    for k, (_, _, first, post, _) in ITEMS.items():
        for table, a in ((med, first), (help_, post)):
            if a:
                head, torso, arm, leg = a
                table[sec(k)] = {"head": head, "torso": torso, "leftarm": arm, "rightarm": arm, "leftleg": leg, "rightleg": leg}
    return med, help_


def runtime():
    lua = LuaRuntime(unpack_returned_tuples=True, encoding="cp1251")

    def table(o):
        if isinstance(o, dict):
            return lua.table_from({k: table(v) for k, v in o.items()})
        return o

    med, help_ = bhs_tables()
    maxhp = {"head": 11, "torso": 11, "leftarm": 5, "rightarm": 5, "leftleg": 5, "rightleg": 5}
    bhs = {"medkits": med, "healhelp": help_, "maxhp": maxhp,
           "health": {"head": 11, "torso": 8, "rightarm": 1, "leftarm": 2, "rightleg": 5, "leftleg": 3},
           "timedhp": {"head": 0, "torso": 1, "rightarm": 0, "leftarm": 1, "rightleg": 0, "leftleg": 1}}
    fix = {"items": {sec(k): config(k) for k in ITEMS}, "bhs": bhs, "strings": GAME_STRINGS,
           "stats": {k: {"magnitude": v[0], "name": v[1], "unit": v[2], "sign_inverse_txt": k == "boost_radiation_restore"} for k, v in STATS.items()}}
    loader = lua.eval("function(p,...) return assert(loadfile(p))(...) end")
    T = loader(str(ROOT / "tests/health/stubs.lua"), str(ROOT), table(fix))
    return lua, T
