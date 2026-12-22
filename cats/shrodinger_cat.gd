extends Cat

var alive : bool

var rng = RandomNumberGenerator.new()

func shop_toggle_alive():
	alive = !alive
	trouble = 0 if alive else 1

func on_enter():
	alive = rng.randi_range(0, 1) == 0
	trouble = 0 if alive else 1

func get_animation_state() -> String:
	return "alive" if alive else "dead"

func get_cash(cats : Array[Cat]):
	if alive:
		return cash
	else:
		return cash + 4

func get_popularity(cats : Array[Cat], tree_size : int):
	if alive:
		return popularity + 4
	else:
		return popularity
