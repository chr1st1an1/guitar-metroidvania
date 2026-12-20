@tool
extends RefCounted
## World 1 — A2 Cave Mouth (46x17), no enemies. East to west: a low passage, two 2-tile climbs
## onto a rock ridge (stand row 8), a 6-tile drop into a wide hollow (a rock pillar at cols 20-21,
## stand row 11, is the way back up: 3 + 3 tiles), then a 2-tile step up to the west door (The Drop).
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

const ID := "cave_mouth"
const TITLE := "CAVE MOUTH"
## Look of the room: Cfg.ROOM_THEMES key (parallax layers + terrain atlas).
const THEME := "caves"

const MAP: Array[String] = [
	"##############################################",
	"##############################################",
	"##############################################",
	"###################.....######################",
	"###############.........######################",
	"############................##################",
	"############....................##....########",
	"########........................##....########",
	"########..............................########",
	"#.......................####.................#",
	"1.......................####.................2",
	"1.......................########.............2",
	"1...................##..########.............2",
	"############........##..######################",
	"############........##..######################",
	"##############################################",
	"##############################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 30, "row": 8, "text": "DEEPER..."},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"2": {"room": "arrival", "door": "1"},
	"1": {"room": "cave_drop", "door": "2"},
}
