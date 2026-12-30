-- Loads and saves player progress. If loading fails the player can play, but nothing is saved over their old data.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Data = {}

local DEFAULTS = {
	Coins = 0,
	Best = 0,
	Wins = 0,
	Speed = 0,
	Coin = 0,
	Magnet = 0,
	Rebirths = 0,
	CanRebirth = false,
	Days = 0,
	LastDay = 0,
	Skin = 1,
	Mission = 0,
	MissionProgress = 0,
}

local profiles = {}
local saveable = {}

-- Unpublished places have no data stores.
local ok, store, board = pcall(function()
	return DataStoreService:GetDataStore("Progress_v1"), DataStoreService:GetOrderedDataStore("BestDistance_v1")
end)
if not ok then
	warn("Progress will not be saved: " .. tostring(store))
	store, board = nil, nil
end

local function retry(callback)
	local success, result
	for attempt = 1, 3 do
		success, result = pcall(callback)
		if success then
			return true, result
		end
		task.wait(attempt)
	end
	warn("Data store request failed: " .. tostring(result))
	return false, nil
end

function Data.load(player: Player)
	local profile = table.clone(DEFAULTS)
	if store then
		local success, saved = retry(function()
			return store:GetAsync("User_" .. player.UserId)
		end)
		saveable[player] = success
		for key, value in saved or {} do
			if DEFAULTS[key] ~= nil or key == "Receipts" then
				profile[key] = value
			end
		end
	end
	profile.Receipts = profile.Receipts or {}
	profiles[player] = profile
	return profile
end

function Data.get(player: Player)
	return profiles[player]
end

-- shortcut: no session lock, so a player in two servers keeps the last save. Add one before trading exists.
-- Returns true once the progress is safely stored.
function Data.save(player: Player): boolean
	local profile = profiles[player]
	if not (profile and saveable[player]) then
		return false
	end
	local snapshot = table.clone(profile)
	local stored = retry(function()
		return store:UpdateAsync("User_" .. player.UserId, function()
			return snapshot, { player.UserId }
		end)
	end)
	if snapshot.Best > 0 then
		retry(function()
			return board:SetAsync(tostring(player.UserId), math.floor(snapshot.Best), { player.UserId })
		end)
	end
	return stored
end

function Data.release(player: Player)
	Data.save(player)
	profiles[player] = nil
	saveable[player] = nil
end

local names = {}
-- Lines for the lobby board. Falls back to players in this server when there is no global data.
function Data.topRunners(): { string }
	local entries = {}
	if board then
		local success, pages = retry(function()
			return board:GetSortedAsync(false, 8)
		end)
		for _, entry in success and pages:GetCurrentPage() or {} do
			local id = tonumber(entry.key)
			if id and not names[id] then
				local found, name = pcall(Players.GetNameFromUserIdAsync, Players, id)
				names[id] = found and name or nil
			end
			table.insert(entries, { name = names[id] or "Player", best = entry.value })
		end
	end
	if #entries == 0 then
		for player, profile in profiles do
			table.insert(entries, { name = player.Name, best = profile.Best })
		end
		table.sort(entries, function(a, b)
			return a.best > b.best
		end)
	end
	local lines = {}
	for index, entry in entries do
		if index <= 8 then
			table.insert(lines, `{index}. {entry.name} - {math.floor(entry.best)}m`)
		end
	end
	return lines
end

return Data
