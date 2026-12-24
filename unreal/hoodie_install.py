# Run in the editor: python3 unreal/qa.py "$(cat unreal/hoodie_install.py)", after reimport_clothes.py. Grey hoodie on the
# player with the Gastown Polo logo on the chest. It starts hidden, so the polo stays on: to wear it, hide Polo and show Hoodie.
import unreal
bp=unreal.load_asset("/Game/ThirdPerson/Blueprints/BP_ThirdPersonCharacter")
sds=unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
COMPS={}
for h in sds.k2_gather_subobject_data_for_blueprint(bp):
    o=unreal.SubobjectDataBlueprintFunctionLibrary.get_object(unreal.SubobjectDataBlueprintFunctionLibrary.get_data(h))
    if o: COMPS[o.get_name()]=(o, h)
at=unreal.AssetToolsHelpers.get_asset_tools(); mel=unreal.MaterialEditingLibrary
P="/Game/VancouverVice/Joshua/Hoodie/"
mesh=unreal.load_asset(P+"SKM_Hoodie"); assert mesh, "hoodie.fbx is not imported, run reimport_clothes.py first"
t=unreal.AssetImportTask(); t.filename="/Users/joshua/Documents/Code/vancouvervice/unreal/assets/gastown_polo.png"
t.destination_path=P[:-1]; t.destination_name="T_GastownPolo"; t.automated=True; t.replace_existing=True; t.save=True
at.import_asset_tasks([t])
tex=unreal.load_asset(P+"T_GastownPolo"); assert tex, "gastown_polo.png did not import, run node unreal/logo_png.mjs"
if unreal.EditorAssetLibrary.does_asset_exist(P+"M_HoodieGrey"):
    grey=unreal.load_asset(P+"M_HoodieGrey")
else:
    grey=at.create_asset("M_HoodieGrey", P[:-1], unreal.Material, unreal.MaterialFactoryNew())
    grey.set_editor_property("two_sided", True)  # the hood shows its inside
    c=mel.create_material_expression(grey, unreal.MaterialExpressionConstant3Vector, -300, 0)
    c.set_editor_property("constant", unreal.LinearColor(0.22,0.23,0.25,1))
    mel.connect_material_property(c, "", unreal.MaterialProperty.MP_BASE_COLOR)
    r=mel.create_material_expression(grey, unreal.MaterialExpressionConstant, -300, 200); r.set_editor_property("r", 0.8)
    mel.connect_material_property(r, "", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.recompile_material(grey); unreal.EditorAssetLibrary.save_loaded_asset(grey, False)
if unreal.EditorAssetLibrary.does_asset_exist(P+"M_HoodieLogo"):
    logo=unreal.load_asset(P+"M_HoodieLogo")
else:
    logo=at.create_asset("M_HoodieLogo", P[:-1], unreal.Material, unreal.MaterialFactoryNew())
    logo.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
    s=mel.create_material_expression(logo, unreal.MaterialExpressionTextureSample, -400, 0); s.set_editor_property("texture", tex)
    mel.connect_material_property(s, "RGB", unreal.MaterialProperty.MP_BASE_COLOR)
    mel.connect_material_property(s, "A", unreal.MaterialProperty.MP_OPACITY_MASK)
    r=mel.create_material_expression(logo, unreal.MaterialExpressionConstant, -300, 300); r.set_editor_property("r", 0.8)
    mel.connect_material_property(r, "", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.recompile_material(logo); unreal.EditorAssetLibrary.save_loaded_asset(logo, False)
if "Hoodie_GEN_VARIABLE" in COMPS:
    comp=COMPS["Hoodie_GEN_VARIABLE"][0]
else:
    h,fail=sds.add_new_subobject(unreal.AddNewSubobjectParams(parent_handle=COMPS["CharacterMesh0"][1], new_class=unreal.SkeletalMeshComponent, blueprint_context=bp))
    print("add:", fail)
    sds.rename_subobject(h, unreal.Text("Hoodie"))
    comp=unreal.SubobjectDataBlueprintFunctionLibrary.get_object(unreal.SubobjectDataBlueprintFunctionLibrary.get_data(h))
    comp.set_editor_property("hidden_in_game", True)
comp.set_editor_property("skinned_asset", mesh)
slots=[str(m.get_editor_property("material_slot_name")) for m in mesh.materials]; print("slots", slots)
comp.set_editor_property("override_materials", [logo if "Logo" in n else grey for n in slots])
unreal.BlueprintEditorLibrary.compile_blueprint(bp)
print(unreal.EditorAssetLibrary.save_loaded_asset(bp, False), comp.get_name(), comp.get_attach_parent().get_name() if comp.get_attach_parent() else None)
