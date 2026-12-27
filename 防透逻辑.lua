--!nocheck
-- 防透逻辑.lua (v4)
--
-- 【原逻辑，保留】
--   复制原生 TouchGui 当静态挡板：克隆 -> 删掉克隆里的 JumpButton -> 写标记 anti_re_exe=1 ->
--   销毁真 TouchGui -> 克隆改名回填。老版 PlayerModule 的相机会按 DynamicThumbstickFrame 区域忽略触摸，
--   同时让原生动态摇杆失效不抢触摸。
--
-- 【新版 PlayerModule（Input Action System，例如“和平饭店”）】
--   相机转向 = CameraRotationAction（TouchDelta），缩放 = CameraZoomAction（TouchPinch），
--   不看区域；且 InputContext.Sink 一旦启用是“整屏吞”，没法按手指分离。
--   v4 做法：在摇杆区域盖一个透明 ImageButton（Active=true，放在摇杆 MainGui 里、显示层级在游戏 UI 之下）：
--     · 落在摇杆区域的触摸被 GUI 消费（gameProcessed=true）→ 引擎把它们排除在相机 TouchDelta/TouchPinch 之外
--       → 拖摇杆不转视角
--     · 另一根手指在区域外照样能转视角（按手指分离，可一边走一边转视角）
--     · 按钮 DisplayOrder 跟随 MainGui（默认 10，低于游戏的 UI 层），游戏 UI 仍然点得到
--     · 摇杆脚本需要放行自己的这个按钮：用 PlayerGui:GetGuiObjectsAtPosition 判断触摸列表里有没有
--       "ToryAntiPassSinkButton"（见摇杆脚本 v2 的 inputBeganConn）。
--   · 为了不把旧摇杆脚本弄坏：只有摇杆脚本 v2 在顶部置了 _G.ToryJoystickAllowsSink = true 才装吞噬按钮；
--     没置（旧脚本）时自动退回 v3 行为：拖摇杆期间把相机动作整体关掉（那样就不能同时转视角）。

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer

local playerGui = player:WaitForChild("PlayerGui", 20)
if not playerGui then
	return
end

---------------------------------------------------------------------------
-- 1) 原版 TouchGui 克隆挡板（保持不变）
---------------------------------------------------------------------------
local function applyPermanentTransparentShield()
	local realTouchGui = playerGui:WaitForChild("TouchGui", 20)
	if not realTouchGui then
		return
	end

	local existingAntiVal = realTouchGui:FindFirstChild("anti_re_exe")
	if existingAntiVal and existingAntiVal:IsA("StringValue") and existingAntiVal.Value == "1" then
		return
	end

	local shieldGui = realTouchGui:Clone()

	local controlFrame = shieldGui:FindFirstChild("TouchControlFrame")
	if controlFrame then
		local jumpBtn = controlFrame:FindFirstChild("JumpButton")
		if jumpBtn then
			jumpBtn:Destroy()
		end
	end

	local antiVal = Instance.new("StringValue")
	antiVal.Name = "anti_re_exe"
	antiVal.Value = "1"
	antiVal.Parent = shieldGui

	realTouchGui:Destroy()
	shieldGui.Name = "TouchGui"
	shieldGui.ResetOnSpawn = false
	shieldGui.Parent = playerGui
end

applyPermanentTransparentShield()

---------------------------------------------------------------------------
-- 2) 新版 Input Action System 相机：检测 + 锁工具
---------------------------------------------------------------------------
local CAMERA_TOUCH_KEYCODES = {
	[Enum.KeyCode.TouchDelta] = true,
	[Enum.KeyCode.TouchPinch] = true,
}

local function collectCameraTouchActions()
	local actions = {}
	local roots = {}
	local starterPlayer = game:GetService("StarterPlayer")
	if starterPlayer then
		table.insert(roots, starterPlayer)
	end
	local playerScripts = player:FindFirstChild("PlayerScripts")
	if playerScripts then
		table.insert(roots, playerScripts)
	end

	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("InputBinding") then
				local ok, keyCode = pcall(function()
					return d.KeyCode
				end)
				if ok and CAMERA_TOUCH_KEYCODES[keyCode] then
					local act = d.Parent
					if act and act:IsA("InputAction") then
						table.insert(actions, act)
					end
				end
			end
		end
	end
	return actions
end

local IAS_ACTIONS = collectCameraTouchActions()
local IS_IAS_CAMERA = #IAS_ACTIONS > 0

-- 状态放全局，脚本重跑/重复加载也不会把锁记乱
local state = _G.__ToryAntiPassState
if type(state) ~= "table" then
	state = {
		cachedActions = {},
		lockDepth = 0,
		savedEnabled = {},
		watchers = {},
	}
	_G.__ToryAntiPassState = state
end

local function resolveActions()
	local cached = state.cachedActions
	local alive = #cached > 0
	if alive then
		for _, act in ipairs(cached) do
			if not act or not act.Parent then
				alive = false
				break
			end
		end
	end
	if not alive then
		cached = collectCameraTouchActions()
		state.cachedActions = cached
	end
	return cached
end

local function lockCamera()
	state.lockDepth = state.lockDepth + 1
	if state.lockDepth > 1 then
		return
	end
	for _, act in ipairs(resolveActions()) do
		local ok, cur = pcall(function()
			return act.Enabled
		end)
		if ok then
			state.savedEnabled[act] = cur
			pcall(function()
				act.Enabled = false
			end)
			local conn
			conn = act:GetPropertyChangedSignal("Enabled"):Connect(function()
				if state.lockDepth > 0 and act.Enabled then
					act.Enabled = false
				end
			end)
			state.watchers[act] = conn
		end
	end
end

local function unlockCamera()
	if state.lockDepth <= 0 then
		return
	end
	state.lockDepth = state.lockDepth - 1
	if state.lockDepth > 0 then
		return
	end
	for _, conn in pairs(state.watchers) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	state.watchers = {}
	for act, was in pairs(state.savedEnabled) do
		pcall(function()
			act.Enabled = was
		end)
	end
	state.savedEnabled = {}
end

_G.ToryAntiPass = _G.ToryAntiPass or {}
_G.ToryAntiPass.lock = lockCamera
_G.ToryAntiPass.unlock = unlockCamera

if not IS_IAS_CAMERA then
	return -- 老版相机：克隆挡板就够了
end

---------------------------------------------------------------------------
-- 3) 新版相机：装透明“吞噬按钮”（按手指分离，可一边拖摇杆一边转视角）
---------------------------------------------------------------------------
local sinkButton = nil

local function ensureSinkButton()
	if sinkButton and sinkButton.Parent then
		return sinkButton
	end

	task.spawn(function()
		local mainGui = playerGui:WaitForChild("ToryMobileMoveGui", 30)
		if not mainGui then
			return
		end
		if sinkButton and sinkButton.Parent then
			return
		end

		local area = mainGui:WaitForChild("JoystickArea", 10)
		local ok = pcall(function()
			local btn = Instance.new("ImageButton")
			btn.Name = "ToryAntiPassSinkButton"
			btn.Active = true -- 关键：吞掉这根手指（gameProcessed=true → 相机收不到 TouchDelta/TouchPinch）
			btn.AutoButtonColor = false
			btn.BackgroundTransparency = 1
			btn.ImageTransparency = 1
			btn.ZIndex = 0
			if area then
				btn.Position = area.Position
				btn.Size = area.Size
			else
				btn.Position = UDim2.new(0, 0, 0.4, 0)
				btn.Size = UDim2.new(0.4, 0, 0.6, 0)
			end
			btn.Parent = mainGui -- 跟随 MainGui(DisplayOrder=10) 一起存在/销毁，且在游戏 UI 层之下
			sinkButton = btn
		end)
	end)
	return nil
end

if _G.ToryJoystickAllowsSink == true then
	ensureSinkButton()
else
	-- 旧摇杆脚本不知道要放行吞噬按钮（会因 gameProcessed 直接 return），
	-- 退回 v3 行为：手指按在摇杆区域时临时关掉相机动作（不能同时转视角）
	local lockedInput = nil

	local function findJoystickArea()
		local mainGui = playerGui:FindFirstChild("ToryMobileMoveGui")
		if not mainGui then
			return nil
		end
		return mainGui:FindFirstChild("JoystickArea")
	end

	local function pointInArea(area, pos)
		local absPos = area.AbsolutePosition
		local absSize = area.AbsoluteSize
		return pos.X >= absPos.X and pos.X <= absPos.X + absSize.X
			and pos.Y >= absPos.Y and pos.Y <= absPos.Y + absSize.Y
	end

	local fallbackRect = nil
	local fallbackViewport = nil

	local function computeFallbackRect()
		local ok, rect = pcall(function()
			local gui = Instance.new("ScreenGui")
			gui.Name = "ToryAntiPassMeasure"
			gui.ResetOnSpawn = false
			gui.Parent = playerGui
			local f = Instance.new("Frame")
			f.BackgroundTransparency = 1
			f.Position = UDim2.new(0, 0, 0.4, 0)
			f.Size = UDim2.new(0.4, 0, 0.6, 0)
			f.Parent = gui
			local p, s = f.AbsolutePosition, f.AbsoluteSize
			gui:Destroy()
			return { x = p.X, y = p.Y, w = s.X, h = s.Y }
		end)
		if ok then
			return rect
		end
		return nil
	end

	local function getFallbackRect()
		local camera = workspace.CurrentCamera
		local vp = camera and camera.ViewportSize
		if fallbackRect and fallbackViewport == vp then
			return fallbackRect
		end
		fallbackViewport = vp
		fallbackRect = computeFallbackRect()
		return fallbackRect
	end

	local function pointInRect(rect, pos)
		return pos.X >= rect.x and pos.X <= rect.x + rect.w
			and pos.Y >= rect.y and pos.Y <= rect.y + rect.h
	end

	if _G.__ToryAntiPassAreaHooked then
		return
	end
	_G.__ToryAntiPassAreaHooked = true

	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if lockedInput ~= nil then
			local stillDown = true
			pcall(function()
				stillDown = lockedInput.UserInputState ~= Enum.UserInputState.End
			end)
			if not stillDown then
				lockedInput = nil
				unlockCamera()
			end
		end
		local area = findJoystickArea()
		local inside
		if area then
			inside = pointInArea(area, input.Position)
		else
			local rect = getFallbackRect()
			inside = rect ~= nil and pointInRect(rect, input.Position)
		end
		if not inside then
			return
		end
		if lockedInput == nil then
			lockedInput = input
			lockCamera()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input == lockedInput then
			lockedInput = nil
			unlockCamera()
		end
	end)
end
