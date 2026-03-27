/**
 * Materials System - Admin Material Definitions
 *
 * Special materials only obtainable through admin commands.
 * Used for testing, events, or granting exceptional items.
 * Admin materials are Savable so they persist between sessions.
 */

/obj/item/material/admin
	materialCategory    = MATERIAL_CATEGORY_SYNTHESIS
	maxStack            = MATERIAL_DEFAULT_STACK_SIZE
	icon                = 'Icons/Crafting/Synthesis.dmi'
	icon_state          = "diamond"
	downstreamTags      = list("admin", "rare", "synthesis", "enchanting")
	qualityTier         = 5
	materialTier        = MATERIAL_TIER_ORICHALCUM
	Savable             = 1

/obj/item/material/admin/New()
	..()
	initCraftTags()

// ===== ADMIN MATERIALS =====

/obj/item/material/admin/GodsteelIngot
	name                = "Godsteel Ingot"
	desc                = "A bar of mythical godsteel, forged in heavenly fires. Only admins may grant this."
	price               = 9999
	craftingMaterialKey = "godsteel"
	qualityTier         = 5

/obj/item/material/admin/GodsteelIngot/New()
	..()
	addCraftTag(CRAFT_TAG_PHYS_PROTECT, 5, "Physical Protection")
	addCraftTag(CRAFT_TAG_MAGIC_PROTECT, 5, "Magic Protection")
	addCraftTag(CRAFT_TAG_ATTACK, 5, "Attack")
	addCraftTag(CRAFT_TAG_MAGIC_ATTACK, 5, "Magic Attack")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 5, "Rare Quality")

/obj/item/material/admin/VoidShard
	name                = "Void Shard"
	desc                = "A fragment of pure void-matter. Radiates an unsettling nothingness."
	price               = 9999
	craftingMaterialKey = "void_shard"
	qualityTier         = 5
	icon_state          = "espersoul"

/obj/item/material/admin/VoidShard/New()
	..()
	addCraftTag(CRAFT_TAG_DARK, 5, "Dark Affinity")
	addCraftTag(CRAFT_TAG_MAGIC_ATTACK, 5, "Magic Attack")
	addCraftTag(CRAFT_TAG_CRITICAL, 4, "Critical")
	addCraftTag(CRAFT_TAG_STATUS_RESIST, 3, "Status Resist")
	addCraftTag(CRAFT_TAG_RARE_QUALITY, 5, "Rare Quality")
