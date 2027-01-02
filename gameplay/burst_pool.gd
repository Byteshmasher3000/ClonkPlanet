extends RefCounted

# One pool per effect type. Only cosmetic bursts may replace the oldest slot.
const LIMIT := 12
var slots: Array[CPUParticles2D] = []
var cursor := 0

func acquire(parent: Node) -> CPUParticles2D:
	for emitter in slots:
		if not emitter.visible:
			emitter.show()
			return emitter
	if slots.size() == LIMIT:
		var oldest := slots[cursor]
		cursor = (cursor+1)%LIMIT
		return oldest
	var emitter := CPUParticles2D.new()
	emitter.emitting = false
	emitter.one_shot = true
	emitter.finished.connect(emitter.hide)
	parent.add_child(emitter)
	slots.append(emitter)
	return emitter
