extends Cat

func on_enter():
	popularity = popularity + 1

func has_power_bounce() -> bool:
	return popularity > 0
