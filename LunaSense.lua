--// LunaSense Release | Murder Mystery 2
--// standalone, executor-ready. menu: top bar or INSERT

local ENV = (getgenv and getgenv()) or _G
if ENV.LunaSenseUnload then
	pcall(ENV.LunaSenseUnload)
end

local function main()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local VirtualUser = game:GetService("VirtualUser")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")

local LP = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local HAS_DRAWING = pcall(function()
	local d = Drawing.new("Square")
	d:Remove()
end)

local M = {}

local Config = {
	Rage = {
		Aim = false, Target = "Murderer", Part = "Head", FOV = 1000,
		WallCheck = false, AutoFire = true, RapidFire = false, Lock = true,
		Prediction = 0.14, Smoothing = 1,
		KnifeAura = false, KnifeRange = 14, KnifeMulti = true,
		HitboxExp = false, HitboxSize = 8,
		Spinbot = false, SpinMode = "Spin", SpinSpeed = 35, Jitter = 70,
	},
	Legit = {
		Aim = false, Target = "Murderer", Part = "Head", RMB = true, WallCheck = true,
		FOV = 90, Smoothing = 9, Prediction = 0.08, Humanize = 1.0, ReactionMs = 120,
		Triggerbot = false, TriggerDelay = 80,
	},
	Visuals = {
		Enabled = false, Boxes = true, BoxStyle = "Corners", FillBox = false, Names = true,
		Health = true, Distance = true, Tracers = false, Skeleton = false, Chams = false,
		Offscreen = false, ColorByRole = true, ShowGunDrop = false, MaxDistance = 1000,
		OnlyMurderer = false,
		Crosshair = false, CrosshairGap = 5, CrosshairSize = 8, CrosshairDot = true,
		ShowFOV = true, Watermark = true, KeybindList = true, Rainbow = false,
		HandShader = false, HandMode = "Holo", SkyMode = "Off",
		SkyIds = nil, -- для Skybox: { SkyboxBk = "id", SkyboxDn = "id", SkyboxFt = "id", SkyboxLf = "id", SkyboxRt = "id", SkyboxUp = "id" }
		Bloom = false, BloomIntensity = 1, SunRays = false,
	},
	World = {
		Fullbright = false, NoFog = false, TimeOverride = false, Time = 14,
		FOVOverride = false, FOV = 90,
	},
	Misc = {
		Bhop = false, BhopSpeed = 24, Speed = false, WalkSpeed = 16, InfJump = false,
		Fly = false, FlySpeed = 60, Noclip = false, AntiAFK = true, AutoGrab = false,
		JumpOn = false, JumpPower = 70,
		GravOn = false, Gravity = 120,
		ClickTP = false, Invisible = false,
	},
	Extra = {
		MurdererWarn = false, RoleList = false, AutoCoins = false,
		FpsBoost = false, InfZoom = false, NoShadows = false,
	},
	Avatar = {
		Headless = false, Korblox = false,
		KorbloxMesh = "139607718", KorbloxTex = "139607738",
		KorbloxOffset = Vector3.new(0, -0.6, 0),
	},
	Settings = { Model = "Off" },
	Murder = { Stalk = false, StalkDist = 4, AutoShoot = false, ShootRange = 60, Dodge = false, DodgeRange = 12 },
	Weapons = { Radius = { FPV = 12, AK = 60, Shahed = 25, RPG = 18 }, Mode = "Nearest" },
	AC = { Enabled = false, AntiKick = true, Spoof = true },
	Theme = { Accent = Color3.fromRGB(84, 112, 240) },
}

local ROLE_COLORS = {
	Murderer = Color3.fromRGB(255, 62, 84),
	Sheriff = Color3.fromRGB(72, 146, 255),
	Innocent = Color3.fromRGB(92, 232, 150),
}

local ACCENTS = {
	Color3.fromRGB(84, 112, 240),
	Color3.fromRGB(150, 95, 255),
	Color3.fromRGB(240, 90, 170),
	Color3.fromRGB(240, 82, 82),
	Color3.fromRGB(245, 145, 60),
	Color3.fromRGB(72, 205, 120),
	Color3.fromRGB(50, 200, 230),
	Color3.fromRGB(230, 230, 235),
}

local conns, accentObjs, refreshers, reported = {}, {}, {}, {}

local function track(c)
	table.insert(conns, c)
	return c
end

local function safe(name, fn)
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok and not reported[name] then
			reported[name] = true
			warn("[LunaSense] " .. name .. ": " .. tostring(err))
		end
	end
end

local function make(class, props)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	return o
end

local function corner(parent, r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 8), Parent = parent })
end

local function accent(obj, prop)
	table.insert(accentObjs, { obj, prop })
	obj[prop] = Config.Theme.Accent
end

local function setAccent(c)
	Config.Theme.Accent = c
	for _, p in ipairs(accentObjs) do
		if p[1].Parent then
			p[1][p[2]] = c
		end
	end
	for _, f in ipairs(refreshers) do
		pcall(f)
	end
end

local function newDraw(kind, props)
	local d = Drawing.new(kind)
	d.Visible = false
	for k, v in pairs(props or {}) do
		d[k] = v
	end
	return d
end

--// ===== roles + lookup =====

function M.scanRole(container)
	if not container then
		return nil
	end
	for _, t in ipairs(container:GetChildren()) do
		if t:IsA("Tool") then
			if t.Name == "Knife" then
				return "Murderer"
			end
			if t.Name == "Gun" then
				return "Sheriff"
			end
		end
	end
	return nil
end

function M.getRole(plr)
	return M.scanRole(plr.Character) or M.scanRole(plr:FindFirstChildOfClass("Backpack")) or "Innocent"
end

function M.localTool(name)
	local char = LP.Character
	local t = char and char:FindFirstChild(name)
	if t and t:IsA("Tool") then
		return t
	end
	return nil
end

function M.playerFromInstance(inst)
	local cur = inst
	while cur and cur ~= Workspace do
		local p = Players:GetPlayerFromCharacter(cur)
		if p then
			return p
		end
		cur = cur.Parent
	end
	return nil
end

function M.screenCenter()
	local vs = Camera.ViewportSize
	return Vector2.new(vs.X / 2, vs.Y / 2)
end

function M.aimPart(char, name)
	if name == "Random" then
		name = (math.floor(os.clock()) % 2 == 0) and "Head" or "Torso"
	end
	if name == "Torso" then
		return char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	end
	return char:FindFirstChild("Head")
end

function M.visible(part)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LP.Character }
	local origin = Camera.CFrame.Position
	local hit = Workspace:Raycast(origin, part.Position - origin, params)
	return hit == nil or hit.Instance:IsDescendantOf(part.Parent)
end

--// ===== targeting + aim =====

M.lockPlr = nil

function M.evalPlayer(plr, cfg, center)
	if plr == LP or not plr.Character then
		return nil
	end
	local char = plr.Character
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	if cfg.Target == "Murderer" and M.getRole(plr) ~= "Murderer" then
		return nil
	end
	local part = M.aimPart(char, cfg.Part)
	if not part then
		return nil
	end
	local pos, onScreen = Camera:WorldToViewportPoint(part.Position)
	if not onScreen or pos.Z <= 0 then
		return nil
	end
	local d = (Vector2.new(pos.X, pos.Y) - center).Magnitude
	if d > cfg.FOV then
		return nil
	end
	if cfg.WallCheck and not M.visible(part) then
		return nil
	end
	local score = d
	if cfg.Target == "Lowest HP" then
		score = hum.Health
	end
	return part, score
end

function M.getTarget(cfg)
	local center = M.screenCenter()
	if cfg.Lock and M.lockPlr then
		if M.lockPlr.Parent then
			local part = M.evalPlayer(M.lockPlr, cfg, center)
			if part then
				return part
			end
		end
		M.lockPlr = nil
	end
	local best, bestScore, bestPlr = nil, math.huge, nil
	for _, plr in ipairs(Players:GetPlayers()) do
		local part, score = M.evalPlayer(plr, cfg, center)
		if part and score < bestScore then
			best, bestScore, bestPlr = part, score, plr
		end
	end
	M.lockPlr = bestPlr
	return best
end

function M.aimAt(part, cfg, dt, humanize)
	local root = part.Parent and part.Parent:FindFirstChild("HumanoidRootPart")
	local vel = root and root.AssemblyLinearVelocity or Vector3.zero
	local dist = (part.Position - Camera.CFrame.Position).Magnitude
	local goal = part.Position + vel * (cfg.Prediction + dist / 2000)
	if humanize and humanize > 0 then
		local t = os.clock() * 2.5
		goal += Vector3.new(math.noise(t, 0, 0), math.noise(0, t, 0), math.noise(0, 0, t)) * humanize * 0.35
	end
	local target = CFrame.lookAt(Camera.CFrame.Position, goal)
	local alpha = 1
	if cfg.Smoothing > 1 then
		local speed = 60 / cfg.Smoothing
		alpha = 1 - math.exp(-speed * math.max(dt or 0.016, 0))
	end
	Camera.CFrame = Camera.CFrame:Lerp(target, alpha)
end

M.lastShot = 0
function M.fire(gun, cd)
	local now = os.clock()
	if now - M.lastShot < cd then
		return
	end
	M.lastShot = now
	gun:Activate()
end

function M.rageStep(dt)
	local cfg = Config.Rage
	if not cfg.Aim then
		M.lockPlr = nil
		return
	end
	local gun = M.localTool("Gun")
	if not gun then
		return
	end
	local part = M.getTarget(cfg)
	if not part then
		return
	end
	M.aimAt(part, cfg, dt, 0)
	if cfg.AutoFire then
		M.fire(gun, cfg.RapidFire and 0.03 or 0.18)
	end
end

M.lockChar, M.lockStart = nil, 0
function M.legitStep(dt)
	local cfg = Config.Legit
	if not cfg.Aim then
		M.lockChar = nil
		return
	end
	local gun = M.localTool("Gun")
	if not gun or (cfg.RMB and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)) then
		M.lockChar = nil
		return
	end
	local part = M.getTarget(cfg)
	if not part then
		M.lockChar = nil
		return
	end
	if M.lockChar ~= part.Parent then
		M.lockChar = part.Parent
		M.lockStart = os.clock()
	end
	if os.clock() - M.lockStart < cfg.ReactionMs / 1000 then
		return
	end
	M.aimAt(part, cfg, dt, cfg.Humanize)
end

M.trigStart = nil
function M.triggerStep()
	local cfg = Config.Legit
	local gun = cfg.Triggerbot and M.localTool("Gun")
	if not gun then
		M.trigStart = nil
		return
	end
	local vs = Camera.ViewportSize
	local ray = Camera:ViewportPointToRay(vs.X / 2, vs.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LP.Character }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	local plr = hit and M.playerFromInstance(hit.Instance)
	if not plr or plr == LP or (cfg.Target == "Murderer" and M.getRole(plr) ~= "Murderer") then
		M.trigStart = nil
		return
	end
	M.trigStart = M.trigStart or os.clock()
	if os.clock() - M.trigStart >= cfg.TriggerDelay / 1000 then
		M.fire(gun, 0.25)
	end
end

--// ===== rage melee, hitbox, spin, grab =====

function M.touch(part, tool)
	pcall(function()
		firetouchinterest(part, tool, 0)
		task.wait()
		firetouchinterest(part, tool, 1)
	end)
end

M.knifeCd = 0
function M.knifeAura()
	if os.clock() < M.knifeCd then
		return
	end
	local knife = M.localTool("Knife")
	local handle = knife and knife:FindFirstChild("Handle")
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not handle or not root then
		return
	end
	local hit = false
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character then
			local eroot = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if eroot and hum and hum.Health > 0 and (eroot.Position - root.Position).Magnitude <= Config.Rage.KnifeRange then
				hit = true
				task.spawn(M.touch, eroot, handle)
				if not Config.Rage.KnifeMulti then
					break
				end
			end
		end
	end
	if hit then
		M.knifeCd = os.clock() + 0.3
		knife:Activate()
	end
end

M.hb = {}
function M.restoreHitbox()
	for part, size in pairs(M.hb) do
		if part.Parent then
			part.Size = size
		end
	end
	table.clear(M.hb)
end

function M.hitboxTick()
	local cfg = Config.Rage
	if not cfg.HitboxExp then
		if next(M.hb) then
			M.restoreHitbox()
		end
		return
	end
	local s = cfg.HitboxSize
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character then
			local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local enemy = cfg.Target ~= "Murderer" or M.getRole(plr) == "Murderer"
			if hrp and hum and hum.Health > 0 and enemy then
				if not M.hb[hrp] then
					M.hb[hrp] = hrp.Size
				end
				hrp.Size = Vector3.new(s, s, s)
				hrp.CanCollide = false
			end
		end
	end
end

M.spinT = 0
function M.spinStep(dt)
	local cfg = Config.Rage
	if not cfg.Spinbot then
		return
	end
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	M.spinT += dt
	local yaw
	if cfg.SpinMode == "Jitter" then
		yaw = (M.spinT % 0.16 < 0.08) and cfg.Jitter or -cfg.Jitter
		yaw = math.rad(yaw)
	elseif cfg.SpinMode == "Random" then
		yaw = math.random() * math.pi * 2
	end
	if yaw then
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
	else
		root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(cfg.SpinSpeed * dt * 60), 0)
	end
end

function M.grabGun()
	local gunDrop = Workspace:FindFirstChild("GunDrop", true)
	local char = LP.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not gunDrop or not root then
		return
	end
	local part = gunDrop:IsA("BasePart") and gunDrop or gunDrop:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return
	end
	root.CFrame = part.CFrame + Vector3.new(0, 3, 0)
	task.wait(0.1)
	M.touch(root, part)
end

M.grabCd = 0
function M.autoGrabTick()
	if not Config.Misc.AutoGrab or os.clock() < M.grabCd or M.localTool("Gun") then
		return
	end
	if Workspace:FindFirstChild("GunDrop", true) then
		M.grabCd = os.clock() + 2
		task.spawn(M.grabGun)
	end
end

function M.teleportToRole(roleName)
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character and M.getRole(plr) == roleName then
			local eroot = plr.Character:FindFirstChild("HumanoidRootPart")
			if eroot then
				root.CFrame = eroot.CFrame + Vector3.new(0, 0, 3)
				return
			end
		end
	end
end

--// ===== murder: stalk, auto shoot, dodge =====

function M.nearestMurderer()
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character and M.getRole(plr) == "Murderer" then
			local eroot = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if eroot and hum and hum.Health > 0 then
				local d = (eroot.Position - root.Position).Magnitude
				if d < bestD then
					best, bestD = eroot, d
				end
			end
		end
	end
	return best, bestD
end

M.dodgeCd = 0
function M.murderTick()
	local cfg = Config.Murder
	if not cfg.Stalk and not cfg.AutoShoot and not cfg.Dodge then
		return
	end
	local char = LP.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	local murd, dist = M.nearestMurderer()
	if not murd then
		return
	end

	if cfg.Stalk then
		local pos = murd.Position - murd.CFrame.LookVector * cfg.StalkDist
		root.CFrame = CFrame.lookAt(Vector3.new(pos.X, root.Position.Y, pos.Z), murd.Position)
	end

	if cfg.AutoShoot and dist <= cfg.ShootRange then
		local gun = M.localTool("Gun")
		if gun then
			M.fire(gun, 0.25)
		end
	end

	if cfg.Dodge and dist <= cfg.DodgeRange and os.clock() >= M.dodgeCd then
		M.dodgeCd = os.clock() + 0.5
		local away = root.Position - murd.Position
		away = Vector3.new(away.X, 0, away.Z)
		if away.Magnitude < 0.1 then
			away = Vector3.new(1, 0, 0)
		end
		hum:MoveTo(root.Position + away.Unit * cfg.DodgeRange)
	end
end

--// ===== movement, jump, gravity, click tp =====

M.flying = false
function M.movement(hum, root)
	local m = Config.Misc
	if m.Speed then
		hum.WalkSpeed = m.WalkSpeed
	end
	if m.Bhop then
		local air = hum.FloorMaterial == Enum.Material.Air
		if not air and UIS:IsKeyDown(Enum.KeyCode.Space) then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
		if air and hum.MoveDirection.Magnitude > 0 then
			local v = root.AssemblyLinearVelocity
			local d = hum.MoveDirection * m.BhopSpeed
			root.AssemblyLinearVelocity = Vector3.new(d.X, v.Y, d.Z)
		end
	end
	if m.Fly then
		hum.PlatformStand = true
		M.flying = true
		local cam = Camera.CFrame
		local dir = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
		if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end
		root.AssemblyLinearVelocity = (dir.Magnitude > 0 and dir.Unit or Vector3.zero) * m.FlySpeed
	elseif M.flying then
		hum.PlatformStand = false
		M.flying = false
	end
end

function M.jumpTick()
	if not Config.Misc.JumpOn then
		return
	end
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.UseJumpPower = true
		hum.JumpPower = Config.Misc.JumpPower
	end
end

M.gravSet = false
M.origGrav = Workspace.Gravity
function M.gravTick()
	if Config.Misc.GravOn then
		Workspace.Gravity = Config.Misc.Gravity
		M.gravSet = true
	elseif M.gravSet then
		Workspace.Gravity = M.origGrav
		M.gravSet = false
	end
end

function M.restoreGravity()
	if M.gravSet then
		Workspace.Gravity = M.origGrav
		M.gravSet = false
	end
end

function M.clickTP()
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local inset = GuiService:GetGuiInset()
	local loc = UIS:GetMouseLocation() - inset
	local ray = Camera:ViewportPointToRay(loc.X, loc.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LP.Character }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	if hit then
		root.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0))
	end
end

track(UIS.InputBegan:Connect(function(i, gp)
	if gp or not Config.Misc.ClickTP then
		return
	end
	if i.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
		M.clickTP()
	end
end))

--// ===== invisibility (local only) =====

M.invis = { hidden = {}, char = nil, checkT = 0 }

function M.invisRelease()
	for p in pairs(M.invis.hidden) do
		if p.Parent and not (M.model and M.model.hidden and M.model.hidden[p]) then
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(M.invis.hidden)
end

function M.invisTick()
	local st = M.invis
	local char = LP.Character
	if st.char ~= char then
		M.invisRelease()
		st.char = char
	end
	if not Config.Misc.Invisible then
		if next(st.hidden) then
			M.invisRelease()
		end
		return
	end
	if not char then
		return
	end
	local now = os.clock()
	if now - st.checkT < 0.2 then
		return
	end
	st.checkT = now
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and not st.hidden[d] then
			st.hidden[d] = true
			d.LocalTransparencyModifier = 1
		end
	end
end

--// ===== world =====

M.origWorld = {
	Brightness = Lighting.Brightness,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	FogEnd = Lighting.FogEnd,
	ClockTime = Lighting.ClockTime,
	FOV = Camera.FieldOfView,
}

function M.restoreWorld()
	local o = M.origWorld
	Lighting.Brightness = o.Brightness
	Lighting.Ambient = o.Ambient
	Lighting.OutdoorAmbient = o.OutdoorAmbient
	Lighting.FogEnd = o.FogEnd
	Lighting.ClockTime = o.ClockTime
	Camera.FieldOfView = o.FOV
end

function M.worldTick()
	local w = Config.World
	if w.Fullbright then
		Lighting.Brightness = 2
		Lighting.Ambient = Color3.new(1, 1, 1)
		Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
	end
	if w.NoFog then
		Lighting.FogEnd = 100000
	end
	if w.TimeOverride then
		Lighting.ClockTime = w.Time
	end
	if w.FOVOverride then
		Camera.FieldOfView = w.FOV
	end
end

M.fx = { bloom = nil, sun = nil }

function M.fxTick()
	local v = Config.Visuals
	if v.Bloom then
		if not M.fx.bloom or not M.fx.bloom.Parent then
			M.fx.bloom = Instance.new("BloomEffect")
			M.fx.bloom.Name = "LunaBloom"
			M.fx.bloom.Parent = Lighting
		end
		M.fx.bloom.Intensity = v.BloomIntensity
		M.fx.bloom.Size = 24
		M.fx.bloom.Threshold = 0.9
	elseif M.fx.bloom then
		pcall(function() M.fx.bloom:Destroy() end)
		M.fx.bloom = nil
	end
	if v.SunRays then
		if not M.fx.sun or not M.fx.sun.Parent then
			M.fx.sun = Instance.new("SunRaysEffect")
			M.fx.sun.Name = "LunaSunRays"
			M.fx.sun.Intensity = 0.15
			M.fx.sun.Spread = 0.8
			M.fx.sun.Parent = Lighting
		end
	elseif M.fx.sun then
		pcall(function() M.fx.sun:Destroy() end)
		M.fx.sun = nil
	end
end

function M.destroyFx()
	pcall(function()
		if M.fx.bloom then M.fx.bloom:Destroy() end
		if M.fx.sun then M.fx.sun:Destroy() end
	end)
	M.fx.bloom, M.fx.sun = nil, nil
end

--// ===== esp =====

M.espDraws = {}
M.chamsCache = {}

local BONES = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}

local SINGLE = { "box", "fill", "name", "dist", "hpBack", "hpFill", "tracer", "arrow" }

function M.getDraw(plr)
	local c = M.espDraws[plr]
	if c then
		return c
	end
	c = {
		box = newDraw("Square", { Thickness = 1.5, Filled = false }),
		fill = newDraw("Square", { Filled = true, Transparency = 0.12 }),
		name = newDraw("Text", { Size = 13, Center = true, Outline = true }),
		dist = newDraw("Text", { Size = 12, Center = true, Outline = true }),
		hpBack = newDraw("Square", { Filled = true, Transparency = 0.5, Color = Color3.new(0, 0, 0) }),
		hpFill = newDraw("Square", { Filled = true }),
		tracer = newDraw("Line", { Thickness = 1 }),
		arrow = newDraw("Triangle", { Filled = true }),
		corners = {},
		bones = {},
	}
	for i = 1, 8 do
		c.corners[i] = newDraw("Line", { Thickness = 1.5 })
	end
	for i = 1, #BONES do
		c.bones[i] = newDraw("Line", { Thickness = 1 })
	end
	M.espDraws[plr] = c
	return c
end

function M.eachDraw(c, fn)
	for _, k in ipairs(SINGLE) do
		if c[k] then
			fn(c[k])
		end
	end
	for _, l in ipairs(c.corners) do
		fn(l)
	end
	for _, l in ipairs(c.bones) do
		fn(l)
	end
end

function M.hideDraws(c)
	M.eachDraw(c, function(d)
		d.Visible = false
	end)
end

function M.destroyDraws(plr)
	local c = M.espDraws[plr]
	if not c then
		return
	end
	M.eachDraw(c, function(d)
		pcall(function() d:Remove() end)
	end)
	M.espDraws[plr] = nil
end

M.gunTxt, M.fovCircle = nil, nil
M.crossLines, M.crossDot = {}, nil
if HAS_DRAWING then
	M.gunTxt = newDraw("Text", { Size = 14, Center = true, Outline = true, Text = "GUN" })
	M.fovCircle = newDraw("Circle", { Thickness = 1, NumSides = 72, Filled = false })
	for i = 1, 4 do
		M.crossLines[i] = newDraw("Line", { Thickness = 1.5 })
	end
	M.crossDot = newDraw("Circle", { Filled = true, Radius = 2, NumSides = 12 })
end

function M.espFrame()
	if not HAS_DRAWING then
		return
	end
	local v = Config.Visuals
	local vs = Camera.ViewportSize
	local center = Vector2.new(vs.X / 2, vs.Y / 2)

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LP then
			continue
		end
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		local c = M.espDraws[plr]

		if not v.Enabled or not hum or hum.Health <= 0 or not root or not head then
			if c then
				M.hideDraws(c)
			end
			continue
		end
		local dist = (root.Position - Camera.CFrame.Position).Magnitude
		if dist > v.MaxDistance then
			if c then
				M.hideDraws(c)
			end
			continue
		end
		local role = M.getRole(plr)
		if v.OnlyMurderer and role ~= "Murderer" then
			if c then
				M.hideDraws(c)
			end
			continue
		end

		c = M.getDraw(plr)
		local color = v.ColorByRole and ROLE_COLORS[role] or Config.Theme.Accent

		local top, onTop = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.9, 0))
		local bot, onBot = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))

		if onTop and onBot and top.Z > 0 then
			local h = math.abs(bot.Y - top.Y)
			local w = h * 0.55
			local cx = (top.X + bot.X) / 2
			local y = math.min(top.Y, bot.Y)
			local x = cx - w / 2
			local cornerStyle = v.BoxStyle == "Corners"

			c.box.Visible = v.Boxes and not cornerStyle
			c.box.Position = Vector2.new(x, y)
			c.box.Size = Vector2.new(w, h)
			c.box.Color = color

			c.fill.Visible = v.FillBox
			c.fill.Position = Vector2.new(x, y)
			c.fill.Size = Vector2.new(w, h)
			c.fill.Color = color

			local L = w * 0.3
			local segs = {
				{ x, y, x + L, y }, { x, y, x, y + L },
				{ x + w, y, x + w - L, y }, { x + w, y, x + w, y + L },
				{ x, y + h, x + L, y + h }, { x, y + h, x, y + h - L },
				{ x + w, y + h, x + w - L, y + h }, { x + w, y + h, x + w, y + h - L },
			}
			for i, s in ipairs(segs) do
				local l = c.corners[i]
				l.Visible = v.Boxes and cornerStyle
				l.From = Vector2.new(s[1], s[2])
				l.To = Vector2.new(s[3], s[4])
				l.Color = color
			end

			c.name.Visible = v.Names
			c.name.Position = Vector2.new(cx, y - 16)
			c.name.Text = plr.DisplayName .. "  [" .. role .. "]"
			c.name.Color = color

			c.dist.Visible = v.Distance
			c.dist.Position = Vector2.new(cx, y + h + 2)
			c.dist.Text = string.format("%dm", math.floor(dist))
			c.dist.Color = Color3.fromRGB(220, 220, 230)

			local hp = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
			c.hpBack.Visible = v.Health
			c.hpBack.Position = Vector2.new(x - 6, y)
			c.hpBack.Size = Vector2.new(3, h)
			c.hpFill.Visible = v.Health
			c.hpFill.Position = Vector2.new(x - 6, y + h * (1 - hp))
			c.hpFill.Size = Vector2.new(3, h * hp)
			c.hpFill.Color = Color3.fromRGB(255 * (1 - hp), 255 * hp, 70)

			c.tracer.Visible = v.Tracers
			c.tracer.From = Vector2.new(center.X, vs.Y)
			c.tracer.To = Vector2.new(cx, y + h)
			c.tracer.Color = color

			for i, pair in ipairs(BONES) do
				local l = c.bones[i]
				local a = char:FindFirstChild(pair[1])
				local b = char:FindFirstChild(pair[2])
				l.Visible = false
				if v.Skeleton and a and b then
					local pa, oa = Camera:WorldToViewportPoint(a.Position)
					local pb, ob = Camera:WorldToViewportPoint(b.Position)
					if oa and ob and pa.Z > 0 and pb.Z > 0 then
						l.From = Vector2.new(pa.X, pa.Y)
						l.To = Vector2.new(pb.X, pb.Y)
						l.Color = color
						l.Visible = true
					end
				end
			end
		else
			M.hideDraws(c)
			if v.Offscreen then
				local rel = Vector2.new(top.X, top.Y) - center
				if top.Z < 0 then
					rel = -rel
				end
				local ang = math.atan2(rel.Y, rel.X)
				local R = math.min(vs.X, vs.Y) * 0.42
				local function pt(a, r)
					return center + Vector2.new(math.cos(a), math.sin(a)) * r
				end
				c.arrow.PointA = pt(ang, R + 10)
				c.arrow.PointB = pt(ang + 2.5, R - 4)
				c.arrow.PointC = pt(ang - 2.5, R - 4)
				c.arrow.Color = color
				c.arrow.Visible = true
			end
		end
	end

	M.gunTxt.Visible = false
	if v.ShowGunDrop then
		local gd = Workspace:FindFirstChild("GunDrop", true)
		local part = gd and (gd:IsA("BasePart") and gd or gd:FindFirstChildWhichIsA("BasePart", true))
		if part then
			local p, on = Camera:WorldToViewportPoint(part.Position)
			if on and p.Z > 0 then
				M.gunTxt.Position = Vector2.new(p.X, p.Y)
				M.gunTxt.Color = ROLE_COLORS.Sheriff
				M.gunTxt.Visible = true
			end
		end
	end
end

function M.fovFrame()
	if not M.fovCircle then
		return
	end
	local cfg = Config.Legit
	M.fovCircle.Visible = cfg.Aim and Config.Visuals.ShowFOV
	M.fovCircle.Position = M.screenCenter()
	M.fovCircle.Radius = cfg.FOV
	M.fovCircle.Color = Config.Theme.Accent
end

function M.crosshairFrame()
	if not M.crossDot then
		return
	end
	local v = Config.Visuals
	local c = M.screenCenter()
	local g, s = v.CrosshairGap, v.CrosshairSize
	local segs = {
		{ c + Vector2.new(g, 0), c + Vector2.new(g + s, 0) },
		{ c - Vector2.new(g, 0), c - Vector2.new(g + s, 0) },
		{ c + Vector2.new(0, g), c + Vector2.new(0, g + s) },
		{ c - Vector2.new(0, g), c - Vector2.new(0, g + s) },
	}
	for i, seg in ipairs(segs) do
		local l = M.crossLines[i]
		l.From = seg[1]
		l.To = seg[2]
		l.Color = Config.Theme.Accent
		l.Visible = v.Crosshair
	end
	M.crossDot.Position = c
	M.crossDot.Color = Config.Theme.Accent
	M.crossDot.Visible = v.Crosshair and v.CrosshairDot
end

function M.chamsTick()
	local on = Config.Visuals.Enabled and Config.Visuals.Chams
	local pulse = 0.45 + math.sin(os.clock() * 3) * 0.15
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LP then
			continue
		end
		local char = plr.Character
		local c = M.chamsCache[plr]
		if c and c.char ~= char then
			pcall(function() c.hl:Destroy() end)
			M.chamsCache[plr] = nil
			c = nil
		end
		if on and char then
			if not c then
				local hl = make("Highlight", {
					Adornee = char,
					DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
					OutlineTransparency = 0,
					Parent = char,
				})
				c = { char = char, hl = hl }
				M.chamsCache[plr] = c
			end
			local col = Config.Visuals.ColorByRole and ROLE_COLORS[M.getRole(plr)] or Config.Theme.Accent
			c.hl.FillColor = col
			c.hl.OutlineColor = col
			c.hl.FillTransparency = pulse
			c.hl.Enabled = true
		elseif c then
			c.hl.Enabled = false
		end
	end
end

track(Players.PlayerRemoving:Connect(function(plr)
	M.destroyDraws(plr)
	if M.chamsCache[plr] then
		pcall(function() M.chamsCache[plr].hl:Destroy() end)
		M.chamsCache[plr] = nil
	end
end))

--// ===== custom models (client-side primitives) =====

local function mkPart(parent, name, size, color, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function U(s)
	return Vector3.new(s, s, s)
end

local function bob(t, mv)
	return mv and math.sin(t * 9) * 0.18 or math.sin(t * 2) * 0.05
end

local function at(pos, rot)
	return function(t, mv)
		return CFrame.new(pos.X, pos.Y + bob(t, mv), pos.Z) * (rot or CFrame.new())
	end
end

local function armCF(sign, t, moving)
	local swing = moving and math.sin(t * 8) * 0.25 or math.sin(t * 2) * 0.1
	return CFrame.new(sign * 1.6, 1.45, 0) * CFrame.Angles(0, 0, sign * (math.rad(10) + swing))
end

local function legCF(sign, t, moving)
	local swing = moving and math.sin(t * 8 + (sign > 0 and math.pi or 0)) * 0.35 or 0
	return CFrame.new(sign * 0.45, -1.6, 0) * CFrame.Angles(swing, 0, 0)
end

local function buildTTS()
	local m = Instance.new("Model")
	m.Name = "LunaTungTung"
	local rig = { model = m, parts = {} }
	local function add(name, size, color, cf, shape, anim)
		local p = mkPart(m, name, size, color, shape)
		table.insert(rig.parts, { p = p, cf = cf, anim = anim })
		return p
	end

	local WOOD = Color3.fromRGB(176, 108, 46)
	local WOOD2 = Color3.fromRGB(196, 124, 56)
	local DARK = Color3.fromRGB(120, 70, 30)
	local RED = Color3.fromRGB(220, 40, 40)
	local WHITE = Color3.fromRGB(245, 245, 240)
	local BLACK = Color3.fromRGB(15, 15, 15)

	add("Body", Vector3.new(3.4, 1.9, 1.9), WOOD, CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
	add("EyeL", U(0.8), WHITE, CFrame.new(-0.38, 1.75, -0.85), Enum.PartType.Ball)
	add("EyeR", U(0.8), WHITE, CFrame.new(0.38, 1.75, -0.85), Enum.PartType.Ball)
	add("PupilL", U(0.36), BLACK, CFrame.new(-0.36, 1.75, -1.2), Enum.PartType.Ball)
	add("PupilR", U(0.36), BLACK, CFrame.new(0.36, 1.75, -1.2), Enum.PartType.Ball)
	add("Mouth", Vector3.new(0.9, 0.12, 0.06), Color3.fromRGB(110, 40, 30), CFrame.new(0, 1.2, -0.98))

	for _, sign in ipairs({ -1, 1 }) do
		local side = sign < 0 and "L" or "R"
		add("Arm" .. side, Vector3.new(1.3, 0.24, 0.24), WOOD2, nil, nil, function(t, mv)
			return armCF(sign, t, mv)
		end)
		add("Hand" .. side, Vector3.new(0.35, 0.3, 0.35), DARK, nil, nil, function(t, mv)
			return armCF(sign, t, mv) * CFrame.new(sign * 0.75, 0, 0)
		end)
		add("Leg" .. side, Vector3.new(0.38, 2.0, 0.38), WOOD, nil, nil, function(t, mv)
			return legCF(sign, t, mv)
		end)
		add("Sandal" .. side, Vector3.new(0.9, 0.3, 1.6), RED, nil, nil, function(t, mv)
			return legCF(sign, t, mv) * CFrame.new(0, -1.15, -0.25)
		end)
		add("Strap" .. side, Vector3.new(0.92, 0.06, 0.3), WHITE, nil, nil, function(t, mv)
			return legCF(sign, t, mv) * CFrame.new(0, -1.02, -0.25)
		end)
	end

	m.Parent = Workspace
	rig.anchor = m
	return rig
end

local function buildKotost()
	local m = Instance.new("Model")
	m.Name = "LunaKotost"
	local rig = { model = m, parts = {} }
	local function add(name, size, color, pos, shape, rot)
		local p = mkPart(m, name, size, color, shape)
		table.insert(rig.parts, { p = p, anim = at(pos, rot) })
		return p
	end

	local WHITE_C = Color3.fromRGB(246, 244, 238)
	local ORANGE_C = Color3.fromRGB(230, 140, 60)
	local BLACK_C = Color3.fromRGB(28, 26, 26)
	local PINK_C = Color3.fromRGB(240, 150, 160)
	local BALL = Enum.PartType.Ball

	add("Body", U(4.2), ORANGE_C, Vector3.new(0, -0.6, 0), BALL)
	add("Belly", U(3.0), WHITE_C, Vector3.new(0, -1.0, -1.4), BALL)
	add("BackPatch", U(2.0), BLACK_C, Vector3.new(-0.8, 0.1, 1.2), BALL)

	add("Head", U(2.8), WHITE_C, Vector3.new(0, 1.5, -0.4), BALL)
	add("HeadBlack", U(1.8), BLACK_C, Vector3.new(-0.8, 2.0, -0.3), BALL)
	add("HeadOrange", U(1.3), ORANGE_C, Vector3.new(0.9, 2.0, -0.6), BALL)

	for _, sign in ipairs({ -1, 1 }) do
		add(sign < 0 and "EarL" or "EarR", Vector3.new(0.9, 0.9, 0.35), ORANGE_C,
			Vector3.new(sign * 0.95, 2.7, -0.5), nil, CFrame.Angles(0, 0, -sign * math.rad(35)))
	end

	for _, sign in ipairs({ -1, 1 }) do
		add(sign < 0 and "EyeL" or "EyeR", U(0.95), WHITE_C, Vector3.new(sign * 0.6, 1.75, -1.45), BALL)
		add(sign < 0 and "PupilL" or "PupilR", U(0.6), BLACK_C, Vector3.new(sign * 0.6, 1.75, -1.95), BALL)
		add(sign < 0 and "ShineL" or "ShineR", U(0.18), WHITE_C, Vector3.new(sign * 0.6 + 0.12, 1.9, -2.1), BALL)
	end

	add("Nose", U(0.32), PINK_C, Vector3.new(0, 1.4, -1.85), BALL)
	add("Mouth", Vector3.new(0.7, 0.08, 0.08), BLACK_C, Vector3.new(0, 1.2, -1.8))

	for _, sx in ipairs({ -1, 1 }) do
		for _, fz in ipairs({ -1, 1 }) do
			add("Paw", U(1.1), WHITE_C, Vector3.new(sx * 1.0, -2.2, fz * 0.8), BALL)
		end
	end

	table.insert(rig.parts, {
		p = mkPart(m, "Tail", Vector3.new(0.45, 0.45, 2.2), ORANGE_C),
		anim = function(t, mv)
			local w = math.sin(t * 3) * 0.5
			return CFrame.new(1.7, -1.0 + bob(t, mv) * 0.5, 1.8) * CFrame.Angles(0, 0.7 + w, 0) * CFrame.new(0, 0, -1.0)
		end,
	})

	m.Parent = Workspace
	rig.anchor = m
	return rig
end

local function buildSuit()
	local m = Instance.new("Model")
	m.Name = "LunaSuitAgent"
	local rig = { model = m, parts = {} }

	local BLACK_C = Color3.fromRGB(22, 22, 26)
	local SHIRT = Color3.fromRGB(245, 245, 248)
	local SKIN = Color3.fromRGB(226, 180, 150)
	local HAIR = Color3.fromRGB(70, 45, 30)
	local SHOE = Color3.fromRGB(18, 18, 18)
	local WHITE_C = Color3.fromRGB(250, 250, 250)
	local EYE = Color3.fromRGB(40, 40, 40)

	local function add(name, size, color, pos, shape)
		local p = mkPart(m, name, size, color, shape)
		table.insert(rig.parts, { p = p, anim = at(pos) })
		return p
	end

	add("Torso", Vector3.new(2.2, 2.4, 1.2), BLACK_C, Vector3.new(0, 0.4, 0))
	add("Shirt", Vector3.new(0.9, 2.2, 0.1), SHIRT, Vector3.new(0, 0.4, -0.62))
	add("Neck", Vector3.new(0.7, 0.5, 0.7), SKIN, Vector3.new(0, 1.85, 0))
	add("Head", Vector3.new(1.6, 1.6, 1.5), SKIN, Vector3.new(0, 2.8, 0))
	add("Hair", Vector3.new(1.7, 0.45, 1.6), HAIR, Vector3.new(0, 3.6, 0))
	for _, sx in ipairs({ -1, 1 }) do
		add(sx < 0 and "EyeL" or "EyeR", Vector3.new(0.3, 0.3, 0.1), WHITE_C, Vector3.new(sx * 0.38, 2.9, -0.78))
		add(sx < 0 and "PupL" or "PupR", Vector3.new(0.15, 0.15, 0.1), EYE, Vector3.new(sx * 0.38, 2.9, -0.82))
	end

	for _, sx in ipairs({ -1, 1 }) do
		local ph = sx > 0 and math.pi or 0
		local arm = mkPart(m, sx < 0 and "ArmL" or "ArmR", Vector3.new(0.6, 2.2, 0.6), BLACK_C)
		table.insert(rig.parts, { p = arm, anim = function(t, mv)
			local s = mv and math.sin(t * 8 + ph) * 0.4 or 0
			return CFrame.new(sx * 1.5, 0.3, 0) * CFrame.Angles(s, 0, 0)
		end })
		local hand = mkPart(m, sx < 0 and "HandL" or "HandR", Vector3.new(0.5, 0.5, 0.5), SKIN)
		table.insert(rig.parts, { p = hand, anim = function(t, mv)
			local s = mv and math.sin(t * 8 + ph) * 0.4 or 0
			return CFrame.new(sx * 1.5, -0.9, 0) * CFrame.Angles(s, 0, 0)
		end })
		local leg = mkPart(m, sx < 0 and "LegL" or "LegR", Vector3.new(0.8, 2.2, 0.8), BLACK_C)
		table.insert(rig.parts, { p = leg, anim = function(t, mv)
			local s = mv and math.sin(t * 8 - ph) * 0.35 or 0
			return CFrame.new(sx * 0.5, -1.9, 0) * CFrame.Angles(s, 0, 0)
		end })
		local shoe = mkPart(m, sx < 0 and "ShoeL" or "ShoeR", Vector3.new(0.9, 0.4, 1.4), SHOE)
		table.insert(rig.parts, { p = shoe, anim = function(t, mv)
			local s = mv and math.sin(t * 8 - ph) * 0.35 or 0
			return CFrame.new(sx * 0.5, -3.2, -0.2) * CFrame.Angles(s, 0, 0)
		end })
	end

	m.Parent = Workspace
	rig.anchor = m
	return rig
end

local MODEL_BUILDERS = {
	["Tung Tung Sahur"] = buildTTS,
	["Kotost"] = buildKotost,
	["Suit Agent"] = buildSuit,
}

M.model = { name = nil, rig = nil, hidden = {} }

function M.restoreCharVisibility()
	for p in pairs(M.model.hidden) do
		if p.Parent then
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(M.model.hidden)
end

function M.releaseModel()
	if M.model.rig then
		pcall(function() M.model.rig.model:Destroy() end)
	end
	M.model.rig = nil
	M.model.name = nil
	M.restoreCharVisibility()
end

function M.modelTick()
	local want = Config.Settings.Model
	if want == "Off" or not MODEL_BUILDERS[want] then
		if M.model.rig then
			M.releaseModel()
		end
		return
	end
	local char = LP.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	if M.model.name ~= want then
		M.releaseModel()
		M.model.rig = MODEL_BUILDERS[want]()
		M.model.name = want
	end
	local rig = M.model.rig
	if not rig then
		return
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and not M.model.hidden[d] then
			M.model.hidden[d] = true
			d.LocalTransparencyModifier = 1
		end
	end
	local t = os.clock()
	local moving = hum.MoveDirection.Magnitude > 0.1
	local base = root.CFrame
	for _, e in ipairs(rig.parts) do
		local cf = e.anim and e.anim(t, moving) or e.cf
		if cf then
			e.p.CFrame = base * cf
		end
	end
end

--// ===== hand shader =====

local HAND_NAMES = {
	LeftHand = true, RightHand = true, LeftLowerArm = true, RightLowerArm = true,
	["Left Arm"] = true, ["Right Arm"] = true,
}
local HAND_MATERIALS = {
	Holo = Enum.Material.ForceField, Neon = Enum.Material.Neon,
	Glass = Enum.Material.Glass, Pulse = Enum.Material.Neon,
}

M.handOrig = {}

function M.restoreHands()
	for part, o in pairs(M.handOrig) do
		if part.Parent then
			part.Material = o.Material
			part.Color = o.Color
			part.Reflectance = o.Reflectance
			part.Transparency = o.Transparency
		end
		M.handOrig[part] = nil
	end
end

function M.handTick()
	local v = Config.Visuals
	if not v.HandShader then
		if next(M.handOrig) then
			M.restoreHands()
		end
		return
	end
	local char = LP.Character
	if not char then
		return
	end
	local col = Config.Theme.Accent
	if v.HandMode == "Pulse" then
		col = Color3.fromHSV((os.clock() * 0.2) % 1, 0.6, 1)
	end
	for _, p in ipairs(char:GetChildren()) do
		if p:IsA("BasePart") and HAND_NAMES[p.Name] then
			if not M.handOrig[p] then
				M.handOrig[p] = {
					Material = p.Material, Color = p.Color,
					Reflectance = p.Reflectance, Transparency = p.Transparency,
				}
			end
			p.Material = HAND_MATERIALS[v.HandMode] or Enum.Material.ForceField
			p.Color = col
			p.Reflectance = v.HandMode == "Glass" and 0.35 or 0
			p.Transparency = v.HandMode == "Glass" and 0.3 or 0
		end
	end
end

--// ===== sky =====

local SKY_PRESETS = {
	Night = {
		Atmo = { Density = 0.35, Offset = 0, Color = Color3.fromRGB(60, 70, 120), Decay = Color3.fromRGB(25, 30, 70), Glare = 0, Haze = 2 },
		CC = { Tint = Color3.fromRGB(170, 190, 255), Sat = -0.25, Con = 0.15 },
	},
	Sunset = {
		Atmo = { Density = 0.4, Offset = 0.3, Color = Color3.fromRGB(255, 160, 100), Decay = Color3.fromRGB(140, 70, 100), Glare = 0.6, Haze = 2.5 },
		CC = { Tint = Color3.fromRGB(255, 220, 190), Sat = 0.15, Con = 0.1 },
	},
	Toxic = {
		Atmo = { Density = 0.35, Offset = 0, Color = Color3.fromRGB(130, 255, 90), Decay = Color3.fromRGB(40, 110, 30), Glare = 0.4, Haze = 3 },
		CC = { Tint = Color3.fromRGB(200, 255, 170), Sat = 0.2, Con = 0.1 },
	},
	Void = {
		Atmo = { Density = 0.7, Offset = 0, Color = Color3.fromRGB(25, 0, 40), Decay = Color3.fromRGB(70, 0, 95), Glare = 0, Haze = 0 },
		CC = { Tint = Color3.fromRGB(200, 160, 255), Sat = -0.4, Con = 0.3 },
	},
}

M.sky = {
	mode = "Off",
	atmo = nil, atmoOwned = false, atmoOrig = nil,
	cc = nil,
	skyObj = nil,
	hiddenSkies = {},
	checkT = 0,
}

function M.skyOff()
	local s = M.sky
	if s.atmo then
		if s.atmoOwned then
			pcall(function() s.atmo:Destroy() end)
		elseif s.atmoOrig then
			for k, v in pairs(s.atmoOrig) do
				pcall(function() s.atmo[k] = v end)
			end
		end
	end
	s.atmo, s.atmoOwned, s.atmoOrig = nil, false, nil
	if s.cc then
		pcall(function() s.cc:Destroy() end)
		s.cc = nil
	end
	if s.skyObj then
		pcall(function() s.skyObj:Destroy() end)
		s.skyObj = nil
	end
	for _, sk in ipairs(s.hiddenSkies) do
		pcall(function() sk.Parent = Lighting end)
	end
	s.hiddenSkies = {}
	s.mode = "Off"
end

local function ensureAtmo(preset)
	local s = M.sky
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		s.atmoOrig = {}
		for k in pairs(preset.Atmo) do
			s.atmoOrig[k] = atmo[k]
		end
		s.atmoOwned = false
	else
		atmo = Instance.new("Atmosphere")
		atmo.Name = "LunaAtmosphere"
		s.atmoOwned = true
	end
	for k, v in pairs(preset.Atmo) do
		pcall(function() atmo[k] = v end)
	end
	atmo.Parent = Lighting
	s.atmo = atmo
end

local function ensureCC(preset)
	local s = M.sky
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "LunaColorCorrection"
	cc.TintColor = preset.CC.Tint
	cc.Saturation = preset.CC.Sat
	cc.Contrast = preset.CC.Con
	cc.Parent = Lighting
	s.cc = cc
end

function M.skyApply(mode)
	M.skyOff()
	M.sky.mode = mode
	if mode == "Off" then
		return
	end
	if mode == "Skybox" then
		local ids = Config.Visuals.SkyIds
		if not ids then
			return
		end
		for _, sk in ipairs(Lighting:GetChildren()) do
			if sk:IsA("Sky") then
				table.insert(M.sky.hiddenSkies, sk)
				sk.Parent = nil
			end
		end
		local sky = Instance.new("Sky")
		sky.Name = "LunaSky"
		for face, id in pairs(ids) do
			sky[face] = "rbxassetid://" .. tostring(id)
		end
		sky.Parent = Lighting
		M.sky.skyObj = sky
		return
	end
	local preset = SKY_PRESETS[mode]
	if not preset then
		return
	end
	ensureAtmo(preset)
	ensureCC(preset)
end

function M.skyTick()
	local s = M.sky
	local want = Config.Visuals.SkyMode
	if want ~= s.mode then
		M.skyApply(want)
		return
	end
	local now = os.clock()
	if now - s.checkT < 1 then
		return
	end
	s.checkT = now
	if s.mode == "Off" or s.mode == "Skybox" then
		return
	end
	local preset = SKY_PRESETS[s.mode]
	if not preset then
		return
	end
	if not s.atmo or not s.atmo.Parent then
		ensureAtmo(preset)
	end
	if not s.cc or not s.cc.Parent then
		ensureCC(preset)
	end
	for k, v in pairs(preset.Atmo) do
		if s.atmo and s.atmo[k] ~= v and s.atmoOwned then
			pcall(function() s.atmo[k] = v end)
		end
	end
end

--// ===== avatar: fake headless + korblox =====

M.avatar = { hidden = {}, decals = {}, char = nil, headless = false, korblox = false, korb = nil }

function M.cleanupAvatar()
	local a = M.avatar
	for p in pairs(a.hidden) do
		if p.Parent then
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(a.hidden)
	for d, t in pairs(a.decals) do
		if d.Parent then
			d.Transparency = t
		end
	end
	table.clear(a.decals)
	if a.korb then
		pcall(function() a.korb:Destroy() end)
	end
	a.korb = nil
end

function M.avatarTick()
	local a = M.avatar
	local char = LP.Character
	local cfg = Config.Avatar
	if a.char ~= char or a.headless ~= cfg.Headless or a.korblox ~= cfg.Korblox then
		M.cleanupAvatar()
		a.char, a.headless, a.korblox = char, cfg.Headless, cfg.Korblox
	end
	if not char then
		return
	end
	if cfg.Headless then
		local head = char:FindFirstChild("Head")
		if head then
			a.hidden[head] = true
			head.LocalTransparencyModifier = 1
			for _, c in ipairs(head:GetChildren()) do
				if c:IsA("Decal") and a.decals[c] == nil then
					a.decals[c] = c.Transparency
					c.Transparency = 1
				end
			end
		end
		for _, acc in ipairs(char:GetChildren()) do
			if acc:IsA("Accessory") then
				local h = acc:FindFirstChild("Handle")
				if h then
					a.hidden[h] = true
					h.LocalTransparencyModifier = 1
				end
			end
		end
	end
	if cfg.Korblox and not a.korb then
		local lower = char:FindFirstChild("RightLowerLeg") or char:FindFirstChild("Right Leg")
		local foot = char:FindFirstChild("RightFoot")
		if lower then
			for _, p in ipairs({ lower, foot }) do
				if p then
					a.hidden[p] = true
					p.LocalTransparencyModifier = 1
				end
			end
			local ok, mesh = pcall(function()
				local m = Instance.new("MeshPart")
				m.Name = "LunaKorblox"
				m.MeshId = "rbxassetid://" .. cfg.KorbloxMesh
				m.TextureID = "rbxassetid://" .. cfg.KorbloxTex
				m.CanCollide = false
				m.Massless = true
				m.CFrame = lower.CFrame * CFrame.new(cfg.KorbloxOffset)
				m.Parent = char
				local w = Instance.new("WeldConstraint")
				w.Part0 = lower
				w.Part1 = m
				w.Parent = m
				return m
			end)
			a.korb = ok and mesh or nil
		end
	end
end

--// ===== AC bypass =====

M.hookmm = hookmetamethod
M.wrapC = newcclosure or function(f) return f end
M.checkc = checkcaller or function() return true end
M.getncm = getnamecallmethod or function() return "" end
M.acHum = nil
M.acHooked = false
M.SPOOF = { WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2 }

function M.acTrackChar(char)
	M.acHum = char and char:WaitForChild("Humanoid", 10) or nil
end

track(LP.CharacterAdded:Connect(M.acTrackChar))
if LP.Character then
	task.spawn(M.acTrackChar, LP.Character)
end

function M.acInstall()
	if M.acHooked then
		return true
	end
	if not M.hookmm then
		return false
	end
	M.acHooked = true
	local oldNC
	oldNC = M.hookmm(game, "__namecall", M.wrapC(function(self, ...)
		if Config.AC.Enabled and Config.AC.AntiKick and self == LP and M.getncm() == "Kick" then
			return
		end
		return oldNC(self, ...)
	end))
	local oldIdx
	oldIdx = M.hookmm(game, "__index", M.wrapC(function(self, k)
		if Config.AC.Enabled and Config.AC.Spoof and not M.checkc() and self == M.acHum and M.SPOOF[k] ~= nil then
			return M.SPOOF[k]
		end
		return oldIdx(self, k)
	end))
	return true
end

local okAC, acRes = pcall(M.acInstall)
local acSupported = okAC and acRes or false
if not okAC then
	warn("[LunaSense] AC bypass unavailable: " .. tostring(acRes))
end

--// ===== rejoin =====

function M.rejoinSame()
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
	end)
	if not ok then
		pcall(function()
			TeleportService:Teleport(game.PlaceId, LP)
		end)
	end
end

--// ===== extras =====

M.ex = {
	warn = nil,
	spectIdx = 0,
	coinCd = 0,
	boosted = {},
	origZoom = 128,
	origShadows = Lighting.GlobalShadows,
}
pcall(function()
	M.ex.origZoom = LP.CameraMaxZoomDistance
end)

function M.warnTick()
	M.ex.warn = nil
	if not Config.Extra.MurdererWarn then
		return
	end
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character and M.getRole(plr) == "Murderer" then
			local eroot = plr.Character:FindFirstChild("HumanoidRootPart")
			if eroot then
				local d = (eroot.Position - root.Position).Magnitude
				if d < 60 then
					M.ex.warn = string.format("murderer %dm", math.floor(d))
					return
				end
			end
		end
	end
end

function M.roleLines()
	local out = {}
	if not Config.Extra.RoleList then
		return out
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local r = M.getRole(plr)
		table.insert(out, { plr.DisplayName .. "  " .. r, ROLE_COLORS[r] })
	end
	return out
end

function M.autoCoinsTick()
	if not Config.Extra.AutoCoins or os.clock() < M.ex.coinCd then
		return
	end
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	local box = Workspace:FindFirstChild("CoinContainer", true)
	if not root or not box then
		return
	end
	local coin = box:FindFirstChildWhichIsA("BasePart", true)
	if not coin then
		return
	end
	M.ex.coinCd = os.clock() + 0.35
	root.CFrame = coin.CFrame + Vector3.new(0, 2, 0)
	M.touch(root, coin)
end

function M.setBoost(on)
	if on then
		for _, d in ipairs(Workspace:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
				if M.ex.boosted[d] == nil then
					M.ex.boosted[d] = d.Enabled
				end
				d.Enabled = false
			end
		end
	else
		for d, was in pairs(M.ex.boosted) do
			if d.Parent then
				d.Enabled = was
			end
		end
		table.clear(M.ex.boosted)
	end
end

function M.setInfZoom(on)
	pcall(function()
		LP.CameraMaxZoomDistance = on and 100000 or M.ex.origZoom
	end)
end

function M.setShadows(on)
	Lighting.GlobalShadows = on and false or M.ex.origShadows
end

function M.spectateNext()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid") then
			table.insert(list, plr)
		end
	end
	M.ex.spectIdx += 1
	if M.ex.spectIdx > #list then
		M.ex.spectIdx = 0
		Camera.CameraSubject = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
		return "spectate: off"
	end
	local target = list[M.ex.spectIdx]
	Camera.CameraSubject = target.Character:FindFirstChildOfClass("Humanoid")
	return "spectate: " .. target.DisplayName
end

function M.resetSpectate()
	M.ex.spectIdx = 0
	pcall(function()
		Camera.CameraSubject = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	end)
end

--// ===== weapons: Kill (murderer) / Fling (innocent) =====

function M.weaponTargets(radius)
	local out = {}
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return out
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character then
			local eroot = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if eroot and hum and hum.Health > 0 then
				local d = (eroot.Position - root.Position).Magnitude
				if d <= radius then
					table.insert(out, { plr = plr, root = eroot, dist = d })
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.dist < b.dist
	end)
	return out
end

function M.flingTarget(t)
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root or not t or not t.root.Parent then
		return
	end
	local saved = root.CFrame
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.4 and t.root.Parent and root.Parent do
			root.CFrame = t.root.CFrame
			root.AssemblyAngularVelocity = Vector3.new(0, 400, 0)
			task.wait()
		end
		pcall(function()
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = saved
		end)
	end)
end

function M.weaponUse(key)
	local radius = Config.Weapons.Radius[key] or 20
	local list = M.weaponTargets(radius)
	if #list == 0 then
		return "no targets in " .. radius .. "m"
	end
	if Config.Weapons.Mode == "Nearest" then
		list = { list[1] }
	end

	if M.getRole(LP) == "Murderer" then
		local knife = M.localTool("Knife")
		local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
		if not knife and hum then
			local bp = LP:FindFirstChildOfClass("Backpack")
			local k2 = bp and bp:FindFirstChild("Knife")
			if k2 then
				hum:EquipTool(k2)
				knife = k2
			end
		end
		local handle = knife and knife:FindFirstChild("Handle")
		if not handle then
			return "no knife"
		end
		knife:Activate()
		for _, t in ipairs(list) do
			task.spawn(M.touch, t.root, handle)
		end
		return "kill: " .. #list
	end

	M.flingTarget(list[1])
	return "fling: " .. list[1].plr.DisplayName
end

--// ===== hud =====

local gui = make("ScreenGui", {
	Name = "LunaSense",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
if not pcall(function() gui.Parent = CoreGui end) then
	gui.Parent = LP:WaitForChild("PlayerGui")
end

local wm = make("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 14),
	Size = UDim2.fromOffset(400, 26),
	BackgroundColor3 = Color3.fromRGB(19, 20, 23),
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	TextColor3 = Color3.fromRGB(225, 225, 235),
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	Visible = false,
	Parent = gui,
})
corner(wm, 6)
local wmStroke = make("UIStroke", { Thickness = 1, Color = Color3.fromRGB(42, 43, 50), Parent = wm })
accent(wmStroke, "Color")

local kbFrame = make("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.fromOffset(170, 30),
	BackgroundColor3 = Color3.fromRGB(19, 20, 23),
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	AutomaticSize = Enum.AutomaticSize.Y,
	Visible = false,
	Parent = gui,
})
corner(kbFrame, 6)
make("UIStroke", { Thickness = 1, Color = Color3.fromRGB(42, 43, 50), Parent = kbFrame })
make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder, Parent = kbFrame })
make("UIPadding", {
	PaddingTop = UDim.new(0, 8),
	PaddingBottom = UDim.new(0, 8),
	PaddingLeft = UDim.new(0, 10),
	PaddingRight = UDim.new(0, 10),
	Parent = kbFrame,
})
make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 16),
	BackgroundTransparency = 1,
	Text = "ACTIVE",
	TextColor3 = Color3.fromRGB(110, 110, 128),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextXAlignment = Enum.TextXAlignment.Left,
	LayoutOrder = 0,
	Parent = kbFrame,
})

function M.refreshKeybinds()
	for _, ch in ipairs(kbFrame:GetChildren()) do
		if ch:IsA("TextLabel") and ch.LayoutOrder > 0 then
			ch:Destroy()
		end
	end
	local entries = {
		{ "Rage aim", Config.Rage.Aim },
		{ "Knife aura", Config.Rage.KnifeAura },
		{ "Hitbox exp", Config.Rage.HitboxExp },
		{ "Spinbot", Config.Rage.Spinbot },
		{ "Stalk murderer", Config.Murder.Stalk },
		{ "Auto shoot murderer", Config.Murder.AutoShoot },
		{ "Dodge murderer", Config.Murder.Dodge },
		{ "Legit aim", Config.Legit.Aim },
		{ "Triggerbot", Config.Legit.Triggerbot },
		{ "ESP", Config.Visuals.Enabled },
		{ "Chams", Config.Visuals.Chams },
		{ "Hand shader", Config.Visuals.HandShader },
		{ "Sky: " .. Config.Visuals.SkyMode, Config.Visuals.SkyMode ~= "Off" },
		{ "Bloom", Config.Visuals.Bloom },
		{ "Sun rays", Config.Visuals.SunRays },
		{ "Model: " .. Config.Settings.Model, Config.Settings.Model ~= "Off" },
		{ "Headless", Config.Avatar.Headless },
		{ "Korblox", Config.Avatar.Korblox },
		{ "Bhop", Config.Misc.Bhop },
		{ "Fly", Config.Misc.Fly },
		{ "Noclip", Config.Misc.Noclip },
		{ "Speed", Config.Misc.Speed },
		{ "Jump power", Config.Misc.JumpOn },
		{ "Gravity", Config.Misc.GravOn },
		{ "Click TP", Config.Misc.ClickTP },
		{ "Invisible", Config.Misc.Invisible },
		{ "Infinite jump", Config.Misc.InfJump },
		{ "Fullbright", Config.World.Fullbright },
		{ "No shadows", Config.Extra.NoShadows },
		{ "Infinite zoom", Config.Extra.InfZoom },
		{ "FPS boost", Config.Extra.FpsBoost },
		{ "Auto coins", Config.Extra.AutoCoins },
		{ "AC bypass", Config.AC.Enabled },
	}
	local order = 1
	for _, e in ipairs(entries) do
		if e[2] then
			make("TextLabel", {
				Size = UDim2.new(1, 0, 0, 16),
				BackgroundTransparency = 1,
				Text = e[1],
				TextColor3 = Config.Theme.Accent,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = order,
				Parent = kbFrame,
			})
			order += 1
		end
	end
	if M.ex.warn then
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = "! " .. M.ex.warn,
			TextColor3 = ROLE_COLORS.Murderer,
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order,
			Parent = kbFrame,
		})
		order += 1
	end
	for _, l in ipairs(M.roleLines()) do
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = l[1],
			TextColor3 = l[2],
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order,
			Parent = kbFrame,
		})
		order += 1
	end
end

M.fpsSmooth, M.hudAccum, M.rbAccum = 60, 0, 0
function M.hudTick(dt)
	M.fpsSmooth = M.fpsSmooth * 0.9 + (1 / math.max(dt, 1e-4)) * 0.1
	M.hudAccum += dt
	if M.hudAccum < 0.25 then
		return
	end
	M.hudAccum = 0
	local ok, ping = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	ping = ok and math.floor(ping) or 0
	wm.Text = string.format("LunaSense  |  %s  |  %d fps  |  %d ms", LP.DisplayName, math.floor(M.fpsSmooth), ping)
	wm.Visible = Config.Visuals.Watermark
	kbFrame.Visible = Config.Visuals.KeybindList
	M.refreshKeybinds()
end

function M.rainbowTick(dt)
	if not Config.Visuals.Rainbow then
		return
	end
	M.rbAccum += dt
	if M.rbAccum < 0.1 then
		return
	end
	M.rbAccum = 0
	setAccent(Color3.fromHSV((os.clock() * 0.15) % 1, 0.55, 1))
end

--// ===== runners + loops (own scope to keep main under the 200-local limit) =====

do
	local runRage = safe("rage", M.rageStep)
	local runLegit = safe("legit", M.legitStep)
	local runTrigger = safe("trigger", M.triggerStep)
	local runEsp = safe("esp", M.espFrame)
	local runFov = safe("fov", M.fovFrame)
	local runCross = safe("crosshair", M.crosshairFrame)
	local runModel = safe("model", M.modelTick)
	local runKnife = safe("knife", M.knifeAura)
	local runHit = safe("hitbox", M.hitboxTick)
	local runInvis = safe("invis", M.invisTick)
	local runSpin = safe("spin", M.spinStep)
	local runMurder = safe("murder", M.murderTick)
	local runGrab = safe("autograb", M.autoGrabTick)
	local runCoins = safe("coins", M.autoCoinsTick)
	local runWarn = safe("warn", M.warnTick)
	local runWorld = safe("world", M.worldTick)
	local runFx = safe("fx", M.fxTick)
	local runGrav = safe("gravity", M.gravTick)
	local runJump = safe("jump", M.jumpTick)
	local runChams = safe("chams", M.chamsTick)
	local runHands = safe("hands", M.handTick)
	local runSky = safe("sky", M.skyTick)
	local runAvatar = safe("avatar", M.avatarTick)
	local runHud = safe("hud", M.hudTick)
	local runRainbow = safe("rainbow", M.rainbowTick)
	local runMovement = safe("movement", function()
		local char = LP.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and root then
			M.movement(hum, root)
		end
	end)

	track(RunService.RenderStepped:Connect(function(dt)
		runRage(dt)
		runLegit(dt)
		runTrigger()
		runEsp()
		runFov()
		runCross()
		runModel(dt)
		if Config.World.FOVOverride then
			Camera.FieldOfView = Config.World.FOV
		end
	end))

	track(RunService.Heartbeat:Connect(function(dt)
		runMovement()
		runSpin(dt)
		runMurder()
		if Config.Rage.KnifeAura then
			task.spawn(runKnife)
		end
		runHit()
		runInvis()
		runGrab()
		runCoins()
		runWarn()
		runWorld()
		runFx()
		runGrav()
		runJump()
		runChams()
		runHands()
		runSky()
		runAvatar()
		runHud(dt)
		runRainbow(dt)
	end))

	track(RunService.Stepped:Connect(function()
		if not Config.Misc.Noclip or not LP.Character then
			return
		end
		for _, p in ipairs(LP.Character:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
	end))

	track(UIS.JumpRequest:Connect(function()
		if not Config.Misc.InfJump then
			return
		end
		local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end))

	track(LP.Idled:Connect(function()
		if Config.Misc.AntiAFK then
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end
	end))

	track(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		Camera = Workspace.CurrentCamera
	end))
end

--// ===== gui: main window =====

local unload

do
	local T = {
		Window = Color3.fromRGB(19, 20, 23),
		Panel = Color3.fromRGB(26, 27, 31),
		Field = Color3.fromRGB(34, 35, 41),
		Stroke = Color3.fromRGB(42, 43, 50),
		Off = Color3.fromRGB(52, 53, 60),
		Text = Color3.fromRGB(228, 228, 234),
		SubText = Color3.fromRGB(132, 134, 144),
	}

	local TAB_W, TAB_GAP, TAB_X = 82, 4, 14
	local tabNames = { "Rage", "Legit", "Visuals", "Misc", "Weapons", "Settings", "Credits" }

	local main = make("Frame", {
		Name = "Main",
		Size = UDim2.fromOffset(640, 470),
		Position = UDim2.new(0.5, -320, 0.5, -235),
		BackgroundColor3 = T.Window,
		BorderSizePixel = 0,
		Visible = false,
		Parent = gui,
	})
	corner(main, 8)
	make("UIStroke", { Thickness = 1, Color = T.Stroke, Parent = main })

	local function toggleMenu()
		main.Visible = not main.Visible
	end
	wm.MouseButton1Click:Connect(toggleMenu)
	track(UIS.InputBegan:Connect(function(i, gp)
		if gp then
			return
		end
		if i.KeyCode == Enum.KeyCode.Insert then
			toggleMenu()
		end
	end))

	--// header

	local header = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = main })
	local logo = make("Frame", {
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.fromOffset(14, 12),
		BorderSizePixel = 0,
		Parent = header,
	})
	corner(logo, 5)
	accent(logo, "BackgroundColor3")
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "L",
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		Parent = logo,
	})
	make("TextLabel", {
		Position = UDim2.fromOffset(42, 0),
		Size = UDim2.fromOffset(120, 44),
		BackgroundTransparency = 1,
		Text = "LunaSense",
		TextColor3 = T.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = header,
	})
	local freeBadge = make("Frame", {
		Position = UDim2.fromOffset(122, 15),
		Size = UDim2.fromOffset(34, 15),
		BorderSizePixel = 0,
		Parent = header,
	})
	corner(freeBadge, 4)
	accent(freeBadge, "BackgroundColor3")
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "Free",
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		Parent = freeBadge,
	})
	make("TextLabel", {
		Position = UDim2.fromOffset(160, 0),
		Size = UDim2.fromOffset(240, 44),
		BackgroundTransparency = 1,
		Text = "Murder Mystery 2  ·  Release",
		TextColor3 = T.SubText,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = header,
	})
	local closeBtn = make("TextButton", {
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.new(1, -34, 0, 10),
		BackgroundColor3 = T.Field,
		Text = "×",
		TextColor3 = T.SubText,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		AutoButtonColor = false,
		Parent = header,
	})
	corner(closeBtn, 5)
	closeBtn.MouseButton1Click:Connect(function()
		main.Visible = false
	end)

	make("Frame", {
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = T.Stroke,
		BorderSizePixel = 0,
		Parent = main,
	})

	local dragging, dragStart, startPos = false, nil, nil
	header.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = i.Position
			startPos = main.Position
		end
	end)
	track(UIS.InputChanged:Connect(function(i)
		if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
			local d = i.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end))

	--// tabs

	local tabBar = make("Frame", {
		Position = UDim2.fromOffset(0, 45),
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
		Parent = main,
	})
	local underline = make("Frame", {
		Position = UDim2.fromOffset(TAB_X, 33),
		Size = UDim2.fromOffset(TAB_W, 2),
		BorderSizePixel = 0,
		Parent = tabBar,
	})
	corner(underline, 1)
	accent(underline, "BackgroundColor3")

	local body = make("Frame", {
		Position = UDim2.fromOffset(0, 82),
		Size = UDim2.new(1, 0, 1, -82),
		BackgroundTransparency = 1,
		Parent = main,
	})

	local tabBtns, cols = {}, {}
	local activeTab = "Rage"

	local function applyTabs()
		local idx = table.find(tabNames, activeTab) or 1
		for name, t in pairs(tabBtns) do
			local on = name == activeTab
			t.page.Visible = on
			TweenService:Create(t.btn, TweenInfo.new(0.2), {
				TextColor3 = on and T.Text or T.SubText,
			}):Play()
		end
		TweenService:Create(underline, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {
			Position = UDim2.fromOffset(TAB_X + (idx - 1) * (TAB_W + TAB_GAP), 33),
		}):Play()
	end

	for i, name in ipairs(tabNames) do
		local btn = make("TextButton", {
			Position = UDim2.fromOffset(TAB_X + (i - 1) * (TAB_W + TAB_GAP), 2),
			Size = UDim2.fromOffset(TAB_W, 30),
			BackgroundTransparency = 1,
			Text = name,
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			TextColor3 = T.SubText,
			AutoButtonColor = false,
			Parent = tabBar,
		})
		local page = make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = body,
		})
		local left = make("ScrollingFrame", {
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.new(0.5, -18, 1, -16),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = T.Off,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			Parent = page,
		})
		local right = make("ScrollingFrame", {
			Position = UDim2.new(0.5, 6, 0, 8),
			Size = UDim2.new(0.5, -18, 1, -16),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = T.Off,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			Parent = page,
		})
		make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left })
		make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = right })

		tabBtns[name] = { btn = btn, page = page }
		cols[name] = { left = left, right = right }

		btn.MouseButton1Click:Connect(function()
			activeTab = name
			applyTabs()
		end)
	end

	--// controls

	local function ord(g)
		local n = (g:GetAttribute("n") or 0) + 1
		g:SetAttribute("n", n)
		return n
	end

	local function group(col, title)
		local f = make("Frame", {
			Size = UDim2.new(1, -4, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = T.Panel,
			BorderSizePixel = 0,
			Parent = col,
		})
		corner(f, 6)
		make("UIStroke", { Thickness = 1, Color = T.Stroke, Parent = f })
		make("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
			Parent = f,
		})
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f })
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = string.upper(title),
			TextColor3 = T.SubText,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 0,
			Parent = f,
		})
		return f
	end

	local function ctrl(g, h)
		return make("TextButton", {
			Size = UDim2.new(1, 0, 0, h),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = ord(g),
			Parent = g,
		})
	end

	local function toggle(g, text, tbl, key, cb)
		local r = ctrl(g, 22)
		local lbl = make("TextLabel", {
			Size = UDim2.new(1, -26, 1, 0),
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = T.Text,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = r,
		})
		local box = make("Frame", {
			Size = UDim2.fromOffset(14, 14),
			Position = UDim2.new(1, -14, 0.5, -7),
			BackgroundColor3 = T.Off,
			BorderSizePixel = 0,
			Parent = r,
		})
		corner(box, 4)
		local function refresh()
			local on = tbl[key]
			TweenService:Create(box, TweenInfo.new(0.15), {
				BackgroundColor3 = on and Config.Theme.Accent or T.Off,
			}):Play()
			TweenService:Create(lbl, TweenInfo.new(0.15), {
				TextColor3 = on and T.Text or T.SubText,
			}):Play()
		end
		table.insert(refreshers, refresh)
		refresh()
		r.MouseButton1Click:Connect(function()
			tbl[key] = not tbl[key]
			refresh()
			if cb then
				cb(tbl[key])
			end
		end)
	end

	local function slider(g, text, tbl, key, min, max, step)
		local r = make("Frame", {
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundTransparency = 1,
			LayoutOrder = ord(g),
			Parent = g,
		})
		make("TextLabel", {
			Size = UDim2.new(1, -60, 0, 14),
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = T.SubText,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = r,
		})
		local valL = make("TextLabel", {
			Position = UDim2.new(1, -60, 0, 0),
			Size = UDim2.new(0, 60, 0, 14),
			BackgroundTransparency = 1,
			TextColor3 = T.Text,
			Font = Enum.Font.Code,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = r,
		})
		local bar = make("Frame", {
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 4),
			BackgroundColor3 = T.Off,
			BorderSizePixel = 0,
			Parent = r,
		})
		corner(bar, 2)
		local fill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, Parent = bar })
		corner(fill, 2)
		accent(fill, "BackgroundColor3")
		local hit = make("TextButton", {
			Position = UDim2.fromOffset(0, 14),
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Parent = r,
		})

		local function show()
			local v = tbl[key]
			fill.Size = UDim2.new((v - min) / (max - min), 0, 1, 0)
			valL.Text = step < 1 and string.format("%.2f", v) or tostring(math.floor(v + 0.5))
		end
		show()
		table.insert(refreshers, show)

		local dragging = false
		local function setFromX(x)
			local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
			tbl[key] = math.floor((min + (max - min) * rel) / step + 0.5) * step
			show()
		end
		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = true
				setFromX(i.Position.X)
			end
		end)
		track(UIS.InputChanged:Connect(function(i)
			if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
				setFromX(i.Position.X)
			end
		end))
		track(UIS.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
			end
		end))
	end

	local function dropdown(g, text, tbl, key, options)
		local r = ctrl(g, 22)
		make("TextLabel", {
			Size = UDim2.new(1, -120, 1, 0),
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = T.SubText,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = r,
		})
		local v = make("TextButton", {
			Position = UDim2.new(1, -110, 0, 0),
			Size = UDim2.new(0, 110, 1, 0),
			BackgroundColor3 = T.Field,
			Text = tostring(tbl[key]),
			TextColor3 = T.Text,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			AutoButtonColor = false,
			Parent = r,
		})
		corner(v, 4)
		local function show()
			v.Text = tostring(tbl[key])
		end
		table.insert(refreshers, show)
		v.MouseButton1Click:Connect(function()
			local idx = table.find(options, tbl[key]) or 1
			tbl[key] = options[idx % #options + 1]
			show()
		end)
	end

	local function button(g, text, cb)
		local b = make("TextButton", {
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundColor3 = T.Field,
			Text = text,
			TextColor3 = T.Text,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			AutoButtonColor = false,
			LayoutOrder = ord(g),
			Parent = g,
		})
		corner(b, 5)
		b.MouseEnter:Connect(function()
			TweenService:Create(b, TweenInfo.new(0.15), { BackgroundColor3 = Color3.fromRGB(44, 45, 54) }):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(b, TweenInfo.new(0.15), { BackgroundColor3 = T.Field }):Play()
		end)
		b.MouseButton1Click:Connect(cb)
		return b
	end

	local function note(g, text, color)
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = color or T.SubText,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = ord(g),
			Parent = g,
		})
	end

	table.insert(refreshers, applyTabs)

	--// rage

	local RAGE_TARGETS = { "Murderer", "Nearest", "Lowest HP" }
	local LEGIT_TARGETS = { "Murderer", "Nearest" }
	local PARTS = { "Head", "Torso", "Random" }

	local pR = cols["Rage"]
	local gA = group(pR.left, "Aimbot")
	toggle(gA, "Rage aimbot", Config.Rage, "Aim")
	dropdown(gA, "Target", Config.Rage, "Target", RAGE_TARGETS)
	dropdown(gA, "Hitbox", Config.Rage, "Part", PARTS)
	toggle(gA, "Auto fire", Config.Rage, "AutoFire")
	toggle(gA, "Wall check", Config.Rage, "WallCheck")
	toggle(gA, "Target lock", Config.Rage, "Lock")
	slider(gA, "FOV", Config.Rage, "FOV", 100, 1000, 10)
	slider(gA, "Smoothing (1 = snap)", Config.Rage, "Smoothing", 1, 10, 1)
	slider(gA, "Prediction", Config.Rage, "Prediction", 0, 0.3, 0.01)

	local gFull = group(pR.left, "Full HvH")
	toggle(gFull, "Rapid fire", Config.Rage, "RapidFire")
	toggle(gFull, "Multi knife", Config.Rage, "KnifeMulti")

	local gM = group(pR.right, "Melee")
	toggle(gM, "Knife aura", Config.Rage, "KnifeAura")
	slider(gM, "Knife range", Config.Rage, "KnifeRange", 6, 30, 1)
	toggle(gM, "Hitbox expander", Config.Rage, "HitboxExp")
	slider(gM, "Hitbox size", Config.Rage, "HitboxSize", 2, 12, 1)

	local gAA = group(pR.right, "Anti-aim")
	toggle(gAA, "Spinbot", Config.Rage, "Spinbot")
	dropdown(gAA, "Spin mode", Config.Rage, "SpinMode", { "Spin", "Jitter", "Random" })
	slider(gAA, "Spin speed", Config.Rage, "SpinSpeed", 5, 180, 5)
	slider(gAA, "Jitter angle", Config.Rage, "Jitter", 10, 180, 5)

	local gMurR = group(pR.right, "Murder")
	toggle(gMurR, "Stalk murderer", Config.Murder, "Stalk")
	slider(gMurR, "Stalk distance", Config.Murder, "StalkDist", 2, 12, 1)
	toggle(gMurR, "Auto shoot murderer", Config.Murder, "AutoShoot")
	slider(gMurR, "Shoot range", Config.Murder, "ShootRange", 10, 200, 5)

	--// legit

	local pL = cols["Legit"]
	local gLA = group(pL.left, "Aimbot")
	toggle(gLA, "Legit aimbot", Config.Legit, "Aim")
	dropdown(gLA, "Target", Config.Legit, "Target", LEGIT_TARGETS)
	dropdown(gLA, "Bone", Config.Legit, "Part", { "Head", "Torso" })
	toggle(gLA, "Require right mouse", Config.Legit, "RMB")
	toggle(gLA, "Wall check", Config.Legit, "WallCheck")
	slider(gLA, "FOV", Config.Legit, "FOV", 20, 300, 5)
	slider(gLA, "Smoothing", Config.Legit, "Smoothing", 2, 30, 1)
	slider(gLA, "Prediction", Config.Legit, "Prediction", 0, 0.2, 0.01)

	local gLH = group(pL.right, "Humanize")
	slider(gLH, "Humanize", Config.Legit, "Humanize", 0, 3, 0.1)
	slider(gLH, "Reaction time (ms)", Config.Legit, "ReactionMs", 0, 500, 10)

	local gLT = group(pL.right, "Triggerbot")
	toggle(gLT, "Triggerbot", Config.Legit, "Triggerbot")
	slider(gLT, "Trigger delay (ms)", Config.Legit, "TriggerDelay", 0, 300, 10)

	local gMurL = group(pL.right, "Murder")
	toggle(gMurL, "Dodge murderer", Config.Murder, "Dodge")
	slider(gMurL, "Dodge range", Config.Murder, "DodgeRange", 4, 40, 1)

	--// visuals

	local pV = cols["Visuals"]
	local gE = group(pV.left, "ESP")
	toggle(gE, "Enable ESP", Config.Visuals, "Enabled")
	toggle(gE, "Only murderer", Config.Visuals, "OnlyMurderer")
	toggle(gE, "Boxes", Config.Visuals, "Boxes")
	dropdown(gE, "Box style", Config.Visuals, "BoxStyle", { "Box", "Corners" })
	toggle(gE, "Fill boxes", Config.Visuals, "FillBox")
	toggle(gE, "Skeleton", Config.Visuals, "Skeleton")
	toggle(gE, "Names + role", Config.Visuals, "Names")
	toggle(gE, "Health bar", Config.Visuals, "Health")
	toggle(gE, "Distance", Config.Visuals, "Distance")
	toggle(gE, "Tracers", Config.Visuals, "Tracers")
	toggle(gE, "Offscreen arrows", Config.Visuals, "Offscreen")
	toggle(gE, "Color by role", Config.Visuals, "ColorByRole")
	toggle(gE, "Gun drop marker", Config.Visuals, "ShowGunDrop")
	toggle(gE, "Murderer warning", Config.Extra, "MurdererWarn")
	slider(gE, "Max distance", Config.Visuals, "MaxDistance", 100, 2000, 50)

	local gC = group(pV.left, "Chams & crosshair")
	toggle(gC, "Chams", Config.Visuals, "Chams")
	toggle(gC, "Crosshair", Config.Visuals, "Crosshair")
	toggle(gC, "Center dot", Config.Visuals, "CrosshairDot")
	slider(gC, "Gap", Config.Visuals, "CrosshairGap", 0, 20, 1)
	slider(gC, "Size", Config.Visuals, "CrosshairSize", 2, 30, 1)
	toggle(gC, "Draw FOV circle", Config.Visuals, "ShowFOV")

	local gH = group(pV.right, "HUD")
	toggle(gH, "Top bar", Config.Visuals, "Watermark")
	toggle(gH, "Keybind list", Config.Visuals, "KeybindList")
	toggle(gH, "Role list", Config.Extra, "RoleList")
	toggle(gH, "Rainbow accent", Config.Visuals, "Rainbow", function(on)
		if not on then
			setAccent(ACCENTS[1])
		end
	end)

	local gW = group(pV.right, "World")
	toggle(gW, "Fullbright", Config.World, "Fullbright", function(on)
		if not on then M.restoreWorld() end
	end)
	toggle(gW, "Remove fog", Config.World, "NoFog", function(on)
		if not on then M.restoreWorld() end
	end)
	toggle(gW, "Time override", Config.World, "TimeOverride", function(on)
		if not on then M.restoreWorld() end
	end)
	slider(gW, "Clock time", Config.World, "Time", 0, 24, 0.5)
	toggle(gW, "FOV override", Config.World, "FOVOverride", function(on)
		if not on then M.restoreWorld() end
	end)
	slider(gW, "Field of view", Config.World, "FOV", 40, 120, 1)
	toggle(gW, "Bloom", Config.Visuals, "Bloom")
	slider(gW, "Bloom intensity", Config.Visuals, "BloomIntensity", 0, 3, 0.1)
	toggle(gW, "Sun rays", Config.Visuals, "SunRays")
	toggle(gW, "No shadows", Config.Extra, "NoShadows", M.setShadows)
	toggle(gW, "Infinite zoom", Config.Extra, "InfZoom", M.setInfZoom)
	toggle(gW, "FPS boost", Config.Extra, "FpsBoost", M.setBoost)

	local gHd = group(pV.right, "Hands")
	toggle(gHd, "Hand shader", Config.Visuals, "HandShader")
	dropdown(gHd, "Style", Config.Visuals, "HandMode", { "Holo", "Neon", "Glass", "Pulse" })

	local gSk = group(pV.right, "Sky")
	dropdown(gSk, "Preset", Config.Visuals, "SkyMode", { "Off", "Night", "Sunset", "Toxic", "Void", "Skybox" })

	local gAv = group(pV.right, "Avatar")
	toggle(gAv, "Fake headless", Config.Avatar, "Headless")
	toggle(gAv, "Korblox", Config.Avatar, "Korblox")

	--// misc

	local pM = cols["Misc"]
	local gMv = group(pM.left, "Movement")
	toggle(gMv, "Bhop", Config.Misc, "Bhop")
	slider(gMv, "Bhop speed", Config.Misc, "BhopSpeed", 16, 60, 1)
	toggle(gMv, "Custom walk speed", Config.Misc, "Speed")
	slider(gMv, "Walk speed", Config.Misc, "WalkSpeed", 16, 150, 1)
	toggle(gMv, "Jump power", Config.Misc, "JumpOn")
	slider(gMv, "Jump power value", Config.Misc, "JumpPower", 50, 250, 5)
	toggle(gMv, "Gravity", Config.Misc, "GravOn")
	slider(gMv, "Gravity value", Config.Misc, "Gravity", 20, 300, 5)
	toggle(gMv, "Fly", Config.Misc, "Fly")
	slider(gMv, "Fly speed", Config.Misc, "FlySpeed", 20, 200, 5)
	toggle(gMv, "Noclip", Config.Misc, "Noclip")
	toggle(gMv, "Invisible (local)", Config.Misc, "Invisible")
	toggle(gMv, "Infinite jump", Config.Misc, "InfJump")

	local gAC = group(pM.right, "AC bypass")
	toggle(gAC, "AC bypass", Config.AC, "Enabled")
	toggle(gAC, "Anti-kick", Config.AC, "AntiKick")
	toggle(gAC, "Humanoid spoof", Config.AC, "Spoof")
	if acSupported then
		note(gAC, "hooks: ready", Config.Theme.Accent)
	else
		note(gAC, "hooks: executor doesn't support hookmetamethod", Color3.fromRGB(240, 82, 82))
	end

	local gU = group(pM.right, "Utility")
	toggle(gU, "Anti-AFK", Config.Misc, "AntiAFK")
	toggle(gU, "Auto grab dropped gun", Config.Misc, "AutoGrab")
	toggle(gU, "Auto coins", Config.Extra, "AutoCoins")
	toggle(gU, "Click TP (Ctrl + LMB)", Config.Misc, "ClickTP")
	local spB
	spB = button(gU, "Spectate: off", function()
		spB.Text = M.spectateNext()
	end)
	button(gU, "Grab dropped gun", function()
		task.spawn(M.grabGun)
	end)
	button(gU, "Teleport to murderer", function()
		M.teleportToRole("Murderer")
	end)
	button(gU, "Teleport to sheriff", function()
		M.teleportToRole("Sheriff")
	end)
	button(gU, "Reset character", function()
		pcall(function()
			LP.Character:BreakJoints()
		end)
	end)
	button(gU, "Rejoin (same map)", function()
		M.rejoinSame()
	end)

	--// settings

	local pS = cols["Settings"]
	local gTh = group(pS.left, "Accent")
	do
		local sw = make("Frame", {
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			LayoutOrder = ord(gTh),
			Parent = gTh,
		})
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = sw,
		})
		for _, c in ipairs(ACCENTS) do
			local b = make("TextButton", {
				Size = UDim2.fromOffset(22, 22),
				BackgroundColor3 = c,
				Text = "",
				AutoButtonColor = false,
				Parent = sw,
			})
			corner(b, 11)
			b.MouseButton1Click:Connect(function()
				Config.Visuals.Rainbow = false
				setAccent(c)
			end)
		end
	end

	local gCM = group(pS.left, "Custom models")
	dropdown(gCM, "Model", Config.Settings, "Model", { "Off", "Tung Tung Sahur", "Kotost", "Suit Agent" })
	note(gCM, "client-side: only you see it", T.SubText)

	local gMn = group(pS.right, "Menu")
	do
		local r = ctrl(gMn, 22)
		make("TextLabel", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			Text = "Toggle: INSERT or top bar",
			TextColor3 = T.SubText,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = r,
		})
	end
	button(gMn, "Unload LunaSense", function()
		if unload then
			unload()
		end
	end)

	--// weapons: sub-tabs FPV Drone / AK-47 / Shahed 3 / RPG

	do
		local pW = tabBtns["Weapons"].page
		local WEAPONS = {
			{ key = "FPV", name = "FPV Drone", desc = "Dive strike, small blast radius." },
			{ key = "AK", name = "AK-47", desc = "Rifle, medium range." },
			{ key = "Shahed", name = "Shahed 3", desc = "Loitering strike, wide radius." },
			{ key = "RPG", name = "RPG", desc = "Rocket, blast radius." },
		}

		local subBar = make("Frame", {
			Size = UDim2.new(1, -20, 0, 26),
			Position = UDim2.fromOffset(10, 8),
			BackgroundTransparency = 1,
			Parent = pW,
		})
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = subBar,
		})

		local holder = make("Frame", {
			Position = UDim2.fromOffset(0, 42),
			Size = UDim2.new(1, 0, 1, -42),
			BackgroundTransparency = 1,
			Parent = pW,
		})

		local subBtns, cards, actBtns, statusLbls = {}, {}, {}, {}
		local current = "FPV"

		local function showWeapon(key)
			current = key
			for k, b in pairs(subBtns) do
				local on = k == key
				b.BackgroundColor3 = on and Config.Theme.Accent or T.Field
				b.TextColor3 = on and Color3.fromRGB(12, 12, 16) or T.SubText
			end
			for k, c in pairs(cards) do
				c.Visible = k == key
			end
		end
		table.insert(refreshers, function()
			showWeapon(current)
		end)

		for i, w in ipairs(WEAPONS) do
			local b = make("TextButton", {
				Size = UDim2.new(0.25, -5, 1, 0),
				BackgroundColor3 = T.Field,
				Text = w.name,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextColor3 = T.SubText,
				AutoButtonColor = false,
				LayoutOrder = i,
				Parent = subBar,
			})
			corner(b, 5)
			subBtns[w.key] = b
			b.MouseButton1Click:Connect(function()
				showWeapon(w.key)
			end)

			local card = make("Frame", {
				Size = UDim2.new(1, -20, 1, 0),
				Position = UDim2.fromOffset(10, 0),
				BackgroundTransparency = 1,
				Visible = false,
				Parent = holder,
			})
			cards[w.key] = card

			local g = group(card, w.name)
			make("TextLabel", {
				Size = UDim2.new(1, 0, 0, 16),
				BackgroundTransparency = 1,
				Text = w.desc,
				TextColor3 = T.SubText,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = ord(g),
				Parent = g,
			})

			local rmax = ({ FPV = 40, AK = 150, Shahed = 80, RPG = 60 })[w.key]
			slider(g, "Radius", Config.Weapons.Radius, w.key, 4, rmax, 1)
			dropdown(g, "Targets", Config.Weapons, "Mode", { "Nearest", "All" })

			actBtns[w.key] = button(g, "Fling", function()
				statusLbls[w.key].Text = M.weaponUse(w.key)
			end)

			statusLbls[w.key] = make("TextLabel", {
				Size = UDim2.new(1, 0, 0, 16),
				BackgroundTransparency = 1,
				Text = "ready",
				TextColor3 = T.SubText,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = ord(g),
				Parent = g,
			})
		end

		local wAcc = 0
		track(RunService.Heartbeat:Connect(function(dt)
			wAcc += dt
			if wAcc < 0.25 then
				return
			end
			wAcc = 0
			local want = M.getRole(LP) == "Murderer" and "Kill" or "Fling"
			for _, b in pairs(actBtns) do
				if b.Text ~= want then
					b.Text = want
				end
			end
		end))

		showWeapon("FPV")
	end

	--// credits

	local pC = cols["Credits"]
	local gCr = group(pC.left, "Credits")
	note(gCr, "Creator: https://t.me/LunaSense67", Config.Theme.Accent)
	note(gCr, "Спасибо, что используете наш клиент", T.Text)
	button(gCr, "Copy Telegram link", function()
		if setclipboard then
			setclipboard("https://t.me/LunaSense67")
		end
	end)

	local gVer = group(pC.right, "Build")
	note(gVer, "LunaSense Release", T.Text)
	note(gVer, "Murder Mystery 2", T.SubText)

	applyTabs()
end

--// unload

unload = function()
	Config.AC.Enabled = false
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	for plr in pairs(M.espDraws) do
		M.destroyDraws(plr)
	end
	for _, d in ipairs(M.crossLines) do
		pcall(function() d:Remove() end)
	end
	if M.crossDot then
		pcall(function() M.crossDot:Remove() end)
	end
	if M.fovCircle then
		pcall(function() M.fovCircle:Remove() end)
	end
	if M.gunTxt then
		pcall(function() M.gunTxt:Remove() end)
	end
	for _, c in pairs(M.chamsCache) do
		pcall(function() c.hl:Destroy() end)
	end
	pcall(M.releaseModel)
	pcall(M.cleanupAvatar)
	pcall(M.restoreHands)
	pcall(M.restoreHitbox)
	pcall(M.invisRelease)
	pcall(M.restoreGravity)
	pcall(M.destroyFx)
	pcall(M.skyOff)
	pcall(M.restoreWorld)
	pcall(M.setBoost, false)
	pcall(M.setInfZoom, false)
	pcall(M.setShadows, false)
	pcall(M.resetSpectate)
	pcall(function() gui:Destroy() end)
	ENV.LunaSenseUnload = nil
end
ENV.LunaSenseUnload = unload

end

local okMain, errMain = pcall(main)
if not okMain then
	warn("[LunaSense] init failed: " .. tostring(errMain))
end
