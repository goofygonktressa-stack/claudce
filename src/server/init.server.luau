-- Runs the game. The server alone decides runs, pickups, squashes and coins.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rules = require(ReplicatedStorage.Shared.Rules)
local Data = require(script.Data)
local Store = require(script.Store)
local World = require(script.World)

Players.RespawnTime = 2
-- Runners pass through each other instead of blocking.
PhysicsService:RegisterCollisionGroup("Runners")
PhysicsService:CollisionGroupSetCollidable("Runners", "Runners", false)

local action = Instance.new("RemoteEvent") -- client asks: buy, rebirth, gift
action.Name = "Action"
action.Parent = ReplicatedStorage
local notify = Instance.new("RemoteEvent") -- server tells: ended, zone, reward, squash
notify.Name = "Notify"
notify.Parent = ReplicatedStorage

local topBoard = World.build()

local runs = {} -- players on the hill
local busy = {} -- players being squashed or celebrating
local friends = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function sync(player: Player)
	local profile = Data.get(player)
	if not profile then
		return
	end
	for _, key in
		{
			"Coins",
			"Best",
			"Wins",
			"Speed",
			"Coin",
			"Magnet",
			"Rebirths",
			"CanRebirth",
			"Mission",
			"MissionProgress",
		}
	do
		player:SetAttribute(key, profile[key])
	end
	-- A pass skin goes back to plain snow while the pass is not active, but the choice stays saved.
	player:SetAttribute("Skin", Rules.skinOpen(player, profile.Skin) and profile.Skin or 1)
	player:SetAttribute("Friends", friends[player] or 0)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Best.Value = math.floor(profile.Best)
		stats.Wins.Value = profile.Wins
	end
end

local function multiplier(player: Player, profile): number
	return Rules.coinMultiplier(profile.Coin, profile.Rebirths, friends[player] or 0, Rules.perks(player))
end

local function addCoins(player: Player, amount: number): number
	local profile = Data.get(player)
	amount = math.floor(amount)
	profile.Coins += amount
	player:SetAttribute("Coins", profile.Coins)
	return amount
end

local function missionProgress(player: Player, track: string, amount: number)
	local profile = Data.get(player)
	local wanted, target, text = Rules.mission(profile.Mission)
	if track ~= wanted then
		return
	end
	-- A combo is a record to reach; everything else adds up.
	local progress = track == "Combo" and math.max(profile.MissionProgress, amount) or profile.MissionProgress + amount
	if progress >= target then
		profile.Mission += 1
		progress = 0
		local reward = addCoins(player, Rules.missionReward(profile.Speed))
		notify:FireClient(player, "reward", { title = `MISSION DONE: {text}!`, coins = reward })
		player:SetAttribute("Mission", profile.Mission)
	end
	profile.MissionProgress = progress
	player:SetAttribute("MissionProgress", math.floor(progress))
end

local function setWalkSpeed(player: Player, boosted: boolean)
	local profile = Data.get(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if profile and humanoid then
		humanoid.WalkSpeed = Rules.speed(profile.Speed) * (boosted and Rules.BOOST_SPEED or 1)
	end
end

local PANCAKE = { BodyHeightScale = 0.15, BodyWidthScale = 1.9, BodyDepthScale = 1.9 }
local function setFlat(character: Model, flat: boolean)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	for name, squashed in PANCAKE do
		local scale = humanoid and humanoid:FindFirstChild(name)
		if scale then
			local normal = scale:GetAttribute("Normal") or scale.Value
			scale:SetAttribute("Normal", normal)
			scale.Value = flat and squashed or normal
		end
	end
end

local function toLobby(player: Player)
	local character = player.Character
	if not character then
		return
	end
	setFlat(character, false)
	character:PivotTo(CFrame.new(Rules.toWorld(-45, math.random(-9, 9), 4)))
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = false
	end
	setWalkSpeed(player, false)
end

local function startRun(player: Player)
	Store.refresh(player)
	runs[player] = {
		start = now(),
		seed = math.random(1, 100000),
		row = 1,
		far = 0,
		combo = 0,
		lastPickup = 0,
		boostUntil = 0,
		magnetUntil = 0,
		boosted = false,
		coins = 0,
		zone = 1,
	}
	player:SetAttribute("Seed", runs[player].seed)
	player:SetAttribute("RunStart", runs[player].start)
end

-- outcome: "squashed", "won" or "left"
local function endRun(player: Player, outcome: string)
	local run = runs[player]
	runs[player] = nil
	player:SetAttribute("RunStart", 0)
	local profile = Data.get(player)
	if not (run and profile) then
		return
	end

	local distance = math.min(run.far, Rules.LENGTH)
	local previousBest = profile.Best
	if outcome ~= "left" then
		local zone = Rules.ZONES[Rules.zoneAt(distance)]
		local bonus = distance * 0.1 * zone.coin * multiplier(player, profile)
		if outcome == "won" then
			profile.Wins += 1
			profile.CanRebirth = true
			bonus *= 3
		end
		run.coins += addCoins(player, bonus)
	end
	profile.Best = math.max(profile.Best, distance)
	sync(player)
	setWalkSpeed(player, false)
	notify:FireClient(player, "ended", {
		outcome = outcome,
		distance = distance,
		coins = run.coins,
		newBest = distance > previousBest and previousBest > 0,
		best = profile.Best,
	})
	if outcome == "left" then
		return
	end

	busy[player] = true
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and outcome == "squashed" then
		root.Anchored = true
		setFlat(character, true)
		local s, x = Rules.toTrack(root.Position)
		character:PivotTo(Rules.frame(s, x, 0.7)) -- flat on the snow, even if caught in the air
		notify:FireAllClients("squash", player, distance)
	end
	task.delay(outcome == "won" and 4 or 1.6, function()
		busy[player] = nil
		if player.Parent and player.Character == character then
			toLobby(player)
		end
	end)
end

local function collect(player: Player, run, profile, kind: string, s: number, gap: number, time: number)
	run.combo = time - run.lastPickup < Rules.COMBO_WINDOW and run.combo + 1 or 1
	run.lastPickup = time
	if kind == "Boost" then
		run.boostUntil = time + Rules.BOOST_TIME
		missionProgress(player, "Boosts", 1)
	elseif kind == "Magnet" then
		run.magnetUntil = time + Rules.MAGNET_TIME
	else
		local value = Rules.itemValue(kind, s) * multiplier(player, profile) * Rules.comboMultiplier(run.combo)
		if gap < Rules.DANGER_GAP then
			value *= 2
			missionProgress(player, "Risky", 1)
		end
		if Rules.goldRush(time) then
			value *= 2
		end
		run.coins += addCoins(player, math.max(1, math.round(value)))
		missionProgress(player, "Coins", 1)
	end
	missionProgress(player, "Combo", run.combo)
end

local function step(player: Player)
	local profile = Data.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local run = runs[player]
	if not (profile and root and humanoid and humanoid.Health > 0) then
		if run then
			endRun(player, "left")
		end
		return
	end
	if busy[player] then
		return
	end

	local s, x = Rules.toTrack(root.Position)
	if not run then
		if s > 60 then
			toLobby(player)
		elseif s > 2 then
			startRun(player)
		end
		return
	end

	local time = now()
	local elapsed = time - run.start
	-- Farther than their speed allows means teleporting or speed hacking. The slack covers lag.
	local limit = 40 + Rules.speed(profile.Speed) * Rules.BOOST_SPEED * 1.1 * elapsed
	if s > limit or s < -4 or math.abs(x) > Rules.TRACK_HALF + 15 then
		endRun(player, "left")
		if s > 0 then
			toLobby(player)
		end
		return
	end

	run.far = math.max(run.far, s)
	-- The player's position reaches the server late, so the ball is judged slightly late too.
	local gap = s - Rules.ballAt(elapsed - 0.15, profile.Rebirths)

	local radius = time < run.magnetUntil and 80
		or Rules.magnetRadius(profile.Magnet, player:GetAttribute("PassMagnet"))
	while run.row * Rules.ROW_GAP <= s do
		local kind = Rules.itemAt(run.row, run.seed)
		if kind and math.abs(x - Rules.pathX(run.row)) <= radius then
			collect(player, run, profile, kind, s, gap, time)
		end
		run.row += 1
		missionProgress(player, "Meters", Rules.ROW_GAP)
	end

	local boosted = time < run.boostUntil
	if boosted ~= run.boosted then
		run.boosted = boosted
		setWalkSpeed(player, boosted)
	end

	local zone = Rules.zoneAt(s)
	if zone > run.zone then
		run.zone = zone
		local info = Rules.ZONES[zone]
		local reward = 0
		if profile.Best < info.start then
			profile.Best = info.start
			reward = addCoins(player, info.bonus * (1 + profile.Rebirths))
			run.coins += reward
		end
		notify:FireClient(player, "zone", { name = info.name, reward = reward })
	end

	if s >= Rules.LENGTH then
		endRun(player, "won")
	elseif gap < 1 then
		endRun(player, "squashed")
	end
end

local function giveDaily(player: Player, profile)
	local today = os.time() // 86400
	if today <= profile.LastDay then
		return
	end
	-- Missing a day never resets this: coming back should feel good, not like a punishment.
	profile.Days += 1
	profile.LastDay = today
	local reward = addCoins(player, 60 * math.min(profile.Days, 7) * (1 + profile.Rebirths))
	notify:FireClient(player, "reward", { title = `DAY {profile.Days} GIFT!`, coins = reward })
end

local ACTIONS = {}
function ACTIONS.buy(player, profile, kind)
	if type(kind) ~= "string" or not Rules.MAX_LEVEL[kind] or profile[kind] >= Rules.MAX_LEVEL[kind] then
		return
	end
	local cost = Rules.cost(kind, profile[kind])
	if profile.Coins < cost then
		return
	end
	profile.Coins -= cost
	profile[kind] += 1
	sync(player)
	setWalkSpeed(player, runs[player] ~= nil and runs[player].boosted)
end
function ACTIONS.rebirth(player, profile)
	if not profile.CanRebirth or runs[player] then
		return
	end
	profile.Rebirths += 1
	profile.CanRebirth = false
	profile.Coins, profile.Speed, profile.Coin, profile.Magnet = 0, 0, 0, 0
	sync(player)
	setWalkSpeed(player, false)
	notify:FireClient(player, "reward", { title = `REBIRTH {profile.Rebirths}! x{profile.Rebirths + 1} COINS FOREVER` })
end
function ACTIONS.skin(player, profile, index)
	if type(index) == "number" and Rules.SKINS[index] and Rules.skinOpen(player, index) then
		profile.Skin = index
		player:SetAttribute("Skin", index)
	end
end
function ACTIONS.pass(player, _, key)
	Store.prompt(player, key)
end
function ACTIONS.gift(player, profile)
	if now() < player:GetAttribute("GiftAt") then
		return
	end
	local index = player:GetAttribute("GiftIndex")
	local reward = addCoins(player, Rules.giftReward(profile.Speed))
	player:SetAttribute("GiftIndex", index + 1)
	player:SetAttribute("GiftAt", now() + Rules.GIFT_TIMES[math.min(index + 1, #Rules.GIFT_TIMES)])
	notify:FireClient(player, "reward", { title = "FREE GIFT!", coins = reward })
end

action.OnServerEvent:Connect(function(player, name, argument)
	local profile = Data.get(player)
	local handler = type(name) == "string" and ACTIONS[name]
	if profile and handler then
		handler(player, profile, argument)
	end
end)

local function countFriends()
	local everyone = Players:GetPlayers()
	for _, player in everyone do
		local count = 0
		for _, other in everyone do
			if other ~= player then
				local success, isFriend = pcall(player.IsFriendsWithAsync, player, other.UserId)
				if success and isFriend then
					count += 1
				end
			end
		end
		if player.Parent then
			friends[player] = count
			sync(player)
		end
	end
end

local function onCharacter(player: Player, character: Model)
	busy[player] = nil
	local function setGroup(descendant)
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "Runners"
		end
	end
	character.DescendantAdded:Connect(setGroup)
	for _, descendant in character:GetDescendants() do
		setGroup(descendant)
	end
	character:WaitForChild("Humanoid")
	setWalkSpeed(player, false)
end

local function onPlayer(player: Player)
	player:SetAttribute("RunStart", 0)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end

	local profile = Data.load(player)
	if not player.Parent then
		Data.release(player)
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Best", "Wins" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
	player:SetAttribute("GiftIndex", 1)
	player:SetAttribute("GiftAt", now() + Rules.GIFT_TIMES[1])
	Store.refresh(player)
	giveDaily(player, profile)
	sync(player)
	setWalkSpeed(player, false)
	countFriends()
end

Store.start(sync, function(player)
	notify:FireClient(player, "reward", { title = "THANK YOU!" })
end)

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	if runs[player] then
		endRun(player, "left")
	end
	Data.release(player)
	runs[player], busy[player], friends[player] = nil, nil, nil
	countFriends()
end)

RunService.Heartbeat:Connect(function()
	for _, player in Players:GetPlayers() do
		step(player)
	end
end)

game:BindToClose(function()
	local waiting = 0
	for _, player in Players:GetPlayers() do
		waiting += 1
		task.spawn(function()
			Data.save(player)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end)

while true do
	-- Refresh the board every 30 seconds and save every 2 minutes.
	for _ = 1, 4 do
		task.wait(5)
		topBoard.Text = "TOP RUNNERS\n" .. table.concat(Data.topRunners(), "\n")
		task.wait(25)
	end
	for _, player in Players:GetPlayers() do
		task.spawn(Data.save, player)
	end
end
