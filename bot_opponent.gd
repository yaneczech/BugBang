extends RefCounted

enum Action { END_TURN, MOVE, ATTACK, ESCAPE, BRACE, SPRAY, SHOVE_GRIP }

# The two slots have different jobs. Each can take the other route if its
# partner already covers it, or if it is the only one still on the map.
func choose(game: Node2D) -> Vector3i:
	var best := Vector3i(-1, Action.END_TURN, -1)
	var best_score := 0
	var first_unit: int = game.active * 2
	for unit in range(first_unit, first_unit + 2):
		if game.health[unit] == 0:
			continue
		var cell: int = game.positions[unit]
		var captive: int = game.held[unit]
		var routes: Dictionary = game.reachable(unit)
		if game.grabbed_by(unit) >= 0:
			if game.points >= 1 and best_score < 110:
				best = Vector3i(unit, Action.ESCAPE, -1)
				best_score = 110
			continue
		if captive >= 0:
			if game.positions[captive] in game.CONTROL_CELLS and cell not in game.CONTROL_CELLS:
				if game.points >= game.SHOVE_GRIP_COST and game.grip_destination(unit, captive) >= 0 and best_score < 190:
					best = Vector3i(unit, Action.SHOVE_GRIP, -1)
					best_score = 190
				for destination in routes:
					if best_score < 185:
						best = Vector3i(unit, Action.MOVE, destination)
						best_score = 185
			continue
		for target in range(4):
			if not game.can_attack(target, unit):
				continue
			var score := attack_priority(game, unit, target, routes)
			if score > best_score:
				best = Vector3i(unit, Action.ATTACK, target)
				best_score = score
		if game.can_spray(unit):
			for direction in game.options(cell):
				var score := spray_priority(game, unit, cell, direction)
				if score > best_score:
					best = Vector3i(unit, Action.SPRAY, direction)
					best_score = score
			if cell not in game.CONTROL_CELLS and not blocks_defense(game, cell):
				for destination in routes:
					var steps: int = routes[destination].size()
					if game.points - steps < game.spray_cost(unit) or destination == game.IMPACT_CELL:
						continue
					for direction in game.options(destination):
						var shot := spray_priority(game, unit, destination, direction)
						var score := shot - 15 - steps * 4
						if score > best_score:
							best = Vector3i(unit, Action.MOVE, destination)
							best_score = score

		if cell in game.CONTROL_CELLS:
			if game.can_brace(unit) and best_score < 26:
				best = Vector3i(unit, Action.BRACE, -1)
				best_score = 26
			continue
		var blocking := blocks_defense(game, cell)
		for objective in game.CONTROL_CELLS:
			var keeper: int = game.occupant(objective)
			if keeper >= 0 and keeper / 2 == game.active:
				continue
			var preference := 18 if objective == game.CONTROL_CELLS[unit % 2] else 0
			var goals := approach_cells(game, objective, keeper, unit)
			var remaining := distance_to(game, cell, goals, unit)
			for destination in routes:
				if blocking and not blocks_defense(game, destination):
					continue
				var next_distance := distance_to(game, destination, goals, unit)
				if next_distance >= remaining:
					continue
				var steps: int = routes[destination].size()
				var score := 22 + preference + mini(remaining - next_distance, 6) * 5 - steps
				if destination == objective and keeper < 0:
					score += 54
				elif keeper >= 0 and next_distance == 0 and not game.attacked[unit]:
					var grappler: bool = game.kits[unit] in [2, 3]
					var attack_cost := 3 if grappler and game.health[keeper] > 1 else 2
					var can_displace: bool = not game.braced[keeper] \
						and (grappler or game.kits[unit] == 1 or (game.kits[unit] == 0 and objective == game.BRIDGE_POINT))
					if not game.is_sprayer(unit) and game.points - steps >= attack_cost and (can_displace or game.health[keeper] == 1):
						score += 35
						if keeper in game.defending_units:
							score += 18
				if keeper >= 0 and next_distance == 0 and keeper in game.defending_units:
					score += 65
				if score > best_score:
					best = Vector3i(unit, Action.MOVE, destination)
					best_score = score
	return best

func blocks_defense(game: Node2D, cell: int) -> bool:
	for keeper in game.defending_units:
		if keeper >= 0 and keeper / 2 != game.active and cell in game.options(game.positions[keeper]):
			return true
	return false

func attack_priority(game: Node2D, unit: int, target: int, routes: Dictionary) -> int:
	var target_cell: int = game.positions[target]
	var on_point: bool = target_cell in game.CONTROL_CELLS
	var horn: bool = game.kits[unit] < 2
	var grappler: bool = game.kits[unit] in [2, 3]
	var scout: bool = game.kits[unit] == game.SCOUT
	var result: Vector2i = game.horn_result(target, unit) if horn else Vector2i(target_cell, 1)
	var knockout: bool = game.health[target] <= result.y
	var removes_holder := knockout or result.x != target_cell
	if grappler and not game.braced[target]:
		var can_pull: bool = game.points >= 3 and not routes.is_empty()
		var can_shove: bool = game.points >= 2 + game.SHOVE_GRIP_COST and game.grip_destination(unit, target) >= 0
		if can_pull or can_shove:
			removes_holder = removes_holder or game.positions[unit] not in game.CONTROL_CELLS
	if on_point and removes_holder:
		var under_defense: bool = target in game.defending_units
		return 150 + (20 if under_defense else 0) + result.y
	if knockout:
		return 105
	var origin: int = game.positions[unit]
	if origin in game.CONTROL_CELLS and target_cell in game.options(origin):
		if not game.braced[target] and (grappler or (horn and result.x not in game.options(origin) and result.x != target_cell)):
			return 118
	# A last-point grab leaves the captive free to escape at the start of its
	# turn. Prefer moving the other beetle unless this grip opens a later drag.
	if grappler and on_point and not removes_holder:
		return 16
	if scout:
		var approach: int = game.scout_approach(unit, target)
		if approach >= 0:
			if origin in game.CONTROL_CELLS:
				return 0
			return 108 if approach in game.CONTROL_CELLS or blocks_defense(game, approach) else 88
	return 58 + result.y * 3

func spray_priority(game: Node2D, unit: int, origin: int, direction: int) -> int:
	var lane: Array[int] = game.spray_lane(direction, true, unit, origin)
	var targets: Array = game.spray_targets(lane, unit)
	var score := 0
	var enemies := 0
	for index in range(targets.size()):
		var target: int = targets[index]
		var damage: int = game.spray_damage(unit, index)
		if target / 2 == game.active:
			if game.health[target] <= damage:
				return 0
			score -= 95 if game.positions[target] in game.CONTROL_CELLS else 75
			continue
		enemies += 1
		score += 33 + damage * 14
		if game.health[target] <= damage:
			score += 62 + (72 if target in game.defending_units else 0)
		elif game.braced[target]:
			score += 12
	return maxi(score + (20 if enemies > 1 else 0), 0) if enemies > 0 else 0

func approach_cells(game: Node2D, objective: int, keeper: int, unit: int) -> Array[int]:
	if keeper < 0:
		return [objective]
	var result: Array[int] = []
	for cell in game.options(objective):
		if game.occupant(cell) in [-1, unit]:
			result.append(cell)
	return result

func distance_to(game: Node2D, origin: int, goals: Array[int], walker: int) -> int:
	var distance := {origin: 0}
	var frontier: Array[int] = [origin]
	while not frontier.is_empty():
		var cell: int = frontier.pop_front()
		if cell in goals:
			return distance[cell]
		for next in game.options(cell):
			if distance.has(next) or game.occupant(next) not in [-1, walker]:
				continue
			distance[next] = distance[cell] + 1
			frontier.append(next)
	return 99
