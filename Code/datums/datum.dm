/**
 * supertype of almost all object types.
 */
/datum
	/// use tags instead of refs?
	var/use_tag = FALSE

	//? abstract.dm
	/// abstract type - certain datums have a "root" that shouldn't be instantiated.
	var/abstract_type = /datum

	//? weakref.dm
	/// weak reference
	var/datum/weakref/weakref

	//? serialize.dm
	/// implements the serialization system?
	var/serializable = FALSE

	//? signals.dm
	// SIG-05 fix: both lists are now tmp so they don't serialize stale datum refs.
	// Signal registrations must be rebuilt via Read() hooks on each type that uses them.
	/**
	 * signals - list(signal = list(datum = procpath))
	 */
	var/tmp/list/signals_lookup
	/**
	 * signals we registered on others - list(other = list(signals))
	 */
	var/tmp/list/signals_hooked

/**
 * orders ourselves to clean up anything needed.
 */
/datum/proc/Destruct()
	cleanup_signals()
	tag = null

/**
 * datum del hook to ensure cleanup logic runs
 */
/datum/Del()
	Destruct()
	return ..()

/**
 * datum save hook to serialize
 */
/datum/Write(savefile/F)
	. = ..()
	if(serializable)
		if(validate_serializable())
			F["__data__"] << serialize()
		else
			stack_trace("attempted to Write but validate_serializable() failed on [type]")

/**
 * datum load hook to deserialize
 */
/datum/Read(savefile/F)
	. = ..()
	if(serializable)
		var/list/data
		F["__data__"] >> data
		if(data)
			deserialize(data)
