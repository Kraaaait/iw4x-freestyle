// Freestyle for IW4x.
//
// The ghost: the best run of a route, shown only to the player who races it.
// A run is a list of places and directions, ten a second (see _fs_routes).

#include freestyle\_fs_util;

init()
{
	// The player's own animations.
	level.fsGhostAnims = [];
	level.fsGhostAnims["idle"] = "pb_stand_alert";
	level.fsGhostAnims["run"] = "pb_run_fast";
	level.fsGhostAnims["sprint"] = "pb_sprint";
	level.fsGhostAnims["air"] = "pb_runjump_takeoff";

	keys = getArrayKeys(level.fsGhostAnims);
	for(i = 0; i < keys.size; i++)
		precacheMpAnim(level.fsGhostAnims[keys[i]]);
}

stop()
{
	self notify("fs_ghost_stop");
	if(isDefined(self.fsGhost))
		self.fsGhost delete();
	self.fsGhost = undefined;
}

// At the start, before the run. The run is packed, see _fs_routes::packRun.
ready(run)
{
	self stop();
	if(run.size == 0)
		return;

	first = freestyle\_fs_routes::unpackPlace(strTok(run[0], " "), 0);
	ghost = self body(first.origin, first.yaw);
	self.fsGhost = ghost;
	self thread deleteWithPlayer(ghost);
}

// Someone who looks like the player, for their eyes only.
body(origin, yaw)
{
	ghost = spawn("script_model", origin);
	ghost.angles = (0, yaw, 0);
	ghost setModel(self.model);
	if(isDefined(self.headModel))
		ghost attach(self.headModel, "", true);
	ghost notSolid();
	ghost hide();
	ghost showToPlayer(self);
	ghost scriptModelPlayAnim(level.fsGhostAnims["idle"]);
	return ghost;
}

deleteWithPlayer(ghost)
{
	self endon("fs_ghost_stop");
	self waittill("disconnect");
	if(isDefined(ghost))
		ghost delete();
}

play(run)
{
	self endon("disconnect");
	self endon("fs_ghost_stop");

	ghost = self.fsGhost;
	if(!isDefined(ghost))
		return;

	playing = "idle";
	yaw = ghost.angles[1];
	last = undefined;
	for(i = 0; i < run.size; i++)
	{
		tokens = strTok(run[i], " ");
		for(j = 0; j + 3 < tokens.size; j += 4)
		{
			place = freestyle\_fs_routes::unpackPlace(tokens, j);
			if(!isDefined(last))
			{
				last = place;
				continue;
			}

			doing = whatItDoes(place.origin - last.origin);
			if(doing != playing)
			{
				ghost scriptModelPlayAnim(level.fsGhostAnims[doing]);
				playing = doing;
			}

			// The short way round.
			yaw += angle180(place.yaw - yaw);
			ghost moveTo(place.origin, 0.1);
			ghost rotateTo((0, yaw, 0), 0.1);
			last = place;
			wait 0.1;
		}
	}
	ghost scriptModelPlayAnim(level.fsGhostAnims["idle"]);
}

// What the ghost does from how far it goes in a tenth of a second.
whatItDoes(step)
{
	if(step[2] > 12 || step[2] < -12)
		return "air";

	flat = length((step[0], step[1], 0));
	if(flat > 22)
		return "sprint";
	if(flat > 3)
		return "run";
	return "idle";
}
