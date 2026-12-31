// Freestyle for IW4x: routes to record and race, bots for shotgun jumps and
// knife lunges, and a score for linked moves. In the spirit of Freestyle for
// Deadlock by Daniel Kapadia (hyperline.gg).
//
// Keys, which do the same whether the player races, records or neither:
//   actionslot 1 (N)   the menu; while recording the one to finish with
//   actionslot 2 (5)   back to the last checkpoint, or to the start without one
//   actionslot 3 (3)   saves the place: a checkpoint of the recording, or the
//                      practice spot off a route
//   actionslot 4 (4)   back to the start of the route or the recording, or to
//                      the practice spot
//
// fs_weapons: what everyone has who didn't pick a class, without "_mp", the last
// one in hand
// fs_shotgun: comes with shotgun jump bots, and with routes that have such a jump
// fs_bounces: 1 turns bounces on (bg_bounces), 0 leaves them alone
// fs_rocketjump: the same for rocket jumps (bg_rocketJump)
// fs_collision: 0 lets players go through each other, 1 leaves that alone
// (bg_playerCollision and bg_playerEjection)
// fs_respawn: 1 makes going back a new spawn, 0 only moves the player, who then
// keeps the slowdown of the last jump or fall

#include freestyle\_fs_util;

init()
{
	setDvarIfUninitialized("fs_weapons", "rpg beretta_tactical");
	setDvarIfUninitialized("fs_shotgun", "spas12");
	setDvarIfUninitialized("fs_bounces", 1);
	if(getDvarInt("fs_bounces") == 1)
		setDvar("bg_bounces", 1);

	setDvarIfUninitialized("fs_rocketjump", 1);
	if(getDvarInt("fs_rocketjump") == 1)
		setDvar("bg_rocketJump", 1);

	setDvarIfUninitialized("fs_collision", 0);
	if(getDvarInt("fs_collision") == 0)
	{
		setDvar("bg_playerCollision", 0);
		setDvar("bg_playerEjection", 0);
	}

	setDvarIfUninitialized("fs_respawn", 1);

	// Nothing ends the map.
	setDvar("scr_" + level.gametype + "_timelimit", 0);
	setDvar("scr_" + level.gametype + "_scorelimit", 0);
	setDvar("scr_" + level.gametype + "_numlives", 0);

	// Nor does anyone wait for it to start. The game reads these after init().
	level.gameTweaks["playerwaittime"].value = 0;
	level.gameTweaks["matchstarttime"].value = 0;

	level.fsGameAllies = level.allies;
	level.fsGameAxis = level.axis;
	level.fsGameAutoassign = level.autoassign;
	level.allies = ::joinAllies;
	level.axis = ::joinAxis;
	level.autoassign = ::joinAny;

	level.fsWeapons = strTok(getDvar("fs_weapons"), " ");
	for(i = 0; i < level.fsWeapons.size; i++)
		level.fsWeapons[i] = level.fsWeapons[i] + "_mp";

	level.fsShotgun = getDvar("fs_shotgun") + "_mp";

	precacheMenu("fs");
	precacheMenu("fs_bots");
	precacheMenu("fs_class");
	precacheMenu("fs_rec");
	precacheMenu("fs_options");

	level.fsGameDamage = level.callbackPlayerDamage;
	level.callbackPlayerDamage = ::onPlayerDamage;

	freestyle\_fs_class::init();
	freestyle\_fs_rules::init();
	freestyle\_fs_bots::init();
	freestyle\_fs_ghost::init();
	freestyle\_fs_path::init();
	freestyle\_fs_routes::init();
	freestyle\_fs_map::init();
	freestyle\_fs_fly::init();
	freestyle\_fs_keys::init();

	level thread onPlayerConnect();
}

// Whoever picks a team spawns right away instead of picking a class first. They
// can do that from the menu. The bots spawn themselves.
joinAllies()
{
	self [[level.fsGameAllies]]();
	if(self.pers["team"] == "allies")
		self skipClass();
}

joinAxis()
{
	self [[level.fsGameAxis]]();
	if(self.pers["team"] == "axis")
		self skipClass();
}

joinAny()
{
	self [[level.fsGameAutoassign]]();
	self skipClass();
}

skipClass()
{
	// This closes the class menu, which the game has just opened.
	if(!isDefined(self.fsBot))
		self maps\mp\gametypes\_menus::bypassClassChoice();
}

onPlayerConnect()
{
	for(;;)
	{
		level waittill("connected", player);

		// No killstreaks for knifing bots. The game sets it after init().
		level.killstreakRewards = 0;

		if(player freestyle\_fs_bots::connected())
			continue;

		player freestyle\_fs_routes::setupPlayer();
		player freestyle\_fs_flow::setupPlayer();
		player freestyle\_fs_keys::setupPlayer();
		player.fsClass = "";
		player.fsKit = "";
		player freestyle\_fs_routes::loadOptions();
		player freestyle\_fs_class::refresh();
		player freestyle\_fs_rules::setupPlayer();
		player thread onMenuResponse();
		player thread watchKey("fs_key1", "+actionslot 1");
		player thread watchKey("fs_key2", "+actionslot 2");
		player thread watchKey("fs_key3", "+actionslot 3");
		player thread watchKey("fs_key4", "+actionslot 4");
		player thread onChangedKit();
		player thread onPlayerSpawned();
		player thread freestyle\_fs_routes::watchSpectate();
		level thread freestyle\_fs_routes::watchLeave(player);

		// The game's default. Other mods turn lunges off with it.
		player setClientDvar("aim_automelee_range", 128);
	}
}

onMenuResponse()
{
	self endon("disconnect");

	for(;;)
	{
		self waittill("menuresponse", menu, response);
		if(freestyle\_fs_rules::isAnswer(response))
			self freestyle\_fs_rules::answer(response);
		else if(menu == "fs" || menu == "fs_rec" || menu == "fs_bots" || menu == "fs_class" || menu == "fs_options")
			self freestyle\_fs_routes::menu(response);
		else if(menu == "fs_map")
			self freestyle\_fs_map::menu(response);
	}
}

watchKey(key, command)
{
	self endon("disconnect");

	self notifyOnPlayerCommand(key, command);

	for(;;)
	{
		self waittill(key);
		if(!isAlive(self))
			continue;

		if(key == "fs_key3" && freestyle\_fs_class::hasSecondBarrel(self getCurrentWeapon()))
			continue;

		// These keys don't get here while the map menu is open.
		self freestyle\_fs_fly::stop();

		if(key == "fs_key2")
			self freestyle\_fs_routes::toCheckpoint();
		else if(key == "fs_key3")
			self freestyle\_fs_routes::savePlace();
		else if(key == "fs_key4")
			self freestyle\_fs_routes::retry();
		else if(self freestyle\_fs_routes::recording())
			self freestyle\_fs_routes::pause();
		else
			self openPopupMenu("fs");
	}
}

onPlayerSpawned()
{
	self endon("disconnect");

	for(;;)
	{
		self waittill("spawned_player");
		self freestyle\_fs_routes::createHud();
		self freestyle\_fs_keys::createHud();
		self freestyle\_fs_flow::startOver();
		self.fsKit = "";
		self.fsWeapons = undefined;
		self freestyle\_fs_class::refresh();
		self thread loadout();
		self thread track();
		self thread freestyle\_fs_routes::afterSpawn();

		if(!isDefined(self.fsWelcomed))
		{
			self.fsWelcomed = true;

			// The options menu can be the first one they open.
			self freestyle\_fs_routes::updateDvars();
			self iPrintlnBold("^2Freestyle^7   [{+actionslot 1}] menu   [{+actionslot 4}] back to the start");
		}
	}
}

// Everything that has to look at the player every frame.
track()
{
	self endon("disconnect");
	self endon("death");
	self endon("joined_spectators");
	level endon("game_ended");

	for(;;)
	{
		if(!self freestyle\_fs_fly::flying())
		{
			self freestyle\_fs_rules::update();
			self freestyle\_fs_routes::update();
			self freestyle\_fs_flow::update();
			self freestyle\_fs_keys::update();
		}
		wait 0.05;
	}
}

// Weapons

// The game gives the class with every spawn, and when a player changes it early
// in a life.
onChangedKit()
{
	self endon("disconnect");

	for(;;)
	{
		self waittill("changed_kit");
		if(!isDefined(self.fsGiving))
			self thread loadout();
	}
}

loadout()
{
	self notify("fs_loadout");
	self endon("fs_loadout");
	self endon("disconnect");
	self endon("death");
	self endon("joined_spectators");

	// After the game has given the class.
	wait 0.05;

	self arm(false);

	// It never runs out.
	for(;;)
	{
		weapon = self getCurrentWeapon();
		if(has(self.fsWeapons, weapon))
			self giveMaxAmmo(weapon);
		if(self.fs.state == "off" || self.fs.state == "done")
			self freestyle\_fs_class::refill();
		wait 1;
	}
}

has(list, item)
{
	for(i = 0; i < list.size; i++)
	{
		if(list[i] == item)
			return true;
	}
	return false;
}

// What the player should have now: those of the class or the usual ones, what the
// route needs, and the shotgun with a shotgun jump bot of their own.
neededWeapons()
{
	needed = level.fsWeapons;
	if(self.fsKit != "")
		needed = self.fsKitWeapons;

	shotgun = self freestyle\_fs_bots::ownsJumpBot();
	route = self.fs.route;
	if(isDefined(route))
	{
		if(has(route.moves, "shotgun"))
			shotgun = true;
		if(self.fsKit == "" && has(route.moves, "rpg") && !has(needed, "rpg_mp"))
			needed[needed.size] = "rpg_mp";
		if(self.fsKit == "" && has(route.moves, "knife") && !has(needed, "beretta_tactical_mp"))
			needed[needed.size] = "beretta_tactical_mp";
	}

	for(i = 0; i < needed.size; i++)
	{
		if(weaponClass(needed[i]) == "spread")
			shotgun = false;
	}
	if(shotgun)
		needed[needed.size] = level.fsShotgun;
	return needed;
}

// Gives the class and the weapons the player should have now. A respawn has taken
// everything the game gave with the last one.
arm(respawned)
{
	kit = self freestyle\_fs_class::wanted();
	if(kit != "")
	{
		self freestyle\_fs_class::give(kit);
		self.fsKitWeapons = [];
		self.fsKitWeapons[0] = self.primaryWeapon;
		if(self.secondaryWeapon != "none")
			self.fsKitWeapons[1] = self.secondaryWeapon;
		self.fsWeapons = self.fsKitWeapons;
	}
	else
	{
		// Back to what every life begins with, for how fast they walk.
		if(self.fsKit != "" || respawned)
			self freestyle\_fs_class::giveClass("class0");

		self maps\mp\_utility::_clearPerks();
		self maps\mp\perks\_perks::givePerk("specialty_marathon");
		self maps\mp\perks\_perks::givePerk("specialty_fastreload");
		self maps\mp\perks\_perks::givePerk("specialty_extendedmelee");

		self takeAllWeapons();
		self.fsWeapons = [];
	}
	self.fsKit = kit;

	// The class has night vision on the key of our menu.
	self maps\mp\_utility::_setActionSlot(1, "");
	self updateWeapons();
}

// Puts the player somewhere. The game slows players down for up to two seconds
// after a jump or a fall, and still does so when a script has moved them. Only a
// new spawn ends that.
place(origin, angles, velocity, stance)
{
	// Before the first loadout() they have only just spawned.
	if(getDvarInt("fs_respawn") == 0 || !isAlive(self) || !isDefined(self.fsWeapons))
	{
		self setVelocity((0, 0, 0));
		self setOrigin(origin);
		self setPlayerAngles(angles);
		self setVelocity(velocity);
		return;
	}

	// They keep what is in their hands and in the magazines.
	weapon = self getCurrentWeapon();
	clips = [];
	for(i = 0; i < self.fsWeapons.size; i++)
		clips[self.fsWeapons[i]] = self getWeaponAmmoClip(self.fsWeapons[i]);

	// A spawn lets them walk for 100 ms, so they are put back after it. Each of the
	// three flips the flag that tells the others this is a jump, not a glide, so
	// it has to be an odd number of them.
	self setOrigin(origin);
	self spawn(origin, angles);
	self setOrigin(origin);
	self setStance(stance);
	self setVelocity(velocity);

	self.fsWeapons = [];
	self arm(true);
	for(i = 0; i < self.fsWeapons.size; i++)
	{
		name = self.fsWeapons[i];
		self giveMaxAmmo(name);
		if(isDefined(clips[name]))
			self setWeaponAmmoClip(name, clips[name]);
	}
	if(has(self.fsWeapons, weapon))
		self setSpawnWeapon(weapon);
}

updateWeapons()
{
	// Before the first loadout() there is nothing to change.
	if(!isAlive(self) || !isDefined(self.fsWeapons))
		return;

	if(self freestyle\_fs_class::wanted() != self.fsKit)
	{
		self thread loadout();
		return;
	}

	needed = self neededWeapons();
	for(i = 0; i < self.fsWeapons.size; i++)
	{
		if(!has(needed, self.fsWeapons[i]))
			self takeWeapon(self.fsWeapons[i]);
	}
	for(i = 0; i < needed.size; i++)
	{
		if(!has(self.fsWeapons, needed[i]))
		{
			self giveWeapon(needed[i]);
			self giveMaxAmmo(needed[i]);
		}
	}

	hand = level.fsWeapons[level.fsWeapons.size - 1];
	if(self.fsKit != "")
		hand = self.fsKitWeapons[0];
	if(self.fsWeapons.size == 0)
		self setSpawnWeapon(hand);
	if(!has(needed, self getCurrentWeapon()))
		self switchToWeapon(hand);
	self.fsWeapons = needed;
}

// Damage

// Players can't hurt each other, and nothing they do to themselves kills them.
// Only the map (falling out of it) and the suicide command do.
onPlayerDamage(eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime)
{
	if(sMeansOfDeath == "MOD_FALLING")
		return;
	if(self freestyle\_fs_fly::flying() && sMeansOfDeath != "MOD_SUICIDE")
		return;

	player = isDefined(eAttacker) && isPlayer(eAttacker) && !(eAttacker isBot());

	if(self isBot())
	{
		if(self.fsBot.jump)
		{
			if(player && isAlive(eAttacker))
				eAttacker sharedDamage(eInflictor, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime);
			return;
		}

		if(player && sMeansOfDeath == "MOD_MELEE")
			eAttacker freestyle\_fs_flow::move("knife");
	}
	else if(player && sMeansOfDeath != "MOD_SUICIDE")
	{
		if(eAttacker != self)
			return;

		if(isSubStr(sMeansOfDeath, "MOD_PROJECTILE") || isSubStr(sMeansOfDeath, "MOD_EXPLOSIVE"))
			self freestyle\_fs_flow::pushed("rpg");

		self.health = self.maxhealth;
		if(iDamage >= self.maxhealth)
			iDamage = self.maxhealth - 1;
	}

	self [[level.fsGameDamage]](eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime);

	if(player && eAttacker == self && isAlive(self) && sMeansOfDeath != "MOD_SUICIDE")
		self.health = self.maxhealth;
}

// What the game does to a player who hits a teammate with friendly fire on
// "shared" (scr_team_fftype 3): half of the damage comes back, with the push
// in the direction of the shot. That push is the shotgun jump. Only the health
// is given back, so it can't kill.
sharedDamage(eInflictor, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime)
{
	iDamage = int(iDamage * 0.5);
	if(iDamage < 1)
		iDamage = 1;
	if(iDamage >= self.maxhealth)
		iDamage = self.maxhealth - 1;

	if(!isDefined(vDir))
		iDFlags |= level.iDFLAGS_NO_KNOCKBACK;

	if(weaponClass(sWeapon) == "spread" && sMeansOfDeath != "MOD_MELEE")
		self freestyle\_fs_flow::pushed("shotgun");

	self.health = self.maxhealth;
	self.friendlydamage = true;
	self finishPlayerDamage(eInflictor, self, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, psOffsetTime, 0);
	self.friendlydamage = undefined;
	if(isAlive(self))
		self.health = self.maxhealth;
}
