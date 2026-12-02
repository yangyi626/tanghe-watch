class_name TangheDragonStage
extends RefCounted
## Dragon-lantern walk that closes Act 4.
## Each section is one person; the player controls the hero section.
## When all sections reach their target the character is revealed overhead.

const CHARS := ["天", "下", "太", "平"]
const BEATS_PER_CHAR := 4   # sections that form one character
const SECTION_RADIUS := 0.35
const SECTION_SPACING := 1.6  # metres between carriers while walking
const ARRIVE_DIST := 0.55   # metres until a section counts as arrived
const DRUM_INTERVAL := 2.4  # seconds between beat cues

## Target layouts for each character, relative to formation centre.
## Each entry is an Array of Vector2(x, z) for BEATS_PER_CHAR sections.
const FORMATIONS: Array = [
	# 天 – horizontal top bar + vertical drop
	[Vector2(-1.5, -1.0), Vector2(-0.5, -1.0), Vector2(0.5, -1.0), Vector2(0.0,  0.5)],
	# 下 – horizontal bar + single drop
	[Vector2(-1.2, -0.5), Vector2(0.0, -0.5),  Vector2(1.2, -0.5), Vector2(0.0,  0.9)],
	# 太 – top dot + cross
	[Vector2( 0.0, -1.2), Vector2(-1.0,  0.0), Vector2(0.0,  0.0), Vector2(1.0,  0.5)],
	# 平 – two horizontals stacked
	[Vector2(-1.2, -0.6), Vector2(1.2, -0.6),  Vector2(-1.0, 0.5), Vector2(1.0,  0.5)],
]

var node_count := 4           # 1-4, determined by prior-act flags
var char_index := 0           # 0-3, current character
var beat := 0                 # drum beat number inside the character
var status := "walking"       # walking | arrived | complete
var drum_clock := 0.0
var drum_signal := false      # single-frame flag: beat just fired
var player_section := 0       # which section the player controls (always 0)
var sections: Array[Vector2]  # current world positions of each active section
var targets: Array[Vector2]   # current target positions

## hero_start: where the player enters the open gate (world xz)
func configure(node_count_in: int, hero_start: Vector2) -> void:
	node_count = clampi(node_count_in, 1, 4)
	char_index = 0
	beat = 0
	status = "walking"
	drum_clock = 0.0
	_init_sections(hero_start)
	_set_targets()

func _init_sections(hero: Vector2) -> void:
	sections = []
	# Stagger sections behind the hero along +Z
	for i in range(node_count):
		sections.append(hero + Vector2(0, i * SECTION_SPACING))

func _set_targets() -> void:
	if char_index >= CHARS.size():
		status = "complete"
		return
	var formation: Array = FORMATIONS[char_index]
	targets = []
	# Centre the formation at x=0, z=-6 (city-gate side)
	var centre := Vector2(0.0, -6.0)
	for i in range(node_count):
		var t: Vector2 = formation[i % formation.size()]
		targets.append(centre + t * 1.6)

func advance(delta: float, move_input: Vector2, player_pos: Vector2) -> void:
	if status == "complete": return
	drum_signal = false
	drum_clock += delta
	if drum_clock >= DRUM_INTERVAL:
		drum_clock -= DRUM_INTERVAL
		drum_signal = true

	# Move player section toward player world position (driven by main.gd)
	if sections.size() > 0:
		sections[0] = player_pos

	# NPC sections follow the one ahead with a lag
	for i in range(1, sections.size()):
		var ahead: Vector2 = sections[i - 1]
		var current: Vector2 = sections[i]
		var diff := ahead - current
		var gap := diff.length()
		# Close up on the section ahead but keep one carrier's spacing, so a standing player does not stack the dragon.
		if gap > SECTION_SPACING:
			sections[i] = current + diff / gap * minf(gap - SECTION_SPACING, delta * 2.8)

	# Check if player section is close enough to its target
	if sections.size() > 0 and targets.size() > 0:
		if (sections[0] - targets[0]).length() < ARRIVE_DIST:
			_on_player_arrived()

func _on_player_arrived() -> void:
	if status != "walking": return
	# Snap all sections to targets
	for i in range(sections.size()):
		if i < targets.size():
			sections[i] = targets[i]
	status = "arrived"

func confirm() -> void:
	## Called after the overhead camera reveals the character.
	char_index += 1
	if char_index >= CHARS.size() or char_index >= node_count:
		status = "complete"
	else:
		status = "walking"
		_set_targets()

func current_char() -> String:
	if char_index < CHARS.size(): return CHARS[char_index]
	return ""

func all_chars_shown() -> int:
	return mini(char_index, CHARS.size())

func player_target() -> Vector2:
	if targets.size() > 0: return targets[0]
	return Vector2.ZERO
