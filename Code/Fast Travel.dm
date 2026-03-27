obj
	Pilot
		icon='Factiongiver.png'
		density=1
		Savable=0
		Click()
			var/list/destinations = new
			for(var/obj/Destinationflag/D in world)
				destinations+=D
			var/obj/Destinationflag/place = input("Aye, where you wishing to go?") as null|anything in destinations
			if(place==null)
				return
			if(!usr.canAfford(place.travelprice))
				alert(usr,"You don't have enough Gil!")
				return
			var/turf/dest_turf = get_turf(place)
			if(!dest_turf)
				alert(usr, "This destination is currently unavailable. Please report this to an admin: [place.name]")
				return
			usr.spendMoney(place.travelprice) // deduct before moving
			usr.force_move(dest_turf)

	Destinationflag
		var/travelprice
		icon=null
		Savable=0
		Insomnia
			travelprice=500
			name="Insomnia"
		Midgar
			travelprice=500
			name="Midgar"
		Yevon
			travelprice=500
			name="Yevon"
		Baron
			travelprice=100
			name="Baron"
		Tycoon
			travelprice=100
			name="Tycoon"
		Zanarkand
			travelprice=100
			name="Zanarkand"
		CostaDelSol
			travelprice=100
			name="Costa Del Sol"
