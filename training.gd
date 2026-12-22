extends RefCounted

const LESSONS := [
	{"title": "Udrž pozici", "cells": [8, 0, 5, 6], "kits": [1, 3, 0, 3]},
	{"title": "Shoď držitele lávky", "cells": [2, 0, 12, 6], "kits": [0, 3, 0, 3]},
	{"title": "Odtáhni držitele tunelu", "cells": [8, 1, 9, 6], "kits": [3, 0, 1, 3]},
	{"title": "Uvolni palebnou dráhu", "cells": [8, 10, 9, 5], "kits": [4, 1, 0, 3]},
]

static func objective(game: Node2D) -> String:
	match game.lesson:
		0:
			return "Předej tah klávesou Enter. Bod se započítá až po tahu soupeře." \
				if game.occupant(game.TUNNEL_POINT) in [0, 1] else "Pravým klikni na zvýrazněný bod v tunelu."
		1:
			return "Pravým klikni na brouka na lávce. Pruhované T ho může shodit do jámy."
		2:
			return "Pravým klikem stáhni soupeře za roháče nebo ho přetlač na volné pole." \
				if game.held[0] == 2 else "Roháčem klikni pravým na držitele bodu a sevři ho."
		3:
			if game.positions[1] == 10:
				return "Levým vyber spojence vpravo. Pravým ho pošli o pole dál."
			return "Levým kliknutím potvrď směr výstřiku." if game.aiming \
				else "Levým vyber prskavce a pravým klikni na soupeře pro náhled výstřiku."
	return ""

static func result(game: Node2D) -> int:
	match game.lesson:
		0:
			return 1 if game.control_score[0] > 0 else 0
		1:
			return 1 if game.positions[2] == game.IMPACT_CELL else 0
		2:
			return 1 if game.positions[2] != game.TUNNEL_POINT and game.held[0] == 2 else 0
		3:
			if game.health[1] < game.MAX_HP:
				return -1
			return 1 if game.health[2] < game.MAX_HP else 0
	return 0

static func focus_cell(game: Node2D) -> int:
	match game.lesson:
		0:
			return game.TUNNEL_POINT
		1:
			return game.positions[2]
		2:
			return 7 if game.held[0] == 2 else game.positions[2]
		3:
			if game.positions[1] == 10:
				return 11 if game.selected == 1 else game.positions[1]
			if game.selected != 0:
				return game.positions[0]
			return game.positions[2] if game.aiming else -1
	return -1
