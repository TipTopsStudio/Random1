setup(lane)
{
    brain::init(lane);
    self.ready_at = undefined;
    self.fire = false;
    self.hit = false;
    self.strafe = 0;
    self.strafe_until = 0;
    self.burst_left = 0;
    switch (getdvarint("training_difficulty"))
    {
        case 1: // Regular
            self.sight = 10;
            self.reaction_min = 600;
            self.reaction_max = 800;
            self.fire_pause_min = 600;
            self.fire_pause_max = 800;
            self.burst_min = 2;
            self.burst_max = 3;
            self.burst_interval = 140;
            self.strafe_chance = 60;
            self.strafe_min = 1200;
            self.strafe_max = 2400;
            self.search_time = 2500;
            self.damage = 11;
            self.speed = 3.2;
            self.accuracy = 62;
            break;
        case 2: // Hardened
            self.sight = 12;
            self.reaction_min = 400;
            self.reaction_max = 700;
            self.fire_pause_min = 400;
            self.fire_pause_max = 600;
            self.burst_min = 3;
            self.burst_max = 4;
            self.burst_interval = 115;
            self.strafe_chance = 90;
            self.strafe_min = 1400;
            self.strafe_max = 2800;
            self.search_time = 3500;
            self.damage = 14;
            self.speed = 3.8;
            self.accuracy = 78;
            break;
        case 3: // Veteran
            self.sight = 15;
            self.reaction_min = 70;
            self.reaction_max = 150;
            self.fire_pause_min = 150;
            self.fire_pause_max = 280;
            self.burst_min = 3;
            self.burst_max = 5;
            self.burst_interval = 95;
            self.strafe_chance = 100;
            self.strafe_min = 1500;
            self.strafe_max = 3000;
            self.search_time = 4500;
            self.damage = 17;
            self.speed = 4.4;
            self.accuracy = 90;
            break;
        default: // Recruit
            self.sight = 8;
            self.reaction_min = 1200;
            self.reaction_max = 1600;
            self.fire_pause_min = 900;
            self.fire_pause_max = 1000;
            self.burst_min = 1;
            self.burst_max = 2;
            self.burst_interval = 180;
            self.strafe_chance = 10;
            self.strafe_min = 1000;
            self.strafe_max = 2000;
            self.search_time = 2000;
            self.damage = 8;
            self.speed = 2.65;
            self.accuracy = 40;
            break;
    }
}

rand_range(low, high)
{
    if (high <= low)
        return low;
    return low + randomInt(high - low + 1);
}

combat_think(origin, player, visible)
{
    brain::think(origin, player, visible);
    self.fire = false;
    self.hit = false;
    now = gettime();

    if (!visible)
    {
        self.ready_at = undefined;
        self.burst_left = 0;
        self.strafe = 0;
        return;
    }

    dist = distance(origin, player);
    if (dist < 4.2)
        self.goal = origin;

    if (now >= self.strafe_until)
    {
        if (dist < 9.5 && randomInt(100) < self.strafe_chance)
        {
            if (randomInt(2) == 0)
                self.strafe = -1;
            else
                self.strafe = 1;
            self.strafe_until = now + rand_range(self.strafe_min, self.strafe_max);
        }
        else
        {
            self.strafe = 0;
            self.strafe_until = now + 600;
        }
    }

    if (!isdefined(self.ready_at))
    {
        self.ready_at = now + rand_range(self.reaction_min, self.reaction_max);
        self.burst_left = 0;
    }
    if (now < self.ready_at)
        return;

    if (self.burst_left <= 0)
        self.burst_left = rand_range(self.burst_min, self.burst_max);

    self.fire = true;
    self.hit = randomInt(100) < self.accuracy;
    self.burst_left -= 1;

    if (self.burst_left > 0)
        self.ready_at = now + self.burst_interval;
    else
        self.ready_at = now + rand_range(self.fire_pause_min, self.fire_pause_max);
}
