@tool
class_name PaletteColor
extends CanvasItem
## Paints this node with a named color from Palette, using the palette of the level
## that is playing. Attach it to a ColorRect, Polygon2D, Line2D or Label, then choose a role.

## The palette role this node shows. The Inspector lists the roles in Palette.
@export var role: String = "":
	set(value):
		role = value
		# Opening a scene in the editor keeps its saved color; choosing a role repaints.
		if not Engine.is_editor_hint() or is_inside_tree():
			paint()

## Labels only: a role for the text's outline, so light text stays readable on a bright
## sky. Leave it empty for no outline color; the outline's thickness is the Label's own
## outline_size setting.
@export var outline_role: String = "":
	set(value):
		outline_role = value
		if not Engine.is_editor_hint() or is_inside_tree():
			paint()

func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		add_to_group(Palette.GROUP)

func _ready() -> void:
	if not Engine.is_editor_hint():
		paint()

func _validate_property(property: Dictionary) -> void:
	if property.name == "role" or property.name == "outline_role":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(PackedStringArray(Palette.THEMES[Palette.DEFAULT].keys()))

## Applies the role's color to the property this kind of node draws with.
func paint() -> void:
	if not Palette.has_role(role):
		return
	var color := Palette.of(role, _editor_palette() if Engine.is_editor_hint() else "")
	if is_class("Line2D"):
		set(&"default_color", color)
	elif is_class("Label"):
		call(&"add_theme_color_override", &"font_color", color)
		if Palette.has_role(outline_role):
			var outline := Palette.of(outline_role, _editor_palette() if Engine.is_editor_hint() else "")
			call(&"add_theme_color_override", &"font_outline_color", outline)
	else:
		set(&"color", color)

# In the editor, use the palette of the level being edited.
func _editor_palette() -> String:
	var root := get_tree().edited_scene_root if is_inside_tree() else null
	var chosen: Variant = root.get("palette") if root != null else null
	return chosen if chosen is String and Palette.has_palette(chosen) else Palette.DEFAULT
