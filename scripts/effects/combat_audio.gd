class_name CombatAudio
extends Node
## Plays combat sound effects by contract identifier.
##
## Each identifier has several recorded variants; playback never repeats the
## same variant twice in a row and adds a small random pitch offset, so rapid
## hits do not sound mechanical. A small fixed pool of players avoids
## allocating nodes during combat.

## Every sound identifier required by the contract.
const SOUND_IDS: Array[StringName] = [
	&"sfx_weapon_light", &"sfx_weapon_heavy", &"sfx_impact_light", &"sfx_impact_heavy",
	&"sfx_impact_critical", &"sfx_weapon_block", &"sfx_parry", &"sfx_defeat",
	&"sfx_swing_sword", &"sfx_swing_heavy", &"sfx_swing_dual",
]

## Which swing sound each weapon uses for the `sound_whoosh` animation event.
const SWING_SOUND_BY_WEAPON: Dictionary = {
	&"vesper_blade": &"sfx_swing_sword",
	&"twin_fangs": &"sfx_swing_dual",
	&"iron_reaver": &"sfx_swing_heavy",
}

## Variant file pattern: res://assets/audio/<id>/<id>_NN.wav
const VARIANT_PATH: String = "res://assets/audio/%s/%s_%02d.wav"
## Number of variants shipped per identifier.
const VARIANT_COUNT: int = 2
## Random pitch range, as a fraction either side of normal pitch.
const PITCH_VARIATION: float = 0.06
## Simultaneous voices; the oldest is reused when all are busy.
const POOL_SIZE: int = 8
## Preferred audio bus; falls back to Master until the project defines it.
const PREFERRED_BUS: StringName = &"SFX"

## Linear volume multiplier for all combat sounds (0..1).
var volume: float = 1.0

var _streams: Dictionary = {}
var _last_variant: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


## Loads all variants and builds the player pool.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_random.randomize()
	_load_streams()
	var bus: StringName = PREFERRED_BUS if AudioServer.get_bus_index(PREFERRED_BUS) >= 0 else &"Master"
	for index: int in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Voice%d" % index
		player.bus = bus
		add_child(player)
		_players.append(player)


## Silences every voice before the node is freed so no playback outlives it.
func _exit_tree() -> void:
	stop_all()


## Plays one sound by identifier. Returns the player used, or null if the id is unknown.
func play(sound_id: StringName) -> AudioStreamPlayer:
	var variants: Array = _streams.get(sound_id, [])
	if variants.is_empty():
		push_error("CombatAudio: unknown or unloaded sound id '%s'" % sound_id)
		return null
	var variant_index: int = _pick_variant(sound_id, variants.size())
	var player: AudioStreamPlayer = _take_player()
	player.stream = variants[variant_index]
	player.pitch_scale = 1.0 + _random.randf_range(-PITCH_VARIATION, PITCH_VARIATION)
	player.volume_db = linear_to_db(clampf(volume, 0.0001, 1.0))
	player.play()
	return player


## Plays the swing sound that belongs to a weapon (for the `sound_whoosh` event).
func play_swing(weapon_id: StringName) -> AudioStreamPlayer:
	if not SWING_SOUND_BY_WEAPON.has(weapon_id):
		push_error("CombatAudio: no swing sound mapped for weapon '%s'" % weapon_id)
		return null
	return play(SWING_SOUND_BY_WEAPON[weapon_id])


## Stops every voice (scene change).
func stop_all() -> void:
	for player: AudioStreamPlayer in _players:
		player.stop()


## True when the identifier has at least one loaded variant.
func has_sound(sound_id: StringName) -> bool:
	return not (_streams.get(sound_id, []) as Array).is_empty()


## Number of loaded variants for an identifier.
func get_variant_count(sound_id: StringName) -> int:
	return (_streams.get(sound_id, []) as Array).size()


## Index of the variant used by the most recent play() of this identifier (-1 if never played).
func get_last_variant(sound_id: StringName) -> int:
	return _last_variant.get(sound_id, -1)


## Loads every variant of every identifier; a missing file is a loud error.
func _load_streams() -> void:
	for sound_id: StringName in SOUND_IDS:
		var variants: Array[AudioStream] = []
		for number: int in range(1, VARIANT_COUNT + 1):
			var path: String = VARIANT_PATH % [sound_id, sound_id, number]
			var stream: AudioStream = load(path) as AudioStream
			if stream == null:
				push_error("CombatAudio: missing sound file %s" % path)
				continue
			variants.append(stream)
		_streams[sound_id] = variants


## Picks a random variant that differs from the one played last time.
func _pick_variant(sound_id: StringName, count: int) -> int:
	var previous: int = _last_variant.get(sound_id, -1)
	var choice: int = _random.randi_range(0, count - 1)
	if count > 1 and choice == previous:
		choice = (choice + 1) % count
	_last_variant[sound_id] = choice
	return choice


## Returns a free player, or recycles the oldest voice when all are busy.
func _take_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in _players:
		if not player.playing:
			return player
	var recycled: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	return recycled
