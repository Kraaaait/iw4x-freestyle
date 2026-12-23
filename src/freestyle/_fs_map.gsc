// Freestyle for IW4x.
//
// The map of the level with a number where each route starts (fs_map.menu). The
// route under the mouse shows as a line of dots, and a click races it. There are
// three lists of them: official ones, those of this server, and the player's own.
//
// The menu tells what the mouse is on, and gets all places through dvars. A
// place is one number there, x * 2000 + y, both in quarters of a menu unit from
// the top left of the map.

#include freestyle\_fs_util;

init()
{
	// As in fs_map.menu.
	level.fsMapSize = 380;
	level.fsMapDots = 80;

	precacheMenu("fs_map");
}

open()
{
	if(level.fsRoutes.size == 0)
	{
		self iPrintln("This map has no routes yet, ^2record^7 one");
		return;
	}

	if(!isDefined(level.fsMapArea))
		level.fsMapArea = findArea();

	list = self.fs.list;
	if(self freestyle\_fs_routes::listOf(list).size == 0)
	{
		list = "server";
		if(self freestyle\_fs_routes::listOf(list).size == 0)
			list = "official";
	}

	self setClientDvars("ui_fs_mm", level.fsMapArea.known, "ui_fs_note", "");
	self showList(list);
	self openPopupMenu("fs_map");
}

menu(response)
{
	if(response == "close")
	{
		self notify("fs_map_dots");
		self freestyle\_fs_fly::stop();
		return;
	}
	if(!isDefined(self.fs.mapRoutes))
		return;

	switch(response)
	{
		case "official":
		case "server":
		case "mine":
			if(self.fs.list != response)
				self showList(response);
			return;
		case "delete":
			self deleteShown();
			return;
		case "move":
			self moveShown();
			return;
	}

	if(isSubStr(response, "see"))
	{
		route = self routeOf(getSubStr(response, 3));
		if(isDefined(route))
			self showRoute(route);
	}
	else if(isSubStr(response, "go"))
	{
		route = self routeOf(getSubStr(response, 2));
		if(!isDefined(route))
			self iPrintln("That route is gone");
		else if(self freestyle\_fs_routes::canStart())
		{
			self freestyle\_fs_routes::select(route);
			self freestyle\_fs_routes::race(route);
		}
	}
}

// Puts the numbers of a list on the map, and shows the route that was selected
// in it, or its first one.
showList(list)
{
	self notify("fs_map_dots");
	self.fs.list = list;

	// The numbers in the menu stay these routes, whatever others add or delete.
	routes = self freestyle\_fs_routes::listOf(list);
	self.fs.mapRoutes = routes;
	self.fs.mapShown = undefined;
	self.fs.deleting = undefined;

	spots = spotsOf(routes);
	names = [];
	for(i = 0; i < spots.size; i++)
	{
		names[i] = "ui_fs_r" + (i + 1);
		spots[i] = packSpot(spots[i]);
	}
	self setAll(names, spots, 0);
	self setAll(names, spots, 10);
	self setAll(names, spots, 20);
	self setAll(names, spots, 30);
	self setClientDvars("ui_fs_rn", spots.size, "ui_fs_pn", 0, "ui_fs_pe", -1, "ui_fs_ps", -1, "ui_fs_list", list);
	self showCounts();

	route = self freestyle\_fs_routes::selected();
	if(isDefined(route))
	{
		self showRoute(route);
		return;
	}

	self freestyle\_fs_fly::stop();
	self freestyle\_fs_routes::updateDvars();
	self showChoices(undefined);
	if(list == "official")
		self note("This map has no official routes yet");
	else
		self note("No routes here yet, record one");
}

showCounts()
{
	official = self freestyle\_fs_routes::listOf("official").size;
	server = self freestyle\_fs_routes::listOf("server").size;
	mine = self freestyle\_fs_routes::listOf("mine").size;
	self setClientDvars("ui_fs_n1", official, "ui_fs_n2", server, "ui_fs_n3", mine);
}

// What the player can do with a route besides racing it.
showChoices(route)
{
	remove = "";
	move = "";
	if(isDefined(route) && self freestyle\_fs_routes::mayDelete(route))
		remove = "0. Delete this route";
	if(isDefined(route) && self isHost())
	{
		move = "F. Make this route official";
		if(route.list == "official")
			move = "F. Take it out of the official routes";
	}
	self setClientDvars("ui_fs_delete", remove, "ui_fs_move", move);
}

// A line in the menu: messages of the game are behind it.
note(text)
{
	self setClientDvar("ui_fs_note", text);
}

deleteShown()
{
	route = self.fs.mapShown;
	if(!isDefined(route) || !freestyle\_fs_routes::exists(route) || !(self freestyle\_fs_routes::mayDelete(route)))
		return;

	if(!isDefined(self.fs.deleting) || self.fs.deleting != route || getTime() - self.fs.deletingTime > 4000)
	{
		self.fs.deleting = route;
		self.fs.deletingTime = getTime();
		self note("Press 0 again to delete route " + self freestyle\_fs_routes::numberOf(route));
		return;
	}

	freestyle\_fs_routes::deleteRoute(route);
	self note("Route deleted");
	self showList(self.fs.list);
}

moveShown()
{
	route = self.fs.mapShown;
	if(!isDefined(route) || !freestyle\_fs_routes::exists(route) || !(self isHost()))
		return;

	to = "official";
	if(route.list == "official")
		to = "server";
	if(!freestyle\_fs_routes::putInList(route, to))
	{
		self note("That list is full");
		return;
	}

	if(to == "official")
		self note("The route is official now");
	else
		self note("The route is one of the server's again");
	self showList(self.fs.list);
}

// The route with that number in the menu, if it still exists.
routeOf(number)
{
	route = self.fs.mapRoutes[int(number) - 1];
	if(isDefined(route) && freestyle\_fs_routes::exists(route))
		return route;
	return undefined;
}

showRoute(route)
{
	if(isDefined(self.fs.mapShown) && self.fs.mapShown == route)
		return;

	// The note was about the one before.
	if(isDefined(self.fs.mapShown))
		self note("");
	self.fs.mapShown = route;
	self.fs.deleting = undefined;
	self showChoices(route);
	self freestyle\_fs_routes::select(route);
	self thread showDots(route);
}

// The dots come a few at a time, from the start to the finish. Someone who runs
// the mouse over many routes only gets what they stop at.
showDots(route)
{
	self notify("fs_map_dots");
	self endon("fs_map_dots");
	self endon("fs_fly_stop");
	self endon("disconnect");

	start = -1;
	spots = spotsOf(self.fs.mapRoutes);
	for(i = 0; i < self.fs.mapRoutes.size; i++)
	{
		if(self.fs.mapRoutes[i] == route)
			start = packSpot(spots[i]);
	}
	self setClientDvars("ui_fs_pn", 0, "ui_fs_pe", -1, "ui_fs_ps", start);
	wait 0.1;

	self thread freestyle\_fs_fly::start(route);
	if(!level.fsMapArea.known)
		return;

	if(!isDefined(route.dots))
	{
		dots = dotsOf(freestyle\_fs_routes::readLine(route));
		route.dots = dots;
	}

	names = [];
	for(i = 0; i < route.dots.size; i++)
		names[i] = "ui_fs_p" + i;
	for(i = 0; i < names.size; i += 10)
	{
		self setAll(names, route.dots, i);
		self setClientDvar("ui_fs_pn", int(min(i + 10, names.size)));
		if(i % 20 == 10)
			wait 0.05;
	}
	self setClientDvar("ui_fs_pe", packSpot(spotOf(route.finish)));
}

// Ten dvars from one on. They go to the player in one piece, and past the end of
// the list the last one goes again.
setAll(names, values, from)
{
	if(from >= names.size)
		return;

	n = [];
	v = [];
	for(i = 0; i < 10; i++)
	{
		at = int(min(from + i, names.size - 1));
		n[i] = names[at];
		v[i] = values[at];
	}
	self setClientDvars(n[0], v[0], n[1], v[1], n[2], v[2], n[3], v[3], n[4], v[4], n[5], v[5], n[6], v[6], n[7], v[7], n[8], v[8], n[9], v[9]);
}

// Where things are on the map

// The part of the level that the map shows, the way _compass::setupMiniMap()
// gets it from the two corners in the level.
findArea()
{
	area = spawnStruct();
	area.known = false;

	corners = getEntArray("minimap_corner", "targetname");
	if(corners.size != 2)
		return area;

	yaw = getNorthYaw();
	area.south = (0 - cos(yaw), 0 - sin(yaw), 0);
	area.east = (sin(yaw), 0 - cos(yaw), 0);

	a = corners[0].origin;
	b = corners[1].origin;
	area.width = abs(vectorDot(b - a, area.east));
	area.height = abs(vectorDot(b - a, area.south));
	if(area.width < 1 || area.height < 1)
		return area;

	// The corners stay in the middle of a map that has to be wider or higher.
	aspect = 0;
	if(isDefined(level.requiredMapAspectRatio))
		aspect = level.requiredMapAspectRatio;
	if(aspect > 0 && area.width / area.height < aspect)
		area.width = area.height * aspect;
	else if(aspect > 0)
		area.height = area.width / aspect;

	area.center = scale(a + b, 0.5);
	area.known = true;

	// In the menu the longer side fills the square, inside a border that the
	// game keeps free (cg_hudMapBorderWidth).
	area.scale = level.fsMapSize / max(area.width, area.height);
	area.scaleX = area.scale - 4 / area.width;
	area.scaleY = area.scale - 4 / area.height;
	return area;
}

spotOf(origin)
{
	area = level.fsMapArea;
	away = origin - area.center;
	half = level.fsMapSize / 2;
	return (inMap(half + vectorDot(away, area.east) * area.scaleX, 0), inMap(half + vectorDot(away, area.south) * area.scaleY, 0), 0);
}

inMap(n, edge)
{
	return max(edge, min(level.fsMapSize - edge, n));
}

packSpot(spot)
{
	return int(spot[0] * 4 + 0.5) * 2000 + int(spot[1] * 4 + 0.5);
}

// The middles of the numbers: where the routes start, or next to that where
// others are already. A level without a map gets them in rows.
spotsOf(routes)
{
	spots = [];
	for(i = 0; i < routes.size; i++)
	{
		if(level.fsMapArea.known)
		{
			spot = spotOf(routes[i].start.origin);
			spots[i] = freeSpot(spots, (inMap(spot[0], 7), inMap(spot[1], 7), 0));
		}
		else
			spots[i] = (40 + (i % 8) * 40, 40 + int(i / 8) * 40, 0);
	}
	return spots;
}

// The closest place that isn't taken, in ever wider squares around the spot.
freeSpot(taken, spot)
{
	for(ring = 0; ring < 8; ring++)
	{
		best = undefined;
		for(x = 0 - ring; x <= ring; x++)
		{
			for(y = 0 - ring; y <= ring; y++)
			{
				if(max(abs(x), abs(y)) != ring)
					continue;

				place = spot + (x * 14, y * 14, 0);
				if(!isFree(taken, place))
					continue;
				if(!isDefined(best) || distance(spot, place) < distance(spot, best))
					best = place;
			}
		}
		if(isDefined(best))
			return best;
	}
	return spot;
}

isFree(taken, spot)
{
	if(spot[0] != inMap(spot[0], 7) || spot[1] != inMap(spot[1], 7))
		return false;

	for(i = 0; i < taken.size; i++)
	{
		if(abs(spot[0] - taken[i][0]) < 13.9 && abs(spot[1] - taken[i][1]) < 13.9)
			return false;
	}
	return true;
}

// Dots along a run, as close as they need to be to look like a line, or further
// apart where there would be too many.
dotsOf(run)
{
	places = [];
	total = 0;
	for(i = 0; i < run.size; i++)
	{
		tokens = strTok(run[i], " ");
		for(j = 0; j + 3 < tokens.size; j += 4)
		{
			spot = spotOf((int(tokens[j]) / 10, int(tokens[j + 1]) / 10, 0));
			if(places.size > 0)
			{
				step = distance(places[places.size - 1], spot);
				if(step < 1)
					continue;
				total += step;
			}
			places[places.size] = spot;
		}
		if(i % 10 == 9)
			wait 0.05;
	}

	dots = [];
	if(places.size == 0)
		return dots;

	gap = max(3, total / (level.fsMapDots - 1) + 0.01);
	at = places[0];
	dots[0] = packSpot(at);
	missing = gap;
	for(i = 1; i < places.size; i++)
	{
		left = distance(at, places[i]);
		while(left >= missing && dots.size < level.fsMapDots)
		{
			at += scale(places[i] - at, missing / left);
			left -= missing;
			missing = gap;
			dots[dots.size] = packSpot(at);
		}
		missing -= left;
		at = places[i];
	}
	return dots;
}
