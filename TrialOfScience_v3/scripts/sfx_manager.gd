class_name SFXManager
extends Node
## Original procedural audio cues + Master AudioEffectLimiter + Mute/Volume control.
## Zero external files required -> 100% commercially clean IP.

const SAMPLE_RATE: int = 22050

var _bus_idx: int = 0
var _muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func setup() -> void:
    _bus_idx = AudioServer.get_bus_index("Master")
    if AudioServer.get_bus_effect_count(_bus_idx) == 0:
        var limiter: AudioEffectLimiter = AudioEffectLimiter.new()
        limiter.ceiling_db = -1.0
        AudioServer.add_bus_effect(_bus_idx, limiter)

    _streams["shot"] = _make_chirp(0.09, 680.0, 260.0, 0.22)
    _streams["reaction"] = _make_burst_chord(0.24, 0.34)
    _streams["geiger"] = _make_geiger_click(0.045, 0.30)
    _streams["ko"] = _make_chirp(0.22, 340.0, 740.0, 0.26)
    _streams["switch"] = _make_chirp(0.06, 440.0, 620.0, 0.16)

    for i: int in range(6):
        var p: AudioStreamPlayer = AudioStreamPlayer.new()
        add_child(p)
        _players.append(p)
    set_volume_linear(0.65)


func play_sfx(cue_name: String, pitch_var: float = 1.0) -> void:
    if _muted or not _streams.has(cue_name) or _players.is_empty():
        return
    var p: AudioStreamPlayer = _players[_next_player]
    _next_player = (_next_player + 1) % _players.size()
    p.stream = _streams[cue_name] as AudioStreamWAV
    p.pitch_scale = pitch_var
    p.play()


func toggle_mute() -> bool:
    _muted = not _muted
    AudioServer.set_bus_mute(_bus_idx, _muted)
    return _muted


func is_muted() -> bool:
    return _muted


func set_volume_linear(val: float) -> void:
    var clamped: float = clampf(val, 0.0, 1.0)
    var db: float = -60.0 if clamped < 0.01 else linear_to_db(clamped)
    AudioServer.set_bus_volume_db(_bus_idx, db)


func _make_wav(samples: PackedByteArray) -> AudioStreamWAV:
    var wav: AudioStreamWAV = AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = SAMPLE_RATE
    wav.stereo = false
    wav.data = samples
    return wav


func _make_chirp(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
    var count: int = int(dur * float(SAMPLE_RATE))
    var bytes: PackedByteArray = PackedByteArray()
    bytes.resize(count * 2)
    var phase: float = 0.0
    for i: int in range(count):
        var t: float = float(i) / float(maxi(count, 1))
        var freq: float = lerpf(f0, f1, t)
        phase += TAU * freq / float(SAMPLE_RATE)
        var env: float = (1.0 - t) * (1.0 - t)
        var v: int = clampi(int(sin(phase) * env * amp * 32767.0), -32767, 32767)
        bytes.encode_s16(i * 2, v)
    return _make_wav(bytes)


func _make_burst_chord(dur: float, amp: float) -> AudioStreamWAV:
    var count: int = int(dur * float(SAMPLE_RATE))
    var bytes: PackedByteArray = PackedByteArray()
    bytes.resize(count * 2)
    var rng: RandomNumberGenerator = RandomNumberGenerator.new()
    rng.seed = 9012
    for i: int in range(count):
        var t: float = float(i) / float(maxi(count, 1))
        var sec: float = float(i) / float(SAMPLE_RATE)
        var env: float = exp(-t * 4.5)
        var tone: float = 0.45 * sin(TAU * 220.0 * sec) + 0.35 * sin(TAU * 330.0 * sec)
        var pop: float = rng.randf_range(-0.5, 0.5) * exp(-t * 14.0)
        var v: int = clampi(int((tone + pop) * env * amp * 32767.0), -32767, 32767)
        bytes.encode_s16(i * 2, v)
    return _make_wav(bytes)


func _make_geiger_click(dur: float, amp: float) -> AudioStreamWAV:
    var count: int = int(dur * float(SAMPLE_RATE))
    var bytes: PackedByteArray = PackedByteArray()
    bytes.resize(count * 2)
    var rng: RandomNumberGenerator = RandomNumberGenerator.new()
    rng.seed = 4392
    for i: int in range(count):
        var tick: float = 0.0
        if i < 55 or (i > 420 and i < 465):
            tick = rng.randf_range(-1.0, 1.0) * (1.0 - float(i % 60) / 60.0)
        var v: int = clampi(int(tick * amp * 32767.0), -32767, 32767)
        bytes.encode_s16(i * 2, v)
    return _make_wav(bytes)
