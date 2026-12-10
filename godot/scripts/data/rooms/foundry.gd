@tool
extends RefCounted
## World 1 — R2 Foundry, SKETCH (64x20; planned 100x22). Terrain, the door back to the Forge Gate,
## two catwalks, 2 knights, 3 crawlers and a checkpoint. The two 2-deep pits (cols 14-16, 40-43)
## are future lava crucibles — harmless dips for now. No east door yet.
##
## Legend:
##   #  solid stone            C  cracked barrier (needs an ON-BEAT charged Distortion attack)
##   S  player spawn (direct start in this room, for testing)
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
	"################################################################",
	"#..............................................................#",
	"#..............................................................#",
	"#..............................................................#",
	"#..............................................................#",
	"#...............................T.................T............#",
	"#..............................................................#",
	"#..............................................................#",
	"#....T............T.........................T...............T..#",
	"#..............................................................#",
	"#................................N................N............#",
	"#..........................############.......#########........#",
	"#..............................................................#",
	"#...........................................................A..#",
	"1...................######...............................#######",
	"1...................######...............................#######",
	"1..S..A..N........R.######.....K...................K.....#######",
	"##############...#######################....####################",
	"##############...#######################....####################",
	"################################################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 2, "row": 11, "text": "< FORGE GATE"},
	{"col": 26, "row": 7, "text": "SHIELDS BREAK ON THE BEAT"},
	{"col": 46, "row": 7, "text": "THE FOUNDRY NEVER SLEEPS"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"1": {"room": "forge_gate", "door": "2"},
}
