// Freestyle for IW4x.
//
// Bots that stand still where a player puts them. An enemy bot is there to
// lunge at and comes back when it dies. A shotgun jump bot is on the player's
// team and can't be hurt: who shoots it gets the push (see _fs_main).
//
// They take no player slots. A bot is three things in the same place: a body
// to look at, a box that players run into (the collision of a care package,
// standing up) and a hidden care package that notices shots and knives. The game
// also lunges at such a box when it has aim assist, like at a player.
// Without care packages in the map a bot is a test client, which does take a
// slot.
//
// level.fsBots has them all: origin, yaw, jump, the owner, their guid (which
// stays the same when they reconnect), for the bots of a route the route, and
// client for a test client, which has the bot in client.fsBot.
//
// fs_bots_max: how many bots a map can have

#include freestyle\_fs_util;

init()
{
	setDvarIfUninitialized("fs_bots_max", 10);
	level.fsAimRange = 5000;
	// The middle of the box, and where its long side stands.
	level.fsBotMiddle = 40;
	level.fsBotHealth = 100;
	level.fsBotAnims["idle"] = "pb_stand_alert";
	level.fsBotAnims["down"] = "pb_stand_death_neckdeath";
	level.fsBots = [];

	precacheHeadIcon("waypoint_defend");
	precacheShader("waypoint_defend");
	precacheModel("tag_origin");
	precacheModel("com_plasticcase_friendly");
	precacheMpAnim(level.fsBotAnims["idle"]);
	precacheMpAnim(level.fsBotAnims["down"]);
}

ownsJumpBot()
{
	guid = self getGuid();
	for(i = 0; i < level.fsBots.size; i++)
	{
		if(level.fsBots[i].jump && level.fsBots[i].guid == guid)
			return true;
	}
	return false;
}

// Placing and removing

aim(hitPlayers)
{
	eye = self getEye();
	end = eye + scale(anglesToForward(self getPlayerAngles()), level.fsAimRange);
	return bulletTrace(eye, end, hitPlayers, self);
}

// Where a bot would stand at the crosshair, or undefined.
aimedPlace()
{
	trace = self aim(false);
	if(trace["fraction"] >= 1)
		return undefined;

	// Half a player away from a wall, a bit above a floor.
	out = 17;
	if(trace["normal"][2] > 0.7)
		out = 8;
	from = trace["position"] + scale(trace["normal"], out);

	ground = playerPhysicsTrace(from, from - (0, 0, 200));
	fallen = from[2] - ground[2];

	// It doesn't move at all inside something, and all the way over a hole.
	if(fallen < 0.5 || fallen > 199)
		return undefined;
	return ground;
}

place(jump)
{
	if(level.fsBots.size >= getDvarInt("fs_bots_max"))
	{
		self iPrintln("There are ^1" + level.fsBots.size + "^7 bots already");
		return;
	}

	origin = self aimedPlace();
	if(!isDefined(origin))
	{
		self iPrintln("A bot can't stand ^1there");
		return;
	}

	for(i = 0; i < level.players.size; i++)
	{
		if(isAlive(level.players[i]) && distance(level.players[i].origin, origin) < 40)
		{
			self iPrintln("Someone is ^1in the way");
			return;
		}
	}
	for(i = 0; i < level.fsBots.size; i++)
	{
		if(distance(level.fsBots[i].origin, origin) < 40)
		{
			self iPrintln("A bot is ^1in the way");
			return;
		}
	}

	// It looks at the player.
	bot = self add(origin, vectorToAngles(self.origin - origin)[1], jump);
	if(!isDefined(bot))
		return;

	if(jump)
		self iPrintln("Shotgun jump bot ^2placed");
	else
		self iPrintln("Enemy bot ^2placed");
}

add(origin, yaw, jump)
{
	bot = spawnStruct();
	bot.origin = origin;
	bot.yaw = yaw;
	bot.jump = jump;
	bot.guid = self getGuid();
	bot.owner = self;

	if(isDefined(level.airDropCrateCollision))
		self build(bot);
	else if(!(self addClient(bot)))
	{
		self iPrintln("The server is ^1full");
		return undefined;
	}

	level.fsBots[level.fsBots.size] = bot;
	if(jump)
		self freestyle\_fs_main::updateWeapons();
	return bot;
}

remove(bot)
{
	if(!has(bot))
		return;

	bots = [];
	for(i = 0; i < level.fsBots.size; i++)
	{
		if(level.fsBots[i] != bot)
			bots[bots.size] = level.fsBots[i];
	}
	level.fsBots = bots;

	if(isDefined(bot.team))
	{
		if(isDefined(bot.client))
			kick(bot.client getEntityNumber());
	}
	else
	{
		bot notify("fs_bot_gone");
		if(isDefined(bot.box))
			bot.box delete();
		bot.target delete();
		bot.body delete();
		if(isDefined(bot.icon))
			bot.icon destroy();
	}

	// The shotgun comes and goes with the bot.
	if(bot.jump && isDefined(bot.owner))
		bot.owner freestyle\_fs_main::updateWeapons();
}

has(bot)
{
	for(i = 0; i < level.fsBots.size; i++)
	{
		if(level.fsBots[i] == bot)
			return true;
	}
	return false;
}

removeAimed()
{
	ent = self aim(true)["entity"];
	if(isDefined(ent))
	{
		for(i = 0; i < level.fsBots.size; i++)
		{
			bot = level.fsBots[i];
			if((isDefined(bot.target) && bot.target == ent) || (isDefined(bot.client) && bot.client == ent))
			{
				remove(bot);
				self iPrintln("Bot ^1removed");
				return;
			}
		}
	}
	self iPrintln("No bot at the crosshair");
}

// The bot without a slot

build(bot)
{
	// Looks like who placed it.
	bot.body = spawn("script_model", bot.origin);
	bot.body.angles = (0, bot.yaw, 0);
	bot.body setModel(self.model);
	if(isDefined(self.headModel))
		bot.body attach(self.headModel, "", true);
	bot.body notSolid();
	bot.body scriptModelPlayAnim(level.fsBotAnims["idle"]);

	// Players don't get this one, or it would be in the way of the lunge on
	// their side. Shots and knives only count on the server.
	bot.target = spawn("script_model", middleOf(bot));
	bot.target.angles = (90, bot.yaw, 0);
	bot.target setModel("com_plasticcase_friendly");
	bot.target hide();

	bot standUp();
	if(bot.jump)
		bot showIcon();
	bot thread watchDamage();
}

middleOf(bot)
{
	return bot.origin + (0, 0, level.fsBotMiddle);
}

standUp()
{
	self.box = spawn("script_model", middleOf(self));
	self.box setModel("tag_origin");
	self.box.angles = (90, self.yaw, 0);
	self.box cloneBrushmodelToScriptmodel(level.airDropCrateCollision);
	if(!self.jump)
		self.box enableAimAssist();

	self.target.health = 999999;
	self.target setCanDamage(true);
	self.health = level.fsBotHealth;
}

// Over its head, so that it isn't taken for an enemy.
showIcon()
{
	icon = newHudElem();
	icon.x = self.origin[0];
	icon.y = self.origin[1];
	icon.z = self.origin[2] + 85;
	icon.alpha = 0.85;
	icon.archived = false;
	icon setShader("waypoint_defend", 10, 10);
	icon setWaypoint(true, true, false);
	self.icon = icon;
}

// All pellets of a shot come in the same frame, but only the first one gets
// here. What the target has lost tells how many there were.
watchDamage()
{
	self endon("fs_bot_gone");

	for(;;)
	{
		before = self.target.health;
		self.target waittill("damage", damage, attacker, dir, point, means);
		total = before - self.target.health;
		self.target.health = 999999;

		if(damage < 1 || !isDefined(attacker) || !isPlayer(attacker) || !isAlive(attacker) || attacker isBot())
			continue;
		if(attacker freestyle\_fs_fly::flying())
			continue;

		if(self.jump)
			attacker pushBack(damage, total, dir, point, means);
		else if(self hurt(attacker, total, means))
		{
			self fallDown();
			self standUp();
		}
	}
}

// A shotgun jump: what each pellet does to who shoots a teammate.
pushBack(damage, total, dir, point, means)
{
	pellets = int(total / damage + 0.5);
	if(pellets < 1)
		pellets = 1;

	weapon = self getCurrentWeapon();
	for(i = 0; i < pellets && isAlive(self); i++)
		self freestyle\_fs_main::sharedDamage(self, damage, 0, means, weapon, point, dir, "none", 0);
}

// Tells whether that was too much for it.
hurt(attacker, damage, means)
{
	attacker maps\mp\gametypes\_damagefeedback::updateDamageFeedback("");
	if(means == "MOD_MELEE")
	{
		attacker freestyle\_fs_flow::move("knife");
		return true;
	}

	self.health -= damage;
	return self.health <= 0;
}

// It is gone for as long as a player who gets killed, and until nobody would
// get stuck in it.
fallDown()
{
	self.target setCanDamage(false);
	self.box delete();
	self.body scriptModelPlayAnim(level.fsBotAnims["down"]);
	wait 1.5;

	while(self someoneThere())
		wait 0.1;
	self.body scriptModelPlayAnim(level.fsBotAnims["idle"]);
}

someoneThere()
{
	for(i = 0; i < level.players.size; i++)
	{
		player = level.players[i];
		if(isAlive(player) && distance2D(player.origin, self.origin) < 45 && player.origin[2] < self.origin[2] + 75 && player.origin[2] > self.origin[2] - 75)
			return true;
	}
	return false;
}

// The bot that is a test client

addClient(bot)
{
	client = addTestClient();
	if(!isDefined(client))
		return false;

	own = "allies";
	other = "axis";
	if(self.pers["team"] == "axis")
	{
		own = "axis";
		other = "allies";
	}
	bot.team = other;
	if(bot.jump)
		bot.team = own;

	bot.client = client;
	client.fsBot = bot;
	return true;
}

// Called on everyone who connects. True for a bot of ours.
connected()
{
	// Test clients stay when a map restarts, but what they were is gone. The
	// dvar tells them from the bots of others.
	mark = "fs_bot_" + self getEntityNumber();
	if(!(self isBot()))
	{
		if(getDvar(mark) != "1" || !(self isTestClient()))
			return false;

		setDvar(mark, "");
		self thread kickSoon();
		return true;
	}

	setDvar(mark, "1");
	level thread unmark(self, mark, self.fsBot);
	self thread onSpawned();
	self thread onDeath();
	self thread join();
	return true;
}

kickSoon()
{
	self endon("disconnect");
	wait 0.05;
	kick(self getEntityNumber());
}

// It can also leave when someone else kicks it.
unmark(client, mark, bot)
{
	client waittill("disconnect");
	setDvar(mark, "");
	bot.client = undefined;
	remove(bot);
}

join()
{
	self endon("disconnect");

	// The game puts everyone who connects somewhere first.
	while(!isDefined(self.pers["team"]))
		wait 0.05;
	wait 0.05;

	if(self.fsBot.team == "axis")
		self [[level.axis]]();
	else
		self [[level.allies]]();
	wait 0.05;

	self notify("menuresponse", game["menu_changeclass"], "class0");
}

onSpawned()
{
	self endon("disconnect");

	for(;;)
	{
		self waittill("spawned_player");
		self thread stand();
	}
}

stand()
{
	self endon("disconnect");
	self endon("death");

	data = self.fsBot;
	self setOrigin(data.origin);
	self setPlayerAngles((0, data.yaw, 0));

	// A test client walks around and shoots without these.
	self botStop();
	self botAngles(0, data.yaw, 0);

	if(data.jump)
	{
		self.headicon = "waypoint_defend";
		self.headiconteam = "none";
	}

	// Back to its place when something pushed it.
	for(;;)
	{
		wait 0.25;
		if(distance(self.origin, data.origin) > 8)
		{
			self setVelocity((0, 0, 0));
			self setOrigin(data.origin);
		}
	}
}

onDeath()
{
	self endon("disconnect");

	for(;;)
	{
		self waittill("death");

		// The game looks at these 1.5 seconds after the death. Without a killcam
		// it respawns right away.
		wait 1;
		self.cancelKillcam = true;
		self.pers["cur_death_streak"] = 0;
	}
}
