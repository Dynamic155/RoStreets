# Money

Worked out from the rules, not yet measured with players. Compare with Analytics > Economy after the first test.

| | A minute | Ten minutes |
|---|---|---|
| Somebody new, careful, few tricks | $330 | $3,300 |
| Somebody good, combos most of the time | $960 | $9,600 |

On top of that: $1,000 once for the first drive, up to about $2,500 a day for the three jobs, $250 to $2,000 for coming back, and badges.

| What | Price | Somebody new | Somebody good |
|---|---|---|---|
| Starting money | $1,500 | | |
| Cannon exhaust, the first goal | $900 | at once | at once |
| Kei car, the cheapest | $4,000 | about 8 minutes | about 3 |
| Minivan | $8,000 | about 18 minutes | about 6 |
| Pickup | $20,000 | about 1 hour | about 20 |
| Supercar | $170,000 | about 8.5 hours | about 3 hours |
| Every car | $578,000 | about 29 hours | about 10 hours |

If the test shows that new players leave before the second car: lower the kei car in `Garage/Cars.luau`, or raise `Rewards.LESSON` in
`server/Rewards.luau`. Leave the points alone, since the leaderboards count them.

Races against somebody met on the road pay $300 (Pip) to $1,000 (Vesper) each, at most one every 32 seconds and 15 a run, with the run. Losing costs nothing.
Drift medals are worth $300, $700 and $1,200, gymkhana medals $400, $800 and $1,200 (and $250 for finishing), on top of the points of the run.
A full set of tires and an engine repair cost a share of the car's price, less for a car that is only a little worn. A used set is free but worn.

Deliveries with the lorry pay $500 to $620 a kilometre, which is about $670 to $830 a minute at 80 km/h, before points.
