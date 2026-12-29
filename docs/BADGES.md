# Badges

All 16 work in the game already: they pay cash and are listed under Records > Badges. For them to show up on a player's profile they
have to be created on Roblox too.

1. Publish the game, then open create.roblox.com > Creations > Slipstream Streets > Engagement > Badges > Create a badge.
2. Take name, description and picture from the table. Upload the picture as it is; Roblox cuts it to a circle by itself.
3. Copy the badge's ID (the three dots, then Copy Asset ID).
4. Put the number behind the name from the last column in the list at the top of `src/shared/Scoring/Badges.luau`, or in Studio: ReplicatedStorage > Shared > Scoring > Badges.
   A 0 there means "not on Roblox yet".

On Roblox since 28 December 2026: First drive, Signed for, Two sets of keys, First past the post, Close shave, Slingshot, On a roll,
Sideways, Rain dance, Met the owner. Still to be made: Wrong way, Fifty thousand, Long haul, Regular, Haulier, Full garage.

Players only get them on Roblox once a place file with the numbers in it has been published. In Studio Roblox gives nobody a badge.
If Roblox does not answer, the game asks again three times, and once more whenever that player joins.

Roblox allows five new badges a day for free, and the day turns at midnight GMT. Ones beyond that cost 100 Robux each, so make the rest five at a time.
Whoever earned a badge before it was on Roblox gets it the next time they join.

| Name | Description | Picture | In `Badges.luau` |
|---|---|---|---|
| First drive | Finish your first run. | `art/badges/first.png` | `first` |
| Signed for | Deliver a load. | `art/badges/carrier.png` | `carrier` |
| Two sets of keys | Own two cars. | `art/badges/pair.png` | `pair` |
| First past the post | Win a race against somebody. | `art/badges/winner.png` | `winner` |
| Close shave | Squeeze past 100 cars. | `art/badges/shave.png` | `shave` |
| Slingshot | Pull out of 25 slipstreams. | `art/badges/sling.png` | `sling` |
| On a roll | Reach a combo of x8. | `art/badges/combo.png` | `combo` |
| Sideways | One drift of 8 seconds. | `art/badges/drift.png` | `drift` |
| Rain dance | 10 minutes in the rain. | `art/badges/rain.png` | `rain` |
| Wrong way | 5 minutes on the wrong side. | `art/badges/wrong.png` | `wrong` |
| Fifty thousand | 50,000 points in one run. | `art/badges/fifty.png` | `fifty` |
| Long haul | 20 km in one run. | `art/badges/far.png` | `far` |
| Regular | Come back 7 days in a row. | `art/badges/week.png` | `week` |
| Haulier | Deliver 25 loads. | `art/badges/haulier.png` | `haulier` |
| Full garage | Own every car. | `art/badges/collector.png` | `collector` |
| Met the owner | Be on the same server as Vixiie. | `art/badges/owner.png` | `owner` |

Met the owner goes to everybody who is on the same server as the user ID in `src/shared/Scoring/Owner.luau`. Its big moment waits until they
are not driving. To see it yourself: Admin menu > Meet me.
