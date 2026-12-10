@tool
extends RefCounted
## World 1 — R1 Forge Gate (40x17), first room of the Steel Forge (docs/world1_forge_plan.md).
## West to east: spawn and checkpoint, two crawlers (no knights before the pedal), the Distortion
## pedal on a 3-tile dais, a training dummy, then a cracked barrier on the main path and the east
## door to the Foundry. The west wall gets a door from the Altar Sanctum (A0) later. The shelf at
## row 8 (cols 1-5, 6 tiles above the floor) is a secret for the double jump (7-string + Wah).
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

const ID := "forge_gate"
const TITLE := "FORGE GATE"

const MAP: Array[String] = [
	"########################################",
	"#................................##....#",
	"#................................##....#",
	"#................................##....#",
	"#................................##....#",
	"#......................T.........##....#",
	"#..T........T.................T..##..T.#",
	"#................................##....#",
	"######...........................##....#",
	"#................................##....#",
	"#......................P.........CC....#",
	"#...............N....#####.......CC....2",
	"#..............####..#####.......CC....2",
	"#A..S.R...N....####..#####..D.A..CC....2",
	"########################################",
	"########################################",
	"########################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 2, "row": 11, "text": "THE FORGE AWAITS"},
	{"col": 8, "row": 9, "text": "CRAWLERS HOP ON THE SNARE"},
	{"col": 20, "row": 7, "text": "GRAB THE PEDAL"},
	{"col": 26, "row": 8, "text": "HOLD RIFF,"},
	{"col": 26, "row": 9, "text": "RELEASE ON BEAT"},
	{"col": 35, "row": 10, "text": "FOUNDRY"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"2": {"room": "foundry", "door": "1"},
}
