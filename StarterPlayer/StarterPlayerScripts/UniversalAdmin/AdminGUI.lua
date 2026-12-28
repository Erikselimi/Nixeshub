-- Universal Admin local UI prototype.
-- Paste/run this in the Roblox Studio CLIENT command context during a test.
-- Everything in this script is local to the client and is only a UI preview.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
assert(player, "Run this from the Roblox Studio Client command context during Play mode.")
local playerGui = player:WaitForChild("PlayerGui")

local fly = {
	enabled = false,
	speed = 60,
	velocity = nil,
	gyro = nil,
	root = nil,
	humanoid = nil,
	oldPlatformStand = false,
	oldAutoRotate = true,
	step = nil,
}

local function stopFlight()
	fly.enabled = false
	if fly.step then fly.step:Disconnect(); fly.step = nil end
	if fly.velocity then fly.velocity:Destroy(); fly.velocity = nil end
	if fly.gyro then fly.gyro:Destroy(); fly.gyro = nil end
	if fly.humanoid and fly.humanoid.Parent then
		fly.humanoid.PlatformStand = fly.oldPlatformStand
		fly.humanoid.AutoRotate = fly.oldAutoRotate
	end
	fly.root = nil
	fly.humanoid = nil
end

local function startFlight()
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart")
	local humanoid = character:WaitForChild("Humanoid")
	if fly.step then fly.step:Disconnect(); fly.step = nil end
	if fly.velocity then fly.velocity:Destroy() end
	if fly.gyro then fly.gyro:Destroy() end

	fly.root = root
	fly.humanoid = humanoid
	fly.oldPlatformStand = humanoid.PlatformStand
	fly.oldAutoRotate = humanoid.AutoRotate
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false

	local velocity = Instance.new("BodyVelocity")
	velocity.Name = "LocalAdminFlyVelocity"
	velocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
	velocity.P = 25000
	velocity.Velocity = Vector3.zero
	velocity.Parent = root
	fly.velocity = velocity

	local gyro = Instance.new("BodyGyro")
	gyro.Name = "LocalAdminFlyGyro"
	gyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
	gyro.P = 18000
	gyro.D = 900
	gyro.CFrame = root.CFrame
	gyro.Parent = root
	fly.gyro = gyro

	fly.enabled = true
	fly.step = RunService.RenderStepped:Connect(function()
		if not fly.enabled or not root.Parent then return end
		local camera = workspace.CurrentCamera
		if not camera then return end
		local direction = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then direction += camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then direction -= camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then direction += camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then direction -= camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then direction += Vector3.yAxis end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then direction -= Vector3.yAxis end
		if direction.Magnitude > 1 then direction = direction.Unit end
		local boost = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and 1.5 or 1
		velocity.Velocity = direction * fly.speed * boost

		local look = camera.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude > 0.001 then
			gyro.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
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

player.CharacterAdded:Connect(function()
	if fly.enabled then
		task.defer(startFlight)
	end
end)

local eggTween
local eggMotionHumanoid
local eggOldPlatformStand
local eggOldAutoRotate

local function restoreEggMotion()
	if eggMotionHumanoid and eggMotionHumanoid.Parent then
		eggMotionHumanoid.PlatformStand = eggOldPlatformStand
		eggMotionHumanoid.AutoRotate = eggOldAutoRotate
	end
	eggMotionHumanoid = nil
end

local function slideToCherryBlossomEgg()
	local activeEggs = workspace:FindFirstChild("ActiveEggs")
	if not activeEggs then return false, "workspace.ActiveEggs was not found" end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return false, "Character is not ready" end

	local targetEgg
	local nearestDistance = math.huge
	for _, candidate in ipairs(activeEggs:GetChildren()) do
		if candidate:IsA("Model")
			and string.match(candidate.Name, "^EGG_%d+$")
			and candidate:GetAttribute("Zone") == "Cherry Blossom" then
			local distance = (candidate:GetPivot().Position - root.Position).Magnitude
			if distance < nearestDistance then
				nearestDistance = distance
				targetEgg = candidate
			end
		end
	end
	if not targetEgg then return false, "No Cherry Blossom egg found in ActiveEggs" end

	if eggTween then
		local previousTween = eggTween
		eggTween = nil
		previousTween:Cancel()
		restoreEggMotion()
	end
	if fly.enabled then stopFlight() end

	eggMotionHumanoid = humanoid
	eggOldPlatformStand = humanoid.PlatformStand
	eggOldAutoRotate = humanoid.AutoRotate
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	local raisedCFrame = root.CFrame + Vector3.new(0, 2, 0)
	root.CFrame = raisedCFrame

	local targetPosition = targetEgg:GetPivot().Position + Vector3.new(0, 2, 0)
	local distance = (targetPosition - raisedCFrame.Position).Magnitude
	local duration = math.clamp(distance / 55, 0.25, 10)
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
	end)
	tween:Play()
	return true, "Sliding to " .. targetEgg.Name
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
				id = "world",
				icon = "◇",
				title = "World",
				description = "Put this game's world controls on a page",
				actions = {},
			},
			{
				id = "eggs",
				icon = "◎",
				title = "Eggs",
				description = "Find and move to a Cherry Blossom egg",
				actions = {
					{
						id = "cherry_blossom_egg",
						title = "Go to Cherry Blossom egg",
						description = "Lifts 2 studs, then slides to the nearest matching egg",
						kind = "button",
						buttonText = "Go",
						run = slideToCherryBlossomEgg,
					},
				},
			},
		},
	},
}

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
window.Size = UDim2.new(0.82, 0, 0.78, 0)
window.BackgroundColor3 = theme.background
window.Visible = true
window.Parent = gui
round(window, 14)
stroke(window, theme.line)

local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MinSize = Vector2.new(680, 440)
sizeLimit.MaxSize = Vector2.new(1120, 760)
sizeLimit.Parent = window

local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Size = UDim2.new(0, 205, 1, 0)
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
body.Position = UDim2.new(0, 205, 0, 0)
body.Size = UDim2.new(1, -205, 1, 0)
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

local status = label(body, "RightShift  ·  Toggle panel", 11, theme.muted)
status.Position = UDim2.new(0, 24, 1, -24)
status.Size = UDim2.new(1, -48, 0, 16)

local selectedPage
local navButtons = {}

local function setStatus(message, success)
	status.Text = message
	status.TextColor3 = success and theme.good or theme.muted
	task.delay(2.5, function()
		if status.Parent then
			status.Text = "RightShift  ·  Toggle panel"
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
		button.BackgroundColor3 = navPage == page and theme.card or theme.surface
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

			local titleText = label(card, action.title or "Untitled action", 14, theme.text, Enum.Font.GothamSemibold)
			titleText.Position = UDim2.fromOffset(15, 12)
			titleText.Size = UDim2.new(1, -145, 0, 22)
			local description = label(card, action.description or "", 11, theme.muted)
			description.Position = UDim2.fromOffset(15, 38)
			description.Size = UDim2.new(1, -145, 0, 22)
			description.TextTruncate = Enum.TextTruncate.AtEnd

			local isNumber = action.kind == "number"
			local control = Instance.new(isNumber and "TextBox" or "TextButton")
			control.Name = "ActionControl"
			control.AnchorPoint = Vector2.new(1, 0.5)
			control.Position = UDim2.new(1, -14, 0.5, 0)
			control.Size = UDim2.fromOffset(action.kind == "toggle" and 58 or (isNumber and 82 or 100), 32)
			control.Font = Enum.Font.GothamSemibold
			control.TextSize = 12
			control.TextColor3 = theme.text
			control.BackgroundColor3 = theme.accent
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
			else
				control.Text = action.buttonText or "Run"
			end

			local function runAction(value)
				local nextValue
				if action.kind == "toggle" then nextValue = value end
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

			if isNumber then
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
					local value = action.kind == "toggle" and not enabled or nil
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

search:GetPropertyChangedSignal("Text"):Connect(function()
	if selectedPage then renderPage(selectedPage) end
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
