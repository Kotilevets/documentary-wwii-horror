extends RefCounted
## Report and reply, in pairs for the two posts. Clip durations are
## rounded up to milliseconds so a reply can wait for the full take.
const KEYS := ["relief_report1", "relief_reply1", "relief_report2", "relief_reply2"]
const LENGTHS := [0.562, 0.750, 0.936, 1.010]
# RMS of the 130–1150 Hz band in each decoded Ogg, sampled at 20 Hz.
# Each value belongs to the centre of its 50 ms interval.
const VOICE := {
	"relief_report1": [3,9,9,8,1,0,8,5,1,1,0,0],
	"relief_reply1": [5,6,1,1,4,4,9,9,8,6,5,4,2,1,0],
	"relief_report2": [4,9,9,1,0,0,0,1,9,9,8,6,6,4,2,4,2,0,0],
	"relief_reply2": [4,9,2,8,4,1,2,6,1,0,2,9,9,8,6,3,0,0,1,0,0],
}


static func mouth(key: String, age: float) -> float:
	if age <= 0.0 or not VOICE.has(key):
		return 0.0
	var samples: Array = VOICE[key]
	var t := age * 20.0 - 0.5
	if t < 0.0:
		return float(samples[0]) * (t + 0.5) * 2.0 / 9.0
	if t >= samples.size()-1:
		return 0.0
	var i := int(t)
	return lerpf(samples[i], samples[i+1], t-i) / 9.0
