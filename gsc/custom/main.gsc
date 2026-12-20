#include library\math;

main()
{
    level.score = triangular(8);
    level thread await_bonus();
    level thread award_bonus();
    return level.score;
}

await_bonus()
{
    self endon("stop_demo");
    self waittill("bonus");
    self.score += library\math::triangular(3);
}

award_bonus()
{
    wait 0.10;
    self notify("bonus");
}

mark_target()
{
    self.activated = true;
    return self.activated;
}
