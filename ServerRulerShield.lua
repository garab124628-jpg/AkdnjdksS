local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remote = ReplicatedStorage:FindFirstChild("ServerRulerShieldEvent")
if not Remote then
	Remote = Instance.new("RemoteEvent")
	Remote.Name = "ServerRulerShieldEvent"
	Remote.Parent = ReplicatedStorage
end

local RULER_NAMES = {
	["3MARxXxXX_7"] = true,
}
local RULERS = {
	[7] = true,
}

local MAX_SPEED = 140
local COOLDOWN = 0.45
local lastCall = {}
local frozenPlayers = {}
local lockDownMode = false

local function resolveRuler(plr: Player)
	if RULER_NAMES[plr.Name] or RULERS[plr.UserId] then
		RULERS[plr.UserId] = true
	end
end

for _, plr in ipairs(Players:GetPlayers()) do
	resolveRuler(plr)
end

local function isRuler(plr: Player): boolean
	if RULERS[plr.UserId] == true or RULER_NAMES[plr.Name] then
		RULERS[plr.UserId] = true
		return true
	end
	if next(RULERS) == nil and next(RULER_NAMES) == nil then
		return plr.UserId == game.CreatorId
	end
	return false
end

local function clearMotion(char: Model?)
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and hum.Sit then
		hum.Sit = false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

local function protectRuler(plr: Player, char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root then return end

	local lastSafeCFrame = root.CFrame

	hum.Seated:Connect(function(active)
		if active then
			clearMotion(char)
		end
	end)

	task.spawn(function()
		while char.Parent and hum.Health > 0 do
			if root.AssemblyLinearVelocity.Magnitude > MAX_SPEED then
				clearMotion(char)
				root.CFrame = lastSafeCFrame
			elseif hum.FloorMaterial ~= Enum.Material.Air then
				lastSafeCFrame = root.CFrame
			end
			task.wait(0.15)
		end
	end)
end

local function protectPlayer(plr: Player, char: Model)
	if isRuler(plr) then
		protectRuler(plr, char)
		return
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root then return end

	hum.Seated:Connect(function(active, seat)
		if active and seat and seat:GetAttribute("AllowSit") == false then
			clearMotion(char)
		end
	end)

	task.spawn(function()
		while char.Parent and hum.Health > 0 do
			if frozenPlayers[plr.UserId] then
				root.Anchored = true
				clearMotion(char)
			else
				root.Anchored = false
				if root.AssemblyLinearVelocity.Magnitude > MAX_SPEED then
					clearMotion(char)
				end
			end
			task.wait(0.2)
		end
	end)
end

Players.PlayerAdded:Connect(function(plr)
	resolveRuler(plr)
	plr.CharacterAdded:Connect(function(char)
		task.wait(0.2)
		protectPlayer(plr, char)
	end)
end)

Remote.OnServerEvent:Connect(function(ruler: Player, action: string, targetName: string?)
	if not isRuler(ruler) then return end

	local now = os.clock()
	if lastCall[ruler.UserId] and (now - lastCall[ruler.UserId]) < COOLDOWN then
		return
	end
	lastCall[ruler.UserId] = now

	if action == "UnseatAll" or action == "ResetAllSpeeds" then
		for _, p in ipairs(Players:GetPlayers()) do
			clearMotion(p.Character)
		end
	elseif action == "FreezeAllOthers" then
		for _, p in ipairs(Players:GetPlayers()) do
			if not isRuler(p) then
				frozenPlayers[p.UserId] = true
			end
		end
	elseif action == "UnfreezeAll" then
		table.clear(frozenPlayers)
		for _, p in ipairs(Players:GetPlayers()) do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then root.Anchored = false end
		end
	elseif action == "ToggleLockdown" then
		lockDownMode = not lockDownMode
	elseif type(targetName) == "string" then
		local target = Players:FindFirstChild(targetName)
		if not target or isRuler(target) then return end

		local rRoot = ruler.Character and ruler.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local tRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?

		if action == "Bring" and rRoot and tRoot then
			clearMotion(target.Character)
			tRoot.CFrame = rRoot.CFrame * CFrame.new(4, 0, 0)
		elseif action == "TP" and rRoot and tRoot then
			clearMotion(ruler.Character)
			rRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, -4)
		elseif action == "ToggleFreeze" then
			frozenPlayers[target.UserId] = not frozenPlayers[target.UserId]
		elseif action == "Kick" then
			target:Kick()
		end
	end
end)

Players.PlayerRemoving:Connect(function(plr)
	lastCall[plr.UserId] = nil
	frozenPlayers[plr.UserId] = nil
end)
