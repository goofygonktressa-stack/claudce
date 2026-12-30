# Outrun a Giant Snowball

A Roblox game. Run down the hill, grab coins, buy speed, and don't get flattened.

## Play it

```bash
rojo build -o claudce.rbxl
```

Open `claudce.rbxl` in Roblox Studio and press Play. To edit the code while Studio is open, run `rojo serve` and connect with the Rojo plugin.

## Put it on Roblox

1. In Studio: **File > Publish to Roblox**. Progress only saves after publishing.
2. To test saving inside Studio: **File > Game Settings > Security > Enable Studio Access to API Services**.
3. On [Creator Hub](https://create.roblox.com/dashboard/creations), open the game, go to **Monetization > Passes** and create three passes: 2x Coins, Super Magnet, VIP. Create one **Developer Product** for the coin pack. You choose the prices.
4. Copy each ID into the `PASTE IDS HERE` section of `src/shared/Rules.luau`, build and publish again.

Until an ID is filled in, players do not see that item in the shop. Studio shows all of them.

## Where things are

| File | What it does |
|------|--------------|
| `src/shared/Rules.luau` | All numbers: speeds, prices, zones, skins, passes |
| `src/server/init.server.luau` | Runs, coins, missions, rebirths |
| `src/server/World.luau` | Builds the hill, lobby and finish |
| `src/server/Data.luau` | Saves progress and the leaderboard |
| `src/server/Store.luau` | Game passes and the coin pack |
| `src/client/Fx.luau` | Snowballs, coins, weather, lighting |
| `src/client/Alive.luau` | Swaying trees, penguins, fairy lights, foot puffs |
| `src/client/Hud.luau` | Buttons and menus |

## Check the game math

After changing numbers in `Rules.luau`, press Play and run this in the server command bar. It fails if the finish becomes too easy or too hard.

```lua
require(game.ServerStorage.Tests["Rules.spec"])()
```
