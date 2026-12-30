-- Small touches that make the hill feel alive. Budget: only things near the camera move, 30 times a second.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Rules = require(ReplicatedStorage.Shared.Rules)
local Sfx = require(script.Parent.Sfx)

local Alive = {}

local STEP = 1 / 30
local BUCKET = 40
local folder = Instance.new("Folder")
folder.Name = "ClientAlive"
folder.Parent = workspace

local function onPhone(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- ===== Trees, crystals and lollipops: sway in the wind, shiver when runners pass, bow to the snowball =====

local buckets = {}

local function addSway(model: Instance)
	local base = model:GetAttribute("Base")
	if not base then
		return
	end
	local s, x = Rules.toTrack(base.Position)
	local entry = { model = model, base = base, s = s, x = x, parts = {}, offsets = {}, pitch = 0, roll = 0, vp = 0, vr = 0 }
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(entry.parts, p)
			table.insert(entry.offsets, base:ToObjectSpace(p.CFrame))
		end
	end
	local index = s // BUCKET
	buckets[index] = buckets[index] or {}
	buckets[index][model] = entry
end
CollectionService:GetInstanceAddedSignal("Sway"):Connect(addSway)
CollectionService:GetInstanceRemovedSignal("Sway"):Connect(function(model)
	for _, bucket in buckets do
		bucket[model] = nil
	end
end)
for _, model in CollectionService:GetTagged("Sway") do
	addSway(model)
end

local movedParts, movedFrames = {}, {}

local function sway(cameraS: number, runners, clock: number)
	local ahead = onPhone() and 90 or 170
	for index = (cameraS - 40) // BUCKET, (cameraS + ahead) // BUCKET do
		for _, entry in buckets[index] or {} do
			-- Wind arrives in slow gusts that roll down the hill.
			local gust = 0.6 + 0.4 * math.sin(clock * 0.5 - entry.s * 0.01)
			local wind = math.sin(clock * 1.9 + entry.s * 0.11 + entry.x) * 0.035 * gust
			for _, runner in runners do
				local dx = entry.x - runner.x
				if math.abs(entry.s - runner.s) < 6 and math.abs(dx) < 9 and runner.speed > 10 then
					entry.vr -= math.sign(dx) * runner.speed * 0.0035
				end
				if runner.front and runner.front >= entry.s and runner.lastFront < entry.s then
					entry.vp -= 3.2
				end
			end
			entry.vp += (-entry.pitch * 45 - entry.vp * 3.5) * STEP
			entry.vr += (-entry.roll * 45 - entry.vr * 3.5) * STEP
			entry.pitch = math.clamp(entry.pitch + entry.vp * STEP, -0.7, 0.7)
			entry.roll = math.clamp(entry.roll + entry.vr * STEP, -0.5, 0.5)
			-- The lean is in world directions, so it is applied before the model's own turn.
			local base = entry.base
			local pose = CFrame.new(base.Position)
				* CFrame.Angles(entry.pitch, 0, entry.roll + wind)
				* base.Rotation
			for i, p in entry.parts do
				table.insert(movedParts, p)
				table.insert(movedFrames, pose * entry.offsets[i])
			end
		end
	end
end

-- ===== Penguins: watch, cheer and panic =====

local SPOTS = {
	{ s = -30, x = -26 },
	{ s = -36, x = 27 },
	{ s = -70, x = -34 },
	{ s = -74, x = 33 },
}
for index = 1, 60 do
	table.insert(SPOTS, { s = 60 + index * 84, x = (index % 2 == 0 and 1 or -1) * (Rules.TRACK_HALF + 3) })
end
local HATS = {
	Color3.fromRGB(230, 60, 70),
	Color3.fromRGB(60, 160, 255),
	Color3.fromRGB(255, 110, 190),
	Color3.fromRGB(255, 150, 40),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(150, 100, 255),
}

local function newPenguin()
	local parts, offsets = {}, {}
	local function add(size: Vector3, color: Color3, offset: CFrame)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Parent = folder
		table.insert(parts, p)
		table.insert(offsets, offset)
		return p
	end
	local black = Color3.fromRGB(38, 44, 66)
	add(Vector3.new(3.2, 4.4, 3), black, CFrame.new(0, 2.2, 0))
	add(Vector3.new(2.5, 3.6, 1.6), Color3.new(1, 1, 1), CFrame.new(0, 2, -0.85))
	add(Vector3.new(0.9, 0.5, 1.2), Color3.fromRGB(255, 160, 40), CFrame.new(0, 3.1, -1.7))
	for _, side in { -1, 1 } do
		add(Vector3.new(0.4, 0.55, 0.3), Color3.fromRGB(15, 15, 25), CFrame.new(side * 0.55, 3.5, -1.42))
	end
	local hat = add(Vector3.new(2.3, 1.7, 2.3), HATS[1], CFrame.new(0, 4.5, 0))
	add(Vector3.one * 0.8, Color3.new(1, 1, 1), CFrame.new(0, 5.4, 0))
	-- The last two are flippers, posed separately.
	for _ = 1, 2 do
		add(Vector3.new(0.5, 2.4, 1.2), black, CFrame.identity)
	end
	return { parts = parts, offsets = offsets, hat = hat, run = 0, lastChirp = 0 }
end

local penguins = {}
for _ = 1, 7 do
	table.insert(penguins, newPenguin())
end

local function movePenguins(cameraS: number, me, clock: number)
	local first = 1
	while first < #SPOTS - #penguins and SPOTS[first + 1].s < cameraS - 30 do
		first += 1
	end
	for offset = 0, #penguins - 1 do
		local index = first + offset
		local penguin = penguins[index % #penguins + 1]
		local spot = SPOTS[index]
		if penguin.spot ~= spot then
			penguin.spot = spot
			penguin.run = 0
			penguin.hat.Color = HATS[Rules.zoneAt(spot.s)]
		end
		local onHill = spot.s > 0
		local close = me and math.abs(me.s - spot.s) < 45
		local scared = me and me.front and me.front > spot.s - 45
		penguin.run = scared and math.min(penguin.run + STEP * 22, 45) or math.max(penguin.run - STEP * 10, 0)

		local hopSpeed = scared and 16 or close and 9 or 2.2
		local hop = math.abs(math.sin(clock * hopSpeed + index)) * (scared and 2 or close and 1.7 or 0.25)
		local x = spot.x + math.sign(spot.x) * penguin.run
		local at = Rules.toWorld(spot.s, x, (onHill and 4 or 0) + hop)
		local look
		if scared then
			look = at + Vector3.new(math.sign(spot.x) * 10, 0, -4)
		else
			local target = me and me.position or at + Vector3.new(0, 0, 10)
			look = Vector3.new(target.X, at.Y, target.Z)
		end
		local pose = CFrame.lookAt(at, look) * CFrame.Angles(0, 0, math.sin(clock * hopSpeed + index) * 0.12)
		local flap = (close or scared) and 1.9 + math.sin(clock * 18) * 0.5 or 0.25
		local count = #penguin.parts
		for i, p in penguin.parts do
			local part = penguin.offsets[i]
			if i > count - 2 then
				local side = i == count and 1 or -1
				part = CFrame.new(side * 1.5, 3, 0) * CFrame.Angles(0, 0, side * flap) * CFrame.new(0, -1.1, 0)
			end
			table.insert(movedParts, p)
			table.insert(movedFrames, pose * part)
		end
		if close and onHill and clock - penguin.lastChirp > 4 and math.abs(me.s - spot.s) < 14 then
			penguin.lastChirp = clock
			Sfx.play("Chirp", 1.7 + math.random() * 0.5)
		end
	end
end

-- ===== Fairy lights =====

local lights = {}
local function addLight(light)
	table.insert(lights, light)
end
CollectionService:GetInstanceAddedSignal("Blink"):Connect(addLight)
for _, light in CollectionService:GetTagged("Blink") do
	addLight(light)
end
CollectionService:GetInstanceRemovedSignal("Blink"):Connect(function(light)
	local index = table.find(lights, light)
	if index then
		table.remove(lights, index)
	end
end)
task.spawn(function()
	local tick = 0
	while true do
		tick += 1
		for _, light in lights do
			light.Color = Color3.fromHSV(((light:GetAttribute("Order") or 0) + tick) % 5 / 5, 0.6, 1)
		end
		task.wait(0.55)
	end
end)

-- ===== Feet: snow puffs while running, a thump on landing =====

local feet = {}
local puffColor = Color3.new(1, 1, 1)
local PUFFS = {
	Color3.new(1, 1, 1),
	Color3.fromRGB(200, 240, 255),
	Color3.fromRGB(255, 190, 225),
	Color3.fromRGB(240, 170, 80),
	Color3.fromRGB(120, 100, 105),
	Color3.fromRGB(190, 170, 255),
}

function Alive.addFeet(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (root and humanoid) then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "Feet"
	attachment.Position = Vector3.new(0, -2.8, 0.4)
	attachment.Parent = root
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Size = NumberSequence.new(0.7, 2.2)
	puff.Transparency = NumberSequence.new(0.4, 1)
	puff.Lifetime = NumberRange.new(0.3, 0.6)
	puff.Speed = NumberRange.new(2, 6)
	puff.SpreadAngle = Vector2.new(50, 50)
	puff.Acceleration = Vector3.new(0, -4, 0)
	puff.Rate = 0
	puff.Parent = attachment
	feet[player] = { root = root, humanoid = humanoid, puff = puff }
	humanoid.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Landed then
			puff:Emit(onPhone() and 5 or 10)
			if player == Players.LocalPlayer and not GuiService.ReducedMotionEnabled then
				Alive.dip = 1.3
				Sfx.play("Thump", 0.9 + math.random() * 0.2)
			end
		end
	end)
end

function Alive.removeFeet(player: Player)
	feet[player] = nil
end

-- The camera sinks a little on landing and springs back.
Alive.dip = 0

local waited = 0
local lastFronts = {}

function Alive.update(delta: number, now: number, zone: number)
	local own = feet[Players.LocalPlayer]
	if own and own.root.Parent then
		Alive.dip *= math.exp(-delta * 9)
		own.humanoid.CameraOffset = Vector3.new(0, -Alive.dip, 0)
	end

	waited += delta
	if waited < STEP then
		return
	end
	waited = math.min(waited - STEP, STEP)
	debug.profilebegin("Alive")
	puffColor = PUFFS[zone]

	local runners, me = {}, nil
	for player, foot in feet do
		if not foot.root.Parent then
			continue
		end
		local s, x = Rules.toTrack(foot.root.Position)
		local speed = foot.root.AssemblyLinearVelocity.Magnitude
		local start = player:GetAttribute("RunStart") or 0
		local front = start > 0 and Rules.ballAt(now - start, player:GetAttribute("Rebirths") or 0) or nil
		local runner = {
			s = s,
			x = x,
			speed = speed,
			front = front,
			lastFront = lastFronts[player] or front,
			position = foot.root.Position,
		}
		lastFronts[player] = front
		table.insert(runners, runner)
		if player == Players.LocalPlayer then
			me = runner
		end
		local grounded = foot.humanoid.FloorMaterial ~= Enum.Material.Air
		foot.puff.Rate = grounded and speed > 8 and math.min(speed * 0.4, onPhone() and 8 or 18) or 0
		foot.puff.Color = ColorSequence.new(puffColor)
	end

	local clock = os.clock()
	local cameraS = Rules.toTrack(workspace.CurrentCamera.CFrame.Position)
	table.clear(movedParts)
	table.clear(movedFrames)
	if not GuiService.ReducedMotionEnabled then
		sway(cameraS, runners, clock)
	end
	movePenguins(cameraS, me, clock)
	workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	debug.profileend()
end

return Alive
