# Run in the editor: python3 unreal/qa.py "$(cat unreal/body_male_install.py)". Imports joshua_body_v4.fbx (unreal/body_male.py)
# onto the body skeleton and points the player's Body at it. Run after every body_build.py, which leaves Body on the built
# mesh, and that keeps the female base shape whatever the sliders say (docs/tech/metahuman-api.md).
import unreal
unreal.SystemLibrary.execute_console_command(None, "Interchange.FeatureFlags.Import.FBX 0")
built = unreal.load_asset("/Game/Unpacked/Joshua/Joshua/Body/SKM_Joshua_BodyMesh")
D = "/Game/VancouverVice/Joshua/Body"
t = unreal.AssetImportTask(); t.filename = REPO + "/unreal/assets/joshua_body_v4.fbx"  # REPO comes from qa.py
t.destination_path = D; t.destination_name = "SKM_BodyMale"; t.automated = True; t.replace_existing = True; t.save = True
ui = unreal.FbxImportUI(); ui.import_mesh = True; ui.import_as_skeletal = True; ui.import_materials = False
ui.import_textures = False; ui.import_animations = False; ui.skeleton = built.skeleton
ui.mesh_type_to_import = unreal.FBXImportType.FBXIT_SKELETAL_MESH; t.options = ui
unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
mesh = unreal.load_asset(D + "/SKM_BodyMale"); print("mesh", mesh)
assert mesh, "joshua_body_v4.fbx did not import"
# the baked VT skin comes through grey on an imported mesh, so a plain skin material (same tone as body_male.py's renders)
# with the freckles from unreal/freckles.py laid over it
import runpy
runpy.run_path(REPO + "/unreal/freckles.py", run_name="__main__")  # writes unreal/assets/freckles.png
t = unreal.AssetImportTask(); t.filename = REPO + "/unreal/assets/freckles.png"
t.destination_path = D; t.destination_name = "T_Freckles"; t.automated = True; t.replace_existing = True; t.save = True
unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
tex = unreal.load_asset(D + "/T_Freckles"); assert tex, "freckles.png did not import"
mel = unreal.MaterialEditingLibrary
if unreal.EditorAssetLibrary.does_asset_exist(D + "/M_SkinFreckled"):
    mat = unreal.load_asset(D + "/M_SkinFreckled")
else:
    mat = unreal.AssetToolsHelpers.get_asset_tools().create_asset("M_SkinFreckled", D, unreal.Material, unreal.MaterialFactoryNew())
    c = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -600, 0)
    c.set_editor_property("constant", unreal.LinearColor(0.85, 0.68, 0.58, 1))
    s = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -600, 300); s.set_editor_property("texture", tex)
    mix = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -300, 0)
    mel.connect_material_expressions(c, "", mix, "A")
    mel.connect_material_expressions(s, "RGB", mix, "B")
    mel.connect_material_expressions(s, "A", mix, "Alpha")
    mel.connect_material_property(mix, "", unreal.MaterialProperty.MP_BASE_COLOR)
    r = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -300, 200); r.set_editor_property("r", 0.6)
    mel.connect_material_property(r, "", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.recompile_material(mat); unreal.EditorAssetLibrary.save_loaded_asset(mat, False)
bp = unreal.load_asset("/Game/ThirdPerson/Blueprints/BP_ThirdPersonCharacter")
sds = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
for h in sds.k2_gather_subobject_data_for_blueprint(bp):
    o = unreal.SubobjectDataBlueprintFunctionLibrary.get_object(unreal.SubobjectDataBlueprintFunctionLibrary.get_data(h))
    if o and o.get_name() == "Body_GEN_VARIABLE":
        o.set_editor_property("skinned_asset", mesh)
        o.set_editor_property("override_materials", [mat] * max(1, len(mesh.materials)))
        print("body", o.get_editor_property("skinned_asset").get_name())
unreal.BlueprintEditorLibrary.compile_blueprint(bp)
print("bp", unreal.EditorAssetLibrary.save_loaded_asset(bp, False))
