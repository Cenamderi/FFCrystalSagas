/**
 * Materials System - Leather Definitions
 *
 * Tanned hides and leather used by leatherworkers for medium armour.
 * Extends the basic Leather entry in Material.Synthesis.dm with named grades.
 *
 * Tags: LEATHERWORK_TAGS — leatherwork, crafting, armor
 */

/obj/item/material/leather
	materialCategory = MATERIAL_CATEGORY_LEATHER
	maxStack         = MATERIAL_DEFAULT_STACK_SIZE
	icon             = 'Icons/Crafting/Synthesis.dmi'
	icon_state       = "leather"
	downstreamTags   = LEATHERWORK_TAGS
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/leather/New()
	..()
	initCraftTags()

// ===== COMMON HIDES =====

/obj/item/material/leather/Rawhide
	name             = "Rawhide"
	desc             = "Untreated animal hide. Rough and pliable."
	price            = 10
	craftingMaterialKey = "rawhide"
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/leather/Rawhide/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 1, "Physical Protection")

/obj/item/material/leather/HardLeather
	name             = "Hard Leather"
	desc             = "Tanned and hardened leather suitable for armour plating."
	price            = 25
	craftingMaterialKey = "hard_leather"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/leather/HardLeather/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 2, "Physical Protection")
	addCraftTag(CRAFT_TAG_EVASION, 1, "Evasion")

// ===== MONSTER HIDES =====

/obj/item/material/leather/MonsterHide
	name             = "Monster Hide"
	desc             = "Thick hide stripped from a fearsome monster. Naturally resilient."
	price            = 60
	craftingMaterialKey = "monster_hide"
	qualityTier      = 3
	materialTier     = MATERIAL_TIER_MYTHRIL

/obj/item/material/leather/MonsterHide/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 3, "Physical Protection")
	addCraftTag(CRAFT_TAG_VITALITY, 2, "Vitality")
	addCraftTag(CRAFT_TAG_STATUS_RESIST, 1, "Status Resist")

// ===== RARE HIDES =====

/obj/item/material/leather/DragonHide
	name             = "Dragon Hide"
	desc             = "The prized hide of a dragon, offering unparalleled protection."
	price            = 250
	craftingMaterialKey = "dragon_hide"
	qualityTier      = 4
	materialTier     = MATERIAL_TIER_ADAMANTINE

/obj/item/material/leather/DragonHide/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 4, "Physical Protection")
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 2, "Magic Protection")
	addCraftTag(CRAFT_TAG_VITALITY, 2, "Vitality")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 2, "Rare Quality")

#undef LEATHERWORK_TAGS
