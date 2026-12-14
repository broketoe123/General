-- ARENA 1v1 : first-person melee sandbox, client-side, mobile + PC
-- LocalScript in StarterPlayer > StarterPlayerScripts. All 3D parts, no ScreenGui.
--
-- PC    : WASD | hold LMB + move mouse = slice that way | click = stab / shoot | RMB or F parry
--         E grab | 1-4 slots | Shift dash | C slide | Ctrl crouch | V x-ray | Z time stop
--         G god menu | T lock-on | R respawn enemies | X quit
-- Mobile: thumbstick | SLICE pad: drag = cut that way, tap = stab / shoot | drag elsewhere = look

local G = {}
G.Players = game:GetService("Players")
G.RunService = game:GetService("RunService")
G.UIS = game:GetService("UserInputService")
G.StarterGui = game:GetService("StarterGui")
G.Lighting = game:GetService("Lighting")
G.GuiService = game:GetService("GuiService")
G.Debris = game:GetService("Debris")
G.GeometryService = game:GetService("GeometryService")

G.lp = G.Players.LocalPlayer

G.CFG = {
    origin = Vector3.new(0, 2000, 0),
    half = 45,
    hp = 100,
    stamina = 100,
    speed = 20,
    eye = 5,
    slideEye = 2.4,
    fov = 75,
    mouseSens = 0.0026,
    touchSens = 0.0065,
    npcDamage = 12,
    respawn = 10,
    clock = 14,
}
G.ORIGIN = G.CFG.origin

G.old = workspace:FindFirstChild("SamuraiDojo_Client")
if G.old then
    local q = G.old:FindFirstChild("Quit")
    if q then q:Fire() end
    task.wait(0.1)
    if G.old.Parent then G.old:Destroy() end
end

G.root = Instance.new("Folder")
G.root.Name = "SamuraiDojo_Client"
G.root.Parent = workspace
G.quitSignal = Instance.new("BindableEvent")
G.quitSignal.Name = "Quit"
G.quitSignal.Parent = G.root

local function folder(name)
    local f = Instance.new("Folder")
    f.Name = name
    f.Parent = G.root
    return f
end
G.worldF, G.enemyF, G.goreF, G.viewF, G.hudF = folder("World"), folder("Enemies"), folder("Gore"), folder("View"), folder("Hud")

G.running = true
G.connections = {}
function G.connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(G.connections, c)
    return c
end

G.rng = Random.new()
function G.rand(a, b) return G.rng:NextNumber(a, b) end

function G.part(parent, size, cf, color, material, shape)
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false
    p.CastShadow = false
    if shape then p.Shape = shape end
    p.Size = size
    p.CFrame = cf
    p.Color = color
    p.Material = material or Enum.Material.SmoothPlastic
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end

G.C = {
    armor = Color3.fromRGB(120, 24, 28),
    armorDark = Color3.fromRGB(34, 30, 36),
    cloth = Color3.fromRGB(46, 46, 62),
    skin = Color3.fromRGB(214, 170, 135),
    gold = Color3.fromRGB(230, 180, 60),
    steel = Color3.fromRGB(215, 222, 232),
    wrap = Color3.fromRGB(24, 24, 28),
    eye = Color3.fromRGB(255, 50, 40),
    blood = Color3.fromRGB(150, 0, 8),
    white = Color3.fromRGB(240, 240, 245),
    black = Color3.fromRGB(12, 12, 16),
    hp = Color3.fromRGB(215, 35, 50),
    st = Color3.fromRGB(90, 210, 130),
}
G.METAL, G.FABRIC, G.NEON, G.WOOD = Enum.Material.Metal, Enum.Material.Fabric, Enum.Material.Neon, Enum.Material.Wood

G.EXTRA = { map = "flat" }
G.EXTRA.floorY = function(x, y, z)
    if G.EXTRA.map ~= "real" then return G.ORIGIN.Y end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { G.root, G.lp.Character }
    local hit = workspace:Raycast(Vector3.new(x, y + 5, z), Vector3.new(0, -60, 0), params)
    return hit and hit.Position.Y or y
end

G.SOUNDS = {
    swing = { "rbxasset://sounds/swordslash.wav", 1.25, 0.7 },
    heavy = { "rbxasset://sounds/swordlunge.wav", 1.0, 0.7 },
    kill  = { "rbxasset://sounds/splat.wav", 0.9, 1 },
    clang = { "rbxasset://sounds/electronicpingshort.wav", 0.75, 0.8 },
    parry = { "rbxasset://sounds/electronicpingshort.wav", 1.7, 1 },
    hurt  = { "rbxasset://sounds/uuhhh.mp3", 1.1, 0.8 },
    dash  = { "rbxasset://sounds/swordslash.wav", 2.1, 0.4 },
    slide = { "rbxasset://sounds/swordlunge.wav", 0.6, 0.4 },
    shot  = { "rbxasset://sounds/Rocket shot.wav", 0.8, 1 },
    thud  = { "rbxasset://sounds/splat.wav", 0.55, 1 },
    beat  = { "rbxasset://sounds/bass.mp3", 2, 0.5 },
    warn  = { "rbxasset://sounds/unsheath.wav", 1.3, 0.6 },
    laser = { "rbxasset://sounds/electronicpingshort.wav", 0.45, 0.7 },
    crack = { "rbxasset://sounds/electronicpingshort.wav", 2.6, 0.9 },
    breath = { "rbxasset://sounds/uuhhh.mp3", 0.7, 0.3 },
    impact = { "rbxasset://sounds/bass.mp3", 0.6, 0.9 },
}
function G.sfx(name)
    local d = G.SOUNDS[name]
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = d[1]
        s.PlaybackSpeed = d[2] * G.rand(0.93, 1.07)
        s.Volume = d[3]
        s.Parent = G.root
        s:Play()
        G.Debris:AddItem(s, 3)
    end)
end

function G.at(x, y, z) return CFrame.new(G.ORIGIN + Vector3.new(x, y, z)) end

function G.buildArena()
    local H = G.CFG.half
    local floor = G.part(G.worldF, Vector3.new(H * 2 + 8, 4, H * 2 + 8), G.at(0, -2, 0), Color3.fromRGB(62, 58, 62), Enum.Material.Slate)
    floor.CanCollide = true
    local mat = G.part(G.worldF, Vector3.new(56, 0.1, 56), G.at(0, 0.02, 0), Color3.fromRGB(104, 70, 46), Enum.Material.WoodPlanks)
    mat.CanCollide = false
    for _, side in ipairs({ 0, 90, 180, 270 }) do
        local base = G.at(0, 0, 0) * CFrame.Angles(0, math.rad(side), 0)
        local wall = G.part(G.worldF, Vector3.new(H * 2 + 8, 14, 2), base * CFrame.new(0, 7, -H - 3), Color3.fromRGB(48, 30, 30), G.WOOD)
        wall.CanCollide = true
        G.part(G.worldF, Vector3.new(H * 2 + 10, 1.2, 4), base * CFrame.new(0, 14.6, -H - 3), G.C.black, Enum.Material.Slate)

        for _, x in ipairs({ -9, 9 }) do
            G.part(G.worldF, Vector3.new(2, 20, 2), base * CFrame.new(x, 10, -H - 0.5), Color3.fromRGB(170, 34, 30), G.WOOD)
        end
        G.part(G.worldF, Vector3.new(27, 2, 2.4), base * CFrame.new(0, 20.6, -H - 0.5), Color3.fromRGB(170, 34, 30), G.WOOD)
        G.part(G.worldF, Vector3.new(22, 1.2, 2), base * CFrame.new(0, 17, -H - 0.5), Color3.fromRGB(170, 34, 30), G.WOOD)

        for _, x in ipairs({ -36, 36 }) do
            G.part(G.worldF, Vector3.new(1, 6, 1), base * CFrame.new(x, 3, -H + 2), G.C.black, G.WOOD)
            local lamp = G.part(G.worldF, Vector3.new(2.4, 3, 2.4), base * CFrame.new(x, 7.4, -H + 2), Color3.fromRGB(255, 150, 70), G.NEON)
            local l = Instance.new("PointLight")
            l.Color = Color3.fromRGB(255, 160, 90)
            l.Range = 48
            l.Brightness = 2
            l.Parent = lamp
            G.part(G.worldF, Vector3.new(3.4, 0.6, 3.4), base * CFrame.new(x, 9.2, -H + 2), G.C.black, G.WOOD)
        end
    end
    G.part(G.worldF, Vector3.new(60, 60, 60), G.at(-240, 190, -420), Color3.fromRGB(235, 225, 205), G.NEON, Enum.PartType.Ball)
end
G.buildArena()

G.drops, G.splats = {}, {}
G.dropIndex, G.splatIndex = 0, 0
G.MAX_DROPS, G.MAX_SPLATS = 160, 200
G.HIDDEN = G.at(0, -200, 0)

function G.makeTrail(p, width, color, life)
    local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
    a0.Position = Vector3.new(0, width / 2, 0)
    a1.Position = Vector3.new(0, -width / 2, 0)
    a0.Parent, a1.Parent = p, p
    local t = Instance.new("Trail")
    t.Attachment0, t.Attachment1 = a0, a1
    t.Color = ColorSequence.new(color)
    t.Transparency = NumberSequence.new(0.15, 1)
    t.WidthScale = NumberSequence.new(1, 0)
    t.Lifetime = life
    t.FaceCamera = true
    t.LightInfluence = 1
    t.Parent = p
    return t
end

G.EXTRA.resetGore = function()
    G.goreF:ClearAllChildren()
    table.clear(G.drops)
    table.clear(G.splats)
    for i = 1, G.MAX_DROPS do
        local p = G.part(G.goreF, Vector3.new(0.25, 0.25, 0.6), G.HIDDEN, G.C.blood)
        p.Transparency = 1
        local t = G.makeTrail(p, 0.22, G.C.blood, 0.14)
        t.Enabled = false
        G.drops[i] = { p = p, trail = t, live = false }
    end
    for i = 1, G.MAX_SPLATS do
        local p = G.part(G.goreF, Vector3.new(0.06, 1, 1), G.HIDDEN, G.C.blood, nil, Enum.PartType.Cylinder)
        p.Transparency = 1
        G.splats[i] = { p = p, t = 0 }
    end
end
G.EXTRA.resetGore()

function G.addDrop(pos, vel, color, spark)
    G.dropIndex = G.dropIndex % G.MAX_DROPS + 1
    local d = G.drops[G.dropIndex]
    d.trail.Enabled = false
    d.trail:Clear()
    d.pos, d.vel, d.live, d.spark, d.age = pos, vel, true, spark, 0
    d.floor = G.EXTRA.floorY(pos.X, pos.Y, pos.Z)
    d.p.Color = color
    d.p.Material = spark and G.NEON or Enum.Material.SmoothPlastic
    d.p.Size = spark and Vector3.new(0.08, 0.08, 0.7) or Vector3.new(0.22, 0.22, G.rand(0.4, 0.9))
    d.p.Transparency = 0
    d.p.CFrame = CFrame.lookAt(pos, pos + vel)
    d.trail.Color = ColorSequence.new(color)
    d.trail.Enabled = true
end

function G.bloodBurst(pos, dir, n, power)
    for _ = 1, n do
        local v = dir * G.rand(2, power) + Vector3.new(G.rand(-9, 9), G.rand(2, 20), G.rand(-9, 9))
        G.addDrop(pos, v, G.C.blood:Lerp(Color3.fromRGB(95, 0, 0), G.rand(0, 1)), false)
    end
end

function G.sparks(pos, color, n)
    for _ = 1, n do
        G.addDrop(pos, Vector3.new(G.rand(-22, 22), G.rand(-8, 22), G.rand(-22, 22)), color, true)
    end
end

function G.addSplat(pos)
    G.splatIndex = G.splatIndex % G.MAX_SPLATS + 1
    local s = G.splats[G.splatIndex]
    local d = G.rand(0.7, 2.2)
    s.t = 0
    s.p.Size = Vector3.new(0.05, d, d * G.rand(0.6, 1))
    s.p.CFrame = CFrame.new(pos.X, pos.Y + 0.08 + G.rand(0, 0.03), pos.Z) * CFrame.Angles(0, G.rand(0, 6.28), math.pi / 2)
    s.p.Transparency = 0.05
end

function G.updateGore(dt)
    for _, d in ipairs(G.drops) do
        if d.live then
            d.age += dt
            d.vel += Vector3.new(0, -60 * dt, 0)
            d.pos += d.vel * dt
            local landed = d.pos.Y <= d.floor + 0.15
            if landed or d.age > (d.spark and 0.3 or 2.5) then
                if landed and not d.spark then G.addSplat(Vector3.new(d.pos.X, d.floor, d.pos.Z)) end
                d.live = false
                d.trail.Enabled = false
                d.p.Transparency = 1
            else
                d.p.CFrame = CFrame.lookAt(d.pos, d.pos + d.vel)
            end
        end
    end
    for _, s in ipairs(G.splats) do
        if s.p.Transparency < 1 then
            s.t += dt
            if s.t > 60 then s.p.Transparency = math.min(1, s.p.Transparency + dt * 0.4) end
        end
    end
end

G.V, G.O = Vector3.new, CFrame.new

G.bulkParts, G.bulkCFs = {}, {}
function G.queueMove(p, cf)
    table.insert(G.bulkParts, p)
    table.insert(G.bulkCFs, cf)
end

G.camera = workspace.CurrentCamera
G.hud = {}
G.HUD_DEPTH = 0.6

local oldShapes = G.lp:WaitForChild("PlayerGui"):FindFirstChild("ArenaHudShapes")
if oldShapes then oldShapes:Destroy() end
G.hudGui = Instance.new("ScreenGui")
G.hudGui.Name = "ArenaHudShapes"
G.hudGui.ResetOnSpawn = false
G.hudGui.IgnoreGuiInset = true
G.hudGui.DisplayOrder = 49
G.hudGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
G.hudGui.Parent = G.lp:WaitForChild("PlayerGui")

-- 2D element: a Frame. x/y/w/h are in "screen heights", ax/ay are screen fractions (same units as before).
function G.element(ax, ay, x, y, w, h, color, alpha, layer, shape, rot)
    local f = Instance.new("Frame")
    f.AnchorPoint = Vector2.new(0.5, 0.5)
    f.BackgroundColor3 = color
    f.BackgroundTransparency = alpha or 0
    f.BorderSizePixel = 0
    f.Active = false
    f.ZIndex = (layer or 0) + 5
    if shape == Enum.PartType.Cylinder then
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0.5, 0)
        c.Parent = f
    end
    f.Parent = G.hudGui
    local e = { p = f, ax = ax, ay = ay, x = x, y = y, w = w, h = h, layer = layer or 0, rot = rot or 0 }
    table.insert(G.hud, e)
    return e
end

G.FONT = {
    A = "010101111101101", B = "110101110101110", C = "011100100100011", D = "110101101101110",
    E = "111100110100111", F = "111100110100100", G = "011100101101011", H = "101101111101101",
    I = "111010010010111", K = "101101110101101", L = "100100100100111", O = "010101101101010",
    P = "110101110100100", R = "110101110101101", S = "011100010001110", T = "111010010010010",
    U = "101101101101111", V = "101101101101010", W = "101101111111101", X = "101101010101101",
    Y = "101101010010010",
    ["0"] = "111101101101111", ["1"] = "010110010010111", ["2"] = "110001010100111",
    ["3"] = "110001010001110", ["4"] = "101101111001001", ["5"] = "111100110001110",
    ["6"] = "011100111101111", ["7"] = "111001010010010", ["8"] = "111101111101111",
    ["9"] = "111101111001110", ["!"] = "010010010000010",
}

G.textGui = Instance.new("ScreenGui")
G.textGui.Name = "ArenaHudText"
G.textGui.ResetOnSpawn = false
G.textGui.IgnoreGuiInset = true
G.textGui.DisplayOrder = 50
G.textGui.Parent = G.lp:WaitForChild("PlayerGui")
G.guiTexts = {}

function G.text(str, ax, ay, x, y, px, color, layer)
    local made = {}
    if str == "" then return made end
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.AnchorPoint = Vector2.new(0.5, 0.5)
    l.Font = Enum.Font.Arcade
    l.Text = str
    l.TextColor3 = color
    l.TextStrokeColor3 = Color3.new(0, 0, 0)
    l.TextStrokeTransparency = 0.45
    l.TextWrapped = false
    l.TextXAlignment = Enum.TextXAlignment.Center
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.Active = false
    l.Parent = G.textGui
    local e = { p = l, ax = ax, ay = ay, x = x, y = y, px = px, gui = true, chars = #str }
    table.insert(G.guiTexts, e)
    table.insert(made, e)
    return made
end

function G.destroyElements(list)
    for _, e in ipairs(list) do
        if e.gui then
            local i = table.find(G.guiTexts, e)
            if i then table.remove(G.guiTexts, i) end
        else
            local i = table.find(G.hud, e)
            if i then table.remove(G.hud, i) end
        end
        e.p:Destroy()
    end
    table.clear(list)
end

function G.layoutTexts()
    local view = G.camera.ViewportSize
    for _, e in ipairs(G.guiTexts) do
        local h = e.px * view.Y * 5
        local size = math.max(8, math.floor(h / 0.72))
        e.p.TextSize = size
        e.p.Size = UDim2.fromOffset(math.max(40, e.chars * size * 1.1), size * 1.4)
        e.p.Position = UDim2.fromOffset(e.ax * view.X + e.x * view.Y, (e.ay + e.y) * view.Y)
    end
end

G.FONT.M = "101111111101101"
G.FONT.N = "110101101101101"

G.element(0, 0, 0.29, 0.15, 0.44, 0.036, G.C.black, 0.25, 0)
G.element(0, 0, 0.29, 0.198, 0.44, 0.022, G.C.black, 0.25, 0)
G.hpFill = G.element(0, 0, 0.29, 0.15, 0.43, 0.026, G.C.hp, 0, 1)
G.stFill = G.element(0, 0, 0.29, 0.198, 0.43, 0.014, G.C.st, 0, 1)
G.text("HP", 0, 0, 0.04, 0.15, 0.007, G.C.white)

G.element(0.5, 0, 0, 0.07, 0.5, 0.03, G.C.black, 1, 0)
G.bloodFill = G.element(0.5, 0, 0, 0.07, 0.49, 0.02, G.C.hp, 0, 1)

G.heartIcon = G.element(0.5, 0, -0.1, 0.19, 0.04, 0.04, G.C.hp, 1, 1, nil, math.pi / 4)

G.flash = G.element(0.5, 0.5, 0, 0, 4, 1.5, G.C.hp, 1, -2)
G.element(0.5, 0.5, 0, 0, 0.008, 0.008, G.C.white, 0.2, 1, nil, math.pi / 4)
G.swipeLine = G.element(0.5, 0.5, 0, 0, 0.01, 0.006, G.C.white, 1, 2)

G.touch = G.UIS.TouchEnabled
G.buttons = {}
G.PAD = { x = -0.38, y = -0.33, r = 0.15 }

function G.button(name, label, ax, ay, x, y, r, color, px)
    local disc = G.element(ax, ay, x, y, r * 2, r * 2, color, 0.55, 0, Enum.PartType.Cylinder)
    G.buttons[name] = { disc = disc, r = r }
    if label then G.text(label, ax, ay, x, y, math.min(0.0085, r * 1.8 / (#label * 4 - 1)), G.C.white) end
end

G.button("quit", nil, 1, 0, -0.09, 0.1, 0.045, G.C.hp)
G.element(1, 0, -0.09, 0.1, 0.052, 0.012, G.C.white, 0, 2, nil, math.pi / 4)
G.element(1, 0, -0.09, 0.1, 0.052, 0.012, G.C.white, 0, 2, nil, -math.pi / 4)

do
    G.button("pad", nil, 1, 1, G.PAD.x, G.PAD.y, G.PAD.r, G.C.white)
    G.buttons.pad.disc.p.BackgroundTransparency = 0.82
    for i = 0, 7 do
        local a = i / 8 * math.pi * 2
        G.element(1, 1, G.PAD.x + math.cos(a) * 0.115, G.PAD.y + math.sin(a) * 0.115, 0.04, 0.008, G.C.white, 0.35, 1, nil, -a)
    end
    G.padKnob = G.element(1, 1, G.PAD.x, G.PAD.y, 0.075, 0.075, G.C.hp, 0.15, 2, Enum.PartType.Cylinder)
    G.text("SLICE", 1, 1, G.PAD.x, G.PAD.y - 0.075, 0.007, G.C.white)
end

if G.touch then
    G.button("block", "BLOCK", 1, 1, -0.14, -0.14, 0.09, Color3.fromRGB(60, 130, 210), 0.0072)
    G.button("dash", "DASH", 1, 1, -0.36, -0.1, 0.065, Color3.fromRGB(70, 170, 120), 0.0065)
    G.button("slide", "SLIDE", 1, 1, -0.53, -0.1, 0.065, Color3.fromRGB(180, 130, 50), 0.0052)
    G.button("grab", "GRAB", 1, 1, -0.12, -0.36, 0.07, Color3.fromRGB(150, 90, 200), 0.0068)
    G.button("crouch", "CROUCH", 1, 1, -0.12, -0.53, 0.07, Color3.fromRGB(100, 100, 120), 0.0048)
    G.button("lock", "LOCK", 1, 1, -0.12, -0.68, 0.055, Color3.fromRGB(70, 90, 110), 0.0052)
    G.button("god", "GOD", 1, 0, -0.2, 0.1, 0.048, Color3.fromRGB(230, 180, 60), 0.0055)
    G.button("respawn", "NEW", 1, 0, -0.31, 0.1, 0.048, Color3.fromRGB(70, 170, 120), 0.0055)
    G.button("xray", "XRAY", 1, 0, -0.42, 0.1, 0.048, Color3.fromRGB(60, 130, 210), 0.0046)
    G.button("time", "STOP", 1, 0, -0.53, 0.1, 0.048, Color3.fromRGB(150, 90, 200), 0.0046)
end

G.slotFrame = G.element(0.5, 1, -0.165, -0.075, 0.108, 0.108, G.C.gold, 0.1, 0)
for i = 1, 5 do
    local x = (i - 3) * 0.11
    local box = G.element(0.5, 1, x, -0.075, 0.096, 0.096, G.C.black, 0.3, 1)
    G.buttons["slot" .. i] = { disc = box, r = 0.052 }
end

G.labels = {}
function G.setLabel(id, str, ax, ay, x, y, px, color)
    local l = G.labels[id]
    if l and l.str == str then return end
    if l then G.destroyElements(l.list) end
    G.labels[id] = { str = str, list = G.text(str, ax, ay, x, y, px, color) }
end

G.messageText, G.messageUntil = {}, 0
function G.message(str, color, seconds, px)
    G.destroyElements(G.messageText)
    G.messageText = G.text(str, 0.5, 0.5, 0, -0.2, px or 0.016, color)
    G.messageUntil = os.clock() + seconds
end

function G.updateHud()
    G.layoutTexts()
    local view = G.camera.ViewportSize
    local vx, vy = view.X, view.Y
    for _, e in ipairs(G.hud) do
        local f = e.p
        f.Position = UDim2.fromOffset(e.ax * vx + e.x * vy, (e.ay + e.y) * vy)
        f.Size = UDim2.fromOffset(math.max(1, e.w * vy), math.max(1, e.h * vy))
        f.Rotation = -math.deg(e.rot)
    end
end

G.P = { cooldown = 0, lastSwing = -9, blockStart = -9 }
G.yaw, G.pitch = 0, 0
G.epoch = 0

function G.flatLook() return G.V(math.sin(G.yaw), 0, -math.cos(G.yaw)) end

function G.spend(amount)
    if G.P.stamina < amount then return false end
    G.P.stamina -= amount
    G.P.regenAt = os.clock() + 0.55
    return true
end

function G.killPlayer(text)
    if G.P.dead then return end
    G.P.hp = 0
    G.P.dead = true
    G.P.blockHeld, G.P.anim = false, nil
    G.message(text or "YOU DIED", G.C.hp, 2.6, 0.024)
    local mine = G.epoch
    task.delay(2.8, function()
        if G.running and mine == G.epoch then G.resetGame() end
    end)
end

function G.hurtPlayer(amount)
    if G.P.god then return false end
    if G.P.dead or G.P.inv > 0 then return false end
    G.P.hp -= amount
    G.P.inv = 0.35
    G.P.shake = 1
    G.sfx("hurt")
    if G.P.hp <= 0 then G.killPlayer("YOU DIED") end
    return true
end

-- ===== player body parts =====
G.LIMB_NAMES = { armR = "RIGHT ARM", armL = "LEFT ARM", legR = "RIGHT LEG", legL = "LEFT LEG" }

function G.resetLimbs()
    G.P.limbs = { armR = true, armL = true, legR = true, legL = true, head = true }
    G.P.bleed, G.P.bleedT, G.P.dripT = 0, 0, 0
end
G.resetLimbs()

function G.legsLost()
    return (G.P.limbs.legR and 0 or 1) + (G.P.limbs.legL and 0 or 1)
end
function G.crawling() return G.legsLost() > 0 end
function G.crawlFactor()
    local n = G.legsLost()
    return n == 0 and 1 or (n == 1 and 0.32 or 0.18)
end
function G.canAttack()
    local L = G.P.limbs
    if not L.armR then return false end
    if G.P.weapon == 4 and not L.armL then return false end
    return true
end
function G.canGrab() return G.P.limbs.armR or G.P.limbs.armL end

local function limbPiece(color, size, pos, vel)
    local p = G.part(G.goreF, size, CFrame.new(pos) * CFrame.Angles(G.rand(0, 6), G.rand(0, 6), G.rand(0, 6)), color)
    p.Anchored, p.CanCollide, p.CastShadow = false, true, true
    p.AssemblyLinearVelocity = vel
    p.AssemblyAngularVelocity = G.V(G.rand(-14, 14), G.rand(-14, 14), G.rand(-14, 14))
    G.Debris:AddItem(p, 25)
    return p
end

function G.severPlayerLimb(name)
    local L = G.P.limbs
    if G.P.dead or not L[name] then return end
    L[name] = false
    local cf = G.camera.CFrame
    local side = string.sub(name, -1) == "R" and 1 or -1
    local isArm = string.sub(name, 1, 3) == "arm"
    local pos
    if isArm then
        pos = cf.Position + cf.RightVector * side * 1.6 - cf.UpVector * 1.0 + cf.LookVector * 1.8
        limbPiece(G.SHIRT, G.V(1.0, 2.2, 1.0), pos, cf.RightVector * side * G.rand(10, 18) + cf.LookVector * G.rand(4, 10) + G.V(0, G.rand(14, 24), 0))
        limbPiece(G.SKIN, G.V(1.0, 0.9, 1.0), pos + G.V(0, 1, 0), cf.RightVector * side * G.rand(8, 16) + G.V(0, G.rand(12, 20), 0))
    else
        pos = G.P.pos + G.V(0, 1.8, 0) + cf.RightVector * side * 0.7
        limbPiece(G.PANTS, G.V(1.2, 3.2, 1.2), pos, cf.RightVector * side * G.rand(8, 14) + cf.LookVector * G.rand(2, 8) + G.V(0, G.rand(12, 20), 0))
    end
    G.bloodBurst(pos, cf.LookVector, 30, 14)
    G.sfx("thud")
    G.P.shake = 1.6
    G.P.bleedT = math.max(G.P.bleedT, 10)
    G.P.bleed = math.max(G.P.bleed, 1.2) + 0.6
    if isArm then
        G.P.blockHeld, G.P.holding, G.P.punchT = false, false, nil
        if name == "armR" or G.P.weapon == 4 then G.P.anim, G.P.swipe = nil, nil end
        if not G.canGrab() then
            for _, n in ipairs(G.npcs) do n.grabbed = false end
            G.P.drag, G.P.held = nil, nil
        end
    else
        G.P.dashT, G.P.slideT, G.P.crouch = 0, 0, false
    end
    G.message(G.LIMB_NAMES[name] .. " LOST", G.C.hp, 1.8, 0.011)
end

function G.severPlayerHead()
    if G.P.dead or not G.P.limbs.head then return end
    G.P.limbs.head = false
    local cf = G.camera.CFrame
    local pos = cf.Position + cf.LookVector * 1.5 - cf.UpVector * 0.4
    limbPiece(G.SKIN, G.V(1.8, 1.8, 1.8), pos, cf.LookVector * G.rand(8, 14) + G.V(G.rand(-6, 6), G.rand(14, 22), G.rand(-6, 6)))
    G.bloodBurst(pos, cf.LookVector, 70, 18)
    G.sfx("thud")
    G.P.shake = 2
    G.killPlayer("BEHEADED")
end

-- what an NPC weapon does on top of the damage when it lands
function G.playerWound(n)
    if G.P.dead then return end
    local w, roll = n.weaponType, G.rand(0, 1)
    if w == "katana" then
        if roll < 0.07 then G.severPlayerHead() return end
        if roll < 0.3 then
            local pool = {}
            for name in pairs(G.LIMB_NAMES) do
                if G.P.limbs[name] then table.insert(pool, name) end
            end
            if #pool > 0 then G.severPlayerLimb(pool[G.rng:NextInteger(1, #pool)]) end
        end
    elseif w == "hammer" then
        if roll < 0.12 then
            local pool = {}
            for name in pairs(G.LIMB_NAMES) do
                if G.P.limbs[name] then table.insert(pool, name) end
            end
            if #pool > 0 then G.severPlayerLimb(pool[G.rng:NextInteger(1, #pool)]) end
        end
    elseif w == "spear" then
        -- stabbed, same organs as the NPCs
        local cf = G.camera.CFrame
        local spot = cf.Position + cf.LookVector * 1.5 - cf.UpVector * 1.2
        G.bloodBurst(spot, cf.LookVector, 18, 10)
        if roll < 0.05 then
            G.bloodBurst(spot, cf.LookVector, 50, 16)
            G.killPlayer("HEART PIERCED")
        elseif roll < 0.07 then
            G.killPlayer("BRAIN PIERCED")
        elseif roll < 0.22 then
            G.P.bleedT, G.P.bleed = math.max(G.P.bleedT, 12), G.P.bleed + 1.5
            G.P.stamina = math.max(0, G.P.stamina - 40)
            G.message("LUNG PIERCED", G.C.hp, 1.2, 0.01)
        elseif roll < 0.42 then
            G.P.bleedT, G.P.bleed = math.max(G.P.bleedT, 12), G.P.bleed + 1.2
            G.message("STABBED", G.C.hp, 1.2, 0.01)
        end
    end
end

function G.healRound()
    G.P.hp = math.min(G.CFG.hp, G.P.hp + G.CFG.hp * 0.3)
    G.resetLimbs()
end

G.SKIN = Color3.fromRGB(222, 184, 150)
G.SHIRT = Color3.fromRGB(70, 112, 160)
G.PANTS = Color3.fromRGB(50, 52, 60)
G.BONE = Color3.fromRGB(235, 230, 210)

G.BODY = {
    { "pelvis", nil,      G.V(0, 3, 0),        G.V(0, 0, 0),     G.V(1.6, 0.8, 0.9),    G.PANTS },
    { "chest",  "pelvis", G.V(0, 0.4, 0),      G.V(0, 0.8, 0),   G.V(1.8, 1.6, 1.0),    G.SHIRT },
    { "head",   "chest",  G.V(0, 1.6, 0),      G.V(0, 0.6, 0),   G.V(1.15, 1.15, 1.15), G.SKIN },
    { "uaR",    "chest",  G.V(1.2, 1.35, 0),   G.V(0, -0.55, 0), G.V(0.6, 1.2, 0.6),    G.SHIRT },
    { "faR",    "uaR",    G.V(0, -1.15, 0),    G.V(0, -0.6, 0),  G.V(0.52, 1.25, 0.52), G.SKIN },
    { "uaL",    "chest",  G.V(-1.2, 1.35, 0),  G.V(0, -0.55, 0), G.V(0.6, 1.2, 0.6),    G.SHIRT },
    { "faL",    "uaL",    G.V(0, -1.15, 0),    G.V(0, -0.6, 0),  G.V(0.52, 1.25, 0.52), G.SKIN },
    { "thR",    "pelvis", G.V(0.45, -0.4, 0),  G.V(0, -0.65, 0), G.V(0.75, 1.3, 0.75),  G.PANTS },
    { "shR",    "thR",    G.V(0, -1.3, 0),     G.V(0, -0.65, 0), G.V(0.65, 1.3, 0.65),  G.PANTS },
    { "thL",    "pelvis", G.V(-0.45, -0.4, 0), G.V(0, -0.65, 0), G.V(0.75, 1.3, 0.75),  G.PANTS },
    { "shL",    "thL",    G.V(0, -1.3, 0),     G.V(0, -0.65, 0), G.V(0.65, 1.3, 0.65),  G.PANTS },
}

G.POSE_KEYS = { "rx", "rz", "re", "lx", "lz", "le", "tp", "ty", "hp", "hips", "th", "sh" }
function G.pose(t)
    local base = { rx = 0.1, rz = 0.12, re = 0.2, lx = 0.1, lz = -0.12, le = 0.2, tp = 0, ty = 0, hp = 0, hips = 3, th = 0, sh = -0.08 }
    for k, v in pairs(t) do base[k] = v end
    return base
end
G.POSES = {
    stand  = G.pose({}),
    ready  = G.pose({ rx = 0.7, rz = -0.15, re = 0.9, lx = 0.7, lz = 0.2, le = 1.1, tp = -0.1, hips = 2.85, th = 0.15, sh = -0.3 }),
    windup = G.pose({ rx = 2.7, re = 0.7, lx = 0.6, le = 1.0, tp = 0.2, ty = -0.45 }),
    strike = G.pose({ rx = 0.75, re = 0.1, lx = 0.3, le = 0.5, tp = -0.45, ty = 0.45 }),
    block  = G.pose({ rx = 1.3, rz = -0.55, re = 1.2, lx = 1.3, lz = 0.55, le = 1.2 }),
    cower  = G.pose({ rx = 2.2, rz = -0.4, re = 1.9, lx = 2.2, lz = 0.4, le = 1.9, tp = -0.35, hp = -0.3, hips = 2.3, th = 1.0, sh = -1.7 }),
    clutch = G.pose({ rx = 0.5, rz = -0.6, re = 1.7, lx = 0.5, lz = 0.6, le = 1.7, tp = -0.55, hp = -0.2, hips = 2.7, th = 0.4, sh = -0.7 }),
    blind  = G.pose({ rx = 1.5, rz = 0.3, re = 0.3, lx = 1.5, lz = -0.3, le = 0.3 }),
    crawl  = G.pose({ rx = 2.6, re = 0.4, lx = 2.6, le = 0.4, tp = -1.35, hp = 1.2, hips = 0.9, th = -0.1, sh = -0.2 }),
    low    = G.pose({ rx = 0.5, re = 0.15, lx = 0.4, le = 0.6, tp = -0.7, ty = 0.4, hp = 0.5, hips = 2.0, th = 0.9, sh = -1.6 }),
    held   = G.pose({ rx = 2.0, rz = -0.3, re = 1.4, lx = 2.0, lz = 0.3, le = 1.4, hips = 3.4, th = 0.3, sh = -0.6 }),
}

G.npcs = {}
G.npcCount = 0
G.GOD = { noAI = false, god = false, limit = 1, day = false, round = 1 }

function G.makePart(n, size, color, material, shape)
    return G.part(n.folder, size, G.HIDDEN, color, material, shape)
end

function G.addExtra(n, seg, size, offset, color, material, tag)
    local k = tag == "wound" and 1 or (n.s or 1)
    local e = { p = G.makePart(n, size * k, color, material), seg = seg, off = CFrame.new(offset.Position * k) * offset.Rotation, tag = tag, size = size * k }
    table.insert(n.extras, e)
    return e
end

function G.addOrgan(n, seg, name, size, offset, color, visualOnly)
    local k = n.s or 1
    local e = { p = G.makePart(n, size * k, color, Enum.Material.SmoothPlastic), seg = seg, off = G.O(offset * k), name = name, size = size * k, visual = visualOnly }
    e.p.Transparency = 1
    table.insert(n.organs, e)
    return e
end

function G.spawnNPC(position)
    G.npcCount += 1
    local holder = Instance.new("Folder")
    holder.Name = "Opponent" .. G.npcCount
    holder.Parent = G.enemyF
    local n = {
        folder = holder, segs = {}, extras = {}, organs = {}, wounds = {}, cfs = {},
        pos = position or (G.ORIGIN + G.V(G.rand(-14, 14), 0, G.rand(-24, -12))), yaw = math.pi,
        skill = math.min(1, G.rand(0.35, 0.75) + G.GOD.round * 0.05), koTime = 7,
        blood = 100, bleed = 0, stumps = 0, pain = 0, fear = 0.05, hate = 0.15,
        brave = G.rand(0.15, 0.95), aggro = G.rand(0.2, 0.9),
        state = "alive", action = "approach", actionT = 1, t = 0, flinch = 0,
        ragdoll = false, blend = 1, eyeR = true, eyeL = true, broken = {}, phase = 0,
        move = 0, beat = 0, bpm = 75, side = 1, deadT = 0, downT = 0, grabbed = false,
        pose = table.clone(G.POSES.stand), noise = G.P.pos or G.ORIGIN,
        s = G.rand(0.9, 1.1),
    }
    for _, b in ipairs(G.BODY) do
        local name, parent, joint, center, size, color = table.unpack(b, 1, 6)
        if name == "pelvis" then parent = nil end
        local main = G.makePart(n, size * n.s, color)
        n.segs[name] = { name = name, parent = parent, joint = joint, center = center, main = main, jointLocal = -center * n.s }
    end

    n.pupils, n.brows = {}, {}
    for _, side in ipairs({ { "R", 1 }, { "L", -1 } }) do
        local x = 0.26 * side[2]
        G.addExtra(n, "head", G.V(0.28, 0.2, 0.05), G.O(x, 0.08, -0.58), G.C.white, nil, "face")
        n.pupils[side[1]] = G.addExtra(n, "head", G.V(0.11, 0.13, 0.05), G.O(x, 0.07, -0.6), G.C.black, nil, "face")
        n.brows[side[1]] = G.addExtra(n, "head", G.V(0.34, 0.07, 0.05), G.O(x, 0.27, -0.6), G.C.black, nil, "face")
    end
    n.mouth = G.addExtra(n, "head", G.V(0.42, 0.07, 0.05), G.O(0, -0.28, -0.59), Color3.fromRGB(80, 30, 30), nil, "face")
    G.addExtra(n, "head", G.V(1.2, 0.25, 1.2), G.O(0, 0.56, 0.02), Color3.fromRGB(60, 40, 28), nil, "cloth")
    n.female = G.rand(0, 1) < 0.5
    local hairLen = n.female and G.rand(0.9, 1.7) or G.rand(0.1, 1.4)
    n.hairLen = hairLen
    if hairLen > 0.25 then
        local hairColors = { Color3.fromRGB(40, 24, 20), Color3.fromRGB(28, 22, 20), Color3.fromRGB(120, 85, 45), Color3.fromRGB(190, 160, 100) }
        G.addExtra(n, "head", G.V(1.25, hairLen, 0.4), G.O(0, 0.575 - hairLen / 2, 0.5), hairColors[G.rng:NextInteger(1, #hairColors)], nil, "cloth")
    end
    if n.female then
        for _, sname in ipairs({ "chest", "uaR", "uaL" }) do n.segs[sname].main.Color = Color3.fromRGB(190, 70, 110) end
    end
    G.addExtra(n, "head", G.V(0.5, 0.36, 0.5), G.O(0, -0.75, 0), G.SKIN, nil, "neck")
    G.addExtra(n, "pelvis", G.V(1.66, 0.2, 0.96), G.O(0, 0.35, 0), G.C.black, nil, "cloth")
    G.addExtra(n, "faR", G.V(0.5, 0.35, 0.5), G.O(0, -0.78, 0), G.SKIN, nil, "cloth")
    G.addExtra(n, "faL", G.V(0.5, 0.35, 0.5), G.O(0, -0.78, 0), G.SKIN, nil, "cloth")
    G.addExtra(n, "shR", G.V(0.72, 0.3, 1.0), G.O(0, -0.55, -0.14), G.C.black, nil, "cloth")
    G.addExtra(n, "shL", G.V(0.72, 0.3, 1.0), G.O(0, -0.55, -0.14), G.C.black, nil, "cloth")

    n.weaponType = ({ "katana", "spear", "hammer", "fist" })[G.rng:NextInteger(1, 4)]
    if n.weaponType == "katana" then
        G.addExtra(n, "faR", G.V(0.2, 0.2, 0.8), G.O(0, -0.8, -0.3), G.C.wrap, nil, "weapon")
        G.addExtra(n, "faR", G.V(0.08, 0.36, 2.2), G.O(0, -0.8, -1.8), G.C.steel, G.METAL, "weapon")
    elseif n.weaponType == "spear" then
        G.addExtra(n, "faR", G.V(0.12, 0.12, 5), G.O(0, -0.8, -2.5), G.C.wrap, nil, "weapon")
        G.addExtra(n, "faR", G.V(0.14, 0.4, 0.6), G.O(0, -0.8, -5.2), G.C.steel, G.METAL, "weapon")
    elseif n.weaponType == "hammer" then
        G.addExtra(n, "faR", G.V(0.16, 0.16, 1.6), G.O(0, -0.8, -0.8), G.C.wrap, nil, "weapon")
        G.addExtra(n, "faR", G.V(0.6, 0.6, 1.0), G.O(0, -0.8, -1.9), G.C.steel, G.METAL, "weapon")
    else
        G.addExtra(n, "faR", G.V(0.55, 0.5, 0.5), G.O(0, -0.8, -0.3), G.SKIN, nil, "fist")
    end

    local pink = Color3.fromRGB(230, 130, 140)
    G.addOrgan(n, "head", "brain", G.V(0.8, 0.45, 0.8), G.V(0, 0.25, 0.05), Color3.fromRGB(235, 160, 165))
    G.addOrgan(n, "head", "eyeR", G.V(0.34, 0.28, 0.3), G.V(0.26, 0.08, -0.45), G.C.white)
    G.addOrgan(n, "head", "eyeL", G.V(0.34, 0.28, 0.3), G.V(-0.26, 0.08, -0.45), G.C.white)
    G.addOrgan(n, "head", "skull", G.V(0.9, 0.12, 0.9), G.V(0, 0.5, 0), G.BONE, true)
    G.addOrgan(n, "head", "skull", G.V(0.6, 0.18, 0.6), G.V(0, -0.35, -0.1), G.BONE, true)
    n.heart = G.addOrgan(n, "chest", "heart", G.V(0.42, 0.48, 0.36), G.V(-0.14, 0.2, -0.14), Color3.fromRGB(205, 20, 35))
    G.addOrgan(n, "chest", "lungR", G.V(0.55, 0.95, 0.55), G.V(0.48, 0.2, 0.02), pink)
    G.addOrgan(n, "chest", "lungL", G.V(0.42, 0.9, 0.55), G.V(-0.62, 0.2, 0.02), pink)
    G.addOrgan(n, "chest", "gut", G.V(1.2, 0.45, 0.65), G.V(0, -0.52, -0.05), Color3.fromRGB(215, 140, 120), true)
    for i = 0, 2 do
        G.addOrgan(n, "chest", "gut", G.V(1.15 - i * 0.12, 0.14, 0.14), G.V(0, -0.36 - i * 0.16, -0.36), Color3.fromRGB(235, 160, 135))
    end
    G.addOrgan(n, "chest", "spine", G.V(0.18, 1.6, 0.18), G.V(0, 0, 0.34), G.BONE, true)
    for i = 0, 2 do
        G.addOrgan(n, "chest", "ribs", G.V(1.5, 0.07, 0.07), G.V(0, 0.55 - i * 0.26, -0.42), G.BONE, true)
        G.addOrgan(n, "chest", "ribs", G.V(1.5, 0.07, 0.07), G.V(0, 0.55 - i * 0.26, 0.42), G.BONE, true)
    end
    G.addOrgan(n, "pelvis", "hipbone", G.V(1.1, 0.26, 0.3), G.V(0, 0, 0), G.BONE, true)
    for _, seg in ipairs({ "uaR", "faR", "uaL", "faL", "thR", "shR", "thL", "shL" }) do
        G.addOrgan(n, seg, "bone_" .. seg, G.V(0.17, n.segs[seg].main.Size.Y / n.s * 0.88, 0.17), G.V(0, 0, 0), G.BONE, true)
    end
    n.pos = G.V(n.pos.X, G.EXTRA.floorY(n.pos.X, n.pos.Y, n.pos.Z), n.pos.Z)
    table.insert(G.npcs, n)
    return n
end

function G.removeNPC(n)
    local i = table.find(G.npcs, n)
    if i then table.remove(G.npcs, i) end
    if G.P.held and G.P.held.npc == n then G.P.held = nil end
    if G.P.drag == n then G.P.drag = nil end
    n.folder:Destroy()
end

function G.descendants(name)
    local list = { name }
    local i = 1
    while i <= #list do
        for _, b in ipairs(G.BODY) do
            if b[2] == list[i] then table.insert(list, b[1]) end
        end
        i += 1
    end
    return list
end

function G.makeJoint(n, name)
    local s = n.segs[name]
    if not s.parent or s.link or s.severed then return end
    local parent = n.segs[s.parent]
    local world = s.main.CFrame:PointToWorldSpace(s.jointLocal)
    local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
    a0.Position = parent.main.CFrame:PointToObjectSpace(world)
    a1.Position = s.jointLocal
    a0.Parent, a1.Parent = parent.main, s.main
    local socket = Instance.new("BallSocketConstraint")
    socket.Attachment0, socket.Attachment1 = a0, a1
    socket.LimitsEnabled = true
    socket.UpperAngle = 55
    socket.Parent = s.main
    local nc = Instance.new("NoCollisionConstraint")
    nc.Part0, nc.Part1 = parent.main, s.main
    nc.Parent = s.main
    s.link = { a0, a1, socket, nc }
end

function G.breakJoint(s)
    if s.link then
        for _, x in ipairs(s.link) do x:Destroy() end
        s.link = nil
    end
end

function G.loosen(n, name)
    local s = n.segs[name]
    if n.cfs[name] and s.main.Anchored then s.main.CFrame = n.cfs[name] end
    s.main.Anchored = false
    s.main.CanCollide = not s.hidden
end

function G.noCollideAll(n)
    if n.ncDone then return end
    n.ncDone = true
    local names = {}
    for name in pairs(n.segs) do table.insert(names, name) end
    for i = 1, #names do
        for j = i + 1, #names do
            local nc = Instance.new("NoCollisionConstraint")
            nc.Part0 = n.segs[names[i]].main
            nc.Part1 = n.segs[names[j]].main
            nc.Parent = n.segs[names[j]].main
        end
    end
end

function G.ragdoll(n, velocity)
    if not n.ragdoll then
        n.ragdoll = true
        G.noCollideAll(n)
        for name, s in pairs(n.segs) do
            if not s.detached then G.loosen(n, name) end
        end
        for name, s in pairs(n.segs) do
            if not s.detached then G.makeJoint(n, name) end
        end
    end
    if velocity then
        n.segs.chest.main.AssemblyLinearVelocity = velocity
        n.segs.pelvis.main.AssemblyLinearVelocity = velocity * 0.6
    end
end

function G.getUp(n)
    if not n.ragdoll then return end
    n.ragdoll = false
    local p = n.segs.pelvis.main.Position
    n.pos = G.V(p.X, p.Y, p.Z)
    n.from = {}
    for name, s in pairs(n.segs) do
        if not s.detached then
            G.breakJoint(s)
            n.from[name] = s.main.CFrame
            s.main.Anchored = true
            s.main.CanCollide = false
        end
    end
    n.blend = 0
end

function G.lostLeg(n)
    return n.segs.thR.detached or n.segs.shR.detached or n.segs.thL.detached or n.segs.shL.detached
        or n.broken.thR or n.broken.shR or n.broken.thL or n.broken.shL
end
function G.canSwing(n)
    return not (n.segs.faR.detached or n.broken.faR or n.broken.uaR)
end
function G.blind(n) return not n.eyeR and not n.eyeL end

function G.killNPC(n, reason)
    if n.state == "dead" then return end
    n.state = "dead"
    n.deadT, n.bpm = 0, 0
    n.grabbed = false
    G.ragdoll(n)
    G.message(reason, G.C.hp, 1.8)
end

function G.crushSeg(n, name, drop)
    local sg = n.segs[name]
    G.sfx("crack")
    G.bloodBurst(sg.main.Position, G.V(0, 1, 0), 18, 10)
    n.pain = 1
    n.blood = math.max(19, n.blood - drop * 0.12)
    n.bleed += 1
    G.P.shake = math.max(G.P.shake, 0.6)
    if name == "head" then
        n.headCut = (n.headCut or 0) + 2
        G.applyCuts(n)
    elseif name == "chest" or name == "pelvis" then
        n.bellyCut = (n.bellyCut or 0) + 1
        G.applyCuts(n)
    else
        n.broken[name] = true
        if drop > 140 and not sg.detached then G.sever(n, name, G.V(0, 1, 0)) end
    end
end

function G.findOrgan(n, name)
    for _, o in ipairs(n.organs) do
        if o.name == name then return o end
    end
end

function G.looseOrgan(n, o, vel)
    local p = G.part(G.goreF, o.size, o.p.CFrame, o.p.Color, o.p.Material)
    p.Anchored = false
    p.CanCollide = true
    p.CanQuery = true
    p.CanTouch = true
    p.AssemblyLinearVelocity = vel or G.V(G.rand(-4, 4), 6, G.rand(-4, 4))
    p:SetAttribute("Loose", true)
    p:SetAttribute("Hp", 3 + o.size.Magnitude * 0.5)
    o.gone = true
    o.p.Transparency = 1
    G.Debris:AddItem(p, 90)
    G.bloodBurst(p.Position, G.V(0, 1, 0), 20, 10)
    return p
end

function G.shredLoose(sp, power)
    local cam = G.camera
    for _, d in ipairs(G.goreF:GetChildren()) do
        if d:IsA("BasePart") and d:GetAttribute("Loose") then
            local v, on = cam:WorldToViewportPoint(d.Position)
            if on and v.Z > 0 and v.Z < 14 and (Vector2.new(v.X, v.Y) - sp).Magnitude < 80 then
                local hp = d:GetAttribute("Hp") - power
                G.bloodBurst(d.Position, (d.Position - cam.CFrame.Position).Unit, 8, 10)
                if hp <= 0 then
                    G.bloodBurst(d.Position, G.V(0, 1, 0), 40, 14)
                    G.sfx("kill")
                    d:Destroy()
                else
                    d:SetAttribute("Hp", hp)
                    d.Size = d.Size * 0.92
                    G.sfx("thud")
                end
            end
        end
    end
end

function G.canFist(n)
    return n.brave > 0.6 and not (n.segs.faL.detached or n.broken.faL or n.broken.uaL)
end

function G.exposeChest(n)
    n.exposed = { ribs = true, spine = true, heart = true, lungR = true, lungL = true, gut = true }
end

function G.ripHeart(n)
    if not (n.exposed and n.exposed.heart and n.heart and not n.heart.gone) then return false end
    local p = G.looseOrgan(n, n.heart, G.V(0, 4, 0))
    G.P.held = { part = p }
    local anchor = G.part(G.goreF, G.V(0.2, 0.2, 0.2), G.camera.CFrame, G.C.blood)
    anchor.Transparency = 1
    local a0 = Instance.new("Attachment")
    a0.Parent = p
    local a1 = Instance.new("Attachment")
    a1.Parent = anchor
    local beam = Instance.new("Beam")
    beam.Attachment0, beam.Attachment1 = a0, a1
    beam.Color = ColorSequence.new(G.C.blood)
    beam.Width0, beam.Width1 = 0.35, 0.2
    beam.FaceCamera = true
    beam.Parent = p
    G.heartRip = { part = p, anchor = anchor }
    G.sfx("clang")
    G.message("LẤY TIM RA!", G.C.hp, 1.2, 0.012)
    return true
end

function G.tryRipHeart()
    for _, n in ipairs(G.npcs) do
        if n.exposed and n.exposed.heart then
            local d = (n.segs.chest.main.Position - G.P.pos).Magnitude
            if d < 5 then return G.ripHeart(n) end
        end
    end
    return false
end

function G.updateHeartRip()
    local r = G.heartRip
    if not r then return end
    if not r.part.Parent or not (G.P.held and G.P.held.part == r.part) then
        if r.anchor.Parent then r.anchor:Destroy() end
        G.heartRip = nil
        return
    end
    r.anchor.CFrame = G.camera.CFrame * G.O(0.7, -0.6, -1.5)
    if G.rand(0, 1) < 0.15 then G.bloodBurst(r.part.Position, G.V(0, 1, 0), 3, 6) end
end

function G.splitHead(n)
    n.headSplit = true
    local head = n.segs.head
    local sc = n.s or 1
    head.hidden = true
    head.main.Transparency = 1
    head.main.CanCollide = false
    for _, e in ipairs(n.extras) do
        if e.seg == "head" then
            e.p.Transparency = 1
            e.tag = "gone"
        end
    end
    local cf = n.cfs.head or head.main.CFrame
    local size = G.V(1.15 * sc, 0.58 * sc, 1.15 * sc)
    local top = G.part(G.goreF, size, cf * G.O(0, 0.29 * sc, 0), G.SKIN)
    local low = G.part(G.goreF, size, cf * G.O(0, -0.29 * sc, 0), G.SKIN)
    for _, p in ipairs({ top, low }) do
        p.Anchored = false
        p.CanCollide = true
        p.CanQuery = true
        p.CanTouch = true
        p:SetAttribute("Loose", true)
        p:SetAttribute("Hp", 4)
        G.Debris:AddItem(p, 90)
    end
    top.AssemblyLinearVelocity = G.V(G.rand(-3, 3), 12, G.rand(-3, 3))
    low.AssemblyLinearVelocity = G.V(G.rand(-3, 3), 4, G.rand(-3, 3))
    G.bloodBurst(cf.Position, G.V(0, 1, 0), 40, 14)
    G.killNPC(n, "CHẺ ĐÔI ĐẦU")
end

function G.applyCuts(n)
    if (n.bellyCut or 0) >= 1 and not n.exposed then
        G.exposeChest(n)
        G.sfx("crack")
    end
    if (n.headCut or 0) >= 1 and not n.skullOpen and (n.blood < 75 or n.headCut >= 2) then
        n.skullOpen = true
        G.sfx("crack")
        for _, e in ipairs(n.extras) do
            if e.seg == "head" and e.tag == "cloth" then
                e.tag = "gone"
                e.p.Transparency = 1
            end
        end
        G.bloodBurst(n.segs.head.main.Position, G.V(0, 1, 0), 30, 12)
        local brain = G.findOrgan(n, "brain")
        if brain and not brain.gone then G.looseOrgan(n, brain, G.V(0, 10, 0)) end
    end
    if (n.headCut or 0) >= 3 and n.skullOpen and not n.headSplit then G.splitHead(n) end
    if (n.bellyCut or 0) >= 2 and not n.gutsOut then
        n.gutsOut = true
        G.spillGuts(n)
    end
end

function G.spillGuts(n)
    local base = n.cfs.chest or n.segs.chest.main.CFrame
    local fwd = G.V(-math.sin(n.yaw), 0, -math.cos(n.yaw))
    local sc = n.s or 1
    for _ = 1, 6 do
        local p = G.part(G.goreF, G.V(0.3, 0.3, 1.1) * sc, base * G.O(G.rand(-0.3, 0.3) * sc, -0.3 * sc, -0.7 * sc), Color3.fromRGB(215, 120, 130))
        p.Anchored = false
        p.CanCollide = true
        p.CanQuery = true
        p.CanTouch = true
        p.AssemblyLinearVelocity = fwd * G.rand(5, 10) + G.V(G.rand(-2, 2), G.rand(1, 5), G.rand(-2, 2))
        G.Debris:AddItem(p, 20)
    end
    G.bloodBurst(base.Position, fwd, 30, 12)
    n.pain = 1
    n.bleed += 2
    G.P.shake = math.max(G.P.shake, 0.5)
end

function G.dropWeapon(n)
    for i = #n.extras, 1, -1 do
        local e = n.extras[i]
        if e.tag == "weapon" then
            local p = G.part(G.goreF, e.size, e.p.CFrame, e.p.Color, e.p.Material)
            p.Anchored = false
            p.CanCollide = true
            p.CanQuery = true
            p.CanTouch = true
            p.AssemblyLinearVelocity = G.V(G.rand(-4, 4), 6, G.rand(-4, 4))
            G.Debris:AddItem(p, 5)
            e.p:Destroy()
            table.remove(n.extras, i)
        end
    end
end

function G.sever(n, name, dir)
    local s = n.segs[name]
    if s.severed or s.detached then return end
    local stumpAt = s.main.CFrame:PointToWorldSpace(s.jointLocal)
    G.breakJoint(s)
    s.severed = true
    for _, d in ipairs(G.descendants(name)) do
        if not n.segs[d].detached then
            n.segs[d].detached = true
            G.loosen(n, d)
        end
    end
    for _, d in ipairs(G.descendants(name)) do
        if d ~= name then G.makeJoint(n, d) end
    end
    s.main.AssemblyLinearVelocity = dir * 14 + G.V(G.rand(-4, 4), 14, G.rand(-4, 4))
    s.main.AssemblyAngularVelocity = G.V(G.rand(-8, 8), G.rand(-8, 8), G.rand(-8, 8))
    n.stumps += 1
    n.bleed += 3
    n.fear = math.min(1, n.fear + 0.45 * (1.1 - n.brave))
    if name ~= "head" then n.fear = math.max(n.fear, 0.9) end
    n.pain = 1
    G.bloodBurst(stumpAt, dir, 28, 14)
    G.sfx("crack")
    if name == "faR" or name == "uaR" then G.dropWeapon(n) end
    table.insert(n.wounds, { seg = s.parent, off = G.O(n.segs[s.parent].main.CFrame:PointToObjectSpace(stumpAt)) })
end

function G.decide(n, dist)
    if G.blind(n) then
        local real = G.V(n.pos.X - G.P.pos.X, 0, n.pos.Z - G.P.pos.Z).Magnitude
        if real < 2.5 then return "attack" end
        if G.rand(0, 1) < 0.08 or not n.wanderDir then
            local w = G.V(G.rand(-1, 1), 0, G.rand(-1, 1))
            n.wanderDir = w.Magnitude > 0.1 and w.Unit or G.V(1, 0, 0)
        end
        return "wander"
    end
    local arm = G.canSwing(n) or G.canFist(n)
    local attackers = 0
    for _, o in ipairs(G.npcs) do
        if o ~= n and (o.action == "windup" or o.action == "strike") then attackers += 1 end
    end
    local toNpc = G.V(n.pos.X - G.P.pos.X, 0, n.pos.Z - G.P.pos.Z)
    local watched = toNpc.Magnitude > 0.1 and G.flatLook():Dot(toNpc.Unit) > 0.7
    local punish = os.clock() < G.P.cooldown
    local gun = G.P.weapon == 3
    local w = {}
    w.approach = dist > 5.5 and (0.5 + n.hate * 1.2 + n.aggro) * (1 - n.fear * 0.7) or 0
    w.attack = (arm and dist <= 8 and attackers < 2)
        and math.max(0.1, 1.6 + n.aggro * 1.5 + n.hate - n.pain - n.fear * 0.5 + (punish and n.skill * 2 or 0) + (not watched and n.skill * 1.5 or 0)) or 0
    w.flank = (watched and dist < 14 and dist > 4) and n.skill * (attackers > 0 and 2 or 0.9) or 0
    w.zigzag = (gun and dist > 7) and 1 + n.skill * 3 or 0
    w.block = (arm and dist < 9) and 0.2 + (os.clock() - (G.P.lastSwing or -9) < 1.2 and n.skill or 0) or 0
    w.circle = 0.25 + (attackers >= 2 and 1 or 0)
    w.retreat = dist < 9 and n.fear * 1.4 + n.pain * 0.5 or 0
    w.flee = math.max(0, n.fear - n.brave * 0.7) * 3
    w.cower = dist < 12 and math.max(0, n.fear - 0.55) * (1 - n.brave) * 6 or 0
    w.clutch = n.bleed > 0.6 and n.pain * 1.2 or 0
    if G.lostLeg(n) or (not G.canSwing(n) and not G.canFist(n)) then
        w.flee = 12
        w.attack, w.approach, w.block, w.flank, w.circle = 0, 0, 0, 0, 0
    end
    local total = 0
    for _, v in pairs(w) do total += v end
    local roll = G.rand(0, total)
    for name, v in pairs(w) do
        roll -= v
        if roll <= 0 and v > 0 then return name end
    end
    return "circle"
end

function G.npcStrike(n)
    local to = G.V(n.pos.X - G.P.pos.X, 0, n.pos.Z - G.P.pos.Z)
    local forward = G.V(-math.sin(n.yaw), 0, -math.cos(n.yaw))
    if to.Magnitude > 7 or G.P.dead or G.P.slideT > 0 then return end
    if to.Magnitude > 0.5 and forward:Dot(-to.Unit) < 0.5 then return end
    if G.P.crouch and not n.low then return end
    if G.blind(n) and G.rand(0, 1) < 0.6 then return end
    local facing = to.Magnitude < 0.5 or to.Unit:Dot(G.flatLook()) > 0.2
    local spark = G.P.pos + G.V(0, 4.3, 0) + G.flatLook() * 2
    if facing and os.clock() - G.P.blockStart < 0.3 then
        n.action, n.actionT = "stunned", 1.3
        G.P.stamina = G.CFG.stamina
        G.sparks(spark, G.C.gold, 22)
        G.sfx("parry")
        G.message("PARRY!", G.C.gold, 0.7, 0.011)
    elseif facing and G.P.blockHeld and n.kick then
        G.P.blockHeld = false
        G.P.stamina = math.max(0, G.P.stamina - 35)
        G.sfx("thud")
        G.hurtPlayer(6)
        G.message("GUARD BROKEN", G.C.hp, 0.8, 0.01)
    elseif facing and G.P.blockHeld and G.spend(18) then
        G.sparks(spark, G.C.steel, 10)
        G.sfx("clang")
        G.hurtPlayer(2)
    else
        local hit = G.hurtPlayer(G.CFG.npcDamage * (1 + n.hate * 0.4) * (n.weaponType == "hammer" and 1.5 or (n.weaponType == "fist" and 0.5 or 1)))
        if hit then G.playerWound(n) end
    end
end

function G.knockOut(n, seconds)
    if n.state == "dead" then return end
    n.state, n.downT, n.koTime, n.grabbed = "faint", 0, seconds, false
    G.ragdoll(n)
    G.message("KNOCKED OUT", G.C.white, 1, 0.012)
end

function G.emotion(n)
    if n.state == "dead" then return "DEAD", G.C.white end
    if n.state == "faint" then return "FAINT", G.C.white end
    if G.blind(n) then return "BLIND", G.C.white end
    if n.pain > 0.5 then return "PAIN", G.C.hp end
    if n.fear > 0.4 and n.fear >= n.hate * 0.8 then return "FEAR", Color3.fromRGB(150, 170, 255) end
    if n.hate > 0.45 then return "HATE", Color3.fromRGB(255, 120, 40) end
    return "CALM", G.C.st
end

function G.scaleAbout(n, cf)
    local p = n.pos + (cf.Position - n.pos) * (n.s or 1)
    return CFrame.new(p) * cf.Rotation
end

function G.animateNPC(n, dt)
    local goal = G.POSES.stand
    if G.lostLeg(n) then goal = G.POSES.crawl
    elseif n.grabbed then goal = G.POSES.held
    elseif n.action == "windup" then goal = G.POSES.windup
    elseif n.action == "strike" then goal = G.POSES.strike
    elseif G.blind(n) then goal = G.POSES.blind
    elseif n.action == "block" then goal = G.POSES.block
    elseif n.action == "cower" then goal = G.POSES.cower
    elseif n.action == "clutch" then goal = G.POSES.clutch
    elseif n.action == "attack" or n.action == "circle" or n.action == "approach" or n.action == "flank"
        or n.action == "zigzag" or n.action == "dodge" then goal = G.POSES.ready
    end
    if n.low and (n.action == "windup" or n.action == "strike") then goal = G.POSES.low end
    local k = 1 - math.exp(-(n.action == "strike" and 30 or 10) * dt)
    local p = n.pose
    for _, key in ipairs(G.POSE_KEYS) do p[key] += (goal[key] - p[key]) * k end

    local amt = math.clamp(n.move, 0, 1)
    n.phase += dt * (3 + 7 * amt + (n.grabbed and 8 or 0))
    local s, c = math.sin(n.phase), math.cos(n.phase)
    local shiver = n.fear > 0.5 and math.sin(os.clock() * 40) * 0.035 * n.fear or 0
    local flinch = n.flinch * 0.6
    local breathe = math.sin(os.clock() * (n.bpm / 30)) * 0.025
    local kick = n.grabbed and s * 0.45 or 0

    local J = {}
    local base = G.O(n.pos) * CFrame.Angles(0, n.yaw, 0)
    J.pelvis = base * G.O(shiver, p.hips + math.abs(s) * 0.15 * amt, 0)
    J.chest = J.pelvis * G.O(0, 0.4, 0) * CFrame.Angles(p.tp + flinch + breathe, p.ty, shiver)
    J.head = J.chest * G.O(0, 1.6, 0) * CFrame.Angles(p.hp - flinch * 0.5, -p.ty * 0.6, n.state == "alive" and shiver or 0)
    J.uaR = J.chest * G.O(1.2, 1.35, 0) * CFrame.Angles(p.rx + kick, 0, p.rz)
    J.faR = J.uaR * G.O(0, -1.15, 0) * CFrame.Angles(p.re, 0, 0)
    J.uaL = J.chest * G.O(-1.2, 1.35, 0) * CFrame.Angles(p.lx - kick, 0, p.lz)
    J.faL = J.uaL * G.O(0, -1.15, 0) * CFrame.Angles(p.le, 0, 0)
    J.thR = J.pelvis * G.O(0.45, -0.4, 0) * CFrame.Angles(p.th + s * 0.7 * amt + kick, 0, 0.04)
    J.thL = J.pelvis * G.O(-0.45, -0.4, 0) * CFrame.Angles(p.th - s * 0.7 * amt - kick, 0, -0.04)
    J.shR = J.thR * G.O(0, -1.3, 0) * CFrame.Angles(p.sh - math.max(0, c) * amt, 0, 0)
    J.shL = J.thL * G.O(0, -1.3, 0) * CFrame.Angles(p.sh - math.max(0, -c) * amt, 0, 0)

    n.blend = math.min(1, n.blend + dt * 1.4)
    for name, seg in pairs(n.segs) do
        if n.ragdoll or seg.detached or not J[name] then
            n.cfs[name] = seg.main.CFrame
        else
            local target = G.scaleAbout(n, J[name] * G.O(seg.center))
            if n.blend < 1 and n.from and n.from[name] then target = n.from[name]:Lerp(target, n.blend) end
            n.cfs[name] = target
            G.queueMove(seg.main, target)
        end
    end
end

function G.placeDetails(n, xray)

    local fear, hate, pain = n.fear, n.hate, n.pain
    local tilt = math.clamp(hate * 0.5 - fear * 0.45 - pain * 0.3, -0.45, 0.45)
    local shut = n.state ~= "alive"
    for side, dir in pairs({ R = 1, L = -1 }) do
        n.brows[side].off = G.O(0.26 * dir, 0.27 + fear * 0.08, -0.6) * CFrame.Angles(0, 0, tilt * dir)
        local alive = (side == "R" and n.eyeR) or (side == "L" and n.eyeL)
        local pupil = n.pupils[side]
        pupil.p.Color = alive and G.C.black or G.C.blood
        pupil.p.Size = alive and G.V(0.11 - fear * 0.04, shut and 0.03 or 0.13, 0.05) or G.V(0.3, 0.22, 0.07)
    end
    local open = n.state == "alive" and math.max(pain, fear * 0.7) or 0.15
    n.mouth.p.Size = G.V(0.42 - open * 0.1, 0.07 + open * 0.28, 0.05)

    for _, e in ipairs(n.extras) do
        G.queueMove(e.p, n.cfs[e.seg] * e.off)
        if e.tag == "cloth" then e.p.Transparency = xray and 0.8 or 0 end
    end
    for _, s in pairs(n.segs) do
        if not s.hidden then s.main.Transparency = xray and 0.75 or 0 end
    end
    for _, o in ipairs(n.organs) do
        local shown = n.exposed and n.exposed[o.name]
        o.p.Transparency = ((xray or shown) and not o.gone) and 0 or 1
        if n.skullOpen and o.name == "brain" and not o.gone then
            local sc = n.s or 1
            o.p.Transparency = 0
            o.p.Size = G.V(0.9, 0.42, 0.9) * sc
            G.queueMove(o.p, n.cfs.head * G.O(0, 0.72 * sc, 0.05 * sc))
        elseif xray or shown then G.queueMove(o.p, n.cfs[o.seg] * o.off) end
    end
    local swell = 1 + 0.25 * math.max(0, 1 - n.beat * 6)
    n.heart.p.Size = n.heart.size * (n.bpm > 0 and swell or 1)
end

function G.updateNPC(n, dt, xray, listen)
    n.t += dt
    n.move = 0
    n.pain = math.max(0, n.pain - dt * 0.16)
    n.flinch = math.max(0, n.flinch - dt * 3)

    if n.state ~= "dead" then
        local drain = n.bleed + n.stumps * 0.6
        n.blood = math.max(0, n.blood - drain * dt)
        n.bleed = math.max(0, n.bleed - dt * 0.09)
        if n.blood < 18 then G.killNPC(n, "BLOOD LOSS")
        elseif n.blood < 45 and n.state == "alive" then
            G.knockOut(n, 7)
        end
    end

    if n.ragdoll and n.state == "alive" and not n.segs.head.detached and not (G.P.held and G.P.held.npc == n) then
        local v = n.segs.head.main.AssemblyLinearVelocity.Magnitude
        if n.headSpeed and n.headSpeed - v > 45 then
            n.blood = math.max(19, n.blood - 8)
            G.knockOut(n, 9)
        end
        n.headSpeed = v
    else
        n.headSpeed = nil
    end
    if n.ragdoll and n.state == "alive" and not n.segs.chest.detached and not (G.P.held and G.P.held.npc == n) then
        local ch = n.segs.chest.main
        local sp = ch.AssemblyLinearVelocity.Magnitude
        if n.prevSpeed and n.prevSpeed - sp > 60 then
            n.blood = math.max(19, n.blood - (n.prevSpeed - sp) * 0.06)
            n.pain = math.min(1, n.pain + 0.35)
            n.bleed += 0.6
            G.sfx("impact")
            G.sfx("crack")
            G.bloodBurst(ch.Position, G.V(0, 1, 0), 12, 8)
            G.P.shake = math.max(G.P.shake, 0.4)
        end
        n.prevSpeed = sp
    else
        n.prevSpeed = nil
    end
    if n.ragdoll and n.state == "alive" then
        n.segPrev = n.segPrev or {}
        for name, sg in pairs(n.segs) do
            if not sg.detached and not sg.hidden and sg.main.Parent then
                local sp = sg.main.AssemblyLinearVelocity.Magnitude
                local pv = n.segPrev[name]
                if pv and pv - sp > 90 then G.crushSeg(n, name, pv - sp) end
                n.segPrev[name] = sp
            end
        end
    else
        n.segPrev = nil
    end

    local drip = n.state == "dead" and (n.deadT < 5 and 1.5 or 0) or n.bleed + n.stumps
    n.drip = (n.drip or 0) + dt * math.min(14, drip * 4)
    while n.drip > 1 and #n.wounds > 0 do
        n.drip -= 1
        local w = n.wounds[G.rng:NextInteger(1, #n.wounds)]
        if n.cfs[w.seg] then
            G.addDrop(n.cfs[w.seg] * w.off.Position, G.V(G.rand(-2, 2), G.rand(0, 6), G.rand(-2, 2)), G.C.blood, false)
        end
    end

    if n.state == "alive" then
        n.bpm = 72 + n.fear * 85 + n.pain * 40 + n.hate * 20 + (100 - n.blood) * 0.7
    elseif n.state == "faint" then
        n.bpm = 40 + n.blood * 0.4
    end
    if n.bpm > 0 then
        n.beat += dt
        if n.beat > 60 / n.bpm then
            n.beat = 0
            if listen then G.sfx("beat") end
        end
    end

    local to = G.V(G.P.pos.X - n.pos.X, 0, G.P.pos.Z - n.pos.Z)
    local dist = to.Magnitude
    local dir = dist > 0.01 and to / dist or G.V(0, 0, 1)

    if n.state == "dead" then
        n.deadT += dt
    elseif n.state == "faint" then
        n.downT += dt
        local p = n.segs.pelvis.main.Position
        n.pos = G.V(p.X, p.Y, p.Z)
        if n.downT > n.koTime and n.blood > 30 and n.bleed + n.stumps * 0.6 < 0.7 then
            n.state = "alive"
            n.blood = math.max(n.blood, 46)
            n.fear = math.min(1, n.fear + 0.3)
            G.getUp(n)
        end
    elseif n.ragdoll then
        n.downT -= dt
        local p = n.segs.pelvis.main.Position
        n.pos = G.V(p.X, p.Y, p.Z)
        if n.downT <= 0 then G.getUp(n) end
    elseif n.grabbed then
        local hold = G.P.pos + G.flatLook() * 3.1
        n.pos = n.pos:Lerp(hold, 1 - math.exp(-16 * dt))
        n.yaw = -G.yaw + math.pi
        n.fear = math.min(1, n.fear + dt * 0.12 * (1.2 - n.brave))
        n.hate = math.min(1, n.hate + dt * 0.08 * n.brave)
        n.actionT -= dt
        if n.actionT <= 0 and not G.GOD.noAI then
            n.actionT = G.rand(0.8, 1.6)
            if n.hate > n.fear and G.canSwing(n) then G.hurtPlayer(5) end
            if G.rand(0, 1) < n.brave * 0.25 and n.pain < 0.6 then
                n.grabbed = false
                n.action, n.actionT = "retreat", 1
                G.message("BROKE FREE", G.C.white, 0.8, 0.01)
            end
        end
    elseif n.blend >= 0.8 and G.GOD.noAI then
        n.action, n.actionT, n.low = "idle", 0.3, false
    elseif n.blend >= 0.8 then
        local seen = not G.blind(n)
        if not seen then
            if G.P.vel.Magnitude > 14 or os.clock() - (G.P.lastSwing or -9) < 0.3 then n.noise = G.P.pos end
            to = G.V(n.noise.X - n.pos.X, 0, n.noise.Z - n.pos.Z)
            dir = to.Magnitude > 0.5 and to.Unit or G.V(math.sin(n.t), 0, math.cos(n.t))
        end
        n.actionT -= dt
        if n.action == "windup" then

            if G.P.blockHeld and not n.feinted and n.actionT > 0.15 and G.rand(0, 1) < n.skill * dt * 4 then
                n.feinted = true
                n.action, n.actionT = "flank", G.rand(0.25, 0.45)
            elseif n.actionT <= 0 then
                n.action, n.actionT, n.struck = "strike", 0.35, false
                n.kick = G.P.blockHeld and G.rand(0, 1) < n.skill * 0.6
            end
        elseif n.action == "strike" then
            if not n.struck and n.actionT < 0.26 then
                n.struck = true
                G.npcStrike(n)
            end
            if n.action == "strike" and n.actionT <= 0 then
                n.low, n.feinted = false, false
                n.action, n.actionT = G.rand(0, 1) < n.skill and "retreat" or "circle", G.rand(0.1, 0.35)
            end
        elseif n.actionT <= 0 then
            n.action = G.decide(n, seen and dist or math.max(to.Magnitude, G.rand(3, 9)))
            n.actionT = G.rand(0.2, 0.6)
            n.side = G.rand(0, 1) < 0.5 and -1 or 1
        end

        local speed = G.lostLeg(n) and 3 or (n.lung and 7 or 10 + n.skill * 4)
        local step = Vector3.zero
        local side = G.V(-dir.Z, 0, dir.X) * n.side
        local a = n.action
        if a == "approach" then step = dir * speed
        elseif a == "circle" then step = side * speed * 0.45 + dir * (dist > 9 and speed * 0.4 or 0)
        elseif a == "flank" then

            local goal = G.P.pos - G.flatLook() * 5
            local path = G.V(goal.X - n.pos.X, 0, goal.Z - n.pos.Z) + side * 4
            step = path.Magnitude > 1 and path.Unit * speed * 1.1 or Vector3.zero
        elseif a == "zigzag" then
            step = (dir + side * (math.sin(n.t * 7) > 0 and 1.3 or -1.3)).Unit * speed * 1.2
        elseif a == "dodge" then
            step = (n.dodge or side) * (n.actionT > 0.05 and 28 or 8)
        elseif a == "wander" then step = (n.wanderDir or side) * speed * 0.7
        elseif a == "retreat" then step = -dir * speed * 0.7
        elseif a == "flee" then step = (-dir + side * 0.6).Unit * speed * 1.25
        elseif a == "attack" then
            step = dir * speed * 1.15
            if dist < 5.6 then
                n.action, n.actionT = "windup", math.max(0.18, 0.45 - n.skill * 0.25)
                n.low = G.P.crouch and G.rand(0, 1) < n.skill + 0.2
                G.sfx("warn")
            end
        end
        if G.lostLeg(n) and a == "attack" then n.fear = math.min(1, n.fear + dt * 0.1) end
        n.pos += step * dt
        n.move = step.Magnitude / 11

        local face = (a == "flee" and step.Magnitude > 0) and step.Unit or dir
        local want = math.atan2(-face.X, -face.Z)
        local diff = (want - n.yaw + math.pi) % (2 * math.pi) - math.pi
        n.yaw += diff * math.min(1, dt * (a == "strike" and 2 or 8))
    end

    if not n.ragdoll then
        for _, o in ipairs(G.npcs) do
            if o ~= n and not o.ragdoll then
                local apart = G.V(n.pos.X - o.pos.X, 0, n.pos.Z - o.pos.Z)
                local m = apart.Magnitude
                if m < 3 and m > 0.01 then n.pos += apart / m * (3 - m) * 0.5 end
            end
        end
    end
    local H = G.CFG.half - 2
    local nx, nz = math.clamp(n.pos.X, G.ORIGIN.X - H, G.ORIGIN.X + H), math.clamp(n.pos.Z, G.ORIGIN.Z - H, G.ORIGIN.Z + H)
    n.pos = G.V(nx, G.EXTRA.floorY(nx, n.pos.Y, nz), nz)
    G.animateNPC(n, dt)
    G.placeDetails(n, xray)
end

function G.startRound(round)
    G.GOD.round = round
    for i = #G.npcs, 1, -1 do G.removeNPC(G.npcs[i]) end
    G.P.held, G.P.drag, G.P.roundT = nil, nil, 0
    for _ = 1, G.GOD.limit do G.animateNPC(G.spawnNPC(), 0) end
    G.message("ROUND " .. round, G.C.gold, 1.4)
end

function G.setTimeStop(on, discard)
    if (G.P.timeStop or false) == on then return end
    G.P.timeStop = on
    if G.P.fx then G.P.fx.Enabled = on end
    if on then
        G.P.frozen, G.P.queue = {}, {}
        for _, d in ipairs(G.root:GetDescendants()) do
            if d:IsA("BasePart") and not d.Anchored then
                table.insert(G.P.frozen, { d, d.AssemblyLinearVelocity, d.AssemblyAngularVelocity })
                d.Anchored = true
            end
        end
        G.message("TIME STOP", G.C.white, 0.8, 0.012)
    else
        for _, f in ipairs(G.P.frozen) do
            if f[1].Parent then
                f[1].Anchored = false
                f[1].AssemblyLinearVelocity, f[1].AssemblyAngularVelocity = f[2], f[3]
            end
        end
        local queue = G.P.queue
        G.P.frozen, G.P.queue = {}, {}
        for _, q in ipairs(queue) do
            q.marker:Destroy()
            if not discard then q.run() end
        end
    end
end

G.resetGame = function()
    G.epoch += 1
    G.yaw, G.pitch = 0, 0
    G.P.pos = G.ORIGIN + G.V(0, 0, 10)
    G.P.vel = Vector3.zero
    G.P.hp, G.P.stamina, G.P.regenAt = G.CFG.hp, G.CFG.stamina, 0
    G.P.dashT, G.P.slideT, G.P.inv, G.P.dashDir, G.P.slideDir = 0, 0, 0, G.V(0, 0, -1), G.V(0, 0, -1)
    G.P.blockHeld, G.P.blockStart, G.P.punchT, G.P.lastSwing = false, -9, nil, -9
    G.P.eye, G.P.bob, G.P.bobAmt, G.P.shake, G.P.roll, G.P.swayX, G.P.swayY = G.CFG.eye, 0, 0, 0, 0, 0, 0
    G.P.dead, G.P.anim, G.P.swipe, G.P.stare, G.P.cooldown = false, nil, nil, 0, 0
    G.setTimeStop(false, true)
    G.P.slots = G.P.slots or { 7, 1, 8, 3, 4 }
    G.P.slot = G.P.slot or 1
    G.P.weapon, G.P.ammo = G.P.slots[G.P.slot], 6
    G.P.crouch = false
    G.resetLimbs()
    if G.P.lock == nil then G.P.lock = G.touch end
    G.startRound(1)
end

do

G.WEAPONS = {
    { name = "KATANA",  reach = 9,  cost = 8,  cd = 0.3 },
    { name = "SPEAR",   reach = 13, cost = 9,  cd = 0.4 },
    { name = "SHOTGUN", reach = 60, cost = 0,  cd = 0.8 },
    { name = "HAMMER",  reach = 8,  cost = 18, cd = 0.75 },
    { name = "GRAVITY", reach = 60, cost = 0,  cd = 0.35 },
    { name = "NPC GUN", reach = 80, cost = 0,  cd = 0.5 },
}

local function rayBox(origin, dir, cf, size)
    local o, d = cf:PointToObjectSpace(origin), cf:VectorToObjectSpace(dir)
    local tmin, tmax = 0, math.huge
    local os_, ds, hs = { o.X, o.Y, o.Z }, { d.X, d.Y, d.Z }, { size.X / 2, size.Y / 2, size.Z / 2 }
    for i = 1, 3 do
        if math.abs(ds[i]) < 1e-7 then
            if math.abs(os_[i]) > hs[i] then return nil end
        else
            local a, b = (-hs[i] - os_[i]) / ds[i], (hs[i] - os_[i]) / ds[i]
            if a > b then a, b = b, a end
            tmin, tmax = math.max(tmin, a), math.min(tmax, b)
            if tmin > tmax then return nil end
        end
    end
    return tmin
end

G.trace = function(n, ray, reach)
    local best, bestT = nil, reach
    for name, s in pairs(n.segs) do
        if not s.detached and not s.hidden and n.cfs[name] then
            local t = rayBox(ray.Origin, ray.Direction, n.cfs[name], s.main.Size)
            if t and t < bestT then best, bestT = name, t end
        end
    end
    local organs = {}
    if best then
        for _, o in ipairs(n.organs) do
            if not o.visual and not o.gone and not n.segs[o.seg].detached then
                local t = rayBox(ray.Origin, ray.Direction, n.cfs[o.seg] * o.off, o.size)
                if t and t < reach and t < bestT + 1.6 then organs[o.name] = true end
            end
        end
    end
    return best, ray.Origin + ray.Direction * bestT, organs
end

local function addWound(n, seg, point, along, length, laser)
    if #n.wounds > 40 then return end
    local cf = n.cfs[seg]
    local off = cf:ToObjectSpace(CFrame.lookAt(point, point + along))
    local e = G.addExtra(n, seg, G.V(0.09, 0.09, length), off, laser and Color3.fromRGB(255, 40, 20) or Color3.fromRGB(110, 0, 8), laser and G.NEON or nil, "wound")
    G.queueMove(e.p, cf * off)
    table.insert(n.wounds, { seg = seg, off = off })
end

local function hurtNPC(n, pain)
    local now = os.clock()
    if now > (G.P.comboT or 0) then G.P.combo = 0 end
    G.P.combo = (G.P.combo or 0) + 1
    G.P.comboT = now + 2.5
    n.pain = math.min(1, n.pain + pain)
    n.hate = math.min(1, n.hate + 0.14 + n.brave * 0.1)
    n.fear = math.min(1, n.fear + pain * 0.35 * (1.15 - n.brave) + (n.blood < 70 and 0.08 or 0))
    n.flinch = 1
    if n.action ~= "stunned" and not n.grabbed then n.actionT = math.min(n.actionT, G.rand(0.15, 0.4)) end
    if n.action == "windup" and pain > 0.4 then n.action, n.actionT = "clutch", 0.6 end
    if n.action == "idle" or n.action == "block" then n.actionT = 0.2 end
end

local function loseEye(n, which)
    if which == "eyeR" and n.eyeR then n.eyeR = false
    elseif which == "eyeL" and n.eyeL then n.eyeL = false
    else return end
    n.pain, n.bleed = 1, n.bleed + 0.6
    G.message(G.blind(n) and "BLINDED" or "EYE HIT", G.C.hp, 1, 0.012)
end

local function organDamage(n, organs, deep)
    if organs.eyeR then loseEye(n, "eyeR") end
    if organs.eyeL then loseEye(n, "eyeL") end
    if organs.gut then n.bleed += 1.2; n.pain = math.min(1, n.pain + 0.4) end
    if not deep then return end
    if organs.brain then G.killNPC(n, "BRAIN") end
    if organs.heart then G.killNPC(n, "HEART") end
    if organs.lungR or organs.lungL then
        n.lung = true
        n.bleed += 2
        n.pain = 1
    end
end

local function canBlock(n, weapon)
    if n.state ~= "alive" or n.ragdoll or n.grabbed or n.action ~= "block" or not G.canSwing(n) then return false end
    local forward = G.V(-math.sin(n.yaw), 0, -math.cos(n.yaw))
    local to = G.V(G.P.pos.X - n.pos.X, 0, G.P.pos.Z - n.pos.Z)
    return to.Magnitude > 0.1 and forward:Dot(to.Unit) > 0.4 and weapon <= 4
end

local function headOff(n, dir)
    G.sever(n, "head", dir)
    G.killNPC(n, "HEAD OFF")
end

local function destroyHead(n)
    local head = n.segs.head
    head.hidden = true
    head.main.Transparency = 1
    head.main.CanCollide = false
    for i = #n.extras, 1, -1 do
        if n.extras[i].seg == "head" then
            n.extras[i].p:Destroy()
            table.remove(n.extras, i)
        end
    end
    for _, o in ipairs(n.organs) do
        if o.seg == "head" then o.gone = true end
    end
    n.pupils, n.brows = { R = { p = G.part(n.folder, G.V(0.1, 0.1, 0.1), G.HIDDEN, G.C.blood) }, L = { p = G.part(n.folder, G.V(0.1, 0.1, 0.1), G.HIDDEN, G.C.blood) } }, { R = {}, L = {} }
    n.mouth = { p = G.part(n.folder, G.V(0.1, 0.1, 0.1), G.HIDDEN, G.C.blood) }
    G.bloodBurst(head.main.Position, G.V(0, 1, 0), 45, 16)
    G.killNPC(n, "HEAD GONE")
end

local function halfSpace(point, normal)
    local helper = math.abs(normal.Y) < 0.95 and G.V(0, 1, 0) or G.V(1, 0, 0)
    local cutter = Instance.new("Part")
    cutter.Anchored = true
    cutter.Size = G.V(24, 24, 24)
    cutter.CFrame = CFrame.fromMatrix(point + normal * 12, normal:Cross(helper).Unit, normal)
    cutter.Color = G.C.blood
    cutter.Material = Enum.Material.SmoothPlastic
    return cutter
end

local function splitChest(n, point, normal)
    local seg = n.segs.chest
    if seg.split or seg.detached then return end
    seg.split = true
    local source = seg.main
    local then_ = source.CFrame
    task.spawn(function()
        local halves = {}
        for i, side in ipairs({ -1, 1 }) do
            local ok, result = pcall(function()
                return G.GeometryService:SubtractAsync(source, { halfSpace(point, normal * side) }, { SplitApart = false })
            end)
            if ok and result and result[1] then halves[i] = result[1] end
        end
        if not (G.running and n.folder.Parent and source.Parent and halves[1] and halves[2]) then return end
        local now = source.CFrame
        for _, h in ipairs(halves) do
            pcall(function() h.UsePartColor = false end)
            h.CFrame = now * then_:ToObjectSpace(h.CFrame)
            h.Anchored, h.CanCollide, h.CanQuery, h.CanTouch = false, true, false, false
            h.Parent = n.folder
        end
        local upper, lower = halves[1], halves[2]
        if lower.Position.Y > upper.Position.Y then upper, lower = lower, upper end

        local oldLocal = {}
        for name, s in pairs(n.segs) do
            if s.parent == "chest" and s.link then
                oldLocal[name] = true
                G.breakJoint(s)
            end
        end
        local waist = source.CFrame:PointToWorldSpace(seg.jointLocal)
        G.breakJoint(seg)
        seg.main = upper
        seg.parent = nil
        for name in pairs(oldLocal) do G.makeJoint(n, name) end
        n.segs.waist = { name = "waist", parent = "pelvis", center = Vector3.zero, main = lower, jointLocal = lower.CFrame:PointToObjectSpace(waist) }
        G.makeJoint(n, "waist")
        for _, e in ipairs(n.extras) do
            if e.seg == "chest" then e.off = upper.CFrame:ToObjectSpace(now * e.off) end
        end
        for _, o in ipairs(n.organs) do
            if o.seg == "chest" then o.gone = true end
        end
        for _, w in ipairs(n.wounds) do
            if w.seg == "chest" then w.off = upper.CFrame:ToObjectSpace(now * w.off) end
        end
        source:Destroy()
        upper.AssemblyLinearVelocity = G.flatLook() * 10 + G.V(0, 16, 0)
        G.bloodBurst(point, G.flatLook(), 45, 15)
    end)
end

G.screenRay = function(x, y)
    return G.camera:ViewportPointToRay(x, y)
end

local function blocked(n, point)
    G.sparks(point, Color3.fromRGB(255, 220, 110), 16)
    G.sfx("clang")
    G.P.shake = 0.4
    n.actionT = 0.25
    n.hate = math.min(1, n.hate + 0.05)
end

local function sliceOne(n, a, b, weapon)
    local info = G.WEAPONS[weapon]
    local height = G.camera.ViewportSize.Y
    local strong = (b - a).Magnitude > height * 0.22
    local world = (G.screenRay(b.X, b.Y).Direction - G.screenRay(a.X, a.Y).Direction)
    world = world.Magnitude > 0.001 and world.Unit or G.camera.CFrame.RightVector

    local hits, organs, neck, neckPoint = {}, {}, 0, nil
    for i = 0, 28 do
        local at2 = a:Lerp(b, i / 28)
        local seg, point, found = G.trace(n, G.screenRay(at2.X, at2.Y), info.reach)
        if seg then
            local h = hits[seg]
            if not h then h = { count = 0, sum = Vector3.zero }; hits[seg] = h end
            h.count += 1
            h.sum += point
            for k in pairs(found) do organs[k] = true end
            local rel = n.cfs[seg]:PointToObjectSpace(point)
            if (seg == "head" and rel.Y < -0.28) or (seg == "chest" and rel.Y > 0.6 and math.abs(rel.X) < 0.55) then
                neck += 1
                neckPoint = point
            end
        end
    end
    if not next(hits) then return end
    for _, h in pairs(hits) do h.point = h.sum / h.count end
    local _, first = next(hits)
    if canBlock(n, weapon) then blocked(n, first.point) return end

    G.sfx("kill")
    hurtNPC(n, strong and 0.5 or 0.3)
    for seg, h in pairs(hits) do
        addWound(n, seg, h.point, world, math.clamp(h.count * 0.12, 0.25, 1.4), weapon == 8)
        G.bloodBurst(h.point, world, strong and 10 or 5, 9)
        n.bleed += (weapon == 1 and 0.7 or 0.45) * (strong and 1.4 or 1)
    end
    organDamage(n, organs, false)

    if (weapon == 1 or weapon == 8) and strong then
        if hits.head then n.headCut = (n.headCut or 0) + 1 end
        if hits.chest or hits.pelvis then n.bellyCut = (n.bellyCut or 0) + 1 end
        if organs.heart and n.exposed and n.exposed.heart and n.heart and not n.heart.gone then
            G.looseOrgan(n, n.heart, world * 30)
        end
        G.applyCuts(n)
        if neck >= 3 and neckPoint then
            headOff(n, world)
            return
        end
        if weapon == 8 then
            for _, name in ipairs({ "faR", "faL", "shR", "shL", "uaR", "uaL", "thR", "thL" }) do
                if hits[name] and hits[name].count >= 2 and not n.segs[name].detached then
                    G.sever(n, name, world)
                end
            end
        end
        local limb, most = nil, 2
        for _, name in ipairs({ "faR", "faL", "shR", "shL", "uaR", "uaL", "thR", "thL" }) do
            if hits[name] and hits[name].count > most then limb, most = name, hits[name].count end
        end
        if limb and not n.segs[limb].detached then
            G.sever(n, limb, world)
            G.message("LIMB OFF", G.C.hp, 0.9, 0.012)
        end
        if (n.state == "dead" or weapon == 8) and hits.chest and hits.chest.count >= (weapon == 8 and 2 or 4) then
            local normal = world:Cross(G.camera.CFrame.LookVector).Unit
            splitChest(n, hits.chest.point, normal)
        end
    end
end

local function nearest(ray, reach)
    local bn, bs, bp, bo, bd = nil, nil, nil, nil, reach
    for _, n in ipairs(G.npcs) do
        local seg, point, organs = G.trace(n, ray, reach)
        if seg then
            local d = (point - ray.Origin).Magnitude
            if d < bd then bn, bs, bp, bo, bd = n, seg, point, organs, d end
        end
    end
    return bn, bs, bp, bo
end

G.stabHit = function(at2, weapon)
    local n, seg, point, organs = nearest(G.screenRay(at2.X, at2.Y), G.WEAPONS[weapon].reach)
    if not n then return end
    if canBlock(n, weapon) then blocked(n, point) return end
    local dir = G.camera.CFrame.LookVector
    G.sfx("kill")
    hurtNPC(n, 0.55)
    addWound(n, seg, point, dir, weapon == 2 and 0.4 or 0.28)
    G.bloodBurst(point, -dir, 14, 8)
    n.bleed += weapon == 2 and 2 or 1.4
    organDamage(n, organs, true)
    if weapon == 2 and n.state == "alive" and not n.grabbed then n.pos += G.flatLook() * 1.6 end
    if n.ragdoll then n.segs.chest.main.AssemblyLinearVelocity = dir * 8 end
end

local function shotOne(n)
    local cam = G.camera.CFrame
    local view = G.camera.ViewportSize
    local head, total, organs, nearest, lastSeg = 0, 0, {}, 60, {}
    for _ = 1, 10 do
        local angle, r = G.rand(0, 6.28), G.rand(0, view.Y * 0.055)
        local seg, point, found = G.trace(n, G.screenRay(view.X / 2 + math.cos(angle) * r, view.Y / 2 + math.sin(angle) * r), 60)
        if seg then
            total += 1
            local d = (point - cam.Position).Magnitude
            nearest = math.min(nearest, d)
            if seg == "head" then head += 1 end
            lastSeg[seg] = (lastSeg[seg] or 0) + 1
            for k in pairs(found) do organs[k] = true end
            addWound(n, seg, point, cam.LookVector, 0.16)
            G.bloodBurst(point, cam.LookVector, 3, 14)
        end
    end
    if total == 0 then return end
    hurtNPC(n, 0.2 + total * 0.07)
    n.bleed += total * 0.35
    local close = nearest < 14
    if head >= 4 and close then destroyHead(n) return end
    if head < 2 then organs.brain = nil end
    organDamage(n, organs, close)
    for seg, count in pairs(lastSeg) do
        if count >= 3 and seg ~= "chest" and seg ~= "pelvis" and seg ~= "head" then
            n.broken[seg] = true
            if nearest < 7 then G.sever(n, seg, cam.LookVector) end
        end
    end
    if total >= 4 then
        if n.state == "alive" then n.grabbed, n.downT = false, 1.6 end
        G.ragdoll(n, cam.LookVector * (6 + total * 3) + G.V(0, 10, 0))
    end
end

local function hammerOne(n, at2, dir2)
    local height = G.camera.ViewportSize.Y
    local counts, points, organs = {}, {}, {}
    for i = 0, 8 do
        local a = (i - 1) / 8 * math.pi * 2
        local offset = i == 0 and Vector2.zero or Vector2.new(math.cos(a), math.sin(a)) * height * 0.045
        local seg, point, found = G.trace(n, G.screenRay(at2.X + offset.X, at2.Y + offset.Y), G.WEAPONS[4].reach)
        if seg then
            counts[seg] = (counts[seg] or 0) + 1
            points[seg] = point
            for k in pairs(found) do organs[k] = true end
        end
    end
    local best, most = nil, 0
    for seg, c in pairs(counts) do
        if c > most then best, most = seg, c end
    end
    if not best then return end
    local cam = G.camera.CFrame
    local push = (cam.LookVector + cam:VectorToWorldSpace(G.V(dir2.X, -dir2.Y, 0)) * 0.8).Unit
    if canBlock(n, 4) then blocked(n, points[best]) return end
    G.sfx("thud")
    G.P.shake = 0.6
    hurtNPC(n, 0.7)
    addWound(n, best, points[best], push, 0.5)
    G.bloodBurst(points[best], push, 14, 12)
    if best == "head" then

        if n.state == "faint" and most >= 5 then destroyHead(n) return end
        n.blood = math.max(19, n.blood - 10)
        G.knockOut(n, 10)
    elseif best == "chest" then
        n.lung = true
        n.bleed += 0.8
    elseif best ~= "pelvis" then
        n.broken[best] = true
        G.message("BONE BROKEN", G.C.white, 0.9, 0.01)
        for _, o in ipairs(n.organs) do
            if o.name == "bone_" .. best then o.p.Color = G.C.hp end
        end
    end
    if n.state == "alive" then n.grabbed, n.downT = false, 1.8 end
    G.ragdoll(n, push * 34 + G.V(0, 14, 0))
end

G.toggleGrab = function()
    if G.P.dead or G.P.timeStop then return end
    if not G.canGrab() then return end
    for _, n in ipairs(G.npcs) do
        if n.grabbed then
            n.grabbed = false
            n.downT = 1.3
            G.ragdoll(n, G.flatLook() * 34 + G.V(0, 14, 0))
            return
        end
    end
    if G.tryRipHeart() then return end
    if G.P.drag then G.P.drag = nil return end
    local best, bestD = nil, 6.5
    for _, n in ipairs(G.npcs) do
        local p = n.segs.chest.main.Position
        local to = G.V(p.X - G.P.pos.X, 0, p.Z - G.P.pos.Z)
        if to.Magnitude < bestD and (to.Magnitude < 1 or to.Unit:Dot(G.flatLook()) > 0.5) then
            best, bestD = n, to.Magnitude
        end
    end
    if not best then return end
    if best.state == "alive" and not best.ragdoll then
        best.grabbed, best.action, best.actionT = true, "held", 1.2
        best.fear = math.min(1, best.fear + 0.2 * (1.2 - best.brave))
    else
        G.P.drag = best
    end
end

G.sliceHit = function(a, b, weapon)
    for _, n in ipairs(table.clone(G.npcs)) do sliceOne(n, a, b, weapon) end
end
G.shotHit = function()
    local cam = G.camera.CFrame
    G.sparks(cam * G.V(0.5, -0.45, -2) + cam.LookVector, Color3.fromRGB(255, 200, 90), 8)
    for _, n in ipairs(table.clone(G.npcs)) do shotOne(n) end
end
G.hammerHit = function(at2, dir2)
    for _, n in ipairs(table.clone(G.npcs)) do hammerOne(n, at2, dir2) end
end

G.gravityFire = function(at2)
    local look = G.camera.CFrame.LookVector
    local held = G.P.held
    if held then
        G.P.held = nil
        if held.part.Parent and not held.part.Anchored then
            held.part.AssemblyLinearVelocity = look * 115 + G.V(0, 8, 0)
            if held.npc then
                held.npc.downT = 2.5
                held.npc.segs.pelvis.main.AssemblyLinearVelocity = look * 90
            end
        end
        G.sfx("shot")
        return
    end
    local ray = G.screenRay(at2.X, at2.Y)
    local n, seg = nearest(ray, 60)
    if n then
        n.grabbed, n.downT = false, 1.5
        G.ragdoll(n)
        G.P.held = { npc = n, part = n.segs[seg] and n.segs.chest.main }
    else

        local best, bestT = nil, 60
        for _, d in ipairs(G.root:GetDescendants()) do
            if d:IsA("BasePart") and not d.Anchored and (d:IsDescendantOf(G.enemyF) or d:IsDescendantOf(G.goreF)) then
                local t = rayBox(ray.Origin, ray.Direction, d.CFrame, d.Size + G.V(0.6, 0.6, 0.6))
                if t and t < bestT then best, bestT = d, t end
            end
        end
        if best then G.P.held = { part = best } end
    end
    if G.P.held then G.sfx("parry") end
end

G.summonFire = function(at2)
    if #G.npcs >= 12 then
        G.message("TOO MANY", G.C.hp, 0.8, 0.01)
        return
    end
    local ray = G.screenRay(at2.X, at2.Y)
    local t = ray.Direction.Y < -0.02 and (G.P.pos.Y - ray.Origin.Y) / ray.Direction.Y or 20
    local p = ray.Origin + ray.Direction * math.min(t, 50)
    local H = G.CFG.half - 3
    local n = G.spawnNPC(G.V(math.clamp(p.X, G.ORIGIN.X - H, G.ORIGIN.X + H), G.P.pos.Y, math.clamp(p.Z, G.ORIGIN.Z - H, G.ORIGIN.Z + H)))
    G.animateNPC(n, 0)
    G.sparks(n.pos + G.V(0, 3, 0), G.C.gold, 25)
    G.sfx("parry")
end

G.act = function(run, at2, tilt)
    if not G.P.timeStop then run() return end
    local cf, fov = G.camera.CFrame, G.camera.FieldOfView
    local ray = G.screenRay(at2.X, at2.Y)
    local _, _, point = nearest(ray, 60)
    point = point or ray.Origin + ray.Direction * 7
    local marker = G.part(G.goreF, G.V(2.2, 0.07, 0.07), CFrame.lookAt(point, cf.Position) * CFrame.Angles(0, 0, tilt or 0.6), G.C.white, G.NEON)
    table.insert(G.P.queue, {
        marker = marker,
        run = function()
            local nowCF, nowFov = G.camera.CFrame, G.camera.FieldOfView
            G.camera.CFrame, G.camera.FieldOfView = cf, fov
            run()
            G.camera.CFrame, G.camera.FieldOfView = nowCF, nowFov
        end,
    })
end

G.warnNPC = function()
    if G.P.timeStop or G.GOD.noAI then return end
    for _, n in ipairs(G.npcs) do
        local to = G.V(G.P.pos.X - n.pos.X, 0, G.P.pos.Z - n.pos.Z)
        local busy = n.action == "windup" or n.action == "strike" or n.action == "stunned"
        if n.state == "alive" and not G.blind(n) and not n.ragdoll and not n.grabbed and not busy and to.Magnitude < 12 then
            local sight = ((n.eyeR and n.eyeL) and 1 or 0.4) * (1 - n.pain * 0.6)
            local block = G.canSwing(n) and (0.1 + n.skill * 0.3) * sight or 0
            local dodge = (not G.lostLeg(n)) and n.skill * 0.35 * sight or 0
            local roll = G.rand(0, 1)
            if roll < block then
                n.action, n.actionT = "block", 0.7
            elseif roll < block + dodge and to.Magnitude > 0.5 then
                local side = G.V(-to.Unit.Z, 0, to.Unit.X) * (G.rand(0, 1) < 0.5 and -1 or 1)
                n.action, n.actionT, n.dodge = "dodge", 0.3, (side - to.Unit * 0.5).Unit
            end
        end
    end
end
end

do

local VS = 0.5
local function vmPart(size, color, material)
    return G.part(G.viewF, size * VS, G.HIDDEN, color, material)
end
local function model(list)
    local m = {}
    for _, v in ipairs(list) do
        table.insert(m, { vmPart(v[1], v[3], v[4]), G.O(v[2]) })
    end
    return m
end
local function key(pos, dir) return CFrame.lookAt(pos, pos + dir.Unit) end
local brown = Color3.fromRGB(105, 66, 40)

local MODELS = {
    model({
        { G.V(0.2, 0.22, 1.2), G.V(0, 0, 0.1), G.C.wrap, G.FABRIC },
        { G.V(0.62, 0.62, 0.09), G.V(0, 0, -0.55), G.C.gold, G.METAL },
        { G.V(0.06, 0.24, 3.3), G.V(0, 0, -2.25), G.C.steel, G.METAL },
        { G.V(0.065, 0.07, 3.3), G.V(0, -0.1, -2.25), G.C.white, G.NEON },
        { G.V(0.06, 0.17, 0.45), G.V(0, 0.035, -4.1), G.C.steel, G.METAL },
    }),
    model({
        { G.V(0.16, 0.16, 5.6), G.V(0, 0, -1.4), brown, G.WOOD },
        { G.V(0.26, 0.26, 0.3), G.V(0, 0, -4.3), G.C.gold, G.METAL },
        { G.V(0.08, 0.42, 0.7), G.V(0, 0, -4.8), G.C.steel, G.METAL },
        { G.V(0.06, 0.18, 0.5), G.V(0, 0, -5.35), G.C.steel, G.METAL },
    }),
    model({
        { G.V(0.2, 0.2, 2.6), G.V(-0.11, 0.1, -1.7), G.C.armorDark, G.METAL },
        { G.V(0.2, 0.2, 2.6), G.V(0.11, 0.1, -1.7), G.C.armorDark, G.METAL },
        { G.V(0.48, 0.46, 1.0), G.V(0, 0, -0.2), G.C.black, G.METAL },
        { G.V(0.34, 0.44, 1.1), G.V(0, -0.2, 0.75), brown, G.WOOD },
        { G.V(0.5, 0.34, 0.8), G.V(0, -0.15, -1.5), brown, G.WOOD },
    }),
    model({
        { G.V(0.2, 0.2, 3.6), G.V(0, 0, -1.2), brown, G.WOOD },
        { G.V(1.5, 0.85, 0.85), G.V(0, 0, -3.1), Color3.fromRGB(95, 98, 110), G.METAL },
        { G.V(0.18, 0.95, 0.95), G.V(-0.8, 0, -3.1), G.C.steel, G.METAL },
        { G.V(0.18, 0.95, 0.95), G.V(0.8, 0, -3.1), G.C.steel, G.METAL },
    }),
    model({
        { G.V(0.55, 0.55, 1.3), G.V(0, 0, -0.5), G.C.armorDark, G.METAL },
        { G.V(0.3, 0.3, 0.3), G.V(0, 0, -1.35), Color3.fromRGB(90, 220, 255), G.NEON },
        { G.V(0.1, 0.14, 1.0), G.V(-0.3, 0.1, -1.5), G.C.gold, G.METAL },
        { G.V(0.1, 0.14, 1.0), G.V(0.3, 0.1, -1.5), G.C.gold, G.METAL },
        { G.V(0.14, 0.1, 1.0), G.V(0, -0.3, -1.5), G.C.gold, G.METAL },
    }),
    model({
        { G.V(0.46, 0.5, 1.5), G.V(0, 0, -0.6), G.C.white },
        { G.V(0.3, 0.3, 0.9), G.V(0, 0, -1.7), G.C.black, G.METAL },
        { G.V(0.55, 0.3, 0.5), G.V(0, 0.35, -0.6), G.C.st, G.NEON },
    }),
}
MODELS[8] = model({
    { G.V(0.2, 0.2, 1.2), G.V(0, 0, 0.1), G.C.armorDark, G.METAL },
    { G.V(0.3, 0.3, 0.2), G.V(0, 0, -0.6), G.C.gold, G.METAL },
    { G.V(0.1, 0.12, 3.2), G.V(0, 0, -2.3), Color3.fromRGB(120, 230, 255), G.NEON },
})
local IDLES = {
    key(G.V(1.25, -1.25, -2.3), G.V(-0.35, 0.85, -0.65)),
    key(G.V(1.15, -1.25, -2.1), G.V(-0.18, 0.2, -1)),
    key(G.V(0.95, -1.05, -2.2), G.V(-0.1, 0.05, -1)),
    key(G.V(1.45, -1.55, -2.3), G.V(-0.25, 0.9, -0.4)),
    key(G.V(0.95, -1.05, -2.2), G.V(-0.1, 0.05, -1)),
    key(G.V(0.95, -1.05, -2.2), G.V(-0.1, 0.05, -1)),
}

local hands = {
    { vmPart(G.V(0.4, 0.34, 0.42), G.C.skin), G.O(0.03, -0.02, -0.12) },
    { vmPart(G.V(0.38, 0.32, 0.36), G.C.skin), G.O(-0.02, -0.02, 0.42) },
}
local rightArm = vmPart(G.V(0.42, 0.42, 1.7), G.SHIRT, G.FABRIC)
local fist = {
    { vmPart(G.V(0.55, 0.5, 0.5), G.C.skin), G.O(0, 0, 0) },
    { vmPart(G.V(0.5, 0.18, 0.2), G.C.skin), G.O(0, 0.2, -0.3) },
    { vmPart(G.V(0.16, 0.18, 0.36), G.C.skin), G.O(0.33, -0.08, -0.14) },
}
local leftArm = vmPart(G.V(0.46, 0.46, 1.5), G.SHIRT, G.FABRIC)

local slashTrail
do
    local blade = MODELS[1][3][1]
    local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
    a0.Position, a1.Position = G.V(0, 0, -1.8 * VS), G.V(0, 0, 0.9 * VS)
    a0.Parent, a1.Parent = blade, blade
    slashTrail = Instance.new("Trail")
    slashTrail.Attachment0, slashTrail.Attachment1 = a0, a1
    slashTrail.Color = ColorSequence.new(G.C.white)
    slashTrail.Transparency = NumberSequence.new(0.25, 1)
    slashTrail.LightEmission = 1
    slashTrail.Lifetime = 0.1
    slashTrail.Enabled = false
    slashTrail.Parent = blade
end

local function ready()
    return not G.P.dead and os.clock() >= (G.P.cooldown or 0) and not G.P.blockHeld and G.canAttack()
end

local function startAttack(anim)
    local info = G.WEAPONS[G.P.weapon]
    G.shredLoose(anim.a and anim.a:Lerp(anim.b, 0.5) or anim.at or G.camera.ViewportSize / 2, G.P.weapon == 4 and 2 or 1)
    if not G.spend(info.cost) then return end
    G.P.cooldown = os.clock() + info.cd
    G.P.lastSwing = os.clock()
    anim.t, anim.hit, anim.weapon = 0, false, G.P.weapon
    G.P.anim = anim
    G.warnNPC()
end

G.doSlash = function(a, b)
    if not ready() or G.P.weapon == 3 or (G.P.weapon >= 5 and G.P.weapon ~= 8) then return end
    local d2 = (b - a).Unit
    local d = G.V(d2.X, -d2.Y, 0)
    local heavy = G.P.weapon == 4
    startAttack({
        kind = "slash", a = a, b = b, dir = d2,
        keys = {
            key(G.V(0, -0.6, -2.2) - d * 1.4, -d * 0.9 + G.V(0, 0.2, -0.35)),
            key(G.V(0, -0.65, -2.7), G.V(0, 0.02, -1) + d * 0.02),
            key(G.V(0, -0.75, -2.2) + d * 1.4, d * 0.9 + G.V(0, 0, -0.35)),
        },
        wind = heavy and 0.2 or 0.05, swing = heavy and 0.14 or 0.11,
    })
    G.sfx(G.P.weapon == 8 and "laser" or (heavy and "heavy" or "swing"))
end

G.doStab = function(at2)
    if not ready() then return end
    if G.P.weapon >= 5 and G.P.weapon ~= 7 and G.P.weapon ~= 8 then
        G.P.cooldown = os.clock() + G.WEAPONS[G.P.weapon].cd
        local id = G.P.weapon
        if id == 5 then G.act(function() G.gravityFire(at2) end, at2)
        elseif id == 6 then G.summonFire(at2)
        else G.act(function() G.EXTRA.cast(id, at2) end, at2) end
        return
    end
    if G.P.weapon == 3 then
        if G.P.ammo <= 0 then return end
        startAttack({ kind = "shot" })
        G.P.ammo -= 1
        G.sfx("shot")
        G.P.shake = 0.7
        if G.P.ammo == 0 then
            G.P.cooldown = os.clock() + 1.8
            local mine = G.epoch
            task.delay(1.8, function()
                if mine == G.epoch then G.P.ammo = 6 end
            end)
        end
        return
    end
    if G.P.weapon == 4 then
        local view = G.camera.ViewportSize
        G.doSlash(at2 - Vector2.new(0, view.Y * 0.15), at2 + Vector2.new(0, view.Y * 0.15))
        return
    end
    local ray = G.screenRay(at2.X, at2.Y)
    local target = G.camera.CFrame:VectorToObjectSpace(ray.Direction) * 4.5
    local aim = target.Unit
    startAttack({ kind = "stab", at = at2, back = key(G.V(0.9, -0.9, -1.7), aim), front = key(target - aim * 1.6, aim) })
    G.sfx("swing")
end

G.updateViewmodel = function(dt)
    local cam = G.camera.CFrame
    local k = 1 - math.exp(-12 * dt)
    G.P.swayX *= (1 - k)
    G.P.swayY *= (1 - k)
    local bx = math.sin(G.P.bob) * 0.09 * G.P.bobAmt
    local by = -math.abs(math.cos(G.P.bob)) * 0.09 * G.P.bobAmt + math.sin(os.clock() * 1.8) * 0.02
    local sway = G.O(bx + G.P.swayX, by + G.P.swayY, 0)

    local idle = sway * (IDLES[G.P.weapon] or IDLES[5])
    local rel, swinging = idle, false
    local a = G.P.anim
    if a then
        a.t += dt
        if a.kind == "slash" then
            local w, s = a.wind, a.swing
            if a.t < w then
                rel = idle:Lerp(a.keys[1], a.t / w)
            elseif a.t < w + s then
                local x = (a.t - w) / s
                x = x * x * (3 - 2 * x)
                rel = x < 0.5 and a.keys[1]:Lerp(a.keys[2], x * 2) or a.keys[2]:Lerp(a.keys[3], x * 2 - 1)
                swinging = true
            elseif a.t < w + s + 0.2 then
                rel = a.keys[3]:Lerp(idle, math.clamp((a.t - w - s - 0.05) / 0.15, 0, 1))
            else
                G.P.anim = nil
            end
            if not a.hit and a.t >= w + s * 0.5 then
                a.hit = true
                local mid = a.a:Lerp(a.b, 0.5)
                local tilt = -math.atan2(a.dir.Y, a.dir.X)
                if a.weapon == 4 then G.act(function() G.hammerHit(mid, a.dir) end, mid, tilt)
                else G.act(function() G.sliceHit(a.a, a.b, a.weapon) end, mid, tilt) end
            end
        elseif a.kind == "stab" then
            if a.t < 0.06 then rel = idle:Lerp(a.back, a.t / 0.06)
            elseif a.t < 0.13 then rel = a.back:Lerp(a.front, (a.t - 0.06) / 0.07)
            elseif a.t < 0.32 then rel = a.front:Lerp(idle, math.clamp((a.t - 0.17) / 0.15, 0, 1))
            else G.P.anim = nil end
            if not a.hit and a.t >= 0.11 then
                a.hit = true
                G.act(function() G.stabHit(a.at, a.weapon) end, a.at)
            end
        else
            if not a.hit then
                a.hit = true
                local view = G.camera.ViewportSize
                G.act(G.shotHit, Vector2.new(view.X / 2, view.Y / 2))
            end
            local r = math.max(0, 1 - a.t / 0.35)
            rel = G.O(0, r * 0.2, r * 0.6) * idle * CFrame.Angles(r * 0.35, 0, 0)
            if a.t > 0.35 then G.P.anim = nil end
        end
    elseif G.P.blockHeld then
        rel = sway * key(G.V(1.45, -1.4, -2.3), G.V(-0.2, 1, -0.45))
    end
    slashTrail.Enabled = swinging and G.P.weapon == 1
    G.P.weaponCF = (G.P.anim and rel) or (G.P.weaponCF and G.P.weaponCF:Lerp(rel, 1 - math.exp(-22 * dt))) or rel

    for i = 1, 8 do
        local m = MODELS[i] or {}
        for _, item in ipairs(m) do
            item[1].Transparency = (i == G.P.weapon and G.P.limbs.armR) and 0 or 1
            if i == G.P.weapon then
                local r = G.P.weaponCF * item[2]
                G.queueMove(item[1], cam * (r.Rotation + r.Position * VS))
            end
        end
    end
    local function place(p, r)
        G.queueMove(p, cam * (r.Rotation + r.Position * VS))
    end
    for _, item in ipairs(hands) do place(item[1], G.P.weaponCF * item[2]) end
    local hand = G.P.weaponCF:PointToWorldSpace(G.V(0, -0.05, 0.3))
    local elbow = G.V(2.3, -2.5, -1.5)
    place(rightArm, CFrame.lookAt(elbow:Lerp(hand, 0.5), hand))

    local fistPos, fistRot = G.V(-1.55, -1.5, -2.4), CFrame.Angles(0.35, -0.35, 0.3)
    if G.P.punchT then
        G.P.punchT += dt
        if G.P.punchT > 0.2 then G.P.punchT = nil end
    end
    if G.P.holding then
        fistPos, fistRot = G.V(-0.45, -0.55, -3), CFrame.Angles(0.4, -0.1, -0.3)
    elseif G.P.blockHeld then
        fistPos, fistRot = G.V(-0.75, -0.7, -2.4), CFrame.Angles(1.25, -0.5, 0.2)
    end
    local goal = sway * (G.O(fistPos) * fistRot)
    G.P.fistCF = G.P.fistCF and G.P.fistCF:Lerp(goal, 1 - math.exp(-24 * dt)) or goal
    for _, item in ipairs(fist) do place(item[1], G.P.fistCF * item[2]) end
    local wrist = G.P.fistCF:PointToWorldSpace(G.V(0, 0, 0.35))
    place(leftArm, CFrame.lookAt(G.V(-2.3, -2.5, -1.5):Lerp(wrist, 0.55), wrist))
    local aR, aL = G.P.limbs.armR, G.P.limbs.armL
    rightArm.Transparency = aR and 0 or 1
    for _, item in ipairs(hands) do item[1].Transparency = aR and 0 or 1 end
    leftArm.Transparency = aL and 0 or 1
    for _, item in ipairs(fist) do item[1].Transparency = aL and 0 or 1 end
end

end

pcall(function()
    local playerModule = require(G.lp:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5))
    G.controls = playerModule:GetControls()
    G.controls:Enable()
end)

function G.moveInput()
    local v = Vector3.zero
    if G.controls then
        local ok, mv = pcall(function() return G.controls:GetMoveVector() end)
        if ok and mv then v = mv end
    else
        local x = (G.UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (G.UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
        local z = (G.UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0) - (G.UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0)
        v = G.V(x, 0, z)
    end
    local world = CFrame.Angles(0, -G.yaw, 0):VectorToWorldSpace(G.V(v.X, 0, v.Z))
    if world.Magnitude > 1 then world = world.Unit end
    return world, v.X
end

function G.dash()
    if G.P.dead or G.P.dashT > 0 or G.crawling() or not G.spend(25) then return end
    local m = G.moveInput()
    G.P.dashDir = m.Magnitude > 0.2 and m.Unit or G.flatLook()
    G.P.dashT, G.P.slideT, G.P.inv = 0.16, 0, math.max(G.P.inv, 0.28)
    G.sfx("dash")
end

function G.slide()
    if G.P.dead or G.P.slideT > 0 or G.crawling() or not G.spend(18) then return end
    local m = G.moveInput()
    G.P.slideDir = m.Magnitude > 0.2 and m.Unit or G.flatLook()
    G.P.slideT, G.P.dashT = 0.65, 0
    G.sfx("slide")
end

function G.startBlock()
    if G.P.dead or G.P.blockHeld or not G.canGrab() then return end
    G.P.blockHeld = true
    G.P.blockStart = os.clock()
    G.P.punchT = 0
end
function G.stopBlock() G.P.blockHeld = false end

function G.selectSlot(i)
    if G.P.anim then return end
    G.P.slot, G.P.held = i, nil
    G.P.weapon, G.P.weaponCF = G.P.slots[i], nil
end

function G.equipItem(item)
    local other = table.find(G.P.slots, item)
    if other then G.P.slots[other] = G.P.slots[G.P.slot] end
    G.P.slots[G.P.slot] = item
    G.P.anim = nil
    G.selectSlot(G.P.slot)
end

function G.updatePlayer(dt)
    local wish, strafe = G.moveInput()
    if G.P.dead then wish, strafe = Vector3.zero, 0 end
    G.P.inv = math.max(0, G.P.inv - dt)
    if G.P.dashT > 0 then
        G.P.dashT -= dt
        G.P.vel = G.P.dashDir * 70
        if G.P.dashT <= 0 then G.P.vel = G.P.dashDir * G.CFG.speed end
    elseif G.P.slideT > 0 then
        G.P.slideT -= dt
        G.P.vel = G.P.slideDir * (22 + 24 * math.max(0, G.P.slideT))
    else
        local speed = G.CFG.speed * ((G.P.blockHeld or G.P.holding) and 0.55 or 1) * (G.P.crouch and 0.45 or 1) * G.crawlFactor()
        G.P.vel = G.P.vel:Lerp(wish * speed, 1 - math.exp(-12 * dt))
    end
    if G.EXTRA.map == "real" and G.P.vel.Magnitude > 0.1 then
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { G.root, G.lp.Character }
        local wall = workspace:Raycast(G.P.pos + G.V(0, 2.5, 0), G.P.vel * dt + G.P.vel.Unit * 1.2, params)
        if wall then
            local normal = G.V(wall.Normal.X, 0, wall.Normal.Z)
            if normal.Magnitude > 0.1 then
                normal = normal.Unit
                G.P.vel -= normal * math.min(0, G.P.vel:Dot(normal))
            end
        end
    end
    G.P.pos += G.P.vel * dt

    G.P.holding = G.P.drag ~= nil
    for _, n in ipairs(G.npcs) do
        if n.grabbed then G.P.holding = true end
        if n.state == "alive" and not n.ragdoll and not n.grabbed and G.P.dashT <= 0 and G.P.slideT <= 0 then
            local apart = G.V(G.P.pos.X - n.pos.X, 0, G.P.pos.Z - n.pos.Z)
            local m = apart.Magnitude
            if m < 2.8 and m > 0.01 then G.P.pos += apart / m * (2.8 - m) end
        end
    end
    local H = G.CFG.half - 1
    local px, pz = math.clamp(G.P.pos.X, G.ORIGIN.X - H, G.ORIGIN.X + H), math.clamp(G.P.pos.Z, G.ORIGIN.Z - H, G.ORIGIN.Z + H)
    G.P.pos = G.V(px, G.EXTRA.floorY(px, G.P.pos.Y, pz), pz)

    local drag = G.P.drag
    if drag then
        if drag.ragdoll and drag.folder.Parent then
            local chest = drag.segs.chest.main
            chest.AssemblyLinearVelocity = (G.P.pos + G.flatLook() * 3.5 + G.V(0, 3, 0) - chest.Position) * 10
        else
            G.P.drag = nil
        end
    end
    local held = G.P.held
    if held then
        if not held.part.Parent then
            G.P.held = nil
        elseif not held.part.Anchored then
            local goal = G.camera.CFrame.Position + G.camera.CFrame.LookVector * 11
            held.part.AssemblyLinearVelocity = (goal - held.part.Position) * 11
            if held.npc then held.npc.downT = math.max(held.npc.downT, 1.2) end
        end
    end

    if G.P.god then G.P.hp, G.P.stamina = G.CFG.hp, G.CFG.stamina end
    if G.P.bleedT > 0 and not G.P.dead and not G.P.god then
        G.P.bleedT -= dt
        G.P.hp = math.max(1, G.P.hp - G.P.bleed * dt)
        G.P.dripT -= dt
        if G.P.dripT <= 0 then
            G.P.dripT = 0.35
            G.bloodBurst(G.P.pos + G.V(0, 2.5, 0), G.V(0, 0, 0), 2, 3)
        end
        if G.P.bleedT <= 0 then G.P.bleed = 0 end
    end
    if os.clock() > G.P.regenAt and not G.P.blockHeld then
        G.P.stamina = math.min(G.CFG.stamina, G.P.stamina + 30 * dt)
    end

    local lockOn, lockD = nil, 30
    for _, n in ipairs(G.npcs) do
        local d = (n.pos - G.P.pos).Magnitude
        if n.state ~= "dead" and d < lockD then lockOn, lockD = n, d end
    end
    if G.P.lock and lockOn and not G.P.dead and not G.P.held then
        local target = lockOn.segs.chest.main.Position
        local to = target - (G.P.pos + G.V(0, G.P.eye, 0))
        if to.Magnitude > 1.5 and to.Magnitude < 30 and not G.P.swipe and os.clock() > (G.P.lookUntil or 0) then
            local want = math.atan2(to.X, -to.Z)
            local diff = (want - G.yaw + math.pi) % (2 * math.pi) - math.pi
            local blendK = 1 - math.exp(-7 * dt)
            G.yaw += diff * blendK
            G.pitch += (math.clamp(math.atan2(to.Y, G.V(to.X, 0, to.Z).Magnitude), -1.1, 0.7) - G.pitch) * blendK
        end
    end

    local k = 1 - math.exp(-14 * dt)
    local eyeGoal = G.P.dead and 0.8 or (G.crawling() and 1.5 or (G.P.slideT > 0 and G.CFG.slideEye or (G.P.crouch and 2.9 or G.CFG.eye)))
    G.P.eye += (eyeGoal - G.P.eye) * k
    local rollGoal = G.P.dead and 0.7 or (G.P.slideT > 0 and 0.09 or -strafe * 0.025)
    G.P.roll += (rollGoal - G.P.roll) * k
    local speed = G.V(G.P.vel.X, 0, G.P.vel.Z).Magnitude
    local bobbing = G.P.slideT <= 0 and G.P.dashT <= 0 and math.min(1, speed / G.CFG.speed) or 0
    G.P.bob += dt * 11 * bobbing
    G.P.bobAmt += (bobbing - G.P.bobAmt) * k
    G.P.shake = math.max(0, G.P.shake - dt * 3.5)
end

function G.updateCamera(dt)
    local shake = G.P.shake * G.P.shake * 0.3
    local bobY = math.sin(G.P.bob * 2) * 0.08 * G.P.bobAmt
    local pos = G.P.pos + G.V(G.rand(-shake, shake), G.P.eye + bobY + G.rand(-shake, shake), G.rand(-shake, shake))
    G.camera.CameraType = Enum.CameraType.Scriptable
    G.camera.CFrame = G.O(pos) * CFrame.Angles(0, -G.yaw, 0) * CFrame.Angles(G.pitch, 0, 0) * CFrame.Angles(0, 0, G.P.roll)
    local fov = G.CFG.fov + (G.P.dashT > 0 and 14 or (G.P.slideT > 0 and 8 or 0))
    G.camera.FieldOfView += (fov - G.camera.FieldOfView) * (1 - math.exp(-12 * dt))
end

G.restore = {}

G.playerGui = G.lp:WaitForChild("PlayerGui")
G.hidden = {}
function G.hideGui(g)
    if not g:IsA("LayerCollector") or g.Name == "TouchGui" or string.sub(g.Name, 1, 5) == "Arena" or G.hidden[g] ~= nil then return end
    G.hidden[g] = g.Enabled
    g.Enabled = false
    G.connect(g:GetPropertyChangedSignal("Enabled"), function()
        if G.running and g.Enabled then
            G.hidden[g] = true
            g.Enabled = false
        end
    end)
end
for _, g in ipairs(G.playerGui:GetChildren()) do G.hideGui(g) end
G.connect(G.playerGui.ChildAdded, function(g)
    task.defer(function()
        if G.running and g.Parent then G.hideGui(g) end
    end)
end)

G.coreWas = {}
for _, t in ipairs(Enum.CoreGuiType:GetEnumItems()) do
    if t ~= Enum.CoreGuiType.All then
        pcall(function() G.coreWas[t] = G.StarterGui:GetCoreGuiEnabled(t) end)
    end
end
pcall(function() G.StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
pcall(function() G.StarterGui:SetCore("TopbarEnabled", false) end)

G.oldCam = { type = G.camera.CameraType, fov = G.camera.FieldOfView, subject = G.camera.CameraSubject }
G.oldMouse = { behavior = G.UIS.MouseBehavior, icon = G.UIS.MouseIconEnabled }
G.camera.FieldOfView = G.CFG.fov

G.oldLight = { ClockTime = G.Lighting.ClockTime, Brightness = G.Lighting.Brightness, Ambient = G.Lighting.Ambient, OutdoorAmbient = G.Lighting.OutdoorAmbient }
G.Lighting.ClockTime = G.CFG.clock
G.Lighting.Brightness = 2
G.Lighting.Ambient = Color3.fromRGB(95, 90, 115)
G.Lighting.OutdoorAmbient = Color3.fromRGB(115, 110, 140)
for _, container in ipairs({ G.Lighting, G.camera }) do
    for _, fx in ipairs(container:GetChildren()) do
        if fx:IsA("PostEffect") and fx.Enabled then
            fx.Enabled = false
            table.insert(G.restore, function() fx.Enabled = true end)
        end
    end
end

G.anchored = {}
function G.freeze(character)
    local hrp = character:WaitForChild("HumanoidRootPart", 5)
    if hrp and G.running then
        if G.anchored[hrp] == nil then G.anchored[hrp] = hrp.Anchored end
        hrp.Anchored = true
    end
end
if G.lp.Character then task.spawn(G.freeze, G.lp.Character) end
G.connect(G.lp.CharacterAdded, G.freeze)

function G.hideJumpButton()
    local tg = G.playerGui:FindFirstChild("TouchGui")
    local frame = tg and tg:FindFirstChild("TouchControlFrame")
    local jumpButton = frame and frame:FindFirstChild("JumpButton")
    if jumpButton and jumpButton.Visible then
        jumpButton.Visible = false
        G.restore.jump = jumpButton
    end
end

G.STEP = "SamuraiDojoStep"
function G.quit()
    if not G.running then return end
    G.running = false
    G.epoch += 1
    G.RunService:UnbindFromRenderStep(G.STEP)
    for _, c in ipairs(G.connections) do c:Disconnect() end
    for g, was in pairs(G.hidden) do
        if g.Parent then g.Enabled = was end
    end
    for t, was in pairs(G.coreWas) do
        pcall(function() G.StarterGui:SetCoreGuiEnabled(t, was) end)
    end
    pcall(function() G.StarterGui:SetCore("TopbarEnabled", true) end)
    for hrp, was in pairs(G.anchored) do
        if hrp.Parent then hrp.Anchored = was end
    end
    if G.restore.jump and G.restore.jump.Parent then G.restore.jump.Visible = true end
    for _, fn in ipairs(G.restore) do pcall(fn) end
    for k, v in pairs(G.oldLight) do G.Lighting[k] = v end
    G.camera.CameraType = G.oldCam.type
    G.camera.FieldOfView = G.oldCam.fov
    G.camera.CameraSubject = G.oldCam.subject
    G.UIS.MouseBehavior = G.oldMouse.behavior
    G.UIS.MouseIconEnabled = G.oldMouse.icon
    G.saveSettings()
    if G.textGui then G.textGui:Destroy() end
    if G.hudGui then G.hudGui:Destroy() end
    G.root:Destroy()
end
G.connect(G.quitSignal.Event, G.quit)

local function look(dx, dy, sens)
    G.yaw += dx * sens
    G.pitch = math.clamp(G.pitch - dy * sens, -1.25, 1.25)
    G.P.swayX = math.clamp(G.P.swayX - dx * sens * 0.6, -0.35, 0.35)
    G.P.swayY = math.clamp(G.P.swayY + dy * sens * 0.6, -0.35, 0.35)
end

function G.toViewport(position)
    local inset = G.GuiService:GetGuiInset()
    return Vector2.new(position.X + inset.X, position.Y + inset.Y)
end

function G.buttonAt(point)
    for name, b in pairs(G.buttons) do
        local view = G.camera.ViewportSize
        local d = b.disc
        local center = Vector2.new(d.ax * view.X + d.x * view.Y, (d.ay + d.y) * view.Y)
        if (center - point).Magnitude <= b.r * view.Y * 1.1 then
            return name
        end
    end
    return nil
end

function G.beginSwipe(point, input)
    G.P.swipe = { a = point, b = point, input = input, start = os.clock() }
end

function G.endSwipe()
    local s = G.P.swipe
    G.P.swipe = nil
    if not s then return end
    if (s.b - s.a).Magnitude > G.camera.ViewportSize.Y * 0.07 then
        if G.P.weapon == 3 or (G.P.weapon >= 5 and G.P.weapon ~= 8) then G.doStab(s.b) else G.doSlash(s.a, s.b) end
    elseif os.clock() - s.start < 0.45 then
        G.doStab(s.a)
    end
end

function G.releaseDraw()
    local s = G.P.swipe
    if not (s and s.mouse) then return end
    local m = s.mouse
    local height = G.camera.ViewportSize.Y
    if m.Magnitude > 30 then
        local half = m.Unit * math.clamp(m.Magnitude * 1.2, height * 0.16, height * 0.36)
        local center = s.a
        s.a, s.b = center - half, center + half
    else
        s.b = s.a
        s.start = os.clock()
    end
    G.endSwipe()
end

G.EXTRA.initMaps = function()
    local names = { samurai = "Samurai", flat = "Siêu phẳng", box = "Hộp", real = "Chỗ bạn đứng" }
    G.EXTRA.mapNames = names

    G.EXTRA.setMap = function(map)
        local spot
        if map == "real" then
            local character = G.lp.Character
            local hrp = character and character:FindFirstChild("HumanoidRootPart")
            if not hrp then return false end
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { G.root, character }
            local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -100, 0), params)
            spot = hit and hit.Position or (hrp.Position - Vector3.new(0, 3, 0))
        end
        G.setTimeStop(false, true)
        G.EXTRA.clearEffects()
        for i = #G.npcs, 1, -1 do G.removeNPC(G.npcs[i]) end
        G.goreF:ClearAllChildren()
        G.EXTRA.resetGore()
        G.worldF:ClearAllChildren()
        G.EXTRA.map = map
        G.saveSettings()
        G.ORIGIN = spot or G.CFG.origin
        if map == "samurai" then
            G.CFG.half = 45
            G.buildArena()
        elseif map == "flat" then
            G.CFG.half = 120
            local floor = G.part(G.worldF, G.V(250, 4, 250), G.at(0, -2, 0), Color3.fromRGB(150, 155, 160))
            floor.CanCollide = true
            for i = -120, 120, 12 do
                G.part(G.worldF, G.V(240, 0.05, 0.15), G.at(0, 0.02, i), Color3.fromRGB(105, 110, 118))
                G.part(G.worldF, G.V(0.15, 0.05, 240), G.at(i, 0.03, 0), Color3.fromRGB(105, 110, 118))
            end
        elseif map == "box" then
            G.CFG.half = 22
            local floor = G.part(G.worldF, G.V(48, 4, 48), G.at(0, -2, 0), Color3.fromRGB(70, 72, 80), Enum.Material.Concrete)
            floor.CanCollide = true
            for _, side in ipairs({ 0, 90, 180, 270 }) do
                local base = G.at(0, 0, 0) * CFrame.Angles(0, math.rad(side), 0)
                local wall = G.part(G.worldF, G.V(48, 18, 2), base * G.O(0, 9, -23), Color3.fromRGB(110, 112, 122), Enum.Material.Concrete)
                wall.CanCollide = true
                local lamp = G.part(G.worldF, G.V(16, 0.4, 0.4), base * G.O(0, 14, -21.8), G.C.white, G.NEON)
                local light = Instance.new("PointLight")
                light.Range, light.Brightness = 40, 1.5
                light.Parent = lamp
            end
        else
            G.CFG.half = 70
        end
        G.startRound(1)
        G.P.pos = G.ORIGIN + G.V(0, 0, map == "box" and 14 or 6)
        G.P.vel = Vector3.zero
        G.yaw, G.pitch = 0, 0
        return true
    end
end
G.EXTRA.initMaps()

G.EXTRA.initAbilities = function()
    local effects = {}
    table.insert(G.WEAPONS, { name = "FIST", reach = 4, cost = 2, cd = 0.18 })
    table.insert(G.WEAPONS, { name = "LASER", reach = 9, cost = 6, cd = 0.22 })
    G.EXTRA.sets = {
        { "Vũ khí thường", { 1, 2, 3 } },
    }

    local function orb(size, color, pos, alpha)
        local p = G.part(G.goreF, G.V(size, size, size), G.O(pos), color, G.NEON, Enum.PartType.Ball)
        p.Transparency = alpha or 0.15
        return p
    end

    local function effect(life, parts, run)
        table.insert(effects, { t = 0, life = life, parts = parts, run = run })
    end
    local function chest(n) return n.segs.chest.main.Position end
    local function throw(n, velocity, seconds)
        n.grabbed = false
        n.downT = math.max(n.downT, seconds or 1.5)
        G.ragdoll(n, velocity)
    end
    local function harm(n, amount, dir)
        n.blood = math.max(0, n.blood - amount)
        n.pain = math.min(1, n.pain + 0.5)
        n.fear = math.min(1, n.fear + 0.3 * (1.1 - n.brave))
        n.flinch = 1
        G.bloodBurst(chest(n), dir, 8, 12)
    end
    local LIMBS = { "faR", "faL", "shR", "shL", "uaR", "uaL", "thR", "thL" }
    local function cutLimb(n, dir)
        for _ = 1, 8 do
            local name = LIMBS[G.rng:NextInteger(1, #LIMBS)]
            if not n.segs[name].detached then
                G.sever(n, name, dir)
                return
            end
        end
    end
    local function near(point, radius, fn)
        for _, n in ipairs(table.clone(G.npcs)) do
            if (chest(n) - point).Magnitude < radius then fn(n) end
        end
    end
    local function ahead(range, minDot, fn)
        local cam = G.camera.CFrame
        for _, n in ipairs(table.clone(G.npcs)) do
            local to = chest(n) - cam.Position
            if to.Magnitude < range and to.Unit:Dot(cam.LookVector) > minDot then fn(n, to) end
        end
    end

    G.EXTRA.cast = function(id, at2)
        local ray = G.screenRay(at2.X, at2.Y)
        local cam = G.camera.CFrame
        local look = ray.Direction
        local best, bestD = nil, 80
        for _, n in ipairs(G.npcs) do
            local seg, point = G.trace(n, ray, bestD)
            if seg then best, bestD = n, (point - ray.Origin).Magnitude end
        end
        local target = ray.Origin + look * (best and bestD or 18)
        G.sfx("shot")
        G.P.shake = 0.5

        if id == 7 then
            if best then
                for i = 1, 4 do
                    local c = chest(best) + G.V(G.rand(-0.5, 0.5), G.rand(-1, 1.5), G.rand(-0.5, 0.5))
                    local line = G.part(G.goreF, G.V(5, 0.06, 0.06), CFrame.lookAt(c, cam.Position) * CFrame.Angles(0, 0, i * 0.8), G.C.white, G.NEON)
                    effect(0.18, { line }, function() end)
                end
                cutLimb(best, look)
                cutLimb(best, cam.RightVector)
                harm(best, 22, look)
            end
        elseif id == 8 then
            local start = cam.Position + look * 4
            local tilt = CFrame.Angles(0, 0, G.rand(-1.2, 1.2))
            local line = G.part(G.goreF, G.V(6, 0.1, 0.5), CFrame.lookAt(start, start + look) * tilt, G.C.white, G.NEON)
            local touched = {}
            effect(0.5, { line }, function(t)
                local pos = start + look * t * 120
                line.CFrame = CFrame.lookAt(pos, pos + look) * tilt
                near(pos, 4, function(n)
                    if touched[n] then return end
                    touched[n] = true
                    harm(n, 12, look)
                    n.bleed += 1.5
                    if G.rand(0, 1) < 0.4 then cutLimb(n, look) end
                end)
            end)
        elseif id == 9 then
            local start = cam.Position + look * 4
            local p = orb(1.4, Color3.fromRGB(255, 140, 30), start)
            local boom = false
            effect(1.2, { p }, function(t)
                if not boom then
                    local pos = start + look * t * 90
                    p.CFrame = G.O(pos)
                    if (pos - target).Magnitude < 4 or t > 0.7 then
                        boom = t
                        near(pos, 13, function(n)
                            throw(n, (chest(n) - pos + G.V(0, 3, 0)).Unit * 90, 2.5)
                            harm(n, 35, G.V(0, 1, 0))
                        end)
                        G.sparks(pos, Color3.fromRGB(255, 160, 40), 40)
                        G.sfx("thud")
                    end
                else
                    p.Size = G.V(1, 1, 1) * math.min(22, 2 + (t - boom) * 50)
                    p.Transparency = math.min(1, 0.2 + (t - boom) * 1.6)
                end
            end)
        elseif id == 10 then
            local base = best and best.pos or G.V(target.X, G.P.pos.Y, target.Z)
            local bones, offsets = {}, {}
            for i = 1, 9 do
                offsets[i] = G.V(G.rand(-2.5, 2.5), 0, G.rand(-2.5, 2.5))
                bones[i] = G.part(G.goreF, G.V(0.35, 4, 0.35), G.O(base - G.V(0, 3, 0)), G.BONE)
            end
            effect(0.8, bones, function(t)
                local h = math.min(1, t * 8) * 4 - 2.5
                for i, b in ipairs(bones) do b.CFrame = G.O(base + offsets[i] + G.V(0, h, 0)) end
            end)
            near(base + G.V(0, 3, 0), 5, function(n)
                throw(n, G.V(0, 55, 0), 2)
                harm(n, 16, G.V(0, 1, 0))
            end)
        elseif id == 11 then
            if best then
                local step = 0
                effect(1.3, {}, function(t)
                    if not best.folder.Parent then return end
                    if step == 0 then
                        step = 1
                        throw(best, G.V(0, 75, 0), 2.5)
                    elseif step == 1 and t > 0.45 then
                        step = 2
                        throw(best, G.V(0, -160, 0), 2.5)
                    elseif step == 2 and t > 0.85 then
                        step = 3
                        harm(best, 18, G.V(0, 1, 0))
                        G.sfx("thud")
                    end
                end)
            end
        elseif id == 12 then
            local from = cam.Position + cam.RightVector * 2.5 + look * 4
            local dir = (target - from).Unit
            local mid = from + dir * 35
            local beam = G.part(G.goreF, G.V(1.6, 1.6, 70), CFrame.lookAt(mid, mid + dir), G.C.white, G.NEON)
            local core = orb(2.6, Color3.fromRGB(90, 220, 255), from)
            local next_ = 0
            effect(0.7, { beam, core }, function(t)
                beam.Size = G.V(1.6, 1.6, 70) * G.V(math.max(0.05, 1 - t), math.max(0.05, 1 - t), 1)
                if t >= next_ then
                    next_ += 0.15
                    for _, n in ipairs(table.clone(G.npcs)) do
                        local rel = chest(n) - from
                        local along = rel:Dot(dir)
                        if along > 0 and along < 70 and (rel - dir * along).Magnitude < 2.6 then
                            harm(n, 7, dir)
                            throw(n, dir * 25, 1.2)
                        end
                    end
                end
            end)
        end
        ahead(14, 0.8, function(n) n.hate = math.min(1, n.hate + 0.1) end)
    end

    G.EXTRA.updateEffects = function(dt)
        for i = #effects, 1, -1 do
            local e = effects[i]
            e.t += dt
            if e.t >= e.life then
                for _, p in ipairs(e.parts) do p:Destroy() end
                table.remove(effects, i)
            else
                e.run(e.t, dt)
            end
        end
    end
    G.EXTRA.clearEffects = function()
        for _, e in ipairs(effects) do
            for _, p in ipairs(e.parts) do p:Destroy() end
        end
        table.clear(effects)
    end
end
G.EXTRA.initAbilities()

G.EXTRA.initSurgery = function()
    local BASE = Vector3.new(0, 3200, 0)
    local folder, gui, S
    local skinColor = Color3.fromRGB(222, 184, 150)

    local CASES = {
        { id = "free", title = "Tự do", say = "Bác sĩ muốn làm gì thì làm...",
          hint = "Tự do: không cần gây mê. Dao/Cưa trên đầu để chặt đầu. Tay lấy mọi bộ phận. Ống tiêm: gây mê, hoặc ngừng tim khi tiêm vào tim." },
    }
    local TOOLS = {
        { "light", "Đèn soi" }, { "steth", "Ống nghe" }, { "gas", "Gây mê" }, { "scalpel", "Dao mổ" },
        { "saw", "Cưa xương" }, { "hand", "Tay" }, { "forceps", "Kẹp" }, { "gauze", "Gạc" },
        { "splint", "Nẹp" }, { "stitch", "Kim khâu" }, { "blood", "Túi máu" }, { "defib", "Sốc tim" }, { "syringe", "Ống tiêm" },
    }

    local function piece(size, pos, color, kind, region, material, shape)
        local p = G.part(folder, size, G.O(BASE + pos), color, material, shape)
        p.CanQuery = true
        p:SetAttribute("Kind", kind or "body")
        if region then p:SetAttribute("Region", region) end
        return p
    end

    local function say(text_, seconds)
        S.msg.Text = text_
        S.msgUntil = os.clock() + (seconds or 2.5)
    end

    local function organ(name, size, pos, color, region)
        local p = piece(size, pos, color, "organ", region)
        S.organs[name] = { p = p, home = p.CFrame, name = name, gone = false }
        p:SetAttribute("Organ", name)
        return S.organs[name]
    end

    local function buildCase(index)
        if folder then folder:Destroy() end
        folder = Instance.new("Folder")
        folder.Name = "Surgery"
        folder.Parent = G.root
        local case = CASES[index]
        S.case, S.caseIndex = case, index
        S.regions, S.organs, S.eyes, S.marks, S.xrayParts = {}, {}, {}, {}, {}
        S.models, S.eyeHit, S.headOff, S.headCut = nil, nil, nil, nil
        S.blood, S.bleed, S.anes, S.arrest, S.arrestT = 100, 0, 0, false, 0
        S.fixed, S.done, S.carry, S.phase = false, false, nil, 0
        S.newHeart, S.bullet, S.bulletOut, S.aligned = nil, nil, false, false

        piece(G.V(30, 1, 24), G.V(0, -4, 0), Color3.fromRGB(80, 110, 112), "room")
        piece(G.V(7, 0.6, 12), G.V(0, -0.35, 1), Color3.fromRGB(170, 176, 185), "room", nil, G.METAL)
        piece(G.V(1.5, 3, 1.5), G.V(0, -2, 1), Color3.fromRGB(100, 105, 112), "room", nil, G.METAL)
        for _, x in ipairs({ -5.2, 5.2 }) do
            piece(G.V(2.6, 0.3, 3.4), G.V(x, 0, 0), Color3.fromRGB(200, 205, 212), "tray", nil, G.METAL)
        end
        local lamp = G.part(folder, G.V(1, 1, 1), G.O(BASE + G.V(0, 9, 0)), G.C.white)
        lamp.Transparency = 1
        local light = Instance.new("PointLight")
        light.Range, light.Brightness = 30, 1.2
        light.Parent = lamp

        local function flesh(size, pos, color, kind, region)
            local p = piece(size, pos, color, kind, region)
            table.insert(S.xrayParts, p)
            return p
        end

        flesh(G.V(3.2, 0.3, 5), G.V(0, 0.15, 0), skinColor)
        for _, x in ipairs({ -1.65, 1.65 }) do
            flesh(G.V(0.2, 1.4, 5), G.V(x, 0.8, 0), skinColor)
        end
        piece(G.V(3.1, 0.1, 4.9), G.V(0, 0.36, 0), Color3.fromRGB(120, 40, 45), "body")

        flesh(G.V(1.6, 1.3, 1.6), G.V(0, 0.75, -3.45), skinColor, "head")
        piece(G.V(1.7, 1.1, 0.35), G.V(0, 0.7, -4.4), Color3.fromRGB(60, 40, 28), "head")
        for i, x in ipairs({ -0.35, 0.35 }) do
            local white = piece(G.V(0.4, 0.06, 0.28), G.V(x, 1.43, -3.6), G.C.white, "eye")
            local pupil = piece(G.V(0.16, 0.06, 0.16), G.V(x, 1.47, -3.6), G.C.black, "eye")
            S.eyes[i] = { white = white, pupil = pupil, home = pupil.CFrame }
        end
        S.mouth = piece(G.V(0.55, 0.05, 0.12), G.V(0, 1.43, -3.05), Color3.fromRGB(150, 70, 70), "head")

        for _, x in ipairs({ -0.85, 0.85 }) do
            flesh(G.V(1.3, 1.1, 3.6), G.V(x, 0.55, 4.4), Color3.fromRGB(70, 100, 140), "leg")
        end
        flesh(G.V(0.8, 0.8, 3.8), G.V(-2.25, 0.45, -0.3), skinColor, "arm")

        local pink = Color3.fromRGB(230, 135, 145)
        organ("heart", G.V(0.75, 0.7, 0.85), G.V(-0.2, 0.8, -1.15), case.id == "heart" and Color3.fromRGB(95, 35, 55) or Color3.fromRGB(205, 30, 40), "chest")
        organ("lungR", G.V(0.8, 0.6, 1.8), G.V(0.85, 0.7, -1.3), pink, "chest")
        organ("lungL", G.V(0.75, 0.6, 1.8), G.V(-1.05, 0.7, -1.3), pink, "chest")
        organ("liver", G.V(1.5, 0.6, 0.85), G.V(0.6, 0.7, 0.3), Color3.fromRGB(120, 45, 35), "belly")
        organ("stomach", G.V(0.9, 0.55, 0.85), G.V(-0.75, 0.68, 0.4), Color3.fromRGB(215, 130, 120), "belly")
        for i = 0, 3 do
            piece(G.V(2.3 - i * 0.2, 0.4, 0.3), G.V(-0.25, 0.6, 1.05 + i * 0.34), Color3.fromRGB(235, 160, 140), "body", "belly")
        end
        if case.id == "appendix" then
            organ("appendix", G.V(0.3, 0.3, 0.75), G.V(1.25, 0.9, 1.6), Color3.fromRGB(255, 60, 40), "belly")
        end
        if case.id == "bullet" then
            S.bullet = piece(G.V(0.2, 0.2, 0.35), G.V(0.85, 1.08, -1.3), Color3.fromRGB(190, 160, 80), "bullet", "chest", G.METAL)
        end

        local ribs = {}
        for i = 0, 3 do
            table.insert(ribs, piece(G.V(3.1, 0.14, 0.18), G.V(0, 1.32, -2.1 + i * 0.56), G.BONE, "bone", "chest"))
        end
        table.insert(ribs, piece(G.V(0.3, 0.16, 2.1), G.V(0, 1.4, -1.25), G.BONE, "bone", "chest"))
        local function region(name, size, pos, bones, flapTo)
            local skin = flesh(size, pos, skinColor, "skin", name)
            S.regions[name] = { skin = skin, home = skin.CFrame, flap = G.O(BASE + flapTo) * CFrame.Angles(0, 0, 0.3),
                bones = bones, cut = 0, saw = 0, stitch = 0, open = false, boneOpen = #bones == 0, z = pos.Z }
        end
        region("chest", G.V(3.1, 0.2, 2.5), G.V(0, 1.58, -1.25), ribs, G.V(-3.4, 1.3, -1.25))
        region("belly", G.V(3.1, 0.2, 2.5), G.V(0, 1.58, 1.25), {}, G.V(-3.4, 1.3, 1.25))

        flesh(G.V(0.8, 0.35, 3.8), G.V(2.25, 0.2, -0.3), skinColor, "arm")
        local upper = piece(G.V(0.3, 0.28, 1.7), G.V(2.25, 0.55, -1.2), G.BONE, "fixedbone", "arm")
        local lower = piece(G.V(0.3, 0.28, 1.7), G.V(2.25, 0.55, 0.55), G.BONE, "looseBone", "arm")
        S.boneHome = lower.CFrame
        if case.id == "arm" then
            lower.CFrame = G.O(BASE + G.V(2.85, 0.55, 1.1)) * CFrame.Angles(0, 0.35, 0)
        end
        S.upperBone, S.lowerBone = upper, lower
        region("arm", G.V(0.85, 0.2, 3.8), G.V(2.25, 0.9, -0.3), {}, G.V(3.6, 0.5, -0.3))

        if case.id == "heart" then
            local p = piece(G.V(0.75, 0.7, 0.85), G.V(5.2, 0.55, 0), Color3.fromRGB(225, 35, 45), "newheart")
            S.newHeart = { p = p, home = p.CFrame }
        end
        S.info.Text = "CA: " .. case.title .. "\n" .. case.hint
        say("Bệnh nhân: \"" .. case.say .. "\"", 4)
    end

    local function asleep() return S.anes >= 30 end
    local function free() return S.case and S.case.id == "free" end
    local function needSleep()
        if free() or asleep() then return false end
        say("Bệnh nhân còn tỉnh. Hãy kéo Gây mê lên đầu trước đã!")
        return true
    end

    local function mark(pos)
        if #S.marks > 60 then return end
        local m = G.part(folder, G.V(0.12, 0.05, 0.12), G.O(pos + G.V(0, 0.03, 0)), G.C.blood)
        table.insert(S.marks, m)
    end

    local function openRegion(name)
        local R = S.regions[name]
        R.open, R.stitch = true, 0
        R.skin.CFrame = R.flap
        for _, m in ipairs(S.marks) do m:Destroy() end
        table.clear(S.marks)
        S.bleed += 1.2
        say("Đã rạch da. Dùng Gạc để cầm máu.")
    end

    local function closeRegion(name)
        local R = S.regions[name]
        R.open, R.cut, R.saw = false, 0, 0
        R.boneOpen = #R.bones == 0
        R.skin.CFrame = R.home
        for _, b in ipairs(R.bones) do b.Transparency, b.CanQuery = 0, true end
        S.bleed = math.max(0, S.bleed - 1.5)
        say("Đã khâu xong.")
    end

    local function regionAt(p)
        for name, R in pairs(S.regions) do
            local rel = p - (BASE + G.V(name == "arm" and 2.25 or 0, p.Y - BASE.Y, name == "arm" and -0.3 or R.z))
            local halfX, halfZ = name == "arm" and 0.6 or 1.7, name == "arm" and 2 or 1.25
            if math.abs(rel.X) < halfX and math.abs(rel.Z) < halfZ then return name, R end
        end
        return nil
    end

    local function xz(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end

    local function release()
        local c = S.carry
        S.carry = nil
        if not c then return end
        local p = c.p
        if c.type == "organ" then
            if xz(p.Position, BASE + G.V(-5.2, 0, 0)) < 2 then
                c.organ.gone = true
                p.CFrame = G.O(BASE + G.V(-5.2, 0.55, 0))
                if c.organ.name == "appendix" then S.fixed = true end
                say("Đã bỏ vào khay.")
            else
                p.CFrame = c.organ.home
            end
        elseif c.type == "newheart" then
            local heart = S.organs.heart
            if heart.gone and xz(p.Position, heart.home.Position) < 1 then
                p.CFrame = heart.home
                S.fixed = true
                say("Tim mới đã vào đúng chỗ. Tim đập lại rồi!")
            else
                p.CFrame = S.newHeart.home
            end
        elseif c.type == "bullet" then
            if xz(p.Position, BASE + G.V(-5.2, 0, 0)) < 2 then
                p.CFrame = G.O(BASE + G.V(-5.2, 0.3, 0.8))
                S.fixed = true
                S.bulletOut = true
                say("Đã lấy viên đạn ra!")
            else
                p.CFrame = c.from
            end
        elseif c.type == "bone" then
            if xz(p.Position, S.boneHome.Position) < 0.7 then
                p.CFrame = S.boneHome
                S.aligned = true
                say("Xương đã thẳng. Giờ dùng Nẹp.")
            else
                p.CFrame = c.from
            end
        end
    end

    local function use(tool, hit, moved, dt, point)
        local p = hit and hit.Instance
        local kind = p and p:GetAttribute("Kind")
        local name = p and p:GetAttribute("Region")
        local R = name and S.regions[name]

        if S.carry then
            S.carry.p.CFrame = S.carry.p.CFrame.Rotation + Vector3.new(point.X, BASE.Y + 2.4, point.Z)
            return
        end
        if not p then return end

        if free() and tool == "scalpel" and kind == "eye" and not S.eyeHit then
            S.eyeHit = true
            for _, e in ipairs(S.eyes) do
                e.pupil.Color = G.C.blood
                e.pupil.Transparency = 0
            end
            say("Đâm vào mắt! Bệnh nhân gào thét.", 4)
            mark(hit.Position)
            return
        end
        if free() and (tool == "scalpel" or tool == "saw") and kind == "head" and not S.headOff and moved > 0 then
            S.headCut = (S.headCut or 0) + moved / 200
            mark(hit.Position)
            if S.headCut >= 1 then
                S.headOff = true
                for _, c in ipairs(folder:GetChildren()) do
                    if c:IsA("BasePart") and (c:GetAttribute("Kind") == "head" or c:GetAttribute("Kind") == "eye") then
                        c.Transparency = 1
                        c.CanQuery = false
                    end
                end
                piece(G.V(1.6, 1.3, 1.6), G.V(3, 0.7, -8), skinColor, "body")
                say("Đã chặt đầu bệnh nhân!", 3)
            end
            return
        end
        if tool == "gas" then
            if kind == "head" or kind == "eye" then
                S.anes = math.min(100, S.anes + 45 * dt)
                say("Đang gây mê... " .. math.floor(S.anes) .. "%", 0.5)
            end
        elseif tool == "syringe" then
            if kind == "head" or kind == "eye" or kind == "arm" or kind == "leg" then
                S.anes = math.min(100, S.anes + 80 * dt)
                say("Đang tiêm thuốc mê... " .. math.floor(S.anes) .. "%", 0.5)
            elseif free() and kind == "organ" and p:GetAttribute("Organ") == "heart" then
                S.arrest, S.arrestT = true, 0
                say("Tim đã ngừng đập!")
            end
        elseif tool == "light" then
            if kind == "eye" then
                say(asleep() and "Đồng tử phản xạ chậm: đã mê sâu." or "Đồng tử co lại, mắt nhìn theo đèn: bình thường.")
            end
        elseif tool == "steth" then
            if point.Y > BASE.Y and math.abs(point.X - BASE.X) < 1.8 then
                say(S.arrest and "Không nghe thấy nhịp tim!" or ("Nghe tim phổi: " .. math.floor(S.bpm or 70) .. " nhịp/phút"), 0.6)
            end
        elseif tool == "scalpel" then
            if kind == "skin" and R and not R.open and moved > 0 then
                if needSleep() then return end
                R.cut += moved / (free() and 90 or 260)
                mark(hit.Position)
                if R.cut >= 1 then openRegion(name) end
            end
        elseif tool == "saw" then
            if kind == "bone" and R and R.open and moved > 0 then
                if needSleep() then return end
                R.saw += moved / 220
                if R.saw >= 1 then
                    R.boneOpen = true
                    for _, b in ipairs(R.bones) do b.Transparency, b.CanQuery = 1, false end
                    say("Đã mở xương sườn.")
                end
            end
        elseif tool == "hand" then
            if free() and kind == "bone" then
                p.Transparency, p.CanQuery = 1, false
                G.sfx("crack")
                say("Đã rút xương.", 1)
            elseif kind == "organ" or kind == "newheart" or kind == "looseBone" then
                if needSleep() then return end
                if kind == "newheart" then
                    S.carry = { type = "newheart", p = p }
                elseif not (free() or (R and R.open and R.boneOpen)) then
                    say("Chưa mở tới được: cần rạch da (và cưa xương).")
                elseif kind == "looseBone" then
                    if not S.aligned then S.carry = { type = "bone", p = p, from = p.CFrame } end
                else
                    local o = S.organs[p:GetAttribute("Organ")]
                    local allowed = free() or (S.case.id == "appendix" and o.name == "appendix") or (S.case.id == "heart" and o.name == "heart")
                    if allowed and not o.gone then
                        S.carry = { type = "organ", p = p, organ = o }
                    elseif not o.gone then
                        say("Bộ phận này khỏe mạnh, không cần lấy ra.")
                    end
                end
            end
        elseif tool == "forceps" then
            if kind == "bullet" and not S.bulletOut then
                if needSleep() then return end
                if R.open and R.boneOpen then S.carry = { type = "bullet", p = p, from = p.CFrame }
                else say("Cần mở ngực trước.") end
            end
        elseif tool == "gauze" then
            if S.bleed > 0 then
                S.bleed = math.max(0, S.bleed - 2.5 * dt)
                say("Đang cầm máu...", 0.4)
            end
        elseif tool == "splint" then
            if (kind == "looseBone" or kind == "fixedbone") and S.case.id == "arm" and not S.fixed then
                if needSleep() then return end
                if S.aligned then
                    G.part(folder, G.V(0.34, 0.06, 1.3), G.O(S.upperBone.Position:Lerp(S.lowerBone.Position, 0.5) + G.V(0, 0.18, 0)), G.C.steel, G.METAL)
                    S.fixed = true
                    say("Đã nẹp xương.")
                else
                    say("Ghép xương cho thẳng bằng Tay trước.")
                end
            end
        elseif tool == "stitch" then
            local at_, open = regionAt(point)
            if at_ and open.open and moved > 0 then
                if at_ == "chest" and S.organs.heart.gone and not (S.case.id == "heart" and S.fixed) then
                    say("Chưa có tim! Đặt tim mới vào đã.")
                    return
                end
                open.stitch += moved / 300
                mark(hit.Position)
                if open.stitch >= 1 then
                    closeRegion(at_)
                    for _, m in ipairs(S.marks) do m:Destroy() end
                    table.clear(S.marks)
                end
            end
        elseif tool == "blood" then
            if p:IsDescendantOf(folder) and kind ~= "room" then
                S.blood = math.min(100, S.blood + 12 * dt)
                say("Đang truyền máu... " .. math.floor(S.blood) .. "%", 0.4)
            end
        elseif tool == "defib" then
            if S.arrest and math.abs(point.X - BASE.X) < 1.8 then
                if S.blood > 30 then
                    S.arrest, S.arrestT = false, 0
                    G.sfx("thud")
                    say("Tim đã đập lại!")
                else
                    say("Máu quá ít, truyền máu trước.")
                end
            end
        end
    end

    local function make(class, parent, props)
        local g = Instance.new(class)
        for k, v in pairs(props) do g[k] = v end
        g.Parent = parent
        return g
    end
    local function textProps(extra)
        local t = { BackgroundColor3 = G.C.black, BackgroundTransparency = 0.25, BorderSizePixel = 0,
            TextColor3 = G.C.white, Font = Enum.Font.GothamBold, TextSize = 13, TextWrapped = true }
        for k, v in pairs(extra) do t[k] = v end
        return t
    end

    local function buildGui()
        gui = make("ScreenGui", nil, { Name = "ArenaSurgery", ResetOnSpawn = false, DisplayOrder = 60 })

        local monitor = make("Frame", gui, { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(200, 108),
            BackgroundColor3 = G.C.black, BorderSizePixel = 0 })
        S.vitals = make("TextLabel", monitor, textProps({ Position = UDim2.fromOffset(4, 50), Size = UDim2.fromOffset(192, 56),
            BackgroundTransparency = 1, TextColor3 = G.C.st, TextXAlignment = Enum.TextXAlignment.Left }))
        S.ecg, S.wave = {}, {}
        for i = 1, 60 do
            S.wave[i] = 0
            S.ecg[i] = make("Frame", monitor, { Position = UDim2.fromOffset(8 + i * 3, 30), Size = UDim2.fromOffset(2, 2),
                BackgroundColor3 = G.C.st, BorderSizePixel = 0 })
        end
        S.info = make("TextLabel", gui, textProps({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8),
            Size = UDim2.fromOffset(230, 76) }))
        S.msg = make("TextLabel", gui, textProps({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112),
            Size = UDim2.new(0.6, 0, 0, 34), Text = "" }))
        local function side(i, label, fn)
            local b = make("TextButton", gui, textProps({ AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -8, 0, 90 + (i - 1) * 34), Size = UDim2.fromOffset(110, 30), Text = label }))
            b.Activated:Connect(fn)
        end
        side(1, "Hỏi thăm", function()
            say(asleep() and "Bệnh nhân đang ngủ." or ("Bệnh nhân: \"" .. (S.done and "Tôi khỏe hơn nhiều rồi, cảm ơn bác sĩ!" or S.case.say) .. "\""))
        end)
        side(2, "X-quang", function() S.xray = not S.xray end)
        side(3, "Ca mới", function() buildCase(S.caseIndex % #CASES + 1) end)
        side(4, "Thoát mổ", function() G.EXTRA.stopSurgery() end)

        for i, t in ipairs(TOOLS) do
            local col, row = (i - 1) % 6, math.floor((i - 1) / 6)
            local b = make("TextButton", gui, textProps({ Position = UDim2.new(col / 6, 3, 1, -100 + row * 49),
                Size = UDim2.new(1 / 6, -6, 0, 45), Text = t[2] }))
            b.InputBegan:Connect(function(input)
                local k = input.UserInputType
                if (k == Enum.UserInputType.Touch or k == Enum.UserInputType.MouseButton1) and not S.drag then
                    S.drag = { tool = t[1], input = input, pos = input.Position, last = input.Position }
                    S.ghost.Text = t[2]
                    S.ghost.Visible = true
                end
            end)
        end

        S.ghost = make("TextLabel", gui, textProps({ AnchorPoint = Vector2.new(0.5, 1.4), Size = UDim2.fromOffset(84, 28),
            BackgroundColor3 = G.C.hp, Visible = false, ZIndex = 10, Text = "" }))
        S.tip = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10),
            BackgroundColor3 = G.C.gold, BorderSizePixel = 0, Visible = false, ZIndex = 10 })
        gui.Parent = G.playerGui
    end

    G.connect(G.UIS.InputChanged, function(input)
        local d = S and S.drag
        if not d then return end
        if input == d.input or (d.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
            d.pos = input.Position
        end
    end)
    G.connect(G.UIS.InputEnded, function(input)
        local d = S and S.drag
        if not d then return end
        if input == d.input or (d.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1) then
            release()
            S.drag = nil
            S.ghost.Visible, S.tip.Visible = false, false
        end
    end)

    local function ensureModels()
        if S.models then return end
        S.models = {}
        local function build(name, parts)
            local list = {}
            for _, pr in ipairs(parts) do
                table.insert(list, { p = G.part(folder, pr[1], G.O(0, 0, 0), pr[3], pr[4]), off = pr[2] })
            end
            S.models[name] = list
        end
        build("scalpel", {
            { G.V(0.06, 0.04, 0.9), G.O(0, 0, -0.45), G.C.steel, G.METAL },
            { G.V(0.2, 0.2, 1.6), G.O(0, 0, 1.1), G.C.wrap, G.WOOD },
        })
        build("hand", {
            { G.V(0.9, 0.25, 1.0), G.O(0, 0, 0.3), G.SKIN },
            { G.V(0.8, 0.2, 0.5), G.O(0, 0, -0.45), G.SKIN },
            { G.V(0.25, 0.2, 0.6), G.O(0.45, 0, 0.1), G.SKIN },
        })
        build("syringe", {
            { G.V(0.04, 0.04, 0.8), G.O(0, 0, -0.4), G.C.steel, G.METAL },
            { G.V(0.25, 0.25, 1.4), G.O(0, 0, 0.7), G.C.white, Enum.Material.Glass },
            { G.V(0.1, 0.1, 0.9), G.O(0, 0, 1.8), G.C.steel, G.METAL },
        })
    end
    local function showTool(name, point)
        ensureModels()
        for key, list in pairs(S.models) do
            for _, it in ipairs(list) do
                local show = key == name and point
                it.p.Transparency = show and 0 or 1
                if show then it.p.CFrame = CFrame.new(point) * CFrame.Angles(-math.pi / 2, 0, 0) * it.off end
            end
        end
    end

    G.EXTRA.surgeryStep = function(dt)
        G.camera.CameraType = Enum.CameraType.Scriptable
        G.camera.FieldOfView = 60
        local focus = BASE + G.V(0, 0, 0.1)
        G.camera.CFrame = CFrame.lookAt(focus + G.V(0, 14, 3.5), focus)

        local d = S.drag
        local point
        if d then
            local ray = G.camera:ScreenPointToRay(d.pos.X, d.pos.Y)
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Include
            params.FilterDescendantsInstances = { folder }
            if S.carry then
                params.FilterType = Enum.RaycastFilterType.Exclude
                params.FilterDescendantsInstances = { S.carry.p }
            end
            local hit = workspace:Raycast(ray.Origin, ray.Direction * 100, params)
            local t = (BASE.Y + 1.5 - ray.Origin.Y) / ray.Direction.Y
            point = hit and hit.Position or (ray.Origin + ray.Direction * t)
            local moved = (d.pos - d.last).Magnitude
            d.last = d.pos
            S.ghost.Position = UDim2.fromOffset(d.pos.X, d.pos.Y)
            S.tip.Position = UDim2.fromOffset(d.pos.X, d.pos.Y)
            S.tip.Visible = true
            use(d.tool, hit, moved, dt, point)
            showTool(d.tool, point)
        else
            showTool(nil)
        end

        S.anes = math.max(0, S.anes - dt * 0.8)
        S.blood = math.max(0, S.blood - S.bleed * dt * 0.7)
        local anyOpen = false
        for _, R in pairs(S.regions) do anyOpen = anyOpen or R.open end
        if anyOpen and S.anes < 40 and S.anes > 5 then say("Thuốc mê sắp hết, gây mê thêm!", 0.5) end
        if S.blood < 25 and not S.arrest then
            S.arrest = true
            say("NGỪNG TIM! Truyền máu rồi Sốc tim.", 4)
        end
        if S.arrest then
            S.arrestT += dt
            if S.arrestT > 30 then
                say("Ca mổ thất bại. Thử lại nhé.", 3)
                buildCase(S.caseIndex)
                return
            end
        end
        local noHeart = S.organs.heart.gone and not (S.case.id == "heart" and S.fixed)
        S.bpm = S.arrest and 0 or (asleep() and 62 or 88) + (100 - S.blood) * 0.7
        if S.fixed and not anyOpen and not S.done then
            S.done = true
            say("CA PHẪU THUẬT THÀNH CÔNG!", 4)
            G.sfx("parry")
        end
        S.vitals.Text = (noHeart and "Đang chạy máy tim phổi" or ("Nhịp tim: " .. math.floor(S.bpm)))
            .. "\nMáu: " .. math.floor(S.blood) .. "%   Chảy: " .. string.format("%.1f", S.bleed)
            .. "\nGây mê: " .. math.floor(S.anes) .. "%"

        S.tick = (S.tick or 0) + dt
        while S.tick > 0.035 do
            S.tick -= 0.035
            local before = S.phase
            S.phase = (S.phase + 0.035 * (noHeart and 0 or S.bpm) / 60) % 1
            local f, v = S.phase, 0
            if f < before and S.bpm > 0 and not noHeart then G.sfx("beat") end
            if f > 0.1 and f < 0.17 then v = 1 elseif f >= 0.17 and f < 0.24 then v = -0.4 elseif f > 0.45 and f < 0.6 then v = 0.25 end
            table.remove(S.wave, 1)
            table.insert(S.wave, S.arrest and 0 or v)
        end
        for i, bar in ipairs(S.ecg) do
            local v = S.wave[i]
            bar.Position = UDim2.fromOffset(8 + i * 3, 30 - math.max(0, v) * 22)
            bar.Size = UDim2.fromOffset(2, math.max(2, math.abs(v) * 22))
        end

        for _, eye in ipairs(S.eyes) do
            local awake = not asleep()
            eye.white.Size = G.V(0.4, 0.06, awake and 0.28 or 0.04)
            eye.pupil.Transparency = awake and 0 or 1
            local look = Vector3.zero
            if point then
                local to = point - eye.home.Position
                look = G.V(math.clamp(to.X * 0.03, -0.1, 0.1), 0, math.clamp(to.Z * 0.02, -0.06, 0.06))
            end
            eye.pupil.CFrame = eye.home + look
        end
        local breath = math.sin(os.clock() * 2.2) * 0.04
        for _, name in ipairs({ "lungR", "lungL" }) do
            local o = S.organs[name]
            o.p.Size = G.V(name == "lungR" and 0.8 or 0.75, 0.6 + breath, 1.8 + breath)
        end
        local heart = (S.case.id == "heart" and S.fixed) and S.newHeart.p or S.organs.heart.p
        local swell = (not S.arrest and S.phase < 0.2) and 1.1 or 1
        heart.Size = G.V(0.75, 0.7, 0.85) * swell
        for _, p in ipairs(S.xrayParts) do p.Transparency = S.xray and 0.75 or 0 end
        if os.clock() > (S.msgUntil or 0) then S.msg.Text = "" end
        S.msg.Visible = S.msg.Text ~= ""
    end

    G.EXTRA.startSurgery = function()
        if G.EXTRA.surgery then return end
        G.setTimeStop(false, true)
        G.EXTRA.clearEffects()
        for i = #G.npcs, 1, -1 do G.removeNPC(G.npcs[i]) end
        G.P.swipe, G.P.held, G.P.drag, G.P.blockHeld = nil, nil, nil, false
        G.hudF.Parent, G.viewF.Parent = nil, nil
        G.textGui.Enabled = false
        G.hudGui.Enabled = false
        local touchGui = G.playerGui:FindFirstChild("TouchGui")
        if touchGui then touchGui.Enabled = false end
        S = {}
        buildGui()
        buildCase(1)
        G.EXTRA.surgery = true
    end

    G.EXTRA.stopSurgery = function()
        if not G.EXTRA.surgery then return end
        G.EXTRA.surgery = false
        gui:Destroy()
        folder:Destroy()
        folder, S = nil, nil
        G.hudF.Parent, G.viewF.Parent = G.root, G.root
        G.textGui.Enabled = true
        G.hudGui.Enabled = true
        local touchGui = G.playerGui:FindFirstChild("TouchGui")
        if touchGui then touchGui.Enabled = true end
        G.startRound(1)
    end

    table.insert(G.restore, function()
        if gui then gui:Destroy() end
        local touchGui = G.playerGui:FindFirstChild("TouchGui")
        if touchGui then touchGui.Enabled = true end
    end)
end
G.EXTRA.initSurgery()

G.EXTRA.buildPanel = function(make, close)
    make("TextLabel", "Chọn map", 310, 8, 280, 22).BackgroundTransparency = 1
    for i, map in ipairs({ "flat", "samurai", "box", "real" }) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local b = make("TextButton", G.EXTRA.mapNames[map], 310 + col * 142, 32 + row * 34, 138, 30)
        b.Activated:Connect(function()
            if G.EXTRA.surgery then G.EXTRA.stopSurgery() end
            if G.EXTRA.setMap(map) then close() end
        end)
    end
    make("TextLabel", "Add items (vào ô 1-3)", 310, 106, 280, 22).BackgroundTransparency = 1
    for i, set in ipairs(G.EXTRA.sets) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local b = make("TextButton", set[1], 310 + col * 142, 130 + row * 34, 138, 30)
        b.Activated:Connect(function()
            G.P.anim = nil
            for slot, item in ipairs(set[2]) do G.P.slots[slot] = item end
            G.selectSlot(1)
        end)
    end
    make("TextLabel", "Gamemode", 310, 204, 280, 22).BackgroundTransparency = 1
    make("TextButton", "Chiến đấu", 310, 228, 138, 34).Activated:Connect(function()
        G.EXTRA.stopSurgery()
        close()
    end)
    make("TextButton", "Phẫu thuật", 452, 228, 138, 34).Activated:Connect(function()
        G.EXTRA.startSurgery()
        close()
    end)
end

function G.togglePanel()
    G.panelFrame.Visible = not G.panelFrame.Visible
    G.P.panel = G.panelFrame.Visible
    G.P.swipe = nil
    G.stopBlock()
end

function G.toggleXray()
    G.P.xray = not G.P.xray
    G.message(G.P.xray and "XRAY ON" or "XRAY OFF", G.C.white, 0.6, 0.01)
end

do
    G.panel = Instance.new("ScreenGui")
    G.panel.Name = "ArenaGodPanel"
    G.panel.ResetOnSpawn = false
    G.panel.DisplayOrder = 100
    G.panelFrame = Instance.new("Frame")
    G.panelFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    G.panelFrame.Position = UDim2.fromScale(0.5, 0.5)
    G.panelFrame.Size = UDim2.fromOffset(600, 300)
    G.panelFrame.BackgroundColor3 = G.C.black
    G.panelFrame.BackgroundTransparency = 0.1
    G.panelFrame.Active = true
    G.panelFrame.Visible = false
    G.panelFrame.Parent = G.panel
    local scale = Instance.new("UIScale")
    scale.Scale = math.min(1, G.camera.ViewportSize.Y / 340, G.camera.ViewportSize.X / 620)
    scale.Parent = G.panelFrame

    local function make(class, text_, x, y, w, h)
        local g = Instance.new(class)
        g.Position, g.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
        g.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
        g.BorderSizePixel = 0
        g.Font = Enum.Font.GothamBold
        g.TextSize = 14
        g.TextColor3 = G.C.white
        g.Text = text_
        g.Parent = G.panelFrame
        return g
    end
    make("TextLabel", "GOD MENU", 10, 8, 240, 28).BackgroundTransparency = 1
    local close = make("TextButton", "X", 262, 8, 28, 28)
    close.Activated:Connect(G.togglePanel)

    local function toggle(label, y, get, set)
        local b = make("TextButton", "", 10, y, 280, 30)
        local function draw()
            b.Text = label .. ": " .. get()
        end
        b.Activated:Connect(function()
            set()
            draw()
        end)
        draw()
    end
    toggle("Enemy AI", 44, function() return G.GOD.noAI and "OFF" or "ON" end, function() G.GOD.noAI = not G.GOD.noAI end)
    toggle("God mode", 80, function() return G.P.god and "ON" or "OFF" end, function() G.P.god = not G.P.god end)
    toggle("Time of day", 116, function() return G.GOD.day and "DAY" or "NIGHT" end, function()
        G.GOD.day = not G.GOD.day
        G.Lighting.ClockTime = G.GOD.day and 14 or 0
        G.Lighting.Ambient = G.GOD.day and Color3.fromRGB(140, 140, 140) or Color3.fromRGB(95, 90, 115)
        G.Lighting.OutdoorAmbient = G.GOD.day and Color3.fromRGB(150, 150, 150) or Color3.fromRGB(115, 110, 140)
    end)

    make("TextLabel", "Số NPC mỗi round", 10, 152, 190, 30).BackgroundTransparency = 1
    local box = make("TextBox", tostring(G.GOD.limit), 210, 152, 80, 30)
    box.ClearTextOnFocus = false
    box.FocusLost:Connect(function()
        local v = tonumber(box.Text)
        if v and math.floor(v) ~= G.GOD.limit then

            G.GOD.limit = math.clamp(math.floor(v), 1, 20)
            if not G.EXTRA.surgery then
                G.setTimeStop(false, true)
                G.startRound(G.GOD.round)
            end
        end
        box.Text = tostring(G.GOD.limit)
    end)

    make("TextLabel", "Put item in the selected slot", 10, 188, 280, 22).BackgroundTransparency = 1
    for i, info in ipairs(G.WEAPONS) do
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local b = make("TextButton", info.name, 10 + col * 95, 214 + row * 38, 90, 32)
        b.Activated:Connect(function() G.equipItem(i) end)
    end
    G.EXTRA.buildPanel(make, G.togglePanel)
    G.panel.Parent = G.playerGui
    table.insert(G.restore, function() G.panel:Destroy() end)

    G.P.fx = Instance.new("ColorCorrectionEffect")
    G.P.fx.Saturation = -0.9
    G.P.fx.Contrast = 0.15
    G.P.fx.Enabled = false
    G.P.fx.Parent = G.Lighting
    table.insert(G.restore, function() G.P.fx:Destroy() end)
end

function G.press(name)
    local slot = tonumber(string.match(name, "^slot(%d)$"))
    if slot then G.selectSlot(slot)
    elseif name == "quit" then G.quit()
    elseif name == "block" then G.startBlock()
    elseif name == "dash" then G.dash()
    elseif name == "slide" then G.slide()
    elseif name == "grab" then G.toggleGrab()
    elseif name == "crouch" then G.P.crouch = not G.P.crouch
    elseif name == "god" then G.togglePanel()
    elseif name == "respawn" then
        G.setTimeStop(false, true)
        G.startRound(G.GOD.round)
    elseif name == "xray" then G.toggleXray()
    elseif name == "time" then G.setTimeStop(not G.P.timeStop)
    elseif name == "lock" then
        G.P.lock = not G.P.lock
        G.message(G.P.lock and "LOCK ON" or "FREE LOOK", G.C.white, 0.8, 0.01)
    end
end

G.touches = {}
G.connect(G.UIS.InputBegan, function(input, processed)
    if not G.running or G.UIS:GetFocusedTextBox() then return end
    local kind = input.UserInputType
    if G.EXTRA.surgery then
        if input.KeyCode == Enum.KeyCode.X then G.quit()
        elseif input.KeyCode == Enum.KeyCode.G then G.togglePanel() end
        return
    end
    if G.P.panel then

        if processed and kind == Enum.UserInputType.Touch then return end
        if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 then return end
    end
    if kind == Enum.UserInputType.Touch then
        local point = G.toViewport(input.Position)
        local name = G.buttonAt(point)
        if name == "pad" then
            local view = G.camera.ViewportSize
            G.beginSwipe(Vector2.new(view.X / 2, view.Y / 2), input)
            G.P.swipe.mouse, G.P.swipe.from = Vector2.zero, point
            G.touches[input] = { pad = true }
        elseif name then
            G.touches[input] = { name = name }
            G.press(name)
        elseif point.X > G.camera.ViewportSize.X * 0.33 then

            G.touches[input] = { last = input.Position, point = point, start = os.clock(), moved = 0 }
        end
    elseif kind == Enum.UserInputType.MouseButton1 then
        local view = G.camera.ViewportSize
        G.beginSwipe(Vector2.new(view.X / 2, view.Y / 2), input)
        G.P.swipe.mouse = Vector2.zero
    elseif kind == Enum.UserInputType.MouseButton2 then
        G.startBlock()
    elseif kind == Enum.UserInputType.Keyboard then
        local k = input.KeyCode
        if k == Enum.KeyCode.F then G.startBlock()
        elseif k == Enum.KeyCode.LeftShift then G.dash()
        elseif k == Enum.KeyCode.C then G.slide()
        elseif k == Enum.KeyCode.LeftControl then G.press("crouch")
        elseif k == Enum.KeyCode.E then G.toggleGrab()
        elseif k == Enum.KeyCode.One then G.selectSlot(1)
        elseif k == Enum.KeyCode.Two then G.selectSlot(2)
        elseif k == Enum.KeyCode.Three then G.selectSlot(3)
        elseif k == Enum.KeyCode.Four then G.selectSlot(4)
        elseif k == Enum.KeyCode.Five then G.selectSlot(5)
        elseif k == Enum.KeyCode.G then G.press("god")
        elseif k == Enum.KeyCode.V then G.press("xray")
        elseif k == Enum.KeyCode.Z then G.press("time")
        elseif k == Enum.KeyCode.T then G.press("lock")
        elseif k == Enum.KeyCode.R then G.press("respawn")
        elseif k == Enum.KeyCode.X then G.quit()
        end
    end
end)

G.connect(G.UIS.InputChanged, function(input)
    local t = G.touches[input]
    if not t or t.name then return end
    if t.pad then
        local sw = G.P.swipe
        if sw and sw.input == input then
            local m = (G.toViewport(input.Position) - sw.from) * 2
            local limit = G.camera.ViewportSize.Y * 0.35
            if m.Magnitude > limit then m = m.Unit * limit end
            sw.mouse = m
        end
        return
    end
    local d = input.Position - t.last
    t.last = input.Position
    t.moved += d.Magnitude
    if t.moved >= 14 then
        G.P.lookUntil = os.clock() + 1.2
        look(d.X, d.Y, G.CFG.touchSens)
    end
end)

G.connect(G.UIS.InputEnded, function(input)
    local kind = input.UserInputType
    if kind == Enum.UserInputType.Touch then
        local t = G.touches[input]
        G.touches[input] = nil
        if not t then return end
        if t.name == "block" then G.stopBlock()
        elseif t.pad then
            if G.P.swipe and G.P.swipe.input == input then G.releaseDraw() end
        elseif not t.name and t.moved < 14 and os.clock() - t.start < 0.3 then
            G.doStab(t.point)
        end
    elseif kind == Enum.UserInputType.MouseButton1 then
        G.releaseDraw()
    elseif kind == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.F then
        G.stopBlock()
    end
end)


G.SHORT = { "KAT", "SPR", "GUN", "HAM", "GRV", "NPC", "FST", "LSR" }
function G.loadSettings()
    pcall(function()
        if not (isfile and readfile and isfile("ArenaSettings.json")) then return end
        local data = game:GetService("HttpService"):JSONDecode(readfile("ArenaSettings.json"))
        if data.map then G.EXTRA.map = data.map end
        if data.clock then G.CFG.clock = data.clock end
        if data.slots and #data.slots == 5 then
            local valid = true
            for _, v in ipairs(data.slots) do
                if v < 1 or v > 8 then valid = false end
            end
            if valid then G.P.slots = data.slots end
        end
        if data.mouseSens then G.CFG.mouseSens = data.mouseSens end
        if data.touchSens then G.CFG.touchSens = data.touchSens end
        if data.fov then G.CFG.fov = data.fov end
        if data.lock ~= nil then G.P.lock = data.lock end
    end)
end

function G.saveSettings()
    if not writefile then return end
    pcall(function()
        writefile("ArenaSettings.json", game:GetService("HttpService"):JSONEncode({
            map = G.EXTRA.map, clock = G.CFG.clock, slots = G.P.slots,
            mouseSens = G.CFG.mouseSens, touchSens = G.CFG.touchSens, fov = G.CFG.fov, lock = G.P.lock,
        }))
    end)
end

function G.updateStatus(dt, listen)
    G.updateHeartRip()
    local n = G.P.focus
    local low = math.clamp((60 - G.P.hp) / 60, 0, 1)
    if low > 0 and not G.P.dead then
        G.P.breathT = (G.P.breathT or 0) - dt
        if G.P.breathT <= 0 then G.P.breathT = 1.4 - low * 0.6; G.sfx("breath") end
        G.P.beatT = (G.P.beatT or 0) - dt
        if G.P.beatT <= 0 then G.P.beatT = 0.9 - low * 0.35; G.sfx("beat") end
    end
    local c = G.P.combo or 0
    if c >= 2 and os.clock() < (G.P.comboT or 0) then
        G.setLabel("combo", "COMBO " .. c, 0.5, 0.4, 0, -0.25, 0.008, G.C.gold)
    else
        G.setLabel("combo", "", 0.5, 0.4, 0, -0.25, 0.008, G.C.gold)
    end
    G.hpFill.w = 0.43 * math.max(0.001, G.P.hp / G.CFG.hp)
    G.hpFill.x = 0.29 - (0.43 - G.hpFill.w) / 2
    G.stFill.w = 0.43 * math.max(0.001, G.P.stamina / G.CFG.stamina)
    G.stFill.x = 0.29 - (0.43 - G.stFill.w) / 2
    G.bloodFill.p.BackgroundTransparency = 1
    if n then
        G.bloodFill.w = 0.49 * math.max(0.001, n.blood / 100)
        G.bloodFill.x = -(0.49 - G.bloodFill.w) / 2
        G.setLabel("mood", "", 0.5, 0, 0, 0.125, 0.0085, G.C.white)
    else
        G.setLabel("mood", "", 0.5, 0, 0, 0.125, 0.0085, G.C.white)
    end
    if n and listen then
        G.heartIcon.p.BackgroundTransparency = 1
        local size = 0.034 + 0.022 * (n.bpm > 0 and math.max(0, 1 - n.beat * 6) or 0)
        G.heartIcon.w, G.heartIcon.h = size, size
        G.setLabel("bpm", "", 0.5, 0, 0.05, 0.19, 0.0085, G.C.white)
    else
        G.heartIcon.p.BackgroundTransparency = 1
        G.setLabel("bpm", "", 0.5, 0, 0.05, 0.19, 0.0085, G.C.white)
    end
    local name = G.WEAPONS[G.P.weapon].name
    if G.P.weapon == 3 then name = name .. " " .. G.P.ammo end
    G.setLabel("weapon", name, 0.5, 1, 0, -0.158, 0.007, G.C.gold)
    G.slotFrame.x = (G.P.slot - 3) * 0.11
    for i = 1, 5 do
        G.setLabel("slot" .. i, G.SHORT[G.P.slots[i]], 0.5, 1, (i - 3) * 0.11, -0.075, 0.007, G.C.white)
    end
    local left = 0
    for _, o in ipairs(G.npcs) do
        if o.state ~= "dead" then left += 1 end
    end
    G.setLabel("round", "ROUND " .. G.GOD.round .. "  " .. left, 0, 0, 0.2, 0.25, 0.007, G.C.white)

    local s = G.P.swipe
    if G.padKnob then
        local drag = (s and s.from and s.mouse) and s.mouse / G.camera.ViewportSize.Y * 0.3 or Vector2.zero
        G.padKnob.x, G.padKnob.y = G.PAD.x + drag.X, G.PAD.y + drag.Y
    end
    if s then
        local a, b = s.a, s.b
        if s.mouse then a, b = s.a - s.mouse, s.a + s.mouse end
        local view = G.camera.ViewportSize
        local d = b - a
        local mid = (a + b) / 2
        G.swipeLine.x, G.swipeLine.y = (mid.X - view.X / 2) / view.Y, (mid.Y - view.Y / 2) / view.Y
        G.swipeLine.w = math.max(0.001, d.Magnitude / view.Y)
        G.swipeLine.rot = -math.atan2(d.Y, d.X)
        G.swipeLine.p.BackgroundTransparency = d.Magnitude > 8 and 0.3 or 1
    else
        G.swipeLine.p.BackgroundTransparency = 1
    end
    G.flash.p.BackgroundTransparency = 1
    if #G.messageText > 0 and os.clock() > G.messageUntil then G.destroyElements(G.messageText) end
end

local function step(dt)
    if not G.running then return end
    dt = math.min(dt, 1 / 20)
    G.camera = workspace.CurrentCamera

    if G.EXTRA.surgery then
        G.UIS.MouseBehavior = Enum.MouseBehavior.Default
        G.UIS.MouseIconEnabled = true
        G.EXTRA.surgeryStep(dt)
        return
    end
    if G.UIS.MouseEnabled then
        G.UIS.MouseBehavior = G.P.panel and Enum.MouseBehavior.Default or Enum.MouseBehavior.LockCenter
        G.UIS.MouseIconEnabled = G.P.panel == true
        local d = G.UIS:GetMouseDelta()
        if G.P.swipe and G.P.swipe.mouse then

            local m = G.P.swipe.mouse + Vector2.new(d.X, d.Y)
            local limit = G.camera.ViewportSize.Y * 0.35
            if m.Magnitude > limit then m = m.Unit * limit end
            G.P.swipe.mouse = m
        elseif (d.X ~= 0 or d.Y ~= 0) and not G.P.panel then
            look(d.X, d.Y, G.CFG.mouseSens)
        end
    end
    if G.touch then G.hideJumpButton() end

    table.clear(G.bulkParts)
    table.clear(G.bulkCFs)

    G.updatePlayer(dt)
    G.updateCamera(dt)

    local cam = G.camera.CFrame
    local staring, bestD = nil, 16
    local ray = Ray.new(cam.Position, cam.LookVector)
    for _, n in ipairs(G.npcs) do
        if n.grabbed or G.P.drag == n then
            staring, bestD = n, 0
        else
            local seg, point = G.trace(n, ray, bestD)
            if seg then staring, bestD = n, (point - cam.Position).Magnitude end
        end
    end
    G.P.stare = math.clamp(G.P.stare + (staring and dt or -dt * 2), 0, 2)
    if staring then G.P.focus = staring end
    if not G.P.focus or not G.P.focus.folder.Parent then G.P.focus = G.npcs[1] end
    local listen = G.P.xray or G.P.stare > 1 or G.P.holding

    G.updateViewmodel(dt)

    local alive = 0
    for i = #G.npcs, 1, -1 do
        local n = G.npcs[i]
        if G.P.timeStop then
            G.placeDetails(n, G.P.xray)
        else
            G.updateNPC(n, dt, G.P.xray, listen and n == G.P.focus)
            if n.state == "dead" and n.deadT > G.CFG.respawn then G.removeNPC(n) end
        end
        if n.state ~= "dead" then alive += 1 end
    end
    if not G.P.timeStop then
        G.updateGore(dt)
        G.EXTRA.updateEffects(dt)

        G.P.roundT = alive == 0 and not G.P.dead and G.P.roundT + dt or 0
        if G.P.roundT > 4 then
            G.healRound()
            G.startRound(G.GOD.round + 1)
            G.message("ROUND " .. G.GOD.round .. "  +30% HP  HEALED", G.C.gold, 2.2, 0.011)
        end
    end
    G.updateStatus(dt, listen)
    G.updateHud()

    for i = #G.bulkParts, 1, -1 do
        if not G.bulkParts[i].Parent then
            table.remove(G.bulkParts, i)
            table.remove(G.bulkCFs, i)
        end
    end
    workspace:BulkMoveTo(G.bulkParts, G.bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
end

G.RunService:BindToRenderStep(G.STEP, Enum.RenderPriority.Last.Value, step)

-- startup (moved to the end so every function above is defined first)
G.loadSettings()
if G.EXTRA.map == "real" then G.EXTRA.map = "flat" end
G.Lighting.ClockTime = G.CFG.clock
G.resetGame()
G.EXTRA.setMap(G.EXTRA.map)
 
 
