/**
 * Materials System - Cloth Definitions
 *
 * Cloth and fabric materials used by tailors for light armour and accessories.
 *
 * Tags: TAILORING_TAGS — tailoring, crafting, clothwork
 */

/obj/item/material/cloth
	materialCategory = MATERIAL_CATEGORY_CLOTH
	maxStack         = MATERIAL_DEFAULT_STACK_SIZE
	icon             = 'Icons/Crafting/Synthesis.dmi'
	icon_state       = "wool"
	downstreamTags   = TAILORING_TAGS
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/cloth/New()
	..()
	initCraftTags()

// ===== COMMON CLOTH =====

/obj/item/material/cloth/Cotton
	name             = "Cotton Cloth"
	desc             = "Soft woven cotton, the most common fabric in the realm."
	price            = 8
	craftingMaterialKey = "cotton"
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/cloth/Cotton/New()
	..()
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 1, "Magic Protection")

/obj/item/material/cloth/Linen
	name             = "Linen Cloth"
	desc             = "Lightweight linen fabric, breathable and durable."
	price            = 12
	craftingMaterialKey = "linen"
	qualityTier      = 1
	materialTier     = MATERIAL_TIER_BRONZE

/obj/item/material/cloth/Linen/New()
	..()
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 1, "Magic Protection")
	addCraftTag(CRAFT_TAG_EVASION, 1, "Evasion")

// ===== QUALITY CLOTH =====

/obj/item/material/cloth/Silk
	name             = "Silk Cloth"
	desc             = "Lustrous silk, prized for its smoothness and magical conductivity."
	price            = 40
	craftingMaterialKey = "silk"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/cloth/Silk/New()
	..()
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 2, "Magic Protection")
	addCraftTag(CRAFT_TAG_MANA_REGEN, 1, "Mana Regen")
	addCraftTag(CRAFT_TAG_EVASION, 1, "Evasion")

/obj/item/material/cloth/Velvet
	name             = "Velvet Cloth"
	desc             = "Rich velvet with faint magical resonance."
	price            = 65
	craftingMaterialKey = "velvet"
	qualityTier      = 3
	materialTier     = MATERIAL_TIER_MYTHRIL

/obj/item/material/cloth/Velvet/New()
	..()
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 3, "Magic Protection")
	addCraftTag(CRAFT_TAG_WILLSAVE, 2, "Willsave")
	addCraftTag(CRAFT_TAG_MANA_REGEN, 1, "Mana Regen")

// ===== RARE CLOTH =====

/obj/item/material/cloth/Spellthread
	name             = "Spellthread"
	desc             = "Thread woven from condensed magical energy. Extremely rare."
	price            = 200
	craftingMaterialKey = "spellthread"
	qualityTier      = 4
	materialTier     = MATERIAL_TIER_ORICHALCUM

/obj/item/material/cloth/Spellthread/New()
	..()
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 4, "Magic Protection")
	addCraftTag(CRAFT_TAG_MAGIC_ATTACK, 3, "Magic Attack")
	addCraftTag(CRAFT_TAG_MANA_REGEN, 2, "Mana Regen")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 2, "Rare Quality")

#undef TAILORING_TAGS
