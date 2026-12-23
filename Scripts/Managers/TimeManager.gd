extends Node
# Turns real time into day ticks: 3 seconds per day at 1x.

signal day_elapsed
signal speed_changed(speed)

const SECONDS_PER_DAY = 3.0
const STEP = 0.1

var speed = 0
var _elapsed = 0.0
var _timer = null

func _ready():
	_timer = Timer.new()
	_timer.wait_time = STEP
	_timer.connect("timeout", self, "advance", [STEP])
	add_child(_timer)

func set_speed(value):
	speed = value
	if speed == 0:
		_timer.stop()
	elif _timer.is_stopped():
		_timer.start()
	emit_signal("speed_changed", speed)

func advance(seconds):
	_elapsed += seconds * speed
	while speed > 0 and _elapsed >= SECONDS_PER_DAY - 0.0001:
		_elapsed -= SECONDS_PER_DAY
		emit_signal("day_elapsed")
