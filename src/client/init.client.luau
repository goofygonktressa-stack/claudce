-- Ties the player's run to the visuals. Pickups are predicted here for instant feedback; the server pays the coins.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))
local Alive = require(script.Alive)
local Fx = require(script.Fx)
local Hud = require(script.Hud)
local Sfx = require(script.Sfx)

local player = Players.LocalPlayer
local action = ReplicatedStorage:WaitForChild("Action")
local notify = ReplicatedStorage:WaitForChild("Notify")
local GOLD = Color3.fromRGB(255, 208, 64)

Hud.start(function(name, argument)
	Sfx.play("Click")
	action:FireServer(name, argument)
end)
Hud.setRunning(false)

local run = nil -- this player's current run

local function attribute(name: string): number
	return player:GetAttribute(name) or 0
end

local function faceDownhill()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local eye = root.Position + Vector3.new(0, 7, 16)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, root.Position + Vector3.new(0, 1, -10))
	end
end

local function pickup(kind: string, s: number, gap: number, now: number, position: Vector3)
	Fx.collect(run.row, position)
	run.combo = now - run.lastPickup < Rules.COMBO_WINDOW and run.combo + 1 or 1
	run.lastPickup = now
	Fx.pickup(kind, position)
	Hud.combo(run.combo)
	if kind == "Boost" then
		run.boostUntil = now + Rules.BOOST_TIME
		Sfx.play("Riser", 2)
		Hud.popup("⚡ BOOST!", Color3.fromRGB(120, 255, 90))
		return
	elseif kind == "Magnet" then
		run.magnetUntil = now + Rules.MAGNET_TIME
		Sfx.play("Pop")
		Hud.popup("🧲 MAGNET!", Color3.fromRGB(255, 120, 150))
		return
	end
	local value = Rules.itemValue(kind, s)
		* Rules.coinMultiplier(attribute("Coin"), attribute("Rebirths"), attribute("Friends"), Rules.perks(player))
		* Rules.comboMultiplier(run.combo)
		* (gap < Rules.DANGER_GAP and 2 or 1)
		* (Rules.goldRush(now) and 2 or 1)
	Hud.popup("+" .. Hud.short(math.max(1, math.round(value))), kind == "Gem" and Color3.fromRGB(110, 235, 255) or GOLD)
	Hud.coinPunch()
	-- The pitch climbs with the combo.
	Sfx.play("Coin", kind == "Gem" and 1.6 or 1 + math.min(run.combo, 24) * 0.035)
end

local function onRunStart()
	local start = attribute("RunStart")
	if start > 0 then
		run = {
			start = start,
			seed = attribute("Seed"),
			row = 1,
			combo = 0,
			lastPickup = 0,
			boostUntil = 0,
			magnetUntil = 0,
			pad = 1,
		}
		Fx.clearItems()
		Hud.setRunning(true)
		Hud.banner("RUN!", Color3.new(1, 1, 1))
		Sfx.play("Down", 0.7)
	else
		run = nil
		Fx.clearItems()
		Hud.setRunning(false)
		Sfx.volume("Rumble", 0)
		Sfx.volume("Heartbeat", 0)
		Sfx.pitch("Music", 1)
	end
end
player:GetAttributeChangedSignal("RunStart"):Connect(onRunStart)

local shake = 0
local NOTICES = {}
function NOTICES.ended(info)
	if info.outcome == "left" then
		return
	end
	-- Let players enjoy the pancake before the card covers it.
	task.delay(info.outcome == "squashed" and 0.9 or 0, Hud.results, info)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if info.outcome == "won" then
		Sfx.fanfare(12)
	elseif info.newBest then
		Sfx.fanfare(6)
	else
		Sfx.play("Down")
	end
	if root and (info.outcome == "won" or info.newBest) then
		Fx.confetti(root.Position + Vector3.new(0, 5, 0))
	end
	task.delay(info.outcome == "won" and 4.2 or 1.8, function()
		if not run then
			faceDownhill()
		end
	end)
end
function NOTICES.zone(info)
	Hud.banner(info.reward > 0 and `{info.name}!  +{Hud.short(info.reward)} 💰` or `{info.name}!`)
	Sfx.fanfare(5)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		Fx.confetti(root.Position + root.AssemblyLinearVelocity * 0.25)
	end
end
function NOTICES.reward(info)
	Hud.banner(info.coins and `{info.title}  +{Hud.short(info.coins)} 💰` or info.title)
	Sfx.fanfare(8)
end
function NOTICES.squash(victim, distance)
	local root = victim.Character and victim.Character:FindFirstChild("HumanoidRootPart")
	if root then
		Fx.snowBurst(root.Position)
	end
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general then
		general:DisplaySystemMessage(`{victim.DisplayName} got flattened at {math.floor(distance)}m!`)
	end
	if victim == player then
		shake = 1.6
		Sfx.play("Pop", 0.5)
	end
end
notify.OnClientEvent:Connect(function(kind, ...)
	NOTICES[kind](...)
end)

local function watch(other: Player)
	local function refresh()
		if other.Character then
			Fx.trail(other.Character, other:GetAttribute("Rebirths") or 0, other:GetAttribute("PassVip"))
		end
	end
	local function onCharacter(character)
		refresh()
		Alive.addFeet(other, character)
	end
	other.CharacterAdded:Connect(onCharacter)
	other:GetAttributeChangedSignal("Rebirths"):Connect(refresh)
	other:GetAttributeChangedSignal("PassVip"):Connect(refresh)
	if other.Character then
		task.spawn(onCharacter, other.Character)
	end
end
Players.PlayerAdded:Connect(watch)
for _, other in Players:GetPlayers() do
	watch(other)
end
Players.PlayerRemoving:Connect(function(other)
	Fx.removeBall(other)
	Alive.removeFeet(other)
end)

local lastZone = 0
local wasGold = false
local frontWhenIdle = -Rules.HEAD_START

local function drawBalls(now: number)
	for _, other in Players:GetPlayers() do
		local start = other:GetAttribute("RunStart") or 0
		if start > 0 then
			local front = Rules.ballAt(now - start, other:GetAttribute("Rebirths") or 0)
			Fx.drawBall(other, front, other == player, true)
		elseif other == player then
			Fx.drawBall(other, frontWhenIdle, true, false)
		else
			Fx.removeBall(other)
		end
	end
end

local function updateRun(s: number, x: number, now: number, position: Vector3)
	local front = Rules.ballAt(now - run.start, attribute("Rebirths"))
	local gap = s - front
	local radius = now < run.magnetUntil and 80
		or Rules.magnetRadius(attribute("Magnet"), player:GetAttribute("PassMagnet"))
	while run.row * Rules.ROW_GAP <= s do
		local kind = Rules.itemAt(run.row, run.seed)
		if kind and math.abs(x - Rules.pathX(run.row)) <= radius then
			pickup(kind, s, gap, now, position)
		end
		run.row += 1
	end
	if run.combo > 0 and now - run.lastPickup > Rules.COMBO_WINDOW then
		run.combo = 0
		Hud.combo(0)
	end
	while run.pad <= Rules.PAD_COUNT and s >= Rules.padAt(run.pad) - 5 do
		local padS, padX = Rules.padAt(run.pad)
		if math.abs(x - padX) > 7 or s > padS + 6 then
			if s <= padS + 6 then
				break -- still beside it, the player may step on
			end
		else
			local root = player.Character.HumanoidRootPart
			local velocity = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(velocity.X, 85, velocity.Z)
			Hud.popup("BOING!", Color3.fromRGB(120, 190, 255))
			Sfx.play("Pop", 1.3)
		end
		run.pad += 1
	end
	Hud.run(s, front, attribute("Best"))
	Fx.mirror(Hud.mirror, gap, front)
	local closeness = math.clamp((70 - gap) / 70, 0, 1)
	Sfx.volume("Rumble", 0.15 + closeness * 0.9)
	Sfx.volume("Heartbeat", closeness > 0.4 and closeness * 0.8 or 0)
	-- The music speeds up as the ball closes in.
	Sfx.pitch("Music", 1 + closeness * 0.14)
	shake = math.max(shake, closeness * closeness * 0.5)
end

-- Runs after the camera script, so the shake is added on top.
RunService:BindToRenderStep("Snowball", Enum.RenderPriority.Camera.Value + 1, function(delta)
	local camera = workspace.CurrentCamera
	local now = workspace:GetServerTimeNow()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")

	drawBalls(now)
	Fx.moveSnow(camera.CFrame)
	if root then
		local s, x = Rules.toTrack(root.Position)
		if run then
			updateRun(s, x, now, root.Position)
		end
		local zone = Rules.zoneAt(s)
		if zone ~= lastZone then
			lastZone = zone
			Fx.setZone(zone)
			Fx.setWeather(zone)
			Hud.mirror.BackgroundColor3 = Fx.haze(zone)
			Sfx.ambience(zone)
		end
		-- From the lobby the first coins are visible; after a squash none are, so nothing hides the pancake.
		Fx.drawItems(run and run.row or s > 0 and Rules.LENGTH or 1, run and run.seed or 0, os.clock(), root.Position)
		Fx.streaks(camera.CFrame, run and math.clamp((root.AssemblyLinearVelocity.Magnitude - 30) * 1.2, 0, 45) or 0)
		Alive.update(delta, now, zone)
	end

	local gold = Rules.goldRush(now)
	if gold and not wasGold then
		Hud.banner("GOLD RUSH! x2 COINS FOR EVERYONE")
	end
	wasGold = gold

	local boosted = run and now < run.boostUntil
	local fov = run and 74 + math.min(attribute("Speed") * 0.15, 8) + (boosted and 14 or 0) or 70
	camera.FieldOfView += (fov - camera.FieldOfView) * math.min(delta * 6, 1)
	if shake > 0.01 and not GuiService.ReducedMotionEnabled then
		local clock = os.clock() * 24
		camera.CFrame *= CFrame.Angles(math.noise(clock, 0) * shake * 0.06, math.noise(0, clock) * shake * 0.06, 0)
		shake *= math.exp(-delta * 4)
	end
end)

-- A first-time player gets one clear instruction.
task.spawn(function()
	while not player:GetAttribute("Best") do
		task.wait()
	end
	if attribute("Best") == 0 then
		Hud.banner("Run through the gate and don't look back!", Color3.new(1, 1, 1))
	end
end)

if attribute("RunStart") > 0 then
	onRunStart()
end
