/**
 * root definition of /world
 */
/world
	fps = 40		// 40 frames per second
	icon_size = 32	// 32x32 icon size by default
	view = "25x23"	// Nearly square viewport (800x736 pixels)
	hub="LazyBunnyStudios.TheCrystalSagas"
	hub_password = "12453j!A@olmi!"

	//? Vector Movement Configuration (BYOND 516+)
	/// Enable pixel movement mode for smooth sub-tile movement
	movement_mode = PIXEL_MOVEMENT_MODE

/world/New()
	//? Init core singletons first (fixes SAVE-03: world/New conflict)
	initServiceRegistry()	// must be before initializeGameSystems()
	initColorSystem()		// must be before any CSS/UI calls
	loadIconCache()			// load cached custom icons

	//? Init TGS
	TgsNew()

	//? Init game systems (character creation, registries, etc.)
	initializeGameSystems()

	Addcustoms()
	Addbuildables()

	//? Load world data using new save system
	//  This loads bans, archives (perks, weapons, materials, recipes, summons, bestiary),
	//  and world objects. Falls back to legacy save locations and initializes from code if needed.
	loadBans()
	loadAllArchives()
	loadWorldObjects()

	spawn Time()
	spawn DayLooper()
	// init global perk shop
	global.perk_shop.perks += perklist
	// init global recipe shop
	global.recipe_shop.recipes += recipelist
	// init global stablemaster obj
	for(var/mob/npc/Monsters/q in bestiary)
		var/mob/npc/Monsters/newmonster = copyatom(q)
		global.stablemaster_obj.contents += newmonster
	for(var/mob/npc/Monsters/f in global.stablemaster_obj.contents)
		InitializeEnemy(f)
		f.archived = 0
	// init global npc archive
	// todo: save/load
	global.npc_archive.npcs += summonlist
	for(var/mob/npc/Monsters/q in bestiary)
		var/mob/npc/Monsters/newmonster = copyatom(q)
		global.npc_archive.npcs += newmonster
	for(var/mob/npc/Monsters/f in global.npc_archive.npcs)
		InitializeEnemy(f)
	for(var/mob/npc/b in global.npc_archive.npcs)
		b.archived = 1
	for(var/mob/npc/Monsters/c in global.npc_archive.npcs)
		InitializeEnemy(c)
	for(var/mob/npc/b in global.npc_archive.npcs)
		b.archived = 1
	// initialize stable holder
	for(var/mob/npc/Monsters/q in bestiary)
		var/mob/npc/Monsters/newmonster = copyatom(q)
		global.stable_holder.monsters += newmonster
	for(var/mob/npc/Monsters/f in global.stable_holder.monsters)
		InitializeEnemy(f)
	for(var/mob/npc/b in global.stable_holder.monsters)
		b.archived = 1

	//? Init ticker
	ticker.Construct(5 SECONDS)

/world/Reboot(reason)
	// AS PER BYOND REFSPEC
	switch(reason)
		if(0, null) // called by game code
			// proceed normally
			pass()
		if(1) // clientside debugging tools or server DD reboot
			if(usr) // probably a client debug tool reboot if usr is set
				usr.send_chat("Rebooting via debug tooling is not allowed. Use admin verb reboot instead.")
				return
			// proceed normally otherwise if not
			pass()
		if(2) // world.Topic()
			// this server doesn't use sub-servers/sharding, do not allow; something is wrong.
			CRASH("world.Topic() reboot is not allowed")
		if(3) // SIGUSR1
			// proceed normally
			pass()
	//? Save resource nodes before shutdown
	saveResourcesOnShutdown()
	//? shutdown ticker
	ticker?.Shutdown()
	//? Inform TGS of reboot
	TgsReboot()
	..()

/world/Topic(T, Addr, Master, Keys)
	//? TGS topic hook
	TGS_TOPIC
	//? Return default
	return ..()

/**
 * data directory
 */
/world/proc/data_directory()
	return "data"
