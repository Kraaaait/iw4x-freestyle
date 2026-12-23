// Freestyle for IW4x: small helpers.

scale(v, n)
{
	return (v[0] * n, v[1] * n, v[2] * n);
}

// The same angle between -180 and 180.
angle180(a)
{
	while(a > 180)
		a -= 360;
	while(a < -180)
		a += 360;
	return a;
}

clamp01(n)
{
	if(n < 0)
		return 0;
	if(n > 1)
		return 1;
	return n;
}

// The distance from a point to the way from a to b.
distanceToWay(a, b, point)
{
	way = b - a;
	size = lengthSquared(way);
	if(size == 0)
		return distance(a, point);

	along = clamp01(vectorDot(point - a, way) / size);
	return distance(a + scale(way, along), point);
}

// A name without colors, or anything that has a meaning in a route's file.
plainName(name)
{
	out = "";
	for(i = 0; i < name.size; i++)
	{
		// "^" and the color after it.
		if(name[i] == "^")
			i++;
		else if(name[i] != "|" && name[i] != "\n" && name[i] != "\r")
			out += name[i];
	}
	if(out == "")
		out = "player";
	return out;
}

isBot()
{
	return isDefined(self.fsBot);
}
