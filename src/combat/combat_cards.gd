class_name CombatCards
## Cartas del modo Combate para las pantallas. Aparte de CombatRun para que las
## reglas no dependan de la interfaz.


static func view(c: CardData, deck_name := "", up := true) -> CardView:
	var v := CardView.from_data(c, up)
	v.strength = CombatRun.strength(c, deck_name)
	return v
