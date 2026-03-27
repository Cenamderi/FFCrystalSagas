/**
 * Materials System - Elemental Ore / Crystal Definitions
 *
 * Elemental crystals and shards gathered from elemental nodes.
 * Used in elemental weapon/armour crafting and enchanting.
 * Subtypes of obj/item/material/ore, tagged with both ORE_TAGS and an
 * element tag so the crafting system can route them to elemental recipes.
 *
 * Tags: ADVANCED_ORE_TAGS — ore, smithing, advanced
 */

/obj/item/material/ore/elemental
	materialCategory = MATERIAL_CATEGORY_ORE
	maxStack         = MATERIAL_ORE_STACK_SIZE
	icon             = 'Icons/Crafting/Synthesis.dmi'
	icon_state       = "stone"
	downstreamTags   = ADVANCED_ORE_TAGS
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/ore/elemental/New()
	..()
	initCraftTags()

// ===== ELEMENTAL CRYSTALS =====

/obj/item/material/ore/elemental/FireCrystal
	name             = "Fire Crystal"
	icon_state       = "stone"
	desc             = "A shard of crystallised flame drawn from volcanic veins."
	price            = 60
	craftingMaterialKey = "fire_crystal"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/ore/elemental/FireCrystal/New()
	..()
	addCraftTag(CRAFT_TAG_FIRE, 3, "Fire Affinity")
	addCraftTag(CRAFT_TAG_ATTACK, 2, "Attack")

/obj/item/material/ore/elemental/IceShard
	name             = "Ice Shard"
	icon_state       = "stone"
	desc             = "A fragment of eternal ice from deep glacier deposits."
	price            = 60
	craftingMaterialKey = "ice_shard"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/ore/elemental/IceShard/New()
	..()
	addCraftTag(CRAFT_TAG_ICE, 3, "Ice Affinity")
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 1, "Magic Protection")

/obj/item/material/ore/elemental/ThunderStone
	name             = "Thunder Stone"
	icon_state       = "stone"
	desc             = "A crackling stone charged with latent lightning energy."
	price            = 60
	craftingMaterialKey = "thunder_stone"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/ore/elemental/ThunderStone/New()
	..()
	addCraftTag(CRAFT_TAG_THUNDER, 3, "Thunder Affinity")
	addCraftTag(CRAFT_TAG_SPEED, 1, "Speed")

/obj/item/material/ore/elemental/WaterOrb
	name             = "Water Orb"
	icon_state       = "stone"
	desc             = "A smooth orb of condensed elemental water."
	price            = 60
	craftingMaterialKey = "water_orb"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/ore/elemental/WaterOrb/New()
	..()
	addCraftTag(CRAFT_TAG_WATER, 3, "Water Affinity")
	addCraftTag(CRAFT_TAG_HP_REGEN, 1, "HP Regen")

/obj/item/material/ore/elemental/EarthRock
	name             = "Earth Rock"
	icon_state       = "stone"
	desc             = "Compressed earth stone, heavy with natural energy."
	price            = 55
	craftingMaterialKey = "earth_rock"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/ore/elemental/EarthRock/New()
	..()
	addCraftTag(CRAFT_TAG_EARTH, 3, "Earth Affinity")
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 1, "Physical Protection")

/obj/item/material/ore/elemental/WindEssence
	name             = "Wind Essence"
	icon_state       = "stone"
	desc             = "A crystallised gust of pure wind drawn from sky-heights."
	price            = 55
	craftingMaterialKey = "wind_essence"
	qualityTier      = 2
	materialTier     = MATERIAL_TIER_STEEL

/obj/item/material/ore/elemental/WindEssence/New()
	..()
	addCraftTag(CRAFT_TAG_WIND, 3, "Wind Affinity")
	addCraftTag(CRAFT_TAG_EVASION, 1, "Evasion")

// ===== HIGH-TIER ELEMENTAL ORES =====

/obj/item/material/ore/elemental/HolyOre
	name             = "Holy Ore"
	icon_state       = "stone"
	desc             = "Blessed ore suffused with divine holy energy. Extremely rare."
	price            = 180
	craftingMaterialKey = "holy_ore"
	qualityTier      = 4
	materialTier     = MATERIAL_TIER_ADAMANTINE

/obj/item/material/ore/elemental/HolyOre/New()
	..()
	addCraftTag(CRAFT_TAG_HOLY, 4, "Holy Affinity")
	addCraftTag(CRAFT_TAG_WILLSAVE, 2, "Willsave")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 1, "Rare Quality")

/obj/item/material/ore/elemental/DarkOre
	name             = "Dark Ore"
	icon_state       = "stone"
	desc             = "Ore corrupted by shadowy energy. Dangerous to handle unprotected."
	price            = 180
	craftingMaterialKey = "dark_ore"
	qualityTier      = 4
	materialTier     = MATERIAL_TIER_ADAMANTINE

/obj/item/material/ore/elemental/DarkOre/New()
	..()
	addCraftTag(CRAFT_TAG_DARK, 4, "Dark Affinity")
	addCraftTag(CRAFT_TAG_CRITICAL, 2, "Critical")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 1, "Rare Quality")

#undef ADVANCED_ORE_TAGS
