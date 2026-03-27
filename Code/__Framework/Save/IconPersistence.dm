// Enhanced Icon Persistence System for Chronicles
// Integrates with existing Change_Object_Icon() and Change_Icon() systems

// Global icon cache to reduce memory usage and improve save/load performance
var/global/list/cached_icons = list()

// Enhanced icon saving for atoms that preserves custom icons
// Icon persistence vars — these are saved with each atom/movable
atom/movable
	var
		// Track if this has a custom icon set via setCustomIcon()
		has_custom_icon = FALSE
		// Preserved originals for restoreOriginalIcon()
		original_icon
		original_icon_state
// Note: Write() and Read() overrides are in Savefile.System.dm
// (icon saving is merged there to avoid the world/New and proc-override conflicts)

// Generate a stable hash for icon data — does NOT use world.realtime
proc/getIconHash(icon/I)
	if(!isIcon(I))
		return null
	// Stable content-based hash: type string + byte length
	var/hash = "[I]_[length(I)]"
	return hash

// Save the icon cache to disk
proc/saveIconCache()
	var/cache_path = "Data/World/icon_cache.sav"
	var/savefile/cache_file = new(cache_path)
	try
		cache_file["icons"] << cached_icons
		cache_file["version"] << "1.0"
	catch(var/exception/e)
		world.log << "Error saving icon cache: [e]"

// Load the icon cache from disk
proc/loadIconCache()
	var/cache_path = "Data/World/icon_cache.sav"
	if(!fexists(cache_path))
		return

	try
		var/savefile/cache_file = new(cache_path)
		var/version
		cache_file["version"] >> version
		if(version == "1.0")
			cache_file["icons"] >> cached_icons
			if(!cached_icons)
				cached_icons = list()
	catch(var/exception/e)
		world.log << "Error loading icon cache: [e]"
		cached_icons = list()

// Integration with existing icon change systems
atom/movable/proc/setCustomIcon(icon/new_icon)
	if(!isIcon(new_icon))
		return FALSE

	// Store original if this is the first custom change
	if(!has_custom_icon)
		original_icon = icon
		original_icon_state = icon_state

	// Set the new icon and mark as custom
	icon = new_icon
	has_custom_icon = TRUE

	// Update overlays if this mob/object uses the overlay system
	updateOverlays()
	updateUnderlays()

	return TRUE

// Restore original icon
atom/movable/proc/restoreOriginalIcon()
	if(!has_custom_icon)
		return FALSE

	if(original_icon)
		icon = original_icon
	if(original_icon_state)
		icon_state = original_icon_state

	has_custom_icon = FALSE

	// Update overlays
	updateOverlays()
	updateUnderlays()

	return TRUE
