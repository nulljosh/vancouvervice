# Runs inside the editor during Play. Walks up to the getaway car, presses E, holds W for 6 s through Enhanced Input
# injection (the same path a real keypress takes), presses E again to get out, then reports.
# Getting in the car must give a wanted star; standing still after must get the player BUSTED by the cop car.
# E is tapped every 0.5 s until the pawn changes (one tap can be missed), so each step waits on the real state with a timeout.
import unreal
if "DRIVE" in globals() and DRIVE.get("h"):
    unreal.unregister_slate_post_tick_callback(DRIVE["h"])
world = unreal.UnrealEditorSubsystem().get_game_world()
pc = unreal.GameplayStatics.get_player_controller(world, 0)
sub = [o for o in unreal.ObjectIterator(unreal.EnhancedInputLocalPlayerSubsystem) if o.get_world() == world][0]  # Python has no local-player subsystem getter
EnterCar = unreal.load_asset("/Game/Input/IA_EnterCar")
Throttle = unreal.load_asset("/Game/VehicleTemplate/Input/Actions/IA_Throttle")
car = unreal.GameplayStatics.get_actor_of_class(world, unreal.load_asset("/Game/VehicleTemplate/Blueprints/SportsCar/BP_VehicleAdvSportsCar").generated_class())
walker = pc.get_controlled_pawn()
MISSIONS = unreal.GameplayStatics.get_actor_of_class(world, unreal.load_asset("/Game/VancouverVice/BP_Missions").generated_class())
T0 = MISSIONS.get_editor_property("Targets")[0]
walker.set_actor_location(unreal.Vector(T0.x, T0.y, walker.get_actor_location().z + 50), False, True)  # finish mission one on the spot
DRIVE = {"t": 0.0, "stage": "mission1", "start": None, "tap": 0.0, "busted0": MISSIONS.get_editor_property("Busted")}
QA_RESULT = "RUNNING"

def press(action, value=1.0):
    sub.inject_input_vector_for_action(action, unreal.Vector(value, 0, 0), [], [])

def _finish(msg):
    global QA_RESULT
    unreal.unregister_slate_post_tick_callback(DRIVE["h"]); DRIVE["h"] = None
    QA_RESULT = msg

def _tap_every(action, every):  # one tap now, then one each `every` seconds
    if DRIVE["t"] >= DRIVE["tap"]:
        press(action); DRIVE["tap"] = DRIVE["t"] + every

def _step(dt):
    if not unreal.UnrealEditorSubsystem().get_game_world():
        return _finish("FAIL play stopped mid-test")
    DRIVE["t"] += dt
    if DRIVE["stage"] == "mission1":
        if MISSIONS.get_editor_property("Index") >= 1:
            if not car:
                return _finish("FAIL no getaway car in the level")
            walker.set_actor_location(car.get_actor_location() + unreal.Vector(0, -300, 120), False, True)
            DRIVE["stage"] = "enter"; DRIVE["t"] = 0.0; DRIVE["tap"] = 0.0
        elif DRIVE["t"] > 15:
            return _finish("FAIL mission one never completed at its target")
    elif DRIVE["stage"] == "enter":
        if pc.get_controlled_pawn() == car:
            DRIVE["stage"] = "drive"; DRIVE["t"] = 0.0; DRIVE["start"] = car.get_actor_location()
        elif DRIVE["t"] > 8.0:
            return _finish("FAIL E did not put the player in the car")
        else:
            _tap_every(EnterCar, 0.5)
    elif DRIVE["stage"] == "drive":
        press(Throttle, 1.0); DRIVE["frames"] = DRIVE.get("frames", 0) + 1
        DRIVE["wanted"] = DRIVE.get("wanted", False) or MISSIONS.get_editor_property("Stars") >= 1
        if DRIVE["t"] > 6.0:
            DRIVE["dist"] = (car.get_actor_location() - DRIVE["start"]).length() / 100
            DRIVE["stage"] = "wait_out"; DRIVE["t"] = 0.0; DRIVE["tap"] = 0.0
    elif DRIVE["stage"] == "wait_out":
        if pc.get_controlled_pawn() == walker or DRIVE["t"] > 8.0:
            DRIVE["out"] = pc.get_controlled_pawn() == walker and not walker.get_editor_property("hidden")
            DRIVE["stage"] = "busted"; DRIVE["t"] = 0.0
        else:
            _tap_every(EnterCar, 0.5)
    elif DRIVE["stage"] == "busted":  # stand still on foot: the cop should catch up and bust the player
        busted = MISSIONS.get_editor_property("Busted") > DRIVE["busted0"]  # a bust from before this test does not count
        if busted or DRIVE["t"] > 30:
            ok = DRIVE["dist"] > 5 and DRIVE["out"] and DRIVE["wanted"] and busted
            return _finish(f"{'PASS' if ok else 'FAIL'} drove {DRIVE['dist']:.1f} m in 6 s at {DRIVE['frames'] / 6:.0f} fps, got back out: {DRIVE['out']}, wanted: {DRIVE['wanted']}, busted after {DRIVE['t']:.0f} s: {busted}")

DRIVE["h"] = unreal.register_slate_post_tick_callback(_step)
print("driving test armed")
