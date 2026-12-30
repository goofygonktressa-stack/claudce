-- The on-screen interface. Builds it once and exposes small functions to change it.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Rules = require(ReplicatedStorage.Shared.Rules)
local Sfx = require(script.Parent.Sfx)

local Hud = {}

local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local NAVY = Color3.fromRGB(28, 36, 74)
local GOLD = Color3.fromRGB(255, 208, 64)
local GREEN = Color3.fromRGB(88, 214, 92)
local GREY = Color3.fromRGB(120, 128, 155)
local RED = Color3.fromRGB(255, 70, 80)

local function make(class: string, props, parent: Instance?)
	local item = Instance.new(class)
	for key, value in props do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function round(parent: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function text(props, parent: Instance)
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextColor3 = WHITE,
		TextScaled = true,
	}, nil)
	for key, value in props do
		label[key] = value
	end
	make("UIStroke", { Thickness = 2.5, Color = NAVY }, label)
	label.Parent = parent
	return label
end

local function button(props, parent: Instance, onClick: () -> ())
	local b = make("TextButton", { AutoButtonColor = true, Text = "", BorderSizePixel = 0 }, nil)
	for key, value in props do
		b[key] = value
	end
	round(b, 16)
	make("UIStroke", { Thickness = 3, Color = NAVY, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.Parent = parent
	b.Activated:Connect(onClick)
	return b
end

local function short(value: number): string
	for _, unit in { { 1e9, "B" }, { 1e6, "M" }, { 1e4, "K" } } do
		if value >= unit[1] then
			local divisor = unit[2] == "K" and 1000 or unit[1]
			return string.format("%.1f%s", value / divisor, unit[2])
		end
	end
	return tostring(math.floor(value))
end
Hud.short = short

local function punch(item: GuiObject, amount: number)
	local scale = item:FindFirstChildOfClass("UIScale") or make("UIScale", {}, item)
	scale.Scale = amount
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local gui = make(
	"ScreenGui",
	{ ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Name = "Hud", ResetOnSpawn = false, IgnoreGuiInset = false },
	player:WaitForChild("PlayerGui")
)
-- Red glow at the screen edges, outside the scaled area.
local danger = make(
	"Frame",
	{ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 },
	make("ScreenGui", {
		Name = "Danger",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = -1,
	}, player.PlayerGui)
)
local edges = {}
for _, edge in
	{
		{ UDim2.fromScale(0.16, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.16, 1), UDim2.fromScale(0.84, 0), 180 },
		{ UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0.8), 270 },
	}
do
	local frame = make("Frame", {
		Size = edge[1],
		Position = edge[2],
		BackgroundColor3 = RED,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, danger)
	make("UIGradient", { Rotation = edge[3], Transparency = NumberSequence.new(0, 1) }, frame)
	table.insert(edges, frame)
end

-- One design size, scaled to fit phones and monitors.
local root = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
}, gui)
local rootScale = make("UIScale", {}, root)
local left = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, root)
local function fit()
	local size = gui.AbsoluteSize
	-- Touch screens get a bigger layout, so buttons fit a thumb.
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = math.clamp(math.min(size.X / (touch and 950 or 1150), size.Y / (touch and 540 or 700)), 0.45, 1.5)
	rootScale.Scale = scale
	left.Position = UDim2.fromScale(0, touch and 0.06 or 0.24) -- higher on phones, above the thumbstick
	root.Size = UDim2.fromOffset(size.X / scale, size.Y / scale)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
fit()

-- ===== Top: distance and progress =====

local distance = text({
	Size = UDim2.fromOffset(300, 62),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 30),
	Text = "",
}, root)
local bar = make("Frame", {
	Size = UDim2.fromOffset(440, 16),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	BackgroundColor3 = NAVY,
	BackgroundTransparency = 0.25,
}, root)
round(bar, 8)
local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD }, bar)
round(fill, 8)
for index = 2, #Rules.ZONES do
	make("Frame", {
		Size = UDim2.new(0, 3, 1, 0),
		Position = UDim2.fromScale(Rules.ZONES[index].start / Rules.LENGTH, 0),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
	}, bar)
end
local ballMark = text({
	Size = UDim2.fromOffset(28, 28),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Text = "⚪",
}, bar)
local goal = text({
	Size = UDim2.fromOffset(440, 24),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 92),
	Text = "",
}, root)
local gapLabel = text({
	Size = UDim2.fromOffset(320, 34),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -160),
	Text = "",
}, root)
local combo = text({
	Size = UDim2.fromOffset(260, 44),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	TextColor3 = GOLD,
	Text = "",
}, root)

local mirror = make("ViewportFrame", {
	Size = UDim2.fromOffset(300, 140),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	BackgroundColor3 = Color3.fromRGB(135, 200, 245),
	Ambient = Color3.fromRGB(170, 180, 200),
	LightColor = WHITE,
	LightDirection = Vector3.new(-0.5, -1, -0.8),
}, root)
round(mirror, 22)
local mirrorEdge = make("UIStroke", { Thickness = 5, Color = NAVY }, mirror)
Hud.mirror = mirror

function Hud.run(s: number, front: number, best: number)
	distance.Text = math.floor(math.max(s, 0)) .. "m"
	fill.Size = UDim2.fromScale(math.clamp(s / Rules.LENGTH, 0, 1), 1)
	ballMark.Position = UDim2.fromScale(math.clamp(front / Rules.LENGTH, 0, 1), 0.5)
	local nextZone = Rules.ZONES[Rules.zoneAt(s) + 1]
	local nextStart = nextZone and nextZone.start or Rules.LENGTH
	if best > s and best < nextStart then
		goal.Text = `Your best is {math.ceil(best - s)}m ahead!`
	else
		goal.Text = `{nextZone and nextZone.name or "FINISH"} in {math.ceil(nextStart - s)}m`
	end
	local gap = s - front
	gapLabel.Text = gap < Rules.DANGER_GAP and `RISKY! x2 COINS  ({math.ceil(gap)}m)`
		or `Snowball {math.ceil(gap)}m behind`
	gapLabel.TextColor3 = gap < Rules.DANGER_GAP and RED or WHITE
	mirrorEdge.Color = gap < Rules.DANGER_GAP and RED or NAVY
	local glow = 1 - math.clamp((50 - gap) / 50, 0, 1) * 0.65
	for _, edge in edges do
		edge.BackgroundTransparency = glow
	end
end

function Hud.combo(count: number)
	combo.Text = count >= 3 and `COMBO x{count}` or ""
	if count >= 3 then
		punch(combo, 1.35)
	end
end

-- ===== Floating "+5" numbers =====

function Hud.popup(message: string, color: Color3)
	local label = text({
		Size = UDim2.fromOffset(170, 38),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, math.random(-110, 110), 0.44, math.random(-20, 20)),
		TextColor3 = color,
		Text = message,
	}, root)
	punch(label, 1.6)
	TweenService:Create(label, TweenInfo.new(0.7), {
		Position = label.Position - UDim2.fromOffset(0, 90),
		TextTransparency = 1,
	}):Play()
	TweenService:Create(label.UIStroke, TweenInfo.new(0.7), { Transparency = 1 }):Play()
	task.delay(0.7, label.Destroy, label)
end

-- ===== Big banner, one at a time =====

local banner = text({
	Size = UDim2.fromOffset(760, 70),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.2),
	Text = "",
	Visible = false,
}, root)
local queue = {}
function Hud.banner(message: string, color: Color3?)
	table.insert(queue, { message, color or GOLD })
	if #queue > 1 then
		return
	end
	task.spawn(function()
		while queue[1] do
			banner.Text = queue[1][1]
			banner.TextColor3 = queue[1][2]
			banner.Visible = true
			punch(banner, 0.3)
			task.wait(2)
			table.remove(queue, 1)
		end
		banner.Visible = false
	end)
end

-- ===== Left: coins and side buttons =====

local coins = text({
	Size = UDim2.fromOffset(230, 50),
	Position = UDim2.fromOffset(16, 0),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = GOLD,
	Text = "💰 0",
}, left)

-- Menus only show in the lobby, so nothing gets tapped by accident during a run.
local menu = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, left)
local function sideButton(order: number, color: Color3, onClick)
	local b = button({
		Size = UDim2.fromOffset(122, 50),
		Position = UDim2.fromOffset(16 + (order - 1) % 2 * 130, 58 + (order - 1) // 2 * 58),
		BackgroundColor3 = color,
	}, menu, onClick)
	local label = text({ Size = UDim2.new(1, -16, 1, -14), Position = UDim2.fromOffset(8, 7), Text = "" }, b)
	return b, label
end

-- ===== Bottom: upgrade shop =====

local shop = make("Frame", {
	Size = UDim2.fromOffset(620, 156),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	BackgroundTransparency = 1,
}, root)
local CARDS = {
	{ "Speed", "⚡ SPEED", "Outrun the ball longer", Color3.fromRGB(70, 150, 255) },
	{ "Coin", "💰 COINS", "+10% coins each", Color3.fromRGB(255, 160, 50) },
	{ "Magnet", "🧲 REACH", "Grab from farther away", Color3.fromRGB(235, 80, 140) },
}
local cards = {}

Hud.panels = {}
function Hud.closePanels()
	for _, frame in Hud.panels do
		frame.Visible = false
	end
end

function Hud.start(send: (string, any) -> ())
	for index, info in CARDS do
		local kind = info[1]
		local card = button(
			{
				Size = UDim2.fromOffset(196, 156),
				Position = UDim2.fromOffset((index - 1) * 212, 0),
				BackgroundColor3 = info[4],
			},
			shop,
			function()
				local level = player:GetAttribute(kind) or 0
				local affordable = (player:GetAttribute("Coins") or 0) >= Rules.cost(kind, level)
				if affordable and level < Rules.MAX_LEVEL[kind] then
					send("buy", kind)
				else
					Sfx.play("Error")
				end
			end
		)
		text({ Size = UDim2.new(1, -16, 0, 32), Position = UDim2.fromOffset(8, 8), Text = info[2] }, card)
		text({ Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 42), Text = info[3] }, card)
		local level = text({ Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 64), Text = "" }, card)
		local price = make("Frame", {
			Size = UDim2.new(1, -20, 0, 46),
			Position = UDim2.new(0, 10, 1, -56),
			BackgroundColor3 = GREEN,
		}, card)
		round(price, 12)
		local cost = text({ Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), Text = "" }, price)
		cards[kind] = { frame = card, level = level, price = price, cost = cost }
	end

	local gift, giftLabel = sideButton(1, Color3.fromRGB(235, 80, 140), function()
		if workspace:GetServerTimeNow() >= (player:GetAttribute("GiftAt") or math.huge) then
			send("gift")
		else
			Sfx.play("Error")
		end
	end)
	local rebirth, rebirthLabel = sideButton(3, GREY, function()
		if player:GetAttribute("CanRebirth") then
			send("rebirth")
		else
			Sfx.play("Error")
			Hud.banner("Reach the FINISH to rebirth!", WHITE)
		end
	end)
	local _, soundLabel
	_, soundLabel = sideButton(4, Color3.fromRGB(80, 100, 170), function()
		soundLabel.Text = Sfx.toggle() and "🔊 Sound" or "🔇 Muted"
	end)
	soundLabel.Text = "🔊 Sound"

	-- A pop-up window. Opening one closes the other.
	local function panel(heading: string)
		local frame = make("Frame", {
			Size = UDim2.fromOffset(640, 330),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			BackgroundColor3 = NAVY,
			BackgroundTransparency = 0.05,
			Visible = false,
			ZIndex = 5,
		}, root)
		round(frame, 24)
		make("UIStroke", { Thickness = 5, Color = GOLD }, frame)
		table.insert(Hud.panels, frame)
		local function toggle()
			local open = not frame.Visible
			Hud.closePanels()
			frame.Visible = open
			if open then
				Sfx.play("Click")
				punch(frame, 0.6)
			end
		end
		text({ Size = UDim2.fromOffset(500, 40), Position = UDim2.fromOffset(70, 14), Text = heading }, frame)
		local close = button({
			Size = UDim2.fromOffset(46, 46),
			Position = UDim2.new(1, -60, 0, 12),
			BackgroundColor3 = RED,
		}, frame, toggle)
		text({ Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), Text = "X" }, close)
		return frame, toggle
	end
	local skinPanel, toggleSkins = panel("SNOWBALL SKINS")
	local _, skinsLabel = sideButton(2, Color3.fromRGB(60, 170, 220), toggleSkins)
	skinsLabel.Text = "⚪ Skins"
	local skinCards = {}
	for index, skin in Rules.SKINS do
		local card = button(
			{
				Size = UDim2.fromOffset(140, 116),
				Position = UDim2.fromOffset(22 + (index - 1) % 4 * 152, 74 + (index - 1) // 4 * 126),
				BackgroundColor3 = Color3.fromRGB(60, 74, 130),
			},
			skinPanel,
			function()
				if Rules.skinOpen(player, index) then
					send("skin", index)
				else
					Sfx.play("Error")
				end
			end
		)
		local dot = make("Frame", {
			Size = UDim2.fromOffset(52, 52),
			Position = UDim2.new(0.5, -26, 0, 8),
			BackgroundColor3 = skin.color,
		}, card)
		round(dot, 26)
		make("UIStroke", { Thickness = 3, Color = WHITE }, dot)
		text({ Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 64), Text = skin.name }, card)
		local status = text({ Size = UDim2.new(1, -10, 0, 19), Position = UDim2.fromOffset(5, 90), Text = "" }, card)
		skinCards[index] = { frame = card, dot = dot, status = status }
	end

	-- The Robux shop. Players only see passes that have an ID; in Studio everything shows, for layout.
	local offers = {}
	for _, key in Rules.PASS_ORDER do
		table.insert(offers, { key = key, info = Rules.PASSES[key], kind = Enum.InfoType.GamePass })
	end
	table.insert(offers, {
		key = "CoinPack",
		info = { id = Rules.COIN_PACK_ID, title = "Coin Pack", text = "A big pile of coins", icon = "💎" },
		kind = Enum.InfoType.Product,
	})
	local shopPanel, toggleShop = panel("SHOP")
	local offerCount = 0
	for _, offer in offers do
		local info = offer.info
		if info.id == 0 and not RunService:IsStudio() then
			continue
		end
		offerCount += 1
		local card = button(
			{
				Size = UDim2.fromOffset(142, 236),
				Position = UDim2.fromOffset(20 + (offerCount - 1) * 152, 74),
				BackgroundColor3 = Color3.fromRGB(60, 74, 130),
			},
			shopPanel,
			function()
				if info.id > 0 then
					send("pass", offer.key)
				else
					Hud.banner("Add this pass ID in Rules.luau", WHITE)
				end
			end
		)
		text({ Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 12), Text = info.icon }, card)
		text({ Size = UDim2.new(1, -12, 0, 28), Position = UDim2.fromOffset(6, 78), Text = info.title }, card)
		text({
			Size = UDim2.new(1, -16, 0, 58),
			Position = UDim2.fromOffset(8, 112),
			Text = info.text,
			TextScaled = false,
			TextSize = 17,
			TextWrapped = true,
		}, card)
		local price = make("Frame", {
			Size = UDim2.new(1, -20, 0, 42),
			Position = UDim2.new(0, 10, 1, -52),
			BackgroundColor3 = GREEN,
		}, card)
		round(price, 12)
		local priceText =
			text({ Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), Text = "Buy" }, price)
		local function showOwned()
			if player:GetAttribute("Pass" .. offer.key) then
				priceText.Text = "OWNED"
				price.BackgroundColor3 = GREY
			end
		end
		player:GetAttributeChangedSignal("Pass" .. offer.key):Connect(showOwned)
		if info.id > 0 then
			task.spawn(function()
				local success, product =
					pcall(MarketplaceService.GetProductInfo, MarketplaceService, info.id, offer.kind)
				if success and product.PriceInRobux then
					priceText.Text = "R$ " .. product.PriceInRobux
				end
				showOwned()
			end)
		end
	end
	if offerCount > 0 then
		local _, shopLabel = sideButton(5, Color3.fromRGB(90, 190, 90), toggleShop)
		shopLabel.Text = "🛒 Shop"
	end

	local missionBox = make("Frame", {
		Size = UDim2.fromOffset(252, 58),
		Position = UDim2.fromOffset(16, 58 + 3 * 58),
		BackgroundColor3 = NAVY,
		BackgroundTransparency = 0.25,
	}, left)
	round(missionBox, 14)
	local missionText =
		text({ Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 5), Text = "" }, missionBox)
	local missionBar = make("Frame", {
		Size = UDim2.new(1, -16, 0, 18),
		Position = UDim2.fromOffset(8, 33),
		BackgroundColor3 = Color3.fromRGB(60, 74, 130),
	}, missionBox)
	round(missionBar, 9)
	local missionFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN }, missionBar)
	round(missionFill, 9)
	local missionCount = text({ Size = UDim2.fromScale(1, 1), Text = "" }, missionBar)

	local function refresh()
		local _, target, goalText = Rules.mission(player:GetAttribute("Mission") or 0)
		local progress = player:GetAttribute("MissionProgress") or 0
		missionText.Text = "🎯 " .. goalText
		missionFill.Size = UDim2.fromScale(math.clamp(progress / target, 0, 1), 1)
		missionCount.Text = `{progress} / {target}`
		for index, card in skinCards do
			local skin = Rules.SKINS[index]
			local open = Rules.skinOpen(player, index)
			local worn = (player:GetAttribute("Skin") or 1) == index
			card.dot.BackgroundTransparency = open and 0 or 0.6
			card.status.Text = worn and "EQUIPPED"
				or open and "Tap to use"
				or skin.pass and "VIP only"
				or `Reach {skin.need}m`
			card.status.TextColor3 = worn and GREEN or open and WHITE or GOLD
		end
		local wallet = player:GetAttribute("Coins") or 0
		coins.Text = "💰 " .. short(wallet)
		for kind, card in cards do
			local level = player:GetAttribute(kind) or 0
			local maxed = level >= Rules.MAX_LEVEL[kind]
			local cost = Rules.cost(kind, level)
			card.level.Text = kind == "Speed" and `{Rules.speed(level)} > {Rules.speed(level + 1)}` or `Level {level}`
			card.cost.Text = maxed and "MAX" or "💰 " .. short(cost)
			card.price.BackgroundColor3 = not maxed and wallet >= cost and GREEN or GREY
		end
		local ready = player:GetAttribute("CanRebirth") == true
		rebirth.BackgroundColor3 = ready and Color3.fromRGB(160, 80, 255) or GREY
		rebirthLabel.Text = ready and "⭐ REBIRTH!" or "⭐ Rebirth"
	end
	player.AttributeChanged:Connect(refresh)
	refresh()

	for kind, card in cards do
		local old = player:GetAttribute(kind)
		player:GetAttributeChangedSignal(kind):Connect(function()
			local new = player:GetAttribute(kind)
			if old and new > old then
				punch(card.frame, 1.15)
				Sfx.fanfare(3)
			end
			old = new
		end)
	end

	task.spawn(function()
		while true do
			local remaining = (player:GetAttribute("GiftAt") or math.huge) - workspace:GetServerTimeNow()
			if remaining <= 0 then
				giftLabel.Text = "🎁 OPEN!"
				punch(gift, 1.12)
			elseif remaining < math.huge then
				giftLabel.Text = string.format("🎁 %d:%02d", remaining // 60, remaining % 60)
			end
			-- Upgrades you can afford give a small nudge.
			for _, card in cards do
				if card.price.BackgroundColor3 == GREEN then
					punch(card.price, 1.1)
				end
			end
			task.wait(1)
		end
	end)
end

function Hud.coinPunch()
	punch(coins, 1.2)
end

-- ===== Results card =====

local results = make("Frame", {
	Size = UDim2.fromOffset(430, 250),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	BackgroundColor3 = NAVY,
	BackgroundTransparency = 0.12,
	Visible = false,
}, root)
round(results, 24)
make("UIStroke", { Thickness = 5, Color = GOLD }, results)
local function resultLine(y: number, height: number, color: Color3)
	return text(
		{ Size = UDim2.new(1, -30, 0, height), Position = UDim2.fromOffset(15, y), TextColor3 = color, Text = "" },
		results
	)
end
local title = resultLine(14, 52, WHITE)
local far = resultLine(72, 62, GOLD)
local earned = resultLine(140, 40, WHITE)
local hint = resultLine(194, 34, Color3.fromRGB(150, 225, 255))

local resultId = 0
function Hud.results(info)
	resultId += 1
	local id = resultId
	title.Text = info.outcome == "won" and "YOU DID IT!" or info.newBest and "NEW BEST!" or "SQUASHED!"
	title.TextColor3 = (info.newBest or info.outcome == "won") and GREEN or RED
	local nextZone = Rules.ZONES[Rules.zoneAt(info.distance) + 1]
	if info.outcome == "won" then
		hint.Text = "Tap REBIRTH for more coins forever"
	elseif info.best > info.distance and info.best - info.distance < 60 then
		hint.Text = `So close! {math.ceil(info.best - info.distance)}m from your best`
	else
		hint.Text = nextZone and `{nextZone.name} is only {math.ceil(nextZone.start - info.distance)}m further`
			or `The finish is only {math.ceil(Rules.LENGTH - info.distance)}m further`
	end
	results.Visible = true
	punch(results, 0.4)
	task.spawn(function()
		for i = 1, 24 do
			if id ~= resultId then
				return
			end
			far.Text = math.floor(info.distance * i / 24) .. "m"
			earned.Text = "+" .. short(info.coins * i / 24) .. " 💰"
			task.wait(0.03)
		end
		task.wait(3)
		if id == resultId then
			results.Visible = false
		end
	end)
end

-- Swaps between the hill display and the lobby display.
function Hud.setRunning(running: boolean)
	shop.Visible = not running
	menu.Visible = not running
	for _, item in { distance, bar, goal, gapLabel, combo, mirror } do
		item.Visible = running
	end
	if running then
		resultId += 1
		results.Visible = false
		Hud.closePanels()
	else
		for _, edge in edges do
			edge.BackgroundTransparency = 1
		end
	end
end

return Hud
