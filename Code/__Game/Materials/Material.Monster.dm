/**
 * Materials System - Monster Drop Base Type
 *
 * Provides a dedicated obj/item/material/monster base for monster-drop
 * materials.  The specific monster drops (BombCore, DragonScale, etc.) are
 * defined in Material.Synthesis.dm as synthesis subtypes; this file supplies
 * the alternative typed hierarchy for drops that need their own category.
 *
 * Tags: MONSTER_DROP_TAGS — monster_drop, synthesis, alchemy
 */

/obj/item/material/monster
	materialCategory = MATERIAL_CATEGORY_MONSTER
	maxStack         = MATERIAL_DEFAULT_STACK_SIZE
	icon             = 'Icons/Crafting/Synthesis.dmi'
	icon_state       = "bombcore"
	downstreamTags   = MONSTER_DROP_TAGS
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/monster/New()
	..()
	initCraftTags()

// ===== COMMON DROPS =====

/obj/item/material/monster/Fang
	name             = "Monster Fang"
	desc             = "A sharp fang from a wild beast. Useful in alchemy and crafting."
	price            = 20
	craftingMaterialKey = "monster_fang"
	qualityTier      = 1

/obj/item/material/monster/Fang/New()
	..()
	addCraftTag(CRAFT_TAG_ATTACK, 1, "Attack")
	addCraftTag(CRAFT_TAG_CRITICAL, 1, "Critical")

/obj/item/material/monster/Claw
	name             = "Monster Claw"
	desc             = "A hooked claw capable of tearing through armour."
	price            = 25
	craftingMaterialKey = "monster_claw"
	qualityTier      = 1

/obj/item/material/monster/Claw/New()
	..()
	addCraftTag(CRAFT_TAG_ATTACK, 1, "Attack")
	addCraftTag(CRAFT_TAG_EVASION, 1, "Evasion")

/obj/item/material/monster/Bone
	name             = "Monster Bone"
	desc             = "Dense bone from a large creature, used in armour and weapon crafting."
	price            = 15
	craftingMaterialKey = "monster_bone"
	qualityTier      = 1

/obj/item/material/monster/Bone/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 1, "Physical Protection")
	addCraftTag(CRAFT_TAG_VITALITY, 1, "Vitality")

// ===== RARE DROPS =====

/obj/item/material/monster/EsperCrystal
	name             = "Esper Crystal"
	desc             = "A crystal formed from residual Esper energy. Radiates power."
	price            = 300
	craftingMaterialKey = "esper_crystal"
	qualityTier      = 5
	materialTier     = MATERIAL_TIER_ORICHALCUM

/obj/item/material/monster/EsperCrystal/New()
	..()
	addCraftTag(CRAFT_TAG_MAGIC_ATTACK, 4, "Magic Attack")
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 3, "Magic Protection")
	addCraftTag(CRAFT_TAG_WILLSAVE, 2, "Willsave")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 3, "Rare Quality")

// Note: MONSTER_DROP_TAGS is left defined — Material.Synthesis.dm uses it and
// performs the #undef at the end of its own file.
