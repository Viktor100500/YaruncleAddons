#!/usr/bin/env python3
"""Writes both string tables (rus cp1251, eng) from one list."""
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent.parent
S = """tab_treat|Лечение|Treatment
tab_effects|Эффекты|Effects
tab_food|Питание|Food
tab_buffs|Баффы|Buffs
head|Голова|Head
torso|Торс|Torso
rightarm|Пр. рука|R. arm
leftarm|Лев. рука|L. arm
rightleg|Пр. нога|R. leg
leftleg|Лев. нога|L. leg
arms|Руки|Arms
legs|Ноги|Legs
general|Общее здоровье|General health
bleeding|Кровотечение|Bleeding
temporary|Временно|Temporary
fix|Закрепить|Make permanent
empty|пусто|empty
close|Закрыть|Close
accept|Принять|Accept
kg|кг|kg
full|полностью|fully
row_rad|Радиация|Radiation
row_psy|Пси|Psy
row_bleed|Кровотечение|Bleeding
row_dizz|Головокружение|Dizziness
row_food|Еда|Food
row_thirst|Вода|Water
row_st|Выносливость|Stamina
row_sleep|Сонливость|Sleep
row_w|Переносимый вес|Carry weight
row_def_phys|Защита от урона|Damage shield
row_def_rad|Радиозащита|Anti-radiation
row_def_psy|Пси-защита|Psy shield
row_def_chem|Химзащита|Chem shield
e_psy_health|Пси-здоровье|Psy health
e_eat_health|Здоровье сразу|Instant health
e_boost_wound_immunity|Защита от урона|Damage protection
e_eat_alcohol|Головокружение|Dizziness
e_boost_time|Время действия|Effect time
e_boost_health_restore|Восст. здоровья|Health regen
e_boost_radiation_restore|Радиация|Radiation
e_eat_satiety|Насыщение|Satiety
e_eat_thirstiness|Вода|Water
e_eat_sleepiness|Сонливость|Sleepiness
e_boost_power_restore|Выносливость|Stamina
e_boost_bleeding_restore|Заживление ран|Wound healing
e_boost_radiation_protection|Радиозащита|Radiation protection
e_boost_telepat_protection|Пси-защита|Psy protection
e_boost_chemburn_protection|Химзащита|Chemical protection
e_boost_max_weight|Грузоподъёмность|Carry weight"""
# MCM labels of the F8 key option declared in trio_pose_mcm.script (full ids)
MCM = """ui_mcm_trio_pose_health_key|Меню лечения|Health menu
ui_mcm_trio_pose_health_key_hint|Отдельное меню лечения и защиты. По умолчанию F8. Штатные правила применения сохраняются.|Separate treatment and protection menu. Default F8. Preserves native item use rules."""
for lang, col in (("rus", 1), ("eng", 2)):
    out = ['<?xml version="1.0" encoding="windows-1251"?>', "<string_table>"]
    for line in S.split("\n"):
        f = line.split("|")
        out.append(f' <string id="trio_health_{f[0]}"><text>{f[col]}</text></string>')
    for line in MCM.split("\n"):
        f = line.split("|")
        out.append(f' <string id="{f[0]}"><text>{f[col]}</text></string>')
    out.append("</string_table>")
    (ROOT / f"gamedata/configs/text/{lang}/ui_st_trio_health.xml").write_bytes(("\r\n".join(out) + "\r\n").encode("cp1251"))
