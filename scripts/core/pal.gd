class_name Pal
extends RefCounted
## Pocket Heist palette. The four blueprint tokens are NAVY, GOLD, DANGER and
## MINT; everything else is derived to sit with them. Guards' sight is red
## with a solid edge, cameras' gold with a dashed edge: never colour alone.

const NAVY := Color("283D5C")
const GOLD := Color("EBC26B")
const DANGER := Color("DB6E71")
const MINT := Color("DAF1E8")

const INK := Color("F1F5F9")
const INK_SOFT := Color("B3C2D3")
const INK_DARK := Color("16243A")
const NAVY_DEEP := Color("1C2C45")
const NAVY_SOFT := Color("344D72")
const NAVY_PALE := Color("46628B")
const FLOOR := Color("3A5478")
const FLOOR_LINE := Color("41608A")
const WALL := Color("1E2E48")
const WALL_TOP := Color("5675A0")
const GOLD_DEEP := Color("B98B2C")
const DANGER_DEEP := Color("A94448")
const MINT_DEEP := Color("5FB898")
const ROUTE := Color("8CF0D0")
const BOX := Color("C9A06A")
const BOX_DEEP := Color("9A7444")
const WHITE := Color("FFFFFF")
const SHADOW := Color(0, 0, 0, 0.25)


static func ui() -> Dictionary:
	return {
		"bg": NAVY,
		"surface": NAVY_SOFT,
		"surface_alt": NAVY_PALE,
		"primary": GOLD,
		"on_primary": INK_DARK,
		"accent": MINT_DEEP,
		"on_accent": INK_DARK,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": DANGER,
		"success": MINT_DEEP,
		"outline": Color(1, 1, 1, 0.16),
	}
