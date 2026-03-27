Cooldown
	var
		timeEnd
		duration // in ticks
	
	New(seconds = 0, minutes = 0)
		..()
		lengthen(seconds, minutes)
	
	proc
	
		isFinished()
			// SUB-09 fix: a Cooldown(0) should not report as already finished
			if(!timeEnd) return FALSE
			return world.time >= timeEnd
		
		lengthen(seconds = 0, minutes = 0)
			if(!timeEnd || timeEnd < world.time) timeEnd = world.time
			var/ticks = toTicks(seconds, minutes)
			timeEnd += ticks
			duration += ticks
		
		setDuration(seconds = 0, minutes = 0)
			var/ticks = toTicks(seconds, minutes)
			timeEnd = world.time + ticks
			duration = ticks
		
		reduce(seconds = 0, minutes = 0)
			if(!timeEnd) timeEnd = world.time
			var/ticks = toTicks(seconds, minutes)
			timeEnd -= ticks
			duration -= ticks
		
		refire()
			timeEnd = world.time + duration
	
		operator+(b) // in ticks
			return timeEnd + b
		
		// SUB-06 fix: arithmetic operators now sync duration with timeEnd.
		// Previously only timeEnd was updated, so refire() used stale duration.
		operator+=(b) // in ticks
			timeEnd += b
			duration += b
		
		operator-(b) // in ticks
			return timeEnd - b
		
		operator-=(b) // in ticks
			timeEnd -= b
			duration -= b
		
		operator*(b) // in ticks
			return timeEnd * b
		
		operator*=(b) // in ticks
			timeEnd *= b
			duration *= b
		
		operator/(b) // in ticks
			return timeEnd / b
		
		operator/=(b) // in ticks
			if(b == 0) return
			timeEnd /= b
			duration /= b

proc
	Cooldown(seconds, minutes)
		return new /Cooldown(seconds, minutes)
	
	isCooldown(Cooldown/cooldown)
		return istype(cooldown, /Cooldown)
