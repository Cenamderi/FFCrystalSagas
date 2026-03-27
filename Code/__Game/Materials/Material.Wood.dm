/**
 * Materials System - Wood Definitions
 *
 * Dedicated wood material types for carpentry, construction, and crafting.
 * Extends the base synthesis/Wood entry with additional named lumber variants.
 *
 * Tags: WOODWORK_TAGS — woodwork, crafting, carpentry
 */

/obj/item/material/wood
	materialCategory = MATERIAL_CATEGORY_WOOD
	maxStack         = MATERIAL_DEFAULT_STACK_SIZE
	icon             = 'Icons/Crafting/Synthesis.dmi'
	icon_state       = "wood"
	downstreamTags   = WOODWORK_TAGS
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/wood/New()
	..()
	initCraftTags()

// ===== COMMON LUMBER =====

/obj/item/material/wood/Oak
	name             = "Oak Timber"
	desc             = "Sturdy oak lumber, reliable for most construction projects."
	price            = 8
	craftingMaterialKey = "oak"
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/wood/Oak/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 1, "Physical Protection")
	addCraftTag(CRAFT_TAG_VITALITY, 1, "Vitality")

/obj/item/material/wood/Pine
	name             = "Pine Timber"
	desc             = "Light pine lumber, easy to shape and work with."
	price            = 6
	craftingMaterialKey = "pine"
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/wood/Pine/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 1, "Physical Protection")

// ===== QUALITY LUMBER =====

/obj/item/material/wood/Hardwood
	name             = "Hardwood"
	desc             = "Dense hardwood prized by carpenters for its durability."
	price            = 22
	craftingMaterialKey = "hardwood"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/wood/Hardwood/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 2, "Physical Protection")
	addCraftTag(CRAFT_TAG_VITALITY, 1, "Vitality")

/obj/item/material/wood/Ebony
	name             = "Ebony Wood"
	desc             = "Jet-black ebony, heavy and almost impervious to damage."
	price            = 55
	craftingMaterialKey = "ebony"
	qualityTier      = 3
	materialTier     = MATERIAL_TIER_MYTHRIL

/obj/item/material/wood/Ebony/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 2, "Physical Protection")
	addCraftTag(CRAFT_TAG_DARK, 2, "Dark Affinity")
	addCraftTag(CRAFT_TAG_CRITICAL, 1, "Critical")

// ===== RARE LUMBER =====

/obj/item/material/wood/Ironwood
	name             = "Ironwood"
	desc             = "Legendary ironwood with the strength of refined steel."
	price            = 150
	craftingMaterialKey = "ironwood"
	qualityTier      = 4
	materialTier     = MATERIAL_TIER_ADAMANTINE

/obj/item/material/wood/Ironwood/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 4, "Physical Protection")
	addCraftTag(CRAFT_TAG_VITALITY, 2, "Vitality")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 1, "Rare Quality")

#undef WOODWORK_TAGS
