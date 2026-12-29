// Freestyle for IW4x.
//
// What shows a route in the map: a circle on the ground where it starts and
// where it ends, and a line along the run that made the route. Only who is on
// the route sees it, and who turned the line off only sees the circles.
//
// The line is one trail of our own (see mod.ff). An invisible model runs the
// route with it, and by the time the start of its trail fades, the next one
// comes past to draw it again.

#include freestyle\_fs_util;

init()
{
	// The circles of Domination, silver to start and gold to finish.
	level.fsFx = [];
	level.fsFx["start"] = loadfx("misc/ui_flagbase_silver");
	level.fsFx["finish"] = loadfx("misc/ui_flagbase_gold");

	// The same line, in finer and in longer steps. An effect can't change how see
	// through it is, so there is one for every opacity.
	for(percent = 10; percent <= 100; percent += 10)
	{
		level.fsFx["line" + percent] = loadfx("freestyle/line_" + percent);
		level.fsFx["line_long" + percent] = loadfx("freestyle/line_long_" + percent);
	}

	// How many seconds the effects stay, as the make.py of mod.ff has it.
	level.fsLineLife = 12;
	precacheModel("tag_origin");
}

reveal(route)
{
	if(isDefined(route.path))
	{
		refresh(route);
		return;
	}

	path = spawnStruct();
	path.circles = [];
	route.path = path;

	path.circles[0] = circle("start", route.start.origin);
	path.circles[1] = circle("finish", route.finish);
	refresh(route);
	level thread planLine(route, path);
}

remove(route)
{
	path = route.path;
	if(!isDefined(path))
		return;

	path notify("gone");
	for(i = 0; i < level.players.size; i++)
		level.players[i] dropLine(path);
	deleteAll(path.circles);
	route.path = undefined;
}

deleteAll(ents)
{
	for(i = 0; i < ents.size; i++)
	{
		if(isDefined(ents[i]))
			ents[i] delete();
	}
}

// Someone came to the route or left it, or turned the line on or off.
refresh(route)
{
	if(!isDefined(route.path))
		return;

	showOnly(route.path.circles, viewers(route));
	level notify("fs_line_viewers");
}

viewers(route)
{
	found = [];
	for(i = 0; i < level.players.size; i++)
	{
		player = level.players[i];
		if(isDefined(player.fs) && isDefined(player.fs.route) && player.fs.route == route)
			found[found.size] = player;
	}
	return found;
}

showOnly(ents, players)
{
	for(i = 0; i < ents.size; i++)
	{
		ents[i] hide();
		for(j = 0; j < players.size; j++)
			ents[i] showToPlayer(players[j]);
	}
}

circle(name, origin)
{
	// On the ground, if there is any below.
	from = origin + (0, 0, 8);
	ground = playerPhysicsTrace(from, from - (0, 0, 300));
	if(from[2] - ground[2] < 299)
		origin = ground;

	up = vectorToAngles((0, 0, 1));
	ent = spawnFx(level.fsFx[name], origin + (0, 0, 1), anglesToForward(up), anglesToRight(up));
	triggerFx(ent);
	return ent;
}

// The line

planLine(route, path)
{
	path endon("gone");

	run = route.run;
	if(isDefined(route.line))
		run = route.line;
	places = smoothed(evenly(placesOf(run), 8));
	if(places.size < 3)
		return;

	// The game has 2048 trail points for everything. Runs that would need too
	// many get a coarser line, and the longest a streak that runs along them.
	units = places.size * 8;
	path.fx = "line";
	if(units > 3000)
		path.fx = "line_long";

	if(units > 9600)
	{
		path.steps = stepsOf(places, 6);
		path.part = path.steps.size;
		path.every = max(level.fsLineLife, path.part * 0.05);
	}
	else
	{
		// The model needs short steps to keep the line smooth. What it can't draw
		// before the start fades, another one draws at the same time.
		path.steps = stepsOf(places, 2);
		parts = int(path.steps.size / 220) + 1;
		path.part = int(path.steps.size / parts) + 1;
		path.every = level.fsLineLife - 0.1;
	}

	for(;;)
	{
		for(i = 0; i < level.players.size; i++)
		{
			player = level.players[i];
			if(!player sees(route))
				player dropLine(path);
			else if(!player hasLine(path))
				player thread keepLine(path);
		}
		level waittill("fs_line_viewers");
	}
}

sees(route)
{
	return isDefined(self.fs) && isDefined(self.fs.route) && self.fs.route == route && self.fs.line;
}

hasLine(path)
{
	return isDefined(self.fsLineOf) && self.fsLineOf == path;
}

// What is there already fades by itself.
dropLine(path)
{
	if(!self hasLine(path))
		return;

	self.fsLineOf = undefined;
	self notify("fs_line_drop");
}

// Draws the line for one player, again and again.
keepLine(path)
{
	self endon("disconnect");
	self endon("fs_line_drop");

	self.fsLineOf = path;
	early = false;
	for(;;)
	{
		// Models that still draw another one stop.
		opacity = self.fs.opacity;
		self.fsLineOpacity = opacity;
		for(i = 0; i < path.steps.size - 1; i += path.part)
			level thread drawLine(path, i, self, opacity);

		// A new opacity doesn't wait for the line to fade. But only once in a while,
		// as both lines are there until the old one is gone.
		drawn = getTime();
		early = !early && self otherOpacity(opacity, path.every);
		if(!early)
			wait max(0.05, path.every - (getTime() - drawn) / 1000);
	}
}

// Whether the player picks another opacity within so many seconds, and stays
// with it for a second.
otherOpacity(opacity, seconds)
{
	from = getTime();
	last = opacity;
	same = 0;
	while(getTime() - from < seconds * 1000 - 150)
	{
		wait 0.1;
		same += 0.1;
		if(self.fs.opacity != last)
			same = 0;
		last = self.fs.opacity;
		if(last != opacity && same >= 0.95)
			return true;
	}
	return false;
}

// From one step on, up to where the next model starts.
drawLine(path, from, player, opacity)
{
	steps = path.steps;
	to = int(min(from + path.part, steps.size - 1));
	ent = spawn("script_model", steps[from].origin);
	ent.angles = steps[from].angles;
	ent setModel("tag_origin");
	ent notSolid();

	// The player has to know the model before the effect can be on it.
	wait 0.1;
	if(isDefined(player))
		playFxOnTagForClients(level.fsFx[path.fx + opacity], ent, "tag_origin", player);
	wait 0.05;

	for(i = from + 1; i <= to && isDefined(player) && player hasLine(path) && player.fsLineOpacity == opacity; i++)
	{
		// Exactly from the one to the next, wherever the model has got to.
		ent.origin = steps[i - 1].origin;
		ent.angles = steps[i - 1].angles;
		ent moveTo(steps[i].origin, 0.05);
		ent rotateTo(steps[i].angles, 0.05);
		wait 0.05;
	}

	// What it has drawn stays when it goes.
	wait 0.2;
	ent delete();
}

// Where the model is every 0.05 seconds: "most" places on where the way is
// straight, and less where it turns.
stepsOf(places, most)
{
	steps = [];
	steps[0] = stepAt(whole(places[0]), headingAt(places, 0), undefined);
	last = 0;
	end = places.size - 1;
	missed = whole(places[0]) - places[0];
	while(last < end)
	{
		heading = headingAt(places, last);
		next = last + 1;
		while(next < end && next - last < most && angleBetween(heading, headingAt(places, next)) <= 6)
			next++;

		// Players get positions in whole units. Of the places before the next one,
		// take the one where that shows least: close to the way, and off to the
		// same side as the one before.
		spot = whole(places[next]);
		spotMissed = spot - places[next];
		least = undefined;
		first = next - 0.75;
		if(next == last + 1)
			first = next - 0.25;
		for(i = 0; i < 20 && next < end; i++)
		{
			at = first + (next - first) * i / 20;
			place = between(places, at);
			off = sideways(whole(place) - place, headingAt(places, int(at)));
			cost = length(off - missed) + length(off) / 2;
			if(!isDefined(least) || cost <= least)
			{
				least = cost;
				spot = whole(place);
				spotMissed = off;
			}
		}

		before = steps[steps.size - 1];
		if(distance(spot, before.origin) > 1)
		{
			steps[steps.size] = stepAt(spot, headingAt(places, next), before);
			missed = spotMissed;
		}
		last = next;

		if(steps.size % 25 == 0)
			wait 0.05;
	}
	return steps;
}

// The model looks along the way, and rolls as little as possible to do so. The
// line is as wide as the model's sides, so any other roll would twist it.
stepAt(origin, heading, before)
{
	up = (0, 0, 1);
	if(isDefined(before))
	{
		up = before.up;

		// Where the way turns back, the model goes backwards instead.
		if(vectorDot(heading, before.heading) < 0)
			heading = scale(heading, -1);
	}
	up = sideways(up, heading);
	if(lengthSquared(up) < 0.01)
		up = sideways((1, 0, 0), heading);

	step = spawnStruct();
	step.origin = origin;
	step.heading = heading;
	step.up = vectorNormalize(up);

	angles = vectorToAngles(heading);
	roll = acos(clampOne(vectorDot(step.up, anglesToUp(angles))));
	if(vectorDot(step.up, anglesToRight(angles)) < 0)
		roll *= -1;
	step.angles = (angles[0], angles[1], roll);
	return step;
}

whole(v)
{
	return (nearest(v[0]), nearest(v[1]), nearest(v[2]));
}

nearest(n)
{
	if(n < 0)
		return int(n - 0.5);
	return int(n + 0.5);
}

// Somewhere between two places, 2.5 is halfway from the third to the fourth.
between(places, at)
{
	i = int(at);
	if(i >= places.size - 1)
		return places[places.size - 1];
	return places[i] + scale(places[i + 1] - places[i], at - i);
}

// Where the run went, without standing still.
placesOf(run)
{
	places = [];
	for(i = 0; i < run.size; i++)
	{
		tokens = strTok(run[i], " ");
		for(j = 0; j + 3 < tokens.size; j += 4)
		{
			place = (int(tokens[j]) / 10, int(tokens[j + 1]) / 10, int(tokens[j + 2]) / 10 + 10);
			if(places.size == 0 || distance(places[places.size - 1], place) >= 4)
				places[places.size] = place;
		}
	}
	return places;
}

// The same way with a place every so many units.
evenly(places, gap)
{
	even = [];
	if(places.size == 0)
		return even;

	at = places[0];
	even[0] = at;
	for(i = 1; i < places.size; i++)
	{
		if(i % 1000 == 0)
			wait 0.05;

		left = distance(at, places[i]);
		while(left >= gap)
		{
			at += scale(places[i] - at, gap / left);
			even[even.size] = at;
			left -= gap;
		}
	}
	return even;
}

// Every place becomes the middle of the ones around it, a few times over. That
// rounds the corners and leaves both ends where they are.
smoothed(places)
{
	for(pass = 0; pass < 6; pass++)
	{
		smooth = [];
		for(i = 0; i < places.size; i++)
		{
			around = int(min(2, min(i, places.size - 1 - i)));
			sum = places[i];
			for(j = 1; j <= around; j++)
				sum += places[i - j] + places[i + j];
			smooth[i] = scale(sum, 1 / (2 * around + 1));
			if(i % 1000 == 999)
				wait 0.05;
		}
		places = smooth;
	}
	return places;
}

// The part of v that isn't along the other one.
sideways(v, along)
{
	along = vectorNormalize(along);
	return v - scale(along, vectorDot(v, along));
}

clampOne(n)
{
	return max(-1, min(1, n));
}

angleBetween(a, b)
{
	return acos(clampOne(vectorDot(a, b)));
}

headingAt(places, i)
{
	if(i >= places.size - 1)
		i = places.size - 2;
	return vectorNormalize(places[i + 1] - places[i]);
}
