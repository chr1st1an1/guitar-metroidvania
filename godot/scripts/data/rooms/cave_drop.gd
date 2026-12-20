@tool
extends RefCounted
## World 1 — A3 The Drop (30x34, vertical), no enemies. The east door enters at the top (stand
## row 7); seven rock ledges zig-zag down the shaft, each 3 rows below the last with gaps of 1-3
## tiles, so every step can be climbed back. Walking off an edge on the open side can drop you
## several ledges; the way up is always ledge by ledge. West door at the bottom (stand row 31).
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

const ID := "cave_drop"
const TITLE := "THE DROP"
## Look of the room: Cfg.ROOM_THEMES key (parallax layers + terrain atlas).
const THEME := "caves"

const MAP: Array[String] = [
	"##############################",
	"##############################",
	"##############################",
	"##############################",
	"####.........................#",
	"####.........................2",
	"####.........................2",
	"####.........................2",
	"####................##########",
	"####................##########",
	"####.........................#",
	"####.........#####...........#",
	"####......................####",
	"#.........................####",
	"#...######................####",
	"#.........................####",
	"#.........................####",
	"#............#######......####",
	"#.........................####",
	"###.......................####",
	"###...................########",
	"###..........................#",
	"###..........................#",
	"###..........######..........#",
	"###..........................#",
	"###..........................#",
	"##########...................#",
	"###..........................#",
	"#............................#",
	"1...........#######..........#",
	"1...........#######..........#",
	"1...........#######..........#",
	"##############################",
	"##############################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 5, "row": 27, "text": "< WARM AIR"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"2": {"room": "cave_mouth", "door": "1"},
	"1": {"room": "cave_tunnel", "door": "2"},
}
