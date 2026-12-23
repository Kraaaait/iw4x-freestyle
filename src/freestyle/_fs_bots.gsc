// Freestyle for IW4x.
//
// Bots that stand still where a player puts them. An enemy bot is there to
// lunge at and comes back when it dies. A shotgun jump bot is on the player's
// team and can't be hurt: who shoots it gets the push (see _fs_main).
//
// Each one is a test client and takes a player slot. What a bot is stands in
// bot.fsBot: origin, yaw, jump, team, the owner, their guid (which stays the
// same when they reconnect) and, for the bots of a route, the route.
//
// fs_bots_max: how many bots a map can have

#include freestyle\_fs_util;

init()
{
	setDvarIfUninitialized("fs_bots_max", 10);
	level.fsAimRange = 5000;
	precacheHeadIcon("waypoint_defend");
}

getBots()
{
	bots = [];
	for(i = 0; i < level.players.size; i++)
	{
		if(level.players[i] isBot())
			bots[bots.size] = level.players[i];
	}
	return bots;
}

ownsJumpBot()
{
	guid = self getGuid();
	bots = getBots();
	for(i = 0; i < bots.size; i++)
	{
		if(bots[i].fsBot.jump && bots[i].fsBot.guid == guid)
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
	if(getBots().size >= getDvarInt("fs_bots_max"))
	{
		self iPrintln("There are ^1" + getBots().size + "^7 bots already");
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
	bot = addTestClient();
	if(!isDefined(bot))
	{
		self iPrintln("The server is ^1full");
		return undefined;
	}

	data = spawnStruct();
	data.origin = origin;
	data.yaw = yaw;
	data.jump = jump;
	data.guid = self getGuid();

	own = "allies";
	other = "axis";
	if(self.pers["team"] == "axis")
	{
		own = "axis";
		other = "allies";
	}
	data.team = other;
	if(jump)
		data.team = own;

	data.owner = self;

	bot.fsBot = data;
	return bot;
}

removeAimed()
{
	ent = self aim(true)["entity"];
	if(isDefined(ent) && ent isBot())
	{
		kick(ent getEntityNumber());
		self iPrintln("Bot ^1removed");
	}
	else
		self iPrintln("No bot at the crosshair");
}

// The bot itself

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
	level thread armOwner(self.fsBot);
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

unmark(bot, mark, data)
{
	bot waittill("disconnect");
	setDvar(mark, "");
	armOwner(data);
}

// The shotgun comes and goes with the bot.
armOwner(data)
{
	// The list of players changes a bit later.
	wait 0.1;
	if(data.jump && isDefined(data.owner))
		data.owner freestyle\_fs_main::updateWeapons();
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
