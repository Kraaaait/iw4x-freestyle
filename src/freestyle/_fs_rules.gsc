// Freestyle for IW4x: which runs count.
//
// How high and how far players get depends on their frame rate, so a run only
// counts if com_maxfps never was above that of the recording. And a route that
// was recorded without a bounce can't be done with one. Such runs go on as
// usual, but their time isn't kept.
//
// The game works in whole milliseconds, so a frame rate is kept as how many
// milliseconds a frame takes: 3 for 333, 4 for 250, 8 for 125.
//
// The server can only see com_maxfps of the player who hosts. The others tell it
// themselves when the menu fs_fps opens, which closes again at once. The game
// shows the card of who you killed in the same way, so it doesn't touch the
// keys they hold.

#include freestyle\_fs_util;

init()
{
	precacheMenu("fs_fps");
}

setupPlayer()
{
	self.fsRules = spawnStruct();
	self thread watchFps();
}

watchFps()
{
	self endon("disconnect");

	for(;;)
	{
		wait 1;
		if(self.fs.state != "off" && self.fs.state != "done")
			self ask();
	}
}

ask()
{
	if(self isHost())
		self note(frameTime(getDvarInt("com_maxfps")));
	else
		self openMenu("fs_fps");
}

// The answers of the menus: "fps" and the milliseconds.
isAnswer(response)
{
	return getSubStr(response, 0, 3) == "fps";
}

answer(response)
{
	ms = int(getSubStr(response, 3));
	if(ms >= 1)
		self note(ms);
}

// The same in fs_fps.menu. 0 is no limit.
frameTime(fps)
{
	if(fps <= 0 || fps > 1000)
		return 1;
	ms = int(1000 / fps);
	if(ms > 20)
		return 20;
	return ms;
}

fpsText(ms)
{
	return "" + int(1000 / ms);
}

note(ms)
{
	r = self.fsRules;
	f = self.fs;

	if(f.state == "ready" && isDefined(f.route.frameTime) && ms < f.route.frameTime && !isDefined(r.told))
	{
		r.told = true;
		self iPrintlnBold("Times count up to ^2" + fpsText(f.route.frameTime) + "^7 fps, you have ^1" + fpsText(ms));
	}

	if(f.state != "run" && f.state != "record")
		return;
	if(!isDefined(r.fastest) || ms < r.fastest)
		r.fastest = ms;
	if(f.state == "run" && isDefined(f.route.frameTime) && ms < f.route.frameTime)
		self doesntCount("over " + fpsText(f.route.frameTime) + " fps");
}

// Someone stands at the start.
ready()
{
	self.fsRules.told = undefined;
	self ask();
}

// A run or a recording starts.
began()
{
	self.fsRules.fastest = undefined;
	self.fsRules.why = undefined;
	self ask();
}

update()
{
	if(self.fs.state == "off" || self.fs.state == "done")
		return;
	if(self isHost())
		self ask();
}

bounced()
{
	f = self.fs;
	if(f.state == "run" && f.route.movesKnown && !freestyle\_fs_main::has(f.route.moves, "bounce"))
		self doesntCount("this route has no bounce");
}

doesntCount(why)
{
	// What they do after they touched the finish is their own business.
	if(isDefined(self.fsRules.why) || isDefined(self.fs.landing))
		return;
	self.fsRules.why = why;
	self iPrintlnBold("This run ^1won't count^7: " + why);
	self freestyle\_fs_routes::showState();
}

// Why the run that just ended doesn't count, undefined if it does.
verdict(route)
{
	r = self.fsRules;
	if(!isDefined(r.why) && isDefined(route.frameTime) && !isDefined(r.fastest))
		return "your game didn't tell its fps";
	return r.why;
}
