// Freestyle for IW4x: the keys the player holds, and their speed over the ground.

init()
{
	precacheString(&"&&1 u/s");
}

setupPlayer()
{
	self.fsKeys = spawnStruct();
	self.fsKeys.on = true;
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
	hud["forward"] = self keyElem("W", -200, -120);
	hud["left"] = self keyElem("A", -220, -102);
	hud["back"] = self keyElem("S", -200, -102);
	hud["right"] = self keyElem("D", -180, -102);
	hud["jump"] = self keyElem("Jump", -180, -84);
	hud["crouch"] = self keyElem("Crouch", -222, -84);
	hud["speed"] = self freestyle\_fs_routes::hudElem(0, -56, 1.8);
	hud["speed"].label = &"&&1 u/s";
	hud["speed"].hidewheninmenu = true;
	self.fsKeys.hud = hud;
	self.fsKeys.lit = [];
	self showOrHide();
}

keyElem(text, x, y)
{
	elem = self freestyle\_fs_routes::hudElem(x, y, 1.5);
	elem.hidewheninmenu = true;
	elem setText(text);
	return elem;
}

toggle()
{
	self.fsKeys.on = !self.fsKeys.on;
	self showOrHide();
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
}
