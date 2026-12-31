// Freestyle for IW4x.
//
// Routes. A route is the run of the player who recorded it: it starts where
// they stood, goes through the checkpoints they set and ends where they
// finished. Without checkpoints any way to the finish counts. The bots its
// author had placed belong to it and come back for whoever races it.
//
// The clock starts when the player leaves the start, in between two frames if
// need be, and stops at the finish the same way. The finish only counts after
// all checkpoints, in their order, and only for who stays up there: a moment
// after they touched it they have to stand at its height, or jump on from it.
//
// Players can go back to their last checkpoint, with the direction and the speed
// they had there. The clock keeps running, and every time is kept with how often
// that happened. But the path of a run, for the line and the ghost, only has the
// sections that worked. The same goes for its moves and its frame rate.
//
// The class of the author is part of the route, and so is their com_maxfps: see
// _fs_class.gsc and _fs_rules.gsc.
//
// The author time is that of the recording. Faster runs don't change it.
//
// Each route is a file in the mod's folder, scriptdata/freestyle/
// <map>_<number>.txt, with its ten best times and the best run for the ghost.
// Those are the server's own. The official ones, which can come with the mod, are
// in freestyle/official/. Nothing changes those files: the times of this server
// are in freestyle/official_times/, so a newer mod can bring newer routes.
// The game can't read tokens of more than 1023 characters, so a run takes many
// lines. Places are in tenths of a unit. Only the runs of routes that someone is
// on stay in memory, and packed like in the file: scripts can't hold much.
//
// fs_record: who can record routes, 0 nobody, 1 the host, 2 everyone

#include freestyle\_fs_util;

init()
{
	setDvarIfUninitialized("fs_record", 2);

	level.fsStartRadius = 24;
	level.fsGateRadius = 100;
	level.fsFinishRadius = 60;
	// How far from the height of the finish still counts, how long after they
	// landed the game looks, and how long they have to land.
	level.fsFinishHeight = 40;
	level.fsFinishStay = 200;
	level.fsFinishLand = 600;
	level.fsMaxRoutes = 32;
	level.fsMaxGates = 30;
	// How long the path of a run can take, and how long its clock can run.
	level.fsMaxTime = 180000;
	level.fsMaxClock = 3600000;
	level.fsMaxBots = 6;

	precacheShader("waypoint_target");
	precacheString(&"Checkpoints: &&1");
	precacheString(&"Respawns: &&1");
	precacheString(&"x&&1");

	level.fsRoutes = [];
	readRoutes("official");
	readRoutes("server");
}

readRoutes(list)
{
	for(i = 1; i <= level.fsMaxRoutes; i++)
	{
		route = readRoute(list, i);
		if(isDefined(route))
			level.fsRoutes[level.fsRoutes.size] = route;
	}
}

setupPlayer()
{
	self.fs = spawnStruct();
	// off, ready and run for a race, armed and record for a recording
	self.fs.state = "off";
	self.fs.ghost = true;
	self.fs.line = true;
	self.fs.opacity = 80;
	self.fs.clean = true;

	// Which routes the menus are about: official, server or mine
	self.fs.list = "server";
	if(self listOf("official").size > 0)
		self.fs.list = "official";
}

// Files

fileOf(route)
{
	return nameOf(route.list, route.id) + ".txt";
}

nameOf(list, id)
{
	folder = "freestyle/";
	if(list == "official")
		folder = "freestyle/official/";
	return folder + getDvar("mapname") + "_" + id;
}

// Where the times and the best run are.
timesFileOf(route)
{
	if(route.list == "official")
		return "freestyle/official_times/" + getDvar("mapname") + "_" + route.id + ".txt";
	return fileOf(route);
}

// 12.34 as "123", which int() can read again.
packNumber(n)
{
	if(n < 0)
		return "" + int(n * 10 - 0.5);
	return "" + int(n * 10 + 0.5);
}

packPlace(origin, yaw)
{
	return packNumber(origin[0]) + " " + packNumber(origin[1]) + " " + packNumber(origin[2]) + " " + packNumber(yaw);
}

unpackPlace(tokens, i)
{
	place = spawnStruct();
	place.origin = (int(tokens[i]) / 10, int(tokens[i + 1]) / 10, int(tokens[i + 2]) / 10);
	place.yaw = int(tokens[i + 3]) / 10;
	return place;
}

writeRoute(file, route)
{
	nl = "\n";

	text = "freestyle|1" + nl;
	text += "author|" + route.guid + "|" + route.author + "|" + route.authorTime + "|" + route.authorRespawns + nl;
	text += "start|" + packPlace(route.start.origin, route.start.yaw) + " " + packNumber(route.start.pitch) + nl;
	text += "finish|" + packPlace(route.finish, 0) + nl;
	for(i = 0; i < route.gates.size; i++)
		text += "gate|" + packPlace(route.gates[i], 0) + nl;
	for(i = 0; i < route.bots.size; i++)
		text += "bot|" + packPlace(route.bots[i].origin, route.bots[i].yaw) + " " + route.bots[i].jump + nl;
	for(i = 0; i < route.times.size; i++)
		text += "time|" + route.times[i].ms + "|" + route.times[i].guid + "|" + route.times[i].name + "|" + route.times[i].respawns + nl;
	if(route.kit != "")
		text += "class|" + route.kit + nl;
	if(isDefined(route.frameTime))
		text += "frame|" + route.frameTime + nl;
	if(route.movesKnown)
		text += "moves|" + joinMoves(route.moves) + nl;
	text += "splits|" + joinSplits(route.splits) + nl;
	fileWrite(file, text, "write");

	for(i = 0; i < route.run.size; i++)
		fileWrite(file, "run|" + route.run[i] + nl, "append");
}

joinMoves(moves)
{
	if(moves.size == 0)
		return "none";
	text = "";
	for(i = 0; i < moves.size; i++)
		text += moves[i] + " ";
	return text;
}

// The run that made the route, once a faster one has replaced it in the route's
// own file. The line in the map stays that one.
lineFileOf(route)
{
	return nameOf(route.list, route.id) + "_line.txt";
}

keepLine(route)
{
	if(isDefined(route.line))
		return;

	route.line = route.run;

	// The official file still has it.
	if(route.list != "official")
		writeLine(route);
}

writeLine(route)
{
	file = lineFileOf(route);
	fileWrite(file, "freestyle line|1\n", "write");
	for(i = 0; i < route.line.size; i++)
		fileWrite(file, "run|" + route.line[i] + "\n", "append");
}

loadRuns(route)
{
	route.run = readRun(fileOf(route));
	route.line = undefined;
	if(fileExists(lineFileOf(route)))
	{
		line = readRun(lineFileOf(route));
		if(line.size > 0)
			route.line = line;
	}

	if(!route.beaten)
		return;

	best = readRun(timesFileOf(route));
	if(best.size == 0)
		return;
	if(!isDefined(route.line))
		route.line = route.run;
	route.run = best;
}

// The run that the line shows, without keeping it.
readLine(route)
{
	if(fileExists(lineFileOf(route)))
	{
		line = readRun(lineFileOf(route));
		if(line.size > 0)
			return line;
	}
	if(fileExists(fileOf(route)))
		return readRun(fileOf(route));
	return [];
}

removeFiles(route)
{
	removeFile(fileOf(route));
	removeFile(lineFileOf(route));
	removeFile(timesFileOf(route));
}

removeFile(file)
{
	if(fileExists(file))
		fileRemove(file);
}

packRun(frames)
{
	run = [];
	for(i = 0; i < frames.size; i += 25)
	{
		text = "";
		for(j = i; j < i + 25 && j < frames.size; j++)
			text += packPlace(frames[j].origin, frames[j].yaw) + " ";
		run[run.size] = text;
	}
	return run;
}

readRun(file)
{
	run = [];
	text = fileRead(file);
	if(!isDefined(text))
		return run;

	lines = strTok(text, "\r\n");
	for(i = 0; i < lines.size; i++)
	{
		if(isSubStr(lines[i], "run|"))
			run[run.size] = getSubStr(lines[i], 4);
	}
	return run;
}

joinSplits(splits)
{
	text = "";
	for(i = 0; i < splits.size; i++)
		text += splits[i] + " ";
	return text;
}

readRoute(list, id)
{
	route = readRouteFile(nameOf(list, id) + ".txt");
	if(!isDefined(route))
		return undefined;

	route.list = list;
	route.id = id;
	// Whether the best run is in the file with the times, not in the route's own.
	route.beaten = false;
	if(!isDefined(route.authorTime))
		route.authorTime = oldAuthorTime(route);
	if(list != "official")
		return route;

	// The times of this server, unless the route has changed since.
	mine = readRouteFile(timesFileOf(route));
	if(!isDefined(mine) || !sameRoute(route, mine))
		return route;

	if(mine.times[0].ms < route.times[0].ms)
	{
		route.beaten = true;
		route.splits = mine.splits;
	}
	for(i = 0; i < mine.times.size; i++)
		addTime(route, mine.times[i]);
	return route;
}

// Routes from before there was an author time in the file. As long as nobody was
// faster the best time is the author's. Else the run of the recording is still
// there, with a place every tenth of a second, and it tells about the same.
oldAuthorTime(route)
{
	if(!fileExists(lineFileOf(route)))
		return route.times[0].ms;

	line = readRun(lineFileOf(route));
	frames = [];
	for(i = 0; i < line.size; i++)
	{
		tokens = strTok(line[i], " ");
		for(j = 0; j + 3 < tokens.size; j += 4)
		{
			frame = unpackPlace(tokens, j);
			frame.time = frames.size * 100;
			frames[frames.size] = frame;
		}
	}

	// The last place is the first one in the circle.
	last = lastOutside(frames, frames.size - 2, route.finish, level.fsFinishRadius);
	if(last < 0)
		return route.times[0].ms;

	ms = arrival(frames, last, route.finish, level.fsFinishRadius);
	if(ms < route.times[0].ms)
		return route.times[0].ms;
	return ms;
}

sameRoute(a, b)
{
	if(a.gates.size != b.gates.size || distance(a.start.origin, b.start.origin) > 1 || distance(a.finish, b.finish) > 1)
		return false;

	for(i = 0; i < a.gates.size; i++)
	{
		if(distance(a.gates[i], b.gates[i]) > 1)
			return false;
	}
	return true;
}

readRouteFile(file)
{
	if(!fileExists(file))
		return undefined;

	text = fileRead(file);
	if(!isDefined(text))
		return undefined;

	route = spawnStruct();
	route.authorRespawns = 0;
	route.gates = [];
	route.bots = [];
	route.times = [];
	route.splits = [];
	route.kit = "";
	route.movesKnown = true;

	lines = strTok(text, "\r\n");
	for(i = 0; i < lines.size; i++)
	{
		parts = strTok(lines[i], "|");
		if(parts.size < 2)
			continue;
		if(parts[0] == "run")
			break;
		tokens = strTok(parts[1], " ");

		switch(parts[0])
		{
			case "author":
				if(parts.size < 3)
					break;
				route.guid = parts[1];
				route.author = parts[2];
				if(parts.size > 3)
					route.authorTime = int(parts[3]);
				if(parts.size > 4)
					route.authorRespawns = int(parts[4]);
				break;
			case "start":
				if(tokens.size < 5)
					break;
				route.start = unpackPlace(tokens, 0);
				route.start.pitch = int(tokens[4]) / 10;
				break;
			case "finish":
				if(tokens.size >= 4)
					route.finish = unpackPlace(tokens, 0).origin;
				break;
			case "gate":
				if(tokens.size >= 4)
					route.gates[route.gates.size] = unpackPlace(tokens, 0).origin;
				break;
			case "bot":
				if(tokens.size < 5)
					break;
				bot = unpackPlace(tokens, 0);
				bot.jump = int(tokens[4]);
				route.bots[route.bots.size] = bot;
				break;
			case "time":
				if(parts.size < 4)
					break;
				time = newTime(int(parts[1]), parts[2], parts[3], 0);
				if(parts.size > 4)
					time.respawns = int(parts[4]);
				route.times[route.times.size] = time;
				break;
			case "class":
				if(freestyle\_fs_class::valid(parts[1]))
					route.kit = parts[1];
				else
					logPrint("freestyle: " + file + " has a class that this game doesn't know\n");
				break;
			case "frame":
				if(int(parts[1]) >= 1)
					route.frameTime = int(parts[1]);
				break;
			case "moves":
				// Long falls were a move once.
				route.moves = [];
				for(j = 0; j < tokens.size; j++)
				{
					if(tokens[j] != "drop")
						route.moves[route.moves.size] = tokens[j];
				}
				break;
			case "splits":
				for(j = 0; j < tokens.size; j++)
					route.splits[j] = int(tokens[j]);
				break;
		}
	}

	if(!isDefined(route.guid) || !isDefined(route.start) || !isDefined(route.finish) || route.times.size == 0)
	{
		logPrint("freestyle: " + file + " is damaged\n");
		return undefined;
	}

	// Routes from before there were moves in the file.
	if(!isDefined(route.moves))
	{
		route.moves = [];
		route.movesKnown = false;
		for(i = 0; i < route.bots.size; i++)
		{
			if(route.bots[i].jump)
				route.moves[0] = "shotgun";
		}
	}
	return route;
}

// Times

newTime(ms, guid, name, respawns)
{
	time = spawnStruct();
	time.ms = ms;
	time.guid = guid;
	time.name = name;
	time.respawns = respawns;
	return time;
}

// Puts a time in the list, which has one for each player, the best first.
addTime(route, time)
{
	list = [];
	added = false;
	for(i = 0; i < route.times.size; i++)
	{
		other = route.times[i];
		if(!added && time.ms < other.ms)
		{
			list[list.size] = time;
			added = true;
		}
		if(other.guid != time.guid)
			list[list.size] = other;
		else if(!added)
			return false;
	}
	if(!added)
		list[list.size] = time;

	route.times = [];
	for(i = 0; i < list.size && i < 10; i++)
		route.times[i] = list[i];
	return true;
}

bestOf(route, guid)
{
	for(i = 0; i < route.times.size; i++)
	{
		if(route.times[i].guid == guid)
			return route.times[i];
	}
	return undefined;
}

beatAuthor(route, guid)
{
	time = bestOf(route, guid);
	return isDefined(time) && time.ms < route.authorTime;
}

// ", 2 respawns", or nothing without any.
respawnsText(respawns)
{
	if(respawns == 0)
		return "";
	if(respawns == 1)
		return ", 1 respawn";
	return ", " + respawns + " respawns";
}

// Milliseconds as "1:02.345".
timeText(ms)
{
	minutes = int(ms / 60000);
	ms -= minutes * 60000;
	seconds = int(ms / 1000);
	ms -= seconds * 1000;

	text = "";
	if(minutes > 0)
	{
		text = minutes + ":";
		if(seconds < 10)
			text += "0";
	}
	text += seconds + ".";
	if(ms < 100)
		text += "0";
	if(ms < 10)
		text += "0";
	return text + ms;
}

// Menu

// The routes of a list for this player, as many as the map has numbers for.
listOf(list)
{
	routes = [];
	for(i = 0; i < level.fsRoutes.size && routes.size < level.fsMaxRoutes; i++)
	{
		if(self inList(level.fsRoutes[i], list))
			routes[routes.size] = level.fsRoutes[i];
	}
	return routes;
}

inList(route, list)
{
	if(list == "mine")
		return route.guid == self getGuid();
	return route.list == list;
}

exists(route)
{
	for(i = 0; i < level.fsRoutes.size; i++)
	{
		if(level.fsRoutes[i] == route)
			return true;
	}
	return false;
}

// The route that the menus are about, or the first one of the list.
selected()
{
	route = self.fs.selected;
	if(isDefined(route) && exists(route) && self inList(route, self.fs.list))
		return route;
	return self listOf(self.fs.list)[0];
}

// Its number in the list, as on the map.
numberOf(route)
{
	routes = self listOf(self.fs.list);
	for(i = 0; i < routes.size; i++)
	{
		if(routes[i] == route)
			return i + 1;
	}
	return 0;
}

// Makes a route the one that the menus are about.
select(route)
{
	self.fs.selected = route;
	self updateDvars();
}

mayRecord()
{
	switch(getDvarInt("fs_record"))
	{
		case 1:
			return self isHost();
		case 2:
			return true;
	}
	return false;
}

menu(response)
{
	if(getSubStr(response, 0, 7) == "opacity")
	{
		// The slider has it already, setting it again would pull at it.
		self setOpacity(int(getSubStr(response, 7)));
		return;
	}

	switch(response)
	{
		case "map":
			self freestyle\_fs_map::open();
			break;
		case "resume":
			self resume();
			break;
		case "save":
			self save();
			break;
		case "again":
			if(self recording())
				self retry();
			break;
		case "discard":
			if(self recording())
				self cancel("Recording ^1discarded");
			break;
		case "gate":
			if(!isDefined(self.fs.paused))
			{
				self unpause();
				self savePlace();
				break;
			}
			// They stood on the ground when the clock stopped.
			self resume();
			self addGate();
			break;
		case "bots":
			self openPopupMenu("fs_bots");
			break;
		case "classes":
			self openPopupMenu("fs_class");
			break;
		case "options":
			self openPopupMenu("fs_options");
			break;
		case "race":
			if(!self canStart())
				break;
			route = self selected();
			if(isDefined(route))
				self race(route);
			else
				self iPrintln("There is no route in this list yet, ^2record^7 one");
			break;
		case "leave":
			self leave();
			break;
		case "class":
			if(self canStart())
				self freestyle\_fs_class::pick();
			break;
		case "usual":
			if(self canStart())
				self freestyle\_fs_class::use("");
			break;
		case "record":
			if(!self canStart())
				break;
			if(self mayRecord())
				self arm();
			else
				self iPrintln("You ^1can't^7 record routes on this server");
			break;
		case "jumpbot":
			if(!self canStart())
				break;
			self freestyle\_fs_bots::place(true);
			break;
		case "enemybot":
			if(self canStart())
				self freestyle\_fs_bots::place(false);
			break;
		case "removebot":
			self freestyle\_fs_bots::removeAimed();
			break;
		case "spot":
			self savePlace();
			break;
		case "ghost":
			self.fs.ghost = !self.fs.ghost;
			if(!self.fs.ghost)
				self freestyle\_fs_ghost::stop();
			else if(self.fs.state == "ready")
				self freestyle\_fs_ghost::ready(self.fs.route.run);
			self saveOptions();
			break;
		case "line":
			self.fs.line = !self.fs.line;
			if(isDefined(self.fs.route))
				freestyle\_fs_path::refresh(self.fs.route);
			self saveOptions();
			break;
		case "keys":
			self freestyle\_fs_keys::toggle();
			self saveOptions();
			break;
		case "meter":
			self freestyle\_fs_keys::toggleGraph();
			self saveOptions();
			break;
		case "clean":
			self.fs.clean = !self.fs.clean;
			self saveOptions();
			break;
	}

	self updateDvars();
}

canStart()
{
	if(!isAlive(self) || self.sessionstate != "playing" || game["state"] == "postgame")
		return false;
	return true;
}

// What a player chose in the options stays, on this server.
optionsFile()
{
	return "freestyle/players/" + self getGuid() + ".txt";
}

saveOptions()
{
	class = self.fsClass;
	if(class == "")
		class = "usual";
	fileWrite(self optionsFile(), "options|" + self.fs.ghost + " " + self.fs.line + " " + self.fsKeys.on + " " + class + " " + self.fs.clean + " " + self.fsKeys.graph + " " + self.fs.opacity + "\n", "write");
}

// From the slider in the options, which has more steps than there are effects.
setOpacity(percent)
{
	if(!isOpacity(percent) || percent == self.fs.opacity)
		return;
	self.fs.opacity = percent;
	self saveOptions();
}

isOpacity(percent)
{
	return percent >= 10 && percent <= 100 && percent % 10 == 0;
}

loadOptions()
{
	if(!fileExists(self optionsFile()))
		return;

	text = fileRead(self optionsFile());
	if(!isDefined(text))
		return;
	parts = strTok(text, "|\r\n");
	if(parts.size < 2)
		return;
	tokens = strTok(parts[1], " ");
	if(tokens.size < 3)
		return;

	self.fs.ghost = int(tokens[0]) == 1;
	self.fs.line = int(tokens[1]) == 1;
	self.fsKeys.on = int(tokens[2]) == 1;
	if(tokens.size > 3 && isDefined(level.classMap[tokens[3]]))
		self.fsClass = tokens[3];
	if(tokens.size > 5)
	{
		self.fs.clean = int(tokens[4]) == 1;
		self.fsKeys.graph = int(tokens[5]) == 1;
	}
	if(tokens.size > 6 && isOpacity(int(tokens[6])))
		self.fs.opacity = int(tokens[6]);
}

updateDvars()
{
	name = "^1none yet";
	best = "-";
	mine = "-";
	author = "-";
	moves = "-";

	route = self selected();
	if(isDefined(route))
	{
		name = "^2" + self numberOf(route) + "/" + self listOf(self.fs.list).size + "^7 by " + route.author;
		best = "^2" + timeText(route.times[0].ms) + "^7 " + route.times[0].name + respawnsText(route.times[0].respawns);
		time = bestOf(route, self getGuid());
		if(isDefined(time))
			mine = "^2" + timeText(time.ms) + "^7" + respawnsText(time.respawns);
		author = "^2" + timeText(route.authorTime) + "^7 " + route.author + respawnsText(route.authorRespawns);
		moves = movesText(route.moves);
		if(isDefined(route.frameTime))
			author += ", ^3" + freestyle\_fs_rules::fpsText(route.frameTime) + " fps";
	}

	self setClientDvars("ui_fs_route", name, "ui_fs_best", best, "ui_fs_mine", mine, "ui_fs_author", author, "ui_fs_moves", moves);
	self setClientDvars("ui_fs_ghost", int(self.fs.ghost), "ui_fs_line", int(self.fs.line), "ui_fs_keys", int(self.fsKeys.on));

	meter = "simple";
	if(self.fsKeys.graph)
		meter = "graph";
	self setClientDvars("ui_fs_clean", int(self.fs.clean), "ui_fs_meter", meter, "ui_fs_opacity", self.fs.opacity, "ui_fs_racing", int(isDefined(self.fs.route)));
}

movesText(moves)
{
	text = "";
	for(i = 0; i < moves.size; i++)
	{
		if(moves[i] == "none")
			break;

		name = moves[i];
		switch(moves[i])
		{
			case "rpg":
				name = "rocket jump";
				break;
			case "shotgun":
				name = "shotgun jump";
				break;
			case "knife":
				name = "lunge";
				break;
		}
		if(text != "")
			text += ", ";
		text += name;
	}
	if(text == "")
		return "running";
	return text;
}

// Whether the player may delete a route. Only the host decides about official ones.
mayDelete(route)
{
	if(self isHost())
		return true;
	return route.list != "official" && route.guid == self getGuid();
}

deleteRoute(route)
{
	for(i = 0; i < level.players.size; i++)
	{
		player = level.players[i];
		if(isDefined(player.fs) && isDefined(player.fs.route) && player.fs.route == route)
			player leave();
	}

	list = [];
	for(i = 0; i < level.fsRoutes.size; i++)
	{
		if(level.fsRoutes[i] != route)
			list[list.size] = level.fsRoutes[i];
	}
	level.fsRoutes = list;
	removeFiles(route);
}

// Makes a route official, or one of the server's own again, with its times. Those
// who are on it stay on it. Tells whether there was a number for it.
putInList(route, list)
{
	id = freeId(list);
	if(!isDefined(id))
		return false;

	if(!isDefined(route.run))
		loadRuns(route);

	old = spawnStruct();
	old.list = route.list;
	old.id = route.id;

	route.list = list;
	route.id = id;
	route.beaten = false;
	removeFiles(route);
	writeRoute(fileOf(route), route);
	if(isDefined(route.line))
		writeLine(route);
	removeFiles(old);

	if(!inUse(route))
	{
		route.run = undefined;
		route.line = undefined;
	}
	return true;
}

// Racing

race(route)
{
	self freestyle\_fs_ghost::stop();
	if(!isDefined(self.fs.route) || self.fs.route != route)
	{
		self leave();
		self.fs.route = route;
	}
	if(!isDefined(route.run))
		loadRuns(route);

	freestyle\_fs_path::reveal(route);
	self freestyle\_fs_main::updateWeapons();
	self addRouteBots(route);
	self toStart(route.start);
	self.fs.state = "ready";
	self freestyle\_fs_rules::ready();
	self showState();
	if(self.fs.ghost)
		self freestyle\_fs_ghost::ready(route.run);
}

toStart(start)
{
	self freestyle\_fs_fly::stop();
	self freestyle\_fs_main::place(start.origin, (start.pitch, start.yaw, 0), (0, 0, 0), self getStance());
	self.fs.previous = undefined;
	self unpause();
	self freestyle\_fs_class::refill();
	self freestyle\_fs_flow::startOver();
}

// Back to the start of the route or the recording, or to the practice spot.
retry()
{
	if(!isAlive(self))
		return;

	switch(self.fs.state)
	{
		case "ready":
		case "run":
		case "done":
			self race(self.fs.route);
			return;
		case "armed":
		case "record":
			self toStart(self.fs.start);
			self.fs.state = "armed";
			self showState();
			return;
	}

	if(isDefined(self.fs.spot))
		self toStart(self.fs.spot);
	else
		self iPrintln("Nowhere to go back to yet, [{+actionslot 3}] sets a practice spot");
}

// What it takes to go on from here later.
hereAsMark()
{
	f = self.fs;
	mark = spawnStruct();
	mark.origin = self.origin;
	mark.angles = self getPlayerAngles();

	// On the ground they go on from a stand, as the speed alone would only make
	// them slide.
	mark.velocity = (0, 0, 0);
	if(!self isOnGround())
		mark.velocity = self getVelocity();
	mark.stance = self getStance();
	mark.frames = f.frames.size;
	mark.moves = f.moves;
	mark.fastest = self.fsRules.fastest;
	mark.why = self.fsRules.why;
	mark.grenades = self freestyle\_fs_class::grenades();
	return mark;
}

toCheckpoint()
{
	f = self.fs;
	if((f.state != "run" && f.state != "record") || !isDefined(f.mark))
	{
		self retry();
		return;
	}

	mark = f.mark;
	f.respawns++;
	self unpause();

	// Cuts the section that didn't work, but not the time it took.
	frames = [];
	for(i = 0; i < mark.frames; i++)
		frames[i] = f.frames[i];
	last = mark.frames - 1;
	if(distance(frames[last].origin, mark.origin) > 1)
	{
		last++;
		frames[last] = spawnStruct();
		frames[last].origin = mark.origin;
		frames[last].yaw = angle180(mark.angles[1]);
	}
	frames[last].time = getTime() - f.startTime;
	f.frames = frames;
	self goOnFrom(mark);
}

goOnFrom(mark)
{
	f = self.fs;
	f.frameTime = getTime();
	f.moves = mark.moves;
	self.fsRules.fastest = mark.fastest;
	self.fsRules.why = mark.why;
	self freestyle\_fs_rules::ask();

	f.landing = undefined;
	f.gateLanding = undefined;
	f.previous = undefined;
	self freestyle\_fs_main::place(mark.origin, mark.angles, mark.velocity, mark.stance);
	self freestyle\_fs_class::setGrenades(mark.grenades);
	self freestyle\_fs_flow::startOver();
	self showState();
}

// Stops a run or a recording. The player stays on the route.
cancel(why)
{
	self unpause();
	switch(self.fs.state)
	{
		case "run":
		case "ready":
			self freestyle\_fs_ghost::stop();
			self.fs.state = "done";
			break;
		case "armed":
		case "record":
			self.fs.state = "off";
			break;
		default:
			return;
	}
	self showState();
	if(isDefined(why))
		self iPrintln(why);
}

leave()
{
	self freestyle\_fs_ghost::stop();
	self unpause();
	self.fs.state = "off";
	self.fs.route = undefined;
	self showState();
	cleanUp();
	self freestyle\_fs_main::updateWeapons();
}

// Spectators don't play a route, so its bots don't have to wait for them.
watchSpectate()
{
	self endon("disconnect");

	for(;;)
	{
		self waittill("joined_spectators");
		if(!isDefined(self.fs.route))
			continue;
		self cancel(undefined);
		self leave();
	}
}

watchLeave(player)
{
	player waittill("disconnect");
	wait 0.1;
	cleanUp();
}

// A death ends the run, the route starts over with the next life.
afterSpawn()
{
	self endon("disconnect");
	self endon("death");

	if(self.fs.state == "armed" || self.fs.state == "record")
		self cancel("The recording ended with your death");

	// After the class and the weapons.
	wait 0.1;
	if(isDefined(self.fs.route) || isDefined(self.fs.spot))
		self retry();
	else
		self showState();
}

// The bots of a route, unless they are there already.
addRouteBots(route)
{
	for(i = 0; i < route.bots.size; i++)
	{
		spot = route.bots[i];

		there = false;
		for(j = 0; j < level.fsBots.size; j++)
		{
			if(distance(level.fsBots[j].origin, spot.origin) < 8 && level.fsBots[j].jump == spot.jump)
				there = true;
		}
		if(there)
			continue;

		bot = self freestyle\_fs_bots::add(spot.origin, spot.yaw, spot.jump);
		if(!isDefined(bot))
			return;
		bot.route = route;
		// Not one of the player's own.
		bot.guid = "route";
	}
}

// The bots, runs and effects of routes that nobody is on.
cleanUp()
{
	for(i = 0; i < level.fsRoutes.size; i++)
	{
		if(inUse(level.fsRoutes[i]))
		{
			freestyle\_fs_path::refresh(level.fsRoutes[i]);
			continue;
		}
		level.fsRoutes[i].run = undefined;
		level.fsRoutes[i].line = undefined;
		freestyle\_fs_path::remove(level.fsRoutes[i]);
	}

	bots = level.fsBots;
	for(i = 0; i < bots.size; i++)
	{
		if(isDefined(bots[i].route) && !inUse(bots[i].route))
			freestyle\_fs_bots::remove(bots[i]);
	}
}

inUse(route)
{
	for(i = 0; i < level.players.size; i++)
	{
		player = level.players[i];
		if(isDefined(player.fs) && isDefined(player.fs.route) && player.fs.route == route)
			return true;
	}
	return false;
}

// Recording

arm()
{
	self leave();
	self.fs.start = self hereAsStart();
	self.fs.previous = undefined;
	self.fs.state = "armed";
	self showState();
	self iPrintlnBold("Recording starts when you ^2move");
	self iPrintlnBold("[{+actionslot 3}] checkpoint   [{+actionslot 2}] back to it");
	self iPrintlnBold("[{+actionslot 1}] finish   [{+actionslot 4}] start over");
}

recording()
{
	return self.fs.state == "armed" || self.fs.state == "record";
}

// Opens the menu to finish with. The clock stops as soon as the player is on the
// ground, and the recording goes on from there if they close the menu.
pause()
{
	self.fs.pausing = true;
	if(self.fs.state == "record" && self isOnGround())
		self hold();
	self openPopupMenu("fs_rec");
}

hold()
{
	f = self.fs;
	if(isDefined(f.paused))
		return;
	self addFrame();
	f.paused = self hereAsMark();
	f.paused.time = getTime() - f.startTime;
	self showState();
}

unpause()
{
	self.fs.pausing = undefined;
	self.fs.paused = undefined;
}

resume()
{
	f = self.fs;
	mark = f.paused;
	self unpause();
	if(!isDefined(mark))
		return;
	f.startTime = getTime() - mark.time;
	self goOnFrom(mark);
}

// A checkpoint of the recording, or the practice spot.
savePlace()
{
	if(!self canStart())
		return;

	switch(self.fs.state)
	{
		case "record":
			if(self isOnGround())
				self addGate();
			else
				self iPrintln("Stand on the ^1ground^7 to set a checkpoint");
			return;
		case "armed":
			self iPrintln("Move first, the recording hasn't started yet");
			return;
	}
	if(isDefined(self.fs.route))
	{
		self iPrintln("Leave the route to set a practice spot");
		return;
	}
	self.fs.spot = self hereAsStart();
	self iPrintln("Practice spot ^2set^7, [{+actionslot 4}] takes you back");
}

hereAsStart()
{
	angles = self getPlayerAngles();
	start = spawnStruct();
	start.origin = self.origin;
	start.yaw = angle180(angles[1]);
	start.pitch = angle180(angles[0]);
	return start;
}

// A move of the recording, which tells what weapons the route needs.
used(kind)
{
	if(self.fs.state == "record" && !freestyle\_fs_main::has(self.fs.moves, kind))
		self.fs.moves[self.fs.moves.size] = kind;
}

addGate()
{
	f = self.fs;
	if(f.gates.size > 0 && distance(f.gates[f.gates.size - 1], self.origin) < level.fsGateRadius)
	{
		self iPrintln("There is a checkpoint here already");
		return;
	}
	if(f.gates.size >= level.fsMaxGates)
	{
		self iPrintln("A route can't have more checkpoints");
		return;
	}

	f.gates[f.gates.size] = self.origin;
	self addFrame();
	f.splits[f.splits.size] = self gateTime();
	f.mark = self hereAsMark();
	self showGates();
	self playLocalSound("mouse_click");
}

// When the player came near the checkpoint they set, which is when it counts for
// the others.
gateTime()
{
	frames = self.fs.frames;
	last = lastOutside(frames, frames.size - 1, self.origin, level.fsGateRadius);
	if(last < 0)
		return 0;
	return arrival(frames, last, self.origin, level.fsGateRadius);
}

// The last frame that is not in the circle, or -1.
lastOutside(frames, i, center, radius)
{
	while(i >= 0 && distance(frames[i].origin, center) <= radius)
		i--;
	return i;
}

// When the way from frame i to the next gets in the circle.
arrival(frames, i, center, radius)
{
	enter = enterFraction(frames[i].origin, frames[i + 1].origin, center, radius);
	return int(frames[i].time + (frames[i + 1].time - frames[i].time) * enter);
}

// The recording ends where the player paused it, at the time they got there:
// waiting before the key doesn't count.
save()
{
	f = self.fs;
	if(!self recording())
		return;
	mark = f.paused;
	if(!isDefined(mark))
	{
		self unpause();
		if(f.state == "armed")
			self iPrintln("Move first, the recording hasn't started yet");
		else
			self iPrintln("Stand on the ^1ground^7 to finish");
		return;
	}

	// If it can't be saved, it goes on.
	self resume();

	finish = mark.origin;
	last = lastOutside(f.frames, f.frames.size - 1, finish, level.fsFinishRadius);

	if(last < 0)
	{
		self iPrintln("Move ^1further^7 from the start before you finish");
		return;
	}

	ms = arrival(f.frames, last, finish, level.fsFinishRadius);
	if(ms < 1000)
	{
		self iPrintln("A route has to take at least ^1a second");
		return;
	}

	id = freeId("server");
	if(!isDefined(id))
	{
		self iPrintln("The map is full: ^1" + level.fsMaxRoutes + "^7 routes");
		return;
	}

	route = spawnStruct();
	route.list = "server";
	route.id = id;
	route.beaten = false;
	route.guid = self getGuid();
	route.author = plainName(self.name);
	route.start = f.start;
	route.finish = finish;
	route.authorTime = ms;
	route.authorRespawns = f.respawns;
	route.moves = f.moves;
	route.movesKnown = true;
	route.kit = self.fsKit;
	route.frameTime = self.fsRules.fastest;
	route.gates = [];
	route.splits = [];
	for(i = 0; i < f.gates.size; i++)
	{
		// One set after getting to the finish would make every run miss it.
		if(f.splits[i] < ms)
		{
			route.gates[route.gates.size] = f.gates[i];
			route.splits[route.splits.size] = f.splits[i];
		}
	}
	frames = [];
	for(i = 0; i <= last + 1; i++)
		frames[i] = f.frames[i];
	route.run = packRun(frames);
	f.frames = undefined;
	route.times = [];
	route.times[0] = newTime(ms, route.guid, route.author, f.respawns);

	route.bots = [];
	bots = level.fsBots;
	for(i = 0; i < bots.size && route.bots.size < level.fsMaxBots; i++)
	{
		if(bots[i].guid == route.guid)
		{
			// They are the route's from now on, and leave with its last player.
			bots[i].route = route;
			bots[i].guid = "route";

			bot = spawnStruct();
			bot.origin = bots[i].origin;
			bot.yaw = bots[i].yaw;
			bot.jump = bots[i].jump;
			route.bots[route.bots.size] = bot;
		}
	}

	level.fsRoutes[level.fsRoutes.size] = route;
	removeFiles(route);
	writeRoute(fileOf(route), route);

	f.selected = route;
	if(f.list == "official")
		f.list = "server";
	f.route = route;
	f.state = "done";
	freestyle\_fs_path::reveal(route);
	self freestyle\_fs_main::updateWeapons();
	self showState();
	self updateDvars();
	self iPrintlnBold("Route saved: ^2" + timeText(ms) + "^7" + respawnsText(f.respawns));
	self iPrintlnBold("[{+actionslot 4}] race it");
}

freeId(list)
{
	for(id = 1; id <= level.fsMaxRoutes; id++)
	{
		used = false;
		for(i = 0; i < level.fsRoutes.size; i++)
		{
			if(level.fsRoutes[i].list == list && level.fsRoutes[i].id == id)
				used = true;
		}
		if(!used)
			return id;
	}
	return undefined;
}

// Every frame

// How far along a to b the distance to the center gets down to the radius.
enterFraction(a, b, center, radius)
{
	da = distance(a, center);
	db = distance(b, center);
	if(da <= radius || da == db)
		return 0;
	return clamp01((da - radius) / (da - db));
}

addFrame()
{
	f = self.fs;
	frame = spawnStruct();
	frame.origin = self.origin;
	frame.yaw = angle180(self getPlayerAngles()[1]);
	frame.time = getTime() - f.startTime;
	f.frames[f.frames.size] = frame;
	f.frameTime = getTime();
}

update()
{
	f = self.fs;
	if(f.state == "off" || f.state == "done")
		return;

	if(isDefined(f.paused))
		return;

	before = f.previous;
	f.previous = self.origin;
	if(!isDefined(before))
		return;

	if(f.state == "ready" || f.state == "armed")
	{
		self waitForStart(before);
		return;
	}

	if(distance(before, self.origin) > 300)
	{
		self cancel("A teleport ends a run");
		return;
	}

	// A frame is a tenth of a second.
	if(f.frames.size * 100 > level.fsMaxTime)
	{
		self cancel("Runs can't take more than ^1" + int(level.fsMaxTime / 60000) + "^7 minutes without respawns");
		return;
	}
	if(getTime() - f.startTime > level.fsMaxClock)
	{
		self cancel("Runs can't take more than ^1" + int(level.fsMaxClock / 60000) + "^7 minutes");
		return;
	}

	if(getTime() - f.frameTime >= 100)
		self addFrame();

	if(isDefined(f.pausing) && self isOnGround())
	{
		self hold();
		return;
	}

	if(f.state == "run")
	{
		self checkGate(before);
		self checkFinish(before);
	}
}

waitForStart(before)
{
	f = self.fs;
	start = f.start;
	if(f.state == "ready")
		start = f.route.start;

	db = distance(self.origin, start.origin);
	if(db <= level.fsStartRadius)
		return;

	// They left between the two frames.
	da = distance(before, start.origin);
	along = 0;
	if(db > da)
		along = clamp01((level.fsStartRadius - da) / (db - da));

	f.startTime = getTime() - 50 + int(50 * along);
	f.frames = [];
	f.gates = [];
	f.splits = [];
	f.moves = [];
	f.next = 0;
	f.mark = undefined;
	f.respawns = 0;
	f.landing = undefined;
	f.gateLanding = undefined;
	self addFrame();

	if(f.state == "armed")
		f.state = "record";
	else
	{
		f.state = "run";
		if(f.ghost)
			self thread freestyle\_fs_ghost::play(f.route.run);
	}
	self freestyle\_fs_rules::began();
	self showState();
}

// Like the finish, a checkpoint counts when the player stays up there, with the
// time of the touch.
checkGate(before)
{
	f = self.fs;
	if(isDefined(f.gateLanding))
	{
		self checkGateLanding();
		return;
	}

	i = f.next;
	if(i >= f.route.gates.size)
		return;
	gate = f.route.gates[i];
	if(distanceToWay(before, self.origin, gate) > level.fsGateRadius)
		return;

	enter = enterFraction(before, self.origin, gate, level.fsGateRadius);
	split = getTime() - f.startTime - 50 + int(50 * enter);

	// Older routes can have them in the air.
	if(!overGround(gate))
	{
		self passGate(split, self hereAsMark());
		return;
	}

	// Already falling past it.
	if(self.origin[2] < gate[2] - level.fsFinishHeight)
		return;

	f.gateLanding = spawnStruct();
	f.gateLanding.ms = split;
	f.gateLanding.time = getTime();
	self checkGateLanding();
}

checkGateLanding()
{
	f = self.fs;
	landing = f.gateLanding;
	switch(self landed(landing, f.route.gates[f.next]))
	{
		case "fell":
			f.gateLanding = undefined;
			self iPrintln("You ^1fell off^7 the checkpoint");
			return;
		case "gone":
			f.gateLanding = undefined;
			return;
		case "stood":
			f.gateLanding = undefined;
			self passGate(landing.ms, landing.mark);
			return;
	}

	// Where they go on from after a respawn is where they landed.
	if(!isDefined(landing.stood))
		landing.mark = undefined;
	else if(!isDefined(landing.mark))
		landing.mark = self hereAsMark();
}

passGate(split, mark)
{
	f = self.fs;
	i = f.next;
	f.splits[i] = split;
	f.next++;
	f.mark = mark;
	if(i == 0)
		self iPrintln("[{+actionslot 2}] takes you back to the last ^2checkpoint");
	if(isDefined(f.route.splits[i]))
		self showSplit(split - f.route.splits[i]);
	self showGates();
	self playLocalSound("mouse_click");
}

overGround(place)
{
	from = place + (0, 0, 8);
	ground = playerPhysicsTrace(from, place - (0, 0, level.fsFinishHeight));
	return ground[2] > place[2] - level.fsFinishHeight + 1;
}

// Whether a player who touched a place stays up there: "stood" if so, "fell" if
// not, "gone" when another touch has to come first, and "wait" until it's clear.
landed(landing, place)
{
	above = self.origin[2] - place[2];
	if(above < 0 - level.fsFinishHeight)
		return "fell";

	onGround = self isOnGround();
	if(onGround && above <= level.fsFinishHeight)
	{
		if(!isDefined(landing.stood))
			landing.stood = getTime();
	}
	else if(!onGround && self getVelocity()[2] <= 0)
	{
		// Over the edge, or not there yet.
		landing.stood = undefined;
	}

	if(!isDefined(landing.stood))
	{
		if(getTime() - landing.time > level.fsFinishLand)
			return "gone";
		return "wait";
	}
	if(getTime() - landing.stood < level.fsFinishStay)
		return "wait";
	return "stood";
}

checkFinish(before)
{
	f = self.fs;
	route = f.route;

	if(isDefined(f.landing))
	{
		self checkLanding();
		return;
	}

	if(distanceToWay(before, self.origin, route.finish) > level.fsFinishRadius)
		return;

	// Already falling past it.
	if(self.origin[2] < route.finish[2] - level.fsFinishHeight)
		return;

	// The start or the way there can be next to the finish.
	if(f.next < route.gates.size)
		return;
	if(route.gates.size == 0 && getTime() - f.startTime < route.times[0].ms * 0.3)
		return;

	enter = enterFraction(before, self.origin, route.finish, level.fsFinishRadius);
	self addFrame();

	f.landing = spawnStruct();
	f.landing.ms = getTime() - f.startTime - 50 + int(50 * enter);
	f.landing.time = getTime();
	f.landing.frames = f.frames.size;
	self checkLanding();
}

// They touched the finish. Whether they stay up there decides if it counts, but
// the time is that of the touch.
checkLanding()
{
	f = self.fs;
	landing = f.landing;
	switch(self landed(landing, f.route.finish))
	{
		case "fell":
			f.landing = undefined;
			self iPrintlnBold("You ^1fell off^7 the finish");
			return;
		case "gone":
			f.landing = undefined;
			return;
		case "wait":
			return;
	}

	// The ghost stops where they touched it.
	frames = [];
	for(i = 0; i < landing.frames; i++)
		frames[i] = f.frames[i];
	f.frames = frames;
	f.landing = undefined;
	self finished(f.route, landing.ms);
}

finished(route, ms)
{
	f = self.fs;
	f.state = "done";
	f.finishTime = ms;
	self freestyle\_fs_ghost::stop();
	self showState();

	respawns = respawnsText(f.respawns);
	why = self freestyle\_fs_rules::verdict(route);
	if(isDefined(why))
	{
		self iPrintlnBold("^3" + timeText(ms) + "^7 ^1doesn't count^7: " + why);
		return;
	}

	record = route.times[0];
	delta = ms - record.ms;
	guid = self getGuid();
	if(ms < route.authorTime && guid != route.guid && !beatAuthor(route, guid))
		self iPrintln("You beat the ^2author time^7 of " + timeText(route.authorTime));
	if(!addTime(route, newTime(ms, guid, plainName(self.name), f.respawns)))
	{
		self iPrintlnBold("^3" + timeText(ms) + "^7" + respawns + ", your best is ^2" + timeText(bestOf(route, guid).ms));
		return;
	}

	if(delta < 0)
	{
		// The ghost runs the new one, the line stays as it is.
		keepLine(route);
		route.run = packRun(f.frames);
		route.splits = f.splits;
		route.beaten = route.list == "official";
		iPrintln("^2" + self.name + "^7 has the record on ^2" + route.list + "^7 route ^2" + route.id + "^7: " + timeText(ms) + " (-" + timeText(0 - delta) + ")" + respawns);
		self iPrintlnBold("New record: ^2" + timeText(ms) + "^7" + respawns);
	}
	else
		self iPrintlnBold("Your new best: ^2" + timeText(ms) + "^7 (+" + timeText(delta) + ")" + respawns);

	// The best run too, even when only a time changed: it has to be in the file.
	writeRoute(timesFileOf(route), route);
	self updateDvars();
}

// HUD

hudElem(x, y, size)
{
	elem = newClientHudElem(self);
	elem.elemType = "font";
	elem.font = "default";
	elem.fontScale = size;
	elem.alignX = "center";
	elem.alignY = "middle";
	elem.horzAlign = "center";
	elem.vertAlign = "bottom";
	elem.x = x;
	elem.y = y;
	elem.hidewheninmenu = false;
	elem.archived = false;
	return elem;
}

createHud()
{
	if(isDefined(self.fsHud))
		return;

	hud = [];
	hud["state"] = self hudElem(0, -118, 1.3);
	hud["state"].color = (0.4, 0.8, 1);
	hud["time"] = self hudElem(0, -100, 2);
	hud["gates"] = self hudElem(0, -82, 1.3);
	hud["gates"].label = &"Checkpoints: &&1";
	hud["respawns"] = self hudElem(0, -134, 1.3);
	hud["respawns"].label = &"Respawns: &&1";
	hud["respawns"].alpha = 0;
	hud["split"] = self hudElem(60, -100, 1.4);
	hud["split"].alpha = 0;

	hud["flow"] = self hudElem(200, -118, 1.3);
	hud["flow"].color = (0.4, 0.8, 1);
	hud["flow"] setText("Flow");
	hud["points"] = self hudElem(200, -100, 2);
	hud["multiplier"] = self hudElem(200, -82, 1.4);
	hud["multiplier"].label = &"x&&1";
	hud["move"] = self hudElem(200, -66, 1.3);
	hud["move"].color = (0.6, 1, 0.6);
	hud["flow"].alpha = 0;
	hud["points"].alpha = 0;
	hud["multiplier"].alpha = 0;
	hud["move"].alpha = 0;

	hud["way"] = newClientHudElem(self);
	hud["way"].alpha = 0;
	hud["way"].archived = false;
	hud["way"] setShader("waypoint_target", 8, 8);
	hud["way"] setWaypoint(true, true);

	self.fsHud = hud;
}

showState()
{
	hud = self.fsHud;
	if(!isDefined(hud))
		return;

	hud["time"].alpha = 1;
	hud["state"].alpha = 1;
	hud["respawns"].alpha = 0;
	if((self.fs.state == "run" || self.fs.state == "record") && self.fs.respawns > 0)
	{
		hud["respawns"].alpha = 1;
		hud["respawns"] setValue(self.fs.respawns);
	}
	switch(self.fs.state)
	{
		case "off":
			hud["time"].alpha = 0;
			hud["state"].alpha = 0;
			break;
		case "ready":
			hud["state"] setText("Go when you are ready");
			hud["time"] setValue(0);
			break;
		case "armed":
			hud["state"] setText("Ready to record");
			hud["time"] setValue(0);
			break;
		case "run":
			hud["state"] setText("Race");
			if(isDefined(self.fsRules.why))
				hud["state"] setText("Race, ^1doesn't count");
			hud["time"] setTenthsTimerUp(self startedAt());
			break;
		case "record":
			if(isDefined(self.fs.paused))
			{
				hud["state"] setText("Recording paused");
				hud["time"] setValue(int(self.fs.paused.time / 100) / 10);
				break;
			}
			hud["state"] setText("Recording   [{+actionslot 3}] checkpoint   [{+actionslot 1}] finish");
			hud["time"] setTenthsTimerUp(self startedAt());
			break;
		case "done":
			hud["state"] setText("[{+actionslot 4}] Start again");
			if(isDefined(self.fs.finishTime))
				hud["time"] setValue(self.fs.finishTime / 1000);
			else
				hud["time"].alpha = 0;
			self.fs.finishTime = undefined;
			break;
	}
	self showGates();
}

// For timers that count up: when they started, in seconds from now.
startedAt()
{
	return (self.fs.startTime - getTime()) / 1000;
}

showGates()
{
	hud = self.fsHud;
	if(!isDefined(hud))
		return;

	f = self.fs;
	hud["gates"].alpha = 0;
	hud["way"].alpha = 0;

	if(f.state == "record")
	{
		hud["gates"].alpha = 1;
		hud["gates"] setValue(f.gates.size);
		return;
	}

	if(f.state != "ready" && f.state != "run")
		return;

	next = 0;
	if(f.state == "run")
		next = f.next;

	left = f.route.gates.size - next;
	target = f.route.finish;
	hud["way"].color = (0.4, 1, 0.4);
	if(left > 0)
	{
		target = f.route.gates[next];
		hud["way"].color = (1, 0.8, 0.3);
		hud["gates"].alpha = 1;
		hud["gates"] setValue(left);
	}

	hud["way"].x = target[0];
	hud["way"].y = target[1];
	hud["way"].z = target[2] + 40;
	hud["way"].alpha = 0.8;
}

// How far behind (red) or ahead (green) of the best run, in seconds.
showSplit(ms)
{
	hud = self.fsHud;
	if(!isDefined(hud))
		return;

	hud["split"].color = (1, 0.4, 0.4);
	if(ms < 0)
		hud["split"].color = (0.4, 1, 0.4);
	hud["split"] setValue(ms / 1000);
	hud["split"].alpha = 1;
	hud["split"] fadeOverTime(2);
	hud["split"].alpha = 0;
}
