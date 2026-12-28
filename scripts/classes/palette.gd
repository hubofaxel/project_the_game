@tool
class_name Palette
extends RefCounted
## The game's named colors, grouped into palettes: the "Heroic Pixel" design system.
## Each level picks one with its Palette setting: Levels 1–5 use "daybreak", a warm
## sunrise, and later levels use "ember", a volcanic night. "classic" keeps the original
## colors for anything that still asks for it.
##
## Spikes are always dark triangles (role "spike") with a hot tip ("spike_tip"); magma
## and other dangers that are not spikes use "hazard". Only the hero has an "outline".
##
## Give a ColorRect, Polygon2D, Line2D or Label the PaletteColor script and pick its
## role in the Inspector. When a level starts, every tagged node repaints with that
## level's palette, including shared pieces such as spikes and the player.
## Scenes also store each tagged node's color so the editor can show it: a level
## stores its own palette, and shared pieces store the default palette.
## tests/palette.gd fails when a stored color differs from its role.

const DEFAULT := "ember"
const GROUP := &"palette_color"

const THEMES := {
	"ember": {
		"backdrop": Color("#1f1420"),
		"solid": Color("#47333f"),
		"ledge": Color("#6e525c"),
		"side_wall": Color("#33242d"),
		"crumbly": Color("#d9a46c"),
		"crack": Color("#6e3d26"),
		"hazard": Color("#ff3b2f"),
		"spike": Color("#0d070b"),
		"spike_tip": Color("#ff6a3d"),
		"coin": Color("#ffd23f"),
		"coin_rim": Color("#c47a12"),
		"exit_locked": Color("#5b4a57"),
		"exit_open": Color("#3ff0a8"),
		"player": Color("#45b8ff"),
		"eyes": Color("#ffffff"),
		"pupils": Color("#1f1420"),
		"outline": Color("#140c14"),
		"text": Color("#fff4e0"),
	},
	"daybreak": {
		"backdrop": Color("#ffb38a"),
		"solid": Color("#22463f"),
		"ledge": Color("#6fbf4e"),
		"side_wall": Color("#173029"),
		"crumbly": Color("#d9a46c"),
		"crack": Color("#6e3d26"),
		"hazard": Color("#ff3b2f"),
		"spike": Color("#4a0f1c"),
		"spike_tip": Color("#ff6a4d"),
		"coin": Color("#ffd23f"),
		"coin_rim": Color("#c47a12"),
		"exit_locked": Color("#5b4a57"),
		"exit_open": Color("#3ff0a8"),
		"player": Color("#45b8ff"),
		"eyes": Color("#ffffff"),
		"pupils": Color("#1f1420"),
		"outline": Color("#140c14"),
		"text": Color("#fff4e0"),
	},
	"classic": {
		"backdrop": Color(0.3, 0.3, 0.3),
		"solid": Color(0.4, 0.2, 0.1),
		"ledge": Color(0.47, 0.29, 0.19),
		"side_wall": Color(0.36, 0.34, 0.32),
		"crumbly": Color(0.78, 0.62, 0.42),
		"crack": Color(0.36, 0.24, 0.14),
		"hazard": Color(0.75, 0.76, 0.78),
		"spike": Color(0.75, 0.76, 0.78),
		"spike_tip": Color.WHITE,
		"coin": Color("#ffe27a"),
		"coin_rim": Color("#b8741a"),
		"exit_locked": Color.DIM_GRAY,
		"exit_open": Color.LIME_GREEN,
		"player": Color(0.2, 0.6, 1),
		"eyes": Color.WHITE,
		"pupils": Color.BLACK,
		"outline": Color.BLACK,
		"text": Color.WHITE,
	},
}

## The palette of the level that is playing.
static var active := DEFAULT

## Returns a role's color from the named palette, or from the active one.
## A misspelled role comes back magenta so it stands out on screen.
static func of(role: String, palette: String = "") -> Color:
	var colors: Dictionary = THEMES.get(active if palette.is_empty() else palette, THEMES[DEFAULT])
	return colors.get(role, Color.MAGENTA)

static func has_role(role: String) -> bool:
	return THEMES[DEFAULT].has(role)

static func has_palette(palette: String) -> bool:
	return THEMES.has(palette)

## Makes a palette active and repaints every tagged node in the game.
static func use(palette: String, tree: SceneTree) -> void:
	active = palette if THEMES.has(palette) else DEFAULT
	tree.call_group(GROUP, &"paint")
