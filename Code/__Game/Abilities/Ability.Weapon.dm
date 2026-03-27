/**
 * Weapon Abilities
 *
 * Physical abilities that typically use melee or ranged weapons.
 * Scales with STR or DEX depending on weapon type.
 */

/obj/Ability/Weapon
	category = "Weapon"
	// AB-01 fix: was string "physical" — use numeric constant to match combat routing.
	damageType = DAMAGE_TYPE_PHYSICAL
	scalingStat = "STR"
	icon = 'Icons/Perk/GeneralWeapon.png'

	/// Weapon type required: "sword", "axe", "spear", "bow", "unarmed", etc.
	var/weaponRequired = ""
	/// Uses offhand weapon for damage?
	var/useOffhand = FALSE

/**
 * Melee weapon abilities
 */
/obj/Ability/Weapon/Melee
	range = 1

/**
 * Ranged weapon abilities
 */
/obj/Ability/Weapon/Ranged
	scalingStat = "DEX"
	range = 6

/**
 * Unarmed combat abilities
 */
/obj/Ability/Weapon/Unarmed
	weaponRequired = "unarmed"
	range = 1
