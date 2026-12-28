# Passes and other things for Robux

All eight numbers are in `src/shared/Garage/Offers.luau`. An offer whose number is 0 says "Not on sale yet".

## Put them on sale

1. Publish the game (File > Publish to Roblox).
2. On create.roblox.com open Creations > Slipstream Streets > Monetization.
3. Under **Passes** make these four. Switch on "Item for Sale" and set the price.

| In `Offers.luau` | Name | Price | Picture |
|---|---|---|---|
| `passes.cash` | 2x Cash | 249 | `art/shop/pass_2x_cash.png` |
| `passes.vip` | VIP | 399 | `art/shop/pass_vip.png` |
| `passes.glow` | Underglow | 149 | `art/shop/pass_underglow.png` |
| `passes.plate` | Custom plate | 99 | `art/shop/pass_custom_plate.png` |

4. Under **Developer Products** make these four.

| In `Offers.luau` | Name | Price | Picture |
|---|---|---|---|
| `products.small` | $5,000 | 49 | `art/shop/product_cash_small.png` |
| `products.medium` | $20,000 | 149 | `art/shop/product_cash_medium.png` |
| `products.large` | $60,000 | 349 | `art/shop/product_cash_large.png` |
| `products.chance` | Second chance | 25 | `art/shop/product_second_chance.png` |

5. Copy the ID of each (the three dots, then Copy Asset ID) and put it behind `id =` in
   `src/shared/Garage/Offers.luau`, or in Studio: ReplicatedStorage > Shared > Garage > Offers.

The price on Roblox is the one that counts. The game asks for it and shows it.

## Texts for the pages

- **2x Cash:** Every run pays double, for good. Works together with the night bonus and VIP.
- **VIP:** The cruiser, a long car of its own. Crown wheels, a crown for the roof, candy paint, the royal wrap and gold on black number plates. Runs pay 20% more and nitrous refills 25% faster.
- **Underglow:** Neon light under your car, in 15 colours. With the colour mixer from the workshop, any colour.
- **Custom plate:** Write your own number plate, up to eight letters. Change it as often as you like.
- **Cash packs:** Cash to spend in the workshop.
- **Second chance:** Wrecked? Carry on with a fresh car and keep your points. Once a run. If you do not use it, it is kept.

## Try them without paying

Press P in the game and switch on "Every pass". It lasts until you leave, and gives you up to three second chances.
In Studio a purchase window is only a test and costs nothing.

## How it works

- `server/Store.luau` asks Roblox which passes a player owns when they join and right after buying. This is never saved.
- A product is handed out and saved first, and only then confirmed to Roblox. Receipts are remembered, so nothing is given twice.
- Words on a plate go through Roblox's text filter, also every time the player joins.
