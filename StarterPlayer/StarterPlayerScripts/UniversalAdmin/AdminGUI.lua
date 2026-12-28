-- Universal Admin local UI prototype.
-- Paste/run this in the Roblox Studio CLIENT command context during a test.
-- Everything in this script is local to the client and is only a UI preview.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
assert(player, "Run this from the Roblox Studio Client command context during Play mode.")
local playerGui = player:WaitForChild("PlayerGui")

local fly = {
	enabled = false,
	speed = 60,
	attachment = nil,
	linearVelocity = nil,
	alignOrientation = nil,
	root = nil,
	humanoid = nil,
	oldPlatformStand = false,
	oldAutoRotate = true,
	step = nil,
}

local function stopFlight()
	fly.enabled = false
	if fly.step then fly.step:Disconnect(); fly.step = nil end
	if fly.linearVelocity then fly.linearVelocity:Destroy(); fly.linearVelocity = nil end
	if fly.alignOrientation then fly.alignOrientation:Destroy(); fly.alignOrientation = nil end
	if fly.attachment then fly.attachment:Destroy(); fly.attachment = nil end
	if fly.humanoid and fly.humanoid.Parent then
		fly.humanoid.PlatformStand = fly.oldPlatformStand
		fly.humanoid.AutoRotate = fly.oldAutoRotate
		if not fly.oldPlatformStand then
			fly.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
	fly.root = nil
	fly.humanoid = nil
end

local function startFlight()
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart")
	local humanoid = character:WaitForChild("Humanoid")
	if fly.enabled and fly.root == root and fly.step then return end
	if fly.enabled then stopFlight() end
	if fly.step then fly.step:Disconnect(); fly.step = nil end
	if fly.linearVelocity then fly.linearVelocity:Destroy() end
	if fly.alignOrientation then fly.alignOrientation:Destroy() end
	if fly.attachment then fly.attachment:Destroy() end

	fly.root = root
	fly.humanoid = humanoid
	fly.oldPlatformStand = humanoid.PlatformStand
	fly.oldAutoRotate = humanoid.AutoRotate
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false

	local attachment = Instance.new("Attachment")
	attachment.Name = "LocalAdminFlyAttachment"
	attachment.Parent = root
	fly.attachment = attachment

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "LocalAdminFlyVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.ForceLimitsEnabled = false
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = root
	fly.linearVelocity = velocity

	local orientation = Instance.new("AlignOrientation")
	orientation.Name = "LocalAdminFlyOrientation"
	orientation.Attachment0 = attachment
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.RigidityEnabled = false
	orientation.Responsiveness = 25
	orientation.MaxTorque = math.huge
	orientation.CFrame = root.CFrame
	orientation.Parent = root
	fly.alignOrientation = orientation

	fly.enabled = true
	fly.step = RunService.RenderStepped:Connect(function()
		if not fly.enabled or not root.Parent then return end
		local camera = workspace.CurrentCamera
		if not camera then return end
		local direction = Vector3.zero
		local look = camera.CFrame.LookVector
		local flatForward = Vector3.new(look.X, 0, look.Z)
		if flatForward.Magnitude > 0.001 then flatForward = flatForward.Unit end
		local flatRight = Vector3.new(-flatForward.Z, 0, flatForward.X)
		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then direction += flatForward end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then direction -= flatForward end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then direction += flatRight end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then direction -= flatRight end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then direction += Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then direction -= Vector3.yAxis end
		end
		if direction.Magnitude > 1 then direction = direction.Unit end
		local boost = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and 1.5 or 1
		velocity.VectorVelocity = direction * fly.speed * boost

		if flatForward.Magnitude > 0.001 then
			orientation.CFrame = CFrame.lookAt(root.Position, root.Position + flatForward)
		end
	end)
end

local function setFlightEnabled(enabled)
	if enabled then
		startFlight()
	else
		stopFlight()
	end
	return true, enabled and "Flight enabled" or "Flight disabled"
end

player.CharacterRemoving:Connect(function(character)
	if fly.root and fly.root:IsDescendantOf(character) then stopFlight() end
end)

local eggTween
local eggMotionHumanoid
local eggMotionRoot
local eggOldPlatformStand
local eggOldAutoRotate
local eggOldRootAnchored
local pendingPickupEggId
local pickupAttemptToken = 0
local pickupTransparency = {}
local transparencyConnection
local pickupCollision = {}
local noclipActive = false
local noclipConnection
local selectedEggZone
local eggTravelSpeed = 100
local autoFarmEnabled = false
local autoFarmToken = 0
local savedReturnCFrame
local runAutofarmCycle
local slideToEggInZone

local function logCharacterTransparency(character, stage)
	if not character then
		print("[EggDebug] transparency", stage, "character missing")
		return
	end
	print("[EggDebug] transparency", stage, character:GetFullName())
	for _, instance in ipairs(character:GetDescendants()) do
		if instance:IsA("BasePart") then
			print("[EggDebug] part", instance:GetFullName(), "LocalTransparencyModifier", instance.LocalTransparencyModifier)
		elseif instance:IsA("Decal") or instance:IsA("Texture") then
			print("[EggDebug] visual", instance:GetFullName(), "Transparency", instance.Transparency)
		end
	end
end

local function setPickupTransparency(character, isTransparent)
	if isTransparent then
		if not character then return end
		if transparencyConnection then transparencyConnection:Disconnect(); transparencyConnection = nil end
		for instance, oldValue in pairs(pickupTransparency) do
			if instance.Parent then
				if instance:IsA("BasePart") then
					instance.LocalTransparencyModifier = oldValue
				elseif instance:IsA("Decal") or instance:IsA("Texture") then
					instance.Transparency = oldValue
				end
			end
		end
		table.clear(pickupTransparency)
		local function hide(instance)
			if instance:IsA("BasePart") then
				pickupTransparency[instance] = instance.LocalTransparencyModifier
				instance.LocalTransparencyModifier = 1
			elseif instance:IsA("Decal") or instance:IsA("Texture") then
				pickupTransparency[instance] = instance.Transparency
				instance.Transparency = 1
			end
		end
		for _, instance in ipairs(character:GetDescendants()) do hide(instance) end
		transparencyConnection = character.DescendantAdded:Connect(hide)
		return
	end
	if transparencyConnection then transparencyConnection:Disconnect(); transparencyConnection = nil end

	for instance, oldValue in pairs(pickupTransparency) do
		if instance.Parent then
			if instance:IsA("BasePart") then
				instance.LocalTransparencyModifier = oldValue
			elseif instance:IsA("Decal") or instance:IsA("Texture") then
				instance.Transparency = oldValue
			end
		end
	end
	table.clear(pickupTransparency)
end

local function setPickupNoclip(character, enabled)
	if enabled then
		if noclipActive or not character then return end
		noclipActive = true
		local function disableCollision(instance)
			if instance:IsA("BasePart") then
				pickupCollision[instance] = instance.CanCollide
				instance.CanCollide = false
			end
		end
		for _, instance in ipairs(character:GetDescendants()) do disableCollision(instance) end
		noclipConnection = character.DescendantAdded:Connect(disableCollision)
		return
	end
	if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
	for instance, oldValue in pairs(pickupCollision) do
		if instance.Parent then instance.CanCollide = oldValue end
	end
	table.clear(pickupCollision)
	noclipActive = false
end

local function restoreEggMotion()
	if eggMotionRoot and eggMotionRoot.Parent then
		eggMotionRoot.Anchored = eggOldRootAnchored
	end
	if eggMotionHumanoid and eggMotionHumanoid.Parent then
		eggMotionHumanoid.PlatformStand = eggOldPlatformStand
		eggMotionHumanoid.AutoRotate = eggOldAutoRotate
	end
	eggMotionRoot = nil
	eggMotionHumanoid = nil
end

local function activateEggStealPrompt(targetEgg)
	local egg = targetEgg:FindFirstChild("Egg")
	local defaultEgg = egg and egg:FindFirstChild("default")
	local promptOrigin = defaultEgg and defaultEgg:FindFirstChild("StealPromptOrigin")
	local prompt = promptOrigin and promptOrigin:FindFirstChild("StealPrompt")
	if not prompt or not prompt:IsA("ProximityPrompt") then
		warn("UniversalAdmin: StealPrompt was not found under", targetEgg:GetFullName())
		setPickupTransparency(player.Character, false)
		setPickupNoclip(player.Character, false)
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local promptPart = prompt.Parent and prompt.Parent:IsA("BasePart") and prompt.Parent or nil
	local promptDistance = root and promptPart and (root.Position - promptPart.Position).Magnitude or nil
	print("[EggDebug] before prompt", targetEgg.Name, prompt:GetFullName(), "Enabled", prompt.Enabled, "HoldDuration", prompt.HoldDuration, "MaxActivationDistance", prompt.MaxActivationDistance, "Distance", promptDistance)

	pendingPickupEggId = targetEgg.Name
	pickupAttemptToken += 1
	local attemptToken = pickupAttemptToken
	local character = player.Character
	if character then
		logCharacterTransparency(character, "before hide")
		setPickupTransparency(character, true)
		logCharacterTransparency(character, "after hide")
	end
	task.delay(8, function()
		if pendingPickupEggId == targetEgg.Name and pickupAttemptToken == attemptToken then
			print("[EggDebug] pickup confirmation timed out", targetEgg.Name)
			pendingPickupEggId = nil
			setPickupTransparency(player.Character, false)
			logCharacterTransparency(player.Character, "after pickup timeout restore")
			setPickupNoclip(player.Character, false)
			local token = autoFarmToken
			if autoFarmEnabled then
				task.delay(1, function()
					if autoFarmEnabled and token == autoFarmToken and runAutofarmCycle then
						runAutofarmCycle(token)
					end
				end)
			end
		end
	end)
	local ok, message = pcall(function()
		prompt.HoldDuration = 0.01
		prompt:InputHoldBegin()
		task.wait(0.03)
		prompt:InputHoldEnd()
	end)
	print("[EggDebug] prompt call", targetEgg.Name, "pcall succeeded", ok, "result", tostring(message), "HoldDuration after", tostring(prompt.HoldDuration))
	if not ok then
		pendingPickupEggId = nil
		pickupAttemptToken += 1
		setPickupTransparency(player.Character, false)
		logCharacterTransparency(player.Character, "after prompt error restore")
		setPickupNoclip(player.Character, false)
		warn("UniversalAdmin: couldn't activate StealPrompt:", message)
	end
end


local function slideBackToStartPosition()
	if not savedReturnCFrame then
		warn("UniversalAdmin: saved return position is missing")
		setPickupTransparency(player.Character, false)
		setPickupNoclip(player.Character, false)
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		setPickupTransparency(player.Character, false)
		setPickupNoclip(player.Character, false)
		return
	end

	local targetCFrame = savedReturnCFrame
	local duration = math.max((targetCFrame.Position - root.Position).Magnitude / 70, 0.03)
	local oldPlatformStand = humanoid.PlatformStand
	local oldAutoRotate = humanoid.AutoRotate
	local oldRootAnchored = root.Anchored
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	root.Anchored = true

	local tween = TweenService:Create(
		root,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = targetCFrame }
	)
	tween.Completed:Connect(function(playbackState)
		print("[EggDebug] return tween completed", tostring(playbackState), "egg", tostring(pendingPickupEggId))
		if root.Parent then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.Anchored = oldRootAnchored
		end
		if humanoid.Parent then
			humanoid.PlatformStand = oldPlatformStand
			humanoid.AutoRotate = oldAutoRotate
			if not oldPlatformStand then humanoid:ChangeState(Enum.HumanoidStateType.GettingUp) end
		end
		if playbackState ~= Enum.PlaybackState.Completed then
			warn("UniversalAdmin: return slide did not complete")
		end
		setPickupTransparency(player.Character, false)
		logCharacterTransparency(player.Character, "after return restore")
		setPickupNoclip(player.Character, false)
		if playbackState == Enum.PlaybackState.Completed and autoFarmEnabled then
			local token = autoFarmToken
			task.delay(0.6, function()
				if autoFarmEnabled and token == autoFarmToken and runAutofarmCycle then
					runAutofarmCycle(token)
				end
			end)
		elseif not autoFarmEnabled then
			savedReturnCFrame = nil
		end
	end)
	tween:Play()
end

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
local eggRemotes = remotes and remotes:FindFirstChild("Eggs")
local eggPickedUpEvent = eggRemotes and eggRemotes:FindFirstChild("EggPickedUp")
if eggPickedUpEvent and eggPickedUpEvent:IsA("RemoteEvent") then
	eggPickedUpEvent.OnClientEvent:Connect(function(eggId, pickerUserId)
		print("[EggDebug] EggPickedUp received", "eggId", tostring(eggId), "pickerUserId", tostring(pickerUserId), "expected", tostring(pendingPickupEggId), "localUserId", tostring(player.UserId))
		if not pendingPickupEggId or tostring(eggId) ~= pendingPickupEggId then
			print("[EggDebug] pickup event ignored: egg ID did not match")
			return
		end
		if pickerUserId ~= nil and tostring(pickerUserId) ~= tostring(player.UserId) then
			print("[EggDebug] pickup event ignored: picker user ID did not match")
			return
		end
		print("[EggDebug] pickup event matched; starting return")
		pendingPickupEggId = nil
		pickupAttemptToken += 1
		task.spawn(slideBackToStartPosition)
	end)
else
	warn("UniversalAdmin: optional EggPickedUp RemoteEvent is unavailable; return confirmation is disabled")
end

local function normalizeZone(value)
	local compact = string.gsub(string.lower(tostring(value or "")), "[^%w]", "")
	if compact == "arctic" then return "artic" end
	return compact
end

local function diagnoseActiveEggs()
	local activeEggs = workspace:FindFirstChild("ActiveEggs")
	if not activeEggs then return false, "workspace.ActiveEggs was not found" end

	local count = 0
	print("=== UniversalAdmin egg diagnostics ===")
	for _, instance in ipairs(activeEggs:GetDescendants()) do
		if instance:IsA("Model") and string.match(instance.Name, "^EGG_%d+$") then
			count += 1
			local ok, position = pcall(function() return instance:GetPivot().Position end)
			local prompt = instance:FindFirstChild("StealPrompt", true)
			print(
				"Egg:", instance:GetFullName(),
				"Zone:", tostring(instance:GetAttribute("Zone")),
				"Position:", ok and tostring(position) or "unavailable",
				"Prompt:", prompt and (prompt:GetFullName() .. " [" .. prompt.ClassName .. "]") or "missing"
			)
		end
	end
	print("Egg models found:", count)
	return true, "Printed " .. tostring(count) .. " egg models to Output"
end

slideToEggInZone = function(zoneName)
	local activeEggs = workspace:FindFirstChild("ActiveEggs")
	if not activeEggs then return false, "workspace.ActiveEggs was not found" end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return false, "Character is not ready" end

	local targetEgg
	local nearestDistance = math.huge
	local seenZones = {}
	for _, candidate in ipairs(activeEggs:GetChildren()) do
		if candidate:IsA("Model") and string.match(candidate.Name, "^EGG_%d+$") then
			local zoneAttribute = candidate:GetAttribute("Zone")
			if zoneAttribute ~= nil then seenZones[tostring(zoneAttribute)] = true end
			if normalizeZone(zoneAttribute) == normalizeZone(zoneName) then
				local distance = (candidate:GetPivot().Position - root.Position).Magnitude
				if distance < nearestDistance then
					nearestDistance = distance
					targetEgg = candidate
				end
			end
		end
	end
	if not targetEgg then
		local zoneNames = {}
		for name in pairs(seenZones) do table.insert(zoneNames, name) end
		table.sort(zoneNames)
		local detail = #zoneNames > 0 and (" Zones seen: " .. table.concat(zoneNames, ", ")) or " No Zone attributes found."
		return false, "No " .. zoneName .. " egg found in ActiveEggs." .. detail
	end
	if not autoFarmEnabled then savedReturnCFrame = root.CFrame end
	pendingPickupEggId = nil
	pickupAttemptToken += 1

	if eggTween then
		local previousTween = eggTween
		eggTween = nil
		previousTween:Cancel()
		restoreEggMotion()
	end
	if fly.enabled then stopFlight() end
	setPickupNoclip(character, true)

	eggMotionHumanoid = humanoid
	eggMotionRoot = root
	eggOldPlatformStand = humanoid.PlatformStand
	eggOldAutoRotate = humanoid.AutoRotate
	eggOldRootAnchored = root.Anchored
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	root.Anchored = true
	local raisedCFrame = root.CFrame + Vector3.new(0, 2, 0)
	root.CFrame = raisedCFrame

	local targetPosition = targetEgg:GetPivot().Position + Vector3.new(0, 2, 0)
	local distance = (targetPosition - raisedCFrame.Position).Magnitude
	local duration = math.max(distance / eggTravelSpeed, 0.03)
	local targetCFrame = raisedCFrame + (targetPosition - raisedCFrame.Position)
	local tween = TweenService:Create(
		root,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = targetCFrame }
	)
	eggTween = tween
	tween.Completed:Connect(function(playbackState)
		if eggTween ~= tween then return end
		eggTween = nil
		restoreEggMotion()
		if playbackState == Enum.PlaybackState.Completed then
			task.spawn(activateEggStealPrompt, targetEgg)
		end
	end)
	tween:Play()
	return true, "Sliding to " .. targetEgg.Name
end

runAutofarmCycle = function(token)
	if not autoFarmEnabled or token ~= autoFarmToken then return end
	local ok, message = slideToEggInZone(selectedEggZone)
	if not ok then
		warn("UniversalAdmin autofarm:", message)
		task.delay(2, function()
			if autoFarmEnabled and token == autoFarmToken then
				runAutofarmCycle(token)
			end
		end)
	end
end

local function setAutofarmEnabled(enabled)
	if enabled and not eggPickedUpEvent then
		return false, "Autofarm needs the EggPickedUp RemoteEvent"
	end
	if enabled then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then return false, "Character is not ready" end
		savedReturnCFrame = root.CFrame
	end
	autoFarmEnabled = enabled == true
	autoFarmToken += 1
	if not autoFarmEnabled then
		pendingPickupEggId = nil
		pickupAttemptToken += 1
		if eggTween then
			local previousTween = eggTween
			eggTween = nil
			previousTween:Cancel()
			restoreEggMotion()
		end
		setPickupTransparency(player.Character, false)
		setPickupNoclip(player.Character, false)
		if not eggTween then savedReturnCFrame = nil end
		return true, "Autofarm stopped"
	end
	local token = autoFarmToken
	task.defer(runAutofarmCycle, token)
	return true, "Autofarm started: " .. selectedEggZone
end

-- Add place-specific pages under the matching place ID. This table is embedded
-- so the entire prototype can be pasted and run as one client script.
local featuresByPlaceId = {
	["120227620536802"] = {
		Title = "Game Feature Preview",
		Pages = {
			{
				id = "player",
				icon = "◉",
				title = "Player",
				description = "Reusable controls for player related features",
				actions = {
					{
						id = "fly",
						title = "Fly",
						description = "WASD to move, Space up, Ctrl down, Shift boost",
						kind = "toggle",
						default = false,
						run = setFlightEnabled,
					},
					{
						id = "fly_speed",
						title = "Fly speed",
						description = "Enter a speed from 10 to 200",
						kind = "number",
						value = 60,
						min = 10,
						max = 200,
						run = function(value)
							fly.speed = value
							return true, "Fly speed set to " .. tostring(value)
						end,
					},
					{
						id = "sample_toggle",
						title = "Sample toggle",
						description = "A reusable on or off control",
						kind = "toggle",
						default = false,
						run = function(_enabled) return true, "Preview toggle changed" end,
					},
					{
						id = "sample_action",
						title = "Sample action",
						description = "A reusable one click action button",
						kind = "button",
						buttonText = "Run",
						run = function() return true, "Preview action ran" end,
					},
				},
			},
			{
				id = "eggs",
				icon = "◎",
				title = "Eggs",
				description = "Find the nearest egg in a selected zone",
				actions = {},
			},
		},
	},
}

local eggZones = {
	{ id = "egg_grassland", title = "Grassland", color = Color3.fromRGB(87, 176, 102) },
	{ id = "egg_forest", title = "Forest", color = Color3.fromRGB(42, 125, 82) },
	{ id = "egg_desert", title = "Desert", color = Color3.fromRGB(206, 157, 75) },
	{ id = "egg_jungle", title = "Jungle", color = Color3.fromRGB(26, 147, 111) },
	{ id = "egg_artic", title = "Artic", color = Color3.fromRGB(104, 177, 219) },
	{ id = "egg_deep_ocean", title = "DeepOcean", zone = "Deep Ocean", color = Color3.fromRGB(47, 101, 190) },
	{ id = "egg_dino_valley", title = "DinoValley", zone = "Dino Valley", color = Color3.fromRGB(158, 120, 76) },
	{ id = "egg_volcano", title = "Volcano", color = Color3.fromRGB(220, 83, 61) },
	{ id = "egg_cosmic_realm", title = "CosmicRealm", zone = "Cosmic Realm", color = Color3.fromRGB(146, 92, 214) },
	{ id = "egg_bamboo_forest", title = "BambooForest", zone = "Bamboo Forest", color = Color3.fromRGB(111, 164, 74) },
	{ id = "egg_cherry_blossom", title = "CherryBlossom", zone = "Cherry Blossom", color = Color3.fromRGB(222, 117, 166) },
}

local actionColorsByName = {}
local zoneColorsByTitle = {}
local zoneOptions = {}
for _, zone in ipairs(eggZones) do
	actionColorsByName[zone.id] = zone.color
	zoneColorsByTitle[zone.title] = zone.color
	table.insert(zoneOptions, zone.title)
end
actionColorsByName.fly = Color3.fromRGB(116, 105, 255)
actionColorsByName.fly_speed = Color3.fromRGB(72, 82, 105)
actionColorsByName.player = Color3.fromRGB(116, 105, 255)
actionColorsByName.eggs = Color3.fromRGB(222, 117, 166)
actionColorsByName.egg_area = Color3.fromRGB(63, 73, 94)
actionColorsByName.egg_go = Color3.fromRGB(222, 117, 166)
actionColorsByName.egg_speed = Color3.fromRGB(72, 82, 105)
actionColorsByName.autofarm = Color3.fromRGB(99, 164, 115)

selectedEggZone = eggZones[1].zone or eggZones[1].title
local eggsActions = featuresByPlaceId["120227620536802"].Pages[2].actions
table.insert(eggsActions, {
	id = "egg_area",
	title = "Farm area",
	description = "Select which zone to search",
	kind = "dropdown",
	value = eggZones[1].title,
	options = zoneOptions,
	onSelect = function(label)
		for _, zone in ipairs(eggZones) do
			if zone.title == label then
				selectedEggZone = zone.zone or zone.title
				return
			end
		end
	end,
})
table.insert(eggsActions, {
	id = "egg_go",
	title = "Go to selected area",
	description = "Pickup, then return to the position where you started",
	kind = "button",
	buttonText = "Go",
	run = function() return slideToEggInZone(selectedEggZone) end,
})
table.insert(eggsActions, {
	id = "egg_speed",
	title = "Travel speed",
	description = "Outbound speed from 1 to 5000 studs per second",
	kind = "number",
	value = eggTravelSpeed,
	min = 1,
	max = 5000,
	run = function(value)
		eggTravelSpeed = value
		return true, "Egg travel speed set to " .. tostring(value)
	end,
})
table.insert(eggsActions, {
	id = "egg_diagnostics",
	title = "Diagnose eggs",
	description = "Print egg zones, positions, and prompt paths to Output",
	kind = "button",
	buttonText = "Scan",
	run = diagnoseActiveEggs,
})
table.insert(eggsActions, {
	id = "autofarm",
	title = "Autofarm",
	description = "Repeat pickup and return to your saved starting position",
	kind = "toggle",
	default = false,
	run = setAutofarmEnabled,
})

local feature = featuresByPlaceId[tostring(game.PlaceId)] or {
	Title = "Universal Admin Preview",
	Pages = {
		{
			id = "preview",
			icon = "✦",
			title = "Preview",
			description = "Example controls to preview the reusable panel",
			actions = {
				{
					id = "sample_toggle",
					title = "Sample toggle",
					description = "A reusable on or off control",
					kind = "toggle",
					default = false,
					run = function() return true, "Preview toggle changed" end,
				},
				{
					id = "sample_action",
					title = "Sample action",
					description = "A reusable one click action button",
					kind = "button",
					buttonText = "Run",
					run = function() return true, "Preview action ran" end,
				},
			},
		},
	},
}

-- Remove an earlier copy when re-running the command-bar script.
local oldGui = playerGui:FindFirstChild("UniversalAdminGui")
if oldGui then
	stopFlight()
	oldGui:Destroy()
end

local theme = {
	background = Color3.fromRGB(17, 19, 25),
	surface = Color3.fromRGB(25, 28, 36),
	card = Color3.fromRGB(32, 36, 46),
	cardHover = Color3.fromRGB(39, 44, 56),
	line = Color3.fromRGB(48, 53, 66),
	text = Color3.fromRGB(240, 242, 248),
	muted = Color3.fromRGB(151, 159, 176),
	accent = Color3.fromRGB(116, 105, 255),
	good = Color3.fromRGB(96, 204, 151),
}

local function round(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 10)
	corner.Parent = instance
end

local function stroke(instance, color, transparency)
	local outline = Instance.new("UIStroke")
	outline.Color = color or theme.line
	outline.Transparency = transparency or 0
	outline.Thickness = 1
	outline.Parent = instance
end

local function label(parent, text, size, color, font)
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Text = text
	item.TextColor3 = color or theme.text
	item.TextSize = size or 14
	item.Font = font or Enum.Font.Gotham
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextYAlignment = Enum.TextYAlignment.Center
	item.Parent = parent
	return item
end

local gui = Instance.new("ScreenGui")
gui.Name = "UniversalAdminGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local window = Instance.new("Frame")
window.Name = "Window"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.new(0.72, 0, 0.70, 0)
window.BackgroundColor3 = theme.background
window.Visible = true
window.Parent = gui
round(window, 14)
stroke(window, theme.line)

local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MinSize = Vector2.new(480, 320)
sizeLimit.MaxSize = Vector2.new(980, 680)
sizeLimit.Parent = window

local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Size = UDim2.new(0, 180, 1, 0)
sidebar.BackgroundColor3 = theme.surface
sidebar.BorderSizePixel = 0
sidebar.Parent = window
round(sidebar, 14)

local sideCover = Instance.new("Frame")
sideCover.Size = UDim2.new(0, 16, 1, 0)
sideCover.Position = UDim2.new(1, -16, 0, 0)
sideCover.BackgroundColor3 = theme.surface
sideCover.BorderSizePixel = 0
sideCover.Parent = sidebar

local brand = label(sidebar, "◈  UNIVERSAL", 16, theme.text, Enum.Font.GothamBold)
brand.Position = UDim2.fromOffset(20, 20)
brand.Size = UDim2.new(1, -36, 0, 28)

local gameName = label(sidebar, feature.Title or "Admin Panel", 12, theme.muted)
gameName.Position = UDim2.fromOffset(20, 49)
gameName.Size = UDim2.new(1, -36, 0, 22)
gameName.TextTruncate = Enum.TextTruncate.AtEnd

local nav = Instance.new("ScrollingFrame")
nav.Name = "Navigation"
nav.Position = UDim2.fromOffset(12, 88)
nav.Size = UDim2.new(1, -24, 1, -104)
nav.BackgroundTransparency = 1
nav.BorderSizePixel = 0
nav.ScrollBarThickness = 3
nav.AutomaticCanvasSize = Enum.AutomaticSize.Y
nav.CanvasSize = UDim2.new()
nav.Parent = sidebar

local navLayout = Instance.new("UIListLayout")
navLayout.Padding = UDim.new(0, 5)
navLayout.Parent = nav

local body = Instance.new("Frame")
body.Name = "Content"
body.Position = UDim2.new(0, 180, 0, 0)
body.Size = UDim2.new(1, -180, 1, 0)
body.BackgroundTransparency = 1
body.Parent = window

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 76)
header.BackgroundTransparency = 1
header.Parent = body

local pageTitle = label(header, "Overview", 22, theme.text, Enum.Font.GothamBold)
pageTitle.Position = UDim2.fromOffset(24, 13)
pageTitle.Size = UDim2.new(1, -190, 0, 30)

local pageSubtitle = label(header, "Choose an action to get started", 12, theme.muted)
pageSubtitle.Position = UDim2.fromOffset(25, 44)
pageSubtitle.Size = UDim2.new(1, -190, 0, 18)

local search = Instance.new("TextBox")
search.Name = "Search"
search.PlaceholderText = "⌕   Search actions"
search.Text = ""
search.ClearTextOnFocus = false
search.TextSize = 13
search.Font = Enum.Font.Gotham
search.TextColor3 = theme.text
search.PlaceholderColor3 = theme.muted
search.BackgroundColor3 = theme.surface
search.Position = UDim2.new(1, -176, 0, 23)
search.Size = UDim2.fromOffset(148, 34)
search.Parent = header
round(search, 8)
stroke(search)

local content = Instance.new("ScrollingFrame")
content.Name = "ActionList"
content.Position = UDim2.fromOffset(24, 82)
content.Size = UDim2.new(1, -48, 1, -112)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 4
content.ScrollBarImageColor3 = theme.line
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.CanvasSize = UDim2.new()
content.Parent = body

local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 10)
contentLayout.Parent = content

local status = label(body, "Click game view for controls  ·  RightShift hides panel", 11, theme.muted)
status.Position = UDim2.new(0, 24, 1, -24)
status.Size = UDim2.new(1, -48, 0, 16)

local selectedPage
local navButtons = {}
local statusToken = 0
local openDropdownMenu

local function setStatus(message, success)
	statusToken += 1
	local thisToken = statusToken
	status.Text = message
	status.TextColor3 = success and theme.good or theme.muted
	task.delay(2.5, function()
		if status.Parent and statusToken == thisToken then
			status.Text = "Click game view for controls  ·  RightShift hides panel"
			status.TextColor3 = theme.muted
		end
	end)
end

local function clearContent()
	for _, child in ipairs(content:GetChildren()) do
		if child ~= contentLayout then child:Destroy() end
	end
end

local function renderPage(page)
	selectedPage = page
	pageTitle.Text = page.title or "Actions"
	pageSubtitle.Text = page.description or "Available actions for this section"
	for navPage, button in pairs(navButtons) do
		button.BackgroundColor3 = navPage == page and (actionColorsByName[page.id] or theme.card) or theme.surface
		button.TextColor3 = navPage == page and theme.text or theme.muted
	end
	clearContent()
	local query = string.lower(search.Text)
	for _, action in ipairs(page.actions or {}) do
		local searchable = string.lower((action.title or "") .. " " .. (action.description or ""))
		if query == "" or string.find(searchable, query, 1, true) then
			local card = Instance.new("Frame")
			card.Name = action.id or "ActionCard"
			card.Size = UDim2.new(1, -5, 0, 78)
			card.BackgroundColor3 = theme.card
			card.Parent = content
			round(card, 10)
			stroke(card, actionColorsByName[action.id], 0.45)

			local titleText = label(card, action.title or "Untitled action", 14, theme.text, Enum.Font.GothamMedium)
			titleText.Position = UDim2.fromOffset(15, 12)
			titleText.Size = UDim2.new(1, -145, 0, 22)
			local description = label(card, action.description or "", 11, theme.muted)
			description.Position = UDim2.fromOffset(15, 38)
			description.Size = UDim2.new(1, -145, 0, 22)
			description.TextTruncate = Enum.TextTruncate.AtEnd

			local isNumber = action.kind == "number"
			local isDropdown = action.kind == "dropdown"
			local control = Instance.new(isNumber and "TextBox" or "TextButton")
			control.Name = action.id or "ActionControl"
			control.AnchorPoint = Vector2.new(1, 0.5)
			control.Position = UDim2.new(1, -14, 0.5, 0)
			control.Size = UDim2.fromOffset(action.kind == "toggle" and 58 or (isNumber and 82 or (isDropdown and 132 or 100)), 32)
			control.Font = Enum.Font.GothamMedium
			control.TextSize = 12
			control.TextColor3 = theme.text
			control.BackgroundColor3 = actionColorsByName[action.id] or theme.accent
			control.Parent = card
			round(control, 8)

			local enabled = action.default == true
			local numberValue = action.value or action.min or 0
			local function updateToggle()
				control.Text = enabled and "ON" or "OFF"
				control.BackgroundColor3 = enabled and theme.good or theme.line
			end
			if action.kind == "toggle" then
				updateToggle()
			elseif isNumber then
				control.Text = tostring(numberValue)
				control.PlaceholderText = "Value"
				control.ClearTextOnFocus = false
				control.BackgroundColor3 = theme.surface
			elseif isDropdown then
				control.Text = tostring(action.value or (action.options and action.options[1]) or "Select") .. "  ▾"
			else
				control.Text = action.buttonText or "Run"
			end

			local function runAction(value)
				local nextValue = value
				local ok, result, message = pcall(action.run or function() return true end, nextValue)
				if not ok or result == false then
					setStatus((not ok and tostring(result)) or message or "Action failed", false)
					return false
				end
				if action.kind == "toggle" then
					enabled = nextValue
					updateToggle()
				end
				setStatus(message or (action.title .. " complete"), true)
				return true
			end

			if isDropdown then
				local options = action.options or {}
				local menu = Instance.new("ScrollingFrame")
				menu.Name = action.id .. "Options"
				menu.Visible = false
				menu.BackgroundColor3 = theme.surface
				menu.BorderSizePixel = 0
				menu.ScrollBarThickness = 4
				menu.ScrollBarImageColor3 = theme.muted
				menu.CanvasSize = UDim2.new(0, 0, 0, #options * 32)
				menu.Size = UDim2.fromOffset(170, math.min(#options * 32, 224))
				menu.ZIndex = 40
				menu.Parent = gui
				round(menu, 8)
				stroke(menu)
				local menuLayout = Instance.new("UIListLayout")
				menuLayout.Padding = UDim.new(0, 2)
				menuLayout.Parent = menu
				control.Destroying:Connect(function()
					if openDropdownMenu == menu then openDropdownMenu = nil end
					menu:Destroy()
				end)
				control.Activated:Connect(function()
					if openDropdownMenu and openDropdownMenu ~= menu then
						openDropdownMenu.Visible = false
					end
					if menu.Visible then
						menu.Visible = false
						openDropdownMenu = nil
						return
					end
					local camera = workspace.CurrentCamera
					local menuHeight = math.min(#options * 32, 224)
					local x = control.AbsolutePosition.X
					local y = control.AbsolutePosition.Y + control.AbsoluteSize.Y + 4
					if camera and y + menuHeight > camera.ViewportSize.Y then
						y = control.AbsolutePosition.Y - menuHeight - 4
					end
					menu.Position = UDim2.fromOffset(x, math.max(0, y))
					menu.Visible = true
					openDropdownMenu = menu
				end)
				for _, option in ipairs(options) do
					local optionButton = Instance.new("TextButton")
					optionButton.Name = tostring(option)
					optionButton.Size = UDim2.new(1, -4, 0, 30)
					optionButton.BackgroundColor3 = zoneColorsByTitle[option] or theme.card
					optionButton.Text = "  " .. tostring(option)
					optionButton.TextColor3 = theme.text
					optionButton.TextXAlignment = Enum.TextXAlignment.Left
					optionButton.TextSize = 12
					optionButton.Font = Enum.Font.GothamMedium
					optionButton.ZIndex = 41
					optionButton.Parent = menu
					round(optionButton, 6)
					optionButton.Activated:Connect(function()
						action.value = option
						control.Text = tostring(option) .. "  ▾"
						menu.Visible = false
						openDropdownMenu = nil
						if action.onSelect then action.onSelect(option) end
					end)
				end
			elseif isNumber then
				control.FocusLost:Connect(function()
					local value = tonumber(control.Text)
					if not value then
						control.Text = tostring(numberValue)
						setStatus("Enter a number", false)
						return
					end
					value = math.clamp(value, action.min or value, action.max or value)
					if runAction(value) then
						numberValue = value
						control.Text = tostring(value)
					else
						control.Text = tostring(numberValue)
					end
				end)
			else
				control.Activated:Connect(function()
					local value
					if action.kind == "toggle" then value = not enabled end
					runAction(value)
				end)
			end
		end
	end
end

for _, page in ipairs(feature.Pages or {}) do
	local button = Instance.new("TextButton")
	button.Name = page.id or "Page"
	button.Size = UDim2.new(1, 0, 0, 38)
	button.BackgroundColor3 = theme.surface
	button.BackgroundTransparency = 0
	button.Text = "   " .. (page.icon or "•") .. "   " .. (page.title or "Page")
	button.TextColor3 = theme.muted
	button.TextSize = 13
	button.TextXAlignment = Enum.TextXAlignment.Left
	button.Font = Enum.Font.GothamMedium
	button.Parent = nav
	round(button, 8)
	navButtons[page] = button
	button.Activated:Connect(function() renderPage(page) end)
end

local searchToken = 0
search:GetPropertyChangedSignal("Text"):Connect(function()
	searchToken += 1
	local thisToken = searchToken
	task.delay(0.12, function()
		if thisToken == searchToken and selectedPage then renderPage(selectedPage) end
	end)
end)

if feature.Pages and feature.Pages[1] then
	renderPage(feature.Pages[1])
else
	pageTitle.Text = "No feature module"
	pageSubtitle.Text = "Add a place ID module to the Features folder"
end

local dragging, dragStart, startPosition
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPosition = window.Position
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		window.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then
		window.Visible = not window.Visible
	end
end)
