"""Stand-ins for Ben and Alexandre until there are face scans: copies of Joshua's mesh tinted in the web game's hero
colours (site/js/data.js HERO_LOOK), on the same skeleton so they walk the same way. Also adds what unreal/heroes.dsl
needs: HeroIndex on the player controller and IA_SwitchHero on the H key (Tab is fast travel).
Run: python3 unreal/qa.py "$(cat unreal/heroes_setup.py)", then write unreal/heroes.dsl (docs/tech/unreal.md)."""
import unreal

EAL = unreal.EditorAssetLibrary; MEL = unreal.MaterialEditingLibrary; BEL = unreal.BlueprintEditorLibrary
SRC, D = "/Game/Characters/Joshua2/JoshuaHero_m/SkeletalMeshes/JoshuaHero_m", "/Game/Characters/Joshua2/StandIns"

def copy(src, dst):  # made once
    return EAL.load_asset(dst) if EAL.does_asset_exist(dst) else EAL.duplicate_asset(src, dst)

for name, rgb in {"Ben": 0x2a5fb8, "Alexandre": 0x1c1c1f}.items():
    tint = unreal.LinearColor(*[((rgb >> s & 255) / 255) ** 2.2 for s in (16, 8, 0)], 1)
    mesh = copy(SRC, D + "/Hero_" + name)
    slots = []
    for i, slot in enumerate(mesh.get_editor_property("materials")):
        src = slot.get_editor_property("material_interface")
        if "BaseColorFactor" not in [str(n) for n in MEL.get_vector_parameter_names(src)]:
            raise RuntimeError("no BaseColorFactor to tint on " + src.get_path_name())
        mi = copy(src.get_path_name().split(".")[0], "%s/MI_%s_%d" % (D, name, i))
        MEL.set_material_instance_vector_parameter_value(mi, "BaseColorFactor", tint); EAL.save_loaded_asset(mi)
        slot.set_editor_property("material_interface", mi); slots.append(slot)
    mesh.set_editor_property("materials", slots); EAL.save_loaded_asset(mesh)

pc = EAL.load_asset("/Game/ThirdPerson/Blueprints/BP_ThirdPersonPlayerController")
BEL.add_member_variable(pc, "HeroIndex", BEL.get_basic_type_by_name("int"))  # does nothing if it is already there
BEL.compile_blueprint(pc); EAL.save_loaded_asset(pc)

path = "/Game/Input/IA_SwitchHero"
action = EAL.load_asset(path) if EAL.does_asset_exist(path) else \
    unreal.AssetToolsHelpers.get_asset_tools().create_asset("IA_SwitchHero", "/Game/Input", unreal.InputAction, unreal.InputAction_Factory())
EAL.save_loaded_asset(action)
imc = EAL.load_asset("/Game/Input/IMC_Default"); key = unreal.Key(); key.import_text("H")
imc.unmap_key(action, key); imc.map_key(action, key); EAL.save_loaded_asset(imc)  # unmap first: a rerun adds no second H
print("HEROES ready", D)
