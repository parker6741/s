local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local ServerScriptService = game:GetService("ServerScriptService")
local Debris = game:GetService("Debris")

local PRODUCT = {
	FLING_ALL = 3502769335,
	AUTO_WIN  = 3502769090,
	KILL_ALL  = 3502768733,
}

local promptEvent = ReplicatedStorage:FindFirstChild("PromptProduct")
if not promptEvent then
	promptEvent = Instance.new("RemoteEvent")
	promptEvent.Name = "PromptProduct"
	promptEvent.Parent = ReplicatedStorage
end

local gs = ReplicatedStorage:WaitForChild("GameState")
local Phase = gs:WaitForChild("Phase")
local RoundId = gs:WaitForChild("RoundId")
local FinishCount = gs:WaitForChild("FinishCount")
local FinishGoal = gs:WaitForChild("FinishGoal")

local winsGuard = ServerScriptService:WaitForChild("WinsGuard")
local awardWin = winsGuard:WaitForChild("AwardWin")

local winPopup = ReplicatedStorage:WaitForChild("WinPopup")
local madeItPopup = ReplicatedStorage:FindFirstChild("MadeItPopup")

local spawnLocation = workspace:FindFirstChildWhichIsA("SpawnLocation")

local function teleportToSpawn(character)
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp and spawnLocation then
		hrp.CFrame = spawnLocation.CFrame + Vector3.new(0, 5, 0)
	end
end

local cooldown = {}
local function onCooldown(player, key, seconds)
	cooldown[player.UserId] = cooldown[player.UserId] or {}
	local t = cooldown[player.UserId][key] or 0
	if os.clock() < t then return true end
	cooldown[player.UserId][key] = os.clock() + seconds
	return false
end

local countedAutoRound = {}

local function doAutoWin(player)
	if Phase.Value ~= "Round" then return end

	local char = player.Character
	if not char then return end

	awardWin:Fire(player, 1)
	winPopup:FireClient(player)

	local uid = player.UserId
	local rid = RoundId.Value

	if countedAutoRound[uid] ~= rid then
		countedAutoRound[uid] = rid
		FinishCount.Value += 1

		if madeItPopup then
			madeItPopup:FireAllClients(player.Name, FinishCount.Value, FinishGoal.Value)
		end

		if FinishCount.Value >= FinishGoal.Value then
			Phase.Value = "Intermission"
		end
	end

	teleportToSpawn(char)
end

-- KILL ALL
local function doKillAll(buyer)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= buyer then
			local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Health = 0
			end
		end
	end
end

local function flingCharacter(buyer, targetPlayer)
	local char = targetPlayer.Character
	if not char then return end

	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then return end

	hrp.CFrame = hrp.CFrame + Vector3.new(0, 2.5, 0)

	hum.Sit = false
	hum:ChangeState(Enum.HumanoidStateType.Physics)

	local buyerHrp = buyer.Character and buyer.Character:FindFirstChild("HumanoidRootPart")
	local origin = buyerHrp and buyerHrp.Position

	local dir = Vector3.new(1, 0, 0)
	if origin then
		local d = (hrp.Position - origin)
		if d.Magnitude > 0.1 then
			dir = d.Unit
		end
	end

	local att = Instance.new("Attachment")
	att.Name = "FlingAttachment"
	att.Parent = hrp

	local vf = Instance.new("VectorForce")
	vf.Name = "FlingForce"
	vf.Attachment0 = att
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true

	local mass = hrp.AssemblyMass
	local horizontal = 35 -- push sideways strength
	local upward = 20      -- lift strength

	vf.Force = (dir * horizontal + Vector3.new(0, upward, 0)) * mass * 35
	vf.Parent = hrp

	hrp.AssemblyAngularVelocity = Vector3.new(0, 25, 0)

	Debris:AddItem(vf, 0.18)
	Debris:AddItem(att, 0.25)

	task.delay(0.35, function()
		if hum and hum.Parent then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

local function doFlingAll(buyer)
	print("✅ FLING ALL by" buyer.Name)

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= buyer then
			flingCharacter(buyer, plr)
		end
	end
end

promptEvent.OnServerEvent:Connect(function(player, action)
	if onCooldown(player, "PROMPT_" .. tostring(action), 1.2) then return end
	if typeof(action) ~= "string" then return end

	if action == "KILL_ALL" then
		MarketplaceService:PromptProductPurchase(player, PRODUCT.KILL_ALL)
	elseif action == "AUTO_WIN" then
		MarketplaceService:PromptProductPurchase(player, PRODUCT.AUTO_WIN)
	elseif action == "FLING_ALL" then
		MarketplaceService:PromptProductPurchase(player, PRODUCT.FLING_ALL)
	end
end)

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local pid = receipt.ProductId

	if pid == PRODUCT.KILL_ALL then
		if not onCooldown(player, "USE_KILL", 8) then
			doKillAll(player)
		end
	elseif pid == PRODUCT.AUTO_WIN then
		if not onCooldown(player, "USE_AUTO", 2) then
			doAutoWin(player)
		end
	elseif pid == PRODUCT.FLING_ALL then
		if not onCooldown(player, "USE_FLING", 8) then
			doFlingAll(player)
		end
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end
