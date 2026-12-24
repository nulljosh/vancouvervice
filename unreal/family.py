"""Stand-ins for Brian (Dad), Christine (Mom) and Sarah (sister), standing in a circle and facing each other. They are
crowd models already in /Game/VancouverVice/People playing their idle, until there are face scans (unreal/face_scan.py).
Run: python3 unreal/qa.py "SCENE='garage'; $(cat unreal/family.py)"   (garage, dinner or dock)
One scene at a time: a new run moves the family, so nobody is in two places at once."""
import math, unreal

BODY = {"Brian": "male_adult_07", "Christine": "female_adult_07", "Sarah": "female_adult_01"}  # Brian's is his browser game body
SCENES = {  # world metres, +x east, +y south
    "garage": (-2668, 1636),   # Dad's garage on Yew Street
    "dinner": (-2676, 1644),   # the open lot beside the garage: the family has no house on the map yet
    "dock": (-457, -797.7),    # the seawall path at the Coal Harbour marina
}
Z = -6840; EAS = unreal.EditorActorSubsystem(); cx, cy = SCENES[SCENE]

A = {str(x.asset_name): str(x.package_name) for x in unreal.AssetRegistryHelpers.get_asset_registry().get_assets_by_path("/Game/VancouverVice/People", True)}
missing = [n for b in BODY.values() for n in (b, b + "idle") if n not in A]
if missing: raise RuntimeError("not in /Game/VancouverVice/People: " + ", ".join(missing))  # before anything is removed

# the crowd's Blueprint already turns and lifts these models to stand and face forward: use the same offset
ped = EAS.spawn_actor_from_class(unreal.load_asset("/Game/VancouverVice/BP_Pedestrian").generated_class(), unreal.Vector(0, 0, 0))
fit = ped.get_component_by_class(unreal.SkeletalMeshComponent).get_relative_transform(); EAS.destroy_actor(ped)

for a in EAS.get_all_level_actors():
    if a.get_actor_label().startswith("Family_"): EAS.destroy_actor(a)
for i, (name, body) in enumerate(BODY.items()):
    t = math.radians(120 * i)
    at = unreal.Transform(unreal.Vector(cx * 100 + 100 * math.cos(t), cy * 100 + 100 * math.sin(t), Z), unreal.Rotator(roll=0, pitch=0, yaw=120 * i + 180), unreal.Vector(1, 1, 1))
    a = EAS.spawn_actor_from_class(unreal.SkeletalMeshActor, at.translation); a.set_actor_label("Family_" + name); a.set_folder_path("Family")
    a.set_actor_transform(unreal.MathLibrary.compose_transforms(fit, at), False, False)
    b = a.skeletal_mesh_component; b.set_skeletal_mesh_asset(unreal.load_asset(A[body]))
    b.set_editor_property("animation_mode", unreal.AnimationMode.ANIMATION_SINGLE_NODE)
    b.set_editor_property("animation_data", unreal.SingleAnimationPlayData(anim_to_play=unreal.load_asset(A[body + "idle"]), saved_looping=True, saved_playing=True, saved_play_rate=1.0))
unreal.EditorLoadingAndSavingUtils.save_dirty_packages(True, True)
print("FAMILY", SCENE, "placed", len(BODY))
