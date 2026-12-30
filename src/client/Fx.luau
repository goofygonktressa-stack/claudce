-- Everything drawn in the 3D world by this player's device: snowballs, coins, weather, zone lighting.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Rules = require(ReplicatedStorage.Shared.Rules)

local Fx = {}

local folder = Instance.new("Folder")
folder.Name = "ClientFx"
folder.Parent = workspace

local function part(
	parent: Instance,
	size: Vector3,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = size
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- ===== Snowballs =====

local BASE_RADIUS = 16
local balls = {}

local function newBall(skin: number): Model
	local model = Instance.new("Model")
	model.Name = "Snowball"
	local r = BASE_RADIUS
	local body =
		part(model, Vector3.one * r * 2, Rules.SKINS[skin].color, Enum.PartType.Ball, Rules.SKINS[skin].material)
	model.PrimaryPart = body
	local dark = Color3.fromRGB(25, 28, 40)
	-- Puts a face part on the ball surface, looking up the hill at the lobby.
	local function onFace(p: Part, yaw: number, pitch: number, depth: number, roll: number?)
		p.CFrame = CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(-pitch, 0, 0)
			* CFrame.new(0, 0, r * depth)
			* CFrame.Angles(0, 0, roll or 0)
	end
	for _, side in { -1, 1 } do
		onFace(part(model, Vector3.one * 5, Color3.new(1, 1, 1), Enum.PartType.Ball), side * 0.36, 0.25, 0.9)
		onFace(part(model, Vector3.one * 2.6, dark, Enum.PartType.Ball), side * 0.33, 0.23, 1.03)
		onFace(part(model, Vector3.new(6.5, 1.5, 1.5), dark), side * 0.36, 0.52, 1, side * 0.4)
		-- Rocks on the far side, so the roll is easy to see from every angle.
		onFace(part(model, Vector3.one * 5, Color3.fromRGB(125, 135, 155), Enum.PartType.Ball), side * 2.2, 0.4, 0.92)
		onFace(part(model, Vector3.one * 4, Color3.fromRGB(110, 76, 52), Enum.PartType.Ball), side * 2.7, -0.6, 0.94)
	end
	local grin = part(model, Vector3.new(9, 3.6, 1.5), Color3.fromRGB(150, 25, 45))
	grin.Name = "Mouth"
	onFace(grin, 0, -0.28, 0.98)
	for tooth = -1, 1 do
		onFace(part(model, Vector3.new(1.8, 1.5, 1), Color3.new(1, 1, 1)), tooth * 0.17, -0.22, 1.03)
	end
	onFace(part(model, Vector3.one * 3, Color3.fromRGB(255, 130, 40), Enum.PartType.Ball), 0, 0.02, 1.05)

	local spray = Instance.new("ParticleEmitter")
	spray.Name = "Spray"
	spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
	spray.Color = ColorSequence.new(Color3.new(1, 1, 1))
	spray.Size = NumberSequence.new(5, 13)
	spray.Transparency = NumberSequence.new(0.45, 1)
	spray.Lifetime = NumberRange.new(0.5, 1)
	spray.Speed = NumberRange.new(10, 24)
	spray.SpreadAngle = Vector2.new(180, 180)
	spray.Rate = 0
	spray.Parent = body
	return model
end

-- front = how far down the hill the snowball's front is.
function Fx.drawBall(owner: Player, front: number, isMine: boolean, rolling: boolean)
	local ball = balls[owner]
	local skin = owner:GetAttribute("Skin") or 1
	if ball and ball:GetAttribute("Skin") ~= skin then
		ball:Destroy()
		ball = nil
	end
	if not ball then
		ball = newBall(skin)
		ball:SetAttribute("Skin", skin)
		balls[owner] = ball
		ball.Parent = folder
		if not isMine then
			for _, p in ball:GetChildren() do
				p.Transparency = 0.55
			end
		end
	end
	local radius = Rules.ballRadius(front)
	if math.abs(radius / BASE_RADIUS - ball:GetScale()) > 0.02 then
		ball:ScaleTo(radius / BASE_RADIUS)
	end
	ball.PrimaryPart.Spray.Rate = rolling and isMine and 28 or 0
	if not rolling then
		-- Waits on top of the start gate, rocking and staring at the lobby.
		local rock = math.sin(os.clock() * 1.7) * 0.12
		ball:PivotTo(CFrame.new(Rules.toWorld(-2, 0, radius + 34)) * CFrame.Angles(0.25, rock, rock))
		return
	end
	local lift = math.clamp(-front / Rules.HEAD_START, 0, 1) * 34
	local center = Rules.toWorld(front - radius * 0.6, 0, radius + lift)
	local spin = -(front + Rules.HEAD_START) / radius
	ball:PivotTo(CFrame.new(center) * CFrame.Angles(spin, 0, 0))
end

function Fx.removeBall(owner: any)
	if balls[owner] then
		balls[owner]:Destroy()
		balls[owner] = nil
	end
end

-- The rear-view mirror: the ball always faces the player here, growing as it closes in.
local mirrorBall
local mouth
function Fx.mirror(view: ViewportFrame, gap: number, front: number)
	local skin = Players.LocalPlayer:GetAttribute("Skin") or 1
	if mirrorBall and mirrorBall:GetAttribute("Skin") ~= skin then
		mirrorBall:Destroy()
		mirrorBall = nil
	end
	if not mirrorBall then
		mirrorBall = newBall(skin)
		mirrorBall:SetAttribute("Skin", skin)
		mirrorBall.Parent = view
		mouth = mirrorBall.Mouth
	end
	if not view.CurrentCamera then
		local camera = Instance.new("Camera")
		camera.FieldOfView = 50
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 9, 0), Vector3.new(0, 11, -40))
		camera.Parent = view
		view.CurrentCamera = camera
		part(view, Vector3.new(400, 1, 400), Color3.fromRGB(225, 238, 255)).Position = Vector3.new(0, -0.5, -190)
	end
	-- The mouth opens as it gets close.
	mouth.Size = Vector3.new(9, 3.6 + math.clamp((40 - gap) / 40, 0, 1) * 5, 1.5)
	local distance = math.max(gap, 0) + BASE_RADIUS + 8
	local bounce = math.abs(math.sin(front * 0.08)) * 2.5
	local tilt = math.sin(front * 0.08) * 0.22
	mirrorBall:PivotTo(CFrame.new(0, BASE_RADIUS + bounce, -distance) * CFrame.Angles(0.12, 0, tilt))
end

-- ===== Pickups =====

local KINDS = {
	Coin = { Color3.fromRGB(255, 170, 0), Vector3.new(0.9, 4.4, 4.4), Enum.PartType.Cylinder },
	Gem = { Color3.fromRGB(80, 235, 255), Vector3.one * 3.6, Enum.PartType.Block },
	Boost = { Color3.fromRGB(120, 255, 90), Vector3.one * 4.6, Enum.PartType.Ball },
	Magnet = { Color3.fromRGB(255, 80, 110), Vector3.one * 4.6, Enum.PartType.Ball },
}
local ICONS = { Boost = "⚡", Magnet = "🧲", Gem = "💎" }
local VISIBLE_ROWS = 34
local pool = { Coin = {}, Gem = {}, Boost = {}, Magnet = {} }
local shown = {}

local function take(kind: string): Part
	local p = table.remove(pool[kind])
	if p then
		return p
	end
	local look = KINDS[kind]
	p = part(folder, look[2], look[1], look[3], kind == "Coin" and Enum.Material.SmoothPlastic or Enum.Material.Neon)
	p.Name = kind
	p.Reflectance = kind == "Coin" and 0.15 or 0
	p.CastShadow = false
	if ICONS[kind] then
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(6, 6)
		gui.StudsOffset = Vector3.new(0, 4.5, 0)
		gui.LightInfluence = 0
		gui.MaxDistance = 260
		gui.Parent = p
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.Text = ICONS[kind]
		text.Parent = gui
	end
	return p
end

local AWAY = CFrame.new(0, 5000, 0)
local function hide(row: number)
	local item = shown[row]
	if item then
		item.part.CFrame = AWAY
		table.insert(pool[item.kind], item.part)
		shown[row] = nil
	end
end

function Fx.clearItems()
	for row in shown do
		hide(row)
	end
end

-- A grabbed item zips to the runner before it disappears.
local flying = {}
function Fx.collect(row: number, runner: Vector3)
	local item = shown[row]
	if item and (ICONS[item.kind] or math.abs(item.part.Position.X - runner.X) < 5) then
		hide(row) -- orbs and close coins would block the view, so they just burst
	elseif item then
		shown[row] = nil
		table.insert(flying, { item = item, from = item.part.Position, start = os.clock() })
	end
end

-- Shows the rows ahead of the player and spins them.
function Fx.drawItems(firstRow: number, seed: number, clock: number, runner: Vector3)
	for row in shown do
		if row < firstRow or row > firstRow + VISIBLE_ROWS then
			hide(row)
		end
	end
	local parts, frames = {}, {}
	for index = #flying, 1, -1 do
		local flight = flying[index]
		local t = (os.clock() - flight.start) / 0.18
		local item = flight.item
		table.insert(parts, item.part)
		if t >= 1 then
			table.insert(frames, AWAY)
			table.insert(pool[item.kind], item.part)
			table.remove(flying, index)
		else
			local arc = Vector3.new(0, math.sin(t * math.pi) * 3, 0)
			table.insert(frames, CFrame.new(flight.from:Lerp(runner, t * t) + arc) * CFrame.Angles(0, clock * 20, 0))
		end
	end
	for row = firstRow, firstRow + VISIBLE_ROWS do
		if not shown[row] then
			local kind = Rules.itemAt(row, seed)
			if kind then
				shown[row] = { kind = kind, part = take(kind) }
			end
		end
		local item = shown[row]
		if item then
			local bob = math.sin(clock * 3 + row * 0.6) * 0.5
			local at = Rules.toWorld(row * Rules.ROW_GAP, Rules.pathX(row), 3.8 + bob)
			table.insert(parts, item.part)
			table.insert(frames, CFrame.new(at) * CFrame.Angles(0, clock * 3 + row * 0.35, 0))
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local burstPart = part(folder, Vector3.one, Color3.new(1, 1, 1))
burstPart.Transparency = 1
local function burstEmitter(texture: string, size: number, speed: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Size = NumberSequence.new(size, 0)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.Lifetime = NumberRange.new(0.3, 0.7)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.LightEmission = 0.6
	e.Parent = burstPart
	return e
end
local sparkle = burstEmitter("rbxasset://textures/particles/sparkles_main.dds", 1.6, 26)
local puff = burstEmitter("rbxasset://textures/particles/smoke_main.dds", 9, 45)

function Fx.pickup(kind: string, position: Vector3)
	burstPart.Position = position
	sparkle.Color = ColorSequence.new(KINDS[kind][1])
	sparkle:Emit(kind == "Coin" and 6 or 24)
end

function Fx.snowBurst(position: Vector3)
	burstPart.Position = position
	puff:Emit(45)
end

function Fx.confetti(position: Vector3)
	burstPart.Position = position
	for hue = 0, 0.9, 0.15 do
		sparkle.Color = ColorSequence.new(Color3.fromHSV(hue, 0.8, 1))
		sparkle:Emit(22)
	end
end

-- ===== Weather and zone lighting =====

local MOODS = {
	{ clock = 14, haze = Color3.fromRGB(205, 226, 255), density = 0.26, tint = Color3.new(1, 1, 1) },
	{ clock = 11, haze = Color3.fromRGB(150, 220, 255), density = 0.3, tint = Color3.fromRGB(235, 250, 255) },
	{ clock = 15, haze = Color3.fromRGB(255, 195, 230), density = 0.28, tint = Color3.fromRGB(255, 244, 250) },
	{ clock = 17, haze = Color3.fromRGB(255, 195, 125), density = 0.3, tint = Color3.fromRGB(255, 246, 228) },
	{ clock = 17.75, haze = Color3.fromRGB(255, 120, 80), density = 0.34, tint = Color3.fromRGB(255, 228, 215) },
	{ clock = 0, haze = Color3.fromRGB(95, 75, 190), density = 0.3, tint = Color3.fromRGB(238, 230, 255) },
}

local function light(class: string, props)
	local item = Instance.new(class)
	for key, value in props do
		item[key] = value
	end
	item.Parent = Lighting
	return item
end
local atmosphere = light("Atmosphere", { Offset = 0.1, Glare = 0, Haze = 1.4 })
local grade = light("ColorCorrectionEffect", { Saturation = 0.18, Contrast = 0.06 })
light("BloomEffect", { Intensity = 0.45, Size = 20, Threshold = 1.6 })
light("SunRaysEffect", { Intensity = 0.05, Spread = 0.6 })

function Fx.haze(zone: number): Color3
	return MOODS[zone].haze
end

local mood = 0
function Fx.setZone(zone: number)
	if zone == mood then
		return
	end
	mood = zone
	local look = MOODS[zone]
	local slow = TweenInfo.new(2)
	local night = zone == 6
	TweenService:Create(Lighting, slow, {
		ClockTime = look.clock,
		Brightness = night and 1.4 or 2,
		OutdoorAmbient = look.haze:Lerp(Color3.fromRGB(110, 120, 145), night and 0.2 or 0.6),
	}):Play()
	TweenService:Create(atmosphere, slow, { Color = look.haze, Decay = look.haze, Density = look.density }):Play()
	TweenService:Create(grade, slow, { TintColor = look.tint }):Play()
end

-- Clouds and drifting particles follow the same wind.
workspace.GlobalWind = Vector3.new(9, 0, -5)
local clouds = Instance.new("Clouds")
clouds.Cover = 0.55
clouds.Density = 0.35
clouds.Parent = workspace.Terrain

local sky = part(folder, Vector3.new(130, 1, 130), Color3.new(1, 1, 1))
sky.Transparency = 1
local flakes = Instance.new("ParticleEmitter")
flakes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
flakes.Size = NumberSequence.new(0.55)
flakes.Lifetime = NumberRange.new(3.5)
flakes.Rate = 70
flakes.Speed = NumberRange.new(16, 24)
flakes.SpreadAngle = Vector2.new(20, 20)
flakes.EmissionDirection = Enum.NormalId.Bottom
flakes.LightEmission = 0.4
flakes.Parent = sky
flakes.WindAffectsDrag = true
flakes.Drag = 0.4

-- One emitter plays every kind of weather: snow, frost, sprinkles, leaves, embers and stars.
local WEATHER = {
	{ rate = 60, size = 0.55, colors = { Color3.new(1, 1, 1), Color3.new(1, 1, 1) }, rise = 0 },
	{ rate = 45, size = 0.7, colors = { Color3.fromRGB(170, 235, 255), Color3.new(1, 1, 1) }, rise = 0 },
	{ rate = 45, size = 0.8, colors = { Color3.fromRGB(255, 120, 190), Color3.fromRGB(120, 220, 255) }, rise = 0 },
	{ rate = 32, size = 1.2, colors = { Color3.fromRGB(255, 130, 40), Color3.fromRGB(230, 60, 40) }, rise = 0 },
	{ rate = 45, size = 0.7, colors = { Color3.fromRGB(255, 190, 60), Color3.fromRGB(255, 70, 20) }, rise = 13 },
	{ rate = 32, size = 0.9, colors = { Color3.fromRGB(255, 245, 180), Color3.fromRGB(190, 160, 255) }, rise = 6 },
}
local skyHeight = 38
function Fx.setWeather(zone: number)
	local look = WEATHER[zone]
	local phone = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	flakes.Rate = look.rate * (phone and 0.5 or 1)
	flakes.Size = NumberSequence.new(look.size)
	flakes.Color = ColorSequence.new(look.colors[1], look.colors[2])
	-- Embers and star dust float up from the ground instead of falling.
	flakes.EmissionDirection = look.rise > 0 and Enum.NormalId.Top or Enum.NormalId.Bottom
	flakes.Speed = look.rise > 0 and NumberRange.new(look.rise * 0.6, look.rise) or NumberRange.new(16, 24)
	skyHeight = look.rise > 0 and -14 or 38
	clouds.Color = MOODS[zone].haze:Lerp(Color3.new(1, 1, 1), zone >= 5 and 0.1 or 0.7)
end

-- Thin streaks rush past the camera at high speed.
local windPart = part(folder, Vector3.new(34, 20, 1), Color3.new(1, 1, 1))
windPart.Transparency = 1
local streaks = Instance.new("ParticleEmitter")
streaks.Texture = "rbxasset://textures/particles/smoke_main.dds"
streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
streaks.Size = NumberSequence.new(0.5)
streaks.Squash = NumberSequence.new(2.6)
streaks.Transparency = NumberSequence.new(0.55, 1)
streaks.Lifetime = NumberRange.new(0.25, 0.4)
streaks.Speed = NumberRange.new(110, 150)
streaks.EmissionDirection = Enum.NormalId.Back
streaks.LightEmission = 0.6
streaks.Rate = 0
streaks.Parent = windPart
function Fx.streaks(cameraFrame: CFrame, amount: number)
	streaks.Rate = GuiService.ReducedMotionEnabled and 0 or amount
	windPart.CFrame = cameraFrame * CFrame.new(0, 0, -45)
end

function Fx.moveSnow(cameraFrame: CFrame)
	sky.CFrame = CFrame.new(
		cameraFrame.Position + cameraFrame.LookVector * Vector3.new(50, 0, 50) + Vector3.new(0, skyHeight, 0)
	)
end

-- A ribbon behind each runner that changes color with every rebirth.
function Fx.trail(character: Model, rebirths: number, vip: boolean?)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local old = root:FindFirstChild("SpeedTrail")
	if old then
		old:Destroy()
	end
	local trail = Instance.new("Trail")
	trail.Name = "SpeedTrail"
	for index, x in { -0.9, 0.9 } do
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(x, -1.5, 0)
		attachment.Parent = trail
		trail["Attachment" .. index - 1] = attachment
		attachment.Parent = root
	end
	trail.Color =
		ColorSequence.new(rebirths == 0 and Color3.new(1, 1, 1) or Color3.fromHSV(rebirths * 0.13 % 1, 0.75, 1))
	if vip then
		local rainbow = {}
		for step = 0, 6 do
			table.insert(rainbow, ColorSequenceKeypoint.new(step / 6, Color3.fromHSV(step / 7, 0.8, 1)))
		end
		trail.Color = ColorSequence.new(rainbow)
	end
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.Lifetime = 0.5
	trail.LightEmission = 0.5
	trail.Parent = root
end

return Fx
