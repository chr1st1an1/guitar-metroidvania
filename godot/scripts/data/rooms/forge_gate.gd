@tool
extends RefCounted
## World 1 — R1 Forge Gate (40x17): the game's start room and tutorial (docs/world1_forge_plan.md).
## West to east: spawn, control signs and checkpoint, two crawlers (no knights before the pedal), the
## Distortion pedal on a 3-tile dais, a training dummy, then a cracked barrier on the main path and
## the east door to the Foundry. The west wall stays solid until the Altar Sanctum (A0) exists.
## The floor rises and drops by single tiles (low humps, a shallow dip around the dummy).
## The shelf at row 8 (cols 1-5, 6 tiles above the floor) is a secret for the double jump
## (7-string + Wah).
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

const ID := "forge_gate"
const TITLE := "FORGE GATE"

const MAP: Array[String] = [
	"########################################",
	"#................................##....#",
	"#................................##....#",
	"#................................##....#",
	"#................................##....#",
	"#................T.....T.........##....#",
	"#..T..........................T..##..T.#",
	"#................................##....#",
	"######...........................##....#",
	"#................................##....#",
	"#......................P.........CC....#",
	"#...............N....#####.......CC....2",
	"#.........N....####..#####.......CC....2",
	"#A..S.R.#####..###########....A..CC....2",
	"###########################.D.##########",
	"########################################",
	"########################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 7, "row": 7, "text": "THE FORGE AWAITS"},
	{"col": 9, "row": 9, "text": "CRAWLERS HOP ON THE SNARE"},
	{"col": 1, "row": 10, "text": "ARROWS/WASD: MOVE   SPACE/K: JUMP"},
	{"col": 1, "row": 11, "text": "J/X: RIFF - HIT ON THE BEAT FOR 3X!"},
	{"col": 20, "row": 7, "text": "GRAB THE PEDAL"},
	{"col": 26, "row": 8, "text": "HOLD RIFF,"},
	{"col": 26, "row": 9, "text": "RELEASE ON BEAT"},
	{"col": 35, "row": 10, "text": "FOUNDRY"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"2": {"room": "foundry", "door": "1"},
}
