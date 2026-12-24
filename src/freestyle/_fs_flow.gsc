// Freestyle for IW4x.
//
// Flow: a score for linked moves. Every move adds points times a multiplier.
// The first time a kind of move is in the combo the multiplier goes up by 0.5,
// after that by 0.1. Two seconds on the ground without a move end the combo.
//
//   strafe    speed gained in the air
//   bounce    thrown back up by a slope
//   rpg       pushed by your own explosion
//   shotgun   pushed by shooting a shotgun jump bot
//   knife     a bot knifed

setupPlayer()
{
	self.fsFlow = spawnStruct();
	self.fsFlow.best = 0;
	self clear();
}

clear()
{
	f = self.fsFlow;
	f.points = 0;
	f.multiplier = 1;
	f.moves = [];
	f.last = 0;
	f.push = undefined;
	f.pushTime = 0;
	f.hitTime = 0;
	f.ground = true;
	f.velocity = undefined;
}

startOver()
{
	scored = self.fsFlow.points > 0;
	self clear();
	if(scored)
		self showScore("");
}

speed2D(v)
{
	return length((v[0], v[1], 0));
}

moveName(kind)
{
	switch(kind)
	{
		case "strafe":
			return "Strafe";
		case "bounce":
			return "Bounce";
		case "rpg":
			return "RPG jump";
		case "shotgun":
			return "Shotgun jump";
		case "knife":
			return "Knife";
	}
	return "";
}

movePoints(kind)
{
	switch(kind)
	{
		case "bounce":
			return 150;
		case "rpg":
			return 150;
		case "shotgun":
			return 200;
		case "knife":
			return 100;
	}
	return 50;
}

move(kind, points)
{
	f = self.fsFlow;
	if(!isDefined(f))
		return;
	if(!isDefined(points))
		points = movePoints(kind);

	if(!isDefined(f.moves[kind]))
	{
		f.moves[kind] = 0;
		if(f.points > 0)
			f.multiplier += 0.5;
	}
	else
		f.multiplier += 0.1;

	f.moves[kind]++;
	self freestyle\_fs_routes::used(kind);
	if(kind == "bounce")
		self freestyle\_fs_rules::bounced();
	f.points += int(points * f.multiplier);
	f.last = getTime();
	self showScore(moveName(kind));
}

// Something pushed the player. It only counts as a move if it changes the
// velocity, which shows a frame later. Every pellet of a shotgun comes here.
pushed(kind)
{
	f = self.fsFlow;
	f.hitTime = getTime();
	if(isDefined(f.push) || getTime() - f.pushTime < 400)
		return;

	f.push = kind;
	f.pushTime = getTime();
	f.pushVelocity = self getVelocity();
}

update()
{
	f = self.fsFlow;
	now = getTime();
	v = self getVelocity();
	ground = self isOnGround();

	if(isDefined(f.push) && now > f.pushTime)
	{
		if(distance(v, f.pushVelocity) > 100)
		{
			self move(f.push);
			f.push = undefined;
		}
		else if(now - f.pushTime > 150)
			f.push = undefined;
	}

	if(isDefined(f.velocity))
	{
		if(f.ground && !ground)
		{
			f.airTime = now;
			f.airSpeed = speed2D(v);
		}
		else if(!f.ground)
		{
			if(!ground && now - f.hitTime > 300 && self isBounce(f.velocity, v))
				self move("bounce");

			if(ground)
				self landed(now);
		}
	}

	f.velocity = v;
	f.ground = ground;

	if(f.points > 0 && ground && now - f.last > 2000)
		self bank();
}

// Whether a slope threw the player back up between two frames. A bounce keeps
// about all of the speed, which a landing with a jump right after it doesn't, and
// a lunge or a mantle has a speed of its own.
isBounce(before, after)
{
	if(before[2] >= -100 || after[2] <= 100 || self isMantling())
		return false;

	speed = length(before);
	if(length(after) < speed * 0.7 || length(after) > speed * 1.2 + 100)
		return false;

	// A jump from flat ground right after landing on it can keep the speed too. It
	// can't be faster than this upwards, and it takes the key.
	jump = self.fsKeys.jumpTime;
	pressed = self.fsKeys.jump || (isDefined(jump) && getTime() - jump < 200);
	return !pressed || after[2] > 260;
}

landed(now)
{
	f = self.fsFlow;

	// The speed from before the landing, which slows the player down.
	gain = int(speed2D(f.velocity) - f.airSpeed);
	if(gain >= 25 && now - f.airTime >= 300 && f.pushTime < f.airTime - 300)
		self move("strafe", gain * 2);
}

bank()
{
	f = self.fsFlow;
	text = "Flow ^2" + f.points + "^7 x" + tenths(f.multiplier);
	if(f.points > f.best)
	{
		f.best = f.points;
		text += " ^3best this map";
	}
	self iPrintln(text);
	self startOver();
}

tenths(n)
{
	return int(n * 10 + 0.5) / 10;
}

showScore(name)
{
	if(!isDefined(self.fsHud))
		return;

	f = self.fsFlow;
	hud = self.fsHud;
	hud["points"] setValue(f.points);
	hud["multiplier"] setValue(tenths(f.multiplier));
	hud["move"] setText(name);

	alpha = 0;
	if(f.points > 0)
		alpha = 1;
	hud["flow"].alpha = alpha;
	hud["points"].alpha = alpha;
	hud["multiplier"].alpha = alpha;
	hud["move"].alpha = alpha;
}
