-- Self-check for the game math. Run in Studio with: require(game.ServerStorage.Tests["Rules.spec"])()
local Rules = require(game:GetService("ReplicatedStorage").Shared.Rules)

-- Plays the economy like an average player: grabs 70% of items, buys the cheapest useful upgrade.
local function simulate()
	local coins, speed, coin, best, seconds, runs = 0, 0, 0, 0, 0, 0
	local reached = {}
	local mission, progress, gift, giftAt = 0, 0, 1, Rules.GIFT_TIMES[1]
	local function advance(track: string, amount: number)
		local wanted, target = Rules.mission(mission)
		if track == wanted then
			progress += amount
			if progress >= target then
				mission, progress = mission + 1, 0
				coins += Rules.missionReward(speed)
			end
		end
	end
	while best < Rules.LENGTH and runs < 1000 do
		runs += 1
		local s, t, boost = 0, 0, 0
		while s < Rules.LENGTH and Rules.ballAt(t, 0) < s do
			t += 0.1
			local moved = Rules.speed(speed) * (t < boost and Rules.BOOST_SPEED or 1) * 0.1
			s += moved
			local row = math.floor(s / Rules.ROW_GAP)
			if row > math.floor((s - moved) / Rules.ROW_GAP) and row % 10 < 7 then
				local kind = Rules.itemAt(row, runs)
				if kind == "Boost" then
					boost = t + Rules.BOOST_TIME
					advance("Boosts", 1)
				elseif kind == "Coin" or kind == "Gem" then
					coins += Rules.itemValue(kind, s) * Rules.coinMultiplier(coin, 0, 0, 1) * 1.2
					advance("Coins", 1)
				end
			end
		end
		best = math.max(best, math.min(s, Rules.LENGTH))
		coins += best * 0.1 * Rules.ZONES[Rules.zoneAt(s)].coin * Rules.coinMultiplier(coin, 0, 0, 1)
		seconds += t + 14 -- time to get back and shop
		advance("Meters", s)
		advance("Risky", 4)
		advance("Combo", 12)
		if seconds >= giftAt then
			gift = math.min(gift + 1, #Rules.GIFT_TIMES)
			giftAt = seconds + Rules.GIFT_TIMES[gift]
			coins += Rules.giftReward(speed)
		end
		for index, zone in Rules.ZONES do
			if best >= zone.start and not reached[index] then
				reached[index] = seconds / 60
				coins += zone.bonus
			end
		end
		while true do
			local kind = Rules.cost("Coin", coin) < Rules.cost("Speed", speed) and "Coin" or "Speed"
			local level = kind == "Coin" and coin or speed
			if coins < Rules.cost(kind, level) or level >= Rules.MAX_LEVEL[kind] then
				break
			end
			coins -= Rules.cost(kind, level)
			if kind == "Coin" then
				coin += 1
			else
				speed += 1
			end
		end
		if runs == 1 then
			assert(speed + coin >= 1, "the first run must pay for an upgrade")
		end
	end
	return {
		minutes = seconds / 60,
		runs = runs,
		speed = speed,
		coin = coin,
		missions = mission,
		best = best,
		reached = reached,
	}
end

return function()
	for _, s in { -50, 0, 1, 777, 5200 } do
		local back, x = Rules.toTrack(Rules.toWorld(s, 12, 3))
		assert(math.abs(back - s) < 0.01 and math.abs(x - 12) < 0.01, "position math must round-trip at " .. s)
	end

	assert(
		Rules.zoneAt(-20) == 1 and Rules.zoneAt(399) == 1 and Rules.zoneAt(400) == 2 and Rules.zoneAt(9999) == 6,
		"zone edges"
	)

	for row = 1, Rules.LENGTH / Rules.ROW_GAP do
		assert(Rules.itemAt(row, 5) == Rules.itemAt(row, 5), "server and client must see the same item")
		assert(math.abs(Rules.pathX(row)) <= Rules.TRACK_HALF - 5, "coins must be on the track")
	end
	for step = 1, Rules.LENGTH // Rules.OBSTACLE_GAP do
		local trail = Rules.pathX(math.round(step * Rules.OBSTACLE_GAP / Rules.ROW_GAP))
		for _, x in Rules.obstaclesAt(step) do
			assert(math.abs(x - trail) >= 13, "obstacle on the coin trail at step " .. step)
			assert(math.abs(x) <= Rules.TRACK_HALF, "obstacle off the track at step " .. step)
		end
	end

	assert(Rules.ballAt(0, 0) == -Rules.HEAD_START, "the ball starts behind")
	assert(Rules.ballAt(30, 1) > Rules.ballAt(30, 0), "rebirth makes the ball faster")
	assert(Rules.goldRush(240) and not Rules.goldRush(60), "gold rush window")
	for kind, max in Rules.MAX_LEVEL do
		for level = 1, max do
			assert(Rules.cost(kind, level) > Rules.cost(kind, level - 1), kind .. " prices must rise")
		end
	end

	local result = simulate()
	assert(result.best >= Rules.LENGTH, "the finish must be reachable")
	assert(result.minutes > 20 and result.minutes < 90, "first finish took " .. result.minutes .. " minutes")
	return result
end
