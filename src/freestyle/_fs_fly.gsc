// Freestyle for IW4x.
//
// The flyover: while the map menu is open, someone runs the route under the
// mouse and the view follows them. The menu covers all of it but a window on the
// right, so the view is turned until the runner is in the middle of that window.
//
// The game only follows the turns of something when the player themselves is
// linked to it (CameraLinkTo() keeps the direction it starts with, and
// playerLinkWeaponviewToDelta() needs a model with a tag_player). So it takes
// the player along, hidden and safe, and puts them back where they were.

#include freestyle\_fs_util;

init()
{
	// The middle of the window in fs_map.menu, from the middle of the screen.
	level.fsWindowX = 250;
	level.fsWindowY = 40;

	// How far behind the runner the view is, along the route.
	level.fsFlyBehind = 200;

	// The line behind the runner, which is gone after three seconds.
	level.fsFx["fly"] = loadfx("freestyle/fly");
}

flying()
{
	return isDefined(self.fsFly);
}

// Shows a route. When another one is showing already, this takes over from it.
start(route)
{
	self notify("fs_fly_next");
	self endon("fs_fly_next");
	self endon("fs_fly_stop");
	self endon("disconnect");
	self endon("death");

	self removeRunner();
	if(!self flying() && !self freestyle\_fs_routes::canStart())
		return;

	run = freestyle\_fs_routes::readLine(route);
	way = wayOf(run);
	if(!isDefined(way))
		return;

	if(!self flying())
		self takeAlong();

	for(;;)
	{
		self fly(way);
		wait 1.5;
		self removeRunner();
	}
}

stop()
{
	self notify("fs_fly_stop");
	self removeRunner();
	if(!self flying())
		return;

	back = self.fsFly;
	self.fsFly = undefined;
	self unlink();
	if(isDefined(back.camera))
		back.camera delete();

	self show();
	self enableWeapons();
	if(isAlive(self) && self.sessionstate == "playing")
	{
		self setOrigin(back.origin);
		self setPlayerAngles(back.angles);
		self setVelocity(back.velocity);
	}
	self.fs.previous = undefined;
	self freestyle\_fs_flow::startOver();
}

takeAlong()
{
	// The clock can't wait for them.
	if(self.fs.state == "run")
		self freestyle\_fs_routes::cancel("Looking at the map ends a run");

	back = spawnStruct();
	back.origin = self.origin;
	back.angles = self getPlayerAngles();
	back.velocity = self getVelocity();
	back.eyes = 60;
	if(self getStance() == "crouch")
		back.eyes = 40;
	else if(self getStance() == "prone")
		back.eyes = 11;
	back.camera = spawn("script_model", self.origin);
	back.camera setModel("tag_origin");
	back.camera.angles = (0, back.angles[1], 0);
	back.camera notSolid();
	self.fsFly = back;

	self hide();
	self disableWeapons();
	self playerLinkToDelta(back.camera, "tag_origin", 1, 0, 0, 0, 0, true);
	self setPlayerAngles(back.camera.angles);

	self thread stopOn("death");
	self thread stopOn("joined_spectators");
	self thread stopOn("joined_team");
	self thread stopOnGameEnd();
	self thread stopOnAttack();
	self thread deleteWithPlayer(back.camera);
}

stopOn(event)
{
	self endon("disconnect");
	self endon("fs_fly_stop");
	self waittill(event);
	self thread stop();
}

stopOnGameEnd()
{
	self endon("disconnect");
	self endon("fs_fly_stop");
	level waittill("game_ended");
	self thread stop();
}

// The menu keeps the mouse to itself, so whoever can shoot has lost it.
stopOnAttack()
{
	self endon("disconnect");
	self endon("fs_fly_stop");

	while(self attackButtonPressed())
		wait 0.05;
	while(!self attackButtonPressed())
		wait 0.05;
	self thread stop();
}

deleteWithPlayer(camera)
{
	self endon("fs_fly_stop");
	self waittill("disconnect");
	if(isDefined(camera))
		camera delete();
	self removeRunner();
}

removeRunner()
{
	if(!isDefined(self.fsRunner))
		return;

	for(i = 0; i < self.fsRunner.size; i++)
	{
		if(isDefined(self.fsRunner[i]))
			self.fsRunner[i] delete();
	}
	self.fsRunner = undefined;
}

// Where the run went, ten places a second, and the same without its corners for
// the view: that one with how far along each place is.
wayOf(run)
{
	way = spawnStruct();
	way.places = [];
	way.yaws = [];
	for(i = 0; i < run.size; i++)
	{
		tokens = strTok(run[i], " ");
		for(j = 0; j + 3 < tokens.size; j += 4)
		{
			place = freestyle\_fs_routes::unpackPlace(tokens, j);
			way.places[way.places.size] = place.origin;
			way.yaws[way.yaws.size] = place.yaw;
		}
		if(i % 10 == 9)
			wait 0.05;
	}
	if(way.places.size < 5)
		return undefined;

	way.smooth = middles(middles(way.places));

	// The view goes over the ups and downs, or it would nod with every bounce.
	way.calm = middles(middles(middles(way.smooth)));
	way.along = [];
	way.along[0] = 0;
	for(i = 1; i < way.smooth.size; i++)
		way.along[i] = way.along[i - 1] + distance(way.smooth[i - 1], way.smooth[i]);

	// Before the runner is far enough away, the view is behind the start, if
	// there is room.
	ahead = way.smooth[way.smooth.size - 1];
	for(i = 1; i < way.smooth.size; i++)
	{
		if(way.along[i] > 100)
		{
			ahead = way.smooth[i];
			break;
		}
	}
	heading = ahead - way.smooth[0];
	heading = vectorNormalize((heading[0], heading[1], 0));
	eye = way.smooth[0] + (0, 0, 60);
	trace = bulletTrace(eye, eye - scale(heading, level.fsFlyBehind), false, undefined);
	way.room = max(0, level.fsFlyBehind * trace["fraction"] - 10);
	way.behind = way.smooth[0] - scale(heading, way.room);
	return way;
}

// Every place becomes the middle of the ones up to 0.4 seconds away.
middles(places)
{
	out = [];
	for(i = 0; i < places.size; i++)
	{
		around = int(min(4, min(i, places.size - 1 - i)));
		sum = places[i];
		for(j = 1; j <= around; j++)
			sum += places[i - j] + places[i + j];
		out[i] = scale(sum, 1 / (2 * around + 1));
		if(i % 500 == 499)
			wait 0.05;
	}
	return out;
}

fly(way)
{
	body = self freestyle\_fs_ghost::body(way.places[0], way.yaws[0]);
	line = spawn("script_model", way.places[0] + (0, 0, 10));
	line setModel("tag_origin");
	line notSolid();
	self.fsRunner = [];
	self.fsRunner[0] = body;
	self.fsRunner[1] = line;

	// The view starts at the new place, and does not travel there.
	camera = self.fsFly.camera;
	view = spawnStruct();
	view.at = 0;
	view.height = 60;
	self lookFrom(way, 0, view);
	camera.origin = view.origin;
	camera.angles = view.angles;

	// The game has to know the model before the effect can be on it.
	wait 0.1;
	playFxOnTagForClients(level.fsFx["fly"], line, "tag_origin", self);

	doing = "idle";
	yaw = way.yaws[0];
	at = 0;
	place = way.places[0];
	end = way.places.size - 1;
	for(step = 1; step <= end * 2; step++)
	{
		// moveTo() and rotateTo() never settle when they are called every frame,
		// they swing around the way. So the view is put where it has to be, which
		// the game smooths for the player, and the runner starts every step from
		// exactly where the last one ended.
		self lookFrom(way, at, view);
		camera.origin = view.origin;
		camera.angles = view.angles;
		body.origin = place;
		line.origin = place + (0, 0, 10);

		at = step / 2;
		place = freestyle\_fs_path::between(way.places, at);

		// Every other step, as the ghost does.
		if(step % 2 == 1)
		{
			next = int(at) + 1;
			now = freestyle\_fs_ghost::whatItDoes(way.places[next] - way.places[next - 1]);
			if(now != doing)
			{
				body scriptModelPlayAnim(level.fsGhostAnims[now]);
				doing = now;
			}
			body.angles = (0, yaw, 0);
			yaw += angle180(way.yaws[next] - yaw);
			body rotateTo((0, yaw, 0), 0.1);

			heading = way.places[next] - way.places[next - 1];
			if(lengthSquared(heading) > 1)
				line.angles = vectorToAngles(heading);
		}
		body moveTo(place, 0.05);
		line moveTo(place + (0, 0, 10), 0.05);
		wait 0.05;
	}
	self lookFrom(way, at, view);
	camera.origin = view.origin;
	camera.angles = view.angles;
	body scriptModelPlayAnim(level.fsGhostAnims["idle"]);
}

// Where the player and their view have to be when the runner is at a place.
lookFrom(way, at, view)
{
	i = int(min(at, way.along.size - 2));
	along = way.along[i] + (way.along[i + 1] - way.along[i]) * (at - i) - level.fsFlyBehind;

	if(along <= 0)
	{
		// Still behind the start.
		from = way.calm[0];
		if(way.room > 0)
			from += scale(way.behind - way.smooth[0], min(1, 0 - along / way.room));
	}
	else
	{
		while(view.at < way.along.size - 2 && way.along[view.at + 1] < along)
			view.at++;
		part = way.along[view.at + 1] - way.along[view.at];
		if(part > 0)
			part = clamp01((along - way.along[view.at]) / part);
		from = freestyle\_fs_path::between(way.calm, view.at + part);
	}

	// A bit above the runner's eyes where there is room, going up slowly.
	low = from + (0, 0, 50);
	trace = bulletTrace(low, low + (0, 0, 50), false, undefined);
	view.height = min(view.height + 2, 40 + 50 * trace["fraction"]);
	eye = from + (0, 0, max(50, view.height));

	to = freestyle\_fs_path::between(way.smooth, at) + (0, 0, 45);
	view.angles = self turnedTo(to - eye);

	// The player's eyes turn around their feet, wherever those are then.
	view.origin = eye - scale(anglesToUp(view.angles), self.fsFly.eyes);
}

// The angles that have a direction in the middle of the window, instead of the
// middle of the screen.
turnedTo(direction)
{
	direction = vectorNormalize(direction);
	fov = getDvarFloat("cg_fov");
	if(fov < 40 || fov > 120)
		fov = 65;

	// The middle of the window as the eye sees it: ahead, to the left and up.
	unit = tan(fov / 2) / 320;
	window = vectorNormalize((1, 0 - level.fsWindowX * unit, 0 - level.fsWindowY * unit));

	size = sqrt(window[0] * window[0] + window[2] * window[2]);
	pitch = atan(window[2] / window[0]) + asin(max(-0.95, min(0.95, 0 - direction[2] / size)));

	ahead = cos(pitch) * window[0] + sin(pitch) * window[2];
	turned = vectorToAngles((ahead, window[1], 0));
	heading = vectorToAngles((direction[0], direction[1], 0));
	return (pitch, angle180(heading[1] - turned[1]), 0);
}
