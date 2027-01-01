extends RefCounted
## Only for the web page: the game comes in parts, and the planes with their cockpits and cabins are fetched when somebody flies them. The apps have everything.
## web/shell.html does the fetching and keeps the parts in the browser, so a part is fetched only once.
static var web := OS.has_feature("web") and Engine.has_meta("parts"); static var here := {}; static var asked := {}; static var want := 0
static func groups(id: String) -> Array: return boot().groups_of(id)
static func boot(): return Engine.get_meta("parts")
static func have(id: String) -> bool: return not web or boot().has_all(groups(id))
## fetch a plane in the background; done(ok) when it is there
static func fetch(id: String, done := Callable()) -> void:
	if have(id):
		if done.is_valid(): done.call(true)
		return
	if asked.has(id):
		if done.is_valid(): asked[id].append(done)
		return
	asked[id] = [done] if done.is_valid() else []; var ok: bool = await boot().bring(groups(id)); var L: Array = asked[id]; asked.erase(id)
	for f in L: f.call(ok)
## how far it is, 0..1
static func step(id: String) -> float: return boot().step(groups(id)) if web else 1.0
