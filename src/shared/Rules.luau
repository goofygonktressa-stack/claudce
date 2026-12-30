-- All game math and tuning. Pure functions, so the server decides and the client predicts the same result.
local Rules = {}

Rules.LENGTH = 5200
Rules.TRACK_HALF = 38
Rules.ROW_GAP = 12
Rules.OBSTACLE_GAP = 44
Rules.ORIGIN = Vector3.new(0, 1500, 0)
Rules.LOBBY_LENGTH = 130
Rules.BOOST_SPEED = 1.5
Rules.BOOST_TIME = 2.5
Rules.MAGNET_TIME = 6
Rules.COMBO_WINDOW = 2.5
Rules.DANGER_GAP = 22
Rules.HEAD_START = 30
Rules.MAX_LEVEL = { Speed = 90, Coin = 40, Magnet = 12 }
-- Seconds of playing before each free gift; the last one repeats.
Rules.GIFT_TIMES = { 120, 240, 360, 480, 600 }

Rules.ZONES = {
	{ name = "Snowy Pines", start = 0, coin = 1, bonus = 0, decor = "Pine" },
	{ name = "Frozen Lake", start = 400, coin = 2, bonus = 150, decor = "Ice" },
	{ name = "Candy Canyon", start = 1000, coin = 4, bonus = 600, decor = "Candy" },
	{ name = "Autumn Woods", start = 1800, coin = 7, bonus = 2000, decor = "Autumn" },
	{ name = "Lava Rift", start = 2800, coin = 12, bonus = 6000, decor = "Lava" },
	{ name = "Starlight Peak", start = 4000, coin = 20, bonus = 15000, decor = "Star" },
}

-- PASTE IDS HERE. Create these on your published game in Creator Hub, then replace each 0.
-- A pass with id 0 is hidden from players.
Rules.PASSES = {
	Double = { id = 0, title = "2x Coins", text = "Double coins, forever", icon = "💰" },
	Magnet = { id = 0, title = "Super Magnet", text = "Reach much farther", icon = "🧲" },
	Vip = { id = 0, title = "VIP", text = "+20% coins, Diamond skin, rainbow trail", icon = "👑" },
}
Rules.PASS_ORDER = { "Double", "Magnet", "Vip" }
Rules.COIN_PACK_ID = 0

-- Snowball looks, unlocked by best distance (or a pass).
Rules.SKINS = {
	{ name = "Snow", need = 0, color = Color3.fromRGB(240, 247, 255), material = Enum.Material.Snow },
	{ name = "Frost", need = 400, color = Color3.fromRGB(120, 215, 255), material = Enum.Material.Ice },
	{ name = "Bubblegum", need = 1000, color = Color3.fromRGB(255, 130, 200), material = Enum.Material.SmoothPlastic },
	{ name = "Pumpkin", need = 1800, color = Color3.fromRGB(255, 135, 35), material = Enum.Material.SmoothPlastic },
	{ name = "Magma", need = 2800, color = Color3.fromRGB(255, 80, 30), material = Enum.Material.CrackedLava },
	{ name = "Galaxy", need = 4000, color = Color3.fromRGB(110, 70, 235), material = Enum.Material.Neon },
	{ name = "Golden", need = 5200, color = Color3.fromRGB(255, 200, 60), material = Enum.Material.Foil },
	{ name = "Diamond", need = 0, pass = "Vip", color = Color3.fromRGB(150, 245, 255), material = Enum.Material.Foil },
}

local MISSIONS = {
	{ track = "Coins", base = 25, text = "Grab %d coins" },
	{ track = "Meters", base = 600, text = "Run %dm in total" },
	{ track = "Risky", base = 6, text = "Grab %d RISKY coins" },
	{ track = "Boosts", base = 3, text = "Use %d boosts" },
	{ track = "Combo", base = 12, text = "Reach a x%d combo" },
}

-- Missions repeat forever and slowly get bigger.
function Rules.mission(index: number): (string, number, string)
	local info = MISSIONS[index % #MISSIONS + 1]
	local target = math.floor(info.base * (1 + 0.5 * math.min(index // #MISSIONS, 8)))
	return info.track, target, info.text:format(target)
end

local ANGLE = math.rad(14)
local DOWN = Vector3.new(0, -math.sin(ANGLE), -math.cos(ANGLE))
local NORMAL = Vector3.new(0, math.cos(ANGLE), -math.sin(ANGLE))

-- s = distance down the hill (negative is the flat lobby), x = sideways, h = height above the ground.
function Rules.toWorld(s: number, x: number, h: number): Vector3
	if s < 0 then
		return Rules.ORIGIN + Vector3.new(x, h, -s)
	end
	return Rules.ORIGIN + DOWN * s + NORMAL * h + Vector3.new(x, 0, 0)
end

function Rules.toTrack(position: Vector3): (number, number)
	local offset = position - Rules.ORIGIN
	if offset.Z > 0 then
		return -offset.Z, offset.X
	end
	return offset:Dot(DOWN), offset.X
end

function Rules.frame(s: number, x: number, h: number): CFrame
	local position = Rules.toWorld(s, x, h)
	return s < 0 and CFrame.new(position) or CFrame.new(position) * CFrame.Angles(-ANGLE, 0, 0)
end

function Rules.zoneAt(s: number): number
	for index = #Rules.ZONES, 1, -1 do
		if s >= Rules.ZONES[index].start then
			return index
		end
	end
	return 1
end

function Rules.speed(level: number): number
	return 22 + level
end

function Rules.magnetRadius(level: number, superMagnet: boolean?): number
	return 6 + level + (superMagnet and 8 or 0)
end

-- Where the front of the snowball is, t seconds after the run started.
function Rules.ballAt(t: number, rebirths: number): number
	return -Rules.HEAD_START + 16 * t + 0.7 * (1 + 0.08 * rebirths) * t * t
end

function Rules.ballRadius(s: number): number
	return math.clamp(16 + s / 200, 16, 32)
end

function Rules.cost(kind: string, level: number): number
	if kind == "Speed" then
		return math.floor(18 * 1.27 ^ level)
	elseif kind == "Coin" then
		return math.floor(100 * 1.6 ^ level)
	end
	return math.floor(80 * 1.9 ^ level)
end

function Rules.coinMultiplier(coinLevel: number, rebirths: number, friends: number, perks: number): number
	return (1 + 0.1 * coinLevel) * (1 + rebirths) * (1 + 0.1 * math.min(friends, 3)) * perks
end

-- Bonus from game passes. Works on the server and the client, because ownership is a player attribute.
function Rules.perks(player: Player): number
	return (player:GetAttribute("PassDouble") and 2 or 1) * (player:GetAttribute("PassVip") and 1.2 or 1)
end

function Rules.skinOpen(player: Player, index: number): boolean
	local skin = Rules.SKINS[index]
	if skin.pass then
		return player:GetAttribute("Pass" .. skin.pass) == true
	end
	return (player:GetAttribute("Best") or 0) >= skin.need
end

function Rules.missionReward(speedLevel: number): number
	return math.max(30, math.floor(Rules.cost("Speed", speedLevel) * 0.5))
end

function Rules.giftReward(speedLevel: number): number
	return math.max(60, Rules.cost("Speed", speedLevel))
end

function Rules.coinPack(speedLevel: number): number
	return math.max(1000, Rules.cost("Speed", speedLevel) * 15)
end

function Rules.comboMultiplier(combo: number): number
	return 1 + math.min(combo, 50) * 0.02
end

-- The coin trail has a fixed shape, so players can learn the hill.
function Rules.pathX(row: number): number
	return math.clamp(math.noise(row * 0.13, 7.3) * 60, -30, 30)
end

-- What is on this row for this run. The seed changes every run.
function Rules.itemAt(row: number, seed: number): string?
	local s = row * Rules.ROW_GAP
	if row < 2 or s > Rules.LENGTH - 20 then
		return nil
	end
	if row == 9 then
		return "Boost" -- every first run gets a burst of speed
	end
	local roll = Random.new(seed * 1000 + row):NextNumber()
	if roll < 0.02 then
		return "Magnet"
	elseif roll < 0.055 then
		return "Boost"
	elseif roll < 0.095 then
		return "Gem"
	end
	return row % 14 < 11 and "Coin" or nil
end

function Rules.itemValue(kind: string, s: number): number
	local base = Rules.ZONES[Rules.zoneAt(s)].coin
	return kind == "Gem" and base * 10 or base
end

-- Obstacles never sit on the coin trail. Later zones have two per step.
function Rules.obstaclesAt(step: number): { number }
	local s = step * Rules.OBSTACLE_GAP
	if s < 130 or s > Rules.LENGTH - 60 then
		return {}
	end
	local rng = Random.new(step + 500)
	local trail = Rules.pathX(math.round(s / Rules.ROW_GAP))
	local spots = {}
	for _ = 1, Rules.zoneAt(s) >= 3 and 2 or 1 do
		local x = rng:NextNumber(-32, 32)
		if math.abs(x - trail) < 13 then
			x = trail > 0 and trail - 22 or trail + 22
		end
		table.insert(spots, x)
	end
	return spots
end

-- Jump pads sit on the coin trail.
Rules.PAD_COUNT = 15
function Rules.padAt(index: number): (number, number)
	local row = 22 + (index - 1) * 28
	return (row + 0.5) * Rules.ROW_GAP, Rules.pathX(row)
end

-- Double coins for everyone, 45 seconds out of every 4 minutes.
function Rules.goldRush(now: number): boolean
	return now % 240 < 45
end

return Rules
