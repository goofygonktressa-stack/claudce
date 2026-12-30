local SoundService = game:GetService("SoundService")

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

function Sfx.volume(name: string, volume: number)
	sounds[name].Volume = volume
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
