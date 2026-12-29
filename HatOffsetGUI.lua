local CoreGui = game:GetService("CoreGui")
local UIS = game:GetService("UserInputService")

do
    local old = CoreGui:FindFirstChild("HatOffsetGUI")
    if old then old:Destroy() end
end

local G = (getgenv and getgenv()) or _G

local POS_STEPS = {0.05, 0.1, 0.25, 0.5, 1}
local ROT_STEPS = {1, 5, 15, 45}
local posStepIdx = 2
local rotStepIdx = 2

local KEYS = {"px","py","pz","rx","ry","rz"}
local LABELS = {"P.X","P.Y","P.Z","R.X","R.Y","R.Z"}

local W = 232
local H = 284
local HEAD_H = 24
local TAB_Y = 27
local TAB_H = 22
local ROW_Y = 100
local ROW_H = 20
local ROW_GAP = 2

local state = {}
for i = 1, 9 do
    state[i] = {}
end

local function getHandle(i)
    local cfgs = G.ServerAdminScreenConfigs
    local sync = G.ServerAdminScreenSync
    if not cfgs or not sync or not cfgs[i] then return nil end
    for _, d in ipairs(sync) do
        if d.Config == cfgs[i] then return d.HatHandle end
    end
    return nil
end

local function applyOffset(i)
    local cfgs = G.ServerAdminScreenConfigs
    local st = state[i]
    if not cfgs or not cfgs[i] or not st then return end
    local px, py, pz = st.px or 0, st.py or 0, st.pz or 0
    local rx, ry, rz = st.rx or 0, st.ry or 0, st.rz or 0
    cfgs[i].Offset = CFrame.new(px, py, pz) * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

local gui = Instance.new("ScreenGui")
gui.Name = "HatOffsetGUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 9999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = CoreGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, W, 0, H)
panel.Position = UDim2.new(0.5, -W / 2, 0, 2)
panel.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(70, 110, 190)
stroke.Thickness = 1.2
stroke.Parent = panel

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, HEAD_H)
header.BackgroundColor3 = Color3.fromRGB(38, 45, 60)
header.BorderSizePixel = 0
header.Active = true
header.Parent = panel

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 8)
headerCorner.Parent = header

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.new(0, 8, 0, 0)
title.Size = UDim2.new(1, -40, 1, 0)
title.Font = Enum.Font.GothamBold
title.TextSize = 11
title.TextColor3 = Color3.fromRGB(230, 235, 245)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Hat Offset"
title.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Name = "Minimize"
minBtn.Size = UDim2.new(0, 26, 0, 18)
minBtn.Position = UDim2.new(1, -29, 0, 3)
minBtn.BackgroundColor3 = Color3.fromRGB(60, 70, 90)
minBtn.AutoButtonColor = true
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 13
minBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
minBtn.Text = "-"
minBtn.Parent = header

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 5)
minCorner.Parent = minBtn

local tabs = {}
for i = 1, 9 do
    local b = Instance.new("TextButton")
    b.Name = "Tab" .. i
    local col = (i - 1) % 4
    local row = math.floor((i - 1) / 4)
    b.Size = UDim2.new(0.25, -5, 0, TAB_H)
    b.Position = UDim2.new(col * 0.25, 3, 0, TAB_Y + row * (TAB_H + 2))
    b.BackgroundColor3 = Color3.fromRGB(48, 55, 70)
    b.AutoButtonColor = true
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.TextColor3 = Color3.fromRGB(220, 228, 240)
    b.Text = (i == 9) and "Panel" or ("Hat " .. i)
    b.Parent = panel
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = b
    tabs[i] = b
end

local curHat = 1
local valueLabels = {}

local function fmt(key, v)
    if v == nil then return "-" end
    if key == "rx" or key == "ry" or key == "rz" then
        return string.format("%.1f", v)
    end
    return string.format("%.2f", v)
end

local function refresh()
    for i = 1, 9 do
        tabs[i].BackgroundColor3 = (i == curHat) and Color3.fromRGB(70, 120, 200) or Color3.fromRGB(48, 55, 70)
    end
    local st = state[curHat] or {}
    for _, key in ipairs(KEYS) do
        local lbl = valueLabels[key]
        if lbl then lbl.Text = fmt(key, st[key]) end
    end
end

local function stepFor(key)
    if key == "rx" or key == "ry" or key == "rz" then
        return ROT_STEPS[rotStepIdx]
    end
    return POS_STEPS[posStepIdx]
end

for idx, key in ipairs(KEYS) do
    local y = ROW_Y + (idx - 1) * (ROW_H + ROW_GAP)
    local row = Instance.new("Frame")
    row.Name = "Row_" .. key
    row.Size = UDim2.new(1, -8, 0, ROW_H)
    row.Position = UDim2.new(0, 4, 0, y)
    row.BackgroundColor3 = Color3.fromRGB(32, 36, 45)
    row.BorderSizePixel = 0
    row.Parent = panel
    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(0, 4)
    rc.Parent = row

    local name = Instance.new("TextLabel")
    name.BackgroundTransparency = 1
    name.Size = UDim2.new(0, 32, 1, 0)
    name.Position = UDim2.new(0, 4, 0, 0)
    name.Font = Enum.Font.GothamBold
    name.TextSize = 10
    name.TextColor3 = Color3.fromRGB(170, 185, 210)
    name.Text = LABELS[idx]
    name.Parent = row

    local minus = Instance.new("TextButton")
    minus.Size = UDim2.new(0, 34, 1, -4)
    minus.Position = UDim2.new(0, 38, 0, 2)
    minus.BackgroundColor3 = Color3.fromRGB(58, 66, 84)
    minus.Font = Enum.Font.GothamBold
    minus.TextSize = 13
    minus.TextColor3 = Color3.fromRGB(235, 240, 250)
    minus.Text = "-"
    minus.Parent = row
    local mc = Instance.new("UICorner")
    mc.CornerRadius = UDim.new(0, 4)
    mc.Parent = minus

    local val = Instance.new("TextLabel")
    val.BackgroundTransparency = 1
    val.Size = UDim2.new(1, -120, 1, 0)
    val.Position = UDim2.new(0, 74, 0, 0)
    val.Font = Enum.Font.Code
    val.TextSize = 11
    val.TextColor3 = Color3.fromRGB(240, 245, 255)
    val.Text = "0.00"
    val.Parent = row

    local plus = Instance.new("TextButton")
    plus.Size = UDim2.new(0, 34, 1, -4)
    plus.Position = UDim2.new(1, -38, 0, 2)
    plus.BackgroundColor3 = Color3.fromRGB(58, 66, 84)
    plus.Font = Enum.Font.GothamBold
    plus.TextSize = 13
    plus.TextColor3 = Color3.fromRGB(235, 240, 250)
    plus.Text = "+"
    plus.Parent = row
    local pc = Instance.new("UICorner")
    pc.CornerRadius = UDim.new(0, 4)
    pc.Parent = plus

    valueLabels[key] = val

    minus.MouseButton1Click:Connect(function()
        local st = state[curHat]
        if not st then return end
        st[key] = (st[key] or 0) - stepFor(key)
        applyOffset(curHat)
        refresh()
    end)

    plus.MouseButton1Click:Connect(function()
        local st = state[curHat]
        if not st then return end
        st[key] = (st[key] or 0) + stepFor(key)
        applyOffset(curHat)
        refresh()
    end)
end

local BOT1_Y = ROW_Y + 6 * (ROW_H + ROW_GAP) + 2
local BOT2_Y = BOT1_Y + 22

local posStepBtn = Instance.new("TextButton")
posStepBtn.Size = UDim2.new(0.5, -6, 0, 20)
posStepBtn.Position = UDim2.new(0, 4, 0, BOT1_Y)
posStepBtn.BackgroundColor3 = Color3.fromRGB(48, 55, 70)
posStepBtn.Font = Enum.Font.GothamBold
posStepBtn.TextSize = 10
posStepBtn.TextColor3 = Color3.fromRGB(220, 228, 240)
posStepBtn.Text = "Step " .. tostring(POS_STEPS[posStepIdx])
posStepBtn.Parent = panel
local psc = Instance.new("UICorner")
psc.CornerRadius = UDim.new(0, 5)
psc.Parent = posStepBtn

local rotStepBtn = Instance.new("TextButton")
rotStepBtn.Size = UDim2.new(0.5, -6, 0, 20)
rotStepBtn.Position = UDim2.new(0.5, 2, 0, BOT1_Y)
rotStepBtn.BackgroundColor3 = Color3.fromRGB(48, 55, 70)
rotStepBtn.Font = Enum.Font.GothamBold
rotStepBtn.TextSize = 10
rotStepBtn.TextColor3 = Color3.fromRGB(220, 228, 240)
rotStepBtn.Text = "Rot " .. tostring(ROT_STEPS[rotStepIdx])
rotStepBtn.Parent = panel
local rsc = Instance.new("UICorner")
rsc.CornerRadius = UDim.new(0, 5)
rsc.Parent = rotStepBtn

local copyBtn = Instance.new("TextButton")
copyBtn.Size = UDim2.new(0.5, -6, 0, 22)
copyBtn.Position = UDim2.new(0, 4, 0, BOT2_Y)
copyBtn.BackgroundColor3 = Color3.fromRGB(60, 110, 90)
copyBtn.Font = Enum.Font.GothamBold
copyBtn.TextSize = 10
copyBtn.TextColor3 = Color3.fromRGB(235, 250, 240)
copyBtn.Text = "Copy"
copyBtn.Parent = panel
local cbc = Instance.new("UICorner")
cbc.CornerRadius = UDim.new(0, 5)
cbc.Parent = copyBtn

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(0.5, -6, 0, 22)
resetBtn.Position = UDim2.new(0.5, 2, 0, BOT2_Y)
resetBtn.BackgroundColor3 = Color3.fromRGB(95, 60, 60)
resetBtn.Font = Enum.Font.GothamBold
resetBtn.TextSize = 10
resetBtn.TextColor3 = Color3.fromRGB(250, 235, 235)
resetBtn.Text = "Reset"
resetBtn.Parent = panel
local rbc = Instance.new("UICorner")
rbc.CornerRadius = UDim.new(0, 5)
rbc.Parent = resetBtn

posStepBtn.MouseButton1Click:Connect(function()
    posStepIdx = posStepIdx % #POS_STEPS + 1
    posStepBtn.Text = "Step " .. tostring(POS_STEPS[posStepIdx])
end)

rotStepBtn.MouseButton1Click:Connect(function()
    rotStepIdx = rotStepIdx % #ROT_STEPS + 1
    rotStepBtn.Text = "Rot " .. tostring(ROT_STEPS[rotStepIdx])
end)

resetBtn.MouseButton1Click:Connect(function()
    local st = state[curHat]
    if not st then return end
    st.px, st.py, st.pz = 0, 0, 0
    st.rx, st.ry, st.rz = 0, 0, 0
    applyOffset(curHat)
    refresh()
end)

copyBtn.MouseButton1Click:Connect(function()
    local lines = {}
    for i = 1, 9 do
        local st = state[i]
        if st then
            table.insert(lines, string.format(
                "hat%d  CFrame.new(%.3f, %.3f, %.3f) * CFrame.Angles(math.rad(%.2f), math.rad(%.2f), math.rad(%.2f))",
                i,
                st.px or 0, st.py or 0, st.pz or 0,
                st.rx or 0, st.ry or 0, st.rz or 0
            ))
        end
    end
    local txt = table.concat(lines, "\n")
    if setclipboard then
        pcall(setclipboard, txt)
    end
    G.HatOffsetLast = txt
end)

local mini = Instance.new("TextButton")
mini.Name = "Mini"
mini.Size = UDim2.new(0, 56, 0, 26)
mini.Position = UDim2.new(0.5, -28, 0, 2)
mini.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
mini.Font = Enum.Font.GothamBold
mini.TextSize = 10
mini.TextColor3 = Color3.fromRGB(150, 190, 255)
mini.Text = "HAT"
mini.Visible = false
mini.Parent = gui
local mic = Instance.new("UICorner")
mic.CornerRadius = UDim.new(0, 7)
mic.Parent = mini
local mis = Instance.new("UIStroke")
mis.Color = Color3.fromRGB(70, 110, 190)
mis.Thickness = 1.2
mis.Parent = mini

minBtn.MouseButton1Click:Connect(function()
    panel.Visible = false
    mini.Visible = true
    mini.Position = panel.Position
end)

mini.MouseButton1Click:Connect(function()
    panel.Visible = true
    mini.Visible = false
end)

do
    local dragging, dragStart, startPos = false, nil, nil
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = panel.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

for i = 1, 9 do
    tabs[i].MouseButton1Click:Connect(function()
        curHat = i
        refresh()
    end)
end

for i = 1, 9 do
    local st = state[i]
    st.px, st.py, st.pz = 0, 0, 0
    st.rx, st.ry, st.rz = 0, 0, 0
end

task.spawn(function()
    local lastCfg = nil
    local seeded = false
    while gui.Parent do
        local cfgs = G.ServerAdminScreenConfigs
        if cfgs then
            if not seeded then
                seeded = true
                for i = 1, 9 do
                    local cfg = cfgs[i]
                    local st = state[i]
                    if cfg and cfg.Offset then
                        local p = cfg.Offset.Position
                        local rx, ry, rz = cfg.Offset:ToEulerAnglesXYZ()
                        st.px, st.py, st.pz = p.X, p.Y, p.Z
                        st.rx, st.ry, st.rz = math.deg(rx), math.deg(ry), math.deg(rz)
                    end
                end
                refresh()
            end
            if cfgs ~= lastCfg then
                lastCfg = cfgs
                for i = 1, 9 do applyOffset(i) end
            end
        end
        task.wait(0.35)
    end
end)

refresh()

G.HatOffsetGUI = gui
