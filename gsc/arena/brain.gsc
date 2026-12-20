init(lane)
{
    self.route = [];
    switch (lane)
    {
        case 0:
            self.route[0] = (-8, 0, -3);
            self.route[1] = (-3, 0, -3);
            self.route[2] = (-3, 0, 4);
            self.route[3] = (-8, 0, 4);
            break;
        case 1:
            self.route[0] = (8, 0, -3);
            self.route[1] = (8, 0, 3);
            self.route[2] = (3, 0, 3);
            self.route[3] = (3, 0, -4);
            break;
        case 2:
            self.route[0] = (-14, 0, -9);
            self.route[1] = (-8, 0, -9);
            self.route[2] = (-8, 0, -2);
            self.route[3] = (-14, 0, -2);
            break;
        case 3:
            self.route[0] = (14, 0, -9);
            self.route[1] = (14, 0, -2);
            self.route[2] = (8, 0, -2);
            self.route[3] = (8, 0, -9);
            break;
        case 4:
            self.route[0] = (-14, 0, 7);
            self.route[1] = (-8, 0, 7);
            self.route[2] = (-8, 0, 1);
            self.route[3] = (-14, 0, 1);
            break;
        case 5:
            self.route[0] = (14, 0, 7);
            self.route[1] = (8, 0, 7);
            self.route[2] = (8, 0, 1);
            self.route[3] = (14, 0, 1);
            break;
        default:
            self.route[0] = (1, 0, 5);
            self.route[1] = (-6, 0, 5);
            self.route[2] = (-6, 0, -5);
            self.route[3] = (5, 0, -5);
            self.route[4] = (5, 0, 5);
            break;
    }
    self.state = "patrol";
    self.waypoint = 1;
    self.goal = self.route[self.waypoint];
    self.last_seen = undefined;
    self.seen_at = 0;
    self.search_time = 2500;
}

think(origin, target, visible)
{
    if (visible)
    {
        self.state = "chase";
        self.goal = target;
        self.last_seen = target;
        self.seen_at = gettime();
        return;
    }
    if (isdefined(self.last_seen))
    {
        if (gettime() - self.seen_at < self.search_time)
        {
            self.state = "search";
            self.goal = self.last_seen;
            return;
        }
        self.last_seen = undefined;
        self.waypoint = self choose_patrol(origin);
    }

    self.state = "patrol";
    if (distance(origin, self.route[self.waypoint]) < 0.25)
        self.waypoint = (self.waypoint + 1) % self.route.size;
    self.goal = self.route[self.waypoint];
}

choose_patrol(origin)
{
    best = 100000;
    nearest = self.waypoint;
    foreach (slot, waypoint in self.route)
    {
        cost = distance(origin, waypoint);
        if (cost < best)
        {
            best = cost;
            nearest = slot;
        }
    }
    return nearest;
}
