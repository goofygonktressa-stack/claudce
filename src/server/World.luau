-- Builds the hill, scenery and lobby once when the server starts.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rules = require(ReplicatedStorage.Shared.Rules)

local World = {}

local M = Enum.Material
local LOOKS = {
	{ track = Color3.fromRGB(205, 226, 250), stripe = Color3.fromRGB(178, 208, 244), ground = M.Snow, top = M.Snow },
	{ track = Color3.fromRGB(170, 225, 255), stripe = Color3.fromRGB(140, 208, 250), ground = M.Glacier, top = M.Ice },
	{ track = Color3.fromRGB(255, 205, 232), stripe = Color3.fromRGB(255, 180, 218), ground = M.Sand, top = M.Sand },
	{
		track = Color3.fromRGB(245, 205, 140),
		stripe = Color3.fromRGB(235, 185, 115),
		ground = M.LeafyGrass,
		top = M.LeafyGrass,
	},
	{ track = Color3.fromRGB(150, 116, 118), stripe = Color3.fromRGB(128, 94, 98), ground = M.Basalt, top = M.Basalt },
	{ track = Color3.fromRGB(122, 104, 200), stripe = Color3.fromRGB(102, 84, 184), ground = M.Slate, top = M.Marble },
}
local GOLD = Color3.fromRGB(255, 200, 60)

local function part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function solid(p: Part): Part
	p.CanCollide = true
	p.CanQuery = true
	return p
end

-- Upright cylinder.
local function pole(parent, at: CFrame, height, width, color, material)
	local p = part(
		parent,
		Vector3.new(height, width, width),
		at * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function cone(parent, at: CFrame, height, width, color, material)
	local p = part(parent, Vector3.new(width, height, width), at * CFrame.new(0, height / 2, 0), color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://1033714"
	mesh.Scale = Vector3.new(width * 0.45, height * 0.62, width * 0.45)
	mesh.Parent = p
	return p
end

local function ball(parent, at: CFrame, size, color, material)
	local p = part(parent, Vector3.one * size, at, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local DECOR = {}
function DECOR.Pine(parent, at, k)
	pole(parent, at, 4 * k, 1.6 * k, Color3.fromRGB(110, 76, 52), M.Wood)
	cone(parent, at * CFrame.new(0, 2.5 * k, 0), 7 * k, 9 * k, Color3.fromRGB(48, 120, 84))
	cone(parent, at * CFrame.new(0, 6 * k, 0), 6 * k, 7 * k, Color3.fromRGB(70, 150, 104))
	cone(parent, at * CFrame.new(0, 9 * k, 0), 5 * k, 5 * k, Color3.fromRGB(240, 248, 255))
end
function DECOR.Ice(parent, at, k)
	local color = Color3.fromRGB(150, 225, 255)
	cone(parent, at, 11 * k, 5 * k, color, M.Glass).Transparency = 0.15
	cone(parent, at * CFrame.new(2 * k, 0, 0) * CFrame.Angles(0, 0, -0.35), 7 * k, 3.5 * k, color)
	cone(parent, at * CFrame.new(-2 * k, 0, 0) * CFrame.Angles(0, 0, 0.4), 6 * k, 3 * k, color)
end
function DECOR.Candy(parent, at, k)
	pole(parent, at, 9 * k, 1.1 * k, Color3.new(1, 1, 1))
	local color = Color3.fromHSV((at.X * 0.013 + at.Z * 0.007) % 1, 0.6, 1)
	ball(parent, at * CFrame.new(0, 10.5 * k, 0), 6.5 * k, color)
end
function DECOR.Autumn(parent, at, k)
	pole(parent, at, 7 * k, 1.6 * k, Color3.fromRGB(105, 70, 48), M.Wood)
	ball(parent, at * CFrame.new(0, 9 * k, 0), 8 * k, Color3.fromRGB(235, 120, 45))
	ball(parent, at * CFrame.new(2.6 * k, 7.5 * k, 0), 5 * k, Color3.fromRGB(250, 170, 60))
end
function DECOR.Lava(parent, at, k)
	cone(parent, at, 12 * k, 6 * k, Color3.fromRGB(104, 72, 78), M.Basalt)
	cone(parent, at * CFrame.new(3 * k, 0, 0), 5 * k, 4 * k, Color3.fromRGB(255, 96, 30), M.Neon)
end
function DECOR.Star(parent, at, k)
	cone(parent, at, 12 * k, 4.5 * k, Color3.fromRGB(150, 120, 255), M.Neon)
	ball(parent, at * CFrame.new(0, 13 * k, 0), 2.5 * k, Color3.fromRGB(255, 240, 160), M.Neon)
end

-- Scenery in its own model, so each player's device can make it sway.
local function decorate(parent: Instance, kind: string, at: CFrame, k: number)
	local model = Instance.new("Model")
	model.Name = kind
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Base", at)
	DECOR[kind](model, at, k)
	CollectionService:AddTag(model, "Sway")
	model.Parent = parent
end

local function label(face: Part, text: string, normal: Enum.NormalId, color: Color3, maxText: number?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = normal
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.MaxDistance = 900
	gui.Parent = face
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = gui
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = maxText or 100
	cap.Parent = t
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.Color = Color3.fromRGB(30, 40, 80)
	stroke.Parent = t
	return t
end

local function gate(parent, s: number, text: string, color: Color3)
	local width = Rules.TRACK_HALF + 3
	for _, x in { -width, width } do
		pole(parent, Rules.frame(s, x, -2), 34, 5, color)
		ball(parent, Rules.frame(s, x, 33), 7, Color3.new(1, 1, 1))
	end
	local beam = part(parent, Vector3.new(width * 2, 10, 2), Rules.frame(s, 0, 30), color)
	-- Players run towards -Z, so they see the back face.
	label(beam, text, Enum.NormalId.Back, Color3.new(1, 1, 1), 150)
end

local function buildHill(folder: Folder)
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(M.Sand, Color3.fromRGB(250, 170, 210))
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(205, 130, 50))
	terrain:SetMaterialColor(M.Slate, Color3.fromRGB(74, 60, 130))
	terrain:SetMaterialColor(M.Basalt, Color3.fromRGB(116, 78, 78))

	local rng = Random.new(11)
	local half = Rules.TRACK_HALF
	local length = 100
	for index = 0, Rules.LENGTH / length - 1 do
		local s = (index + 0.5) * length
		local zone = Rules.zoneAt(s)
		local look = LOOKS[zone]
		local group = Instance.new("Model")
		group.Name = "Hill" .. index
		solid(part(group, Vector3.new(half * 2, 4, length + 0.1), Rules.frame(s, 0, -2), look.track, look.top))
		for stripe = 0, 1 do
			part(
				group,
				Vector3.new(half * 2, 0.1, 25),
				Rules.frame(s - 37.5 + stripe * 50, 0, 0.02),
				look.stripe,
				look.top
			)
		end
		for _, side in { -1, 1 } do
			local rail = part(
				group,
				Vector3.new(length + 1, 9, 9),
				Rules.frame(s, side * (half + 3), 0) * CFrame.Angles(0, math.pi / 2, 0),
				look.track:Lerp(Color3.new(1, 1, 1), zone < 5 and 0.6 or 0.1)
			)
			rail.Shape = Enum.PartType.Cylinder
			if zone == 5 then -- rivers of lava
				rail.Color = Color3.fromRGB(255, 92, 24)
				rail.Material = M.Neon
			elseif zone == 6 then
				rail.Color = Color3.fromRGB(150, 110, 255)
				rail.Material = M.Neon
			end
			local wall =
				solid(part(group, Vector3.new(2, 90, length + 1), Rules.frame(s, side * (half + 1), 40), Color3.new()))
			wall.Transparency = 1
			wall.CanQuery = false -- keeps the camera from bumping into it
			terrain:FillBlock(Rules.frame(s, side * (half + 82), -13), Vector3.new(160, 24, length + 10), look.ground)
			for _ = 1, 2 do
				local r = rng:NextNumber(16, 48)
				local at =
					Rules.toWorld(s + rng:NextNumber(-50, 50), side * (half + 34 + r + rng:NextNumber(0, 70)), -6)
				terrain:FillBall(at, r, look.ground)
			end
			for _ = 1, 3 do
				local at = Rules.toWorld(s + rng:NextNumber(-50, 50), side * (half + rng:NextNumber(12, 30)), -1.5)
				local turn = CFrame.Angles(0, rng:NextNumber(0, 6), 0)
				decorate(folder, Rules.ZONES[zone].decor, CFrame.new(at) * turn, rng:NextNumber(1.2, 2.2))
			end
		end
		group.Parent = folder
	end

	for step = 1, Rules.LENGTH // Rules.OBSTACLE_GAP do
		local s = step * Rules.OBSTACLE_GAP
		for _, x in Rules.obstaclesAt(step) do
			local at = CFrame.new(Rules.toWorld(s, x, -0.5))
			decorate(folder, Rules.ZONES[Rules.zoneAt(s)].decor, at, 0.9)
			local blocker = solid(pole(folder, at, 16, 3.6, Color3.new()))
			blocker.Name = "Blocker"
			blocker.Transparency = 1
		end
	end

	for index = 1, Rules.PAD_COUNT do
		local s, x = Rules.padAt(index)
		local flat = CFrame.Angles(0, 0, math.pi / 2)
		local rim = part(folder, Vector3.new(0.7, 14, 14), Rules.frame(s, x, 0.2) * flat, Color3.new(1, 1, 1))
		rim.Shape = Enum.PartType.Cylinder
		local pad = part(folder, Vector3.new(0.8, 11.5, 11.5), rim.CFrame, Color3.fromRGB(60, 130, 255), M.Neon)
		pad.Shape = Enum.PartType.Cylinder
		-- Slow rising sparks show that the pad is live.
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(Color3.fromRGB(120, 200, 255))
		sparks.Size = NumberSequence.new(1.1, 0)
		sparks.Lifetime = NumberRange.new(0.8, 1.2)
		sparks.Speed = NumberRange.new(8, 14)
		sparks.EmissionDirection = Enum.NormalId.Right
		sparks.Rate = 6
		sparks.LightEmission = 1
		sparks.Parent = pad
	end

	for index = 2, #Rules.ZONES do
		local zone = Rules.ZONES[index]
		gate(folder, zone.start, zone.name:upper(), LOOKS[index].stripe:Lerp(Color3.fromRGB(70, 80, 200), 0.45))
	end
end

local function buildFinish(folder: Folder)
	gate(folder, Rules.LENGTH - 6, "FINISH!", GOLD)
	local floor = Rules.toWorld(Rules.LENGTH, 0, 0)
	solid(part(folder, Vector3.new(140, 4, 200), CFrame.new(floor + Vector3.new(0, -2, -100)), GOLD))
	for _, wall in
		{
			{ Vector3.new(140, 80, 2), Vector3.new(0, 38, -200) },
			{ Vector3.new(2, 80, 200), Vector3.new(-70, 38, -100) },
			{ Vector3.new(2, 80, 200), Vector3.new(70, 38, -100) },
		}
	do
		local p = solid(part(folder, wall[1], CFrame.new(floor + wall[2]), Color3.new()))
		p.Transparency = 1
		p.CanQuery = false
	end
	-- Checkered carpet to a giant trophy.
	for index = 0, 31 do
		local color = (index // 4 + index) % 2 == 0 and Color3.new(1, 1, 1) or Color3.fromRGB(40, 50, 90)
		local at = floor + Vector3.new(-15 + index % 4 * 10, 0.1, -15 - index // 4 * 10)
		part(folder, Vector3.new(10, 0.3, 10), CFrame.new(at), color)
	end
	local base = CFrame.new(floor + Vector3.new(0, 0, -135))
	for step = 0, 2 do
		solid(pole(folder, base * CFrame.new(0, step * 3, 0), 3, 46 - step * 11, Color3.fromRGB(250, 250, 255)))
	end
	pole(folder, base * CFrame.new(0, 9, 0), 12, 5, GOLD, M.Foil)
	pole(folder, base * CFrame.new(0, 19, 0), 3, 13, GOLD, M.Foil)
	ball(folder, base * CFrame.new(0, 30, 0), 24, GOLD, M.Foil)
	pole(folder, base * CFrame.new(0, 31, 0), 12, 24, GOLD, M.Foil)
	for _, side in { -1, 1 } do
		ball(folder, base * CFrame.new(side * 14, 34, 0), 8, GOLD, M.Foil)
		for index = 0, 3 do
			decorate(folder, "Star", CFrame.new(floor + Vector3.new(side * 52, 0, -25 - index * 45)), 1.6)
		end
		-- Party cannons.
		local cannon =
			pole(folder, CFrame.new(floor + Vector3.new(side * 30, 0, -70)), 5, 5, Color3.fromRGB(240, 80, 90))
		for index, hue in { 0, 0.15, 0.55, 0.85 } do
			local confetti = Instance.new("ParticleEmitter")
			confetti.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			confetti.Color = ColorSequence.new(Color3.fromHSV(hue, 0.75, 1))
			confetti.Size = NumberSequence.new(1.8, 0.6)
			confetti.Lifetime = NumberRange.new(2, 3)
			confetti.Speed = NumberRange.new(38, 52)
			confetti.SpreadAngle = Vector2.new(16 + index, 16 + index)
			confetti.Acceleration = Vector3.new(0, -32, 0)
			confetti.EmissionDirection = Enum.NormalId.Right
			confetti.Rate = 7
			confetti.LightEmission = 0.7
			confetti.Parent = cannon
		end
	end
end

local function buildLobby(folder: Folder): TextLabel
	local length = Rules.LOBBY_LENGTH
	local function at(x, y, z)
		return CFrame.new(Rules.ORIGIN + Vector3.new(x, y, z))
	end
	solid(part(folder, Vector3.new(130, 6, length), at(0, -3, length / 2), Color3.fromRGB(236, 245, 255)))
	part(folder, Vector3.new(24, 0.2, length - 20), at(0, 0.05, length / 2), Color3.fromRGB(255, 214, 110))
	for index = 0, 9 do
		local color = index % 2 == 0 and Color3.new(1, 1, 1) or Color3.fromRGB(40, 50, 90)
		part(folder, Vector3.new(7.6, 0.3, 4), at(-34.2 + index * 7.6, 0.1, 3), color)
	end

	local walls = {
		{ Vector3.new(2, 80, length), at(-65, 40, length / 2) },
		{ Vector3.new(2, 80, length), at(65, 40, length / 2) },
		{ Vector3.new(130, 80, 2), at(0, 40, length) },
		{ Vector3.new(26, 80, 2), at(-52, 40, 0) },
		{ Vector3.new(26, 80, 2), at(52, 40, 0) },
	}
	for _, wall in walls do
		local p = solid(part(folder, wall[1], wall[2], Color3.new()))
		p.Transparency = 1
		p.CanQuery = false
	end

	-- Mountains around the lobby.
	local rng = Random.new(5)
	for index = 0, 12 do
		local angle = math.rad(index * 15)
		local r = rng:NextNumber(45, 75)
		local center = Vector3.new(math.cos(angle) * (75 + r), rng:NextNumber(-25, 5), 55 + math.sin(angle) * (85 + r))
		workspace.Terrain:FillBall(Rules.ORIGIN + center, r, M.Snow)
	end
	for index = 0, 5 do
		for _, side in { -1, 1 } do
			decorate(folder, "Pine", at(side * 59, 0, 12 + index * 21), 1.2 + index % 3 * 0.3)
		end
	end

	gate(folder, 0, "OUTRUN THE SNOWBALL!", Color3.fromRGB(240, 80, 90))

	-- Fairy lights hang in a curve under the gate and along the path.
	local order = 0
	local function bulb(cframe: CFrame)
		order += 1
		local light = ball(folder, cframe, 1.5, Color3.new(1, 1, 1), M.Neon)
		light:SetAttribute("Order", order)
		CollectionService:AddTag(light, "Blink")
	end
	for index = 1, 13 do
		local t = index / 14
		bulb(at(-38 + 76 * t, 24.5 - math.sin(t * math.pi) * 5, 1.5))
	end
	for index = 0, 5 do
		for _, side in { -1, 1 } do
			pole(folder, at(side * 14, 0, 22 + index * 18), 4, 0.6, Color3.fromRGB(90, 66, 48), M.Wood)
			bulb(at(side * 14, 4.6, 22 + index * 18))
		end
	end

	-- Campfire with a glow, smoke and log seats.
	local fireAt = at(-34, 0, 96)
	for index = 0, 2 do
		local log = pole(
			folder,
			fireAt * CFrame.Angles(0, index * 2.1, 0) * CFrame.new(0, 0.6, -2.2) * CFrame.Angles(math.pi / 2, 0, 0),
			4.4,
			1.1,
			Color3.fromRGB(96, 66, 44),
			M.Wood
		)
		log.Name = "Log"
		solid(
			part(
				folder,
				Vector3.new(7, 1.8, 2),
				fireAt * CFrame.Angles(0, index * 2.1 + 1, 0) * CFrame.new(0, 0.9, -9),
				Color3.fromRGB(120, 84, 58),
				M.Wood
			)
		)
	end
	local ember = ball(folder, fireAt * CFrame.new(0, 0.6, 0), 2.2, Color3.fromRGB(255, 120, 40), M.Neon)
	local fire = Instance.new("Fire")
	fire.Size = 9
	fire.Heat = 12
	fire.Parent = ember
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 170, 90)
	glow.Range = 26
	glow.Brightness = 2
	glow.Parent = ember

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(24, 0.4, 16)
	spawn.CFrame = at(0, 0.2, 88)
	spawn.Color = Color3.fromRGB(110, 200, 255)
	spawn.Material = M.Neon
	spawn.Duration = 0
	spawn.Parent = folder

	-- Boards face the spawn.
	local board =
		part(folder, Vector3.new(30, 24, 1), at(-46, 14, 22) * CFrame.Angles(0, 0.7, 0), Color3.fromRGB(38, 50, 96))
	local top = label(board, "TOP RUNNERS", Enum.NormalId.Back, Color3.new(1, 1, 1), 40)
	local help =
		part(folder, Vector3.new(30, 24, 1), at(46, 14, 22) * CFrame.Angles(0, -0.7, 0), Color3.fromRGB(38, 50, 96))
	label(
		help,
		"HOW TO PLAY\nRun down the hill!\nGrab coins, buy SPEED\nNear the ball = x2 coins\nFinish to REBIRTH",
		Enum.NormalId.Back,
		Color3.fromRGB(255, 235, 150),
		46
	)
	return top
end

-- Returns the label that shows the top runners.
function World.build(): TextLabel
	local folder = Instance.new("Folder")
	folder.Name = "World"
	folder.Parent = workspace
	local board = buildLobby(folder)
	buildHill(folder)
	buildFinish(folder)
	return board
end

return World
