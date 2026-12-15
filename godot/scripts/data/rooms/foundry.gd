@tool
extends RefCounted
## World 1 — R2 Foundry (100x22). The west ledge sits at the Forge Gate door height; stairs lead
## 5 tiles down to the main floor (the Anvil Halls lie 5 tiles lower). Three vats (cols 30-33,
## 52-55, 72-74) are future lava crucibles — for now harmless 2-deep dips. Two catwalk tiers
## (cols 39-50 row 13, cols 53-62 row 10), 2 knights, 3 crawlers, checkpoints before each knight.
## The floor between the vats rises and drops by 1-2 tiles; knight runs stay flat (11 and 12 tiles).
## Planned, not built yet: the crane girder (row 4, cols 64-72) is a double-jump secret already in
## place; the lift shaft from the Workshop (SC1) will open in the floor around cols 86-97.
##
## Legend:
##   #  solid stone            C  cracked barrier (needs an ON-BEAT charged Distortion attack)
##   S  player spawn (direct start / F3 test warp)
##   P  Distortion pedal pickup D  training dummy
##   A  amp stack (decor, 2x2 tiles, anchored bottom-left)
##   T  wall torch (decor)
##   K  Armored Metronome Knight (patrols along its floor, moves only on kick drums)
##   N  Snare Crawler (unarmored, hops only on the snare)
##   R  checkpoint (respawn point once the player has passed it)
##   1-9  door: 3 cells tall in the left/right edge, bottom cell right above the floor; see DOORS

const ID := "foundry"
const TITLE := "THE FOUNDRY"

const MAP: Array[String] = [
	"####################################################################################################",
	"#..................................................................................................#",
	"#..................................................................................................#",
	"#..................................................................................................#",
	"#...............................................................#########..........................#",
	"#.........................................................T........................................#",
	"#...............................T..................................................................#",
	"#.............................................T....................................................#",
	"#....T......................................................................T...................T..#",
	"#.........................................................N........................................#",
	"#...................T................................##########....................................#",
	"1..................................................................................................#",
	"1............................................N.....................................................#",
	"1..S....A..............................############................................................#",
	"#############......................................................................................#",
	"#############......................................................................................#",
	"################...................###........................................###..................2",
	"#################........N.........###...................R....................###.......#####......2",
	"#################...R..######......######...K...........####......K...........######A...#####......2",
	"##############################....##################....################...#########################",
	"##############################....##################....################...#########################",
	"####################################################################################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 2, "row": 10, "text": "< FORGE GATE"},
	{"col": 18, "row": 13, "text": "MIND THE VATS"},
	{"col": 38, "row": 10, "text": "SHIELDS BREAK ON THE BEAT"},
	{"col": 82, "row": 9, "text": "THE FOUNDRY NEVER SLEEPS"},
	{"col": 89, "row": 12, "text": "ANVIL HALLS >"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"1": {"room": "forge_gate", "door": "2"},
	"2": {"room": "anvil_halls", "door": "1"},
}
