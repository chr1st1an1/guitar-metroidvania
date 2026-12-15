@tool
extends RefCounted
## World 1 — R3 Anvil Halls (90x17). Checkpoint, then the hammer corridor under a solid housing
## (cols 24-44, rows 1-7): steam hammers (not coded yet) will hang in rows 8-10 at cols 27-28,
## 33-34 and 39-40 and drop on the kick into the 3-tile passage (rows 11-13); a knight patrols
## between them. Then a hall under the upper gallery (row 8, cols 48-56, 6 tiles above the floor:
## double-jump secret), and a knight on a 3-tile dais (cols 62-71), then steps and a 2-tile shelf.
## The floor has 1-tile humps; the corridor floor (cols 26-42) stays flat for the hammers and the knight.
## Planned exits, still solid wall: floor shaft down to the Quench Tanks (R4) around cols 75-77,
## the chimney grate (SC2) in the east wall around rows 6-8, the Tempering Vault (X3) hatch in the
## floor around col 30.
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

const ID := "anvil_halls"
const TITLE := "ANVIL HALLS"

const MAP: Array[String] = [
	"##########################################################################################",
	"#.......................#####################............................................#",
	"#.......................#####################............................................#",
	"#.......................#####################............................................#",
	"#.......................#####################............................................#",
	"#.......................#####################.......T....................................#",
	"#.......T.........T.....#####################...............T...............T.........T..#",
	"#.......................#####################............................................#",
	"#...............................................#########................................#",
	"#........................................................................................#",
	"#..................................................................K.....................#",
	"1.............................................................##########.................#",
	"1.............................................................############....#####......#",
	"1..S..A.....N..####.R.####..........K......####......K....N...#####################.A....#",
	"########..################################################################################",
	"##########################################################################################",
	"##########################################################################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 2, "row": 9, "text": "< FOUNDRY"},
	{"col": 12, "row": 9, "text": "HAMMERS FALL ON THE KICK"},
	{"col": 72, "row": 7, "text": "THE ANVILS NEVER REST"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"1": {"room": "foundry", "door": "2"},
}
