// Freestyle for IW4x: the keys the player holds, and their speed over the ground.
//
// The speed is a number, or also a graph. ui_mp/safearea_hd.menu draws that one
// from ui_fs_g0 to g59, the speeds, ui_fs_gh, the last one set, and ui_fs_gm, the
// speed at the top. make_hud_menus.py writes that menu and has the same 60.

init()
{
	precacheString(&"&&1 u/s");
}

setupPlayer()
{
	self.fsKeys = spawnStruct();
	self.fsKeys.on = true;
	self.fsKeys.graph = false;
	self.fsKeys.jump = false;
	self thread watchJump("+gostand", true);
	self thread watchJump("-gostand", false);
}

// The other keys can be asked for, this one only tells when it changes.
watchJump(command, held)
{
	self endon("disconnect");

	name = "fs_jump_" + held;
	self notifyOnPlayerCommand(name, command);
	for(;;)
	{
		self waittill(name);
		self.fsKeys.jump = held;
		if(held)
			self.fsKeys.jumpTime = getTime();
	}
}

createHud()
{
	if(isDefined(self.fsKeys.hud))
		return;

	hud = [];
	hud["forward"] = self keyElem("W", 44, -52);
	hud["left"] = self keyElem("A", 26, -34);
	hud["back"] = self keyElem("S", 44, -34);
	hud["right"] = self keyElem("D", 62, -34);
	hud["crouch"] = self keyElem("Crouch", 26, -16);
	hud["jump"] = self keyElem("Jump", 76, -16);
	hud["speed"] = self freestyle\_fs_routes::hudElem(0, -22, 1.8);
	hud["speed"].label = &"&&1 u/s";
	hud["speed"].hidewheninmenu = true;
	self.fsKeys.hud = hud;
	self.fsKeys.lit = [];
	self showOrHide();
	self startGraph();
}

keyElem(text, x, y)
{
	elem = self freestyle\_fs_routes::hudElem(x, y, 1.5);
	elem.horzAlign = "left";
	elem.hidewheninmenu = true;
	elem setText(text);
	return elem;
}

toggle()
{
	self.fsKeys.on = !self.fsKeys.on;
	self showOrHide();
}

toggleGraph()
{
	self.fsKeys.graph = !self.fsKeys.graph;
	self startGraph();
}

// An empty graph, with the number next to it.
startGraph()
{
	keys = self.fsKeys;
	if(!isDefined(keys.hud))
		return;

	keys.hud["speed"].x = 0;
	keys.hud["speed"].alignX = "center";
	if(!keys.graph)
		return;

	keys.hud["speed"].x = 98;
	keys.hud["speed"].alignX = "left";

	keys.last = 0;
	keys.most = 0;
	keys.skip = false;
	keys.top = 400;
	keys.speeds = [];
	for(i = 0; i < 60; i++)
		keys.speeds[i] = 0;

	self setClientDvars("ui_fs_gm", keys.top, "ui_fs_gh", 0);
	for(i = 0; i < 60; i += 10)
		self setClientDvars("ui_fs_g" + i, 0, "ui_fs_g" + (i + 1), 0, "ui_fs_g" + (i + 2), 0, "ui_fs_g" + (i + 3), 0, "ui_fs_g" + (i + 4), 0, "ui_fs_g" + (i + 5), 0, "ui_fs_g" + (i + 6), 0, "ui_fs_g" + (i + 7), 0, "ui_fs_g" + (i + 8), 0, "ui_fs_g" + (i + 9), 0);
}

// Every other frame, so ten a second.
addToGraph(speed)
{
	keys = self.fsKeys;
	keys.skip = !keys.skip;
	if(keys.skip)
		return;

	keys.last = (keys.last + 1) % 60;
	keys.speeds[keys.last] = speed;

	before = keys.most;
	keys.most = 0;
	for(i = 0; i < 60; i++)
		keys.most = int(max(keys.most, keys.speeds[i]));

	// Nothing to show while they stand still.
	if(keys.most == 0 && before == 0)
		return;

	top = int(max(400, int((keys.most + 199) / 200) * 200));
	if(top != keys.top)
	{
		keys.top = top;
		self setClientDvars("ui_fs_gm", top, "ui_fs_g" + keys.last, speed, "ui_fs_gh", keys.last);
	}
	else
		self setClientDvars("ui_fs_g" + keys.last, speed, "ui_fs_gh", keys.last);
}

showOrHide()
{
	hud = self.fsKeys.hud;
	if(!isDefined(hud))
		return;

	names = getArrayKeys(hud);
	for(i = 0; i < names.size; i++)
	{
		if(names[i] != "speed")
			self light(names[i], false);
		else if(self.fsKeys.on)
			hud["speed"].alpha = 1;
		else
			hud["speed"].alpha = 0;
	}
}

light(name, held)
{
	elem = self.fsKeys.hud[name];
	self.fsKeys.lit[name] = held;
	elem.color = (1, 1, 1);
	elem.alpha = 0.35;
	if(held)
	{
		elem.color = (0.4, 1, 0.4);
		elem.alpha = 1;
	}
	if(!self.fsKeys.on)
		elem.alpha = 0;
}

lightIfChanged(name, held)
{
	if(self.fsKeys.lit[name] != held)
		self light(name, held);
}

update()
{
	keys = self.fsKeys;
	if(!keys.on || !isDefined(keys.hud))
		return;

	move = self getNormalizedMovement();
	self lightIfChanged("forward", move[0] > 0.1);
	self lightIfChanged("back", move[0] < -0.1);
	self lightIfChanged("right", move[1] > 0.1);
	self lightIfChanged("left", move[1] < -0.1);
	self lightIfChanged("crouch", self getStance() != "stand");

	// A tap can be shorter than a frame.
	jump = keys.jump;
	if(isDefined(keys.jumpTime) && getTime() - keys.jumpTime < 100)
		jump = true;
	self lightIfChanged("jump", jump);

	v = self getVelocity();
	speed = int(length((v[0], v[1], 0)) + 0.5);
	if(!isDefined(keys.speed) || keys.speed != speed)
	{
		keys.speed = speed;
		keys.hud["speed"] setValue(speed);
	}

	if(keys.graph)
		self addToGraph(speed);
}
