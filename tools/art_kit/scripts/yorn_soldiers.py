"""Kingdom soldier looks (people + armour + weapon). Adds kingdom-tinted armour items (copies of existing armour models with
new ids, so the people loader finds them by name) and 6 looks per soldier type to godot_pack/data/looks.json."""
import json, random, shutil, os
G = "/home/claude/godot_pack"; A = json.load(open(f"{G}/data/armour_items.json")); L = json.load(open(f"{G}/data/looks.json"))
M = f"{G}/assets/models/armour"
IRON_BLACK = "#3a3c40"; VAR_RED = "#6a1410"; SAE_SILVER = "#c8ccd0"; SAE_BLUE = "#1f3d78"; BRONZE = "#a87848"; LEATHER = "#4a3220"
def variant(new, base, mats, details=None):
    it = json.loads(json.dumps(A[base])); it["name"] = new.replace("_", " ").title(); it["materials"] = mats
    if details: it["details"].update(details)
    A[new] = it
    for suf in ("_male.glb", "_female.glb", ".glb"):
        if os.path.exists(f"{M}/{base}{suf}"): shutil.copyfile(f"{M}/{base}{suf}", f"{M}/{new}{suf}")
variant("varrow_plate", "plate", [["world/iron", IRON_BLACK], ["people/leather", LEATHER], ["world/iron", IRON_BLACK]])
variant("varrow_greathelm", "greathelm", [["world/iron", IRON_BLACK]] * 3)
variant("varrow_kettle", "kettlehat", [["world/iron", IRON_BLACK]] * 3)
variant("varrow_tassets", "steeltassets", [["world/iron", IRON_BLACK], ["people/leather", LEATHER], ["world/iron", IRON_BLACK]])
variant("varrow_sabatons", "ironboots", [["world/iron", IRON_BLACK]] * 3)
variant("varrow_tower", "towershield", [["world/iron", IRON_BLACK], ["people/leather", VAR_RED], ["world/iron", IRON_BLACK]])
variant("saelith_scale", "scale", [["people/scales", SAE_SILVER], ["people/leather", "#6a5034"], ["world/bronze", BRONZE]])
variant("saelith_helm", "nasalhelm", [["world/iron", SAE_SILVER], ["world/bronze", BRONZE], ["world/iron", SAE_SILVER]])
variant("saelith_coif", "mailcoif", [["world/iron", SAE_SILVER]] * 3)
variant("saelith_chausses", "chausses", [["world/iron", SAE_SILVER], ["people/leather", "#6a5034"], ["world/iron", SAE_SILVER]])
variant("saelith_boots", "spurred", [["people/leather", "#6a5034"], ["world/bronze", BRONZE], ["people/leather", "#6a5034"]])
variant("saelith_leather", "leather", [["people/leather", "#7a6040"], ["people/leather", "#5a4028"], ["world/bronze", BRONZE]])
variant("saelith_kite", "kiteshield", [["world/iron", SAE_SILVER], ["people/linen", SAE_BLUE], ["world/bronze", BRONZE]])
for k in [k for k in A if k.startswith(("varrow_", "saelith_"))]:   # keep materials list length 3 for shader
    A[k]["materials"] = (A[k]["materials"] * 3)[:3]

TYPES = {
 "varrow_shieldman": dict(kingdom="varrowmark", name="Varrowmark shieldman", armour={"head": "varrow_kettle", "chest": "varrow_plate", "legs": "varrow_tassets", "feet": "varrow_sabatons", "shield": "varrow_tower"},
                          weapon={"grip": "grip_leather_wrap_iron", "guard": "guard_straight_crossguard_iron", "head": "head_arming_blade_iron"}, cloth="#3a1210", skins=["#c89a78", "#a8785a", "#e0b090", "#7a5038"]),
 "varrow_hammer": dict(kingdom="varrowmark", name="Varrowmark hammer", armour={"head": "varrow_greathelm", "chest": "varrow_plate", "legs": "varrow_tassets", "feet": "varrow_sabatons"},
                       weapon={"grip": "grip_iron_banded_haft_iron", "guard": "guard_collar_axe_mace_iron", "head": "head_warhammer_head_iron"}, cloth="#3a1210", skins=["#c89a78", "#a8785a", "#e0b090", "#6a4632"]),
 "saelith_lancer": dict(kingdom="saelith", name="Saelith lancer", armour={"head": "saelith_helm", "chest": "saelith_scale", "legs": "saelith_chausses", "feet": "saelith_boots", "shield": "saelith_kite"},
                        weapon={"grip": "grip_long_shaft_iron", "guard": "guard_langets_polearm_iron", "head": "head_spear_tip_iron"}, cloth="#1f3d78", skins=["#e8c0a0", "#d0a07a", "#b88a68", "#8a5a40"], mounted=True),
 "saelith_bowman": dict(kingdom="saelith", name="Saelith bowman", armour={"head": "saelith_coif", "chest": "saelith_leather", "legs": "saelith_chausses", "feet": "saelith_boots"},
                        weapon={"grip": "grip_bow_handle_iron", "guard": "guard_bow_riser_iron", "head": "head_bow_limbs_iron"}, cloth="#1f3d78", skins=["#e8c0a0", "#d0a07a", "#b88a68", "#8a5a40"]),
}
HAIR = ["#2a1a10", "#6a4020", "#8a6a40", "#1a1a1a", "#b08850", "#8a8a8a"]
rng = random.Random(5)
for tid, T in TYPES.items():
    for i in range(6):
        sex = "m" if i % 3 != 2 else "f"
        hair = rng.choice(HAIR)
        parts = [{"part": "hair_short" if sex == "m" else rng.choice(["hair_ponytail", "hair_braid", "hair_long"]), "tint": hair},
                 {"part": "gambeson", "tint": T["cloth"]}, {"part": "pants", "tint": "#2a2a23"}, {"part": "belt", "tint": LEATHER}, {"part": "cloak", "tint": T["cloth"]}]
        if sex == "m" and rng.random() < 0.5: parts.insert(1, {"part": rng.choice(["beard_short", "beard_full"]), "tint": hair})
        keys = {"build_thin": round(rng.uniform(0.2, 0.6), 2), "face_broad": round(rng.uniform(0.2, 0.8), 2)}
        if "hammer" in tid or "shieldman" in tid: keys["build_muscular"] = round(rng.uniform(0.5, 0.9), 2)
        L[f"{tid}_{i+1}"] = {"sex": sex, "skin": rng.choice(T["skins"]), "hair_colour": hair, "eye_colour": rng.choice(["#3a5a3a", "#4a3a2a", "#3a4a6a"]),
            "keys": keys, "parts": parts, "armour": dict(T["armour"]), "weapon": T["weapon"], "height": round(rng.uniform(0.98, 1.06), 3), "wear": round(rng.uniform(0.3, 0.6), 2),
            "stubble": round(rng.uniform(0, 0.6), 2) if sex == "m" else 0.0, "name": T["name"], "role": tid, "kind": "soldier", "kingdom": T["kingdom"], "mounted": T.get("mounted", False)}
# validate parts exist in other looks
known = {p["part"] for v in L.values() for p in v["parts"]}
bad = {p["part"] for k, v in L.items() if k.startswith(tuple(TYPES)) for p in v["parts"]} - {p["part"] for k, v in L.items() if not k.startswith(tuple(TYPES)) for p in v["parts"]}
print("unknown parts:", bad)
json.dump(A, open(f"{G}/data/armour_items.json", "w"), indent=1); json.dump(L, open(f"{G}/data/looks.json", "w"), indent=1)
print(len([k for k in L if L[k].get("kind") == "soldier"]), "soldier looks")
