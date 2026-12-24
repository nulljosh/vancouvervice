# Runs inside the editor during Play. Plays mission one: runs out of the Apple Store to its target, passes when BP_Missions says it is complete.
import unreal, math
if "QA" in globals() and QA.get("h"):
    unreal.unregister_slate_post_tick_callback(QA["h"])  # never stack two drivers
world = unreal.UnrealEditorSubsystem().get_game_world()
pawn = unreal.GameplayStatics.get_player_pawn(world, 0)
start = pawn.get_actor_location()
MISSIONS = unreal.GameplayStatics.get_actor_of_class(world, unreal.load_asset("/Game/VancouverVice/BP_Missions").generated_class())
T = MISSIONS.get_editor_property("Targets")[0]
ROUTE = [((T.x - start.x) / 100, (T.y - start.y) / 100)]  # mission one target, metres from spawn
MESH = pawn.get_editor_property("mesh")  # Joshua, set by character.dsl
FEET = ("LeftFoot", "RightFoot")
SWING = 20  # cm the gap between his feet must open and close by on the way, or he is sliding
for b in FEET:
    if not MESH.does_socket_exist(b): raise RuntimeError(f"no {b} bone on the player Mesh, is it JoshuaHero_m?")
QA = {"i": 0, "t": 0.0, "leg": 0.0, "min_z": start.z, "hits": 0, "gap": []}
QA_RESULT = "RUNNING"

def _foot_gap():
    a, b = (MESH.get_socket_location(n) for n in FEET)
    return math.hypot(a.x - b.x, a.y - b.y)

def _finish(msg):
    global QA_RESULT
    unreal.unregister_slate_post_tick_callback(QA["h"]); QA["h"] = None
    QA_RESULT = msg

def _step(dt):
    if not unreal.UnrealEditorSubsystem().get_game_world():
        return _finish("FAIL play stopped mid-test")
    QA["t"] += dt; QA["leg"] += dt
    p = pawn.get_actor_location(); QA["min_z"] = min(QA["min_z"], p.z)
    if QA["min_z"] < start.z - 1000:
        return _finish(f"FAIL fell through the street at {p.x:.0f},{p.y:.0f},{p.z:.0f}")
    tx, ty = ROUTE[QA["i"]]
    dx, dy = start.x + tx * 100 - p.x, start.y + ty * 100 - p.y
    d = math.hypot(dx, dy)
    if d < 150:
        QA["hits"] += 1; QA["i"] += 1; QA["leg"] = 0.0
        if QA["i"] == len(ROUTE):
            QA["i"] -= 1  # hold at the target until the game ticks the mission over
            swing = max(QA["gap"], default=0) - min(QA["gap"], default=0)
            if swing < SWING:
                return _finish(f"FAIL Joshua slides: his feet only swing {swing:.0f} cm")
            if not MISSIONS.get_editor_property("Started"):  # missions never tick over on the title screen
                return _finish(f"FAIL still on the title screen, so mission one cannot finish (feet swing {swing:.0f} cm, no slide). Start a new game in an empty slot while the city streams in")
            if MISSIONS.get_editor_property("Index") >= 1:
                return _finish(f"PASS mission one complete in {QA['t']:.0f}s, lowest z {QA['min_z']:.0f}, feet swing {swing:.0f} cm")
        return
    if QA["leg"] > 20:
        return _finish(f"FAIL stuck {d/100:.1f} m from waypoint {QA['i']} after {QA['hits']} reached")
    QA["gap"].append(_foot_gap())
    pawn.add_movement_input(unreal.Vector(dx / d, dy / d, 0), 1.0)

QA["h"] = unreal.register_slate_post_tick_callback(_step)
print("walking from", start)
