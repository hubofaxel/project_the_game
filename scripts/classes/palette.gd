@tool
class_name Palette
extends RefCounted
## The game's named colors, grouped into palettes: the "Heroic Pixel" design system.
## Each level picks one with its Palette setting: Levels 1–5 use "daybreak", a blue
## morning sky, and later levels use "ember", a magma cave. "classic" keeps the original
## colors for anything that still asks for it.
##
## Each level also shows a scenery background from scenes/backgrounds: the sky
## ("backdrop" at the top fading to "sky_low", with "sun" and "cloud") or the cave
## ("backdrop" wall, "cave_rock", glowing "magma_glow" cracks). Scenery never hurts.
##
## Spikes are always dark triangles (role "spike") with a hot tip ("spike_tip"); magma
## and other dangers that are not spikes use "hazard". Only the hero has an "outline".
## Coins and exits carry a rim in their own shade instead ("coin_rim", "exit_open_rim",
## "exit_locked_rim"): dark rims and the dark locked door show on the pale sky, bright
## fills and the pale locked rim show in the cave.
##
## Give a ColorRect, Polygon2D, Line2D or Label the PaletteColor script and pick its
## role in the Inspector. When a level starts, every tagged node repaints with that
## level's palette, including shared pieces such as spikes and the player.
## Scenes also store each tagged node's color so the editor can show it: a level
## stores its own palette, and shared pieces store the default palette.
## tests/palette.gd fails when a stored color differs from its role.

const DEFAULT := "ember"
const GROUP := &"palette_color"

# The climb's bronze replay badge stays the same across levels.
const BADGE := Color(0.83, 0.52, 0.27, 1)
const BADGE_SHADOW := Color(0.16, 0.09, 0.06, 1)

const THEMES := {
	"ember": {
		"badge": BADGE,
		"badge_shadow": BADGE_SHADOW,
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
		"coin_rim": Color("#653305"),
		"exit_locked": Color("#4a3c47"),
		"exit_locked_rim": Color("#a893a2"),
		"exit_open": Color("#3ff0a8"),
		"exit_open_rim": Color("#0b4a35"),
		"player": Color("#45b8ff"),
		"eyes": Color("#ffffff"),
		"pupils": Color("#1f1420"),
		"outline": Color("#140c14"),
		"sky_low": Color("#2c1a2a"),
		"sun": Color("#ffb35c"),
		"sun_halo": Color("#ffe0a0"),
		"cloud": Color("#3b2433"),
		"cloud_shade": Color("#2c1a2a"),
		"cave_rock": Color("#2c1a2a"),
		"cave_rock_near": Color("#3b2433"),
		"magma_glow": Color("#ffb35c"),
		"magma_glow_core": Color("#ffe0a0"),
		"text": Color("#fff4e0"),
	},
	"daybreak": {
		"badge": BADGE,
		"badge_shadow": BADGE_SHADOW,
		"backdrop": Color("#4a90e2"),
		"solid": Color("#22463f"),
		"ledge": Color("#6fbf4e"),
		"side_wall": Color("#173029"),
		"crumbly": Color("#d9a46c"),
		"crack": Color("#6e3d26"),
		"hazard": Color("#ff3b2f"),
		"spike": Color("#4a0f1c"),
		"spike_tip": Color("#ff6a4d"),
		"coin": Color("#ffd23f"),
		"coin_rim": Color("#653305"),
		"exit_locked": Color("#4a3c47"),
		"exit_locked_rim": Color("#a893a2"),
		"exit_open": Color("#3ff0a8"),
		"exit_open_rim": Color("#0b4a35"),
		"player": Color("#45b8ff"),
		"eyes": Color("#ffffff"),
		"pupils": Color("#1f1420"),
		"outline": Color("#140c14"),
		"sky_low": Color("#bfe6ff"),
		"sun": Color("#fff1a8"),
		"sun_halo": Color("#fff8d6"),
		"cloud": Color("#ffffff"),
		"cloud_shade": Color("#d6ecff"),
		"cave_rock": Color("#2c1a2a"),
		"cave_rock_near": Color("#3b2433"),
		"magma_glow": Color("#ffb35c"),
		"magma_glow_core": Color("#ffe0a0"),
		"text": Color("#fff4e0"),
	},
	"classic": {
		"badge": BADGE,
		"badge_shadow": BADGE_SHADOW,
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
		"exit_locked_rim": Color.LIGHT_GRAY,
		"exit_open": Color.LIME_GREEN,
		"exit_open_rim": Color.DARK_GREEN,
		"player": Color(0.2, 0.6, 1),
		"eyes": Color.WHITE,
		"pupils": Color.BLACK,
		"outline": Color.BLACK,
		"sky_low": Color(0.4, 0.4, 0.4),
		"sun": Color(0.9, 0.9, 0.7),
		"sun_halo": Color(0.95, 0.95, 0.85),
		"cloud": Color(0.8, 0.8, 0.8),
		"cloud_shade": Color(0.65, 0.65, 0.65),
		"cave_rock": Color(0.22, 0.22, 0.22),
		"cave_rock_near": Color(0.27, 0.27, 0.27),
		"magma_glow": Color(1, 0.7, 0.36),
		"magma_glow_core": Color(1, 0.88, 0.63),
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
