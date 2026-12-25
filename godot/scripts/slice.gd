extends RefCounted
## Spreads long work over frames. The browser build raises the whole city this way while you already play: a loop that asks
## `if Slice.due(): await Slice.rest()` stops for a frame whenever it has had its share. Off (the default), due() is always
## false, nothing waits, and every builder runs straight through in one call as it always has.

static var share := 0  # microseconds of work a frame; 0 is off
static var _until := 0

static func start(us: int) -> void: share = us; _until = Time.get_ticks_usec() + us
static func stop() -> void: share = 0
static func due() -> bool: return share > 0 and Time.get_ticks_usec() > _until
static func rest() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	_until = Time.get_ticks_usec() + share
