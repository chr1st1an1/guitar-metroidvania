@tool
extends RefCounted
## World 1 — A4 Forge Tunnel (44x22), no enemies: a switchback. The upper east door (from The
## Drop) opens on a gallery (stand row 7) that runs west; at the west end three ledges
## (stand rows 10, 13, 15) lead down to the lower tunnel (stand row 18), which runs back east
## past a 2-deep dip and a 2-tile hump to the lower east door: the Forge Gate's west door.
## Forge torches on the tunnel wall mark the way in.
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

const ID := "cave_tunnel"
const TITLE := "FORGE TUNNEL"
## Look of the room: Cfg.ROOM_THEMES key (parallax layers + terrain atlas).
const THEME := "caves"

const MAP: Array[String] = [
	"############################################",
	"############################################",
	"############################################",
	"############################################",
	"##########.................................#",
	"#..........................................2",
	"#..........................................2",
	"#..........................................2",
	"#...........################################",
	"#...........################################",
	"#...........################################",
	"#........###################################",
	"#...........################################",
	"#..........................................#",
	"#####.............................T.....T..#",
	"#..........................................#",
	"#.....###..................................1",
	"#.....###...................###............1",
	"#.....###...................###............1",
	"####################....####################",
	"####################....####################",
	"############################################",
]

## Wall signs (tile coordinates of the text's top-left corner).
const SIGNS := [
	{"col": 30, "row": 15, "text": "THE FORGE >"},
]

## Door digit in MAP -> target room ID and the door digit there.
const DOORS := {
	"2": {"room": "cave_drop", "door": "1"},
	"1": {"room": "forge_gate", "door": "1"},
}
