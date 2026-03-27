// Can be used to hook in behavior which can be triggered later
Callback
	var
		procName
		datum/source
		procPath
		// SUB-04 fix: validity flag replaces del src in constructor
		_valid = FALSE

	New(procName, datum/source, procPath)
		..()
		var/isValidType = istype(source, /datum) || istype(source, /client)
		if(istext(procName) && isValidType)
			src.procName = procName
			src.source = source
			_valid = TRUE
		else if(ispath(procPath))
			src.procPath = procPath
			_valid = TRUE
		// No del src — invalid Callback is GC’d; isCallback() rejects it via _valid

	proc
		invoke()
			// SUB-05 fix: null guard before istype to prevent calling proc on GC'd source
			if(!source && !ispath(procPath))
				return
			var/isValidType = source && (istype(source, /datum) || istype(source, /client))
			if(istext(procName) && isValidType)
				return call(source, procName)(arglist(args))
			else if(ispath(procPath))
				return call(procPath)(arglist(args))

proc
	// arguments can be specified as named params
	// ie Callback(procName="test", source=<targetObject>)
	Callback(procName, datum/source, procPath)
		return new /Callback(procName, source, procPath)

	isCallback(Callback/cb)
		// SUB-04: also require _valid so invalid Callbacks are rejected everywhere
		return istype(cb, /Callback) && cb._valid

