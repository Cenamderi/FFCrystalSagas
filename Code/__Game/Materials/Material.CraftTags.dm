/**
 * Materials System - Craft Tag System
 *
 * Provides initCraftTags() and addCraftTag() on obj/item/material.
 * Craft tags define what bonuses a material contributes when used in crafting.
 * The tag aggregator (Crafting.TagAggregator.dm) reads craftTags at craft-time.
 *
 * Format stored in craftTags: "tagId:value"  (e.g. "physical_protection:2")
 *
 * All material subtypes call initCraftTags() at the top of New(), then
 * call addCraftTag() for each bonus the material should grant.
 */

// =============================================================================
// CRAFT TAG DATUM
// =============================================================================
/**
 * A single crafting tag entry on a material.
 * Stores the tag identifier, point value, and display name used by the
 * crafting execution and equipment factory systems.
 */
/datum/craft_tag
	/// Tag identifier constant (e.g. CRAFT_TAG_PHYS_PROTECT)
	var/tagId = ""
	/// Points this tag contributes when used in crafting
	var/value = 1
	/// Human-readable name for the crafting UI
	var/displayName = ""

/datum/craft_tag/New(id, val = 1, name = "")
	tagId       = id
	value       = val
	displayName = length(name) ? name : id

/datum/craft_tag/proc/getDescription()
	return "[displayName] x[value]"

// =============================================================================
// MATERIAL CRAFT TAG PROCS
// =============================================================================

obj/item/material
	/// List of /datum/craft_tag entries describing this material's crafting bonuses
	var/list/craftTags = null

/**
 * Initialise the craft tags list. Call at the start of each material subtype's New().
 */
obj/item/material/proc/initCraftTags()
	craftTags = list()

/**
 * Add a crafting tag contribution to this material.
 *
 * @param tagId  - Tag constant (e.g. CRAFT_TAG_PHYS_PROTECT)
 * @param value  - Points contributed (default 1)
 * @param label  - Human-readable name shown in the crafting UI
 */
obj/item/material/proc/addCraftTag(tagId, value = 1, label = "")
	if(!craftTags)
		craftTags = list()
	craftTags += new /datum/craft_tag(tagId, value, label)

/**
 * Return the total points for a given tagId on this material (0 if absent).
 */
obj/item/material/proc/getCraftTagValue(tagId)
	if(!islist(craftTags))
		return 0
	for(var/datum/craft_tag/tag in craftTags)
		if(tag.tagId == tagId)
			return tag.value
	return 0

/**
 * Return a display-ready list of "Label xN" strings for the crafting UI.
 */
obj/item/material/proc/getCraftTagSummary()
	var/list/parts = list()
	if(!islist(craftTags))
		return parts
	for(var/datum/craft_tag/tag in craftTags)
		parts += tag.getDescription()
	return parts
