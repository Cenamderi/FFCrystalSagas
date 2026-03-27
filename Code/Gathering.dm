obj
	item
		Mooglebox
			var/cooldown=0
			icon='Icons/MoogleBox.png'
			MoogleShopBox
				name="Moogle Shop Box"
				verb
					DeployShop()
						set name="Deploy"
						set src in view(usr)
						var/obj/playershops/Moogle/a=new
						a.x=usr.x
						a.y=usr.y
						a.z=usr.z
						a.owner=usr.key
						a.shopowner=usr.key
						a.Savable=1
						viewBroadcast(src, "[usr.name] has set up a Moogle Shop!", "ic")
						Refreshinventoryscreen(usr)
						del src
			MoogleGathererBox
				name="Moogle Gatherer Box"
				verb
					DeployGatherer()
						set name="Deploy"
						set src in view(usr)
						var/obj/node/GatheringMoogle/a=new
						a.x=usr.x
						a.y=usr.y
						a.z=usr.z
						a.owner=usr.key
						a.Savable=1
						if(src.cooldown==1)
							a.used=1
						viewBroadcast(src, "[usr.name] has set up a Moogle Gathering Node!", "ic")
						Refreshinventoryscreen(usr)
						del src


obj
	playershops
		Moogle
			name="Moogle Shop"
			icon='Icons/MerchantMoogle.png'
			pixel_x=-32
			pixel_y=-4
			var/obj/item/itemon
			var/storedmon
			var/samount
			verb
				PackUp()
					set name="Pack Up"
					set src in view(usr)
					var/list/choices=list("Yes","No")
					if(src.shopowner!=usr.key)
						alert(usr,"This is not your Moogle Shop!")
						return
					else
						var/choice=input(usr,"Are you sure you wish to pack up shop? WARNING: All uncollected items and Gil will be lost upon performing this action.") as anything in choices
						switch(choice)
							if("Yes")
								var/obj/item/Mooglebox/MoogleShopBox/a=new
								usr.contents+=a
								viewBroadcast(src, "[usr.name] has packed up shop!", "ic")
								Refreshinventoryscreen(usr)
								del src
							if("No")
								return
			Click()
				var/moogleadjust=1.0 // keep <=1.0 to prevent Gil creation
				var/list/itemlist=new
				if(src.shopowner==usr.key)
					switch(input("What do you wish to do to your shop?") as anything in list("View Stock","Add Item","Remove Stock","Set Display","Remove Money","Cancel"))
						if("View Stock")
							var/row
							winset(usr,"playershop","is-visible=true")
							winset(usr,"playershop.item","cells=0x0")
							for(var/obj/item/A in src.contents)
								row++
								winset(usr, "playershop.item", "current-cell=1,[row]")
								usr << output(A,"playershop.item")
								if(A.amount>0)
									A.suffix="Amount: [A.amount] | Price:[A.cusprice]"
								else
									A.suffix="Price:[A.cusprice]"
								winset(usr, "playershop.item", "current-cell=2,[row]")
								usr << output(A.suffix,"playershop.item")
						if("Add Item")
							for(var/obj/item/i in usr.contents)
								if(i.equipped!=1)// This should make it so that equipped items do not show up on the list.
									itemlist+=i
							var/obj/item/choice=input("Choose an item for sale.") as null | anything in itemlist
							if(choice==null)
								return
							if(choice.equipped==1)// An additional sanity check, in case any equipped items get past the prior filter, to make it so you can't put them on shops.
								alert(usr,"You cannot sell equipped items!")
								return
							choice.cusprice=input("What price/unit do you wish to set?") as num
							if(choice.amount>0)
								var/numbah = input("How many do you wish to sell?") as num
								if(numbah>choice.amount)
									alert("You don't have that many to sell")
									return
								else if(numbah==choice.amount)
									if(choice.craftingmaterialtrue==1)
										choice.amount=0
										var/obj/item/i = copyatom(choice)
										choice.amount-=numbah
										i.amount=numbah
										src.contents+=i
									else
										choice.Move(src)
								else if(numbah<choice.amount)
									var/obj/item/i = copyatom(choice)
									i.amount=numbah
									choice.amount-=numbah
									src.contents+=i
							else
								if(choice.craftingmaterialtrue==1)
									alert(usr,"You do not have any of that crafting ingredient!")
									return
								else
									choice.Move(src)
							RefreshShop()
						if("Remove Stock")
							var/list/choicelist=new
							for(var/obj/item/o in src.contents)
								choicelist+=o
							var/obj/item/choice=input("Choose an item to reacquire.") as null|anything in choicelist
							if(!choice)
								return
							if(choice.craftingmaterialtrue==1)
								for(var/obj/item/p in usr.contents)
									if(choice.name==p.name)
										p.amount+=choice.amount
										del choice
										RefreshShop()
										return
							else
								choice.Move(usr)
								RefreshShop()
								return
						if("Set Display")
							var/list/choicelist=new
							for(var/obj/item/o in src.contents)
								choicelist+=o
							var/obj/choice=input("Choose an item for the main display") as null|anything in choicelist
							if(choice==null)
								return
							choice.mouse_opacity=0
							for(var/obj/item/o in src.contents)
								o.mouse_opacity=1
							src.vis_contents=null
							src.overlays+=choice.icon
						if("Remove Money")
							usr.addMoney(src.storedmon)
							viewBroadcast(src, "[usr.name] collects [src.storedmon] from the shoptable", "ic")
							src.storedmon=0
						if("Cancel")
							return
				else
					var/list/stockorbuy = list("View","Purchase")
					var/choose = input("Would you like to view the stock, or buy from it?") as anything in stockorbuy
					switch(choose)
						if("View")
							var/row
							winset(usr,"playershop","is-visible=true")
							winset(usr,"playershop.item","cells=0x0")
							for(var/obj/item/A in src.contents)
								row++
								winset(usr, "playershop.item", "current-cell=1,[row]")
								usr << output(A,"playershop.item")
								if(A.amount>0)
									A.suffix="Amount: [A.amount] | Price:[A.cusprice]"
								else
									A.suffix="Price:[A.cusprice]"
								winset(usr, "playershop.item", "current-cell=2,[row]")
								usr << output(A.suffix,"playershop.item")
						if("Purchase")
							for(var/obj/item/o in src.contents)
								itemlist+=o
							itemlist+="Cancel"
							var/obj/item/choice=input("What're you buying?") as anything in itemlist
							if(choice==null)
								return
							if(choice=="Cancel")
								return
							var/list/confirmation=list("Yes","No")
							var/choices2=input(usr,"[choice.name] costs [choice.cusprice]/unit, purchase?") as anything in confirmation
							switch(choices2)
								if("Yes")
									if(choice.amount>0)
										if(!usr.canAfford(choice.cusprice))
											alert(usr,"You don't even have enough to afford a single unit!")
											return
										var/numba=input("How many do you wish to purchase?") as num
										if(numba==0)
											numba=1
										var/adjprice = choice.cusprice*numba
										if(numba>choice.amount)
											alert("There isn't that much for sale")
											return
										if(!usr.canAfford(adjprice))
											alert("You don't have enough money to buy that.")
											return
										usr.spendMoney(adjprice)
										src.storedmon+=adjprice*moogleadjust
										if(numba<choice.amount)
											if(choice.craftingmaterialtrue==1)
												for(var/obj/item/p in usr.contents)
													if(choice.name==p.name)
														p.amount+=numba
														choice.amount-=numba
											else
												var/obj/item/no=copyatom(choice)
												no.amount=numba
												choice.amount-=numba
												usr.contents+=no
										else if(numba==choice.amount)
											if(choice.craftingmaterialtrue==1)
												for(var/obj/item/p in usr.contents)
													if(choice.name==p.name)
														p.amount+=numba
														del choice
											else
												choice.Move(usr)
									else
										if(!usr.canAfford(choice.cusprice))
											alert("You don't have enough to purchase this item.")
											return
										usr.spendMoney(choice.cusprice)
										src.storedmon+=choice.cusprice*moogleadjust
										choice.Move(usr)
									RefreshShop()
								if("No")
									return


GLOBAL_LIST_BOILERPLATE(resource_nodes, /obj/node)

/**
 * base type of resource nodes
 *
 * todo: repath to /obj/resource_node
 */
/obj/node
	/// icon state when available. tmp because prototype-only def
	var/tmp/icon_state_full
	/// icon state when used. tmp because prototype-only def
	var/tmp/icon_state_empty
	/// are we used up already? tmp because world reboots refresh anyways
	var/tmp/used = FALSE
	// todo: evaluate; seems to be used for moogle retainers.
	var/cooldown = FALSE

/obj/node/update_icon()
	icon_state = used? icon_state_empty : icon_state_full

/**
 * called to check if someone can harvest.
 *
 * @params
 * * user - person harvesting
 * * silent - should we give them an alert with the reason of failure?
 *
 * @return TRUE / FALSE based on success / failure
 */
/obj/node/proc/can_harvest(mob/user, silent)
	if(is_used())
		if(!silent)
			user.alert_interaction_fail("This node is already used for the day.", src)
		return FALSE
	if(user.minednodes >= user.maxnodes)
		if(!silent)
			user.alert_interaction_fail("You already have mined the [user.maxnodes] nodes you can mine, for today.", src)
		return FALSE
	return TRUE

/**
 * refreshes and preps us for usage again.
 */
/obj/node/proc/refresh()
	used = FALSE
	update_icon()

/**
 * uses us up
 */
/obj/node/proc/use()
	used = TRUE
	update_icon()

/**
 * checks if we're used
 */
/obj/node/proc/is_used()
	return used

/obj/node/GatheringMoogle
	name="Gathering Moogle"
	icon='Icons/GatherMoogle.png'
	density = TRUE

/obj/node/GatheringMoogle/verb/PackUpGatherer()
	set name="Pack Up"
	set src in view(usr)
	if(src.owner!=usr.key)
		alert(usr,"This is not your Moogle Gatherer!")
		return
	else
		var/obj/item/Mooglebox/MoogleGathererBox/a=new
		usr.contents+=a
		viewBroadcast(src, "[usr.name] has packed up their Gathering Moogle!", "ic")
		if(src.used==1)
			a.cooldown=1
		Refreshinventoryscreen(usr)
		del src

/obj/node/GatheringMoogle/Click()
	if(src.owner!=usr.key)
		alert(usr,"This Moogle is not yours!")
		return
	if(src.used)
		alert(usr,"This Moogle has already been gathered from today.")
		return
	for(var/obj/item/material/herb/a in usr.contents)
		a.amount+=1
	viewBroadcast(src, "[usr.name] has gathered 1 of each Herb type from their Gathering Moogle!", "ic")
	for(var/obj/item/material/ore/b in usr.contents)
		b.amount+=1
	viewBroadcast(src, "[usr.name] has gathered 1 of each Ore type from their Gathering Moogle!", "ic")
	for(var/obj/item/material/synthesis/c in usr.contents)
		c.amount+=1
	for(var/obj/item/material/ore/Platinum/d in usr.contents)//These are to prevent people from getting these higher tier, rare items from gathering moogles. Prob can be coded better but this is functional at least.
		d.amount-=1
	for(var/obj/item/material/ore/Orichalcum/e in usr.contents)
		e.amount-=1
	for(var/obj/item/material/synthesis/EsperSoul/f in usr.contents)
		f.amount-=1

	viewBroadcast(src, "[usr.name] has gathered 1 of each Synthesis Material type from their Gathering Moogle!", "ic")
	usr.addMoney(200)
	viewBroadcast(src, "[usr.name] has gathered 200 Gil from their Gathering Moogle!", "ic")
	src.used=1

/obj/node/Minenode
	name="Mine Node"
	icon = 'Icons/Nodes.dmi'
	icon_state = "Ore"
	icon_state_empty = "Emptyore"
	icon_state_full = "Ore"
	density=1

/obj/node/Minenode/Click()
	var/mob/user = usr
	if(!(usr in view(1,src)))
		return
	if(!can_harvest(user, FALSE))
		return
	if(!usr.check_perk("Miner"))
		alert("You need to learn how to mine properly first.")
		return
	var/roll
	var/roll2
	roll=rand(1,100)
	if(usr.check_perk("Seasoned Miner"))
		roll+=10
	if(roll<=39)
		if(usr.check_perk("Expert Miner"))
			use()
			chatTo(usr, "You have expertly mined 2 pieces of bronze", "ooc")
			for(var/obj/item/material/ore/Bronze/b in usr.contents)
				b.amount+=2

		else
			for(var/obj/item/material/ore/Bronze/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have mined 1 piece of bronze", "ooc")
	if(roll<=69&&roll>39)
		if(usr.check_perk("Expert Miner"))
			use()
			chatTo(usr, "You have expertly mined 2 pieces of iron", "ooc")
			for(var/obj/item/material/ore/Iron/b in usr.contents)
				b.amount+=2
		else
			for(var/obj/item/material/ore/Iron/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have mined 1 piece of iron", "ooc")
	if(roll<=89&&roll>=70)
		if(usr.check_perk("Expert Miner"))
			use()
			chatTo(usr, "You have expertly mined 2 pieces of steel", "ooc")
			for(var/obj/item/material/ore/Steel/b in usr.contents)
				b.amount+=2
		else
			for(var/obj/item/material/ore/Steel/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have mined 1 piece of steel", "ooc")
	if(roll<=99&&roll>=90)
		if(usr.check_perk("Expert Miner"))
			use()
			chatTo(usr, "You have expertly mined 2 pieces of mythril", "ooc")
			for(var/obj/item/material/ore/Mythril/b in usr.contents)
				b.amount+=2
		else
			for(var/obj/item/material/ore/Mythril/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have mined 1 piece of mythril", "ooc")
	if(roll>=100)
		if(usr.check_perk("Expert Miner"))
			use()
			chatTo(usr, "You have expertly mined 2 pieces of adamantine", "ooc")
			for(var/obj/item/material/ore/Adamantine/b in usr.contents)
				b.amount+=2
		else
			for(var/obj/item/material/ore/Adamantine/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have mined 1 piece of adamantine", "ooc")
	roll2=rand(1,20)
	if(roll2<17)
		usr.minednodes+=1
		return
	if(roll2>16&&roll2<20)
		for(var/obj/item/material/ore/Silver/b in usr.contents)
			b.amount+=1
		chatTo(usr, "Hmm? You seem to find something else. A piece of silver", "ooc")
	if(roll2==20)
		for(var/obj/item/material/ore/Gold/b in usr.contents)
			b.amount+=1
		chatTo(usr, "Hmm? You seem to find something else. A piece of gold", "ooc")
	for(var/obj/item/material/synthesis/Stone/c in usr.contents)
		c.amount+=2
		chatTo(usr, "You also find 2 Stone.", "ooc")
	usr.minednodes+=1
	UpdateCraft(usr)

/obj/node/Makonode
	name="Materia Node"
	icon = 'Icons/Nodes.dmi'
	icon_state = "activemako"
	icon_state_empty = "inactivemako"
	icon_state_full = "activemako"
	density = TRUE

/obj/node/Makonode/Click()
	var/mob/user = usr
	if(!(usr in view(1,src)))
		return
	if(!can_harvest(user, FALSE))
		return
	if(!usr.check_perk("Materia Melder"))
		alert("You need to learn how to mine properly first.")
		return
	if(usr.check_perk("Expert Miner"))
		use()
		chatTo(usr, "You have gathered 2 Raw Mako from the Lifestream.", "ooc")
		for(var/obj/item/material/synthesis/RawMako/b in usr.contents)
			b.amount+=2

	else
		for(var/obj/item/material/synthesis/RawMako/b in usr.contents)
			b.amount+=1
		use()
		chatTo(usr, "You have gathered 1 Raw Mako from the Lifestream.", "ooc")
	for(var/obj/item/material/synthesis/Stone/c in usr.contents)
		c.amount+=2
		chatTo(usr, "You also find 2 Stone.", "ooc")
	UpdateCraft(usr)
	usr.minednodes+=1

/obj/node/Herbnode
	name="Herb Node"
	icon = 'Icons/Nodes.dmi'
	icon_state = "Herb"
	icon_state_empty = "Sprout"
	icon_state_full = "Herb"

/obj/node/Herbnode/Click()
	var/mob/user = usr
	if(!(usr in view(1,src)))
		return
	if(!can_harvest(user, FALSE))
		return
	if(!usr.check_perk("Gatherer"))
		alert("You need to learn how to pick the proper herbs first.")
		return
	var/roll
	roll=rand(1,100)
	if(usr.check_perk("Seasoned Gatherer"))
		roll+=10
	if(roll>1&&roll<21)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/GysahlGreens/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Gysahl Greens", "ooc")
		else
			for(var/obj/item/material/herb/GysahlGreens/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of Gysahl Greens", "ooc")
	if(roll>20&&roll<29)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/SharugGreens/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Sharug Greens", "ooc")
		else
			for(var/obj/item/material/herb/SharugGreens/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of Sharug Greens", "ooc")
	if(roll>28&&roll<36)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/AzouphGreens/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Azouph Greens", "ooc")
			usr<<output("You have expertly picked 2 bunches of Azouph Greens","alert")
		else
			for(var/obj/item/material/herb/AzouphGreens/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of Azouph Greens", "ooc")
	if(roll>35&&roll<41)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/SandorianCarrots/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of San d'Orian Carrots", "ooc")
		else
			for(var/obj/item/material/herb/SandorianCarrots/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of San d'Orian Carrots", "ooc")
	if(roll>40&&roll<49)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/VompCarrots/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Vomp Carrots", "ooc")
		else
			for(var/obj/item/material/herb/VompCarrots/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have picked 1 bunch of Vomp Carrots", "ooc")
	if(roll>48&&roll<56)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/ZeghamCarrots/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Zegham Carrots", "ooc")
		else
			for(var/obj/item/material/herb/ZeghamCarrots/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of Zegham Carrots", "ooc")
	if(roll>55&&roll<61)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/GausebitGrass/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Gausebit Grass", "ooc")
		else
			for(var/obj/item/material/herb/GausebitGrass/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of Gausebit Grass", "ooc")
	if(roll>60&&roll<69)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/GaridavWildgrass/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Garidav Wildgrass", "ooc")
		else
			for(var/obj/item/material/herb/GaridavWildgrass/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of Garidav Wildgrass", "ooc")
	if(roll>61&&roll<71)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/herb/TopkekkoWildgrass/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 bunches of Tokopekko Wildgrass", "ooc")
		else
			for(var/obj/item/material/herb/TopkekkoWildgrass/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 bunch of Tokopekko Wildgrass", "ooc")
	if(roll>70&&roll<76)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/synthesis/AetherPowder/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 pinches of Aether Powder", "ooc")
		else
			for(var/obj/item/material/synthesis/AetherPowder/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 pinch of Aether Powder", "ooc")
	if(roll>75&&roll<81)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/synthesis/GigantoadSlime/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 jars of Gigantoad Slime...somehow", "ooc")
		else
			for(var/obj/item/material/synthesis/GigantoadSlime/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 jar of Gigantoad Slime...somehow", "ooc")
	if(roll>80&&roll<86)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/synthesis/PixieSand/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 pinches of Pixie Sand", "ooc")
		else
			for(var/obj/item/material/synthesis/PixieSand/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 pinch of Pixie Sand", "ooc")
	if(roll>85&&roll<96)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/synthesis/CoeurlWhisker/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 Coeurl Whiskers", "ooc")
		else
			for(var/obj/item/material/synthesis/CoeurlWhisker/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You have picked 1 Coeurl Whisker", "ooc")
	if(roll>96)
		if(usr.check_perk("Expert Gatherer"))
			for(var/obj/item/material/synthesis/EtherPowder/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have expertly picked 2 pinches of Ether Powder", "ooc")
		else
			for(var/obj/item/material/synthesis/EtherPowder/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You have picked 1 pinch of Ether Powder", "ooc")
	for(var/obj/item/material/synthesis/Wood/c in usr.contents)
		c.amount+=2
		chatTo(usr, "You also find 2 Wood.", "ooc")
	UpdateCraft(usr)
	usr.minednodes+=1

/obj/node/Hunternode
	name="Hunter Node"
	icon = 'Icons/Nodes.dmi'
	icon_state = "trap"
	icon_state_full = "trap"
	icon_state_empty = "opentrap"
	density = TRUE

/obj/node/Hunternode/Click()
	var/mob/user = usr
	if(!(usr in view(1, src)))
		return
	if(!can_harvest(user, FALSE))
		return
	if(!usr.check_perk("Hunter"))
		alert("You need to learn how to properly hunt first.")
		return
	var/roll
	roll=rand(1,100)
	if(usr.check_perk("Seasoned Hunter"))
		roll+=10
	if(roll<11)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=6
			use()
			chatTo(usr, "You find a deer in your trap, and get manage to expertly skin 6 pieces of leather.", "ooc")
			usr<<output("You find a deer in your trap, and get manage to expertly skin 6 pieces of leather.","alert")
		else
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=3
			use()
			chatTo(usr, "You find a deer in your trap, and get manage to skin 3 pieces of leather.", "ooc")
			usr<<output("You find a deer in your trap, and get manage to skin 3 pieces of leather.","alert")
	if(roll>10&&roll<21)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=10
			use()
			chatTo(usr, "You find a garula in your trap, and get manage to expertly skin 10 pieces of leather.", "ooc")
			usr<<output("You find a garula in your trap, and get manage to expertly skin 10 pieces of leather.","alert")
		else
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=5
			use()
			chatTo(usr, "You find a garula in your trap, and get manage to skin 5 pieces of leather.", "ooc")
			usr<<output("You find a garula in your trap, and get manage to skin 5 pieces of leather.","alert")
	if(roll>20&&roll<31)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/Wool/b in usr.contents)
				b.amount+=6
			use()
			chatTo(usr, "You find a sheep in your trap, and get manage to expertly shave 6 pieces of wool.", "ooc")
			usr<<output("You find a sheep in your trap, and get manage to expertly shave 6 pieces of wool.","alert")
		else
			for(var/obj/item/material/synthesis/Wool/b in usr.contents)
				b.amount+=3
			use()
			chatTo(usr, "You find a sheep in your trap, and get manage to expertly shave 3 pieces of wool.", "ooc")
			usr<<output("You find a sheep in your trap, and get manage to expertly shave 3 pieces of wool.","alert")
	if(roll>30&&roll<41)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/Wool/b in usr.contents)
				b.amount+=10
			use()
			chatTo(usr, "You find a large sheep in your trap, and get manage to expertly shave 10 pieces of wool.", "ooc")
			usr<<output("You find a large sheep in your trap, and get manage to expertly shave 10 pieces of wool.","alert")
		else
			for(var/obj/item/material/synthesis/Wool/b in usr.contents)
				b.amount+=5
			use()
			chatTo(usr, "You find a large sheep in your trap, and get manage to shave 5 pieces of wool.", "ooc")
			usr<<output("You find a large sheep in your trap, and get manage to shave 5 pieces of wool.","alert")
	if(roll>40&&roll<51)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/FlyingEyesEye/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You find an ahriman in your trap, and get manage to expertly tear two eyes from it.", "ooc")
			usr<<output("You find an ahriman in your trap, and get manage to expertly tear two eyes from it.","alert")
	else
		for(var/obj/item/material/synthesis/FlyingEyesEye/b in usr.contents)
			b.amount+=1
			use()
			chatTo(usr, "You find a ahriman in your trap, and get manage to tear out its eye.", "ooc")
			usr<<output("You find a ahriman in your trap, and get manage to tear out its eye.","alert")
	if(roll>50&&roll<61)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/FlyingEyesWing/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You find an ahriman in your trap, and get manage to expertly tear two wings from it.", "ooc")
			usr<<output("You find an ahriman in your trap, and get manage to expertly tear two wings from it.","alert")
		else
			for(var/obj/item/material/synthesis/FlyingEyesWing/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You find a ahriman in your trap, and get manage to tear out a wing.", "ooc")
			usr<<output("You find a ahriman in your trap, and get manage to tear out a wing.","alert")
	if(roll>60&&roll<71)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/ZuuFeather/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You find a zuu in your trap, and get manage to expertly harvest two feathers from it.", "ooc")
			usr<<output("You find a zuu in your trap, and get manage to expertly harvest two feathers from it.","alert")
		else
			for(var/obj/item/material/synthesis/ZuuFeather/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You find a zuu in your trap, and get manage to harvest a feather.", "ooc")
			usr<<output("You find a zuu in your trap, and get manage to harvest a feather.","alert")
	if(roll>70&&roll<81)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=12
			use()
			chatTo(usr, "You find a behemoth in your trap, and get manage to expertly skin 12 pieces of leather.", "ooc")
			usr<<output("You find a behemoth in your trap, and get manage to expertly skin 12 pieces of leather.","alert")
		else
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=6
			use()
			chatTo(usr, "You find a behemoth in your trap, and get manage to skin 6 pieces of leather.", "ooc")
			usr<<output("You find a behemoth in your trap, and get manage to skin 6 pieces of leather.","alert")
	if(roll>80&&roll<91)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/Wool/b in usr.contents)
				b.amount+=12
			use()
			chatTo(usr, "You find a mutant sheep in your trap, and get manage to expertly shave 12 pieces of wool.", "ooc")
			usr<<output("You find a mutant sheep in your trap, and get manage to expertly shave 12 pieces of wool.","alert")
		else
			for(var/obj/item/material/synthesis/Wool/b in usr.contents)
				b.amount+=6
			use()
			chatTo(usr, "You find a mutant sheep in your trap, and get manage to shave 6 pieces of wool.", "ooc")
			usr<<output("You find a mutant sheep in your trap, and get manage to shave 6 pieces of wool.","alert")
	if(roll>90)
		if(usr.check_perk("Expert Hunter"))
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=30
			use()
			chatTo(usr, "You find a shoat in your trap, and get manage to expertly skin 30 pieces of leather.", "ooc")
			usr<<output("You find a shoat in your trap, and get manage to expertly skin 30 pieces of leather.","alert")
		else
			for(var/obj/item/material/synthesis/Leather/b in usr.contents)
				b.amount+=30
			use()
			chatTo(usr, "You find a shoat in your trap, and get manage to skin 15 pieces of leather.", "ooc")
			usr<<output("You find a shoat in your trap, and get manage to skin 15 pieces of leather.","alert")
	for(var/obj/item/material/synthesis/Wood/c in usr.contents)
		c.amount+=2
		chatTo(usr, "You also find 2 Wood.", "ooc")
	UpdateCraft(usr)
	usr.minednodes+=1

/obj/node/Dirtnode
	name="Dirt Node"
	icon = 'Icons/Nodes.dmi'
	icon_state = "dirtpile"
	icon_state_full = "dirtpile"
	icon_state_empty = "remains"
	density = TRUE

/obj/node/Dirtnode/Click()
	var/mob/user = usr
	if(!(usr in view(1, src)))
		return
	if(!can_harvest(user, FALSE))
		return
	if(!usr.check_perk("Sifter"))
		alert("You need to learn how to sift through dirt first.")
		return
	var/roll
	roll=rand(1,12)
	if(usr.check_perk("Seasoned Sifter"))
		switch(alert("You rolled a [roll] do you wish to keep this?",,"Yes","No"))
			if("Yes")
			if("No")
				roll=0
				roll=rand(1,12)
	// silently sanity check again after alert()
	if(!can_harvest(user, TRUE))
		return
	if(roll==1)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/FireGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two fire gems.", "ooc")
			usr<<output("You expertly find two fire gems.","alert")
		else
			for(var/obj/item/material/synthesis/FireGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a fire gem.", "ooc")
			usr<<output("You expertly find a fire gem.","alert")
	if(roll==2)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/IceGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two ice gems.", "ooc")
			usr<<output("You expertly find two ice gems.","alert")
		else
			for(var/obj/item/material/synthesis/IceGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a ice gem.", "ooc")
			usr<<output("You expertly find a ice gem.","alert")
	if(roll==3)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/WaterGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two water gems.", "ooc")
			usr<<output("You expertly find two water gems.","alert")
		else
			for(var/obj/item/material/synthesis/WaterGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a water gem.", "ooc")
			usr<<output("You expertly find a water gem.","alert")
	if(roll==4)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/BioGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two bio gems.", "ooc")
			usr<<output("You expertly find two bio gems.","alert")
		else
			for(var/obj/item/material/synthesis/BioGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a bio gem.", "ooc")
			usr<<output("You expertly find a bio gem.","alert")
	if(roll==5)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/WindGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two wind gems.", "ooc")
			usr<<output("You expertly find two wind gems.","alert")
		else
			for(var/obj/item/material/synthesis/WindGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a wind gem.", "ooc")
			usr<<output("You expertly find a wind gem.","alert")
	if(roll==6)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/HolyGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two holy gems.", "ooc")
			usr<<output("You expertly find two holy gems.","alert")
		else
			for(var/obj/item/material/synthesis/HolyGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a holy gem.", "ooc")
			usr<<output("You expertly find a holy gem.","alert")
	if(roll==7)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/DarkGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two dark gems.", "ooc")
			usr<<output("You expertly find two dark gems.","alert")
		else
			for(var/obj/item/material/synthesis/DarkGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a dark gem.", "ooc")
			usr<<output("You expertly find a dark gem.","alert")
	if(roll==8)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/BlackGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two black gems.", "ooc")
			usr<<output("You expertly find two black gems.","alert")
		else
			for(var/obj/item/material/synthesis/BlackGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a black gem.", "ooc")
			usr<<output("You expertly find a black gem.","alert")
	if(roll==9)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/WhiteGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two white gems.", "ooc")
			usr<<output("You expertly find two white gems.","alert")
		else
			for(var/obj/item/material/synthesis/WhiteGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a white gem.", "ooc")
			usr<<output("You expertly find a white gem.","alert")
	if(roll==10)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/ThunderGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two thunder gems.", "ooc")
			usr<<output("You expertly find two thunder gems.","alert")
		else
			for(var/obj/item/material/synthesis/ThunderGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find a thunder gem.", "ooc")
			usr<<output("You expertly find a thunder gem.","alert")
	if(roll==11)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/EarthGem/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two Earth gems..", "ooc")
			usr<<output("You expertly find two Earth gems.","alert")
		else
			for(var/obj/item/material/synthesis/EarthGem/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You expertly find an Earth gem.", "ooc")
	if(roll>11)
		if(usr.check_perk("Expert Sifter"))
			for(var/obj/item/material/synthesis/Diamond/b in usr.contents)
				b.amount+=2
			use()
			chatTo(usr, "You expertly find two diamonds.", "ooc")
			usr<<output("You expertly find two diamonds.","alert")
		else
			for(var/obj/item/material/synthesis/Diamond/b in usr.contents)
				b.amount+=1
			use()
			chatTo(usr, "You find a diamond.", "ooc")
			usr<<output("You find a diamond.","alert")
	for(var/obj/item/material/synthesis/Stone/c in usr.contents)
		c.amount+=2
		chatTo(usr, "You also find 2 Stone.", "ooc")
	UpdateCraft(usr)
	usr.minednodes+=1
