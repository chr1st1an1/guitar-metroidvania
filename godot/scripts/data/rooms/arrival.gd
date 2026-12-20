@tool
extends RefCounted
## World 1 — A1 The Rift (40x17): the run starts here. The hero arrives from their own world
## through a portal at S (east plateau, 10 free tiles above it), unarmed: no enemies, barriers or
## pickups. West: a 2-tile drop, two rock pillars between three lava chasms (gaps 2-4 tiles, 3-4 deep;
## each chasm has a 3-tile step out on one side), then the cave mouth door (door 1) to the caves.
## Terrain: cave stone (the cliffs of the backdrop are the same dark rock).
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

const ID := "arrival"
const TITLE := "THE RIFT"
## Look of the room: Cfg.ROOM_THEMES key (parallax layers + terrain atlas).
const THEME := "intro"
## Arrival sequence played at S (portal opens, hero steps out walking west, portal closes):
## implemented by the room script (VerticalSlice); keep 4+ free tiles above S.
const INTRO := "portal"

const MAP: Array[String] = [
	"########################################",
	"########...............................#",
	"########...............................#",
	"#######................................#",
	"#######................................#",
	"#####..................................#",
	"#####..................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"1......................................#",
	"1................................S.....#",
	"1..........###..............############",
	"#######....###...###........############",
	"#######....###...###..##################",
	"#######....###...###..##################",
	"########################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 26, "row": 9, "text": "< THE CAVES"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"1": {"room": "cave_mouth", "door": "2"},
}
