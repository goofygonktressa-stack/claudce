local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sfx = {}

local IDS = {
	Coin = { 130378474223829, 0.35 },
	Pop = { 106984966606682, 0.6 },
	Click = { 106623224876186, 0.5 },
	Error = { 91501650514390, 0.4 },
	Down = { 96795857757261, 0.5 },
	Riser = { 94077390731779, 0.4 },
	Heartbeat = { 132163421525060, 0, true },
	Rumble = { 9118667934, 0, true },
	Thump = { 106984966606682, 0.35 },
	Chirp = { 106984966606682, 0.3 },
	Wind = { 9125742262, 0, true },
	Mountain = { 9112832297, 0, true },
	Birds = { 9112749254, 0, true },
	Lava = { 9112822924, 0, true },
	Crickets = { 9112764040, 0, true },
	Music = { 98402601706963, 0.18, true },
}

local group = Instance.new("SoundGroup")
group.Name = "Game"
group.Parent = SoundService

local sounds = {}
for name, info in IDS do
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxassetid://" .. info[1]
	sound.Volume = info[2]
	sound.Looped = info[3] == true
	sound.SoundGroup = group
	sound.Parent = group
	sounds[name] = sound
	if sound.Looped then
		sound:Play()
	end
end

function Sfx.play(name: string, pitch: number?)
	sounds[name].PlaybackSpeed = pitch or 1
	sounds[name].TimePosition = 0
	sounds[name]:Play()
end

function Sfx.pitch(name: string, speed: number)
	sounds[name].PlaybackSpeed = speed
end

function Sfx.volume(name: string, volume: number)
	sounds[name].Volume = volume
end

-- Each zone mixes a steady bed of sound; the mix fades over when the zone changes.
local BEDS = {
	{ Wind = 0.12, Mountain = 0.3 },
	{ Wind = 0.28, Mountain = 0.1 },
	{ Wind = 0.06, Birds = 0.28 },
	{ Wind = 0.12, Birds = 0.35 },
	{ Lava = 0.5 },
	{ Wind = 0.1, Crickets = 0.35 },
}
function Sfx.ambience(zone: number)
	for _, name in { "Wind", "Mountain", "Birds", "Lava", "Crickets" } do
		TweenService:Create(sounds[name], TweenInfo.new(2.5), { Volume = BEDS[zone][name] or 0 }):Play()
	end
end

-- Rising notes, for wins and level-ups.
function Sfx.fanfare(notes: number)
	task.spawn(function()
		for index = 0, notes - 1 do
			Sfx.play("Coin", 2 ^ (index * 2 / 12))
			task.wait(0.09)
		end
	end)
end

function Sfx.toggle(): boolean
	group.Volume = group.Volume > 0 and 0 or 1
	return group.Volume > 0
end

return Sfx
