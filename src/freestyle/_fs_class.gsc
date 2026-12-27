// Freestyle for IW4x: classes.
//
// Outside of routes players can use any class of the game's class menu, their
// own ones too. Who hasn't picked one has the usual weapons (fs_weapons). A
// route keeps the whole class of its author, and everyone on it gets that one.
//
// A class is kept as text, like in the route's file, with a space in between:
// the primary weapon, its two attachments and its camo, the same of the
// secondary, the equipment, three perks, the special grenade, and three times 0
// or 1 for whether the perks are pro. "" stands for the usual weapons. The
// game's own code gives it out as the class of a game mode, which it doesn't
// check against what the player has unlocked.
//
// fs_classes: 0 leaves everyone with the usual weapons outside of routes

init()
{
	setDvarIfUninitialized("fs_classes", 1);

	level.fsGameClass = level.class;
	level.class = ::choose;
}

// What the game calls with the answer of its class menu. It always gets the same
// class from us, so that a life begins the same for everyone. loadout() gives
// the real one after that.
choose(response)
{
	if(self freestyle\_fs_util::isBot())
	{
		self [[level.fsGameClass]](response);
		return;
	}
	if(!isAlive(self) || self.sessionstate != "playing")
	{
		self [[level.fsGameClass]]("class0");
		return;
	}

	self closePopupMenu();
	self closeInGameMenu();

	class = self maps\mp\gametypes\_class::getClassChoice(response);
	if(getDvarInt("fs_classes") == 0 || !isDefined(level.classMap[class]) || class == "copycat")
		return;
	if(self kitOf(class) == "")
	{
		self iPrintln("That class ^1can't^7 be used");
		return;
	}
	self use(class);
}

// "" for the usual weapons again.
use(class)
{
	if(self freestyle\_fs_routes::recording())
	{
		self iPrintln("Your class can't change ^1while you record");
		return;
	}

	self.fsClass = class;
	self freestyle\_fs_routes::saveOptions();
	self refresh();
	if(isDefined(self.fs.route))
		self iPrintln("You get your class when you ^2leave the route");
	else
		self freestyle\_fs_main::updateWeapons();
}

pick()
{
	team = self.pers["team"];
	if(getDvarInt("fs_classes") == 0)
		self iPrintln("Everyone has the ^1same weapons^7 on this server");
	else if(isDefined(team) && isDefined(game["menu_changeclass_" + team]))
		self openPopupMenu(game["menu_changeclass_" + team]);
}

// Reads the class again, which the player can have edited.
refresh()
{
	self.fsOwnKit = "";
	if(self.fsClass != "" && getDvarInt("fs_classes") != 0)
		self.fsOwnKit = self kitOf(self.fsClass);
}

// The class the player should have now.
wanted()
{
	route = self.fs.route;
	if(isDefined(route))
		return route.kit;
	return self.fsOwnKit;
}

kitOf(class)
{
	// cloneLoadout() reads the class of curClass.
	before = self.curClass;
	self maps\mp\gametypes\_class::setClass(class);
	c = self maps\mp\gametypes\_class::cloneLoadout();
	self maps\mp\gametypes\_class::setClass(before);
	if(!isDefined(c))
		return "";

	// What is missing or broken becomes that of the default class, like the game
	// does it.
	table = level.classTableName;
	if(!maps\mp\gametypes\_class::isValidPrimary(c["loadoutPrimary"]))
		c["loadoutPrimary"] = maps\mp\gametypes\_class::table_getWeapon(table, 10, 0);
	if(!maps\mp\gametypes\_class::isValidSecondary(c["loadoutSecondary"]))
		c["loadoutSecondary"] = maps\mp\gametypes\_class::table_getWeapon(table, 10, 1);
	if(!maps\mp\gametypes\_class::isValidEquipment(c["loadoutEquipment"]))
		c["loadoutEquipment"] = maps\mp\gametypes\_class::table_getEquipment(table, 10, 0);
	if(!maps\mp\gametypes\_class::isValidPerk1(c["loadoutPerk1"]))
		c["loadoutPerk1"] = maps\mp\gametypes\_class::table_getPerk(table, 10, 1);
	if(!maps\mp\gametypes\_class::isValidPerk2(c["loadoutPerk2"]))
		c["loadoutPerk2"] = maps\mp\gametypes\_class::table_getPerk(table, 10, 2);
	if(!maps\mp\gametypes\_class::isValidPerk3(c["loadoutPerk3"]))
		c["loadoutPerk3"] = maps\mp\gametypes\_class::table_getPerk(table, 10, 3);
	if(!maps\mp\gametypes\_class::isValidOffhand(c["loadoutOffhand"]))
		c["loadoutOffhand"] = maps\mp\gametypes\_class::table_getOffhand(table, 10);

	kit = c["loadoutPrimary"] + " " + attachment(c["loadoutPrimaryAttachment"]) + " " + attachment(c["loadoutPrimaryAttachment2"]) + " " + camo(c["loadoutPrimaryCamo"]);
	kit += " " + c["loadoutSecondary"] + " " + attachment(c["loadoutSecondaryAttachment"]) + " " + attachment(c["loadoutSecondaryAttachment2"]) + " " + camo(c["loadoutSecondaryCamo"]);
	kit += " " + c["loadoutEquipment"] + " " + c["loadoutPerk1"] + " " + c["loadoutPerk2"] + " " + c["loadoutPerk3"] + " " + c["loadoutOffhand"];
	for(i = 1; i <= 3; i++)
	{
		pro = proOf(c["loadoutPerk" + i]);
		if(pro != "" && self isItemUnlocked(pro))
			kit += " 1";
		else
			kit += " 0";
	}

	if(!valid(kit))
		return "";
	return kit;
}

attachment(name)
{
	if(!isDefined(name) || name == "" || !maps\mp\gametypes\_class::isValidAttachment(name))
		return "none";
	return name;
}

camo(name)
{
	if(!isDefined(name) || name == "" || !maps\mp\gametypes\_class::isValidCamo(name))
		return "none";
	return name;
}

// The pro version of a perk, "" without one.
proOf(perk)
{
	pro = tableLookup("mp/perkTable.csv", 1, perk, 8);
	if(pro == "specialty_null")
		return "";
	return pro;
}

// Routes can come from elsewhere, and the game stops at names it doesn't know.
valid(kit)
{
	t = strTok(kit, " ");
	if(t.size != 16)
		return false;

	if(!maps\mp\gametypes\_class::isValidPrimary(t[0]) || !maps\mp\gametypes\_class::isValidSecondary(t[4]))
		return false;
	if(attachment(t[1]) != t[1] || attachment(t[2]) != t[2] || attachment(t[5]) != t[5] || attachment(t[6]) != t[6])
		return false;
	if(camo(t[3]) != t[3] || camo(t[7]) != t[7])
		return false;
	if(!maps\mp\gametypes\_class::isValidEquipment(t[8]) || !maps\mp\gametypes\_class::isValidOffhand(t[12]))
		return false;
	return maps\mp\gametypes\_class::isValidPerk1(t[9]) && maps\mp\gametypes\_class::isValidPerk2(t[10]) && maps\mp\gametypes\_class::isValidPerk3(t[11]);
}

give(kit)
{
	t = strTok(kit, " ");
	c = [];
	c["loadoutPrimary"] = t[0];
	c["loadoutPrimaryAttachment"] = t[1];
	c["loadoutPrimaryAttachment2"] = t[2];
	c["loadoutPrimaryCamo"] = t[3];
	c["loadoutSecondary"] = t[4];
	c["loadoutSecondaryAttachment"] = t[5];
	c["loadoutSecondaryAttachment2"] = t[6];
	c["loadoutSecondaryCamo"] = t[7];
	c["loadoutEquipment"] = t[8];
	c["loadoutPerk1"] = t[9];
	c["loadoutPerk2"] = t[10];
	c["loadoutPerk3"] = t[11];
	c["loadoutOffhand"] = t[12];
	c["loadoutKillstreak1"] = "none";
	c["loadoutKillstreak2"] = "none";
	c["loadoutKillstreak3"] = "none";
	c["loadoutDeathstreak"] = "specialty_null";
	self.pers["gamemodeLoadout"] = c;
	self giveClass("gamemode");

	// The game goes by what this player has unlocked, not by what the author had.
	for(i = 0; i < 3; i++)
	{
		pro = proOf(t[9 + i]);
		if(pro == "")
			continue;
		if(int(t[13 + i]) == 1)
			self maps\mp\perks\_perks::givePerk(pro);
		else if(self maps\mp\_utility::_hasPerk(pro))
			self maps\mp\_utility::_unsetPerk(pro);
	}

	self.fsEquipment = t[8];
	self.fsOffhand = t[12];
}

giveClass(class)
{
	// This makes the game tell that the class has changed, which is no news.
	self.fsGiving = true;
	self maps\mp\gametypes\_class::giveLoadout(self.pers["team"], class, false);
	self thread doneGiving();
}

doneGiving()
{
	self notify("fs_done_giving");
	self endon("fs_done_giving");
	self endon("disconnect");

	wait 0.05;
	self.fsGiving = undefined;
}

// The grenades and the like. They come back with every start of a route and all
// the time without one, so everyone on a route has as many as its author had.
refill()
{
	if(self.fsKit == "")
		return;

	if(isSubStr(self.fsEquipment, "_mp") && self hasWeapon(self.fsEquipment))
		self giveStartAmmo(self.fsEquipment);

	if(self.fsOffhand == "none" || !(self hasWeapon(self.fsOffhand + "_mp")))
		return;
	amount = 1;
	if(self.fsOffhand == "flash_grenade" || self.fsOffhand == "concussion_grenade")
		amount = 2;
	self setWeaponAmmoClip(self.fsOffhand + "_mp", amount);
}

// How many of them are left, for who goes back to a checkpoint.
grenades()
{
	left = [];
	if(self.fsKit == "")
		return left;

	if(isSubStr(self.fsEquipment, "_mp") && self hasWeapon(self.fsEquipment))
		left[self.fsEquipment] = self getWeaponAmmoClip(self.fsEquipment);
	if(self.fsOffhand != "none" && self hasWeapon(self.fsOffhand + "_mp"))
		left[self.fsOffhand + "_mp"] = self getWeaponAmmoClip(self.fsOffhand + "_mp");
	return left;
}

setGrenades(left)
{
	names = getArrayKeys(left);
	for(i = 0; i < names.size; i++)
	{
		if(self hasWeapon(names[i]))
			self setWeaponAmmoClip(names[i], left[names[i]]);
	}
}

// Whether the weapon has a grenade launcher or a shotgun under it, which are on
// the key that goes back to the start.
hasSecondBarrel(weapon)
{
	parts = strTok(weapon, "_");
	for(i = 0; i < parts.size; i++)
	{
		if(parts[i] == "gl" || parts[i] == "shotgun")
			return true;
	}
	return false;
}
