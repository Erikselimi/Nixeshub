-- Universal Admin local UI prototype.
-- Paste/run this in the Roblox Studio CLIENT command context during a test.
-- Everything in this script is local to the client and is only a UI preview.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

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

local function setFlySpeed(speed)
	fly.speed = math.clamp(speed, 1, 5000)
	return true, "Fly speed set to " .. tostring(fly.speed)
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
local eggFlightConnection
local eggFlightAttachment
local eggFlightVelocity
local eggFlightOrientation
local pendingPickupEggId
local pendingPickupOperationId
local pickupAttemptToken = 0
local eggAttemptSequence = 0
local activeEggOperationId
-- Explicitly widen this variable: Luau otherwise narrows it to the initial literal
-- and reports later state comparisons inside callbacks as incompatible types.
local activeEggOperationState: string = "Idle"
local activeEggModelId
local eggLogEntries = {}
local refreshEggLogView
local pickupCollision = {}
local noclipActive = false
local noclipConnection
local selectedEggZone
local eggTravelSpeed = 100
local returnTravelSpeed = 360
local fixedReturnCFrame = CFrame.new(-8, -18, -1506)
local autoFarmEnabled = false
local autoFarmToken = 0
local savedReturnCFrame
local runAutofarmCycle
local slideToEggInZone

local function logEggAttempt(kind, operationId, state, eggId, details)
	local entry = {
		time = string.format("%.1fs", os.clock()),
		kind = tostring(kind or "EVENT"),
		operationId = operationId or activeEggOperationId or 0,
		state = tostring(state or "Unknown"),
		eggId = tostring(eggId or "none"),
		details = tostring(details or ""),
	}
	entry.text = string.format("%s  #%03d  %-12s  state=%s  egg=%s%s", entry.time, entry.operationId, entry.kind, entry.state, entry.eggId, entry.details ~= "" and ("  " .. entry.details) or "")
	if entry.operationId == activeEggOperationId then
		local stateRank = { Moving = 1, AwaitingServerConfirmation = 2, Returning = 3 }
		local terminal = { Idle = true, Failed = true, TimedOut = true, Cancelled = true }
		if terminal[activeEggOperationState] then
			if entry.state == activeEggOperationState then activeEggOperationState = entry.state end
		elseif terminal[entry.state] or (stateRank[entry.state] or 0) >= (stateRank[activeEggOperationState] or 0) then
			activeEggOperationState = entry.state
		end
	end
	table.insert(eggLogEntries, entry)
	if #eggLogEntries > 120 then table.remove(eggLogEntries, 1) end
	print("[AdminGUI EggLog] " .. entry.text)
	if refreshEggLogView then refreshEggLogView() end
end

local restoreEggMotion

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
		logEggAttempt("NOCLIP_ON", activeEggOperationId, activeEggOperationState, pendingPickupEggId, "parts=" .. tostring(#character:GetDescendants()))
		return
	end
	if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
	for instance, oldValue in pairs(pickupCollision) do
		if instance.Parent then instance.CanCollide = oldValue end
	end
	table.clear(pickupCollision)
	noclipActive = false
	logEggAttempt("AVATAR_RESTORED", activeEggOperationId, activeEggOperationState, activeEggModelId or pendingPickupEggId,
		"collision=restored character=" .. tostring(character and character.Name or "missing"))
end

player.CharacterRemoving:Connect(function(character)
	if activeEggOperationState == "Moving" or activeEggOperationState == "AwaitingServerConfirmation" or activeEggOperationState == "Returning" then
		logEggAttempt("CANCEL", activeEggOperationId, "Cancelled", pendingPickupEggId, "reason=character_removing")
		pendingPickupEggId = nil
		pendingPickupOperationId = nil
		pickupAttemptToken += 1
		if eggTween then
			local flight = eggTween
			eggTween = nil
			flight:Cancel()
		else
			restoreEggMotion()
		end
		setPickupNoclip(character, false)
	end
end)

restoreEggMotion = function()
	local hadRoot = eggMotionRoot ~= nil and eggMotionRoot.Parent ~= nil
	if eggFlightConnection then eggFlightConnection:Disconnect(); eggFlightConnection = nil end
	if eggFlightVelocity then eggFlightVelocity:Destroy(); eggFlightVelocity = nil end
	if eggFlightOrientation then eggFlightOrientation:Destroy(); eggFlightOrientation = nil end
	if eggFlightAttachment then eggFlightAttachment:Destroy(); eggFlightAttachment = nil end
	if eggMotionRoot and eggMotionRoot.Parent then
		eggMotionRoot.Anchored = eggOldRootAnchored
		eggMotionRoot.AssemblyLinearVelocity = Vector3.zero
		eggMotionRoot.AssemblyAngularVelocity = Vector3.zero
	end
	if eggMotionHumanoid and eggMotionHumanoid.Parent then
		eggMotionHumanoid.PlatformStand = eggOldPlatformStand
		eggMotionHumanoid.AutoRotate = eggOldAutoRotate
	end
	eggMotionRoot = nil
	eggMotionHumanoid = nil
	logEggAttempt("MOTION_CLEANUP", activeEggOperationId, activeEggOperationState, activeEggModelId or pendingPickupEggId,
		"rootRestored=" .. tostring(hadRoot))
end

local function startEggAutopilot(destination, speed, onReached)
	local arrivalDistance = 3
	if eggTween then
		local previousFlight = eggTween
		eggTween = nil
		previousFlight:Cancel()
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return false, "Character is not ready" end

	eggMotionRoot = root
	eggMotionHumanoid = humanoid
	eggOldPlatformStand = humanoid.PlatformStand
	eggOldAutoRotate = humanoid.AutoRotate
	eggOldRootAnchored = root.Anchored
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	root.Anchored = false

	local attachment = Instance.new("Attachment")
	attachment.Name = "UniversalAdminEggFlightAttachment"
	attachment.Parent = root
	eggFlightAttachment = attachment

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "UniversalAdminEggFlightVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.ForceLimitsEnabled = false
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = root
	eggFlightVelocity = velocity

	local orientation = Instance.new("AlignOrientation")
	orientation.Name = "UniversalAdminEggFlightOrientation"
	orientation.Attachment0 = attachment
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.RigidityEnabled = false
	orientation.Responsiveness = 25
	orientation.MaxTorque = math.huge
	orientation.CFrame = root.CFrame
	orientation.Parent = root
	eggFlightOrientation = orientation

	local finished = false
	local handle = {}
	function handle:Cancel()
		if finished then return end
		finished = true
		if eggTween == self then eggTween = nil end
		restoreEggMotion()
	end
	eggTween = handle

	eggFlightConnection = RunService.Heartbeat:Connect(function(deltaTime)
		if finished or not root.Parent then
			handle:Cancel()
			return
		end
		local offset = destination - root.Position
		local distance = offset.Magnitude
		if distance <= arrivalDistance then
			finished = true
			if eggTween == handle then eggTween = nil end
			root.CFrame = root.CFrame + offset
			restoreEggMotion()
			if onReached then onReached() end
			return
		end
		local direction = offset.Unit
		local currentSpeed = type(speed) == "function" and speed() or speed
		-- Bound this frame's travel to the remaining distance. At high speeds the
		-- old constant velocity could cross the destination between Heartbeats,
		-- reverse direction on the next frame, and oscillate without arriving.
		local remainingDistance = math.max(distance - arrivalDistance, 0)
		local frameDuration = math.max(deltaTime, 1 / 240)
		local frameSpeedLimit = remainingDistance / frameDuration
		velocity.VectorVelocity = direction * math.min(math.max(currentSpeed, 0), frameSpeedLimit)
		orientation.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
	end)
	return true
end

local function activateEggStealPrompt(targetEgg, operationId)
	if operationId ~= activeEggOperationId or activeEggOperationState ~= "Moving" then
		logEggAttempt("STALE_CALLBACK", operationId, "Cancelled", targetEgg:GetAttribute("EggId") or targetEgg.Name, "prompt_send_ignored")
		return
	end
	local egg = targetEgg:FindFirstChild("Egg")
	-- Egg visuals vary by zone (for example, SakuraHareEgg in CherryBlossom).
	-- Search within Egg instead of assuming every variant is named "default".
	local prompt = egg and egg:FindFirstChild("StealPrompt", true)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		logEggAttempt("PROMPT_MISSING", operationId, "Failed", targetEgg:GetAttribute("EggId") or targetEgg.Name, "StealPrompt not found")
		warn("UniversalAdmin: StealPrompt was not found under", targetEgg:GetFullName())
		setPickupNoclip(player.Character, false)
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local promptPart = prompt.Parent
	while promptPart and promptPart ~= targetEgg and not promptPart:IsA("BasePart") do
		promptPart = promptPart.Parent
	end
	if promptPart and not promptPart:IsA("BasePart") then promptPart = nil end
	local promptDistance = root and promptPart and (root.Position - promptPart.Position).Magnitude or nil
	print("[EggDebug] before prompt", targetEgg.Name, prompt:GetFullName(), "Enabled", prompt.Enabled, "HoldDuration", prompt.HoldDuration, "MaxActivationDistance", prompt.MaxActivationDistance, "Distance", promptDistance)

	local modelEggId = targetEgg:GetAttribute("EggId")
	activeEggModelId = modelEggId or targetEgg.Name
	pendingPickupEggId = targetEgg.Name
	pendingPickupOperationId = operationId
	logEggAttempt("PROMPT_SEND", operationId, "AwaitingServerConfirmation", modelEggId or targetEgg.Name,
		"model=" .. targetEgg.Name .. " eventExpected=" .. targetEgg.Name .. " prompt=" .. prompt:GetFullName()
			.. " enabled=" .. tostring(prompt.Enabled) .. " maxDistance=" .. tostring(prompt.MaxActivationDistance)
			.. " distance=" .. tostring(promptDistance) .. " hold=" .. tostring(prompt.HoldDuration))
	pickupAttemptToken += 1
	local attemptToken = pickupAttemptToken
	task.delay(8, function()
		if pendingPickupEggId == targetEgg.Name and pendingPickupOperationId == operationId and pickupAttemptToken == attemptToken then
			logEggAttempt("CONFIRM_TIMEOUT", operationId, "TimedOut", modelEggId or targetEgg.Name, "waited=8s")
			pendingPickupEggId = nil
			pendingPickupOperationId = nil
			setPickupNoclip(player.Character, false)
			local token = autoFarmToken
			if autoFarmEnabled then
				task.delay(1, function()
					if autoFarmEnabled and token == autoFarmToken and activeEggOperationId == operationId and activeEggOperationState == "TimedOut" and runAutofarmCycle then
						logEggAttempt("AUTOFARM_RETRY", operationId, "TimedOut", modelEggId or targetEgg.Name, "reason=confirmation_timeout")
						runAutofarmCycle(token)
					end
				end)
			end
		end
	end)
	local function sendPromptInput(attempt)
		local ok, message = pcall(function()
			prompt.HoldDuration = 0.01
			prompt:InputHoldBegin()
			task.wait(0.03)
			prompt:InputHoldEnd()
		end)
		logEggAttempt(ok and "PROMPT_INPUT_SENT" or "PROMPT_INPUT_ERROR", operationId,
			ok and "AwaitingServerConfirmation" or "Failed", modelEggId or targetEgg.Name,
			"attempt=" .. tostring(attempt) .. " pcall=" .. tostring(ok) .. " result=" .. tostring(message) .. " HoldDuration=" .. tostring(prompt.HoldDuration))
		if not ok then
			pendingPickupEggId = nil
			pendingPickupOperationId = nil
			pickupAttemptToken += 1
			setPickupNoclip(player.Character, false)
			warn("UniversalAdmin: couldn't activate StealPrompt:", message)
		end
	end
	sendPromptInput(1)
	task.delay(0.6, function()
		if pendingPickupEggId == targetEgg.Name and pendingPickupOperationId == operationId
			and pickupAttemptToken == attemptToken and activeEggOperationId == operationId
			and activeEggOperationState == "AwaitingServerConfirmation" then
			logEggAttempt("PROMPT_RETRY", operationId, "AwaitingServerConfirmation", modelEggId or targetEgg.Name, "reason=no_confirmation_after_0.6s")
			sendPromptInput(2)
		end
	end)
end


local function slideBackToStartPosition(operationId)
	if operationId ~= activeEggOperationId or activeEggOperationState == "Cancelled" then
		logEggAttempt("STALE_CALLBACK", operationId, "Cancelled", pendingPickupEggId, "return_start_ignored")
		return
	end
	if not savedReturnCFrame then
		logEggAttempt("RETURN_ABORT", operationId, "Failed", activeEggModelId, "saved return position missing")
		warn("UniversalAdmin: saved return position is missing")
		setPickupNoclip(player.Character, false)
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		logEggAttempt("RETURN_ABORT", operationId, "Failed", activeEggModelId, "character/root/humanoid missing")
		setPickupNoclip(player.Character, false)
		return
	end

	local targetCFrame = savedReturnCFrame
	logEggAttempt("RETURN_START", operationId, "Returning", activeEggModelId,
		"speed=" .. tostring(returnTravelSpeed) .. " target=(-8,-18,-1506)")
	local ok, message = startEggAutopilot(targetCFrame.Position, function() return returnTravelSpeed end, function()
		setPickupNoclip(player.Character, false)
		logEggAttempt("RETURN_COMPLETE", operationId, "Idle", activeEggModelId, "avatar collision restoration completed")
		if autoFarmEnabled then
			local token = autoFarmToken
			task.delay(0.6, function()
				if autoFarmEnabled and token == autoFarmToken and activeEggOperationId == operationId and activeEggOperationState == "Idle" and runAutofarmCycle then
					runAutofarmCycle(token)
				end
			end)
		elseif not autoFarmEnabled then
			savedReturnCFrame = nil
		end
	end)
	if not ok then
		logEggAttempt("RETURN_START_ERROR", operationId, "Failed", activeEggModelId, tostring(message))
		warn("UniversalAdmin: return flight failed:", message)
		setPickupNoclip(player.Character, false)
	end
end

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
local eggRemotes = remotes and remotes:FindFirstChild("Eggs")
local eggPickedUpEvent = eggRemotes and eggRemotes:FindFirstChild("EggPickedUp")
if eggPickedUpEvent and eggPickedUpEvent:IsA("RemoteEvent") then
	eggPickedUpEvent.OnClientEvent:Connect(function(eggId, pickerUserId)
		local operationId = pendingPickupOperationId or activeEggOperationId
		logEggAttempt("CONFIRM_RECEIVED", operationId, activeEggOperationState, eggId,
			"picker=" .. tostring(pickerUserId) .. " expected=" .. tostring(pendingPickupEggId) .. " localUser=" .. tostring(player.UserId))
		if not pendingPickupOperationId or operationId ~= activeEggOperationId or activeEggOperationState ~= "AwaitingServerConfirmation" then
			logEggAttempt("CONFIRM_IGNORED", operationId, activeEggOperationState, eggId, "reason=no_current_matching_operation")
			return
		end
		if not pendingPickupEggId or tostring(eggId) ~= pendingPickupEggId then
			logEggAttempt("CONFIRM_IGNORED", operationId, "AwaitingServerConfirmation", eggId, "reason=egg_identifier_mismatch")
			return
		end
		if pickerUserId ~= nil and tostring(pickerUserId) ~= tostring(player.UserId) then
			logEggAttempt("CONFIRM_IGNORED", operationId, "AwaitingServerConfirmation", eggId, "reason=picker_user_mismatch")
			return
		end
		logEggAttempt("CONFIRM_MATCHED", operationId, "Returning", eggId, "server confirmation accepted")
		pendingPickupEggId = nil
		pendingPickupOperationId = nil
		pickupAttemptToken += 1
		task.spawn(slideBackToStartPosition, operationId)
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

slideToEggInZone = function(zoneName, source)
	if activeEggOperationId and activeEggOperationState ~= "Idle" and activeEggOperationState ~= "Failed" and activeEggOperationState ~= "TimedOut" and activeEggOperationState ~= "Cancelled" then
		logEggAttempt("CANCEL", activeEggOperationId, "Cancelled", pendingPickupEggId, "reason=superseded_by_new_attempt")
	end
	pendingPickupEggId = nil
	pendingPickupOperationId = nil
	pickupAttemptToken += 1
	if eggTween then
		local previousFlight = eggTween
		eggTween = nil
		previousFlight:Cancel()
	end
	setPickupNoclip(player.Character, false)
	eggAttemptSequence += 1
	local operationId = eggAttemptSequence
	activeEggOperationId = operationId
	activeEggOperationState = "Moving"
	logEggAttempt("FARM_TRY", operationId, "Moving", "unknown", "source=" .. tostring(source or "Go") .. " zone=" .. tostring(zoneName))
	local activeEggs = workspace:FindFirstChild("ActiveEggs")
	if not activeEggs then
		logEggAttempt("FARM_FAIL", operationId, "Failed", "unknown", "workspace.ActiveEggs_missing")
		return false, "workspace.ActiveEggs was not found"
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		logEggAttempt("FARM_FAIL", operationId, "Failed", "unknown", "character_not_ready")
		return false, "Character is not ready"
	end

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
		logEggAttempt("FARM_FAIL", operationId, "Failed", "unknown", "zone_not_found=" .. tostring(zoneName) .. detail)
		return false, "No " .. zoneName .. " egg found in ActiveEggs." .. detail
	end
	local modelEggId = targetEgg:GetAttribute("EggId")
	activeEggModelId = modelEggId or targetEgg.Name
	logEggAttempt("EGG_SELECTED", operationId, "Moving", modelEggId or targetEgg.Name,
		"model=" .. targetEgg.Name .. " zone=" .. tostring(targetEgg:GetAttribute("Zone")) .. " distance=" .. tostring(math.floor(nearestDistance)))
	savedReturnCFrame = fixedReturnCFrame
	if fly.enabled then stopFlight() end
	setPickupNoclip(character, true)

	local targetPosition
	local prompt = targetEgg:FindFirstChild("StealPrompt", true)
	local promptPart = prompt and prompt.Parent
	while promptPart and promptPart ~= targetEgg and not promptPart:IsA("BasePart") do
		promptPart = promptPart.Parent
	end
	if promptPart and promptPart:IsA("BasePart") then
		targetPosition = promptPart.Position + Vector3.new(0, 2, 0)
	else
		targetPosition = targetEgg:GetPivot().Position + Vector3.new(0, 2, 0)
	end
	local ok, message = startEggAutopilot(targetPosition, eggTravelSpeed, function()
		if activeEggOperationId ~= operationId or activeEggOperationState == "Cancelled" then
			logEggAttempt("STALE_CALLBACK", operationId, "Cancelled", modelEggId or targetEgg.Name, "outbound_completion_ignored")
			return
		end
		logEggAttempt("ARRIVED_AT_EGG", operationId, "Moving", modelEggId or targetEgg.Name, "prompt_phase_starting")
		task.spawn(activateEggStealPrompt, targetEgg, operationId)
	end)
	if not ok then
		logEggAttempt("FARM_FAIL", operationId, "Failed", modelEggId or targetEgg.Name, "autopilot_start=" .. tostring(message))
		setPickupNoclip(character, false)
		return false, message
	end
	logEggAttempt("OUTBOUND_START", operationId, "Moving", modelEggId or targetEgg.Name, "speed=" .. tostring(eggTravelSpeed))
	return true, "Flying to " .. targetEgg.Name
end

runAutofarmCycle = function(token)
	if not autoFarmEnabled or token ~= autoFarmToken then return end
	local ok, message = slideToEggInZone(selectedEggZone, "Autofarm")
	if not ok then
		logEggAttempt("AUTOFARM_RETRY_SCHEDULED", activeEggOperationId, "Failed", "unknown", tostring(message))
		warn("UniversalAdmin autofarm:", message)
		local failedOperationId = activeEggOperationId
		task.delay(2, function()
			if autoFarmEnabled and token == autoFarmToken and activeEggOperationId == failedOperationId and activeEggOperationState == "Failed" then
				logEggAttempt("AUTOFARM_RETRY", failedOperationId, "Failed", "unknown", tostring(message))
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
		savedReturnCFrame = fixedReturnCFrame
	end
	autoFarmEnabled = enabled == true
	autoFarmToken += 1
	if not autoFarmEnabled then
		logEggAttempt("CANCEL", activeEggOperationId, "Cancelled", pendingPickupEggId, "reason=autofarm_disabled")
		pendingPickupEggId = nil
		pendingPickupOperationId = nil
		pickupAttemptToken += 1
		if eggTween then
			local previousTween = eggTween
			eggTween = nil
			previousTween:Cancel()
		end
		setPickupNoclip(player.Character, false)
		if not eggTween then savedReturnCFrame = nil end
		return true, "Autofarm stopped"
	end
	local token = autoFarmToken
	task.defer(runAutofarmCycle, token)
	return true, "Autofarm started: " .. selectedEggZone
end

-- Legacy feature data stays here while new places live in Features/<PlaceId>.lua.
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
			{
				id = "egg_logs",
				icon = "LOG",
				title = "Egg Logs",
				description = "Pickup sends, farm attempts, confirmations, and failures",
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
actionColorsByName.egg_logs = Color3.fromRGB(83, 159, 214)
actionColorsByName.egg_area = Color3.fromRGB(63, 73, 94)
actionColorsByName.egg_go = Color3.fromRGB(222, 117, 166)
actionColorsByName.egg_speed = Color3.fromRGB(72, 82, 105)
actionColorsByName.egg_return_speed = Color3.fromRGB(83, 159, 214)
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
	description = "Pickup, then return to fixed point -8, -18, -1506",
	kind = "button",
	buttonText = "Go",
	run = function() return slideToEggInZone(selectedEggZone, "Go") end,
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
	id = "egg_return_speed",
	title = "Return speed",
	description = "Return speed from 1 to 5000 studs per second",
	kind = "number",
	value = returnTravelSpeed,
	min = 1,
	max = 5000,
	run = function(value)
		returnTravelSpeed = value
		return true, "Return speed set to " .. tostring(value)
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
	description = "Repeat pickup and return to fixed point -8, -18, -1506",
	kind = "toggle",
	default = false,
	run = setAutofarmEnabled,
})

local feature
local featureFolder = script.Parent:FindFirstChild("Features")
local featureModule = featureFolder and featureFolder:FindFirstChild(tostring(game.PlaceId))
if featureModule and featureModule:IsA("ModuleScript") then
	local loaded, featureBuilder = pcall(require, featureModule)
	if loaded and type(featureBuilder) == "function" then
		local built, result = pcall(featureBuilder, {
			setFlightEnabled = setFlightEnabled,
			setFlySpeed = setFlySpeed,
		})
		if built and type(result) == "table" then
			feature = result
		else
			warn("UniversalAdmin: place feature builder failed:", result)
		end
	elseif loaded and type(featureBuilder) == "table" then
		feature = featureBuilder
	else
		warn("UniversalAdmin: couldn't load place feature:", featureBuilder)
	end
end

feature = feature or featuresByPlaceId[tostring(game.PlaceId)] or {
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
	background = Color3.fromRGB(14, 17, 23),
	surface = Color3.fromRGB(20, 24, 32),
	card = Color3.fromRGB(27, 32, 42),
	cardHover = Color3.fromRGB(34, 40, 52),
	line = Color3.fromRGB(43, 51, 65),
	text = Color3.fromRGB(241, 244, 250),
	muted = Color3.fromRGB(145, 155, 174),
	accent = Color3.fromRGB(93, 142, 255),
	good = Color3.fromRGB(77, 190, 139),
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
window.Size = UDim2.new(0.64, 0, 0.66, 0)
window.BackgroundColor3 = theme.background
window.Visible = true
window.Parent = gui
round(window, 14)
stroke(window, theme.line)

local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MinSize = Vector2.new(500, 350)
sizeLimit.MaxSize = Vector2.new(860, 600)
sizeLimit.Parent = window

local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Size = UDim2.new(0, 154, 1, 0)
sidebar.BackgroundColor3 = theme.surface
sidebar.BorderSizePixel = 0
sidebar.Parent = window
round(sidebar, 14)

local sideCover = Instance.new("Frame")
sideCover.Size = UDim2.new(0, 14, 1, 0)
sideCover.Position = UDim2.new(1, -14, 0, 0)
sideCover.BackgroundColor3 = theme.surface
sideCover.BorderSizePixel = 0
sideCover.Parent = sidebar

local brand = label(sidebar, "◈  UNIVERSAL", 16, theme.text, Enum.Font.GothamBold)
brand.Position = UDim2.fromOffset(16, 18)
brand.Size = UDim2.new(1, -28, 0, 25)
brand.TextSize = 14

local gameName = label(sidebar, feature.Title or "Admin Panel", 12, theme.muted)
gameName.Position = UDim2.fromOffset(16, 44)
gameName.Size = UDim2.new(1, -28, 0, 20)
gameName.TextTruncate = Enum.TextTruncate.AtEnd

local nav = Instance.new("ScrollingFrame")
nav.Name = "Navigation"
nav.Position = UDim2.fromOffset(9, 78)
nav.Size = UDim2.new(1, -18, 1, -92)
nav.BackgroundTransparency = 1
nav.BorderSizePixel = 0
nav.ScrollBarThickness = 3
nav.AutomaticCanvasSize = Enum.AutomaticSize.Y
nav.CanvasSize = UDim2.new()
nav.Parent = sidebar

local navLayout = Instance.new("UIListLayout")
navLayout.Padding = UDim.new(0, 5)
navLayout.Parent = nav

local navDivider = Instance.new("Frame")
navDivider.Name = "NavDivider"
navDivider.Position = UDim2.fromOffset(15, 70)
navDivider.Size = UDim2.new(1, -30, 0, 1)
navDivider.BackgroundColor3 = theme.line
navDivider.BorderSizePixel = 0
navDivider.Parent = sidebar

local body = Instance.new("Frame")
body.Name = "Content"
body.Position = UDim2.new(0, 154, 0, 0)
body.Size = UDim2.new(1, -154, 1, 0)
body.BackgroundTransparency = 1
body.Parent = window

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 72)
header.BackgroundTransparency = 1
header.Parent = body

local pageTitle = label(header, "Overview", 22, theme.text, Enum.Font.GothamBold)
pageTitle.Position = UDim2.fromOffset(20, 10)
pageTitle.Size = UDim2.new(1, -190, 0, 28)
pageTitle.TextSize = 20

local pageSubtitle = label(header, "Choose an action to get started", 12, theme.muted)
pageSubtitle.Position = UDim2.fromOffset(21, 39)
pageSubtitle.Size = UDim2.new(1, -190, 0, 17)

local search = Instance.new("TextBox")
search.Name = "Search"
search.PlaceholderText = "⌕  Filter actions"
search.Text = ""
search.ClearTextOnFocus = false
search.TextSize = 13
search.Font = Enum.Font.Gotham
search.TextColor3 = theme.text
search.PlaceholderColor3 = theme.muted
search.BackgroundColor3 = theme.surface
search.Position = UDim2.new(1, -165, 0, 19)
search.Size = UDim2.fromOffset(142, 32)
search.Parent = header
round(search, 8)
stroke(search)

local content = Instance.new("ScrollingFrame")
content.Name = "ActionList"
content.Position = UDim2.fromOffset(20, 78)
content.Size = UDim2.new(1, -40, 1, -108)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 4
content.ScrollBarImageColor3 = theme.line
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.CanvasSize = UDim2.new()
content.Parent = body

local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 8)
contentLayout.Parent = content

local status = label(body, "RightShift hides panel  ·  Drag header to move", 10, theme.muted)
status.Position = UDim2.new(0, 20, 1, -23)
status.Size = UDim2.new(1, -40, 0, 15)

local selectedPage
local navButtons = {}
local statusToken = 0
local openDropdownMenu
local activeSliderDrag

local function setStatus(message, success)
	statusToken += 1
	local thisToken = statusToken
	status.Text = message
	status.TextColor3 = success and theme.good or theme.muted
	task.delay(2.5, function()
		if status.Parent and statusToken == thisToken then
			status.Text = "RightShift hides panel  ·  Drag header to move"
			status.TextColor3 = theme.muted
		end
	end)
end

UserInputService.InputChanged:Connect(function(input)
	if activeSliderDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		activeSliderDrag.update(input.Position.X)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if activeSliderDrag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		local finishedSlider = activeSliderDrag
		activeSliderDrag = nil
		setStatus(finishedSlider.title .. " set to " .. tostring(finishedSlider.value()), true)
	end
end)

local function clearContent()
	for _, child in ipairs(content:GetChildren()) do
		if child ~= contentLayout then child:Destroy() end
	end
end

refreshEggLogView = function()
	if not selectedPage or selectedPage.id ~= "egg_logs" then return end
	clearContent()
	local toolbar = Instance.new("Frame")
	toolbar.Name = "EggLogToolbar"
	toolbar.Size = UDim2.new(1, -4, 0, 38)
	toolbar.BackgroundTransparency = 1
	toolbar.Parent = content
	local countLabel = label(toolbar, "Recent farm and pickup events  ·  " .. tostring(#eggLogEntries) .. "/120", 11, theme.muted)
	countLabel.Size = UDim2.new(1, -92, 1, 0)
	local clearButton = Instance.new("TextButton")
	clearButton.Name = "ClearEggLog"
	clearButton.AnchorPoint = Vector2.new(1, 0.5)
	clearButton.Position = UDim2.new(1, 0, 0.5, 0)
	clearButton.Size = UDim2.fromOffset(78, 28)
	clearButton.BackgroundColor3 = theme.surface
	clearButton.Text = "Clear log"
	clearButton.TextColor3 = theme.text
	clearButton.TextSize = 10
	clearButton.Font = Enum.Font.GothamMedium
	clearButton.Parent = toolbar
	round(clearButton, 7)
	stroke(clearButton, theme.line, 0.1)
	clearButton.Activated:Connect(function()
		table.clear(eggLogEntries)
		refreshEggLogView()
	end)
	for index = #eggLogEntries, math.max(1, #eggLogEntries - 79), -1 do
		local entry = eggLogEntries[index]
		local row = Instance.new("Frame")
		row.Name = "EggLogEntry_" .. tostring(entry.operationId) .. "_" .. tostring(index)
		row.Size = UDim2.new(1, -4, 0, 58)
		row.BackgroundColor3 = theme.card
		row.Parent = content
		round(row, 8)
		stroke(row, theme.line, 0.25)
		local rowText = label(row, entry.text, 10, theme.text, Enum.Font.Code)
		rowText.Position = UDim2.fromOffset(10, 5)
		rowText.Size = UDim2.new(1, -20, 1, -10)
		rowText.TextWrapped = true
		rowText.TextYAlignment = Enum.TextYAlignment.Top
		rowText.TextTruncate = Enum.TextTruncate.AtEnd
		rowText.TextSelectable = true
	end
	content.CanvasPosition = Vector2.zero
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
	if page.id == "egg_logs" then
		refreshEggLogView()
		return
	end
	local query = string.lower(search.Text)
	for _, action in ipairs(page.actions or {}) do
		local searchable = string.lower((action.title or "") .. " " .. (action.description or ""))
		if query == "" or string.find(searchable, query, 1, true) then
			local card = Instance.new("Frame")
			card.Name = action.id or "ActionCard"
			card.Size = UDim2.new(1, -4, 0, 70)
			card.BackgroundColor3 = theme.card
			card.Parent = content
			round(card, 9)
			stroke(card, theme.line, 0.15)

			local accentBar = Instance.new("Frame")
			accentBar.Name = "Accent"
			accentBar.Position = UDim2.fromOffset(0, 10)
			accentBar.Size = UDim2.new(0, 3, 1, -20)
			accentBar.BackgroundColor3 = actionColorsByName[action.id] or theme.accent
			accentBar.BorderSizePixel = 0
			accentBar.Parent = card
			round(accentBar, 3)

			local titleText = label(card, action.title or "Untitled action", 14, theme.text, Enum.Font.GothamMedium)
			titleText.Position = UDim2.fromOffset(14, 9)
			titleText.Size = UDim2.new(1, -150, 0, 22)
			local description = label(card, action.description or "", 11, theme.muted)
			description.Position = UDim2.fromOffset(14, 34)
			description.Size = UDim2.new(1, -150, 0, 20)
			description.TextTruncate = Enum.TextTruncate.AtEnd

			local isNumber = action.kind == "number"
			local isDropdown = action.kind == "dropdown"
			local isSlider = action.kind == "slider"
			local control = Instance.new(isNumber and "TextBox" or "TextButton")
			control.Name = action.id or "ActionControl"
			control.AnchorPoint = Vector2.new(1, 0.5)
			control.Position = UDim2.new(1, -11, 0.5, 0)
			control.Size = UDim2.fromOffset(action.kind == "toggle" and 56 or (isNumber and 76 or (isDropdown and 118 or (isSlider and 130 or 88))), isSlider and 36 or 30)
			control.Font = Enum.Font.GothamMedium
			control.TextSize = 11
			control.TextColor3 = theme.text
			control.BackgroundColor3 = actionColorsByName[action.id] or theme.accent
			control.Parent = card
			round(control, 7)

			local enabled = action.default == true
			local numberValue = action.value or action.min or 0
			local function updateToggle()
				control.Text = enabled and "ON  ●" or "○  OFF"
				control.BackgroundColor3 = enabled and theme.good or theme.line
			end
			if action.kind == "toggle" then
				updateToggle()
			elseif isNumber then
				control.Text = tostring(numberValue)
				control.PlaceholderText = "Value"
				control.ClearTextOnFocus = false
				control.BackgroundColor3 = theme.surface
				stroke(control, theme.line, 0.1)
			elseif isSlider then
				control.Text = ""
				control.AutoButtonColor = false
				control.BackgroundColor3 = theme.surface
				stroke(control, theme.line, 0.1)
				local sliderValue = math.clamp(action.value or action.min or 0, action.min or 0, action.max or 100)
				local valueLabel = label(control, tostring(sliderValue), 10, theme.text, Enum.Font.GothamMedium)
				valueLabel.Position = UDim2.fromOffset(8, 1)
				valueLabel.Size = UDim2.new(1, -16, 0, 14)
				valueLabel.TextXAlignment = Enum.TextXAlignment.Center
				local track = Instance.new("Frame")
				track.Name = "Track"
				track.Position = UDim2.new(0, 10, 1, -10)
				track.Size = UDim2.new(1, -20, 0, 4)
				track.BackgroundColor3 = theme.line
				track.BorderSizePixel = 0
				track.Parent = control
				round(track, 3)
				local fill = Instance.new("Frame")
				fill.Name = "Fill"
				fill.Size = UDim2.new(0, 0, 1, 0)
				fill.BackgroundColor3 = actionColorsByName[action.id] or theme.accent
				fill.BorderSizePixel = 0
				fill.Parent = track
				round(fill, 3)
				local knob = Instance.new("Frame")
				knob.Name = "Knob"
				knob.AnchorPoint = Vector2.new(0.5, 0.5)
				knob.Position = UDim2.fromScale(0, 0.5)
				knob.Size = UDim2.fromOffset(10, 10)
				knob.BackgroundColor3 = theme.text
				knob.BorderSizePixel = 0
				knob.Parent = track
				round(knob, 5)
				local initialFraction = (sliderValue - (action.min or 0)) / math.max((action.max or 100) - (action.min or 0), 1)
				fill.Size = UDim2.fromScale(initialFraction, 1)
				knob.Position = UDim2.fromScale(initialFraction, 0.5)
				local function setSliderValueFromX(x)
					local range = math.max(track.AbsoluteSize.X, 1)
					local fraction = math.clamp((x - track.AbsolutePosition.X) / range, 0, 1)
					local minimum = action.min or 0
					local maximum = action.max or 100
					sliderValue = math.floor(minimum + (maximum - minimum) * fraction + 0.5)
					action.value = sliderValue
					local normalized = (sliderValue - minimum) / math.max(maximum - minimum, 1)
					fill.Size = UDim2.fromScale(normalized, 1)
					knob.Position = UDim2.fromScale(normalized, 0.5)
					valueLabel.Text = tostring(sliderValue)
					local ok, result, message = pcall(action.run or function() return true end, sliderValue)
					if not ok or result == false then
						setStatus((not ok and tostring(result)) or message or "Slider update failed", false)
					end
				end
				control.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						activeSliderDrag = {
							title = action.title or "Speed",
							update = setSliderValueFromX,
							value = function() return sliderValue end,
						}
						setSliderValueFromX(input.Position.X)
					end
				end)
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
	button.Size = UDim2.new(1, 0, 0, 35)
	button.BackgroundColor3 = theme.surface
	button.BackgroundTransparency = 0
	button.Text = "   " .. (page.icon or "•") .. "   " .. (page.title or "Page")
	button.TextColor3 = theme.muted
	button.TextSize = 12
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

return true
