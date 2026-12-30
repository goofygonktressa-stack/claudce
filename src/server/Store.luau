-- Game passes and the coin pack. The server checks ownership; the client can only ask to see the buy window.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage.Shared.Rules)
local Data = require(script.Parent.Data)

local Store = {}

local function grant(player: Player, key: string)
	player:SetAttribute("Pass" .. key, true)
end

function Store.load(player: Player)
	for key, pass in Rules.PASSES do
		if pass.id > 0 then
			task.spawn(function()
				local success, owned =
					pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
				if success and owned then
					grant(player, key)
				end
			end)
		end
	end
end

function Store.prompt(player: Player, key: any)
	local pass = Rules.PASSES[key]
	if pass and pass.id > 0 and not player:GetAttribute("Pass" .. key) then
		MarketplaceService:PromptGamePassPurchase(player, pass.id)
	elseif key == "CoinPack" and Rules.COIN_PACK_ID > 0 then
		MarketplaceService:PromptProductPurchase(player, Rules.COIN_PACK_ID)
	end
end

-- onChange(player) runs after coins or passes change.
function Store.start(onChange: (Player) -> ())
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		for key, pass in Rules.PASSES do
			if bought and pass.id == id then
				grant(player, key)
				onChange(player)
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local later = Enum.ProductPurchaseDecision.NotProcessedYet
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local profile = player and Data.get(player)
		if not profile or receipt.ProductId ~= Rules.COIN_PACK_ID then
			return later
		end
		-- Roblox can send the same receipt again, so paid receipts are remembered in the save.
		if not table.find(profile.Receipts, receipt.PurchaseId) then
			profile.Coins += Rules.coinPack(profile.Speed)
			table.insert(profile.Receipts, receipt.PurchaseId)
			if #profile.Receipts > 30 then
				table.remove(profile.Receipts, 1)
			end
			onChange(player)
		end
		return Data.save(player) and Enum.ProductPurchaseDecision.PurchaseGranted or later
	end
end

return Store
