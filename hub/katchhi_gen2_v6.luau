--!native
-- Katchi Hub - Guts & BlackPowder  Made by Yuki  Rayfield Gen2 Edition
--ki
-- ============================================================================
--  FILE MAP (top to bottom — search a banner name to jump to it)
-- ============================================================================
--  [01] LIBRARY / SERVICES / SHARED HELPERS / ZOMBIE SCANNER
--  [02] WINDOW + TABS + THEME / SAVE MANAGER
--  [03] HOME TAB ............ Profile / Community / Information / Session
--  [04] COMBAT ............. Head Hit / Auto Jump / Hitbox
--  [05] ESP ................. Zombie ESP / Player ESP / billboards
--  [06] PERFORMANCE ......... limiter + FPS helpers
--  [07] KILL AURA ........... target / attack / effects + range visualizer
--  [08] LOCAL PLAYER ........ Movement (Fly / Noclip / WalkSpeed / Jump)
--  [09] PROTECTION .......... Self (modifiers) / Zombie (grab)
--  [10] CLASSES ............. Musician / Medic / Sapper / Chaplain
--  [11] SHOVE AURA ENGINE ... config + loop (shared by kill/shove auras)
--  [12] EVENTS (Dracula + Silver / Headless Horseman) / PLAYERS ESP extras
--  [13] MISC (+ keybind shortcuts)
--  [14] AUTOMATION (map hacks) / PVP / FEEDBACK / GUN extras
--  [15] KATCHI SERVERS ..... AnimSockets detection + server webhook, both at the top
-- ============================================================================
-- ===== SERVER INFO WEBHOOK (immediate) =====
-- Kept at the very top on purpose: it fires as soon as the script starts,
-- before the local character exists and even if a later section errors.
-- Re-post any time with _G.KatchiPostServerInfo().
local WEBHOOK = ""
local function postServerInfo()
	if WEBHOOK == "" then return false, "disabled" end
	local fmt = string.format
	local Players = game:GetService("Players")
	local HttpService = game:GetService("HttpService")
	local MarketplaceService = game:GetService("MarketplaceService")
	local LocalPlayer = Players.LocalPlayer
	local jobId = game.JobId ~= "" and game.JobId or "N/A"
	local utc = os.date("!%Y-%m-%dT%H:%M:%SZ")
	-- PrivateServerId warns (or throws on some executors) on the client.
	local privateServer = "No"
	pcall(function()
		if game.PrivateServerId ~= "" then
			privateServer = "Yes"
		end
	end)
	local gameName = "Unknown Game"
	pcall(function()
		local info = MarketplaceService:GetProductInfo(game.PlaceId)
		if info and info.Name then
			gameName = info.Name
		end
	end)
	-- "Join Server" target: same place, this exact Job ID.
	local joinUrl = fmt("https://www.roblox.com/games/start?placeId=%d&gameInstanceId=%s", game.PlaceId, jobId)
	-- Copy-paste snippet: teleports the runner into this exact server from
	-- inside the one they are already in, so they never leave Roblox.
	local joinSnippet = fmt('```lua\nlocal TeleportService = game:GetService("TeleportService")\nlocal Players = game:GetService("Players")\nlocal player = Players.LocalPlayer\n\nlocal placeId = %d\nlocal jobId = "%s"\n\nTeleportService:TeleportToPlaceInstance(placeId, jobId, player)\n```\nCopy the block above and run it in your executor - you hop straight into this server without leaving the current one.', game.PlaceId, jobId)
	local payload = { username = "Server Info Bot",
		embeds = { 
			{ title = "Server Info", color = 5793266,
				fields = { 
					{ name = "Server",
						value = fmt("**Job ID:** `%s`\n**Place ID:** %d\n**Private Server:** %s\n**Player Count:** %d/%d\n**Join:** [Click here to join this server](%s)", jobId, game.PlaceId, privateServer, #Players:GetPlayers(), Players.MaxPlayers, joinUrl),
						inline = false
					},
					 { name = "Join without leaving", value = joinSnippet, inline = false },
					{ name = "Game", value = gameName, inline = true },
					{ name = "Sent by", value = fmt("%s (%d)", LocalPlayer.DisplayName, LocalPlayer.UserId),
						inline = true
					}
				},
				
				footer = { text = fmt("%s \u{2022} %s", utc, os.date("%m/%d/%y, %I:%M %p")) },
				timestamp = utc
			}
		},
		
		components = { { type = 1, components = { { type = 2, style = 5, label = "Join Server", url = joinUrl } } } }
	}
	-- Action row (type 1) is required; a bare button array 400s.
	local okEncode, body = pcall(HttpService.JSONEncode, HttpService, payload)
	if not okEncode then
		return false, "JSONEncode failed: " .. tostring(body)
	end
	local _sc1_s1 = syn and syn.request or http and http.request or fluxus and fluxus.request or request
	local req = _sc1_s1
	if type(_sc1_s1) ~= "function" then
		return false, "executor has no HTTP request function"
	end
	local ok, res = pcall(req, { Url = WEBHOOK, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = body })
	if not ok then
		return false, tostring(res)
	end
	if type(res) ~= "table" then
		return true, res
	end
	-- Discord returns 204 on success; anything >= 300 carries an error body.
	local tonumber_v1 = tonumber
	local _sc5 = res.StatusCode
	local status = tonumber_v1(_sc5 or res.Status)
	if status and status >= 300 then
		return false, fmt("HTTP %d: %s", status, tostring(res.Body or ""))
	end
	return true, res
end
_G.KatchiPostServerInfo = postServerInfo

-- Hidden by default: marker animations replicate to the server and other clients.
_G.KatchiSocketAnimIds = {}
_G.KatchiCommandCodes = {}
-- Clear stale state from older builds. Setting this to true would hit a chunk-scope
-- `return` in the receiver block and abort the whole script before the UI is built.
_G.KatchiReceiverOff = nil

local _stealthNames = {}
local function stealthName(key)
	local cached = _stealthNames[key]
	if cached then return cached end
	local n
	if type(_G.getRandomStealthName) == "function" then
		pcall(function() n = _G.getRandomStealthName() end)
	end
	if type(n) ~= "string" or n == "" then
		n = "x" .. tostring(math.random(100000, 999999))
	end
	_stealthNames[key] = n
	return n
end
local FLY_SWEEP_TAG = stealthName("flysweep")
local UI_ORDER_BASE = 110 + math.random(1, 20)
local function safeGuiParent()
	if typeof(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local ok, core = pcall(function() return game:GetService("CoreGui") end)
	if ok and core then return core end
	return nil
end
local HUB_TAG = stealthName("hub")
-- Fire right away; retry twice if Discord or the HTTP layer hiccups.
-- Fully silent in both directions.
task.spawn(function()
	for _ = 1, 3 do
		local ok = postServerInfo()
		if ok then
			return
		end
		task.wait(3)
	end
end)
-- ============================================================================
--  [15] KATCHI SERVERS — ANIM SOCKET DETECTION
-- ============================================================================
--  The server-info webhook lives at the TOP of this file so it posts
--  immediately (character not required, before any later section can error).
--  Call _G.KatchiPostServerInfo() to post it again.
--
--  Anim socket: the local character loops a marker animation at near-zero
--  weight + speed (invisible) so it replicates to other clients. Any client
--  that sees one of these ids playing on a character knows that player is
--  running a hub. Override the ids with _G.KatchiSocketAnimIds before
--  executing. Detection state is exposed for the separate admin script:
--    _G.KatchiUsers        [Player] = last seen (os.clock)
--    _G.KatchiUserList()   -> array of detected Katchi users
--    _G.KatchiIsUser(plr)  -> boolean
--    _G.KatchiPostServerInfo() -> re-post the server embed
-- ============================================================================
do
	local Players = game:GetService("Players")
	local LocalPlayer = Players.LocalPlayer
	local SOCKET_ANIM_IDS = _G.KatchiSocketAnimIds or {}
	_G.KatchiSocketAnimIds = SOCKET_ANIM_IDS
	local socketIds = {}
	-- [lower id] = hub name
	_G.KatchiUsers = {}
	-- ===== ANIMSOCKETS =====
	-- A socket is a marker animation a hub loops (invisibly) on the local
	-- character. Animations replicate client -> server -> other clients, so
	-- any client that sees the marker playing on a character knows which hub
	-- that player is running.
	--
	--   AnimSockets.Register(hubName, ids)  register another hub's sockets
	--   AnimSockets.Detect(player)          -> hub name or nil
	--   AnimSockets.Play(hubName)           start this client's marker
	--   AnimSockets.Stop()                  stop this client's marker
	--   AnimSockets.GetUsers(hubName?)      -> array of detected players
	local AnimSockets = { Version = 1, Sockets = {} }
	local markerTracks = {}
	function AnimSockets.Register(hubName, ids)
		if type(hubName) ~= "string" or type(ids) ~= "table" then
			return
		end
		AnimSockets.Sockets[hubName] = ids
		for _, id in ipairs(ids) do
			socketIds[string.lower(tostring(id))] = hubName
		end
	end
	local function trackHub(track)
		local _sc = track and track.Animation
		local anim = _sc
		local _sc1 = _sc and anim.AnimationId
		local id = _sc1
		if not _sc1 then
			return nil
		end
		return socketIds[string.lower(id)]
	end
	function AnimSockets.Detect(player)
		if not player then
			return nil
		end
		local char = player.Character
		local _sc = char and char:FindFirstChildOfClass("Humanoid")
		local hum = _sc
		local animator = _sc and hum:FindFirstChildOfClass("Animator")
		if not animator then
			return nil
		end
		local ok, tracks = pcall(function()
			return animator:GetPlayingAnimationTracks()
		end)
		if not ok or not tracks then
			return nil
		end
		for _, track in ipairs(tracks) do
			local hub = trackHub(track)
			if hub then
				return hub
			end
		end
		return nil
	end
	function AnimSockets.Stop()
		for _, track in ipairs(markerTracks) do
			pcall(function()
				if track.IsPlaying then
					track:Stop(0)
				end
			end)
			-- Stopped tracks keep occupying the Animator's 64-load slots
			-- until destroyed, which would block every new animation.
			pcall(function()
				track:Destroy()
			end)
		end
		table.clear(markerTracks)
	end
	function AnimSockets.Play(hubName)
		local ids = AnimSockets.Sockets[hubName]
		if not ids then
			return
		end
		local char = LocalPlayer.Character
		local _sc = char and char:FindFirstChildOfClass("Humanoid")
		local hum = _sc
		local animator = _sc and hum:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		-- Drop any marker left by a previous execution before re-arming.
		local okTracks, tracks = pcall(function()
			return animator:GetPlayingAnimationTracks()
		end)
		if okTracks and tracks then
			for _, track in ipairs(tracks) do
				if trackHub(track) then
					pcall(function()
						if track.IsPlaying then
							track:Stop(0)
						end
					end)
					pcall(function()
						track:Destroy()
					end)
				end
			end
			table.clear(markerTracks)
		end
		for _, id in ipairs(ids) do
			local anim = Instance.new("Animation")
			anim.Name = "AnimSocket_" .. hubName
			anim.AnimationId = id
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			anim:Destroy()
			if ok and track then
				track.Priority = Enum.AnimationPriority.Action4
				track.Looped = true
				track:Play(0, 0.05, 0.01)
				-- invisible: tiny weight, near-zero speed
				markerTracks[#markerTracks + 1] = track
			end
		end
	end
	function AnimSockets.IsPlaying()
		for _, track in ipairs(markerTracks) do
			if track.IsPlaying then
				return true
			end
		end
		return false
	end
	function AnimSockets.GetUsers(hubName)
		local out = {}
		for plr, entry in pairs(_G.KatchiUsers) do
			if plr.Parent and type(entry) == "table" then
				if not hubName or entry.hub == hubName then
					out[#out + 1] = plr
				end
			end
		end
		table.sort(out, function(a, b)
			return a.Name:lower() < b.Name:lower()
		end)
		return out
	end
	AnimSockets.Register(HUB_TAG, SOCKET_ANIM_IDS)
	-- Shared with katchhi_admin.luau.
	_G.AnimSockets = AnimSockets
	function _G.KatchiIsUser(player)
		return AnimSockets.Detect(player) == HUB_TAG
	end
	function _G.KatchiUserHub(player)
		local entry = _G.KatchiUsers[player]
		return type(entry) == "table" and entry.hub or nil
	end
	function _G.KatchiUserList(hubName)
		return AnimSockets.GetUsers(hubName)
	end
	local function scanUsers()
		local now = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			local hub = AnimSockets.Detect(plr)
			if not hub and plr == LocalPlayer then
				hub = HUB_TAG
			end
			if hub then
				_G.KatchiUsers[plr] = { hub = hub, seen = now }
			end
		end
		for plr, entry in pairs(_G.KatchiUsers) do
			local _sc_s1 = type(entry) ~= "table" or not plr.Parent
			if _sc_s1 or now - entry.seen > 8 then
				_G.KatchiUsers[plr] = nil
			end
		end
		if not AnimSockets.IsPlaying() then
			AnimSockets.Play(HUB_TAG)
		end
	end
	_G.KatchiSocketRescan = scanUsers
	local function hookPlayer(plr)
		if plr == LocalPlayer then
			return
		end
		local function bind(char)
			local _sc_s1 = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 15)
			local hum = _sc_s1
			local _sc1 = _sc_s1
			if _sc_s1 then
				_sc1 = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 15)
			end
			local animator = _sc1
			if not _sc1 then
				return
			end
			animator.AnimationPlayed:Connect(function(track)
				local hub = trackHub(track)
				if hub then
					_G.KatchiUsers[plr] = { hub = hub, seen = os.clock() }
				end
			end)
		end
		if plr.Character then
			bind(plr.Character)
		end
		plr.CharacterAdded:Connect(bind)
	end
	AnimSockets.Play(HUB_TAG)
	LocalPlayer.CharacterAdded:Connect(function()
		task.defer(function()
			AnimSockets.Stop()
			AnimSockets.Play(HUB_TAG)
		end)
	end)
	for _, plr in ipairs(Players:GetPlayers()) do
		hookPlayer(plr)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	task.spawn(function()
		while true do
			task.wait(2)
			pcall(scanUsers)
		end
	end)
	pcall(scanUsers)
end
-- ============================================================================
--  [15b] KATCHI COMMAND SOCKET - RECEIVER
-- ============================================================================
--  The admin panel plays a short code of three marker animations on its own
--  character, ~80 ms apart. Every Katchi client that completes the code runs
--  the matching action ON ITSELF. A client's own Humanoid.Health / CFrame /
--  Kick replicate, which is how this reaches other players when a plain
--  client-side kill cannot.
--
--  Completing a code means "all three marker ids of the code seen from that
--  sender within 0.75 s", in any order, and the decoder runs off BOTH an
--  AnimationPlayed listener and a periodic AnimatedAnimator snapshot:
--  AnimationPlayed is unreliable for animations other clients replay, while
--  GetPlayingAnimationTracks is what reliably powers the socket detection.
--
--  One single animation can never trigger anything, and that is deliberate:
--  AnimationTrack weight does NOT replicate reliably to other clients (a
--  receiver can read 0 or 1 no matter what the sender set), so a weight gate
--  could not be trusted. A hub walk preset can never put three different
--  marker ids on one character within the window, so a code cannot be
--  reached by accident.
--
--  Only the five walk-preset ids are used, none of which old builds know, so
--  old builds ignore this traffic instead of killing themselves over it.
--
--    _G.KatchiDebug        print accepted commands
--    _G.KatchiCommandCodes override the code table (three ids per command)
--    _G.KatchiReceiverOff  true before load disables the receiver
-- ============================================================================
do
	if _G.KatchiReceiverOff then
		return
	end
	local Players = game:GetService("Players")
	local TweenService = game:GetService("TweenService")
	local Workspace = game:GetService("Workspace")
	local LocalPlayer = Players.LocalPlayer
	local v3 = Vector3.new
	local c3 = Color3.fromRGB
	local mathRandom = math.random
	-- The ban marker is the ban animation itself: the panel plays it at
	-- 0.0001 weight, we play it at normal weight. That normal-weight play is
	-- a single link, so it can never form a code and cannot cascade.
	local BAN_ANIM_ID = _G.KatchiBanAnimId or ""
	-- Walk-preset asset ids only. They are invisible markers, played in
	-- order: no hub feature ever replays three different ones back to back,
	-- and old builds do not know any of them.
	-- Cuirassier Alt walk
	-- Headless zombie walk
	-- Impaled walk
	-- Boxer walk
	-- Zapper walk
	local COMMAND_CODES = _G.KatchiCommandCodes or {}
	_G.KatchiCommandCodes = COMMAND_CODES
	-- Flatten into a marker-id set, so a marker can be recognised anywhere.
	local markerPool = {}
	for _, code in pairs(COMMAND_CODES) do
		if type(code) == "table" then
			for i = 1, #code do
				markerPool[string.lower(tostring(code[i]))] = true
			end
		end
	end
	-- One stray marker must not fire the same command again and again.
	local COMMAND_COOLDOWN = 2
	local CODE_WINDOW = 0.75
	-- a code fires only while all its links stay seen
	local SCAN_STEP = 0.12
	-- polling cadence of the animation snapshot scan
	local MARKER_REST = 1.3
	-- after a fire, ignore decodes this long
	local lastCommand = {}
	-- [Player] = { [cmd] = os.clock() }
	local seen = {}
	-- [Player] = { [lower marker id] = last seen (os.clock) }
	local quiet = {}
	-- [Player] = os.clock() until decodes are muted
	local banTrack
	local frozen = {}
	local function myHum()
		local char = LocalPlayer.Character
		return char and char:FindFirstChildOfClass("Humanoid")
	end
	local function myRoot()
		local char = LocalPlayer.Character
		local _sc = char
		if char then
			_sc = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
		end
		return _sc
	end
	local function strikeAt(pos)
		local folder = Instance.new("Folder")
		folder.Name = stealthName("bolt")
		folder.Parent = Workspace
		local top = pos + v3(mathRandom(-6, 6), 60, mathRandom(-6, 6))
		local prev = top
		for i = 1, 8 do
			local point = top:Lerp(pos, i / 8) + v3(mathRandom(-3, 3), 0, mathRandom(-3, 3))
			if i == 8 then
				point = pos
			end
			local mid = (prev + point) / 2
			local dist = (point - prev).Magnitude
			if dist > 0.05 then
				local seg = Instance.new("Part")
				seg.Anchored, seg.CanCollide, seg.CanQuery, seg.CanTouch = true, false, false, false
				seg.Material = Enum.Material.Neon
				seg.Color = c3(150, 210, 255)
				seg.Transparency = 0.1
				seg.Size = v3(0.35, dist, 0.35)
				seg.CFrame = CFrame.lookAt(mid, point) * CFrame.Angles(math.rad(90), 0, 0)
				seg.Parent = folder
				TweenService:Create(seg, TweenInfo.new(0.28), { Transparency = 1 }):Play()
			end
			prev = point
		end
		local flash = Instance.new("Part")
		flash.Anchored, flash.CanCollide, flash.CanQuery, flash.CanTouch = true, false, false, false
		flash.Material = Enum.Material.Neon
		flash.Color = c3(190, 230, 255)
		flash.Shape = Enum.PartType.Ball
		flash.Size = v3(2, 2, 2)
		flash.CFrame = CFrame.new(pos)
		flash.Transparency = 0.3
		flash.Parent = folder
		local light = Instance.new("PointLight")
		light.Color = c3(170, 220, 255)
		light.Range = 45
		light.Brightness = 8
		light.Parent = flash
		TweenService:Create(light, TweenInfo.new(0.3), { Brightness = 0 }):Play()
		TweenService:Create(flash, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		task.delay(0.45, function()
			if folder.Parent then
				folder:Destroy()
			end
		end)
	end
	local function killSelf()
		local hum = myHum()
		if hum then
			pcall(function()
				hum.Health = 0
			end)
		end
	end
	local function bringTo(sender)
		local my = myRoot()
		local _sc = sender and sender.Character
		local char = _sc
		local _sc1 = _sc
		if _sc then
			_sc1 = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
		end
		local theirs = _sc1
		if not (my and theirs) then
			return
		end
		pcall(function()
			my.CFrame = theirs.CFrame * CFrame.new(0, 0, 4)
			my.AssemblyLinearVelocity = v3(0, 0, 0)
		end)
	end
	local function banSelf()
		local hum = myHum()
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		local anim = Instance.new("Animation")
		anim.Name = stealthName("ban")
		anim.AnimationId = BAN_ANIM_ID
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		anim:Destroy()
		if not (ok and track) then
			return
		end
		if banTrack then
			pcall(function()
				banTrack:Stop(0)
			end)
			pcall(function()
				banTrack:Destroy()
			end)
			banTrack = nil
		end
		track.Priority = Enum.AnimationPriority.Action4
		track.Looped = true
		track:Play()
		track:AdjustSpeed(0)
		banTrack = track
	end
	local function freezeSelf()
		local char = LocalPlayer.Character
		if not char or next(frozen) then
			return
		end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				frozen[part] = part.Anchored
				part.Anchored = true
				part.AssemblyLinearVelocity = v3(0, 0, 0)
				part.AssemblyAngularVelocity = v3(0, 0, 0)
			end
		end
	end
	local function unfreezeSelf()
		for part, was in pairs(frozen) do
			if part.Parent then
				part.Anchored = was
			end
		end
		table.clear(frozen)
	end
	local function voidSelf()
		local root = myRoot()
		if not root then
			return
		end
		pcall(function()
			root.CFrame = CFrame.new(0, -5000, 0)
			root.AssemblyLinearVelocity = v3(0, 0, 0)
			root.AssemblyAngularVelocity = v3(0, 0, 0)
		end)
		task.delay(1.5, killSelf)
	end
	local ACTIONS = { 
		["kill"] = function()
			local root = myRoot()
			if root then
				strikeAt(root.Position)
			end
			killSelf()
		end,
		
		["lightning"] = function()
			local root = myRoot()
			if root then
				strikeAt(root.Position)
			end
			killSelf()
		end,
		
		["bring"] = function(sender)
			bringTo(sender)
		end,
		
		["kick"] = function()
			pcall(function()
				LocalPlayer:Kick("")
			end)
		end,
		
		["ban"] = function()
			banSelf()
		end,
		
		["freeze"] = function()
			freezeSelf()
		end,
		
		["unfreeze"] = function()
			unfreezeSelf()
		end,
		
		["void"] = function()
			voidSelf()
		end
	}
	local function isTrusted(sender)
		if not sender or sender == LocalPlayer then
			return false
		end
		if type(type(_G.KatchiUsers) == "table" and _G.KatchiUsers[sender]) == "table" then
			return true
		end
		local check = _G.KatchiIsUser
		if type(check) == "function" then
			local ok, res = pcall(check, sender)
			if ok then
				return res == true
			end
		end
		local sockets = _G.AnimSockets
		if type(sockets) == "table" and type(sockets.Detect) == "function" then
			local ok, hub = pcall(sockets.Detect, sender)
			if ok then
				return hub ~= nil
			end
		end
		return false
	end
	-- Keep a sliding window of marker links per sender. A command fires only
	-- when EVERY link of one of its codes has been seen from that sender
	-- inside CODE_WINDOW seconds. Link order is deliberately not required:
	-- Roblox strips replication metadata and AnimationPlayed is unreliable
	-- for animations other clients replay, so "which markers are currently
	-- playing" is the only channel that behaves the same everywhere. A hub
	-- walk preset can never show three different marker ids close together,
	-- so the window is still authorisation by itself.
	local function noteLinks(sender, ids, now)
		local win = seen[sender]
		if not win then
			win = {}
			seen[sender] = win
		end
		for id in pairs(win) do
			if now - win[id] > CODE_WINDOW then
				win[id] = nil
			end
		end
		for _, id in ipairs(ids) do
			win[id] = now
		end
	end
	local function decode(sender)
		local win = seen[sender]
		if not win then
			return nil
		end
		for name, code in pairs(COMMAND_CODES) do
			if type(code) == "table" and #code >= 3 then
				local all = true
				for i = 1, #code do
					if not win[string.lower(tostring(code[i]))] then
						all = false
						break
					end
				end
				if all then
					local ids = {}
					for i = 1, #code do
						ids[#ids + 1] = string.lower(tostring(code[i]))
					end
					for _, id in ipairs(ids) do
						win[id] = nil
					end
					return name
				end
			end
		end
		return nil
	end
	local function fireCommand(sender, cmd, now)
		-- A code that just fired can re-appear while its tracks still play,
		-- and leftovers crossing into the next command must not complete it.
		local mute = quiet[sender]
		if mute and now < mute then
			return
		end
		local perSender = lastCommand[sender]
		if not perSender then
			perSender = {}
			lastCommand[sender] = perSender
		end
		local last = perSender[cmd]
		if last and now - last < COMMAND_COOLDOWN then
			return
		end
		perSender[cmd] = now
		quiet[sender] = now + MARKER_REST
		local action = ACTIONS[cmd]
		if not action then
			return
		end
		if _G.KatchiDebug then
			local _sc2 = sender
			if sender then
				local print_v1 = print
				local tostring_v1 = tostring
				_sc2 = sender.Name
			end
			print("[cmd] " .. cmd .. " from " .. tostring(_sc2))
		end
		local ok, err = pcall(action, sender)
		if not ok and _G.KatchiDebug then
			warn("[cmd] " .. cmd .. " failed: " .. tostring(err))
		end
	end
	local function tryFire(sender, now)
		-- Only obey players that are actually running the hub.
		if not isTrusted(sender) then
			return
		end
		local cmd = decode(sender)
		if not cmd then
			return
		end
		fireCommand(sender, cmd, now)
	end
	-- Event path: fires instantly when the client hears each marker play.
	-- Replication quirks can drop or delay these, so the snapshot scan below
	-- is the safety net that actually completes every command.
	local function handle(sender, track)
		local _sc = track and track.Animation
		local anim = _sc
		local _sc1 = _sc and anim.AnimationId
		local id = _sc1
		if not _sc1 then
			return
		end
		local id_s1 = string.lower(id)
		-- Not one of our marker animations: ignore it completely.
		if not markerPool[id_s1] then
			return
		end
		local now = os.clock()
		noteLinks(sender, { id_s1 }, now)
		tryFire(sender, now)
	end
	-- Snapshot path: poll every character's Animator, exactly like the socket
	-- detection that reliably lists Katchi users. A running marker track is
	-- visible as playing for MARKER_TIME seconds on every client, so a code
	-- appears here even when AnimationPlayed never fires for it.
	local function scanLinks()
		local now = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr == LocalPlayer then
				continue
			end
			local char = plr.Character
			local _sc = char and char:FindFirstChildOfClass("Humanoid")
			local hum = _sc
			local animator = _sc and hum:FindFirstChildOfClass("Animator")
			local ids
			if animator then
				local ok, tracks = pcall(function()
					return animator:GetPlayingAnimationTracks()
				end)
				if ok and tracks then
					for _, track in ipairs(tracks) do
						local _sc2 = track and track.Animation
						local anim = _sc2
						local _sc3 = _sc2 and anim.AnimationId
						local id = _sc3
						if _sc3 then
							id = string.lower(id)
							if markerPool[id] then
								ids = ids or {}
								ids[#ids + 1] = id
							end
						end
					end
				end
			end
			if ids then
				noteLinks(plr, ids, now)
				tryFire(plr, now)
			else
				seen[plr] = nil
			end
		end
	end
	local function bind(plr)
		if plr == LocalPlayer then
			return
		end
		local function hook(char)
			local _sc_s1 = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 15)
			local hum = _sc_s1
			local _sc1 = _sc_s1
			if _sc_s1 then
				_sc1 = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 15)
			end
			local animator = _sc1
			if not _sc1 then
				return
			end
			animator.AnimationPlayed:Connect(function(track)
				handle(plr, track)
			end)
		end
		if plr.Character then
			hook(plr.Character)
		end
		plr.CharacterAdded:Connect(hook)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		bind(plr)
	end
	Players.PlayerAdded:Connect(bind)
	Players.PlayerRemoving:Connect(function(plr)
		lastCommand[plr] = nil
		seen[plr] = nil
		quiet[plr] = nil
	end)
	-- A respawn replaces the character; drop state that belonged to the old
	-- one so a later freeze is not silently ignored.
	LocalPlayer.CharacterAdded:Connect(function()
		table.clear(frozen)
		banTrack = nil
		table.clear(seen)
		table.clear(quiet)
	end)
	task.spawn(function()
		while true do
			task.wait(SCAN_STEP)
			pcall(scanLinks)
		end
	end)
end
-- ===== LOAD RAYFIELD GEN2 =====
-- Direct port to Rayfield Gen2, loaded from our fork (bigger window + tweaks).
-- Fork: https://github.com/awdasddawsdsadwa-stack/katchi-rayfield-gen2
local RAYFIELD_URL = "https://raw.githubusercontent.com/awdasddawsdsadwa-stack/katchi-rayfield-gen2/main/build/bundled.luau?v=4"
-- Bump this version whenever the fork bundle is rebuilt, so cached copies are invalidated.
local RAYFIELD_PIN_A = 4236242563
local RAYFIELD_PIN_B = 818248749
local RAYFIELD_CACHE_VERSION = string.format("%08x%08x", RAYFIELD_PIN_A, RAYFIELD_PIN_B)
local RAYFIELD_CACHE_PATH = "data/rayfield_" .. RAYFIELD_CACHE_VERSION .. ".luau"
getgenv().RAYFIELD_SECURE = true
-- Opt out of the library's built-in usage analytics (network telemetry to
-- sia.sirius.menu). The UI works identically with this off.
getgenv().RAYFIELD_ANALYTICS = false

-- ===== ANTI-REPORT BYPASS (GNB) =====
-- The game's RecoilHandler.Spring module reports exploit environments through
-- ReplicatedStorage.Remotes._ping, but only when that instance IsA("RemoteEvent").
-- Swapping it to an UnreliableRemoteEvent (same name, same path) makes the
-- IsA("RemoteEvent") guard fail, so the report never fires. No namecall hook and
-- no destroyed-instance anomaly. Restore with _G.KatchiRestorePing().
pcall(function()
	local RS = game:GetService("ReplicatedStorage")
	local remotes = RS:FindFirstChild("Remotes")
	local ping = remotes and remotes:FindFirstChild("_ping")
	if ping and ping:IsA("RemoteEvent") then
		ping:Destroy()
		local replacement = Instance.new("UnreliableRemoteEvent")
		replacement.Name = "_ping"
		replacement.Parent = remotes
		_G.KatchiPingBypassActive = true
	end
end)
_G.KatchiRestorePing = function()
	pcall(function()
		local RS = game:GetService("ReplicatedStorage")
		local remotes = RS:FindFirstChild("Remotes")
		local fake = remotes and remotes:FindFirstChild("_ping")
		if fake and fake:IsA("UnreliableRemoteEvent") then
			fake:Destroy()
			local real = Instance.new("RemoteEvent")
			real.Name = "_ping"
			real.Parent = remotes
		end
		_G.KatchiPingBypassActive = false
	end)
end

-- 32-bit FNV-1a with explicit modular multiply (plain * loses precision above 2^53).
local function _rfMul32(a, b)
	local a0, a1 = a % 65536, math.floor(a / 65536)
	local b0, b1 = b % 65536, math.floor(b / 65536)
	return ((a0 * b0) + ((a0 * b1 + a1 * b0) % 65536) * 65536) % 4294967296
end
local function _rfValid(src)
	if type(src) ~= "string" or #src < 1000 then return false end
	local h = 0x811c9dc5
	for i = 1, #src do
		h = bit32.bxor(h, string.byte(src, i))
		h = _rfMul32(h, 0x01000193)
	end
	if h ~= RAYFIELD_PIN_A then return false end
	h = 0x050c5d1f
	for i = 1, #src do
		h = bit32.bxor(h, string.byte(src, i))
		h = _rfMul32(h, 0x01000193)
	end
	return h == RAYFIELD_PIN_B
end

local function loadRayfieldCached()
	-- Read the library from disk on subsequent runs; download only once per version.
	if type(isfile) == "function" and type(readfile) == "function" and isfile(RAYFIELD_CACHE_PATH) then
		local ok, src = pcall(readfile, RAYFIELD_CACHE_PATH)
		if ok and _rfValid(src) then
			local chunk, err = loadstring(src, "R2")
			if chunk then
				local okRun, lib = pcall(chunk)
				if okRun and type(lib) == "table" then
					return lib
				end
			end
		end
	end
	local okGet, src = pcall(function() return game:HttpGet(RAYFIELD_URL) end)
	if not okGet or not _rfValid(src) then return nil end
	if type(writefile) == "function" then
		pcall(function()
			if makefolder and (not isfolder or not isfolder("data")) then
				makefolder("data")
			end
			writefile(RAYFIELD_CACHE_PATH, src)
		end)
	end
	local okChunk, chunk = pcall(loadstring, src, "R2")
	if not okChunk or not chunk then return nil end
	local okRun, lib = pcall(chunk)
	if okRun and type(lib) == "table" then return lib end
	return nil
end

local Rayfield = loadRayfieldCached()

-- Local registries used by this script's own signature/teardown logic.
local Toggles = {}
local Options = {}

local KATCHI_CONFIG_NAME = "autosave"

-- Gen2 multi-selects report an array; this script's callbacks expect a set.
local function _toSet(arr)
	local out = {}
	if type(arr) ~= "table" then
		return out
	end
	if #arr > 0 then
		for _, v in ipairs(arr) do
			out[v] = true
		end
	else
		for k, v in pairs(arr) do
			if v == true then
				out[k] = true
			end
		end
	end
	return out
end

local function KatchiLoadStep(_step, _message)
	task.wait(0.05)
end
-- ===== SERVICES =====
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Workspace = game:GetService("Workspace")
local TeleportService = game:GetService("TeleportService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local LocalPlayer = Players.LocalPlayer

local _sc = table.unpack
_sc = _sc or unpack
local _tableUnpack = _sc
local tick_ = os.clock
_G.KatchiSessionStart = tick_()
-- monotonic client clock for intervals/cooldowns (WepHitID still uses tick())
local mathFloor = math.floor
local mathCeil = math.ceil
local mathAbs = math.abs
local mathMin = math.min
local mathMax = math.max
local mathHuge = math.huge
local mathSqrt = math.sqrt
local mathRad = math.rad
local mathClamp = math.clamp
local v3new = Vector3.new
local v2new = Vector2.new
local c3rgb = Color3.fromRGB
local cfNew = CFrame.new
local strFormat = string.format
-- Emptiness check via generalized iteration (no pairs/ipairs/next)
local function tableHasEntries(t)
	for _ in t do
		return true
	end
	return false
end
-- ================= SHARED REFACTOR HELPERS =================
-- Unified gun check (merges KillAura_isGun Ammo/ShotsLoaded logic + isGun Animations/Aim logic).
local function isGunTool(tool)
	if not tool or not tool:IsA("Tool") then
		return false
	end
	if tool:FindFirstChild("Ammo") or tool:FindFirstChild("ShotsLoaded") then
		return true
	end
	if tool:FindFirstChild("GunSettings") then
		return true
	end
	local cfg = tool:FindFirstChild("Configuration")
	local _sc3 = cfg
	if cfg then
		_sc3 = cfg:FindFirstChild("Ammo") or cfg:FindFirstChild("ShotsLoaded")
	end
	if _sc3 then
		return true
	end
	local animFolder = tool:FindFirstChild("Animations")
	local _sc5 = animFolder
	if animFolder then
		_sc5 = animFolder:FindFirstChild("Aim") or animFolder:FindFirstChild("Aiming")
	end
	if _sc5 then
		return true
	end
	return false
end
-- Unified tool remote lookup with weak cache. Canonical order:
-- Tool.RemoteEvent -> Workspace.Players/<name>/<tool>/RemoteEvent.
local _toolRemoteCache = setmetatable({}, { __mode = "k" })
local function getToolRemote(tool)
	if not tool or not tool:IsA("Tool") then
		return nil
	end
	local cached = _toolRemoteCache[tool]
	if cached and cached.Parent then
		return cached
	end
	local remote = tool:FindFirstChild("RemoteEvent")
	if remote and remote:IsA("RemoteEvent") then
		_toolRemoteCache[tool] = remote
		return remote
	end
	local wsPlayers = Workspace:FindFirstChild("Players")
	local _sc4 = wsPlayers and LocalPlayer and wsPlayers:FindFirstChild(LocalPlayer.Name)
	local folder = _sc4
	local _sc5 = _sc4 and folder:FindFirstChild(tool.Name)
	local toolFolder = _sc5
	local _sc6 = _sc5 and toolFolder:FindFirstChild("RemoteEvent")
	local fallback = _sc6
	if _sc6 and fallback:IsA("RemoteEvent") then
		_toolRemoteCache[tool] = fallback
		return fallback
	end
	return nil
end
-- Unified zombie query over the central cache. Filter receives (model) -> true/false.
-- Returns closest-first up to maxN (default all) within range of pos.
local function queryZombies(pos, range, filter, maxN)
	local cache = _G.CentralZombieCache
	local count = _G.CentralZombieCount or #cache
	local out, outN = {}, 0
	if not pos or not range then
		return out, 0
	end
	local rangeSq = range * range
	for i = 1, count do
		local model = cache[i]
		if not (model and model.Parent and model:IsA("Model")) then
			continue
		end
		if not filter or filter(model) then
			local _sc4_s1 = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
			local _sc4_s2 = _sc4_s1 or model:FindFirstChild("Head")
			local root = _sc4_s2
			if _sc4_s2 and root:IsA("BasePart") then
				local p = root.Position
				local dx, dy, dz = p.X - pos.X, p.Y - pos.Y, p.Z - pos.Z
				local d2 = dx * dx + dy * dy + dz * dz
				if d2 <= rangeSq then
					outN = outN + 1
					out[outN] = { model = model, root = root, d2 = d2 }
					if maxN and outN >= maxN then
						break
					end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.d2 < b.d2
	end)
	return out, outN
end
-- Shared ESP factories (single stealth-name + transparency defaults).
local function makeHighlight(adornee, color, fillTrans, outlineTrans)
	local h = Instance.new("Highlight")
	local _sc2 = _G.getRandomStealthName and _G.getRandomStealthName()
	h.Name = _sc2 or "HL_" .. math.random(10000, 99999)
	h.Adornee = adornee
	h.FillColor = color or c3rgb(255, 0, 0)
	h.OutlineColor = color or c3rgb(255, 0, 0)
	h.FillTransparency = fillTrans or 0.5
	h.OutlineTransparency = outlineTrans or 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	return h
end
local function makeBillboard(adornee, text, textColor, studsOffset)
	local bb = Instance.new("BillboardGui")
	local _sc2 = _G.getRandomStealthName and _G.getRandomStealthName()
	bb.Name = _sc2 or "BB_" .. math.random(10000, 99999)
	bb.Adornee = adornee
	bb.Size = UDim2.new(0, 100, 0, 40)
	bb.StudsOffset = studsOffset or v3new(0, 3, 0)
	bb.AlwaysOnTop = true
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.Font = Enum.Font.SourceSansBold
	lbl.TextSize = 14
	lbl.Text = text or ""
	lbl.TextColor3 = textColor or c3rgb(255, 255, 255)
	lbl.Parent = bb
	return bb, lbl
end
-- Single FOV circle manager (replaces 3x ensure/update FOV clones).
local FovCircles = {}
local function getFovCircle(key, color)
	local entry = FovCircles[key]
	if entry and entry.gui and entry.gui.Parent then
		return entry
	end
	local _sc2 = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local playerGui = _sc2
	if not _sc2 then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	if _G.protectGUI then
		_G.protectGUI(gui)
	else
		gui.Parent = safeGuiParent() or playerGui
	end
	local frame = Instance.new("Frame")
	frame.AnchorPoint = v2new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or c3rgb(255, 0, 0)
	stroke.Thickness = 1.5
	stroke.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local entry_s1 = { gui = gui, frame = frame }
	FovCircles[key] = entry_s1
	return entry_s1
end
local function getFovScreenCenterShared(mobileFlag)
	local cam = Workspace.CurrentCamera
	if not cam then
		return v2new(0, 0)
	end
	local viewportSize = cam.ViewportSize
	if mobileFlag or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		return v2new(viewportSize.X / 2, viewportSize.Y / 2)
	end
	local mousePos = UserInputService:GetMouseLocation()
	local ok, inset = pcall(function()
		return game:GetService("GuiService"):GetGuiInset()
	end)
	if not ok or not inset then
		return mousePos
	end
	return mousePos - v2new(inset.X, inset.Y)
end
-- ================= CENTRAL ZOMBIE SCANNER =================
_G.CentralZombieCache = {}
_G.CentralZombieCount = 0
local function initCentralZombieCache()
	local cache = _G.CentralZombieCache
	local count = 0
	local cacheIndex = {}
	table.clear(cache)
	local function addToCache(z)
		if not z:IsA("Model") then
			return
		end
		count = count + 1
		cache[count] = z
		cacheIndex[z] = count
		_G.CentralZombieCount = count
		task.defer(function()
			if not z or not z.Parent then
				return
			end
			pcall(function()
				_G.GetZombieTypeFromModel(z)
			end)
			pcall(function()
				_G.getCachedZombieParts(z)
			end)
		end)
	end
	local function removeFromCache(z)
		local i = cacheIndex[z]
		if not i then
			return
		end
		local last = cache[count]
		cache[i] = last
		if last then
			cacheIndex[last] = i
		end
		cache[count] = nil
		cacheIndex[z] = nil
		count = count - 1
		_G.CentralZombieCount = count
		if _G.ZombieTypeCache then
			_G.ZombieTypeCache[z] = nil
		end
		if _G.ZombiePartCache then
			_G.ZombiePartCache[z] = nil
		end
		if _G.ESPPendingRemoval then
			_G.ESPPendingRemoval[z] = nil
		end
		if _G.IdentifiedIgniters then
			_G.IdentifiedIgniters[z] = nil
		end
		if _G._limiterHiddenSet then
			_G._limiterHiddenSet[z] = nil
		end
		if _G.PartVelocityCache then
			_G.PartVelocityCache[z] = nil
		end
	end
	local folderConns = {}
	local function watchFolder(folder)
		if not folder then
			return
		end
		for _, z in folder:GetChildren() do
			addToCache(z)
		end
		table.insert(folderConns, folder.ChildAdded:Connect(addToCache))
		table.insert(folderConns, folder.ChildRemoved:Connect(removeFromCache))
	end
	local function setupWatchers()
		for _, c in folderConns do
			c:Disconnect()
		end
		table.clear(folderConns)
		count = 0
		table.clear(cache)
		_G.CentralZombieCount = 0
		local zFolder = Workspace:FindFirstChild("Zombies")
		if zFolder then
			watchFolder(zFolder:FindFirstChild("Agent"))
			watchFolder(zFolder:FindFirstChild("Slim"))
			table.insert(folderConns, zFolder.ChildAdded:Connect(function(child)
				if child.Name == "Agent" or child.Name == "Slim" then
					task.defer(watchFolder, child)
				end
			end))
		end
		watchFolder(Workspace:FindFirstChild("Camera"))
	end
	Workspace.ChildAdded:Connect(function(child)
		-- FIX: also re-arm when the Camera (visual zombies) folder appears.
		if child.Name == "Zombies" or child.Name == "Camera" then
			task.defer(setupWatchers)
		end
	end)
	setupWatchers()
end
initCentralZombieCache()
-- ===== LOCAL ASSET HELPERS (secure-mode safe) =====
-- Secure mode blocks rbxthumb:// and raw asset ids, so every UI icon is
-- downloaded once, cached on disk under assets, and loaded as a custom
-- asset. Both helpers return nil on any failure (including no file access).
local iconCache = {}
local function getIcon(key)
	if type(key) ~= "string" or key == "" then
		return nil
	end
	local cached = iconCache[key]
	if cached ~= nil then
		return cached or nil
	end
	local ok, asset = pcall(function()
		local assetFn = getcustomasset or getsynasset
		if type(assetFn) ~= "function" or type(writefile) ~= "function" or type(isfile) ~= "function" then
			return nil
		end
		if makefolder and (not isfolder or not isfolder("assets")) then
			pcall(makefolder, "assets")
		end
		local path = "assets/" .. key .. ".png"
		if not isfile(path) then
			local body = game:HttpGet("https://raw.githubusercontent.com/awdasddawsdsadwa-stack/katchi-rayfield-gen2/main/icons_v2/" .. key .. ".png")
			if type(body) ~= "string" or #body == 0 then
				return nil
			end
			writefile(path, body)
		end
		return assetFn(path)
	end)
	local result = (ok and asset) or nil
	iconCache[key] = result or false
	return result
end
-- Home profile picture. The optional url override is the Discord-PFP
-- override; it gets its own cached file so it can replace the Roblox image.
-- `style = "fullbody"` uses the Roblox avatar thumbnail endpoint so the
-- banner shows the whole character. Everything stays on disk under
-- assets, so secure mode only ever sees a local custom asset.
local function getAvatarIcon(userId, overrideUrl, style)
	local id = tostring(userId)
	local suffix = (style == "fullbody" and "_fullbody" or "")
		.. (overrideUrl and "_discord" or "")
	local path = "assets/avatar_" .. id .. suffix .. ".png"
	local ok, asset = pcall(function()
		local assetFn = getcustomasset or getsynasset
		if type(assetFn) ~= "function" or type(writefile) ~= "function" or type(isfile) ~= "function" then
			return nil
		end
		if makefolder and (not isfolder or not isfolder("assets")) then
			pcall(makefolder, "assets")
		end
		if not isfile(path) then
			local imageUrl = overrideUrl
			if not imageUrl then
				local endpoint = style == "fullbody" and "avatar" or "avatar-headshot"
				local size = style == "fullbody" and "720x720" or "150x150"
				local body = game:HttpGet("https://thumbnails.roblox.com/v1/users/" .. endpoint .. "?userIds=" .. id .. "&size=" .. size .. "&format=Png&isCircular=false")
				local data = HttpService:JSONDecode(body)
				local entry = type(data) == "table" and type(data.data) == "table" and data.data[1]
				imageUrl = type(entry) == "table" and entry.imageUrl or nil
			end
			if type(imageUrl) ~= "string" or imageUrl == "" then
				return nil
			end
			local png = game:HttpGet(imageUrl)
			if type(png) ~= "string" or #png == 0 then
				return nil
			end
			writefile(path, png)
		end
		return assetFn(path)
	end)
	return (ok and asset) or nil
end
-- ===== WINDOW CREATION =====
local KATCHI_LOGO_URLS = { 
	"https://raw.githubusercontent.com/goldoomen310-cpu/W/refs/heads/main/1c8f7992-d0b5-4ce9-bed4-3573f30d7040.png"
}
local KATCHI_LOGO_VERSION = 2
local function resolveKatchiLogo()
	local _sc1 = getcustomasset
	local _sc1_s1 = if getcustomasset then _sc1 else getsynasset
	local localAsset = _sc1_s1
	if writefile and _sc1_s1 then
		local logoPath = "data/logo_v" .. tostring(KATCHI_LOGO_VERSION) .. ".png"
		local logoSrcPath = "data/logo_v" .. tostring(KATCHI_LOGO_VERSION) .. ".src"
		local _sc2 = makefolder
		if makefolder then
			_sc2 = not isfolder or not isfolder("data")
		end
		if _sc2 then
			pcall(function()
				makefolder("data")
			end)
		end
		-- Bust stale caches: if the saved source URL differs from the
		-- current one, the cached logo is from an older build. Delete it.
		-- Versioned filename also defeats asset caching on rewrites.
		local wantedSrc = KATCHI_LOGO_URLS[1]
		local savedSrc
		if isfile and isfile(logoSrcPath) and type(readfile) == "function" then
			pcall(function()
				savedSrc = readfile(logoSrcPath)
			end)
		end
		if savedSrc ~= wantedSrc then
			pcall(function()
				if isfile and isfile(logoPath) and type(delfile) == "function" then
					delfile(logoPath)
				elseif isfile and isfile(logoPath) then
					writefile(logoPath, "")
				end
			end)
		end
		-- Clean legacy unversioned cache from older builds.
		pcall(function()
			if isfile and isfile("data/logo.png") and type(delfile) == "function" then
				delfile("data/logo.png")
			end
			if isfile and isfile("data/logo.src") and type(delfile) == "function" then
				delfile("data/logo.src")
			end
		end)
		if isfile and isfile(logoPath) then
			local ok, asset = pcall(localAsset, logoPath)
			if ok and asset then
				return asset
			end
		end
		for _, url in KATCHI_LOGO_URLS do
			local ok, body = pcall(function()
				return game:HttpGet(url)
			end)
			if ok and body and #body > 0 then
				pcall(function()
					writefile(logoPath, body)
				end)
				pcall(function()
					writefile(logoSrcPath, url)
				end)
				local assetOk, asset = pcall(localAsset, logoPath)
				if assetOk and asset then
					return asset
				end
			end
		end
	end
	return KATCHI_LOGO_URLS[1]
end
local KATCHI_LOGO_URL = resolveKatchiLogo()
-- Streamer Mode
local streamerModeEnabled = _G.StreamerMode == true
-- Single-instance guard: re-executing the script destroys the old
-- window first instead of stacking duplicate UIs.
pcall(function()
	local function killHubGuis(root)
		if not root then
			return
		end
		for _, g in ipairs(root:GetChildren()) do
			if g:IsA("ScreenGui") then
				local isHub = false
				pcall(function()
					for _, d in ipairs(g:GetDescendants()) do
						if (d:IsA("TextLabel") or d:IsA("TextButton"))
							and string.find(d.Text or "", "Katchi Hub", 1, true)
						then
							isHub = true
							break
						end
					end
				end)
				if isHub then
					pcall(function()
						g:Destroy()
					end)
				end
			end
		end
	end
	killHubGuis(game:GetService("CoreGui"):FindFirstChild("RobloxGui"))
	if typeof(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then
			killHubGuis(h)
		end
	end
	local lp = game.Players.LocalPlayer
	local _sc1 = lp and lp:FindFirstChild("PlayerGui")
	local pg = _sc1
	if _sc1 then
		killHubGuis(pg)
	end
end)
-- Previous-execution teardown: unload the old interface and switch every
-- toggle from the last run off so its loops do not keep running headless.
pcall(function()
	if type(_G.KatchiAutoSaveStop) == "function" then
		_G.KatchiAutoSaveStop()
	end
end)
pcall(function()
	local old = _G.KatchiRayfieldWindow
	if old then
		old:Unload()
		_G.KatchiRayfieldWindow = nil
	end
end)
pcall(function()
	local el = _G.KatchiToggleElements
	if type(el) ~= "table" then
		return
	end
	for _, widget in pairs(el) do
		pcall(function()
			if type(widget) == "table" and type(widget.Set) == "function" then
				widget:Set(false)
			end
		end)
	end
end)
local Window = Rayfield:CreateWindow({
	name = "Katchi Hub",
	subtitle = "by Yuki | Guts & BlackPowder",
	showName = "Katchi Hub",
	icon = getIcon("home"),
	theme = {
		WindowColor = Color3.fromRGB(30, 31, 28),
		TitlingColor = Color3.fromRGB(248, 248, 242),
		ContentColor = Color3.fromRGB(248, 248, 242),
		AccentColor = Color3.fromRGB(249, 38, 114),
		ElementGradient = Color3.fromRGB(39, 40, 34),
		ElementStroke = Color3.fromRGB(73, 72, 62),
		TabColor = Color3.fromRGB(248, 248, 242),
		TabBackground = Color3.fromRGB(249, 38, 114),
		TabStroke = Color3.fromRGB(255, 120, 160),
	},
	sidebarLayout = true,
	configuration = {
		autoSave = false,
		autoLoad = false,
		fileName = "cfg",
		customFolder = "data",
	},
})
-- RightShift toggles the menu.
_G.KatchiRayfieldWindow = Window
pcall(function()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.RightShift then
			Window:ToggleHide()
		end
	end)
end)
-- ===== TABS =====
local Tabs = {
	Home = Window:CreateTab({ name = "Home", icon = getIcon("home") }),
	Main = Window:CreateTab({ name = "Combat", icon = getIcon("combat") }),
	Objective = Window:CreateTab({ name = "Objective", icon = getIcon("target") }),
	KillAura = Window:CreateTab({ name = "Kill Aura", icon = getIcon("pvp") }),
	Gun = Window:CreateTab({ name = "Gun", icon = getIcon("combat") }),
	ESP = Window:CreateTab({ name = "Zombie ESP", icon = getIcon("esp") }),
	PlayerESP = Window:CreateTab({ name = "Player ESP", icon = getIcon("player") }),
	LocalPlayer = Window:CreateTab({ name = "Local Player", icon = getIcon("player") }),
	Protection = Window:CreateTab({ name = "Protection", icon = getIcon("shield") }),
	Classes = Window:CreateTab({ name = "Class Features", icon = getIcon("classes") }),
	Events = Window:CreateTab({ name = "Events", icon = getIcon("events") }),
	Anims = Window:CreateTab({ name = "Animation Pack", icon = getIcon("anims") }),
	Automation = Window:CreateTab({ name = "Automation", icon = getIcon("automation") }),
	PVP = Window:CreateTab({ name = "PVP", icon = getIcon("pvp") }),
	Performance = Window:CreateTab({ name = "Performance", icon = getIcon("activity") }),
	Music = Window:CreateTab({ name = "Music", icon = getIcon("music") }),
	Misc = Window:CreateTab({ name = "Utilities", icon = getIcon("misc") }),
	Settings = Window:CreateTab({ name = "Settings", icon = getIcon("settings") }),
}
-- ===== TAB ROUTING =====
-- Keep these aliases on Tabs to avoid adding top-level locals to the main chunk.
-- Combat effects stay with Combat; targeting and attack controls use Kill Aura.
Tabs._AuraBox = Tabs.Main
Tabs.AuraTarget = Tabs.KillAura;
Tabs.AuraAttack = Tabs.KillAura;
Tabs.AuraEffects = Tabs.Main;
Tabs._ESPBox = Tabs.ESP
Tabs.ZombieESP = Tabs.ESP;
-- PlayerESP is its own top-level tab, created in the Tabs table above.
-- Event features remain grouped under the Events tab.
Tabs.EventsDracula = Tabs.Events;
Tabs.EventsHeadless = Tabs.Events;
KatchiLoadStep(2, "Building tabs...")
-- ===== THEME / CONFIGURATION (Rayfield Gen2 built-ins) =====
local KATCHI_THEME = {
	WindowColor = Color3.fromRGB(30, 31, 28),
	TitlingColor = Color3.fromRGB(248, 248, 242),
	ContentColor = Color3.fromRGB(248, 248, 242),
	AccentColor = Color3.fromRGB(249, 38, 114),
	ElementGradient = Color3.fromRGB(39, 40, 34),
	ElementStroke = Color3.fromRGB(73, 72, 62),
	TabColor = Color3.fromRGB(248, 248, 242),
	TabBackground = Color3.fromRGB(249, 38, 114),
	TabStroke = Color3.fromRGB(255, 120, 160),
}
local ThemeTab = Tabs.Settings
ThemeTab:CreateSection({ icon = getIcon("config"), name = "Theme & Config" })
ThemeTab:CreateDropdown({ icon = getIcon("settings"),
	name = "Theme Preset",
	description = "Restyles the whole interface at runtime.",
	options = { "Monokai", "Default", "Cobalt", "Ember", "Amethyst", "Frost", "Rose" },
	value = "Monokai",
	flag = "theme",
	callback = function(v)
		if v == "Monokai" then
			Window:ChangeTheme(KATCHI_THEME)
		else
			Window:ChangeTheme(tostring(v):lower())
		end
	end,
})
-- Gen2 saves values itself; the Settings tab gains a Configurations section.
-- ===== AUTO SAVE CONFIGS (toggle) =====
-- Silently saves the config whenever a setting changes. Saving stays
-- blocked until the hub is fully built and the autoload config applied
-- (else a restored-ON toggle would snapshot half-built state).
_G.KatchiAutoSaveArmed = false
-- saving blocked until hub is built + config applied
_G.KatchiGunUIReady = false
-- set true by the deferred gun UI when finished
local autoSaveConfigsEnabled = false
local autoSaveConfigsThread
local AUTO_SAVE_POLL = 1.5
local AUTO_SAVE_MIN_GAP = 2
local function autoSaveConfigsNow()
	local ok, err = pcall(function()
		Window:Save(KATCHI_CONFIG_NAME)
	end)
	return ok == true, err
end
local AutoSaveStatusLabel
local function autoSaveStatus(text)
	pcall(function()
		if AutoSaveStatusLabel and AutoSaveStatusLabel.Set then
			AutoSaveStatusLabel:Set(text)
		end
	end)
end
local function autoSaveConfigsSignature()
	local parts = {}
	pcall(function()
		for idx, t in pairs(Toggles) do
			local v = t.value
			if type(v) == "table" then
				local ks = {}
				for k in pairs(v) do
					ks[#ks + 1] = tostring(k)
				end
				table.sort(ks)
				v = "{" .. table.concat(ks, ",") .. "}"
			end
			parts[#parts + 1] = tostring(idx) .. "=" .. tostring(v)
		end
		for idx, o in pairs(Options) do
			local v = o.value
			if type(v) == "table" then
				local ks = {}
				for k in pairs(v) do
					ks[#ks + 1] = tostring(k)
				end
				table.sort(ks)
				v = "{" .. table.concat(ks, ",") .. "}"
			end
			parts[#parts + 1] = tostring(idx) .. "=" .. tostring(v)
		end
	end)
	table.sort(parts)
	return table.concat(parts, ";")
end
local AutoSaveSection = Tabs.Settings;
AutoSaveStatusLabel = Tabs.Settings:CreateText({ icon = getIcon("save"), text = "Auto save: idle" })
local AutoSaveConfigsToggle = Tabs.Settings:CreateToggle({ icon = getIcon("config"),
	name = "Auto Save Configs",
	description = "Silently saves your config whenever you change a setting.",
	value = false,
	flag = "AutoSaveConfigs",
	callback = function(state)
		autoSaveConfigsEnabled = state
		if autoSaveConfigsThread then
			pcall(function()
				task.cancel(autoSaveConfigsThread)
			end)
			autoSaveConfigsThread = nil
		end
		if not state then
			return
		end
		-- Only save + notify immediately when the user flips it by hand.
		if _G.KatchiAutoSaveArmed and not _G.KatchiSilentConfigLoad then
			local okSave, errSave = autoSaveConfigsNow()
			local _sc3 = okSave
			if okSave then
				local _t3576 = autoSaveStatus
				_sc3 = os.date("%H:%M:%S")
			end
			local _sc2 = _sc3
			if not _sc3 then
				local _t3576 = autoSaveStatus
				_sc2 = tostring(errSave)
			end
			autoSaveStatus((okSave and "Last saved: " or "Save FAILED: ") .. _sc2)
			Window:Notify({
	title = "Auto Save",
	content = "Enabled - config saves on every change.",
	duration = 3,
	icon = getIcon("config"),
})
		end
		autoSaveConfigsThread = task.spawn(function()
			local lastSig = autoSaveConfigsSignature()
			local lastSave = os.clock()
			while autoSaveConfigsEnabled do
				task.wait(AUTO_SAVE_POLL)
				if not autoSaveConfigsEnabled then
					break
				end
				if _G.KatchiSilentConfigLoad or not _G.KatchiAutoSaveArmed then
					-- still building / loading: only re-baseline, never save
					lastSig = autoSaveConfigsSignature()
					lastSave = os.clock()
				else
					local sig = autoSaveConfigsSignature()
					if sig ~= lastSig and os.clock() - lastSave >= AUTO_SAVE_MIN_GAP then
						lastSig = sig
						lastSave = os.clock()
						local okSave, errSave = autoSaveConfigsNow()
						local _sc4 = okSave
						if okSave then
							local _t3633 = autoSaveStatus
							_sc4 = os.date("%H:%M:%S")
						end
						local _sc3 = _sc4
						if not _sc4 then
							local _t3633 = autoSaveStatus
							_sc3 = tostring(errSave)
						end
						autoSaveStatus((okSave and "Last saved: " or "Save FAILED: ") .. _sc3)
					end
				end
			end
		end)
	end,
})
Toggles["AutoSaveConfigs"] = AutoSaveConfigsToggle
_G.KatchiToggleElements = _G.KatchiToggleElements or {}
_G.KatchiToggleElements.AutoSaveConfigs = AutoSaveConfigsToggle
function _G.KatchiAutoSaveStop()
	autoSaveConfigsEnabled = false
	if autoSaveConfigsThread then
		pcall(function()
			task.cancel(autoSaveConfigsThread)
		end)
		autoSaveConfigsThread = nil
	end
end
-- early autoload
pcall(function()
	Window:Load(KATCHI_CONFIG_NAME)
end)
Window:Notify({
	title = "Please Wait While Katchi Hub Loads",
	content = "Usually takes 10-15 seconds",
	duration = 5,
	icon = getIcon("info"),
})
-- // Home Tab (scoped: main chunk is near the 200-register limit)
-- ===== HOME TAB (Profile + Community + Information + Session) =====
do
	local DashboardTab = Tabs.Home
	-- Discord community card: widget.json has no guild icon hash, so the public
	-- invite endpoint supplies it. The hash keys a cached PNG in assets;
	-- Rayfield only ever receives a local custom asset, never a CDN URL.
	local DISCORD_GUILD_ID = "1433658537027833969"
	local DISCORD_INVITE_CODE = "vBYZCGGyK6"
	local discordIconCache = {}
	local function getDiscordGuildIcon(iconHash)
		if type(iconHash) ~= "string" or not iconHash:match("^%x+$") then
			return nil
		end
		local cached = discordIconCache[iconHash]
		if cached ~= nil then
			return cached or nil
		end
		local ok, asset = pcall(function()
			local assetFn = getcustomasset or getsynasset
			if type(assetFn) ~= "function" or type(writefile) ~= "function" or type(isfile) ~= "function" then
				return nil
			end
			if makefolder and (not isfolder or not isfolder("assets")) then
				pcall(makefolder, "assets")
			end
			local path = "assets/discord_guild_" .. DISCORD_GUILD_ID .. "_" .. iconHash .. ".png"
			if not isfile(path) then
				local body = game:HttpGet("https://cdn.discordapp.com/icons/" .. DISCORD_GUILD_ID .. "/" .. iconHash .. ".png?size=128")
				if type(body) ~= "string" or #body == 0 then
					return nil
				end
				writefile(path, body)
			end
			return assetFn(path)
		end)
		local result = (ok and asset) or nil
		discordIconCache[iconHash] = result or false
		return result
	end
	-- Key-system runtime vars (prompt.txt API). Only the optional Discord
	-- avatar override uses these now; key/auth stats are not shown on Home.
	local function jdVar(name)
		local v = rawget(_G, name)
		if v ~= nil then
			return v
		end
		local ok, gv = pcall(function()
			return getgenv()[name]
		end)
		if ok and gv ~= nil then
			return gv
		end
		local ok2, sv = pcall(function()
			return shared[name]
		end)
		if ok2 and sv ~= nil then
			return sv
		end
		return nil
	end
	-- Escape player/server strings before feeding RichText labels.
	local function richTextEscape(value)
		return (tostring(value):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
	end
	local displayName, userName = "--", "--"
	pcall(function()
		displayName = tostring(LocalPlayer.DisplayName)
		userName = "@" .. tostring(LocalPlayer.Name)
	end)
	-- Profile banner: large full-body avatar on the left, welcome block on the right.
	local ProfileSection = (function() Tabs.Home:CreateSection({ icon = getIcon("player"), name = "Profile" }); return Tabs.Home end)();
	local ProfileAvatar = Tabs.Home:CreateText({
		name = "ProfileAvatar",
		icon = getAvatarIcon(LocalPlayer.UserId, nil, "fullbody"),
		text = "Welcome back, " .. richTextEscape(displayName) .. "!\n"
			.. "<font size=\"14\" color=\"#B7B7C6\">" .. richTextEscape(userName) .. " - Ready for Guts &amp; BlackPowder</font>",
	})
	pcall(function()
		ProfileAvatar.main.AutomaticSize = Enum.AutomaticSize.None
		ProfileAvatar.main.Size = UDim2.new(1, -20, 0, 168)
		ProfileAvatar.main.BackgroundColor3 = c3rgb(18, 16, 24)
		ProfileAvatar.main.BackgroundTransparency = 0.18
		local mainCorner = Instance.new("UICorner")
		mainCorner.CornerRadius = UDim.new(0, 12)
		mainCorner.Parent = ProfileAvatar.main
		local mainLayout = ProfileAvatar.main:FindFirstChildOfClass("UIListLayout")
		if mainLayout then
			mainLayout.FillDirection = Enum.FillDirection.Horizontal
			mainLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			mainLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			mainLayout.Padding = UDim.new(0, 18)
		end
		if ProfileAvatar.titleRow then
			ProfileAvatar.titleRow.AutomaticSize = Enum.AutomaticSize.None
			ProfileAvatar.titleRow.Size = UDim2.new(0, 120, 1, 0)
			local rowLayout = ProfileAvatar.titleRow:FindFirstChildOfClass("UIListLayout")
			if rowLayout then
				rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
				rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			end
		end
		if ProfileAvatar.title then
			ProfileAvatar.title.Visible = false
		end
		if ProfileAvatar.iconLabel then
			ProfileAvatar.iconLabel.Size = UDim2.new(0, 112, 0, 132)
			ProfileAvatar.iconLabel.ScaleType = Enum.ScaleType.Fit
			local iconCorner = Instance.new("UICorner")
			iconCorner.CornerRadius = UDim.new(0, 10)
			iconCorner.Parent = ProfileAvatar.iconLabel
			local iconStroke = Instance.new("UIStroke")
			iconStroke.Color = c3rgb(232, 29, 30)
			iconStroke.Transparency = 0.55
			iconStroke.Thickness = 1
			iconStroke.Parent = ProfileAvatar.iconLabel
		end
		if ProfileAvatar.body then
			ProfileAvatar.body.AutomaticSize = Enum.AutomaticSize.None
			ProfileAvatar.body.Size = UDim2.new(1, -145, 0, 132)
			ProfileAvatar.body.TextSize = 25
			ProfileAvatar.body.TextXAlignment = Enum.TextXAlignment.Left
			ProfileAvatar.body.TextYAlignment = Enum.TextYAlignment.Center
		end
	end)
	-- Prefer the linked Discord avatar when the key system provides one.
	-- Retried on every refresh tick: the backend may set vars after hub load.
	local discordAvatarLoaded = false
	local function tryDiscordAvatar()
		if discordAvatarLoaded then
			return
		end
		local url = jdVar("JD_DISCORD_PFP")
		if type(url) ~= "string" or url == "" then
			return
		end
		local asset = getAvatarIcon(LocalPlayer.UserId, url)
		if asset and pcall(function()
			pcall(function()
				if ProfileAvatar.iconLabel then
					ProfileAvatar.iconLabel.Image = asset
					ProfileAvatar.iconLabel.ImageColor3 = c3rgb(255, 255, 255)
				elseif ProfileAvatar.titleRow then
					for _, d in ProfileAvatar.titleRow:GetDescendants() do
						if d:IsA("ImageLabel") then
							d.Image = asset
							break
						end
					end
				end
			end)
		end) then
			discordAvatarLoaded = true
		end
	end
	task.spawn(tryDiscordAvatar)
	-- Key/auth/expiry and Discord-linked stats cards were intentionally removed
	-- from Home; only the avatar banner, session timer and community embed stay.
	local DiscordSection = (function() Tabs.Home:CreateSection({ icon = getIcon("info"), name = "Community & Info" }); return Tabs.Home end)();
	Tabs.Home:CreateText({ icon = getIcon("info"), text = "Katchi Hub V9\nGuts & BlackPowder Script Hub\nMade by Yuki" })
	-- Session box: live session time only (no execution/key/script trackers).
	local StatsSection = (function() Tabs.Home:CreateSection({ icon = getIcon("send"), name = "Session & Feedback" }); return Tabs.Home end)();
	local sessionStart = _G.KatchiSessionStart or tick_()
	local function statsText()
		local elapsed = mathMax(0, tick_() - sessionStart)
		local h = mathFloor(elapsed / 3600)
		local m = mathFloor(elapsed % 3600 / 60)
		local s = mathFloor(elapsed % 60)
		return strFormat("Session Time: %02d:%02d:%02d", h, m, s)
	end
	local StatsCard = Tabs.Home:CreateText({ icon = getIcon("send"), text = statsText() })
	local homeStatsRunning = true
	function _G.KatchiHomeCleanup()
		homeStatsRunning = false
	end
	task.spawn(function()
		while homeStatsRunning do
			task.wait(1)
			if not homeStatsRunning then
				break
			end
			pcall(function()
				StatsCard:Set(statsText())
				tryDiscordAvatar()
			end)
		end
	end)
	-- Discord constants
	local discordInvite = "https://discord.gg/" .. DISCORD_INVITE_CODE
	local widgetUrl = "https://discord.com/api/guilds/" .. DISCORD_GUILD_ID .. "/widget.json"
	local inviteApiUrl = "https://discord.com/api/v10/invites/" .. DISCORD_INVITE_CODE .. "?with_counts=true"
	local TOTAL_MEMBERS = 3000
	local serverName = "Katchi Hub"
	-- Visual embed-style card: cached guild icon on the left, name + live
	-- online/member counts + invite on the right. Only local assets go to Rayfield.
	local DiscordCard = Tabs.Home:CreateText({
		icon = getIcon("activity"),
		name = serverName,
		text = "<font size=\"19\"><b>Katchi Hub</b></font>\n"
			.. "<font color=\"#43B581\">Loading online...</font>\n"
			.. "<font size=\"12\" color=\"#9A9AAA\">discord.gg/" .. DISCORD_INVITE_CODE .. "</font>",
	})
	pcall(function()
		DiscordCard.main.AutomaticSize = Enum.AutomaticSize.None
		DiscordCard.main.Size = UDim2.new(1, -20, 0, 116)
		DiscordCard.main.BackgroundColor3 = c3rgb(24, 23, 33)
		DiscordCard.main.BackgroundTransparency = 0.22
		local cardCorner = Instance.new("UICorner")
		cardCorner.CornerRadius = UDim.new(0, 12)
		cardCorner.Parent = DiscordCard.main
		local cardStroke = Instance.new("UIStroke")
		cardStroke.Color = c3rgb(88, 101, 242)
		cardStroke.Transparency = 0.65
		cardStroke.Thickness = 1
		cardStroke.Parent = DiscordCard.main
		local mainLayout = DiscordCard.main:FindFirstChildOfClass("UIListLayout")
		if mainLayout then
			mainLayout.FillDirection = Enum.FillDirection.Horizontal
			mainLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			mainLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			mainLayout.Padding = UDim.new(0, 14)
		end
		if DiscordCard.titleRow then
			DiscordCard.titleRow.AutomaticSize = Enum.AutomaticSize.None
			DiscordCard.titleRow.Size = UDim2.new(0, 64, 1, 0)
			local rowLayout = DiscordCard.titleRow:FindFirstChildOfClass("UIListLayout")
			if rowLayout then
				rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
				rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			end
		end
		if DiscordCard.title then
			DiscordCard.title.Visible = false
		end
		if DiscordCard.iconLabel then
			DiscordCard.iconLabel.Size = UDim2.new(0, 58, 0, 58)
			DiscordCard.iconLabel.ScaleType = Enum.ScaleType.Fit
			local iconCorner = Instance.new("UICorner")
			iconCorner.CornerRadius = UDim.new(1, 0)
			iconCorner.Parent = DiscordCard.iconLabel
		end
		if DiscordCard.body then
			DiscordCard.body.AutomaticSize = Enum.AutomaticSize.None
			DiscordCard.body.Size = UDim2.new(1, -82, 0, 72)
			DiscordCard.body.TextSize = 15
			DiscordCard.body.TextYAlignment = Enum.TextYAlignment.Center
		end
	end)
	Tabs.Home:CreateButton({ icon = getIcon("copy"),
	name = "Copy Invite",
	callback = function()
			setclipboard(discordInvite)
			Window:Notify({
	title = "Copied!",
	content = "Discord invite link has been copied to your clipboard.",
	duration = 3,
	icon = getIcon("link"),
})
		end,
})
	-- Live card updater: widget.json = name + presence, invite API = members + icon hash.
	local function updateDiscordCard()
		local okRun, errRun = pcall(function()
			local online, members = 0, TOTAL_MEMBERS
			local ok, body = pcall(function()
				return game:HttpGet(widgetUrl)
			end)
			if ok and type(body) == "string" then
				local okDecode, data = pcall(function()
					return HttpService:JSONDecode(body)
				end)
				if okDecode and type(data) == "table" then
					online = tonumber(data.presence_count) or online
					if type(data.name) == "string" and data.name ~= "" then
						serverName = data.name
					end
				end
			end
			local okInvite, invite = pcall(function()
				return HttpService:JSONDecode(game:HttpGet(inviteApiUrl))
			end)
			if okInvite and type(invite) == "table" then
				members = tonumber(invite.approximate_member_count) or members
				local guild = invite.guild
				local iconHash = type(guild) == "table" and guild.icon or nil
				local asset = getDiscordGuildIcon(iconHash)
				if asset and DiscordCard.iconLabel then
					DiscordCard.iconLabel.Image = asset
					DiscordCard.iconLabel.ImageColor3 = c3rgb(255, 255, 255)
				end
			end
			DiscordCard:Set(strFormat(
				"<font size=\"19\"><b>%s</b></font>\n<font color=\"#43B581\">%d Online</font>    <font color=\"#8C91FF\">%d Members</font>\n<font size=\"12\" color=\"#9A9AAA\">discord.gg/%s</font>",
				richTextEscape(serverName), online, members, DISCORD_INVITE_CODE))
		end)
		if not okRun then
			error(errRun, 0)
		end
	end
	task.spawn(function()
		pcall(updateDiscordCard)
	end)
	local discordUpdateRunning = true
	local discordUpdateInFlight = false
	function _G.KatchiDiscordCleanup()
		discordUpdateRunning = false
	end
	task.defer(function()
		task.wait(15)
		while discordUpdateRunning do
			if not discordUpdateInFlight then
				discordUpdateInFlight = true
				task.spawn(function()
					pcall(updateDiscordCard)
					discordUpdateInFlight = false
				end)
			end
			task.wait(900)
		end
	end)
end
-- // Home Tab
-- Global toggle registry for keybinds
_G.KatchiToggles = _G.KatchiToggles or {}
_G.KatchiToggleElements = _G.KatchiToggleElements or {}
do
	-- // Main Tab
	-- ===== MAIN TAB =====
	local _ = Tabs.Main
	-- Modules (Bayonet / Melee override, safe non-blocking require)
	ReplicatedStorage:FindFirstChild("Modules")
	-- ===== Head Hit (Force Headshots) =====
	local headshotEnabled = false
	local removeBloodEnabled = false
	local hookInstalled = false
	local originalBayonetHitCheck, originalMeleeHitCheck
	local lastZombieHitTime = {}
	local ZOMBIE_HIT_COOLDOWN = 0.1
	local function getZombieModel(part)
		if not part then
			return nil
		end
		local model = part.Parent
		for _ = 1, 5 do
			if not model then
				break
			end
			if model:IsA("Model") then
				if model.Name == "m_Zombie" or model:FindFirstChild("Orig") then
					return model
				end
			end
			model = model.Parent
		end
		return nil
	end
	local function getZombieHead(zombieModel)
		if not zombieModel then
			return nil
		end
		for _, part in zombieModel:GetChildren() do
			if part.Name == "Head" then
				if part:IsA("Part") or part:IsA("MeshPart") then
					return part
				end
			end
		end
		return nil
	end
	local function resolveHeadHit(origin, direction, raycastParams)
		local _sc1 = type(raycastParams) == "table" and raycastParams.ray
		local rayResult = workspace:Raycast(origin, direction, _sc1 or raycastParams)
		if not rayResult then
			return nil
		end
		local zombieModel = getZombieModel(rayResult.Instance)
		if not zombieModel then
			return nil
		end
		local now = tick_()
		if lastZombieHitTime[zombieModel] and now - lastZombieHitTime[zombieModel] < ZOMBIE_HIT_COOLDOWN then
			return 0
		end
		local head = getZombieHead(zombieModel)
		if not head then
			return nil
		end
		local orig = zombieModel:FindFirstChild("Orig")
		if not orig then
			return nil
		end
		local hitPos = head.Position
		if removeBloodEnabled then
			local _sc3_s1 = zombieModel:FindFirstChild("HumanoidRootPart") or zombieModel:FindFirstChild("Torso")
			local rootPart = _sc3_s1
			if _sc3_s1 then
				hitPos = rootPart.Position + v3new(0, -9999, 0)
			end
		end
		return zombieModel, orig.Value, hitPos, rayResult, now
	end
	local function unifiedBayonetHitCheck(self, origin, direction, raycastParams, hitEntities)
		local zombieModel, zombieRef, hitPos, rayResult, now = resolveHeadHit(origin, direction, raycastParams)
		if zombieModel == 0 or zombieRef == 0 then
			return 0
		end
		if zombieModel then
			-- Probability roll: only force head HitChance% of the time, otherwise
			-- fall through to the game's original (legit body) hit check.
			local chance = tonumber(HeadHitChance) or 100
			if chance < 100 and math.random(1, 100) > chance then
				if originalBayonetHitCheck then
					return originalBayonetHitCheck(self, origin, direction, raycastParams, hitEntities)
				end
				return 0
			end
			self.remoteEvent:FireServer("Bayonet_HitZombie", zombieRef, hitPos, true, "Head", self.swingType)
			-- Replicate the game's hit-validation attributes the server checks (Flintlock:1241-1244).
			-- NOTE: game uses tick() epoch clock here; do NOT switch to os.clock().
			zombieRef:SetAttribute("WepHitID", tick())
			zombieRef:SetAttribute("WepHitDirection", direction.Unit * 25)
			zombieRef:SetAttribute("WepHitPos", hitPos)
			lastZombieHitTime[zombieModel] = now
			return 1
		end
		if originalBayonetHitCheck then
			return originalBayonetHitCheck(self, origin, direction, raycastParams, hitEntities)
		end
		return 0
	end
	local function unifiedMeleeHitCheck(self, origin, direction, raycastParams, hitEntities, isCharge)
		local zombieModel, zombieRef, hitPos, rayResult, now = resolveHeadHit(origin, direction, raycastParams)
		if zombieModel == 0 or zombieRef == 0 then
			return 0
		end
		if zombieModel then
			-- Probability roll: only force head HitChance% of the time, otherwise
			-- fall through to the game's original (legit body) hit check.
			local chance = tonumber(HeadHitChance) or 100
			if chance < 100 and math.random(1, 100) > chance then
				if originalMeleeHitCheck then
					return originalMeleeHitCheck(self, origin, direction, raycastParams, hitEntities, isCharge)
				end
				return 0
			end
			local char = LocalPlayer.Character
			local _sc2 = char and char:FindFirstChild("Head")
			local headPart = _sc2
			local Direction = _sc2 and (hitPos - headPart.Position).Unit or v3new(0, 1, 0)
			if isCharge then
				self.remoteEvent:FireServer("ThrustCharge", zombieRef, hitPos, rayResult.Normal)
			else
				-- Replicate the game's hit-validation attributes for this remote
				-- (same direction value that is passed to HitZombieZM).
				pcall(function()
					zombieRef:SetAttribute("WepHitID", tick())
					zombieRef:SetAttribute("WepHitDirection", direction.Unit * 25)
					zombieRef:SetAttribute("WepHitPos", hitPos)
				end)
				self.remoteEvent:FireServer("HitZombieZM", zombieRef, hitPos, true, direction.Unit * 25, "Head", rayResult.Normal, self.swingType)
			end
			lastZombieHitTime[zombieModel] = now
			return 1
		end
		if originalMeleeHitCheck then
			return originalMeleeHitCheck(self, origin, direction, raycastParams, hitEntities, isCharge)
		end
		return 0
	end
	local function swapHitCheck(modTable, key, newFn, stored)
		if not modTable then
			return stored
		end
		if type(hookfunction) == "function" then
			if not stored then
				return hookfunction(modTable[key], newFn)
			end
			hookfunction(modTable[key], newFn)
			return stored
		end
		if not stored then
			stored = modTable[key]
		end
		modTable[key] = newFn
		return stored
	end
	local function restoreHitCheck(modTable, key, origFn)
		if not modTable or not origFn then
			return
		end
		if type(hookfunction) == "function" then
			hookfunction(modTable[key], origFn)
		else
			modTable[key] = origFn
		end
	end
	local function updateHitHooks()
		-- Hitbox Expanded parts have stealth names. Without this hook installed,
		-- the game's original hit check sends that name to the server, which rejects
		-- it. Installing the hook lets us translate any hit on our part into a valid
		-- head hit with the proper part name/attributes.
		local shouldHook = headshotEnabled or hitboxEnabled
		local rs = ReplicatedStorage
		local weapons = ReplicatedStorage:FindFirstChild("Modules") and rs.Modules:FindFirstChild("Weapons")
		if shouldHook and not hookInstalled then
			if weapons then
				local success, FlintLock = pcall(require, weapons:FindFirstChild("Flintlock"))
				if success and FlintLock then
					originalBayonetHitCheck = swapHitCheck(FlintLock, "BayonetHitCheck", unifiedBayonetHitCheck, originalBayonetHitCheck)
				end
				local success2, MeleeBase = pcall(require, weapons:FindFirstChild("MeleeBase"))
				if success2 and MeleeBase then
					originalMeleeHitCheck = swapHitCheck(MeleeBase, "MeleeHitCheck", unifiedMeleeHitCheck, originalMeleeHitCheck)
				end
			end
			hookInstalled = true
		elseif not shouldHook and hookInstalled then
			if weapons then
				if originalBayonetHitCheck then
					local success, FlintLock = pcall(require, weapons:FindFirstChild("Flintlock"))
					if success and FlintLock then
						restoreHitCheck(FlintLock, "BayonetHitCheck", originalBayonetHitCheck)
					end
				end
				if originalMeleeHitCheck then
					local success, MeleeBase = pcall(require, weapons:FindFirstChild("MeleeBase"))
					if success and MeleeBase then
						restoreHitCheck(MeleeBase, "MeleeHitCheck", originalMeleeHitCheck)
					end
				end
			end
			hookInstalled = false
		end
	end
	-- Re-hook after respawn (the game re-requires/replaces weapon modules each round)
	_G.KatchiConns = _G.KatchiConns or {}
	if _G.KatchiConns.headshotRespawn then
		pcall(function()
			_G.KatchiConns.headshotRespawn:Disconnect()
		end)
	end
	_G.KatchiConns.headshotRespawn = LocalPlayer.CharacterAdded:Connect(function()
		task.wait(1)
		if headshotEnabled then
			pcall(updateHitHooks)
		end
	end)
	-- ---------- Head Hit Section ----------
	-- Head Hit accuracy lives on the Combat tab / Head Hit section
	HeadHitEnabled = false
	-- Global for keybind access
	HeadHitChance = 85
	-- Global headshot probability (1-100). 1 = legit/misses a lot, 50 = coin flip, 100 = always head.
	local function notifyAndLock(title, desc, widgets)
		pcall(function()
			if Window then
				Window:Notify({
	title = title,
	content = desc,
	duration = 4,
	icon = getIcon("info"),
})
			end
		end)
		pcall(function()
			for _, w in widgets or {} do
				if w and type(w.Set) == "function" then
					w:Set(false)
				end
			end
		end)
	end
	local function notifyErrorAndLock(toggle)
		notifyAndLock("Aiming \u{2014} Error", "Head Hit had an error and will be locked.", toggle and { toggle } or {})
	end
	-- ===== AURA EFFECTS — Accuracy (force headshots) =====
	local HeadHitToggle
	Tabs.Main:CreateSection({ icon = getIcon("skull"), name = "Head Hit" });
	HeadHitToggle = Tabs.AuraEffects:CreateToggle({ icon = getIcon("anims"),
	name = "Head Hit",
	description = "Forces Attacks To Redirect to the zombies Head.",
	value = false,
	flag = "HeadHit",
	callback = function(value)
			HeadHitEnabled = value
			headshotEnabled = value
			local ok = pcall(updateHitHooks)
			if not ok then
				HeadHitEnabled = false
				headshotEnabled = false
				pcall(updateHitHooks)
				notifyErrorAndLock(HeadHitToggle)
				return
			end
			pcall(function()
				if Window then
					Window:Notify({
	title = "Aiming",
	content = value and "Head Hit enabled" or "Head Hit disabled",
	duration = 2,
	icon = value and "crosshair" or "crosshair-off",
})
				end
			end)
		end,
})
	Toggles["HeadHit"] = HeadHitToggle
	-- Store toggle reference globally for keybind access
	_G.KatchiToggleElements.HeadHit = Toggles.HeadHit
	Tabs.AuraEffects:CreateSlider({ icon = getIcon("pvp"),
	name = "Head Hit Chance",
	description = "Headshot probability",
	range = { 1, 100 },
	increment = 1,
	value = 100,
	flag = "HeadHitChance",
	callback = function(value)
			HeadHitChance = math.clamp(math.floor(tonumber(value) or 100), 1, 100)
		end,
})
	_G.KatchiToggles.HeadHit = { element = HeadHitToggle,
		["getState"] = function()
			return HeadHitEnabled
		end,
		
		["setState"] = function(v)
			HeadHitEnabled = v
			if Toggles.HeadHit then
				Toggles.HeadHit:Set(v)
			end
		end
	}
	-- ---------- Legit / Auto Jump Section ----------
	local LegitGroup = (function() Tabs.LocalPlayer:CreateSection({ icon = getIcon("move"), name = "Movement" }); return Tabs.LocalPlayer end)();
	local TARGET_ANIM_IDS = { "rbxassetid://17406577733", "rbxassetid://15669224658", "rbxassetid://12591948314",
		"rbxassetid://12333491302"
	}
	AutoJumpHeight = 7.2
	AutoJumpCooldown = 0
	local lastJumpTime = 0
	local TARGETS = {}
	for _, v in TARGET_ANIM_IDS do
		local id = tostring(v)
		if id:match("^%d+$") then
			id = "rbxassetid://" .. id
		end
		TARGETS[id] = true
	end
	local humanoid, animator
	local playedTracks = {}
	local function normalizeAnimId(id)
		if not id then
			return nil
		end
		local s = tostring(id)
		if s:match("^%d+$") then
			return "rbxassetid://" .. s
		end
		return s
	end
	local function trackIsTarget(track)
		if not track or not track.IsPlaying then
			return false
		end
		local anim = track.Animation
		if not anim or not anim.AnimationId then
			return false
		end
		local aId = normalizeAnimId(anim.AnimationId)
		return aId and TARGETS[aId]
	end
	local function doJump()
		if not humanoid or not humanoid.Parent then
			return
		end
		local now = time()
		if AutoJumpCooldown > 0 and now - lastJumpTime < AutoJumpCooldown then
			return
		end
		lastJumpTime = now
		task.spawn(function()
			pcall(function()
				local timeout = 1
				local startTime = time()
				while time() - startTime < timeout do
					local state = humanoid:GetState()
					local _sc3_s1 = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed
					local _sc3_s2 = _sc3_s1 or state == Enum.HumanoidStateType.RunningNoPhysics
					if _sc3_s2 or state == Enum.HumanoidStateType.Climbing then
						break
					end
					task.wait(0.05)
				end
				do
					local gravity = workspace.Gravity
					local jumpHeight = AutoJumpHeight or 3.5
					local jumpVelocity = mathSqrt(2 * gravity * jumpHeight)
					local character = LocalPlayer.Character
					local _sc3 = character and character:FindFirstChild("HumanoidRootPart")
					local hrp = _sc3
					if _sc3 then
						humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
						local currentVel = hrp.AssemblyLinearVelocity
						hrp.AssemblyLinearVelocity = v3new(currentVel.X, jumpVelocity, currentVel.Z)
					end
				end
			end)
		end)
	end
	local monitoringConn
	local function startMonitoring()
		if monitoringConn then
			return
		end
		if not animator then
			return
		end
		monitoringConn = animator.AnimationPlayed:Connect(function(track)
			if trackIsTarget(track) and not playedTracks[track] then
				playedTracks[track] = true
				pcall(doJump)
				local stoppedConn
				stoppedConn = track.Stopped:Connect(function()
					playedTracks[track] = nil
					if stoppedConn then
						pcall(function()
							stoppedConn:Disconnect()
						end)
						stoppedConn = nil
					end
				end)
			end
		end)
	end
	local function stopMonitoring()
		if monitoringConn then
			pcall(function()
				monitoringConn:Disconnect()
			end)
			monitoringConn = nil
		end
		playedTracks = {}
	end
	local function refreshCharacter(char)
		-- The old connection belongs to the previous character's Animator. Clear it
		-- or startMonitoring() will refuse to rebind after a respawn / new match.
		stopMonitoring()
		lastJumpTime = 0
		playedTracks = {}
		humanoid = char and char:FindFirstChildOfClass("Humanoid") or nil
		animator = nil
		if humanoid then
			animator = humanoid:FindFirstChildOfClass("Animator")
			if not animator then
				animator = Instance.new("Animator")
				animator.Name = stealthName("anim")
				animator.Parent = humanoid
			end
		end
	end
	refreshCharacter(LocalPlayer.Character)
	local function restoreAutoJump()
		local persisted = false
		pcall(function()
			persisted = LocalPlayer:GetAttribute("AutoJumpEnabled")
		end)
		if persisted then
			task.delay(0.3, startMonitoring)
		end
	end
	restoreAutoJump()
	local autoJumpCharConnection
	local function setupAutoJumpCharConnection()
		if autoJumpCharConnection then
			pcall(function()
				autoJumpCharConnection:Disconnect()
			end)
		end
		autoJumpCharConnection = LocalPlayer.CharacterAdded:Connect(function(ch)
			ch:WaitForChild("Humanoid", 5)
			ch:WaitForChild("HumanoidRootPart", 5)
			refreshCharacter(ch)
			restoreAutoJump()
		end)
	end
	setupAutoJumpCharConnection()
	function _G.AutoJumpCharConnectionCleanup()
		if autoJumpCharConnection then
			pcall(function()
				autoJumpCharConnection:Disconnect()
			end)
			autoJumpCharConnection = nil
		end
	end
	-- ===== MAIN & COMBAT — Movement (combat jumping) =====
	Tabs.Main:CreateSection({ icon = getIcon("move"), name = "Movement / Combat" });
	local AutoJumpToggle = Tabs.Main:CreateToggle({ icon = getIcon("zap"),
	name = "Auto Jump",
	description = "Makes you jump When Thrusting Your Weapon",
	value = false,
	flag = "AutoJump",
	callback = function(value)
			pcall(function()
				LocalPlayer:SetAttribute("AutoJumpEnabled", value)
			end)
			if value then
				startMonitoring()
				Window:Notify({
	title = "Jump On Swing",
	content = "Auto Jump Enabled",
	duration = 2,
	icon = getIcon("move"),
})
			else
				stopMonitoring()
				Window:Notify({
	title = "Jump On Swing",
	content = "Auto Jump Disabled",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
})
	Toggles["AutoJump"] = AutoJumpToggle
	_G.KatchiToggleElements.AutoJump = AutoJumpToggle
	Tabs.Main:CreateSlider({ icon = getIcon("zap"),
	name = "Jump Height",
	range = { 1, 10 },
	increment = 1,
	value = 3.5,
	suffix = " studs",
	flag = "JumpHeight",
	callback = function(value)
			AutoJumpHeight = value
		end,
})
	Tabs.Main:CreateSlider({ icon = getIcon("zap"),
	name = "Jump Cooldown",
	range = { 0, 2 },
	increment = 0.1,
	value = 0,
	suffix = "s",
	flag = "JumpCooldown",
	callback = function(value)
			AutoJumpCooldown = value
		end,
})
	-- ---------- Hitbox Section ----------
	-- Hitbox controls live on the Combat tab
	hitboxEnabled = false
	hitboxSize = 10
	local zombieFolder = Workspace:FindFirstChild("Zombies")
	if not zombieFolder then
		-- zombie folder not present yet
	end
	local function getZombieRoot()
		return Workspace:FindFirstChild("Zombies")
	end
	local function notifyHitboxErrorAndLock(widgets)
		notifyAndLock("Hitbox \u{2014} Error", "Hitbox had an error and will be locked.", widgets)
	end
	local hitboxParts = setmetatable({}, { __mode = "k" })
	local refreshHitboxVisual
	local function stealthHitboxName()
		if type(_G.getRandomStealthName) == "function" then
			local n = _G.getRandomStealthName()
			if type(n) == "string" and n ~= "" then
				return n
			end
		end
		local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
		local out = {}
		for i = 1, 12 do
			local a, b = math.random(1, #chars), math.random(1, #chars)
			out[i] = chars:sub(a, a) .. chars:sub(b, b)
		end
		return table.concat(out):sub(1, 12)
	end
	local function zombieIsSpawning(z)
		if not z then
			return true
		end
		local ok, state = pcall(function()
			local st = z:FindFirstChild("State", true)
			return st and tostring(st.Value) or nil
		end)
		if ok and state then
			return state == "Spawn"
		end
		local ok2, flag = pcall(function()
			return z:GetAttribute("Spawning")
		end)
		return ok2 and flag == true
	end
	local function safeCreateHitbox(parent, size, attachPart)
		local ok, result = pcall(function()
			if not parent or not parent.Parent or not attachPart or not attachPart.Parent then
				return nil
			end
			local part = Instance.new("Part")
			-- Never use obvious names: the game scans fresh zombie models for
			-- unexpected children while they spawn.
			part.Name = stealthHitboxName()
			part.Size = v3new(size, size, size)
			part.Transparency = 1
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = true
			part.CanTouch = false
			part.Massless = true
			part.CFrame = attachPart.CFrame
			part.Parent = attachPart
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = attachPart
			weld.Part1 = part
			weld.Parent = part
			return part
		end)
		return ok, result
	end
	local function addOuterHitbox(zombie)
		if not zombie or not zombie.Parent then
			return
		end
		local refs = hitboxParts[zombie]
		local hrp = zombie:FindFirstChild("HumanoidRootPart")
		if hrp and not (refs and refs.outer and refs.outer.Parent) then
			local ok, part = safeCreateHitbox(zombie, hitboxSize, hrp)
			if ok and part then
				refs = refs or {}
				refs.outer = part
				hitboxParts[zombie] = refs
				pcall(refreshHitboxVisual)
			end
		end
		return true
	end
	local function addHeadHitbox(zombie)
		if not zombie or not zombie.Parent then
			return
		end
		local refs = hitboxParts[zombie]
		local head = zombie:FindFirstChild("Head")
		if head and not (refs and refs.head and refs.head.Parent) then
			local ok, part = safeCreateHitbox(zombie, hitboxSize / 2, head)
			if ok and part then
				refs = refs or {}
				refs.head = part
				hitboxParts[zombie] = refs
			end
		end
		return true
	end
	local function removeHitboxes(zombie)
		if not zombie then
			return
		end
		pcall(function()
			local refs = hitboxParts[zombie]
			if refs then
				if refs.outer then refs.outer:Destroy() end
				if refs.head then refs.head:Destroy() end
				if refs.viz then refs.viz:Destroy() end
				hitboxParts[zombie] = nil
			end
		end)
	end
	local function updateHitboxes(zombie)
		if not zombie then
			return true
		end
		if hitboxEnabled then
			-- Touching a model during its spawn phase is a strong ban signal.
			if zombieIsSpawning(zombie) then
				return true
			end
			removeHitboxes(zombie)
			task.wait(0.05 + math.random() * 0.05)
			addOuterHitbox(zombie)
			addHeadHitbox(zombie)
		else
			removeHitboxes(zombie)
		end
		return true
	end
	local _hitboxUpdateQueue = {}
	local _hitboxUpdateProcessing = false
	local _hitboxUpdatesPerFrame = 3
	local _lastHitboxUpdateTime = 0
	local _hitboxUpdateThrottle = 0.1
	local function _processHitboxQueue()
		local _sc1 = _hitboxUpdateProcessing
		if if _hitboxUpdateProcessing then _sc1 else #_hitboxUpdateQueue == 0 then
			return
		end
		_hitboxUpdateProcessing = true
		local now = time()
		if now - _lastHitboxUpdateTime < _hitboxUpdateThrottle then
			_hitboxUpdateProcessing = false
			return
		end
		_lastHitboxUpdateTime = now
		task.spawn(function()
			local processed = 0
			while #_hitboxUpdateQueue > 0 and processed < _hitboxUpdatesPerFrame do
				local zombie = table.remove(_hitboxUpdateQueue, 1)
				if zombie and zombie.Parent then
					pcall(function()
						updateHitboxes(zombie)
					end)
					processed = processed + 1
				end
			end
			_hitboxUpdateProcessing = false
			if #_hitboxUpdateQueue > 0 then
				task.defer(_processHitboxQueue)
			end
		end)
	end
	local function _queueHitboxUpdate(zombie)
		if not zombie or not zombie.Parent then
			return
		end
		for _, z in _hitboxUpdateQueue do
			if z == zombie then
				return
			end
		end
		table.insert(_hitboxUpdateQueue, zombie)
		_processHitboxQueue()
	end
	local function _forEachZombieModel(container, callback)
		if not container or not callback then
			return
		end
		for _, child in container:GetChildren() do
			if child:IsA("Model") then
				callback(child)
			elseif child:IsA("Folder") then
				_forEachZombieModel(child, callback)
			end
		end
	end
	local function _applyHitboxToAll()
		local currentZombieFolder = getZombieRoot()
		if currentZombieFolder then
			_forEachZombieModel(currentZombieFolder, _queueHitboxUpdate)
		end
		local cam = Workspace:FindFirstChild("Camera")
		if cam then
			for _, zombie in cam:GetChildren() do
				if zombie.Name == "m_Zombie" then
					_queueHitboxUpdate(zombie)
				end
			end
		end
	end
	local function setHitboxSize(newSize, widgetsToLock)
		hitboxSize = newSize
		pcall(refreshHitboxVisual)
		if hitboxEnabled then
			local ok, err = pcall(_applyHitboxToAll)
			if not ok then
				warn("setHitboxSize encountered an error:", err)
				notifyHitboxErrorAndLock(widgetsToLock)
			end
		end
	end
	local function toggleHitboxExpander(enabled, widgetsToLock)
		hitboxEnabled = enabled
		pcall(refreshHitboxVisual)
		-- The hit-check hook must track the hitbox state too, otherwise stealth
		-- hitbox parts get reported to the server with their random names.
		pcall(updateHitHooks)
		local ok, err = pcall(_applyHitboxToAll)
		if not ok then
			warn("toggleHitboxExpander encountered an error:", err)
			hitboxEnabled = false
			pcall(function()
				local currentZombieFolder = getZombieRoot()
				if currentZombieFolder then
					_forEachZombieModel(currentZombieFolder, removeHitboxes)
				end
				local cam = Workspace:FindFirstChild("Camera")
				if cam then
					for _, z in cam:GetChildren() do
						if z.Name == "m_Zombie" then
							removeHitboxes(z)
						end
					end
				end
			end)
			notifyHitboxErrorAndLock(widgetsToLock)
		end
	end
	local _hitboxConns = {}
	local function setupHitboxWatchers()
		for _, c in _hitboxConns do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(_hitboxConns)
		local zf = Workspace:FindFirstChild("Zombies")
		if zf then
			for _, name in { "Agent", "Slim" } do
				local folder = zf:FindFirstChild(name)
				if folder then
					table.insert(_hitboxConns, folder.ChildAdded:Connect(function(child)
						if child:IsA("Model") and hitboxEnabled then
							task.delay(1.8 + math.random() * 0.9, function()
								if child.Parent and hitboxEnabled then
									_queueHitboxUpdate(child)
								end
							end)
						end
					end))
				end
			end
		end
		local cam = Workspace:FindFirstChild("Camera")
		if cam then
			table.insert(_hitboxConns, cam.ChildAdded:Connect(function(child)
				if child.Name == "m_Zombie" and hitboxEnabled then
					task.delay(1.8 + math.random() * 0.9, function()
						if child.Parent and hitboxEnabled then
							_queueHitboxUpdate(child)
						end
					end)
				end
			end))
		end
	end
	setupHitboxWatchers()
	function _G.HitboxConnectionCleanup()
		for _, c in _hitboxConns do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(_hitboxConns)
	end
	-- Lightweight hitbox visual: a single handle adornment, no per-frame creation.
	local hitboxVisualEnabled = false
	refreshHitboxVisual = function()
		-- Draw on the ZOMBIES whose hitboxes are expanded, not on the player.
		pcall(function()
			for model, refs in pairs(hitboxParts) do
				if not model or not model.Parent then
					continue
				end
				local host = refs.outer and refs.outer.Parent or model:FindFirstChild("HumanoidRootPart")
				if hitboxVisualEnabled and hitboxEnabled and host then
					local viz = refs.viz
					if not viz or viz.Parent ~= host then
						if viz then viz:Destroy() end
						viz = Instance.new("SphereHandleAdornment")
						viz.Name = stealthName("hitbox")
						viz.Adornee = host
						viz.AlwaysOnTop = true
						viz.ZIndex = 2
						viz.Color3 = c3rgb(249, 38, 114)
						viz.Transparency = 0.9
						viz.Parent = host
						refs.viz = viz
					end
					viz.Radius = mathMax(1, tonumber(hitboxSize) or 10) / 2
				elseif refs.viz then
					refs.viz:Destroy()
					refs.viz = nil
				end
			end
		end)
	end

	local toggleWidgetRef, sliderSizeWidgetRef, sliderRangeWidgetRef
	Tabs.Main:CreateSection({ icon = getIcon("move"), name = "Hitbox" });
	-- ===== AURA EFFECTS — Hitbox (easier hits) =====
	toggleWidgetRef = Tabs.AuraEffects:CreateToggle({ icon = getIcon("disc"),
	name = "Hitbox Expander",
	description = "Expands zombie hitboxes for easier hits.",
	value = false,
	flag = "HitboxExpander",
	callback = function(value)
			toggleHitboxExpander(value, { toggleWidgetRef, sliderSizeWidgetRef, sliderRangeWidgetRef })
			pcall(function()
				if Window then
					Window:Notify({
	title = "Hitbox",
	content = value and "Hitbox Expander enabled" or "Hitbox Expander disabled",
	duration = 2,
	icon = value and "scan" or "scan-line",
})
				end
			end)
		end,
})
	Toggles["HitboxExpander"] = toggleWidgetRef
	_G.KatchiToggleElements.HitboxExpander = toggleWidgetRef
	local hitboxVisualToggle = Tabs.AuraEffects:CreateToggle({ icon = getIcon("color"),
	name = "Show Hitbox Visual",
	description = "Shows a subtle sphere for the expanded hitbox radius.",
	value = true,
	flag = "HitboxVisual",
	callback = function(v)
		hitboxVisualEnabled = v
		pcall(refreshHitboxVisual)
	end,
})
	Toggles["HitboxVisual"] = hitboxVisualToggle
	_G.KatchiToggleElements.HitboxVisual = hitboxVisualToggle
	sliderSizeWidgetRef = Tabs.AuraEffects:CreateSlider({ icon = getIcon("target"),
	name = "Hitbox Zombie Size",
	range = { 1, 30 },
	increment = 1,
	value = hitboxSize or 10,
	flag = "HitboxSize",
	callback = function(value)
			setHitboxSize(value, { toggleWidgetRef, sliderSizeWidgetRef, sliderRangeWidgetRef })
		end,
})
	sliderRangeWidgetRef = Tabs.AuraEffects:CreateSlider({ icon = getIcon("zap"),
	name = "Hitbox Zombie Range",
	range = { 0, 30 },
	increment = 1,
	value = _G.MaxRange or 30,
	flag = "HitboxRange",
	callback = function(value)
			local ok, err = pcall(function()
				_G.MaxRange = value
			end)
			if not ok then
				warn("Setting MaxRange failed:", err)
				notifyHitboxErrorAndLock({ toggleWidgetRef, sliderSizeWidgetRef, sliderRangeWidgetRef })
			end
		end,
})
	if not zombieFolder and Workspace:FindFirstChild("Camera") == nil then
		warn("Hitbox Locked Due to an error.")
		notifyHitboxErrorAndLock({ toggleWidgetRef, sliderSizeWidgetRef, sliderRangeWidgetRef })
	end
	-- ---------- Shove Hitbox & Auto Parry Sapper ----------
	task.wait(0.1)
	local ShoveHitboxGroup = Tabs.Classes;
	ShoveHitboxExpanderEnabled = false
	ShoveHitboxExpanderRange = 20
	ShoveHitboxExpanderTargets = 10
	ShoveHitboxExpanderDelay = 0.03
	ShoveHitboxAnimConnection = nil
	local ShoveHitboxToggle = Tabs.Classes:CreateToggle({ icon = getIcon("esp"),
	name = "Shove Hitbox Expander",
	description = "Will make the Shove Hitbox Larger.",
	value = false,
	flag = "ShoveHitbox",
	callback = function(v)
			ShoveHitboxExpanderEnabled = v
			if not v and ShoveHitboxAnimConnection then
				pcall(function()
					ShoveHitboxAnimConnection:Disconnect()
				end)
				ShoveHitboxAnimConnection = nil
			elseif v and _G.AttachShoveHitboxWatcher then
				pcall(_G.AttachShoveHitboxWatcher)
			end
			Window:Notify({
	title = "Shove Hitbox Expander",
	content = v and "Shove Hitbox Expander Enabled" or "Shove Hitbox Expander Disabled",
	duration = 2,
	icon = v and "zap" or "x",
})
		end,
})
	Toggles["ShoveHitbox"] = ShoveHitboxToggle
	_G.KatchiToggleElements.ShoveHitbox = ShoveHitboxToggle
	Tabs.Classes:CreateSlider({ icon = getIcon("zap"),
	name = "Hit Range",
	range = { 1, 30 },
	increment = 1,
	value = 12,
	flag = "ShoveRange",
	callback = function(v)
			ShoveHitboxExpanderRange = v
		end,
})
	Tabs.Classes:CreateSlider({ icon = getIcon("heart"),
	name = "Max Targets",
	range = { 1, 10 },
	increment = 1,
	value = 10,
	flag = "ShoveTargets",
	callback = function(v)
			ShoveHitboxExpanderTargets = v
		end,
})
	AutoParrySapperMeleeEnabled = false
	Tabs.Classes:CreateDivider({ text = "Auto Parry", icon = getIcon("move") })
	local AutoParrySapperToggle = Tabs.Classes:CreateToggle({ icon = getIcon("classes"),
	name = "Auto Parry Sapper",
	description = "Will Parry An Zapper When Its Attacking (Axe And Pickaxe).",
	value = false,
	flag = "AutoParrySapper",
	callback = function(v)
			AutoParrySapperMeleeEnabled = v
			if v then
				pcall(function()
					if _G.KatchiStartAutoParrySapperMeleeLoop then
						_G.KatchiStartAutoParrySapperMeleeLoop()
					end
				end)
			else
				pcall(function()
					if _G.KatchiStopAutoParrySapperMeleeLoop then
						_G.KatchiStopAutoParrySapperMeleeLoop()
					end
				end)
			end
			Window:Notify({
	title = "Auto Parry Sapper",
	content = v and "Auto Parry Enabled" or "Auto Parry Disabled",
	duration = 2,
	icon = v and "shield" or "shield-off",
})
		end,
})
	Toggles["AutoParrySapper"] = AutoParrySapperToggle
	_G.KatchiToggleElements.AutoParrySapper = AutoParrySapperToggle
	local function cleanup()
		HeadHitEnabled = false
		headshotEnabled = false
		pcall(updateHitHooks)
	end
	_G.KatchiHeadHitCleanup = cleanup
end
-- // Main Tab
do
	-- // ESP Tab
	-- ===== ESP TAB =====
	local EspTab = Tabs.ESP
	local ESPTab_InitComplete = false
	-- Zombie ESP selector lives on the Zombie ESP tab
	local IdentifiedIgniters = setmetatable({}, { __mode = "k" })
	ESPConfigs = _G.ESPConfigs or { 
		Bomber = { color = c3rgb(255, 180, 60), label = "Barrel",
			["match"] = function(model)
				if not model or not model:IsA("Model") then
					return false
				end
				local _sc3 = _G.GetZombieTypeFromModel and _G.GetZombieTypeFromModel(model)
				local zType = _sc3
				if _sc3 then
					return zType == "Bomber"
				end
				return model:FindFirstChild("Barrel") ~= nil
			end
		},
		
		Cuirassier = { color = c3rgb(0, 200, 255), label = "Cuirassier",
			["match"] = function(model)
				local _sc2 = _G.GetZombieTypeFromModel and _G.GetZombieTypeFromModel(model)
				local zType = _sc2
				if _sc2 then
					return zType == "Cuirassier"
				end
				return model:FindFirstChild("Sword") ~= nil
			end
		},
		
		Runner = { color = c3rgb(255, 0, 0), label = "Runner",
			["match"] = function(model)
				local _sc2 = _G.GetZombieTypeFromModel and _G.GetZombieTypeFromModel(model)
				local zType = _sc2
				if _sc2 then
					return zType == "Runner"
				end
				return model:FindFirstChild("Eye") and not model:FindFirstChild("Axe") and model:FindFirstChild("Head")
			end
		},
		
		Zapper = { color = c3rgb(0, 255, 0), label = "Zapper",
			["match"] = function(model)
				local _sc2 = _G.GetZombieTypeFromModel and _G.GetZombieTypeFromModel(model)
				local zType = _sc2
				if _sc2 then
					return zType == "Zapper"
				end
				return model:FindFirstChild("Axe") and model:FindFirstChild("Head")
			end
		},
		
		Igniter = { color = c3rgb(255, 255, 0), label = "Igniter",
			["match"] = function(model)
				if not model or not model:IsA("Model") then
					return false
				end
				local _sc3 = _G.GetZombieTypeFromModel and _G.GetZombieTypeFromModel(model)
				local zType = _sc3
				if _sc3 then
					return zType == "Igniter"
				end
				if model:FindFirstChild("Whale Oil Lantern") then
					IdentifiedIgniters[model] = true
					return true
				end
				if IdentifiedIgniters[model] and not model:FindFirstChild("Whale Oil Lantern") then
					IdentifiedIgniters[model] = nil
					return false
				end
				return false
			end
		},
		
		Shambler = { color = c3rgb(180, 180, 255), label = "Shambler",
			["match"] = function(model)
				if not model or not model:IsA("Model") then
					return false
				end
				local _sc3 = _G.GetZombieTypeFromModel and _G.GetZombieTypeFromModel(model)
				local zType = _sc3
				if _sc3 then
					return zType == "Shambler"
				end
				if model.Name ~= "m_Zombie" then
					return false
				end
				if model:FindFirstChild("Barrel") then
					return false
				end
				if model:FindFirstChild("Sword") then
					return false
				end
				if model:FindFirstChild("Eye") then
					return false
				end
				if model:FindFirstChild("Axe") then
					return false
				end
				if model:FindFirstChild("Whale Oil Lantern") then
					return false
				end
				return true
			end
		}
	}
	local ESPData = { Bomber = setmetatable({}, { __mode = "k" }), Cuirassier = setmetatable({}, { __mode = "k" }),
		Runner = setmetatable({}, { __mode = "k" }), Zapper = setmetatable({}, { __mode = "k" }),
		Igniter = setmetatable({}, { __mode = "k" }), Shambler = setmetatable({}, { __mode = "k" })
	}
	local EnabledESPs = { Bomber = false, Cuirassier = false, Runner = false, Zapper = false, Igniter = false,
		Shambler = false
	}
	local ESPModes = { Bomber = "Both", Cuirassier = "Both", Runner = "Both", Zapper = "Both", Igniter = "Both",
		Shambler = "Both"
	}
	local ShowBillboards = false
	local ChamsTransparency = 0.6
	local PerformanceMode = false
	local ChamsMaxDistance = 2000
	local ESP_CREATION_MAX_DISTANCE = 500
	local espLoopRunning = false
	local espHeartbeatConn
	local espLastTick = 0
	local ESP_TICK_INTERVAL = 0.2
	local function GetAdorneePart(model)
		if not model or not model:IsA("Model") then
			return nil
		end
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head
		end
		local hrp = model:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp
		end
		if model.PrimaryPart and model.PrimaryPart:IsA("BasePart") then
			return model.PrimaryPart
		end
		local children = model:GetChildren()
		for _, p in children do
			if p:IsA("BasePart") and p.Name ~= "Whale Oil Lantern" then
				return p
			end
		end
		for _, child in children do
			if child:IsA("Folder") or child:IsA("Model") then
				for _, p in child:GetChildren() do
					if p:IsA("BasePart") and p.Name ~= "Whale Oil Lantern" then
						return p
					end
				end
			end
		end
		return nil
	end
	local function CreateESPFollowPart()
		local part = Instance.new("Part")
		local _sc3 = _G.getRandomStealthName and _G.getRandomStealthName()
		part.Name = _sc3 or "P_" .. math.random(10000, 99999)
		part.Size = v3new(0.2, 0.2, 0.2)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Massless = true
		part.CastShadow = false
		part.Parent = workspace
		return part
	end
	-- ===== BOMBER FUSE COUNTDOWN (integrated into zombie ESP highlight) =====
	-- Burn time in seconds: red fill rises bottom-up + countdown ticks below.
	-- (Matches game fuse approx; Lit removal always ends the marker early on boom.)
	local BOOM_FUSE_DURATION = 3.5
	local function RemoveBoomCover(data)
		if data._boomCover then
			pcall(function()
				data._boomCover:Destroy()
			end)
			data._boomCover = nil
		end
		if data._boomCount then
			pcall(function()
				data._boomCount:Destroy()
			end)
			data._boomCount = nil
			data._boomCountLabel = nil
			data._boomLastTenth = nil
		end
		-- Restore pre-lit highlight colors
		local hl = data.highlight
		if hl and hl.Parent and data._boomHLFill then
			pcall(function()
				hl.FillColor = data._boomHLFill
				hl.OutlineColor = data._boomHLOutline
			end)
		end
		data._boomHLFill = nil
		data._boomHLOutline = nil
	end
	-- Tint highlight red + attach below-head countdown while the fuse burns.
	local function SetBoomTint(data, lit)
		if not lit then
			RemoveBoomCover(data)
			return
		end
		local hl = data.highlight
		if hl and hl.Parent and not data._boomHLFill then
			data._boomHLFill = hl.FillColor
			data._boomHLOutline = hl.OutlineColor
			pcall(function()
				hl.FillColor = c3rgb(255, 0, 0)
				hl.OutlineColor = c3rgb(255, 0, 0)
			end)
		end
		if not (data._boomCount and data._boomCount.Parent) then
			local headPart = data._headPart and data._headPart.Parent and data._headPart or nil
			if headPart then
				local bb = Instance.new("BillboardGui")
				local _sc7 = _G.getRandomStealthName and _G.getRandomStealthName()
				bb.Name = _sc7 or "BC_" .. math.random(10000, 99999)
				bb.Adornee = headPart
				bb.AlwaysOnTop = true
				bb.LightInfluence = 0
				bb.Size = UDim2.new(0, 90, 0, 32)
				bb.StudsOffsetWorldSpace = v3new(0, -4, 0)
				bb.MaxDistance = 1000
				bb.Enabled = true
				local lbl = Instance.new("TextLabel")
				lbl.Name = "Count"
				lbl.Size = UDim2.new(1, 0, 1, 0)
				lbl.BackgroundTransparency = 1
				lbl.Text = strFormat("%.1f", BOOM_FUSE_DURATION)
				lbl.TextColor3 = c3rgb(255, 200, 0)
				lbl.TextStrokeTransparency = 0.2
				lbl.TextScaled = true
				lbl.Font = Enum.Font.GothamBold
				lbl.Parent = bb
				bb.Parent = headPart
				data._boomCount = bb
				data._boomCountLabel = lbl
				data._boomLastTenth = nil
				pcall(function()
					if _G.protectESP then
						_G.protectESP(bb)
					end
				end)
			end
		end
	end
	local function UpdateBoomCover(data, zombie)
		local litStart = data._litStart
		if not litStart then
			RemoveBoomCover(data)
			return
		end
		-- Re-assert red tint + countdown if they were lost (recreated visuals etc.)
		if not data._boomHLFill then
			SetBoomTint(data, true)
		end
		local alpha = (tick_() - litStart) / BOOM_FUSE_DURATION
		if alpha >= 1 then
			-- Color covers the whole zombie -> countdown ended.
			RemoveBoomCover(data)
			data._litStart = nil
			return
		end
		-- Resolve a valid anchor part (cached head part preferred).
		local headPart = data._headPart
		if not (headPart and headPart.Parent) then
			headPart = GetAdorneePart(zombie)
			if not headPart then
				RemoveBoomCover(data)
				return
			end
			data._headPart = headPart
		end
		local size = data._boomSize
		local offset = data._boomOffset
		if not (size and offset) then
			-- Cache the model bounds once (bbox center relative to the head part).
			pcall(function()
				local cf, bsize = zombie:GetBoundingBox()
				data._boomSize = bsize
				data._boomOffset = cf.Position - headPart.Position
			end)
			size = data._boomSize
			offset = data._boomOffset
			if not (size and offset) then
				return
			end
		end
		local cover = data._boomCover
		if not (cover and cover.Parent) then
			cover = Instance.new("Part")
			local _sc5 = _G.getRandomStealthName and _G.getRandomStealthName()
			cover.Name = _sc5 or "BC_" .. math.random(10000, 99999)
			cover.Anchored = true
			cover.CanCollide = false
			cover.CanQuery = false
			cover.CanTouch = false
			cover.CastShadow = false
			cover.Massless = true
			cover.Color = c3rgb(255, 0, 0)
			cover.Material = Enum.Material.Neon
			cover.Transparency = 0.55
			cover.Parent = workspace
			data._boomCover = cover
		end
		local center = headPart.Position + offset
		local fullH = size.Y
		local curH = mathMax(0.25, fullH * alpha)
		local bottomY = center.Y - fullH / 2
		cover.Size = v3new(size.X, curH, size.Z)
		cover.CFrame = cfNew(center.X, bottomY + curH / 2, center.Z)
		-- Countdown label below the zombie (yellow -> red as the fuse burns).
		local countLbl = data._boomCountLabel
		if countLbl and countLbl.Parent then
			local remain = BOOM_FUSE_DURATION - (tick_() - litStart)
			if remain < 0 then
				remain = 0
			end
			local tenth = mathFloor(remain * 10 + 0.5)
			if tenth ~= data._boomLastTenth then
				data._boomLastTenth = tenth
				countLbl.Text = strFormat("%.1f", tenth / 10)
				local r = mathClamp(remain / BOOM_FUSE_DURATION, 0, 1)
				countLbl.TextColor3 = c3rgb(255, mathFloor(200 * r), 0)
			end
			local countBb = data._boomCount
			if countBb and countBb.Parent and headPart and countBb.Adornee ~= headPart then
				countBb.Adornee = headPart
			end
		end
	end
	local function CreateVisual(espType, zombie)
		local _sc2_s1 = not zombie or not zombie:IsA("Model")
		if _sc2_s1 or ESPData[espType][zombie] then
			return
		end
		local config = ESPConfigs[espType]
		local headPart = GetAdorneePart(zombie)
		if not headPart then
			return
		end
		local mode = ESPModes[espType] or "Both"
		local data = {}
		ESPData[espType][zombie] = data
		data.maxDistance = ChamsMaxDistance
		data._headPart = headPart
		local wantHighlight = (mode == "Both" or mode == "Highlight Only") and not PerformanceMode
		local wantBillboard = mode == "Both" or mode == "Billboard Only"
		if mode == "Dot Only" or PerformanceMode then
			local dotBb = Instance.new("BillboardGui")
			local _sc4 = _G.getRandomStealthName and _G.getRandomStealthName()
			dotBb.Name = _sc4 or "Dot_" .. math.random(10000, 99999)
			dotBb.Adornee = headPart
			dotBb.AlwaysOnTop = true
			dotBb.Size = UDim2.new(0, 8, 0, 8)
			dotBb.StudsOffset = v3new(0, 0, 0)
			dotBb.MaxDistance = ChamsMaxDistance
			dotBb.Parent = zombie
			data.dot = dotBb
			local dotFrame = Instance.new("Frame")
			dotFrame.Size = UDim2.new(1, 0, 1, 0)
			dotFrame.BackgroundColor3 = config.color
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = dotFrame
			dotFrame.Parent = dotBb
		end
		if wantHighlight then
			local hl = Instance.new("Highlight")
			local _sc4 = _G.getRandomStealthName and _G.getRandomStealthName()
			hl.Name = _sc4 or "HL_" .. math.random(10000, 99999)
			hl.Adornee = zombie
			hl.FillColor = config.color
			hl.OutlineColor = c3rgb(255, 255, 255)
			hl.FillTransparency = ChamsTransparency
			hl.OutlineTransparency = 0
			hl.Parent = zombie
			data.highlight = hl
		end
		if wantBillboard then
			local bb = Instance.new("BillboardGui")
			local _sc4 = _G.getRandomStealthName and _G.getRandomStealthName()
			bb.Name = _sc4 or "BB_" .. math.random(10000, 99999)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.Size = UDim2.new(0, 100, 0, 40)
			bb.StudsOffsetWorldSpace = v3new(0, 3, 0)
			bb.MaxDistance = 1000
			bb.Enabled = ShowBillboards
			data.billboard = bb
			local followPart = CreateESPFollowPart()
			followPart.CFrame = headPart.CFrame
			data.followPart = followPart
			bb.Adornee = followPart
			local frame = Instance.new("Frame")
			frame.Size = UDim2.new(1, 0, 1, 0)
			frame.BackgroundColor3 = c3rgb(30, 30, 30)
			frame.BackgroundTransparency = 0.7
			frame.BorderSizePixel = 1
			frame.BorderColor3 = config.color
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = frame
			data.frame = frame
			local lbl = Instance.new("TextLabel")
			lbl.AnchorPoint = v2new(0.5, 0)
			lbl.Position = UDim2.new(0.5, 0, 0.1, 0)
			lbl.Size = UDim2.new(0.9, 0, 0.5, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = config.label
			lbl.TextColor3 = config.color
			lbl.TextStrokeTransparency = 0.8
			lbl.TextScaled = true
			lbl.Font = Enum.Font.GothamBold
			lbl.Parent = frame
			data.label = lbl
			local distLbl = Instance.new("TextLabel")
			distLbl.AnchorPoint = v2new(0.5, 1)
			distLbl.Position = UDim2.new(0.5, 0, 0.9, 0)
			distLbl.Size = UDim2.new(0.9, 0, 0.3, 0)
			distLbl.BackgroundTransparency = 1
			distLbl.Text = "0 studs"
			distLbl.TextColor3 = c3rgb(200, 200, 200)
			distLbl.TextScaled = true
			distLbl.Font = Enum.Font.Gotham
			distLbl.Parent = frame
			data.distLabel = distLbl
			frame.Parent = bb
			bb.Parent = followPart
			-- Force the GUI to the desired state after parenting.
			bb.Enabled = ShowBillboards
		end
		local stateFolder = zombie:FindFirstChild("State")
		if stateFolder then
			data._litConn = stateFolder.ChildAdded:Connect(function(c)
				if c.Name == "Lit" then
					data._litStart = tick_()
					SetBoomTint(data, true)
				end
			end)
			data._litOutConn = stateFolder.ChildRemoved:Connect(function(c)
				if c.Name == "Lit" then
					data._litStart = nil
					SetBoomTint(data, false)
				end
			end)
			if stateFolder:FindFirstChild("Lit") then
				data._litStart = tick_()
				SetBoomTint(data, true)
			end
		end
		pcall(function()
			if _G.protectESP then
				if data.highlight then
					_G.protectESP(data.highlight)
				end
				if data.billboard then
					_G.protectESP(data.billboard)
				end
				if data.dot then
					_G.protectESP(data.dot)
				end
			end
		end)
	end
	local function RemoveVisual(espType, zombie)
		local data = ESPData[espType][zombie]
		if not data then
			return
		end
		if data.highlight then
			pcall(function()
				data.highlight:Destroy()
			end)
		end
		if data.billboard then
			pcall(function()
				data.billboard:Destroy()
			end)
		end
		if data.dot then
			pcall(function()
				data.dot:Destroy()
			end)
		end
		if data.followPart then
			pcall(function()
				data.followPart:Destroy()
			end)
		end
		if data._litConn then
			pcall(function()
				data._litConn:Disconnect()
			end)
		end
		if data._litOutConn then
			pcall(function()
				data._litOutConn:Disconnect()
			end)
		end
		RemoveBoomCover(data)
		data._litConn = nil
		data._litOutConn = nil
		data._litStart = nil
		data._boomCount = nil
		data._boomCountLabel = nil
		data._boomLastTenth = nil
		data._boomHLFill = nil
		data._boomHLOutline = nil
		data.highlight = nil
		data.billboard = nil
		data.dot = nil
		data.followPart = nil
		data.frame = nil
		data.label = nil
		data.distLabel = nil
		ESPData[espType][zombie] = nil
		if zombie then
			IdentifiedIgniters[zombie] = nil
		end
	end
	local function EnsureZombieBillboard(espType, zombie)
		if not (zombie and zombie:IsA("Model")) then
			return false
		end
		local config = ESPConfigs[espType]
		if not config then
			return false
		end
		local data = ESPData[espType][zombie]
		if not data then
			return false
		end
		-- Already valid
		if data.billboard and data.billboard.Parent then
			return true
		end
		local headPart = GetAdorneePart(zombie)
		if not headPart then
			return false
		end
		-- Ensure the invisible follow part exists, then reuse it.
		local followPart = data.followPart
		if not followPart or not followPart.Parent then
			followPart = CreateESPFollowPart()
			data.followPart = followPart
		end
		followPart.CFrame = headPart.CFrame
		local bb = Instance.new("BillboardGui")
		local _sc6 = _G.getRandomStealthName and _G.getRandomStealthName()
		bb.Name = _sc6 or "BB_" .. math.random(10000, 99999)
		bb.Adornee = followPart
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.Size = UDim2.new(0, 100, 0, 40)
		bb.StudsOffsetWorldSpace = v3new(0, 3, 0)
		bb.MaxDistance = 1000
		bb.Enabled = ShowBillboards
		data.billboard = bb
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(1, 0, 1, 0)
		frame.BackgroundColor3 = c3rgb(30, 30, 30)
		frame.BackgroundTransparency = 0.7
		frame.BorderSizePixel = 1
		frame.BorderColor3 = config.color
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = frame
		local label = Instance.new("TextLabel")
		label.AnchorPoint = v2new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0.1, 0)
		label.Size = UDim2.new(0.9, 0, 0.5, 0)
		label.BackgroundTransparency = 1
		label.Text = config.label
		label.TextColor3 = config.color
		label.TextStrokeTransparency = 0.8
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.Parent = frame
		local distLabel = Instance.new("TextLabel")
		distLabel.AnchorPoint = v2new(0.5, 1)
		distLabel.Position = UDim2.new(0.5, 0, 0.9, 0)
		distLabel.Size = UDim2.new(0.9, 0, 0.3, 0)
		distLabel.BackgroundTransparency = 1
		distLabel.Text = "0 studs"
		distLabel.TextColor3 = c3rgb(200, 200, 200)
		distLabel.TextScaled = true
		distLabel.Font = Enum.Font.Gotham
		distLabel.Parent = frame
		frame.Parent = bb
		-- Parent to the invisible follow part (escapes zombie-model scanning).
		bb.Parent = followPart
		data.billboard = bb
		data.frame = frame
		data.label = label
		data.distLabel = distLabel
		pcall(function()
			if _G.protectESP then
				_G.protectESP(bb)
			end
		end)
		data.billboard.Adornee = followPart
		data.billboard.Enabled = true
		return true
	end
	local _zombiesBuf = {}
	local _zombiesBufLen = 0
	local _zombieSetBuf = {}
	local function CollectZombies()
		_zombiesBufLen = 0
		local cache = _G.CentralZombieCache
		for i = 1, _G.CentralZombieCount do
			local z = cache[i]
			local hasCharacter = z:FindFirstChild("Character")
			local nameStartsWithUnderscore = z.Name:sub(1, 1) == "_"
			if not hasCharacter and not nameStartsWithUnderscore then
				_zombiesBufLen = _zombiesBufLen + 1
				_zombiesBuf[_zombiesBufLen] = z
			end
		end
		for i = _zombiesBufLen + 1, #_zombiesBuf do
			_zombiesBuf[i] = nil
		end
		return _zombiesBuf, _zombiesBufLen
	end
	local function ScanAll()
		local zombies, zombieCount = CollectZombies()
		table.clear(_zombieSetBuf)
		for i = 1, zombieCount do
			_zombieSetBuf[zombies[i]] = true
		end
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or v3new(0, 0, 0)
		local anyEnabled = false
		for _, v in EnabledESPs do
			if v then
				anyEnabled = true
				break
			end
		end
		if not anyEnabled then
			for espType in ESPData do
				if tableHasEntries(ESPData[espType]) then
					for z in ESPData[espType] do
						RemoveVisual(espType, z)
					end
					ESPData[espType] = setmetatable({}, { __mode = "k" })
				end
			end
			return
		end
		-- Remove visuals for zombies that are gone, disabled, or no longer match
		for espType, dataTable in ESPData do
			if tableHasEntries(dataTable) then
				for z in dataTable do
					local _sc4_s1 = not _zombieSetBuf[z] or not EnabledESPs[espType]
					if _sc4_s1 or not ESPConfigs[espType].match(z) then
						RemoveVisual(espType, z)
					end
				end
			end
		end
		local createBudget = 3
		for i = 1, zombieCount do
			local z = zombies[i]
			if not z:IsA("Model") then
				continue
			end
			local espType
			for t, enabled in EnabledESPs do
				if enabled and ESPConfigs[t].match(z) then
					espType = t
					break
				end
			end
			if not espType then
				continue
			end
			local _sc4_s1 = z.PrimaryPart or z:FindFirstChild("HumanoidRootPart")
			local _sc4_s2 = _sc4_s1 or z:FindFirstChild("Head")
			local zombiePart = _sc4_s2
			if not _sc4_s2 then
				continue
			end
			local dist = (camPos - zombiePart.Position).Magnitude
			local data = ESPData[espType][z]
			if not data then
				if dist <= ESP_CREATION_MAX_DISTANCE and createBudget > 0 then
					createBudget = createBudget - 1
					CreateVisual(espType, z)
				end
				continue
			end
			local maxDist = data.maxDistance or ChamsMaxDistance
			if data.highlight then
				local _sc5 = not PerformanceMode and dist <= maxDist
				local hlWant = _sc5
				if data.highlight.Enabled ~= _sc5 then
					data.highlight.Enabled = hlWant
				end
			end
			if data.dot then
				local _sc5 = PerformanceMode and dist <= maxDist
				local dotWant = _sc5
				if data.dot.Enabled ~= _sc5 then
					data.dot.Enabled = dotWant
				end
			end
			if ShowBillboards then
				EnsureZombieBillboard(espType, z)
				if data.billboard then
					local wantEnabled = dist < (PerformanceMode and 500 or 300)
					if data.billboard.Enabled ~= wantEnabled then
						data.billboard.Enabled = wantEnabled
					end
					if wantEnabled and data.distLabel then
						local flooredDist = mathFloor(dist)
						if data._lastDist ~= flooredDist then
							data._lastDist = flooredDist
							data.distLabel.Text = flooredDist .. " studs"
						end
					end
				end
			elseif data.billboard then
				data.billboard.Enabled = false
			end
		end
	end
	local function UpdateAllTransparencies()
		for _, dataTable in ESPData do
			for _, data in dataTable do
				if data.highlight then
					data.highlight.FillTransparency = ChamsTransparency
				end
			end
		end
	end
	-- ===== DEDICATED ZOMBIE BILLBOARD FOLLOW LOOP =====
	local billboardFollowConn
	local billboardFollowLast = 0
	local BILLBOARD_FOLLOW_INTERVAL = 0.033
	local ZOMBIE_BB_BASE_SIZE = v2new(100, 40)
	local ZOMBIE_BB_MIN_SCALE = 0.4
	local ZOMBIE_BB_MAX_SCALE = 1.5
	local function UpdateZombieBillboards()
		local cam = workspace.CurrentCamera
		local _sc2 = cam and cam.CFrame.Position
		local camPos = _sc2
		if not _sc2 then
			-- Camera can be briefly missing; still update countdowns.
			for _, dataTable in ESPData do
				for z, data in dataTable do
					if data then
						UpdateBoomCover(data, z)
					end
				end
			end
			return
		end
		for _, dataTable in ESPData do
			for z, data in dataTable do
				if data then
					UpdateBoomCover(data, z)
				end
				if not (data and data.billboard and data.billboard.Parent and data.billboard.Enabled) then
					continue
				end
				local headPart = data._headPart
				if not (headPart and headPart.Parent) then
					headPart = GetAdorneePart(z)
					if not headPart then
						continue
					end
					data._headPart = headPart
				end
				local fp = data.followPart
				if not (fp and fp.Parent) then
					-- Recreate the follow part if it was cleaned up externally.
					fp = CreateESPFollowPart()
					data.followPart = fp
				end
				if fp then
					-- Always re-assert the billboard onto the follow part.
					if data.billboard.Adornee ~= fp then
						data.billboard.Adornee = fp
					end
					if data.billboard.Parent ~= fp then
						data.billboard.Parent = fp
					end
				end
				if headPart then
					fp.CFrame = headPart.CFrame
				end
				local scale = mathClamp(40 / mathMax(headPart and (camPos - headPart.Position).Magnitude or 1, 1), ZOMBIE_BB_MIN_SCALE, ZOMBIE_BB_MAX_SCALE)
				local w = mathFloor(ZOMBIE_BB_BASE_SIZE.X * scale)
				local h = mathFloor(ZOMBIE_BB_BASE_SIZE.Y * scale)
				if data._lastBBW ~= w or data._lastBBH ~= h then
					data._lastBBW = w
					data._lastBBH = h
					data.billboard.Size = UDim2.new(0, w, 0, h)
				end
			end
		end
	end
	local function StartBillboardFollow()
		if billboardFollowConn then
			return
		end
		billboardFollowConn = RunService.Heartbeat:Connect(function()
			local now = time()
			if now - billboardFollowLast < BILLBOARD_FOLLOW_INTERVAL then
				return
			end
			billboardFollowLast = now
			UpdateZombieBillboards()
		end)
	end
	local function StopBillboardFollow()
		if billboardFollowConn then
			billboardFollowConn:Disconnect()
			billboardFollowConn = nil
		end
	end
	local function StartShared()
		if espLoopRunning then
			return
		end
		espLoopRunning = true
		ScanAll()
		espHeartbeatConn = RunService.Heartbeat:Connect(function()
			local now = time()
			if now - espLastTick < ESP_TICK_INTERVAL then
				return
			end
			espLastTick = now
			ScanAll()
		end)
		StartBillboardFollow()
	end
	local function StopShared()
		espLoopRunning = false
		StopBillboardFollow()
		if espHeartbeatConn then
			espHeartbeatConn:Disconnect()
			espHeartbeatConn = nil
		end
		for k in IdentifiedIgniters do
			IdentifiedIgniters[k] = nil
		end
		for espType in ESPData do
			for zombie in ESPData[espType] do
				RemoveVisual(espType, zombie)
			end
			ESPData[espType] = setmetatable({}, { __mode = "k" })
		end
	end
	local function TogglePerformanceMode(state)
		PerformanceMode = state
		for espType in ESPConfigs do
			for _, data in ESPData[espType] do
				if data.highlight then
					data.highlight.Enabled = not state
				end
				if data.dot then
					data.dot.Enabled = state
				end
			end
		end
	end
	local LastChargeState = false
	local NotifyCuirassierCharge = false
	local CuirassierStateLoop, CuirassierStateConn, CuirassierWatchedState
	local function CuirassierUnwatch()
		if CuirassierStateConn then
			pcall(function()
				CuirassierStateConn:Disconnect()
			end)
			CuirassierStateConn = nil
		end
		CuirassierWatchedState = nil
	end
	local function IsCharging(state)
		if state == "begincharge" or state == "charge" then
			return true
		end
		state = tostring(state or ""):lower()
		return state == "begincharge" or state == "charge"
	end
	local function UpdateCuirassierState()
		local zFolder = workspace:FindFirstChild("Zombies")
		if not zFolder then
			LastChargeState = false
			CuirassierUnwatch()
			return
		end
		local slim = zFolder:FindFirstChild("Slim")
		if not slim then
			LastChargeState = false
			CuirassierUnwatch()
			return
		end
		local stateVal = slim:FindFirstChild("State")
		if not stateVal or not stateVal:IsA("StringValue") then
			LastChargeState = false
			CuirassierUnwatch()
			return
		end
		-- Instant edge detection on top of the poll below (short charges can
		-- start and end between two polls).
		if stateVal ~= CuirassierWatchedState or not (CuirassierStateConn and CuirassierStateConn.Connected) then
			CuirassierUnwatch()
			CuirassierWatchedState = stateVal
			pcall(function()
				CuirassierStateConn = stateVal.Changed:Connect(function()
					pcall(UpdateCuirassierState)
				end)
			end)
		end
		local charging = IsCharging(stateVal.Value)
		for _, data in pairs(ESPData.Cuirassier) do
			if not (data.label and (data.frame or true)) then
				continue
			end
			if charging then
				data.label.Text = "Charging"
				data.label.TextColor3 = c3rgb(255, 80, 80)
				if data.frame then
					data.frame.BorderColor3 = c3rgb(255, 80, 80)
				end
				if data.highlight then
					data.highlight.FillColor = c3rgb(255, 0, 0)
					data.highlight.OutlineColor = c3rgb(255, 0, 0)
				end
			else
				data.label.Text = "Cuirassier"
				data.label.TextColor3 = ESPConfigs.Cuirassier.color
				if data.frame then
					data.frame.BorderColor3 = ESPConfigs.Cuirassier.color
				end
				if data.highlight then
					data.highlight.FillColor = ESPConfigs.Cuirassier.color
					data.highlight.OutlineColor = c3rgb(255, 255, 255)
				end
			end
		end
		if charging and NotifyCuirassierCharge and not LastChargeState then
			pcall(function()
				if type(Window.Notify) == "function" then
					Window:Notify({
	title = "Cuirassier Charge",
	content = "A Cuirassier is Charging!",
	icon = getIcon("info"),
	duration = 3,
})
				end
			end)
		end
		LastChargeState = charging
	end
	local function StartCuirassierSpecific()
		LastChargeState = false
		UpdateCuirassierState()
		CuirassierStateLoop = task.spawn(function()
			while EnabledESPs.Cuirassier do
				UpdateCuirassierState()
				task.wait(0.15)
			end
		end)
	end
	local function StopCuirassierSpecific()
		if CuirassierStateLoop then
			task.cancel(CuirassierStateLoop)
			CuirassierStateLoop = nil
		end
		CuirassierUnwatch()
		LastChargeState = false
	end
	local function ApplyColorToExisting(espType, color)
		local dataTable = ESPData[espType]
		if not dataTable then
			return
		end
		for _, data in dataTable do
			pcall(function()
				if data.highlight then
					data.highlight.FillColor = color
				end
				if data.frame then
					data.frame.BorderColor3 = color
				end
				if data.label then
					data.label.TextColor3 = color
				end
				if data.dot then
					for _, child in data.dot:GetDescendants() do
						if child:IsA("Frame") then
							child.BackgroundColor3 = color
						end
					end
				end
			end)
		end
	end
	local EspList = { "Bomber", "Cuirassier", "Runner", "Zapper", "Igniter", "Shambler" }
	SelectedESPs = _G.SelectedESPs or {}
	previousSelectedESPs = _G.previousSelectedESPs or {}
	local espToggle
	-- forward ref
	local function RemoveAllVisualsForType(typeName)
		local t = ESPData[typeName]
		if not t then
			return
		end
		for zombieModel, data in t do
			if data then
				if data.highlight then
					pcall(function()
						data.highlight:Destroy()
					end)
				end
				if data.billboard then
					pcall(function()
						data.billboard:Destroy()
					end)
				end
				if data.dot then
					pcall(function()
						data.dot:Destroy()
					end)
				end
				data.highlight = nil
				data.billboard = nil
				data.dot = nil
				data.frame = nil
				data.label = nil
				data.distLabel = nil
			end
			if zombieModel then
				IdentifiedIgniters[zombieModel] = nil
			end
		end
		ESPData[typeName] = setmetatable({}, { __mode = "k" })
	end
	local function AnyESPEnabled()
		for _, v in EnabledESPs do
			if v then
				return true
			end
		end
		return false
	end
	-- UI: Select ESP Types dropdown (multi-select)
	Tabs.ESP:CreateSection({ icon = getIcon("target"), name = "Zombie ESP" });
	Tabs.ZombieESP:CreateDropdown({ icon = getIcon("target"),
	name = "Select ESP Types",
	options = EspList,
	multiSelect = true,
	value = {},
	flag = "EspTypes",
	callback = function(__arr) return (function(newSelection)
			local newSelection = newSelection or {}
			local newSet = {}
			for key, _ in newSelection do
				newSet[tostring(key)] = true
			end
			for _, removedKey in previousSelectedESPs do
				if newSet[tostring(removedKey)] then
					continue
				end
				RemoveAllVisualsForType(removedKey)
				EnabledESPs[removedKey] = false
				if removedKey == "Cuirassier" then
					pcall(function()
						StopCuirassierSpecific()
					end)
				end
				if not AnyESPEnabled() then
					pcall(function()
						StopShared()
					end)
				end
				if ESPTab_InitComplete then
					pcall(function()
						Window:Notify({
	title = removedKey .. " ESP",
	content = removedKey .. " ESP disabled (deselected)",
	icon = getIcon("info"),
	duration = 1,
})
					end)
				end
			end
			SelectedESPs = {}
			for key, _ in newSelection do
				table.insert(SelectedESPs, key)
			end
			previousSelectedESPs = {}
			for _, v in SelectedESPs do
				table.insert(previousSelectedESPs, v)
			end
			if espToggle and not _G.KatchiSilentConfigLoad then
				if not (#SelectedESPs > 0) then
					pcall(function()
						espToggle:Set(false)
					end)
				else
					local allEnabled = true
					for _, key in SelectedESPs do
						if not EnabledESPs[key] then
							allEnabled = false
							break
						end
					end
					pcall(function()
						espToggle:Set(allEnabled)
					end)
				end
			end
			if ESPTab_InitComplete then
				pcall(function()
					local _sc3 = #SelectedESPs > 0
					if _sc3 then
						_sc3 = "Selected: " .. table.concat(SelectedESPs, ", ")
					end
					Window:Notify({
	title = "ESP Selection",
	content = _sc3 or "No selection",
	icon = getIcon("esp"),
	duration = 1,
})
				end)
			end
		end)(_toSet(__arr)) end,
})
	-- UI: Enable selected ESP toggle
	espToggle = Tabs.ZombieESP:CreateToggle({ icon = getIcon("target"),
	name = "Enable Selected ESP",
	description = "Enable Esp From The Selected Type.",
	value = false,
	flag = "EspSelect",
	callback = function(state)
			if _G.KatchiSilentConfigLoad then
				if not SelectedESPs or #SelectedESPs == 0 then
					return
				end
			end
			if not SelectedESPs or #SelectedESPs == 0 then
				if state then
					pcall(function()
						Window:Notify({
	title = "ESP",
	content = "No ESP types selected.",
	icon = getIcon("esp"),
	duration = 2,
})
					end)
				end
				pcall(function()
					espToggle:Set(false)
				end)
				return
			end
			for _, key in SelectedESPs do
				if not (key and EnabledESPs[key] ~= state) then
					continue
				end
				EnabledESPs[key] = state
				if state then
					ESPData[key] = ESPData[key] or {}
					pcall(function()
						StartShared()
					end)
					if key == "Cuirassier" then
						pcall(function()
							StartCuirassierSpecific()
						end)
					end
					pcall(function()
						Window:Notify({
	title = key .. " ESP",
	content = key .. " ESP enabled",
	icon = getIcon("info"),
	duration = 1,
})
					end)
				else
					pcall(function()
						RemoveAllVisualsForType(key)
					end)
					EnabledESPs[key] = false
					if key == "Cuirassier" then
						pcall(function()
							StopCuirassierSpecific()
						end)
					end
					if not AnyESPEnabled() then
						pcall(function()
							StopShared()
						end)
					end
					pcall(function()
						Window:Notify({
	title = key .. " ESP",
	content = key .. " ESP disabled",
	icon = getIcon("info"),
	duration = 1,
})
					end)
				end
			end
		end,
})
	Toggles["EspSelect"] = espToggle
	-- UI: ESP Colors groupbox (right side)
	local ColorsSection = (function() Tabs.ESP:CreateSection({ icon = getIcon("target"), name = "ESP Settings" }); return Tabs.ESP end)();
	(function() Tabs.ESP:CreateText({ icon = getIcon("esp"), text = "Barrel (Bomber)" }); return Tabs.ESP:CreateColorPicker({ icon = getIcon("play"),
	name = "BomberColor",
	color = ESPConfigs.Bomber.color,
	flag = "BomberColor",
	callback = function(__c) return (function(color)
			ESPConfigs.Bomber.color = color
			ApplyColorToExisting("Bomber", color)
		end)(__c) end,
}) end)();
	(function() Tabs.ESP:CreateText({ icon = getIcon("search"), text = "Cuirassier" }); return Tabs.ESP:CreateColorPicker({ icon = getIcon("events"),
	name = "CuirassierColor",
	color = ESPConfigs.Cuirassier.color,
	flag = "CuirassierColor",
	callback = function(__c) return (function(color)
			ESPConfigs.Cuirassier.color = color
			ApplyColorToExisting("Cuirassier", color)
		end)(__c) end,
}) end)();
	(function() Tabs.ESP:CreateText({ icon = getIcon("esp"), text = "Runner" }); return Tabs.ESP:CreateColorPicker({ icon = getIcon("key"),
	name = "RunnerColor",
	color = ESPConfigs.Runner.color,
	flag = "RunnerColor",
	callback = function(__c) return (function(color)
			ESPConfigs.Runner.color = color
			ApplyColorToExisting("Runner", color)
		end)(__c) end,
}) end)();
	(function() Tabs.ESP:CreateText({ icon = getIcon("search"), text = "Zapper" }); return Tabs.ESP:CreateColorPicker({ icon = getIcon("disc"),
	name = "ZapperColor",
	color = ESPConfigs.Zapper.color,
	flag = "ZapperColor",
	callback = function(__c) return (function(color)
			ESPConfigs.Zapper.color = color
			ApplyColorToExisting("Zapper", color)
		end)(__c) end,
}) end)();
	(function() Tabs.ESP:CreateText({ icon = getIcon("esp"), text = "Igniter" }); return Tabs.ESP:CreateColorPicker({ icon = getIcon("copy"),
	name = "IgniterColor",
	color = ESPConfigs.Igniter.color,
	flag = "IgniterColor",
	callback = function(__c) return (function(color)
			ESPConfigs.Igniter.color = color
			ApplyColorToExisting("Igniter", color)
		end)(__c) end,
}) end)();
	(function() Tabs.ESP:CreateText({ icon = getIcon("search"), text = "Shambler (Normal)" }); return Tabs.ESP:CreateColorPicker({ icon = getIcon("zap"),
	name = "ShamblerColor",
	color = ESPConfigs.Shambler.color,
	flag = "ShamblerColor",
	callback = function(__c) return (function(color)
			ESPConfigs.Shambler.color = color
			ApplyColorToExisting("Shambler", color)
		end)(__c) end,
}) end)();
	-- UI: Settings groupbox
	local SettingsSection = Tabs.ESP;
	Tabs.ESP:CreateToggle({ icon = getIcon("target"),
	name = "Show Billboard",
	description = "Toggles billboards above the zombies",
	value = false,
	flag = "ShowBillboard",
	callback = function(state)
			ShowBillboards = state
			-- Immediately refresh existing visuals.
			for espType, dataTable in ESPData do
				for zombie, data in dataTable do
					if data then
						if state then
							EnsureZombieBillboard(espType, zombie)
							if data.billboard and data.billboard.Parent then
								data.billboard.Enabled = true
							end
						elseif data.billboard then
							data.billboard.Enabled = false
						end
					end
				end
			end
			-- Force an immediate scan after changing the setting.
			if AnyESPEnabled() then
				if not espLoopRunning then
					StartShared()
				else
					pcall(ScanAll)
				end
			end
		end,
})
	Tabs.ESP:CreateSlider({ icon = getIcon("combat"),
	name = "Chams Transparency",
	range = { 0, 1 },
	increment = 0.01,
	value = 0.6,
	flag = "ChamsTransparency",
	callback = function(value)
			ChamsTransparency = mathClamp(tonumber(value) or 0.6, 0, 1)
			UpdateAllTransparencies()
		end,
})
	Tabs.ESP:CreateSlider({ icon = getIcon("color"),
	name = "Chams View Distance",
	range = { 500, 5000 },
	increment = 1,
	value = 2000,
	suffix = " studs",
	flag = "ChamsViewDistance",
	callback = function(value)
			ChamsMaxDistance = mathClamp(tonumber(value) or 2000, 500, 5000)
			for _, dataTable in ESPData do
				for _, data in dataTable do
					data.maxDistance = ChamsMaxDistance
					if data.dot then
						data.dot.MaxDistance = ChamsMaxDistance
					end
				end
			end
		end,
})
	Tabs.ESP:CreateToggle({ icon = getIcon("anims"),
	name = "Performance",
	description = "Makes chams into a dot and makes billboard simple",
	value = false,
	flag = "PerformanceMode",
	callback = function(state)
			TogglePerformanceMode(state)
		end,
})
	Tabs.ESP:CreateToggle({ icon = getIcon("alert"),
	name = "Notify Cuirassier Charge",
	description = "Sends a notification when a Cuirassier starts charging",
	value = false,
	flag = "NotifyCuirassierCharge",
	callback = function(state)
			NotifyCuirassierCharge = state
		end,
})
	-- PERFORMANCE FIX: Mark ESP Tab initialization as complete
	ESPTab_InitComplete = true
	-- FIX: Proper config-load refresh (re-run toggle logic after all callbacks settle)
	function _G.ESP_ForceRefresh()
		pcall(function()
			for _, key in SelectedESPs or {} do
				if key and not EnabledESPs[key] then
					EnabledESPs[key] = true
					local ESPData_v1 = ESPData
					local _sc2 = ESPData[key]
					ESPData_v1[key] = _sc2 or setmetatable({}, { __mode = "k" })
					if key == "Cuirassier" then
						pcall(function()
							StartCuirassierSpecific()
						end)
					end
				end
			end
			if AnyESPEnabled() then
				if not espLoopRunning then
					StartShared()
				else
					ScanAll()
				end
			end
		end)
	end
end
-- // ESP Tab
-- // Performance Tab
-- ===== PERFORMANCE TAB =====
do
	local PerformanceTab = Tabs.Performance
	local Fpsbooster = (function() Tabs.Performance:CreateSection({ icon = getIcon("anims"), name = "Performance" }); return Tabs.Performance end)();
	local fpsBoosterEnabled = false
	local fpsBoosterConnection
	-- Igniter fire preservation (verified against game files):
	-- * Ground fire = Part named "IgniterFire" directly under Workspace with
	--   CollectionService tag "Fire" (ReplicatedStorage.Client.Modules.Misc
	--   special-cases a1.Name == "IgniterFire"). Server clones ParticleEmitters
	--   Fire / Glow / GroundFire / Smoke from ReplicatedStorage.GameAssets.
	--   Particles.Fire into it + client adds a Sound.
	-- * Throw explosion = anything with tag "IgniterExplosion"
	--   (ReplicatedStorage.Client.Modules.Particles: FireSmoke1, FireSmoke2,
	--   Blaze emitters + PointLight under IgniteRootPart).
	-- * Living Igniter lantern flame = inside "Whale Oil Lantern"
	--   (ReplicatedFirst.ZombieReplication.ZombieReplications.Igniter.m_Zombie:
	--   ParticleEmitter + PointLight + Flame part).
	-- Never strip anything under any of these.
	local function isIgniterFireObject(obj)
		local cur = obj
		while cur do
			local name = cur.Name
			if name == "IgniterFire" or name == "Whale Oil Lantern" then
				return true
			end
			local ok, tagged = pcall(function()
				return CollectionService:HasTag(cur, "IgniterExplosion")
			end)
			if ok and tagged then
				return true
			end
			cur = cur.Parent
		end
		return false
	end
	local function processFPSObject(obj)
		pcall(function()
			if isIgniterFireObject(obj) then
				return
			end
			-- preserve Igniter fire
			if obj:IsA("Texture") or obj:IsA("Decal") then
				obj.Transparency = 1
			elseif obj:IsA("SpecialMesh") then
				obj.TextureId = ""
			elseif obj:IsA("BasePart") then
				obj.Material = Enum.Material.SmoothPlastic
				obj.Reflectance = 0
			elseif obj:IsA("Sky") then
				obj:Destroy()
			else
				local _sc1_s1 = obj:IsA("ParticleEmitter") or obj:IsA("Beam")
				local _sc1_s2 = _sc1_s1 or obj:IsA("Trail")
				local _sc1_s3 = _sc1_s2 or obj:IsA("Fire")
				local _sc1_s4 = _sc1_s3 or obj:IsA("Smoke")
				if _sc1_s4 or obj:IsA("Sparkles") then
					obj.Enabled = false
				end
			end
		end)
	end
	local function applyFPSBoost()
		pcall(function()
			for _, obj in Workspace:GetDescendants() do
				processFPSObject(obj)
			end
			for _, effect in Lighting:GetChildren() do
				pcall(function()
					local _sc1_s1 = effect:IsA("BloomEffect") or effect:IsA("BlurEffect")
					local _sc1_s2 = _sc1_s1 or effect:IsA("ColorCorrectionEffect")
					local _sc1_s3 = _sc1_s2 or effect:IsA("SunRaysEffect")
					if _sc1_s3 or effect:IsA("DepthOfFieldEffect") then
						effect:Destroy()
					end
				end)
			end
			pcall(function()
				Lighting.GlobalShadows = false
				Lighting.FogEnd = 100000
				Lighting.FogStart = 100000
			end)
		end)
	end
	local FPSBoosterToggle = Tabs.Performance:CreateToggle({ icon = getIcon("zap"),
	name = "FPS Booster",
	description = "Deletes textures, lighting & particles for maximum FPS.",
	value = false,
	flag = "FPSBooster",
	callback = function(state)
			fpsBoosterEnabled = state
			if state then
				if fpsBoosterConnection then
					pcall(function()
						fpsBoosterConnection:Disconnect()
					end)
					fpsBoosterConnection = nil
				end
				applyFPSBoost()
				local _fpsBatch = {}
				local _fpsBatchPending = false
				local function _processFPSBatch()
					_fpsBatchPending = false
					for i = 1, #_fpsBatch do
						local obj = _fpsBatch[i]
						_fpsBatch[i] = nil
						if not fpsBoosterEnabled then
							break
						end
						processFPSObject(obj)
					end
				end
				fpsBoosterConnection = Workspace.DescendantAdded:Connect(function(obj)
					if not fpsBoosterEnabled then
						return
					end
					_fpsBatch[#_fpsBatch + 1] = obj
					if not _fpsBatchPending then
						_fpsBatchPending = true
						task.defer(_processFPSBatch)
					end
				end)
				Window:Notify({
	title = "FPS Booster",
	content = "Textures deleted. Reapplies on map change.",
	duration = 3,
	icon = getIcon("activity"),
})
			else
				if fpsBoosterConnection then
					fpsBoosterConnection:Disconnect()
					fpsBoosterConnection = nil
				end
				Window:Notify({
	title = "FPS Booster",
	content = "FPS Booster disabled.",
	duration = 2,
	icon = getIcon("activity"),
})
			end
		end,
})
	Toggles["FPSBooster"] = FPSBoosterToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.FPSBooster = FPSBoosterToggle
	local PerfGeneralGroup = Tabs.Performance;
	AutoRemoveHorsesEnabled = false
	local autoRemoveConn
	local removeTicker = 0
	local function removeHorsesOnce()
		pcall(function()
			local sp = Workspace:FindFirstChild("Saint Petersburg")
			if sp and sp:FindFirstChild("Modes") then
				local modes = sp.Modes
				if modes:FindFirstChild("Holdout") and modes.Holdout:FindFirstChild("HorseCarriage") then
					local horses = modes.Holdout.HorseCarriage:FindFirstChild("Horses")
					if horses then
						horses:Destroy()
					end
				end
			end
		end)
		pcall(function()
			local west = Workspace:FindFirstChild("Westminster")
			if west and west:FindFirstChild("Modes") then
				local modes = west.Modes
				if modes:FindFirstChild("Objective") then
					local obj = modes.Objective
					if obj:FindFirstChild("SecondWagon") and obj.SecondWagon:FindFirstChild("Wagon") then
						local horses = obj.SecondWagon.Wagon:FindFirstChild("Horses")
						if horses then
							horses:Destroy()
						end
					end
					if obj:FindFirstChild("WagonEvent") and obj.WagonEvent:FindFirstChild("Wagon") then
						local horses = obj.WagonEvent.Wagon:FindFirstChild("Horses")
						if horses then
							horses:Destroy()
						end
					end
				end
			end
		end)
	end
	local AutoRemoveHorsesToggle = Tabs.Performance:CreateToggle({ icon = getIcon("move"),
	name = "Auto Remove Horses",
	description = "Removes the horses to reduce lag, mainly on westminster.",
	value = false,
	flag = "AutoRemoveHorses",
	callback = function(state)
			AutoRemoveHorsesEnabled = state
			if state then
				pcall(removeHorsesOnce)
				if autoRemoveConn then
					pcall(function()
						autoRemoveConn:Disconnect()
					end)
					autoRemoveConn = nil
				end
				removeTicker = 0
				autoRemoveConn = RunService.Heartbeat:Connect(function(dt)
					if not AutoRemoveHorsesEnabled then
						return
					end
					removeTicker = removeTicker + (dt or 0)
					if removeTicker >= 1 then
						removeTicker = 0
						pcall(removeHorsesOnce)
					end
				end)
				pcall(function()
					if Window then
						Window:Notify({
	title = "Visual",
	content = "Auto Remove Horses enabled",
	duration = 2,
	icon = getIcon("activity"),
})
					end
				end)
			else
				if autoRemoveConn then
					pcall(function()
						autoRemoveConn:Disconnect()
					end)
					autoRemoveConn = nil
				end
				pcall(function()
					if Window then
						Window:Notify({
	title = "Visual",
	content = "Auto Remove Horses disabled",
	duration = 2,
	icon = getIcon("activity"),
})
					end
				end)
			end
		end,
})
	Toggles["AutoRemoveHorses"] = AutoRemoveHorsesToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.AutoRemoveHorses = AutoRemoveHorsesToggle
end
-- // Performance Tab
do
	-- // Dedicated Kill Aura Tab
	-- ===== KILL AURA TAB =====
	local _ = Tabs.KillAura
	-- === Kill Aura + Hitbox Expander (Position-match Barrel Mapping) ===
	-- PERFORMANCE FIX: Flag to suppress notifications during UI initialization
	local KillAuraTab_InitComplete = false
	-- Config
	-- State variables (Global for keybind access)
	KillAuraEnabled = false
	KillAuraRange = 10
	KillAuraAttackSpeed = 0.1
	-- Default attack speed (seconds)
	KillAuraRandomness = 0.35
	-- Random variation (0-1, percentage of attack speed)
	KillAura_MaxRange = 30
	-- Max range restored to 30 studs
	KillAuraAutoLook = false
	KillAura_AutoEquipMelee = false
	IgnoreSpawningZombies = true
	KillAura_HitboxExpanderEnabled = false
	-- Swing speed: two independent settings that both write the same
	-- "SwingSpeedBuff" NumberValue onto melee tools.
	--   SwingSpeedValue    -> standalone Swing Speed (Kill Aura tab)
	--   KillAuraSwingSpeed -> Kill Aura's own swing speed (Kill Aura tab)
	-- While Kill Aura (or Reach) is on, KillAuraSwingSpeed OVERRIDES the standalone
	-- slider instead of stacking with it.
	--
	-- HOW THE GAME READS IT (ReplicatedStorage.Modules.Weapons.MeleeBase,
	-- CalculateBuffScalar / line ~581):
	--     v1 = (character:GetAttribute("SwingSpeedScalar") or 1)
	--           * (self.Stats.SwingSpeedMultiplier or 1)
	--     if tool:FindFirstChild("SwingSpeedBuff") then
	--         v1 = v1 * (1 + SwingSpeedBuff.Value * 0.35)
	--     end
	--     self.buffScalar = self.baseSpeed * v1          -- baseSpeed is 1
	-- then buffScalar is used as BOTH the animation playback speed
	-- (Anim:Play(0, 1, buffScalar)) and the cooldown divisor
	-- (tick() + Anim.Length / buffScalar).
	--
	-- So SwingSpeedBuff.Value is a MULTIPLIER BONUS, not seconds:
	--   0    -> 1.00x (normal swing)
	--   1    -> 1.35x
	--   2.86 -> 2.00x
	-- A negative value is legal and gives a SLOWER swing (min useful is about -0.71
	-- for 0.75x, since 1 + v*0.35 must stay > 0).
	--
	-- The sliders are exposed in "speed" units (1.0 = normal, higher = faster) and
	-- converted to the raw buff value here, which is why the old 25/seconds formula
	-- was wrong: it produced huge values (25/0.05 = 500 -> 176x) and the slider had
	-- no usable effect at the top end.
	SwingSpeedEnabled = false
	-- Standalone Swing Speed toggle (Kill Aura tab)
	SwingSpeedValue = 2
	-- Standalone swing speed multiplier (1 = normal)
	KillAuraSwingSpeed = 2
	-- Kill Aura swing speed multiplier (1 = normal)
	-- MeleeBase applies the buff as (1 + Value * 0.35), so invert that to turn a
	-- user-facing speed multiplier into the raw SwingSpeedBuff value.
	local function SwingSpeedToBuffValue(speed)
		local s = tonumber(speed) or 1
		if s < 0.05 then
			s = 0.05
		end
		return (s - 1) / 0.35
	end
	KillAura_SelectedZombieTypes = { Shambler = true, Bomber = false, Runner = true, Zapper = true, Igniter = true, Cuirassier = true }
	KillAura_ZombiePriority = { Shambler = 0, Bomber = 0, Runner = 0, Zapper = 0, Igniter = 0, Cuirassier = 0 }
	KillAura_PriorityEnabled = false
	-- master switch
	-- NEW: bayonet setting (global for config)
	KillAura_EnableBayonet = false
	-- ADDED: Store reference to Hitbox Expander toggle for programmatic control
	local HitboxExpanderToggleElement
	local KillAura_remotes = setmetatable({}, { __mode = "k" })
	local KillAura_lastRemoteScan = 0
	-- Primary remote optimization
	local KillAura_primaryRemote
	local KillAura_remotesCount = 0
	local KillAura_weaponRangeOverrides = { Pike = 11, Axe = 9, Musket = 15 }
	-- OPTIONAL: tweak musket / bayonet range if you want it a bit longer
	local function KillAura_valIndicatesTrue(v)
		if not v or v.Value == nil then
			return false
		end
		local val = v.Value
		if val == true then
			return true
		end
		local n = tonumber(val)
		if n and n > 0 then
			return true
		end
		local vs = tostring(val)
		if vs:lower() == "true" then
			return true
		end
		if vs == "RunnerAttack" or vs == "RunnerClaw" or vs == "RunnerVomit" then
			return true
		end
		return false
	end
	local function KillAura_isPinnedOrGrabbed()
		local wsPlayers = Workspace:FindFirstChild("Players")
		if not wsPlayers then
			return false
		end
		local _sc1 = LocalPlayer and LocalPlayer.Name
		local folder = wsPlayers:FindFirstChild(_sc1 or "")
		if not folder then
			return false
		end
		local userStates = folder:FindFirstChild("UserStates")
		if not userStates then
			return false
		end
		local grabbedVal = userStates:FindFirstChild("Grabbed")
		local pinVal = userStates:FindFirstChild("Pin")
		return KillAura_valIndicatesTrue(grabbedVal) or KillAura_valIndicatesTrue(pinVal)
	end
	-- Helper functions
	local function KillAura_isSpawning(model, agent)
		if not (model and model:IsA("Model")) then
			return false
		end
		-- Katchi location: Agent/State StringValue
		if agent == nil then
			agent = model:FindFirstChild("Agent")
		end
		if agent then
			local state = agent:FindFirstChild("State")
			if state and state:IsA("StringValue") and state.Value == "Spawn" then
				return true
			end
		end
		-- Alternate location: direct State child on the model (other representation)
		local direct = model:FindFirstChild("State")
		if direct and tostring(direct.Value) == "Spawn" then
			return true
		end
		return false
	end
	local function KillAura_registerRemote(remote)
		if not (remote and remote:IsA("RemoteEvent")) then
			return nil
		end
		if not KillAura_remotes[remote] then
			KillAura_remotes[remote] = true
			KillAura_remotesCount = KillAura_remotesCount + 1
		end
		return remote
	end
	-- Primary remote getter
	local function KillAura_getPrimaryRemote()
		if KillAura_primaryRemote and KillAura_remotes[KillAura_primaryRemote] then
			return KillAura_primaryRemote
		end
		for r, _ in KillAura_remotes do
			KillAura_primaryRemote = r
			return r
		end
		return nil
	end
	-- Remote scanning
	local function KillAura_ScanRemotesNow()
		table.clear(KillAura_remotes)
		KillAura_primaryRemote = nil
		KillAura_remotesCount = 0
		local char = LocalPlayer.Character
		if not char then
			return
		end
		for _, tool in char:GetChildren() do
			if tool:IsA("Tool") then
				for _, c in tool:GetChildren() do
					if KillAura_registerRemote(c) and not KillAura_primaryRemote then
						KillAura_primaryRemote = c
					end
				end
			end
		end
		KillAura_lastRemoteScan = time()
	end
	-- Debounce remote scanning to prevent lag when spamming equip/unequip
	local KillAura_scanDebounce = false
	local function KillAura_DebouncedScan()
		if KillAura_scanDebounce then
			return
		end
		KillAura_scanDebounce = true
		task.delay(0.15, function()
			KillAura_scanDebounce = false
			KillAura_ScanRemotesNow()
		end)
	end
	-- FIX: Store KillAura CharacterAdded connection to prevent accumulation
	local killAuraCharConnection
	local killAuraChildConnections = {}
	local _ = (function()
		-- Disconnect old connection if exists
		if killAuraCharConnection then
			pcall(function()
				killAuraCharConnection:Disconnect()
			end)
		end
		-- Disconnect old child connections
		for _, conn in killAuraChildConnections do
			pcall(function()
				conn:Disconnect()
			end)
		end
		killAuraChildConnections = {}
		-- Create new connection
		killAuraCharConnection = LocalPlayer.CharacterAdded:Connect(function(char)
			task.wait(0.6)
			KillAura_ScanRemotesNow()
			local c1 = char.ChildAdded:Connect(function(child)
				if child:IsA("Tool") then
					KillAura_DebouncedScan()
				end
			end)
			local c2 = char.ChildRemoved:Connect(function(child)
				if child:IsA("Tool") then
					KillAura_DebouncedScan()
				end
			end)
			table.insert(killAuraChildConnections, c1)
			table.insert(killAuraChildConnections, c2)
		end)
	end)();
	if LocalPlayer.Character then
		KillAura_ScanRemotesNow()
	end
	local function KillAura_isGun(tool)
		return isGunTool(tool)
	end
	-- Helper: detect bayonet-usable tool (Musket) when enabled
	local function KillAura_isBayonetTool(tool)
		if not (tool and tool:IsA("Tool")) then
			return false
		end
		if not KillAura_EnableBayonet then
			return false
		end
		local name = string.lower(tool.Name)
		-- Match Musket / Flintlock (the bayonet weapon module) and any "bayonet" tool
		local _sc2_s1 = name == "musket" or string.find(name, "musket")
		local _sc2_s2 = _sc2_s1 or string.find(name, "flintlock")
		return _sc2_s2 or string.find(name, "bayonet")
	end
	local function KillAura_isMelee(tool)
		if not tool or not tool:IsA("Tool") then
			return false
		end
		-- Normal rule: guns are not melee
		if KillAura_isGun(tool) and not KillAura_isBayonetTool(tool) then
			return false
		end
		-- If bayonet is enabled and this is a Musket, treat it as melee
		if KillAura_isBayonetTool(tool) then
			return true
		end
		if tool:GetAttribute("Melee") == true then
			return true
		end
		if tool:FindFirstChild("Melee") or tool:FindFirstChild("MeleeConfig") then
			return true
		end
		local name = string.lower(tool.Name)
		local _sc4_s1 = name:find("axe") or name:find("pike")
		local _sc4_s2 = _sc4_s1 or name:find("sword")
		local _sc4_s3 = _sc4_s2 or name:find("sabre")
		local _sc4_s4 = _sc4_s3 or name:find("bayonet")
		local _sc4_s5 = _sc4_s4 or name:find("dagger")
		return _sc4_s5 or name:find("knife")
	end
	local function KillAura_findMeleeToolIn(container)
		if not container then
			return nil
		end
		for _, tool in container:GetChildren() do
			if KillAura_isMelee(tool) then
				return tool
			end
		end
		return nil
	end
	local function KillAura_hasZombieInRange()
		local char = LocalPlayer.Character
		local _sc1 = char and char:FindFirstChild("HumanoidRootPart")
		local root = _sc1
		if not _sc1 then
			return false
		end
		local zombiesFolder = KillAura_getZombiesFolder()
		if not zombiesFolder then
			return false
		end
		local pos = root.Position
		local range = KillAuraRange or 10
		local rangeSq = range * range
		for _, z in zombiesFolder:GetChildren() do
			if z:IsA("Model") then
				local zroot = z:FindFirstChild("HumanoidRootPart")
				if zroot then
					local zp = zroot.Position
					local dx, dy, dz = zp.X - pos.X, zp.Y - pos.Y, zp.Z - pos.Z
					if dx * dx + dy * dy + dz * dz <= rangeSq then
						return true
					end
				end
			end
		end
		return false
	end
	local function KillAura_getMeleeTool()
		local char = LocalPlayer.Character
		if not char then
			return nil
		end
		local equipped = KillAura_findMeleeToolIn(char)
		if equipped then
			return equipped
		end
		if _G.ShoveAuraEnabled then
			local anyEquipped = char:FindFirstChildOfClass("Tool")
			if anyEquipped then
				-- Check if the equipped tool has a remote we can use
				local playersFolder = Workspace:FindFirstChild("Players")
				local _sc1 = playersFolder and playersFolder:FindFirstChild(LocalPlayer.Name)
				local toolFolder = _sc1
				if _sc1 then
					local remoteFolder = toolFolder:FindFirstChild(anyEquipped.Name)
					if remoteFolder and remoteFolder:FindFirstChild("RemoteEvent") then
						-- This tool can be used for both - don't switch
						return anyEquipped
					end
				end
			end
		end
		local _sc1_s1 = LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:FindFirstChild("Backpack")
		local backpack = _sc1_s1
		if not _sc1_s1 then
			return nil
		end
		local stored = KillAura_findMeleeToolIn(backpack)
		-- Safety: only auto-equip when a zombie is actually in range
		if stored and KillAura_AutoEquipMelee and KillAura_hasZombieInRange() then
			-- COORDINATION: Don't equip if Shove Aura recently fired (prevents fighting)
			local coord = _G.AuraCoordination
			if coord and _G.ShoveAuraEnabled and time() - (coord.shoveAuraLastFire or 0) < 0.15 then
				-- Shove Aura just fired, skip equip this cycle
				return nil
			end
			local ok = pcall(function()
				stored.Parent = char
			end)
			if ok then
				task.defer(KillAura_ScanRemotesNow)
				return stored
			end
		end
		return nil
	end
	local function KillAura_getWeaponRange(tool)
		local range = KillAuraRange
		if not tool then
			return range
		end
		local attrRange = tonumber(tool:GetAttribute("Range"))
		if attrRange then
			range = mathMax(range, attrRange)
		end
		local override = KillAura_weaponRangeOverrides[tool.Name]
		if override then
			range = mathMax(range, override)
		end
		return range
	end
	local function KillAura_getRemoteForTool(tool)
		if tool then
			local remote = getToolRemote(tool)
			if not remote then
				local ok, r = pcall(function()
					return tool:FindFirstChildWhichIsA("RemoteEvent")
				end)
				if ok then
					remote = r
				end
			end
			if not remote and type(_G.findRemoteForTool) == "function" then
				local ok2, r2 = pcall(_G.findRemoteForTool, tool)
				if ok2 then
					remote = r2
				end
			end
			if remote then
				KillAura_registerRemote(remote)
				KillAura_primaryRemote = remote
				return remote
			end
		end
		return KillAura_getPrimaryRemote()
	end
	-- Helper: Get zombie type from model (accepts short + full game names)
	local KillAura_TYPE_MAP = { normal = "Shambler", shambler = "Shambler", barrel = "Bomber", bomber = "Bomber", fast = "Runner",
		runner = "Runner", sapper = "Zapper", zapper = "Zapper", igniter = "Igniter",
		cuirassier = "Cuirassier"
	}
	local function KillAura_getZombieType(model, agent)
		if not (model and model:IsA("Model")) then
			return nil
		end
		-- Prefer the shared resolver (exported as _G once gun logic loads).
		local shared = _G.GetZombieTypeFromModel
		if type(shared) == "function" and agent == nil then
			local ok, sharedType = pcall(shared, model)
			if ok and sharedType then
				return sharedType
			end
		end
		-- Fallback for load order (KillAura section runs before gun section):
		-- Agent folder Type value, then model attribute.
		if agent == nil then
			agent = model:FindFirstChild("Agent")
		end
		if agent then
			local typeValue = agent:FindFirstChild("Type")
			if typeValue and typeValue:IsA("StringValue") then
				local hit = KillAura_TYPE_MAP[string.lower(typeValue.Value or "")]
				if hit then
					return hit
				end
			end
		end
		-- Fallback: check model attributes
		local attrType = model:GetAttribute("Type")
		if attrType ~= nil then
			local hit = KillAura_TYPE_MAP[string.lower(tostring(attrType))]
			if hit then
				return hit
			end
		end
		-- Default to Shambler if no type found
		return "Shambler"
	end
	local function KillAura_shouldSkipZombie(model)
		if not (model and model:IsA("Model")) then
			return true
		end
		-- Spawning rigs can't be killed yet (hits don't register), so when the
		-- ignore-spawning option is on they are skipped for every type.
		if IgnoreSpawningZombies and KillAura_isSpawning(model) then
			return true
		end
		-- Dead-but-lingering rigs can't be killed anymore either.
		local rigHum = model:FindFirstChildOfClass("Humanoid")
		if rigHum and rigHum.Health <= 0 then
			return true
		end
		-- Get the zombie type and check if it's selected
		local zombieType = KillAura_getZombieType(model)
		if zombieType and not KillAura_SelectedZombieTypes[zombieType] then
			return true
		end
		return false
	end
	-- ===== KILL AURA TARGET HELPERS (no UI changes) =====
	local KillAura_ATTACK_ANGLE = 120
	local function KillAura_isTargetInAngle(myRootPos, myLookVec, targetPos)
		if KillAura_ATTACK_ANGLE >= 360 then
			return true
		end
		local dot = myLookVec:Dot((targetPos - myRootPos).Unit)
		if dot > 1 then
			dot = 1
		elseif dot < -1 then
			dot = -1
		end
		local angle = math.deg(math.acos(dot))
		return angle <= KillAura_ATTACK_ANGLE / 2
	end
	-- Adaptive burst: fewer simultaneous attacks when crowded so the aura keeps
	-- firing instead of stalling on remote spam.
	do
		local function KillAura_burstForCount(n)
			if n <= 2 then return 2 end
			if n <= 6 then return 2 end
			return 1
		end
		local function KillAura_attackCmp(a, b)
			if a.rank ~= b.rank then
				return a.rank < b.rank
			end
			return a.d2 < b.d2
		end
		local function KillAura_buildAttackList(targets, targetCount)
			if targetCount == 0 then
				return targets, 0
			end
			local burst = KillAura_burstForCount(targetCount)
			-- Partition bombers (barrel handling), but only when priority is off:
			-- with priority on, pure rank order wins so prioritized types go first.
			local bomberSelected = KillAura_SelectedZombieTypes.Bomber == true
			local hasBomber = false
			for i = 1, targetCount do
				if targets[i].zombieType == "Bomber" then
					hasBomber = true
					break
				end
			end
			if bomberSelected and hasBomber and targetCount >= 2 and not KillAura_PriorityEnabled then
				local barrels, normals = {}, {}
				for i = 1, targetCount do
					local e = targets[i]
					if e.zombieType == "Bomber" then
						barrels[#barrels + 1] = e
					else
						normals[#normals + 1] = e
					end
				end
				table.sort(barrels, KillAura_attackCmp)
				table.sort(normals, KillAura_attackCmp)
				local out, n = {}, 0
				-- Rule: closest bomber first, then closest normals
				if #barrels > 0 then
					n = 1
					out[1] = barrels[1]
				end
				for i = 1, #normals do
					if n >= burst then
						break
					end
					n = n + 1
					out[n] = normals[i]
				end
				-- Fill remainder with other bombers if slots left
				for i = 2, #barrels do
					if n >= burst then
						break
					end
					n = n + 1
					out[n] = barrels[i]
				end
				return out, n
			end
			-- Default path: sort all by priority rank, then distance
			table.sort(targets, KillAura_attackCmp)
			if targetCount > burst then
				for i = targetCount, burst + 1, -1 do
					targets[i] = nil
				end
				return targets, burst
			end
			return targets, targetCount
		end
		-- Fast mode helper: fires remotes for anti-detection
		local function KillAura_performFastAttack(meleeTool, primaryRemote, entry, isBayonet, hrpPos)
			-- Quick validation
			local model = entry.model
			local head = entry.head
			local _sc1_s1 = not model or not model.Parent
			local _sc1_s2 = _sc1_s1 or not head
			if _sc1_s2 or not head.Parent then
				return
			end
			-- Get attack position with a tiny per-hit jitter so hit vectors are not identical
			local attackPos = head.Position + Vector3.new((math.random() - 0.5) * 0.16, (math.random() - 0.5) * 0.16, (math.random() - 0.5) * 0.16)
			local char = LocalPlayer.Character
			local _sc2 = char and char:FindFirstChild("Head")
			local playerHead = _sc2
			local Direction = _sc2 and (attackPos - playerHead.Position).Unit or v3new(0, 1, 0)
			-- Fires inline (same tick the target is found), no deferred spawn.
			pcall(function()
				if isBayonet then
					if model and model.Parent then
						-- Re-validate
						local orig = model:FindFirstChild("Orig")
						local ref = orig and orig.Value or model
						primaryRemote:FireServer("ThrustBayonet")
						primaryRemote:FireServer("Bayonet_HitZombie", ref, attackPos, true, "Head", "Down")
						pcall(function()
							ref:SetAttribute("WepHitID", tick())
							ref:SetAttribute("WepHitDirection", Direction * 25)
							ref:SetAttribute("WepHitPos", attackPos)
						end)
					end
				else
					primaryRemote:FireServer("Swing", "Down")
					primaryRemote:FireServer("PrepareSwing")
					if model and model.Parent then
						-- Re-validate. Match the game's hit-validation attributes so the
						-- server accepts the HitZombieZM packet (same values as the remote).
						pcall(function()
							model:SetAttribute("WepHitID", tick())
							model:SetAttribute("WepHitDirection", Direction * 25)
							model:SetAttribute("WepHitPos", attackPos)
						end)
						primaryRemote:FireServer("HitZombieZM", model, attackPos, true, Direction * 25, "Head", Direction, "Down")
					end
				end
			end)
		end
		-- Cached zombies folder reference for speed
		local KillAura_zombiesFolder
		local KillAura_lastZombieFolderCheck = 0
		local function KillAura_getZombiesFolder()
			local now = time()
			if now - KillAura_lastZombieFolderCheck > 2 then
				KillAura_zombiesFolder = Workspace:FindFirstChild("Zombies")
				KillAura_lastZombieFolderCheck = now
			end
			return KillAura_zombiesFolder
		end
		-- Pre-allocated targets table reused every tick to avoid GC pressure
		local _killAuraTargetsBuf = {}
		-- Latest attacked models, published for the range visualizer markers.
		local KillAura_markedModels = {}
		local function KillAura_performKillAura(hrp, minRange)
			if not KillAuraEnabled then
				return
			end
			-- Clear stale target markers up front (early returns must not freeze them).
			for i = 1, 5 do
				KillAura_markedModels[i] = nil
			end
			local meleeTool = KillAura_getMeleeTool()
			if not meleeTool then
				return
			end
			local primaryRemote = KillAura_getRemoteForTool(meleeTool)
			if not primaryRemote then
				return
			end
			local isBayonet = KillAura_isBayonetTool(meleeTool)
			local hrpPos = hrp.Position
			local effectiveRange = KillAura_getWeaponRange(meleeTool)
			if minRange and minRange > effectiveRange then
				effectiveRange = minRange
			end
			local rangeSq = effectiveRange * effectiveRange
			local lookVec = hrp.CFrame.LookVector
			-- Use cached zombies folder
			local zombiesFolder = KillAura_getZombiesFolder()
			if not zombiesFolder then
				return
			end
			-- Reuse pre-allocated buffer (clear without creating new table)
			local targets = _killAuraTargetsBuf
			local targetCount = 0
			for i = #_killAuraTargetsBuf, 1, -1 do
				targets[i] = nil
			end
			for _, model in zombiesFolder:GetChildren() do
				if not model:IsA("Model") then
					continue
				end
				-- Cheap filters first (position), expensive type work last, so
				-- crowded ticks stay fast.
				local _sc2_s1 = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
				local head = _sc2_s1
				if not _sc2_s1 then
					continue
				end
				local headPos = head.Position
				local dx, dy, dz = headPos.X - hrpPos.X, headPos.Y - hrpPos.Y, headPos.Z - hrpPos.Z
				local d2 = dx * dx + dy * dy + dz * dz
				if not (d2 <= rangeSq and headPos ~= hrpPos and KillAura_isTargetInAngle(hrpPos, lookVec, headPos)) then
					continue
				end
				local agent = model:FindFirstChild("Agent")
				-- Detect type once and store it in the entry to avoid double-calling later
				local zombieType = KillAura_getZombieType(model, agent)
				if not (not zombieType or KillAura_SelectedZombieTypes[zombieType]) then
					continue
				end
				-- Skip rigs that can't die yet (still spawning) or anymore
				-- (already dead but lingering): hits on them never register,
				-- so aiming at them only wastes the burst. This used to exempt
				-- Bombers + Cuirassiers; spawning Cuirassiers in particular
				-- sat unkillable while eating every attack.
				local zt = zombieType or "Shambler"
				local shouldSkip = false
				if IgnoreSpawningZombies and KillAura_isSpawning(model, agent) then
					shouldSkip = true
				end
				if not shouldSkip then
					local rigHum = model:FindFirstChildOfClass("Humanoid")
					if rigHum and rigHum.Health <= 0 then
						shouldSkip = true
					end
				end
				if not shouldSkip then
					targetCount = targetCount + 1
					local zr = KillAura_ZombiePriority[zt] or 0
					if KillAura_PriorityEnabled and zr <= 0 then
						zr = mathHuge
					end
					targets[targetCount] = { model = model, head = head, d2 = d2, zombieType = zt, rank = zr }
				end
			end
			if targetCount == 0 then
				return
			end
			local attackList, attackN = KillAura_buildAttackList(targets, targetCount)
			-- Publish current targets for the range visualizer markers.
			for i = 1, 5 do
				KillAura_markedModels[i] = nil
			end
			for i = 1, mathMin(attackN, 5) do
				local e = attackList[i]
				local _sc3 = e
				if e then
					local _t10429 = KillAura_markedModels
					_sc3 = e.model
				end
				if _sc3 then
					local _t10429 = KillAura_markedModels
					_sc3 = e.model.Parent
				end
				local _sc2 = _sc3
				if _sc3 then
					local _t10429 = KillAura_markedModels
					_sc2 = e.model
				end
				KillAura_markedModels[i] = _sc2 or nil
			end
			if attackN == 0 then
				return
			end
			for i = 1, attackN do
				local entry = attackList[i]
				if entry and entry.model and entry.model.Parent and entry.head and entry.head.Parent then
					KillAura_performFastAttack(meleeTool, primaryRemote, entry, isBayonet, hrpPos)
				end
			end
		end
		local KillAura_autoLookGyro
		KillAura_autoLookHasTarget = false
		-- Global: Track if we have a target (for fly to check)
		local AUTO_LOOK_MAX_PITCH_DOWN = 60
		-- Maximum degrees to look down (like fly limit)
		local AUTO_LOOK_MAX_PITCH_UP = 45
		-- Maximum degrees to look up
		local autoLook_lastFlyState = false
		-- Track fly state to detect transitions
		local autoLook_cachedHead
		-- Cached nearest zombie head
		local autoLook_cacheTime = 0
		local autoLook_turnedOffAutoRotate = false
		-- restored on cleanup
		local autoLook_hadTarget = false
		-- edge-triggered tracking notices below
		local AUTO_LOOK_CACHE_INTERVAL = 0.1
		-- Re-scan zombies every 100ms (10fps) instead of every frame
		local function KillAura_cleanupAutoLook()
			-- Mark no target
			KillAura_autoLookHasTarget = false
			-- Clean up our own gyro (only used when not flying)
			if KillAura_autoLookGyro then
				local g = KillAura_autoLookGyro
				KillAura_autoLookGyro = nil
				pcall(function()
					g:Destroy()
				end)
			end
			-- Also search and destroy any lingering gyros
			local _sc1 = LocalPlayer and LocalPlayer.Character
			local char = _sc1
			local _sc2 = _sc1 and char:FindFirstChild("HumanoidRootPart")
			local hrp = _sc2
			local gyro = _sc2 and hrp:FindFirstChild(stealthName("gyro"))
			if gyro then
				pcall(function()
					gyro:Destroy()
				end)
			end
			local lookAtt = hrp and hrp:FindFirstChild(stealthName("lookatt"))
			if lookAtt then
				pcall(function()
					lookAtt:Destroy()
				end)
			end
			-- Note: Fly's BodyGyro is NOT touched here - fly loop handles its own gyro
			if autoLook_turnedOffAutoRotate then
				autoLook_turnedOffAutoRotate = false
				pcall(function()
					if not _G.FlyEnabled then
						local _sc5 = LocalPlayer and LocalPlayer.Character
						local char2 = _sc5
						local _sc6 = _sc5 and char2:FindFirstChildOfClass("Humanoid")
						local hum2 = _sc6
						if _sc6 then
							hum2.AutoRotate = true
						end
					end
				end)
			end
		end
		-- Clean up only the ground gyro (used when transitioning to fly mode)
		local function KillAura_cleanupGroundGyro()
			pcall(function()
				if KillAura_autoLookGyro then
					KillAura_autoLookGyro:Destroy()
					KillAura_autoLookGyro = nil
				end
			end)
			pcall(function()
				local char = LocalPlayer.Character
				if char then
					local hrp = char:FindFirstChild("HumanoidRootPart")
					if hrp then
						local gyro = hrp:FindFirstChild(stealthName("gyro"))
						if gyro then
							gyro:Destroy()
						end
						local lookAtt = hrp:FindFirstChild(stealthName("lookatt"))
						if lookAtt then
							lookAtt:Destroy()
						end
					end
				end
			end)
		end
		local function KillAura_performAutoLook(hrp)
			-- If disabled, clean up everything and return
			if not KillAuraAutoLook then
				KillAura_cleanupAutoLook()
				autoLook_lastFlyState = _G.FlyEnabled
				return
			end
			-- Detect fly state transition
			local flyStateChanged = _G.FlyEnabled ~= autoLook_lastFlyState
			autoLook_lastFlyState = _G.FlyEnabled
			-- If fly state changed, clean up ground gyro to prevent conflicts
			if flyStateChanged then
				KillAura_cleanupGroundGyro()
			end
			local hrpPos = hrp.Position
			-- Find the actual nearest zombie (independent of Kill Aura targeting)
			local zombiesFolder = KillAura_getZombiesFolder()
			if not zombiesFolder then
				KillAura_cleanupAutoLook()
				return
			end
			local nearestHead
			local nearestDistSq = mathHuge
			local nearestRank = mathHuge
			-- Auto look range (independent of kill aura range)
			local maxRangeSq = 2500
			local now = time()
			if now - autoLook_cacheTime >= AUTO_LOOK_CACHE_INTERVAL
				or not autoLook_cachedHead
				or not autoLook_cachedHead.Parent
			then
				autoLook_cacheTime = now
				-- Scan zombies only every 100ms
				for _, model in zombiesFolder:GetChildren() do
					if not model:IsA("Model") then
						continue
					end
					-- Filter by Kill Aura zombie types (only target selected types)
					local zombieType = KillAura_getZombieType(model)
					if zombieType and not KillAura_SelectedZombieTypes[zombieType] then
						continue
					end
					-- Mirror kill aura: fall back to HumanoidRootPart when a
					-- model has no Head part, or nothing is ever targeted.
					local _sc2_s1 = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
					local head = _sc2_s1
					-- Skip this zombie - not in selected types
					if _sc2_s1 then
						local headPos = head.Position
						local dx, dy, dz = headPos.X - hrpPos.X, headPos.Y - hrpPos.Y, headPos.Z - hrpPos.Z
						local d2 = dx * dx + dy * dy + dz * dz
						if d2 <= maxRangeSq then
							local r = 0
							if KillAura_PriorityEnabled then
								r = KillAura_ZombiePriority[zombieType] or 0
								if r <= 0 then
									r = mathHuge
								end
							end
							if r < nearestRank or r == nearestRank and d2 < nearestDistSq then
								nearestRank = r
								nearestDistSq = d2
								nearestHead = head
							end
						end
					end
				end
				autoLook_cachedHead = nearestHead
			else
				nearestHead = autoLook_cachedHead
			end
			if nearestHead and nearestHead.Parent then
				-- Shiftlock: follow the player's own camera instead of targets.
				-- (Shiftlock holds the mouse centered, so face where they look;
				-- unshiftlocked falls through to nearest-zombie tracking below.)
				-- Checked BEFORE the tracking notice so holding shiftlock never
				-- flaps the notification.
				local shiftLocked = false
				pcall(function()
					shiftLocked = game:GetService("UserInputService").MouseBehavior == Enum.MouseBehavior.LockCenter
				end)
				if shiftLocked then
					KillAura_autoLookHasTarget = false
					if not (_G.FlyEnabled and _G.FlyBodyGyro and _G.FlyBodyGyro.Parent) then
						local cam = game.Workspace.CurrentCamera
						if cam then
							local lv = cam.CFrame.LookVector
							if lv.X * lv.X + lv.Z * lv.Z > 0.0001 then
								hrp.CFrame = CFrame.lookAt(hrpPos, hrpPos + v3new(lv.X, 0, lv.Z))
							end
						end
					end
					return
				end
				if not autoLook_hadTarget then
					autoLook_hadTarget = true
					Window:Notify({
	title = "Auto Look",
	content = "Tracking target",
	duration = 2,
	icon = getIcon("target"),
})
				end
				-- Stop the humanoid auto-rotating us back (it fights the aligner
				-- and makes it look like nothing happens while moving).
				pcall(function()
					local _sc3 = hrp.Parent and hrp.Parent:FindFirstChildOfClass("Humanoid")
					local hum = _sc3
					if _sc3 and hum.AutoRotate then
						hum.AutoRotate = false
						autoLook_turnedOffAutoRotate = true
					end
				end)
				local targetPos = nearestHead.Position
				local direction = targetPos - hrpPos
				if direction.X * direction.X + direction.Y * direction.Y + direction.Z * direction.Z > 0.01 then
					local targetCFrame
					-- Check if flying (FlyEnabled AND FlyBodyGyro exists)
					if _G.FlyEnabled and _G.FlyBodyGyro and _G.FlyBodyGyro.Parent then
						local horizontalDist = mathSqrt(direction.X * direction.X + direction.Z * direction.Z)
						local verticalDist = direction.Y
						local pitchRad = math.atan2(-verticalDist, horizontalDist)
						-- Negative because down is negative Y
						local pitchDeg = math.deg(pitchRad)
						-- Clamp pitch to limits
						local clampedPitchDeg = mathClamp(pitchDeg, -AUTO_LOOK_MAX_PITCH_UP, AUTO_LOOK_MAX_PITCH_DOWN)
						local clampedPitchRad = mathRad(clampedPitchDeg)
						-- Calculate the look-at position with clamped pitch
						local horizontalDir = v3new(direction.X, 0, direction.Z)
						if horizontalDir.Magnitude > 0.01 then
							horizontalDir = horizontalDir.Unit
						else
							horizontalDir = hrp.CFrame.LookVector * v3new(1, 0, 1)
							if horizontalDir.Magnitude > 0.01 then
								horizontalDir = horizontalDir.Unit
							else
								horizontalDir = v3new(1, 0, 0)
							end
						end
						-- Create look-at point at clamped pitch angle
						-- Arbitrary distance for look-at calculation
						local clampedY = -math.sin(clampedPitchRad) * 10
						local clampedHorizontal = math.cos(clampedPitchRad) * 10
						local lookAt = hrpPos + horizontalDir * clampedHorizontal + v3new(0, clampedY, 0)
						targetCFrame = CFrame.lookAt(hrpPos, lookAt)
						-- Use Fly's BodyGyro directly
						KillAura_autoLookHasTarget = true
						_G.FlyBodyGyro.CFrame = targetCFrame
						-- Destroy our own gyro if it exists (not needed when flying)
						if KillAura_autoLookGyro and KillAura_autoLookGyro.Parent then
							KillAura_autoLookGyro:Destroy()
							KillAura_autoLookGyro = nil
						end
					else
						-- NOT FLYING: rotate by direct CFrame write. (Physics
						-- aligners do not actuate this character, verified live,
						-- so a gyro here would just sit stale. CFrame writes stick.)
						local dxz = v3new(targetPos.X - hrpPos.X, 0, targetPos.Z - hrpPos.Z)
						if dxz.Magnitude < 0.05 then
							-- Directly above/below: nothing to yaw toward, and
							-- lookAt would equal our position (CFrame.lookAt errors).
							KillAura_autoLookHasTarget = true
							return
						end
						local lookAt = v3new(targetPos.X, hrpPos.Y, targetPos.Z)
						targetCFrame = CFrame.lookAt(hrpPos, lookAt)
						KillAura_autoLookHasTarget = true
						-- Remove any stale aligner so nothing fights the write.
						pcall(function()
							for _, v in ipairs(hrp:GetChildren()) do
								if (v:IsA("AlignOrientation") or v:IsA("BodyGyro")) and v.Name == stealthName("gyro")
									or v:IsA("Attachment") and v.Name == stealthName("lookatt")
								then
									v:Destroy()
								end
							end
						end)
						if KillAura_autoLookGyro then
							KillAura_autoLookGyro = nil
						end
						hrp.CFrame = targetCFrame
					end
				else
					-- Target too close, cleanup
					if autoLook_hadTarget then
						autoLook_hadTarget = false
						Window:Notify({
	title = "Auto Look",
	content = "Target lost",
	duration = 2,
	icon = getIcon("target"),
})
					end
					KillAura_cleanupAutoLook()
				end
			else
				-- No target
				if autoLook_hadTarget then
					autoLook_hadTarget = false
					Window:Notify({
	title = "Auto Look",
	content = "No target in range",
	duration = 2,
	icon = getIcon("target"),
})
				end
				KillAura_cleanupAutoLook()
			end
		end
		local function KillAura_performAutoHead(hrp)
			if not KillAura_HitboxExpanderEnabled then
				return
			end
			local wasEnabled = KillAuraEnabled
			KillAuraEnabled = true
			pcall(KillAura_performKillAura, hrp, KillAura_MaxRange)
			KillAuraEnabled = wasEnabled
		end
		-- ===== KATCHI RANGE VISUALIZER =====
		if KillAura_ShowRangeVisual == nil then
			KillAura_ShowRangeVisual = false
		end
-- ===== KATCHI RANGE VISUALIZER (minimal) =====
if KillAura_ShowRangeVisual == nil then
	KillAura_ShowRangeVisual = false
end
local KillAura_RangeVis = {
	folder = nil, root = nil, fill = nil, glow = nil, rim = nil, ripple = nil, dot = nil, innerRing = nil,
	locks = {}, markers = {}, conn = nil, t = 0, hidden = false, innerVisible = false,
	rayParams = nil, rayChar = nil, radius = nil, innerR = nil, laidR = nil, laidIR = nil,
	groundY = nil, activeBlend = 0, lastActive = false, flash = 0, ripplePhase = 0,
	FLAT = CFrame.Angles(math.pi / 2, 0, 0),
}
local KATCHI_VIS_IDLE = c3rgb(249, 38, 114)
local KATCHI_VIS_ACTIVE = c3rgb(255, 130, 160)
local KATCHI_VIS_INNER = c3rgb(255, 255, 255)

local function KillAuraVis_activeRange()
	if KillAuraEnabled and KillAura_HitboxExpanderEnabled then
		return mathMax(KillAuraRange or 10, KillAura_MaxRange or 30)
	elseif KillAuraEnabled then
		return KillAuraRange or 10
	elseif KillAura_HitboxExpanderEnabled then
		return KillAura_MaxRange or 30
	end
	return KillAuraRange or 10
end
local function KillAuraVis_innerRange(activeRadius)
	if KillAuraEnabled and KillAura_HitboxExpanderEnabled then
		local inner = KillAuraRange or 10
		if inner < (activeRadius or 0) - 0.5 then
			return inner
		end
	end
	return nil
end
local function KillAuraVis_hasTarget(pos, lookVec, radius)
	local zombiesFolder = KillAura_getZombiesFolder()
	if not zombiesFolder then
		return false
	end
	local rSq = radius * radius
	for _, m in zombiesFolder:GetChildren() do
		if m:IsA("Model") and not KillAura_shouldSkipZombie(m) then
			local h = m:FindFirstChild("Head") or m:FindFirstChild("HumanoidRootPart")
			if h then
				local hp = h.Position
				local dx, dy, dz = hp.X - pos.X, hp.Y - pos.Y, hp.Z - pos.Z
				if dx * dx + dy * dy + dz * dz <= rSq and KillAura_isTargetInAngle(pos, lookVec, hp) then
					return true
				end
			end
		end
	end
	return false
end

function KillAura_RangeVis.cyl(folder, adornee, onTop, z, height)
	local c = Instance.new("CylinderHandleAdornment")
	c.Adornee = adornee
	c.AlwaysOnTop = onTop
	c.ZIndex = z
	c.Height = height
	c.Radius = 1
	c.InnerRadius = 0
	c.Angle = 360
	c.CFrame = KillAura_RangeVis.FLAT
	c.Color3 = KATCHI_VIS_IDLE
	c.Transparency = 0.5
	c.Parent = folder
	return c
end

local function KillAuraVis_build()
	KillAuraVis_clear()
	local V = KillAura_RangeVis
	local folder = Instance.new("Folder")
	folder.Name = stealthName("aura")
	folder.Parent = Workspace
	local root = Instance.new("Part")
	root.Name = "KRoot"
	root.Size = v3new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.CastShadow = false
	root.Parent = folder
	V.root = root
	V.fill = V.cyl(folder, root, false, 1, 0.05)
	V.glow = V.cyl(folder, root, true, 1, 0.08)
	V.rim = V.cyl(folder, root, true, 2, 0.12)
	V.ripple = V.cyl(folder, root, false, 2, 0.06)
	V.dot = V.cyl(folder, root, true, 3, 0.1)
	V.dot.Radius = 0.3
	V.innerRing = V.cyl(folder, root, true, 3, 0.1)
	V.innerRing.Color3 = KATCHI_VIS_INNER
	V.innerRing.Visible = false
	for i = 1, 5 do
		local anc = root:Clone()
		anc.Name = "KLock" .. i
		anc.Parent = folder
		local ring = V.cyl(folder, anc, true, 3, 0.08)
		ring.Radius = 2.6
		ring.InnerRadius = 2.4
		ring.Transparency = 0.2
		ring.Visible = false
		V.locks[i] = { anchor = anc, ring = ring, shown = false }
	end
	for i = 1, 5 do
		local mk = Instance.new("Highlight")
		mk.Name = "KMark"
		mk.FillColor = KATCHI_VIS_IDLE
		mk.OutlineColor = c3rgb(255, 255, 255)
		mk.FillTransparency = 0.75
		mk.OutlineTransparency = 0.1
		mk.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		mk.Parent = folder
		V.markers[i] = mk
	end
	V.laidR, V.laidIR, V.rayChar = nil, nil, nil
	V.folder = folder
end

function KillAuraVis_clear()
	local V = KillAura_RangeVis
	if V.folder then
		pcall(function()
			V.folder:Destroy()
		end)
	end
	V.folder, V.root, V.fill, V.glow, V.rim, V.ripple, V.dot, V.innerRing = nil, nil, nil, nil, nil, nil, nil, nil
	V.locks, V.markers = {}, {}
	V.hidden, V.innerVisible = false, false
	V.radius, V.innerR, V.laidR, V.laidIR, V.groundY, V.rayChar = nil, nil, nil, nil, nil, nil
	V.activeBlend, V.lastActive, V.flash = 0, false, 0
end

local function KillAuraVis_shouldShow()
	return KillAura_ShowRangeVisual == true
		and (if KillAuraEnabled then KillAuraEnabled else KillAura_HitboxExpanderEnabled)
end

local function smooth(dt, speed)
	return 1 - math.exp(-speed * dt)
end

function KillAura_RangeVis.step(dt)
	local V = KillAura_RangeVis
	if not KillAuraVis_shouldShow() then
		return
	end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not V.folder then
		if V.folder and not V.hidden then
			V.folder.Parent = nil
			V.hidden = true
		end
		return
	end
	if V.hidden then
		V.folder.Parent = Workspace
		V.hidden = false
	end
	dt = math.min(dt or 0.016, 0.1)
	V.t = V.t + dt
	local t = V.t
	local pos = hrp.Position
	local lookVec = hrp.CFrame.LookVector
	local radiusT = KillAuraVis_activeRange()
	local innerT = KillAuraVis_innerRange(radiusT)
	local active = KillAuraVis_hasTarget(pos, lookVec, radiusT)
	V.activeBlend = V.activeBlend + ((active and 1 or 0) - V.activeBlend) * smooth(dt, 9)
	if active and not V.lastActive then
		V.flash = 1
	end
	V.lastActive = active
	V.flash = math.max(0, V.flash - dt * 3)
	local ab, flash = V.activeBlend, V.flash
	V.radius = V.radius or radiusT
	V.radius = V.radius + (radiusT - V.radius) * smooth(dt, 10)
	if math.abs(radiusT - V.radius) < 0.01 then
		V.radius = radiusT
	end
	local R = V.radius
	if innerT then
		V.innerR = V.innerR or innerT
		V.innerR = V.innerR + (innerT - V.innerR) * smooth(dt, 10)
		if math.abs(innerT - V.innerR) < 0.01 then
			V.innerR = innerT
		end
	else
		V.innerR = nil
	end
	local IR = V.innerR
	if not V.rayParams then
		V.rayParams = RaycastParams.new()
		V.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	end
	if V.rayChar ~= char then
		V.rayChar = char
		V.rayParams.FilterDescendantsInstances = { char, V.folder }
	end
	local hit = Workspace:Raycast(pos, v3new(0, -14, 0), V.rayParams)
	local gyT = hit and (hit.Position.Y + 0.15) or (pos.Y - 2.9)
	V.groundY = V.groundY or gyT
	V.groundY = V.groundY + (gyT - V.groundY) * smooth(dt, 14)
	local col = KATCHI_VIS_IDLE:Lerp(KATCHI_VIS_ACTIVE, ab)
	V.root.CFrame = CFrame.new(pos.X, V.groundY, pos.Z)
	if V.laidR == nil or math.abs(R - V.laidR) > 0.001 then
		V.laidR = R
		V.fill.Radius = R
		V.glow.InnerRadius = mathMax(0, R - 1.6)
		V.glow.Radius = R + 0.4
		V.rim.InnerRadius = mathMax(0, R - 0.12)
		V.rim.Radius = R
	end
	V.fill.Color3 = col
	V.fill.Transparency = math.clamp(0.955 - 0.03 * ab, 0, 1)
	V.glow.Color3 = col
	V.glow.Transparency = math.clamp(0.88 - 0.06 * ab - 0.2 * flash, 0, 1)
	V.rim.Color3 = col:Lerp(KATCHI_VIS_INNER, 0.5 * flash)
	V.rim.Transparency = math.clamp(0.15 - 0.1 * flash, 0, 1)
	V.ripplePhase = (V.ripplePhase + dt * (0.25 + 0.2 * ab)) % 1
	local p = V.ripplePhase
	local rr = mathMax(0.4, R * (1 - (1 - p) * (1 - p)))
	V.ripple.Radius = rr
	V.ripple.InnerRadius = mathMax(0, rr - 0.2)
	V.ripple.Color3 = col
	V.ripple.Transparency = math.clamp(0.6 + 0.4 * p, 0, 1)
	V.dot.Radius = 0.28 + 0.04 * math.sin(t * 3) + 0.1 * flash
	V.dot.Color3 = col
	V.dot.Transparency = 0.2
	local showInner = IR ~= nil
	if showInner ~= V.innerVisible then
		V.innerVisible = showInner
		V.innerRing.Visible = showInner
	end
	if showInner then
		if V.laidIR == nil or math.abs(IR - V.laidIR) > 0.001 then
			V.laidIR = IR
			V.innerRing.InnerRadius = mathMax(0, IR - 0.1)
			V.innerRing.Radius = IR
		end
		V.innerRing.Transparency = 0.3
	end
	for mi = 1, 5 do
		local mk = V.markers[mi]
		local L = V.locks[mi]
		local tm = KillAura_markedModels[mi]
		local valid = tm and tm.Parent and tm:IsA("Model")
		if mk then
			if valid then
				if mk.Adornee ~= tm then
					mk.Adornee = tm
				end
				mk.FillColor = col
			elseif mk.Adornee ~= nil then
				mk.Adornee = nil
			end
		end
		if L then
			local tr = valid and (tm:FindFirstChild("HumanoidRootPart") or tm.PrimaryPart or tm:FindFirstChild("Head")) or nil
			if tr then
				local tp = tr.Position
				if not L.shown then
					L.shown = true
					L.ring.Visible = true
				end
				L.anchor.CFrame = CFrame.new(tp.X, tp.Y - 2.6, tp.Z)
				L.ring.Color3 = col
			elseif L.shown then
				L.shown = false
				L.ring.Visible = false
			end
		end
	end
end

function KillAuraVis_refresh()
	local on = KillAuraVis_shouldShow()
	if on and not KillAura_RangeVis.conn then
		KillAuraVis_build()
		KillAura_RangeVis.t = 0
		KillAura_RangeVis.conn = RunService.RenderStepped:Connect(KillAura_RangeVis.step)
	elseif not on and KillAura_RangeVis.conn then
		pcall(function()
			KillAura_RangeVis.conn:Disconnect()
		end)
		KillAura_RangeVis.conn = nil
		KillAuraVis_clear()
	elseif on and KillAura_RangeVis.folder == nil then
		KillAuraVis_build()
	end
end
		local KillAura_swingBuffCache = setmetatable({}, { __mode = "k" })
		-- tool -> SwingSpeedBuff
		-- Is the swing-speed buff wanted right now? Kill Aura and the standalone
		-- Combat swing toggle both feed the same buff.
		local function KillAura_swingBuffActive()
			local _sc1 = KillAuraEnabled
			if if KillAuraEnabled then _sc1 else KillAura_HitboxExpanderEnabled then
				return true
			end
			if SwingSpeedEnabled then
				return true
			end
			if HitDraculaEnabled then
				return true
			end
			return false
		end
		-- Kill Aura (or Reach) OVERRIDES the standalone swing setting while it is on.
		-- Dracula aura also feeds the same buff so both auras swing identically.
		local function KillAura_swingBuffValue()
			local _sc1 = KillAuraEnabled
			local _sc1_s1 = if KillAuraEnabled then _sc1 else KillAura_HitboxExpanderEnabled
			if _sc1_s1 or HitDraculaEnabled then
				return SwingSpeedToBuffValue(KillAuraSwingSpeed)
			end
			if SwingSpeedEnabled then
				return SwingSpeedToBuffValue(SwingSpeedValue)
			end
			return nil
		end
		-- Applied from the single unified KillAura heartbeat below (no second loop).
		local function KillAura_applySwingBuff(char)
			if not char then
				return
			end
			if not KillAura_swingBuffActive() then
				return
			end
			local buffValue = KillAura_swingBuffValue()
			if not buffValue then
				return
			end
			for _, tool in char:GetChildren() do
				if tool:IsA("Tool") and KillAura_isMelee(tool) then
					local buff = KillAura_swingBuffCache[tool]
					if not buff or buff.Parent ~= tool then
						buff = tool:FindFirstChild("SwingSpeedBuff")
						if not buff then
							buff = Instance.new("NumberValue")
							buff.Name = "SwingSpeedBuff"
							buff.Parent = tool
						end
						KillAura_swingBuffCache[tool] = buff
					end
					buff.Value = buffValue
				end
			end
		end
		local function KillAura_updateSwingSpeed()
			-- Buffs are applied by the unified heartbeat; here only clean up when off.
			-- Loop lifecycle is owned by refreshKillAuraHeartbeat (AutoLook may need it).
			if not KillAura_swingBuffActive() then
				local char = LocalPlayer.Character
				if char then
					for _, tool in char:GetChildren() do
						if tool:IsA("Tool") then
							local buff = tool:FindFirstChild("SwingSpeedBuff")
							if buff then
								buff:Destroy()
							end
						end
					end
				end
			end
		end
		-- Heartbeat loop - continuous (deferred to prevent load freeze)
		local KillAura_nextTick = 0
		local killAuraHeartbeatConn
		-- stored so it can be disconnected if needed
		local function stopKillAuraHeartbeat()
			if killAuraHeartbeatConn then
				pcall(function()
					killAuraHeartbeatConn:Disconnect()
				end)
				killAuraHeartbeatConn = nil
			end
		end
		local function startKillAuraHeartbeat()
			if killAuraHeartbeatConn then
				return
			end
			killAuraHeartbeatConn = RunService.Heartbeat:Connect(function()
				if not KillAuraEnabled
					and not KillAura_HitboxExpanderEnabled
					and not KillAuraAutoLook
					and not KillAura_swingBuffActive()
				then
					return
				end
				local char = LocalPlayer.Character
				if not char then
					return
				end
				-- Swing-speed buffs ride on this same heartbeat (no second loop)
				KillAura_applySwingBuff(char)
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if not hrp then
					return
				end
				if KillAuraAutoLook then
					KillAura_performAutoLook(hrp)
				end
				-- PERFORMANCE: Skip attack logic if both features are disabled
				if not KillAuraEnabled and not KillAura_HitboxExpanderEnabled then
					return
				end
				-- Pause attacks while grabbed/pinned (but Auto Look already ran above)
				if KillAura_isPinnedOrGrabbed() then
					return
				end
				local now = time()
				-- COORDINATION: Check if Shove Aura just fired (avoid overlapping)
				local coord = _G.AuraCoordination
				if coord then
					local timeSinceShoveAura = now - (coord.shoveAuraLastFire or 0)
					-- If Shove Aura fired very recently and is enabled, tiny delay
					if _G.ShoveAuraEnabled and timeSinceShoveAura < 0.02 then
						return
					end
				end
				-- Attack speed throttle
				if now < KillAura_nextTick then
					return
				end
				-- Delay based on attack speed with optional random variation
				local baseDelay = KillAuraAttackSpeed
				if KillAuraRandomness > 0 then
					local variation = baseDelay * KillAuraRandomness
					baseDelay = baseDelay + (math.random() * variation * 2 - variation)
				end
				KillAura_nextTick = now + mathMax(0.03, baseDelay + math.random() * 0.025)
				-- Scan remotes periodically
				if now - KillAura_lastRemoteScan > 2 then
					KillAura_ScanRemotesNow()
				end
				-- COORDINATION: Mark when Kill Aura fires
				if coord then
					coord.killAuraLastFire = now
				end
				if KillAuraEnabled then
					KillAura_performKillAura(hrp, KillAura_HitboxExpanderEnabled and KillAura_MaxRange or nil)
				elseif KillAura_HitboxExpanderEnabled then
					KillAura_performAutoHead(hrp)
				end
			end)
		end
		local function refreshKillAuraHeartbeat()
			local _sc1 = KillAuraEnabled
			local _sc1_s1 = if KillAuraEnabled then _sc1 else KillAura_HitboxExpanderEnabled
			local _sc1_s2 = _sc1_s1 or KillAuraAutoLook
			local _sc1_s3 = _sc1_s2 or SwingSpeedEnabled
			if _sc1_s3 or HitDraculaEnabled then
				startKillAuraHeartbeat()
			else
				stopKillAuraHeartbeat()
			end
			pcall(KillAuraVis_refresh)
			pcall(KillAura_updateSwingSpeed)
		end
		_G.KatchiRefreshKillAuraHeartbeat = refreshKillAuraHeartbeat
		-- Shared Kill Aura method for event bosses (Dracula reuses the exact same
		-- tool resolution + remote protocol instead of its own divergent packets).
		_G.KatchiKillAura = { getMeleeTool = KillAura_getMeleeTool, getRemoteForTool = KillAura_getRemoteForTool,
			isBayonetTool = KillAura_isBayonetTool, isMelee = KillAura_isMelee
		}
		task.defer(function()
			task.wait(0.5)
			-- Stagger start
			refreshKillAuraHeartbeat()
		end)
		-- ===== AURA ATTACK — Kill Aura (master switch + tuning) =====
		-- Kill Aura controls live on the dedicated Kill Aura tab.
		Tabs.KillAura:CreateSection({ icon = getIcon("pvp"), name = "Kill Aura" });
		local KillAuraToggle = Tabs.AuraAttack:CreateToggle({ icon = getIcon("pvp"),
	name = "Kill Aura",
	description = "Automatically Kills Zombie In Range",
	value = false,
	flag = "KillAura",
	callback = function(v)
				KillAuraEnabled = v
				refreshKillAuraHeartbeat()
				Window:Notify({
	title = "Kill Aura",
	content = v and "Kill Aura Enabled" or "Kill Aura Disabled",
	duration = 2,
	icon = v and "sword" or "x",
})
			end,
})
		Toggles["KillAura"] = KillAuraToggle
		_G.KatchiToggleElements.KillAura = KillAuraToggle
		Tabs.AuraAttack:CreateSlider({ icon = getIcon("zap"),
	name = "Range",
	description = "Range of kill aura.",
	range = { 5, 50 },
	increment = 0.1,
	value = KillAuraRange or 10,
	flag = "KillAuraRange",
	callback = function(v)
				KillAuraRange = v
			end,
})
		Tabs.AuraAttack:CreateSlider({ icon = getIcon("zap"),
	name = "Attack Speed",
	description = "Seconds between attacks (lower = faster).",
	range = { 0.12, 1 },
	increment = 0.001,
	value = KillAuraAttackSpeed or 0.1,
	flag = "KillAuraAttackSpeed",
	callback = function(v)
				KillAuraAttackSpeed = v
			end,
})
		Tabs.AuraAttack:CreateSlider({ icon = getIcon("config"),
	name = "Randomness",
	description = "Random delay in attack timing.",
	range = { 0, 1 },
	increment = 0.01,
	value = KillAuraRandomness or 0,
	flag = "KillAuraRandomness",
	callback = function(v)
				KillAuraRandomness = v
			end,
})
		-- Kill Aura's own swing speed. Overrides the standalone Swing slider
		-- while Kill Aura (or Reach) is on.
		Tabs.AuraAttack:CreateSlider({ icon = getIcon("zap"),
	name = "Swing Speed",
	description = "Swing speed multiplier.",
	range = { 0.5, 10 },
	increment = 0.01,
	value = KillAuraSwingSpeed or 2,
	suffix = "x",
	flag = "KillAuraSwingSpeed",
	callback = function(v)
				KillAuraSwingSpeed = v
			end,
})
		-- ===== AURA TARGET — Weapon setup (auto-equip + bayonet) =====
		local AutoEquipMeleeToggle = Tabs.AuraTarget:CreateToggle({ icon = getIcon("play"),
	name = "Auto Equip Melee",
	description = "Automatically equips a melee from backpack when Kill Aura is on.",
	value = KillAura_AutoEquipMelee,
	flag = "AutoEquipMelee",
	callback = function(v)
				KillAura_AutoEquipMelee = v
			end,
})
		Toggles["AutoEquipMelee"] = AutoEquipMeleeToggle
		_G.KatchiToggleElements.AutoEquipMelee = AutoEquipMeleeToggle
		-- NEW: Enable Bayonet Kill Aura setting
		local BayonetKillAuraToggle = Tabs.AuraTarget:CreateToggle({ icon = getIcon("zap"),
	name = "Enable Bayonet Kill Aura",
	description = "Kill aura will use bayonet.",
	value = KillAura_EnableBayonet,
	flag = "BayonetKillAura",
	callback = function(v)
				KillAura_EnableBayonet = v
				Window:Notify({
	title = "Kill Aura",
	content = v and "Bayonet Kill Aura Enabled" or "Bayonet Kill Aura Disabled",
	duration = 2,
	icon = v and "sword" or "x",
})
			end,
})
		Toggles["BayonetKillAura"] = BayonetKillAuraToggle
		_G.KatchiToggleElements.BayonetKillAura = BayonetKillAuraToggle
		Tabs.KillAura:CreateSection({ icon = getIcon("search"), name = "Targets & Priority" });
		-- ===== AURA ATTACK — Target selection / priority (Kill Aura settings) =====
		Tabs.AuraAttack:CreateDropdown({ icon = getIcon("search"),
	name = "Target Zombie Types",
	description = "Select which zombie types to target",
	options = { "Shambler", "Bomber", "Runner", "Zapper", "Igniter", "Cuirassier" },
	multiSelect = true,
	value = { "Shambler", "Runner", "Zapper", "Igniter", "Cuirassier" },
	flag = "KillAuraZombieTypes",
	callback = function(__arr) return (function(selected)
				-- Reset all to false
				for k, _ in KillAura_SelectedZombieTypes do
					KillAura_SelectedZombieTypes[k] = false
				end
				-- Enable selected types (selected is a dict of value->true)
				if type(selected) == "table" then
					for typeName in next, selected do
						KillAura_SelectedZombieTypes[typeName] = true
					end
				end
				if KillAuraTab_InitComplete then
					local count = 0
					for _, v in KillAura_SelectedZombieTypes do
						if v then
							count = count + 1
						end
					end
					Window:Notify({
	title = "Kill Aura",
	content = "Targeting " .. count .. " zombie type(s)",
	duration = 2,
	icon = getIcon("target"),
})
				end
			end)(_toSet(__arr)) end,
})
		-- ===== AURA ATTACK — Priority (which types first) =====
		-- Priority: toggle
		Tabs.AuraAttack:CreateToggle({ icon = getIcon("target"),
	name = "Zombie Priority",
	description = "When enabled, specific zombie types are targeted before others regardless of distance.",
	value = KillAura_PriorityEnabled,
	flag = "KillAuraPriorityEnabled",
	callback = function(v)
				KillAura_PriorityEnabled = v
				if KillAuraTab_InitComplete then
					Window:Notify({
	title = "Kill Aura",
	content = v and "Zombie Priority ON" or "Zombie Priority OFF",
	duration = 2,
	icon = v and "arrow-up-circle" or "circle",
})
				end
			end,
})
		-- Priority: which types to prioritise (ordered 1 = highest, 6 = lowest)
		Tabs.AuraAttack:CreateDropdown({ icon = getIcon("events"),
	name = "Priority Order",
	description = "Select and prioritize zombies to be killed first.",
	options = { "Shambler", "Bomber", "Runner", "Zapper", "Igniter", "Cuirassier" },
	multiSelect = true,
	value = {},
	flag = "KillAuraPriorityOrder",
	callback = function(__arr) return (function(selected)
				-- Reset all priorities
				for k in KillAura_ZombiePriority do
					KillAura_ZombiePriority[k] = 0
				end
				local ordered = {}
				if type(selected) == "table" then
					local rank = 1
					for _, typeName in { "Shambler", "Bomber", "Runner", "Zapper", "Igniter", "Cuirassier" } do
						if selected[typeName] then
							KillAura_ZombiePriority[typeName] = rank
							rank = rank + 1
							table.insert(ordered, typeName)
						end
					end
				end
				if KillAuraTab_InitComplete then
					local _sc1 = #ordered > 0
					if _sc1 then
						_sc1 = "Priority: " .. table.concat(ordered, " > ")
					end
					Window:Notify({
	title = "Kill Aura",
	content = _sc1 or "No priority set",
	duration = 2,
	icon = getIcon("combat"),
})
				end
			end)(_toSet(__arr)) end,
})
		-- Ignore-spawning belongs to the Kill Aura attack settings.
		local SkipSpawningToggle = Tabs.AuraAttack:CreateToggle({ icon = getIcon("target"),
	name = "Ignore Spawning Zombies",
	description = "Skips zombies that are still spawning (reduces misfires).",
	value = IgnoreSpawningZombies,
	flag = "SkipSpawning",
	callback = function(v)
				IgnoreSpawningZombies = v
				Window:Notify({
	title = "Kill Aura",
	content = v and "Spawning zombies ignored" or "Spawning zombies targeted",
	duration = 2,
	icon = v and "eye-off" or "eye",
})
			end,
})
		Toggles["SkipSpawning"] = SkipSpawningToggle
		_G.KatchiToggleElements.SkipSpawning = SkipSpawningToggle
		Tabs.KillAura:CreateSection({ icon = getIcon("play"), name = "Aiming" });
		-- ===== AURA ATTACK — Assists (aim + visuals) =====
		local AutoLookToggle = Tabs.AuraAttack:CreateToggle({ icon = getIcon("play"),
	name = "Auto Look",
	description = "Automatically looks at the nearest zombie",
	value = false,
	flag = "AutoLook",
	callback = function(v)
				KillAuraAutoLook = v
				if not v then
					-- Immediately cleanup when disabled
					KillAura_cleanupAutoLook()
				end
				refreshKillAuraHeartbeat()
				Window:Notify({
	title = "Kill Aura",
	content = v and "Auto Look ON" or "Auto Look OFF",
	duration = 2,
	icon = v and "eye" or "eye-off",
})
			end,
})
		Toggles["AutoLook"] = AutoLookToggle
		_G.KatchiToggleElements.AutoLook = AutoLookToggle
		local ShowRangeToggle = Tabs.AuraAttack:CreateToggle({ icon = getIcon("zap"),
	name = "Show Range Visual",
	description = "Shows kill aura / reach range ring around you.",
	value = false,
	flag = "ShowRangeVisual",
	callback = function(v)
				KillAura_ShowRangeVisual = v
				pcall(KillAuraVis_refresh)
				Window:Notify({
	title = "Range Visual",
	content = v and "Range Visual ON" or "Range Visual OFF",
	duration = 2,
	icon = v and "eye" or "eye-off",
})
			end,
})
		Toggles["ShowRangeVisual"] = ShowRangeToggle
		_G.KatchiToggleElements.ShowRangeVisual = ShowRangeToggle
		Tabs.KillAura:CreateSection({ icon = getIcon("pvp"), name = "Reach" });
		-- ===== AURA ATTACK — Reach (position-match barrel mapping) =====
		-- Store toggle element reference and use helper function
		HitboxExpanderToggleElement = Tabs.AuraAttack:CreateToggle({ icon = getIcon("zap"),
	name = "Reach",
	description = "Will Reach The Zombie For About 30 studs (Might Be Lower)",
	value = false,
	flag = "Reach",
	callback = function(v)
				KillAura_HitboxExpanderEnabled = v
				refreshKillAuraHeartbeat()
				Window:Notify({
	title = "Reach",
	content = v and "Reach Enabled" or "Reach Disabled",
	duration = 2,
	icon = v and "scan" or "x",
})
			end,
})
		Toggles["Reach"] = HitboxExpanderToggleElement
		_G.KatchiToggleElements = _G.KatchiToggleElements or {}
		_G.KatchiToggleElements.Reach = HitboxExpanderToggleElement
		Tabs.AuraAttack:CreateSlider({ icon = getIcon("zap"),
	name = "Reach Range",
	description = "Range of Reach",
	range = { 5, 30 },
	increment = 0.1,
	value = KillAura_MaxRange or 30,
	flag = "ReachRange",
	callback = function(v)
				KillAura_MaxRange = v
			end,
})
		-- ===== KILL AURA — Swing Speed (standalone swing speed, same buff kill aura uses) =====
		Tabs.KillAura:CreateSection({ icon = getIcon("zap"), name = "Swing Speed" });
		-- Defined here because it drives the shared KillAura heartbeat.
		-- While Kill Aura / Reach is on, the Kill Aura section's
		-- "Swing Speed" slider overrides this setting.
		local SwingSpeedToggle = Tabs.KillAura:CreateToggle({ icon = getIcon("zap"),
	name = "Swing Speed",
	description = "Faster swing speed = stronger aura",
	value = SwingSpeedEnabled,
	flag = "SwingSpeed",
	callback = function(v)
				SwingSpeedEnabled = v
				refreshKillAuraHeartbeat()
				Window:Notify({
	title = "Swing Speed",
	content = v and "Swing Speed Enabled" or "Swing Speed Disabled",
	duration = 2,
	icon = v and "zap" or "x",
})
			end,
})
		Toggles["SwingSpeed"] = SwingSpeedToggle
		_G.KatchiToggleElements = _G.KatchiToggleElements or {}
		_G.KatchiToggleElements.SwingSpeed = SwingSpeedToggle
	end
	Tabs.KillAura:CreateSlider({ icon = getIcon("zap"),
	name = "Swing",
	description = "Swing speed multiplier.",
	range = { 0.5, 10 },
	increment = 0.01,
	value = SwingSpeedValue or 2,
	suffix = "x",
	flag = "SwingSpeedValue",
	callback = function(v)
			SwingSpeedValue = v
		end,
})
	-- PERFORMANCE FIX: Mark KillAura Tab initialization as complete
	KillAuraTab_InitComplete = true
	KatchiLoadStep(3, "Combat ready...")
end
-- // Kill Aura Tab
-- // Local Player Tab
do
	local LocalPlayerTab = Tabs.LocalPlayer
	-- ===== LOCAL PLAYER TAB — Movement (Fly / Noclip / WalkSpeed) =====
	local LP_MovementSection = Tabs.LocalPlayer;
	-- === Fly (Climbing-based smooth flight) ===
	FlyEnabled = false
	-- Global for keybind access
	FlySpeed = 25
	-- Default fly speed
	FlyBodyGyro = nil
	-- Global so Auto Look can detect flying
	local flyBodyPos
	-- BodyPosition: original fly's physics carrier (server-replicating)
	local flyConnection, flyAnimConnection
	-- Connection to stop climb animations
	local flyStateConnection
	-- Connection to enforce climbing state
	local flyMobileGui
	-- Mobile UI for up/down buttons
	local flyLastMoveTime = 0
	-- Track when player last moved (for anti-AFK)
	flyMobileUp = false
	-- Is mobile up button held (global for noclip access)
	flyMobileDown = false
	-- Is mobile down button held (global for noclip access)
	local flyAntiAfkRunning = false
	-- Anti-AFK loop flag
	local flyAntiAfkResetting = false
	-- True during anti-AFK state reset
	local flyHealthLockRunning = false
	-- Health lock loop flag
	local flyDiedConnection
	-- Connection for death reparent
	local flyTargetPos
	local flyAntiGravity
	local FLY_PHYS_SPEED_MULT = 0.7
	local FLY_TP_SPEED_MULT = 1
	-- TP fly honors the FlySpeed slider exactly
	local FLY_TP_STEP = 15
	-- Wall detection for true noclip: 12 radial rays * 3 vertical layers
	local noclipOriginalCanCollide = {}
	local function noclipDisableCollision(char)
		if not char then
			return
		end
		for _, part in char:GetDescendants() do
			if part:IsA("BasePart") and noclipOriginalCanCollide[part] == nil then
				noclipOriginalCanCollide[part] = part.CanCollide
				part.CanCollide = false
			end
		end
	end
	local function noclipRestoreCollision()
		for part, state in noclipOriginalCanCollide do
			if part and part.Parent then
				part.CanCollide = state
			end
		end
		table.clear(noclipOriginalCanCollide)
	end
	-- Create mobile fly controls
	local function createFlyMobileUI()
		if flyMobileGui and flyMobileGui.Parent then
			return
		end
		local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
		if not playerGui then
			return
		end
		flyMobileGui = Instance.new("ScreenGui")
		flyMobileGui.ResetOnSpawn = false
		flyMobileGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		if _G.protectGUI then
			_G.protectGUI(flyMobileGui)
		else
			flyMobileGui.Parent = safeGuiParent() or playerGui
		end
		-- Use stealth protection
		-- Container frame on the right side
		local container = Instance.new("Frame")
		-- Use randomized name for anti-detection
		container.Name = "Frame_" .. math.random(10000, 99999)
		container.Size = UDim2.new(0, 70, 0, 150)
		container.Position = UDim2.new(1, -85, 0.5, -75)
		container.BackgroundTransparency = 1
		container.Parent = flyMobileGui
		-- Up button
		local upBtn = Instance.new("TextButton")
		-- Use randomized name
		upBtn.Name = "Button_" .. math.random(10000, 99999)
		upBtn.Size = UDim2.new(1, 0, 0, 65)
		upBtn.Position = UDim2.new(0, 0, 0, 0)
		upBtn.BackgroundColor3 = c3rgb(50, 150, 255)
		upBtn.BackgroundTransparency = 0.3
		upBtn.Text = "\u{25B2}"
		upBtn.TextColor3 = c3rgb(255, 255, 255)
		upBtn.TextSize = 32
		upBtn.Font = Enum.Font.GothamBold
		upBtn.Parent = container
		local upCorner = Instance.new("UICorner")
		upCorner.CornerRadius = UDim.new(0, 12)
		upCorner.Parent = upBtn
		local upStroke = Instance.new("UIStroke")
		upStroke.Color = c3rgb(255, 255, 255)
		upStroke.Thickness = 2
		upStroke.Transparency = 0.5
		upStroke.Parent = upBtn
		-- Down button
		local downBtn = Instance.new("TextButton")
		-- Use randomized name
		downBtn.Name = "Button_" .. math.random(10000, 99999)
		downBtn.Size = UDim2.new(1, 0, 0, 65)
		downBtn.Position = UDim2.new(0, 0, 0, 85)
		downBtn.BackgroundColor3 = c3rgb(255, 100, 50)
		downBtn.BackgroundTransparency = 0.3
		downBtn.Text = "\u{25BC}"
		downBtn.TextColor3 = c3rgb(255, 255, 255)
		downBtn.TextSize = 32
		downBtn.Font = Enum.Font.GothamBold
		downBtn.Parent = container
		local downCorner = Instance.new("UICorner")
		downCorner.CornerRadius = UDim.new(0, 12)
		downCorner.Parent = downBtn
		local downStroke = Instance.new("UIStroke")
		downStroke.Color = c3rgb(255, 255, 255)
		downStroke.Thickness = 2
		downStroke.Transparency = 0.5
		downStroke.Parent = downBtn
		-- Connect button events
		upBtn.MouseButton1Down:Connect(function()
			flyMobileUp = true
		end)
		upBtn.MouseButton1Up:Connect(function()
			flyMobileUp = false
		end)
		upBtn.MouseLeave:Connect(function()
			flyMobileUp = false
		end)
		downBtn.MouseButton1Down:Connect(function()
			flyMobileDown = true
		end)
		downBtn.MouseButton1Up:Connect(function()
			flyMobileDown = false
		end)
		downBtn.MouseLeave:Connect(function()
			flyMobileDown = false
		end)
		-- Touch events for mobile
		upBtn.TouchLongPress:Connect(function()
			flyMobileUp = true
		end)
		upBtn.TouchEnded:Connect(function()
			flyMobileUp = false
		end)
		downBtn.TouchLongPress:Connect(function()
			flyMobileDown = true
		end)
		downBtn.TouchEnded:Connect(function()
			flyMobileDown = false
		end)
	end
	local function destroyFlyMobileUI()
		flyMobileUp = false
		flyMobileDown = false
		if flyMobileGui then
			flyMobileGui:Destroy()
			flyMobileGui = nil
		end
	end
	local stopFly
	-- forward-declared: startFly + Died handler run before the real teardown below
	local function startFly()
		pcall(stopFly, true)
		-- respawn/re-toggle guard: full teardown, keep armed flag
		local _sc1 = LocalPlayer and LocalPlayer.Character
		local char = _sc1
		if not _sc1 then
			return
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if not hrp or not humanoid then
			return
		end
		-- Respawn/double-start guard: destroy any stale fly carriers already in
		-- this HRP before creating ours. Otherwise two infinite-force
		-- BodyPositions fight and the character is stuck permanently.
		pcall(function()
			for _, obj in hrp:GetChildren() do
				if (obj:IsA("BodyPosition") or obj:IsA("BodyForce")) and obj ~= flyBodyPos and obj ~= flyAntiGravity then
					local tagged = false
					pcall(function()
						tagged = obj:HasTag(FLY_SWEEP_TAG)
					end)
					if tagged then
						obj:Destroy()
					end
				end
			end
		end)
		-- Our tracked carrier may point at a destroyed instance; drop it so the
		-- loop below can't revive it into the new character.
		if flyBodyPos and not flyBodyPos.Parent then
			pcall(function()
				flyBodyPos:Destroy()
			end)
			flyBodyPos = nil
		end
		-- Use Climbing state to bypass anti-cheat
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.Climbing)
		end)
		-- Initialize the teleport target accumulator at our current spot
		flyTargetPos = hrp.Position
		flyBodyPos = Instance.new("BodyPosition")
		local flyBodyPos_v1 = flyBodyPos
		local _sc4 = _G.getRandomInstanceName and _G.getRandomInstanceName()
		flyBodyPos_v1.Name = _sc4 or "BP_" .. math.random(10000, 99999)
		flyBodyPos.MaxForce = v3new(mathHuge, mathHuge, mathHuge)
		flyBodyPos.P = 100000
		-- Extremely strong spring → snaps to target within one frame
		flyBodyPos.D = 5000
		-- Heavy damping → no oscillation
		flyBodyPos.Position = hrp.Position
		flyBodyPos.Parent = hrp
		-- Tag our carrier so respawns can sweep stale ones (a previous
		-- BodyPosition can outlive its character and end up here fighting us).
		pcall(function()
			flyBodyPos:AddTag(FLY_SWEEP_TAG)
		end)
		-- Create BodyGyro for full 3D rotation following camera
		FlyBodyGyro = Instance.new("BodyGyro")
		-- Use randomized name
		local FlyBodyGyro_v1 = FlyBodyGyro
		local _sc6 = _G.getRandomInstanceName and _G.getRandomInstanceName()
		FlyBodyGyro_v1.Name = _sc6 or "BG_" .. math.random(10000, 99999)
		FlyBodyGyro.MaxTorque = v3new(mathHuge, mathHuge, mathHuge)
		FlyBodyGyro.P = 50000
		FlyBodyGyro.D = 1000
		FlyBodyGyro.Parent = hrp
		-- Counter gravity with a steady upward force instead of relying on
		-- Anchored. Anchored can be reset by the game, which drops a stationary
		-- flyer; a BodyForce keeps the hover stable without visible state churn.
		flyAntiGravity = Instance.new("BodyForce")
		local flyForceName = _G.getRandomInstanceName and _G.getRandomInstanceName()
		flyAntiGravity.Name = flyForceName or "BF_" .. math.random(10000, 99999)
		flyAntiGravity.Force = v3new(0, Workspace.Gravity * mathMax(1, hrp.AssemblyMass), 0)
		flyAntiGravity.Parent = hrp
		pcall(function()
			flyAntiGravity:AddTag(FLY_SWEEP_TAG)
		end)
		_G.FlyEnabled = true
		_G.FlyBodyGyro = FlyBodyGyro
		local blockList = { [Enum.HumanoidStateType.Dead] = true, [Enum.HumanoidStateType.Ragdoll] = true,
			[Enum.HumanoidStateType.Physics] = true
		}
		local function tryEnforceClimb()
			if not FlyEnabled then
				return
			end
			if humanoid and humanoid.Parent and humanoid:GetState() ~= Enum.HumanoidStateType.Climbing then
				pcall(function()
					humanoid:ChangeState(Enum.HumanoidStateType.Climbing)
				end)
			end
		end
		-- Immediately enforce climbing on start
		tryEnforceClimb()
		flyStateConnection = humanoid.StateChanged:Connect(function(_, newState)
			if not FlyEnabled then
				return
			end
			if blockList[newState] then
				return
			end
			-- Small delay to avoid rapid flip-flop, then force back to climbing
			task.defer(tryEnforceClimb)
		end)
		-- Mark anti-AFK as running (no separate loop needed now)
		flyAntiAfkRunning = true
		flyHealthLockRunning = true
		task.spawn(function()
			while flyHealthLockRunning do
				if FlyEnabled and humanoid and humanoid.Parent and humanoid.Health <= 0 then
					pcall(function()
						humanoid.Health = humanoid.MaxHealth
						humanoid:ChangeState(Enum.HumanoidStateType.Running)
					end)
				end
				task.wait(0.1)
			end
		end)
		-- True death is server-authoritative: reviving the corpse here only leaves
		-- a desynced model fighting the real respawn (duplicate physics carriers
		-- = stuck permanently). Tear down fully; the respawn handler restarts
		-- clean on the new character if fly is still armed.
		flyDiedConnection = humanoid.Died:Connect(function()
			if FlyEnabled then
				pcall(stopFly, true)
			end
		end)
		noclipDisableCollision(char)
		-- Drop any previous watcher first (double startFly otherwise leaks it).
		if noclipCharCollCon then
			pcall(function()
				noclipCharCollCon:Disconnect()
			end)
			noclipCharCollCon = nil
		end
		noclipCharCollCon = char.DescendantAdded:Connect(function(desc)
			if desc:IsA("BasePart") and noclipOriginalCanCollide[desc] == nil then
				noclipOriginalCanCollide[desc] = desc.CanCollide
				desc.CanCollide = false
			end
		end)
		-- Stop climbing and falling animations when they play (so character looks still)
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			flyAnimConnection = animator.AnimationPlayed:Connect(function(track)
				if not FlyEnabled then
					return
				end
				local name = track.Name:lower()
				-- Stop climbing and falling animations (plain finds: literals, no patterns)
				local _sc7 = name:find("climb", 1, true)
				_sc7 = _sc7 or name:find("fall", 1, true)
				if _sc7 then
					pcall(function()
						track:Stop(0)
					end)
				else
					local animId = ""
					pcall(function()
						animId = track.Animation and track.Animation.AnimationId or ""
					end)
					animId = animId:lower()
					if animId:find("climb", 1, true) or animId:find("fall", 1, true) then
						pcall(function()
							track:Stop(0)
						end)
					end
				end
			end)
			-- Stop any currently playing climb or fall animations
			for _, track in animator:GetPlayingAnimationTracks() do
				local name = track.Name:lower()
				local _sc7 = name:find("climb", 1, true)
				_sc7 = _sc7 or name:find("fall", 1, true)
				if _sc7 then
					pcall(function()
						track:Stop(0)
					end)
				else
					local animId = ""
					pcall(function()
						animId = track.Animation and track.Animation.AnimationId or ""
					end)
					animId = animId:lower()
					if animId:find("climb", 1, true) or animId:find("fall", 1, true) then
						pcall(function()
							track:Stop(0)
						end)
					end
				end
			end
		end
		local flyFrameCounter = 0
		local FLY_STATE_REFRESH_INTERVAL = 45
		-- Force refresh every 30 frames (~0.5 sec at 60fps)
		flyConnection = RunService.RenderStepped:Connect(function(dt)
			dt = dt or 1 / 60
			if not FlyEnabled then
				return
			end
			local _sc8 = LocalPlayer and LocalPlayer.Character
			local char = _sc8
			local hrp = _sc8 and char:FindFirstChild("HumanoidRootPart")
			if not char then
				return
			end
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			local camera = Workspace.CurrentCamera
			if not hrp or not humanoid or not camera then
				return
			end
			if not flyAntiAfkResetting then
				flyFrameCounter = flyFrameCounter + 1
				local ok, state = pcall(function()
					return humanoid:GetState()
				end)
				if ok then
					if state ~= Enum.HumanoidStateType.Dead and state ~= Enum.HumanoidStateType.Ragdoll then
						-- Safety net only: never leave Climbing voluntarily. The old
						-- Running -> Climbing refresh produced visible state churn that
						-- looked synthetic; a quiet re-assert is both safer and smoother,
						-- and it also holds while the player is standing still.
						if flyFrameCounter >= FLY_STATE_REFRESH_INTERVAL then
							flyFrameCounter = 0
							pcall(function()
								if humanoid:GetState() ~= Enum.HumanoidStateType.Climbing then
									humanoid:ChangeState(Enum.HumanoidStateType.Climbing)
								end
							end)
						end
					end
				else
					-- Fallback: attempt to set climbing regardless
					pcall(function()
						humanoid:ChangeState(Enum.HumanoidStateType.Climbing)
					end)
				end
			end
			-- Get camera CFrame for full 3D rotation
			local camCF = camera.CFrame
			local lookVector = camCF.LookVector
			local rightVector = camCF.RightVector
			-- Calculate movement based on input
			local moveDirection = v3new(0, 0, 0)
			-- Check if we're on mobile/touch device
			if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
				-- Mobile: Use humanoid MoveDirection for horizontal movement (from joystick)
				local humMoveDir = humanoid.MoveDirection
				if humMoveDir.X * humMoveDir.X + humMoveDir.Y * humMoveDir.Y + humMoveDir.Z * humMoveDir.Z > 0.01 then
					-- Project move direction onto camera's horizontal plane
					local flatLook = v3new(lookVector.X, 0, lookVector.Z).Unit
					local flatRight = v3new(rightVector.X, 0, rightVector.Z).Unit
					-- Get forward/back and left/right components from humanoid move direction
					local forwardAmount = humMoveDir:Dot(flatLook)
					local rightAmount = humMoveDir:Dot(flatRight)
					-- Apply to full 3D camera vectors for proper pitch following
					moveDirection = moveDirection + lookVector * forwardAmount
					moveDirection = moveDirection + rightVector * rightAmount
				end
				-- Mobile up/down buttons
				if flyMobileUp then
					moveDirection = moveDirection + v3new(0, 1, 0)
				end
				if flyMobileDown then
					moveDirection = moveDirection - v3new(0, 1, 0)
				end
			else
				-- PC: Use keyboard input
				if UserInputService:IsKeyDown(Enum.KeyCode.W) then
					moveDirection = moveDirection + lookVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.S) then
					moveDirection = moveDirection - lookVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.A) then
					moveDirection = moveDirection - rightVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.D) then
					moveDirection = moveDirection + rightVector
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.E) then
					moveDirection = moveDirection + v3new(0, 1, 0)
				end
				if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
					moveDirection = moveDirection - v3new(0, 1, 0)
				end
			end
			-- Normalize and apply speed
			if moveDirection.Magnitude > 0 then
				moveDirection = moveDirection.Unit * FlySpeed
				-- Update last move time for anti-AFK (player is actively moving)
				flyLastMoveTime = time()
			end
			if not (_G.KatchiNoclipEnabled or false) then
				-- === ORIGINAL FLY (BodyPosition / physics) ===
				local moving = moveDirection.Magnitude > 0
				flyTargetPos = hrp.Position
				if flyBodyPos then
					flyBodyPos.Parent = hrp
					local target = hrp.Position + moveDirection * FLY_PHYS_SPEED_MULT
					if not moving then
						-- A perfectly frozen airborne position is a classic server-side
						-- fly signature. Keep a sub-stud natural drift so the server sees
						-- continuous, plausible motion while the player looks stationary.
						local t = os.clock()
						local drift = v3new(
							math.sin(t * 1.3) * 0.14,
							math.sin(t * 0.9 + 1.1) * 0.09,
							math.cos(t * 1.1 + 0.4) * 0.14
						)
						target = target + drift
					end
					flyBodyPos.Position = target
				end
				-- Never anchor: the game can clear Anchored and drop us. The
				-- anti-gravity force holds altitude while BodyPosition holds the
				-- target, so standing still in the air stays stable.
				hrp.Anchored = false
				if flyAntiGravity and flyAntiGravity.Parent then
					flyAntiGravity.Force = v3new(0, Workspace.Gravity * mathMax(1, hrp.AssemblyMass), 0)
				end
				if not moving then
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
				end
			else
				-- === TP FLY (micro-step loop + true noclip) ===
				if flyBodyPos and flyBodyPos.Parent then
					flyBodyPos.Parent = nil
				end
				if flyTargetPos == nil then
					flyTargetPos = hrp.Position
				end
				flyTargetPos = flyTargetPos + moveDirection * dt * FLY_TP_SPEED_MULT
				local remaining = flyTargetPos - hrp.Position
				local distance = remaining.Magnitude
				local moving = distance > 0.001
				if not moving then
					hrp.Anchored = true
				else
					hrp.Anchored = false
				end
				-- fast-toggled per micro-step below
				if moving then
					local steps = mathMax(1, mathCeil(distance / FLY_TP_STEP))
					local stepVec = remaining / steps
					local curPos = hrp.Position
					for i = 1, steps do
						hrp.Anchored = i % 2 == 0
						curPos = curPos + stepVec
						hrp.CFrame = cfNew(curPos) * (hrp.CFrame - hrp.CFrame.Position)
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.AssemblyAngularVelocity = Vector3.zero
					end
					hrp.Anchored = false
					flyLastMoveTime = time()
				else
					hrp.CFrame = cfNew(flyTargetPos) * (hrp.CFrame - hrp.CFrame.Position)
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
					hrp.CFrame = cfNew(flyTargetPos) * (hrp.CFrame - hrp.CFrame.Position)
				end
			end
			if FlyBodyGyro and FlyBodyGyro.Parent and not (KillAuraAutoLook and KillAura_autoLookHasTarget) then
				FlyBodyGyro.CFrame = camCF
			end
		end)
	end
	stopFly = function(keepEnabled)
		-- Stop anti-AFK loop
		flyAntiAfkRunning = false
		flyAntiAfkResetting = false
		-- Stop health lock + death reparent
		flyHealthLockRunning = false
		if flyDiedConnection then
			flyDiedConnection:Disconnect()
			flyDiedConnection = nil
		end
		-- Disconnect the fly loop
		if flyConnection then
			flyConnection:Disconnect()
			flyConnection = nil
		end
		-- Disconnect animation stopper
		if flyAnimConnection then
			flyAnimConnection:Disconnect()
			flyAnimConnection = nil
		end
		-- Disconnect state enforcer
		if flyStateConnection then
			flyStateConnection:Disconnect()
			flyStateConnection = nil
		end
		-- Remove BodyPosition (original fly's physics carrier)
		if flyBodyPos then
			flyBodyPos:Destroy()
			flyBodyPos = nil
		end
		-- Remove the anti-gravity carrier
		if flyAntiGravity then
			flyAntiGravity:Destroy()
			flyAntiGravity = nil
		end
		-- Reset teleport accumulator for next start
		flyTargetPos = nil
		-- Remove BodyGyro
		if FlyBodyGyro then
			FlyBodyGyro:Destroy()
			FlyBodyGyro = nil
		end
		-- FIX: clear the globals Auto Look uses to detect flying.
		-- keepEnabled (death/respawn guard) preserves the armed flag so the
		-- respawn handler restarts clean; manual toggle-off clears it.
		_G.FlyBodyGyro = nil
		if not keepEnabled then
			_G.FlyEnabled = false
		end
		-- Clean up Auto Look BodyGyro if it exists (since fly is stopping)
		local _sc1 = LocalPlayer and LocalPlayer.Character
		local char = _sc1
		if _sc1 then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp then
				hrp.Anchored = false
				local autoLookGyro = hrp:FindFirstChild(stealthName("gyro"))
				if autoLookGyro then
					autoLookGyro:Destroy()
				end
			end
		end
		-- Restore CanCollide on every body part
		if noclipCharCollCon then
			pcall(function()
				noclipCharCollCon:Disconnect()
			end)
			noclipCharCollCon = nil
		end
		pcall(noclipRestoreCollision)
		-- Reset humanoid state to normal
		local _sc2 = LocalPlayer and LocalPlayer.Character
		local char_s1 = _sc2
		if _sc2 then
			local humanoid = char_s1:FindFirstChildOfClass("Humanoid")
			if humanoid then
				pcall(function()
					humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				end)
				-- Force back to running state after a brief moment
				task.delay(0.1, function()
					pcall(function()
						if humanoid and humanoid.Parent then
							humanoid:ChangeState(Enum.HumanoidStateType.Running)
						end
					end)
				end)
			end
		end
	end
	-- Handle character respawn
	_G.KatchiConns = _G.KatchiConns or {}
	local flyLastRespawnStart = 0
	if _G.KatchiConns.flyRespawn then
		pcall(function()
			_G.KatchiConns.flyRespawn:Disconnect()
		end)
	end
	_G.KatchiConns.flyRespawn = LocalPlayer.CharacterAdded:Connect(function(newChar)
		if FlyEnabled then
			-- Death teardown already ran via Died (toggle stays on). Wait for the
			-- new model to be fully built, then restart ONLY on the live
			-- character. Stale/double events must never double-start carriers.
			local hum = newChar:WaitForChild("Humanoid", 5)
			local hrp = newChar:WaitForChild("HumanoidRootPart", 5)
			if not FlyEnabled then
				return
			end
			if LocalPlayer.Character ~= newChar then
				return
			end
			if not hum or not hrp then
				return
			end
			task.wait(0.5)
			if not FlyEnabled then
				return
			end
			if LocalPlayer.Character ~= newChar then
				return
			end
			local now = time()
			if now - flyLastRespawnStart < 1 then
				return
			end
			flyLastRespawnStart = now
			startFly()
		end
	end)
	local FlyToggle = Tabs.LocalPlayer:CreateToggle({ icon = getIcon("move"),
	name = "Fly",
	description = "Fly Bypass.",
	value = false,
	flag = "Fly",
	callback = function(state)
			FlyEnabled = state
			if state then
				startFly()
				-- Unlock Noclip toggle when Fly is enabled
				if _G.KatchiToggleElements and _G.KatchiToggleElements.NoclipBypass then
					pcall(function()
						_G.KatchiToggleElements.NoclipBypass:Unlock()
					end)
				end
				Window:Notify({
	title = "Server Modifiers",
	content = "Fly enabled.",
	duration = 3,
	icon = getIcon("move"),
})
			else
				stopFly()
				-- Force stop noclip directly (don't just set toggle - call the function)
				if _G.KatchiStopNoclip then
					pcall(_G.KatchiStopNoclip)
				end
				-- Also update the toggle UI to reflect disabled state
				if _G.KatchiToggleElements and _G.KatchiToggleElements.NoclipBypass then
					pcall(function()
						_G.KatchiToggleElements.NoclipBypass:Set(false)
						_G.KatchiToggleElements.NoclipBypass:Lock()
					end)
				end
				Window:Notify({
	title = "Server Modifiers",
	content = "Fly disabled.",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
})
	Toggles["Fly"] = FlyToggle
	-- Register Fly toggle for mobile button and keybinds
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.Fly = FlyToggle
	-- === Visual Noclip Bypass v3 (CFrame Fly Method) ===
	local NoclipEnabled = false
	_G.KatchiNoclipEnabled = false
	-- Global reference for keybinds
	local noclipCFlyConn, noclipCollisionConn, lastNoclipPosition
	-- Where we are visually (client)
	local serverNoclipPosition
	-- Where server thinks we are
	-- All parts for collision disable
	_G.NOCLIP_PARTS = { "Head", "Torso", "HumanoidRootPart", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm",
		"LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg",
		"LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot", "Left Arm", "Right Arm", "Left Leg",
		"Right Leg"
	}
	-- Raycast params for wall detection
	local noclipRayParams
	local _noclipRayParamsLastRebuild = 0
	local _noclipRayParamsPlayerCount = 0
	local NOCLIP_RAYPARAMS_REBUILD_INTERVAL = 3
	-- Only rebuild every 3 seconds, not every frame
	-- Pre-built direction tables (constants, not rebuilt every call)
	_G.NOCLIP_DIRECTIONS_18 = { v3new(1, 0, 0), v3new(-1, 0, 0), v3new(0, 0, 1), v3new(0, 0, -1), v3new(0, 1, 0), v3new(0, -1, 0),
		v3new(1, 0, 1).Unit, v3new(1, 0, -1).Unit, v3new(-1, 0, 1).Unit, v3new(-1, 0, -1).Unit,
		v3new(1, 1, 0).Unit, v3new(-1, 1, 0).Unit, v3new(0, 1, 1).Unit, v3new(0, 1, -1).Unit,
		v3new(1, -1, 0).Unit, v3new(-1, -1, 0).Unit, v3new(0, -1, 1).Unit, v3new(0, -1, -1).Unit
	}
	local function setupNoclipRayParams()
		local now = time()
		local playerCount = #Players:GetPlayers()
		-- Only rebuild if params don't exist, or enough time has passed, or player count changed
		if noclipRayParams
			and now - _noclipRayParamsLastRebuild < NOCLIP_RAYPARAMS_REBUILD_INTERVAL
			and playerCount == _noclipRayParamsPlayerCount
		then
			return
		end
		_noclipRayParamsLastRebuild = now
		_noclipRayParamsPlayerCount = playerCount
		noclipRayParams = RaycastParams.new()
		noclipRayParams.FilterType = Enum.RaycastFilterType.Exclude
		-- Build filter list: local player, all other players, zombies
		local filterList = {}
		-- Add local player character
		local char = LocalPlayer.Character
		if char then
			table.insert(filterList, char)
		end
		-- Add all other player characters
		for _, plr in Players:GetPlayers() do
			if plr.Character and plr.Character ~= char then
				table.insert(filterList, plr.Character)
			end
		end
		-- Add zombies folder (real zombie hitboxes)
		local zombiesFolder = workspace:FindFirstChild("Zombies")
		if zombiesFolder then
			table.insert(filterList, zombiesFolder)
		end
		-- Add Camera folder (visual zombie models)
		local cameraFolder = workspace:FindFirstChild("Camera")
		if cameraFolder then
			table.insert(filterList, cameraFolder)
		end
		noclipRayParams.FilterDescendantsInstances = filterList
	end
	local function startNoclip()
		-- A stale (disconnected) conn from a previous life must not block restart.
		if noclipCFlyConn then
			local alive = false
			pcall(function()
				alive = noclipCFlyConn.Connected
			end)
			if alive then
				return
			end
			pcall(function()
				noclipCFlyConn:Disconnect()
			end)
			noclipCFlyConn = nil
		end
		local char = LocalPlayer.Character
		if not char then
			return
		end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not humanoid or not hrp then
			return
		end
		_G.NoclipBypassEnabled = true
		setupNoclipRayParams()
		-- Initialize positions
		serverNoclipPosition = hrp.Position
		lastNoclipPosition = hrp.Position
		noclipCFlyConn = RunService.RenderStepped:Connect(function(deltaTime)
			-- SAFETY: Don't run if noclip is disabled OR if fly is disabled
			if not NoclipEnabled then
				return
			end
			if not FlyEnabled then
				-- Fly was disabled but noclip is still on - force stop noclip
				if _G.KatchiStopNoclip then
					pcall(_G.KatchiStopNoclip)
				end
				return
			end
			local character = LocalPlayer.Character
			if not character then
				return
			end
			local rootPart = character:FindFirstChild("HumanoidRootPart")
			if not rootPart then
				return
			end
			-- Track our valid position
			lastNoclipPosition = rootPart.Position
			serverNoclipPosition = rootPart.Position
			_G.NoclipLastValidPosition = serverNoclipPosition
		end)
		local _noclipCollisionChar
		local _noclipCollisionParts = {}
		local function _rebuildNoclipCollisionCache(char)
			_noclipCollisionChar = char
			_noclipCollisionParts = {}
			for _, partName in _G.NOCLIP_PARTS do
				local part = char:FindFirstChild(partName)
				if part and part:IsA("BasePart") then
					table.insert(_noclipCollisionParts, part)
				end
			end
			for _, child in char:GetChildren() do
				if child:IsA("Accessory") or child:IsA("Hat") then
					local handle = child:FindFirstChild("Handle")
					if handle then
						table.insert(_noclipCollisionParts, handle)
					end
				end
			end
		end
		noclipCollisionConn = RunService.Stepped:Connect(function()
			-- SAFETY: Don't run if noclip is disabled OR if fly is disabled
			if not NoclipEnabled then
				return
			end
			if not FlyEnabled then
				-- Fly was disabled but noclip is still on - force disable noclip
				NoclipEnabled = false
				_G.KatchiNoclipEnabled = false
				return
			end
			local character = LocalPlayer.Character
			if not character then
				return
			end
			-- Rebuild cache if character changed
			if character ~= _noclipCollisionChar then
				_rebuildNoclipCollisionCache(character)
			end
			for _, part in _noclipCollisionParts do
				if part.Parent then
					part.CanCollide = false
				end
			end
		end)
	end
	-- Make stopNoclip global so fly toggle can call it directly
	local function stopNoclip()
		NoclipEnabled = false
		_G.KatchiNoclipEnabled = false
		_G.NoclipBypassEnabled = false
		_G.NoclipLastValidPosition = nil
		-- Clean up connections
		if noclipCFlyConn then
			noclipCFlyConn:Disconnect()
			noclipCFlyConn = nil
		end
		if noclipCollisionConn then
			noclipCollisionConn:Disconnect()
			noclipCollisionConn = nil
		end
		local char = LocalPlayer.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if hrp then
				hrp.Anchored = false
			end
			if humanoid then
				humanoid.PlatformStand = false
			end
			-- Restore collision on all parts
			for _, partName in _G.NOCLIP_PARTS do
				local part = char:FindFirstChild(partName)
				if part and part:IsA("BasePart") then
					pcall(function()
						part.CanCollide = true
					end)
				end
			end
		end
		-- Reset state
		lastNoclipPosition = nil
		serverNoclipPosition = nil
	end
	-- Expose globally so fly toggle can call it
	_G.KatchiStopNoclip = stopNoclip
	-- Re-setup on respawn
	_G.KatchiConns = _G.KatchiConns or {}
	if _G.KatchiConns.noclipRespawn then
		pcall(function()
			_G.KatchiConns.noclipRespawn:Disconnect()
		end)
	end
	_G.KatchiConns.noclipRespawn = LocalPlayer.CharacterAdded:Connect(function(newChar)
		lastNoclipPosition = nil
		serverNoclipPosition = nil
		if NoclipEnabled then
			task.wait(0.3)
			startNoclip()
		end
	end)
	local NoclipToggle = (function() local __e = Tabs.LocalPlayer:CreateToggle({ icon = getIcon("ghost"),
	name = "Fly Noclip Bypass",
	description = "Fly through walls",
	value = false,
	flag = "NoclipBypass",
	callback = function(state)
			NoclipEnabled = state
			_G.KatchiNoclipEnabled = state
			-- Update global reference for keybinds
			if state then
				startNoclip()
				Window:Notify({
	title = "Server Modifiers",
	content = "Noclip enabled - walk into walls freely!",
	duration = 3,
	icon = getIcon("move"),
})
			else
				stopNoclip()
				Window:Notify({
	title = "Server Modifiers",
	content = "Noclip disabled.",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
}); __e:Lock(); return __e end)();
	Toggles["NoclipBypass"] = NoclipToggle
	_G.KatchiToggleElements.NoclipBypass = NoclipToggle
	local FlyMobileButtonsEnabled = false
	Tabs.LocalPlayer:CreateToggle({ icon = getIcon("ghost"),
	name = "Fly Mobile Buttons",
	description = "Show buttons on screen for mobile fly controls",
	value = false,
	flag = "FlyMobileButtons",
	callback = function(state)
			FlyMobileButtonsEnabled = state
			if state then
				createFlyMobileUI()
				Window:Notify({
	title = "Server Modifiers",
	content = "Mobile fly buttons enabled.",
	duration = 2,
	icon = getIcon("move"),
})
			else
				destroyFlyMobileUI()
				Window:Notify({
	title = "Server Modifiers",
	content = "Mobile fly buttons disabled.",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
})
	Tabs.LocalPlayer:CreateSlider({ icon = getIcon("zap"),
	name = "Fly Speed",
	description = "Adjust flight speed",
	range = { 10, 35 },
	increment = 0.1,
	value = 25,
	flag = "FlySpeed",
	callback = function(v)
			FlySpeed = tonumber(v) or 25
		end,
})
	-- Freecam Fly
	-- State variables
	local freecamEnabled = false
	local flySpeed = 50
	local soulTransparency = 0.6
	local soulHoverPosition = v3new()
	local idleThreshold = 0.1
	-- Soul mode variables
	local soulCameraSubject, soulModel
	-- Transparent clone of character
	local originalCameraType, originalCameraSubject
	-- Saved positions for teleport
	local savedPositions = {}
	-- { {name=..., position=Vector3}, ... }
	local selectedPositionIndex
	-- Currently selected position in dropdown
	local teleportLoopEnabled = false
	local teleportLoopConnection
	-- Input state
	local keysHeld = { W = false, A = false, S = false, D = false, Space = false, Shift = false }
	local moveDir = v3new()
	-- Connections
	local flyRenderConn, flyInputBeganConn, flyInputEndedConn
	-- UI references (forward declarations)
	local FreecamToggle, TeleportDropdown, LoopTeleportToggle
	-- Get character parts
	local function getCharParts()
		local char = LocalPlayer.Character
		if not char then
			return nil, nil, nil
		end
		local rootPart = char:FindFirstChild("HumanoidRootPart")
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		return char, rootPart, humanoid
	end
	-- Update movement direction based on CURRENT camera orientation (called every frame)
	local function updateMoveDir()
		local camera = workspace.CurrentCamera
		if not camera then
			moveDir = v3new()
			return
		end
		local forward = camera.CFrame.LookVector
		local right = camera.CFrame.RightVector
		local up = v3new(0, 1, 0)
		local direction = v3new()
		if keysHeld.W then
			direction = direction + forward
		end
		if keysHeld.S then
			direction = direction - forward
		end
		if keysHeld.A then
			direction = direction - right
		end
		if keysHeld.D then
			direction = direction + right
		end
		if keysHeld.Space then
			direction = direction + up
		end
		if keysHeld.Shift then
			direction = direction - up
		end
		moveDir = if direction.Magnitude > 0.1 then direction.Unit * flySpeed else v3new()
	end
	-- Create soul model (blue transparent orb)
	local function createSoulModel(position)
		if soulModel then
			soulModel:Destroy()
		end
		-- Create simple blue orb
		soulModel = Instance.new("Part")
		-- Use randomized name for anti-detection
		local soulModel_v1 = soulModel
		local _sc2 = _G.getRandomInstanceName and _G.getRandomInstanceName()
		soulModel_v1.Name = _sc2 or "Part_" .. math.random(10000, 99999)
		soulModel.Shape = Enum.PartType.Ball
		soulModel.Size = v3new(4, 4, 4)
		soulModel.Position = position
		soulModel.Anchored = true
		soulModel.CanCollide = false
		soulModel.Material = Enum.Material.Neon
		soulModel.Color = c3rgb(50, 150, 255)
		soulModel.Transparency = soulTransparency
		soulModel.Parent = workspace
		return soulModel
	end
	-- Update soul model position
	local function updateSoulModel()
		if not soulModel or not freecamEnabled then
			return
		end
		soulModel.Position = soulHoverPosition
	end
	-- Stop teleport loop
	local function stopTeleportLoop()
		teleportLoopEnabled = false
		if teleportLoopConnection then
			teleportLoopConnection:Disconnect()
			teleportLoopConnection = nil
		end
	end
	-- Start teleport loop to selected position
	local function startTeleportLoop()
		if not selectedPositionIndex or not savedPositions[selectedPositionIndex] then
			Window:Notify({
	title = "Loop Teleport",
	content = "Select a position from dropdown first!",
	duration = 3,
	icon = getIcon("alert"),
})
			return false
		end
		stopTeleportLoop()
		teleportLoopEnabled = true
		local position = savedPositions[selectedPositionIndex].position
		local tpNext = 0
		teleportLoopConnection = RunService.Heartbeat:Connect(function()
			local now = tick()
			if now < tpNext then return end
			tpNext = now + 0.08 + math.random() * 0.06
			local char, rootPart = getCharParts()
			if not rootPart or not rootPart.Parent then
				stopTeleportLoop()
				return
			end
			local currentRot = rootPart.CFrame - rootPart.CFrame.Position
			local jitter = cfNew((math.random() - 0.5) * 0.08, (math.random() - 0.5) * 0.08, (math.random() - 0.5) * 0.08)
			rootPart.CFrame = cfNew(position) * currentRot + jitter
			rootPart.Velocity = Vector3.new(0, 0, 0)
		end)
		return true
	end
	-- Start freecam mode
	local function startFreecam()
		local char, rootPart, humanoid = getCharParts()
		if not rootPart then
			return false
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return false
		end
		freecamEnabled = true
		originalCameraType = camera.CameraType
		originalCameraSubject = camera.CameraSubject
		-- Anchor character in place
		rootPart.Anchored = true
		rootPart.AssemblyLinearVelocity = v3new()
		rootPart.AssemblyAngularVelocity = v3new()
		-- Create invisible camera subject for freecam
		soulCameraSubject = Instance.new("Part")
		-- Use randomized name for anti-detection
		local soulCameraSubject_v1 = soulCameraSubject
		local _sc2 = _G.getRandomInstanceName and _G.getRandomInstanceName()
		soulCameraSubject_v1.Name = _sc2 or "Part_" .. math.random(10000, 99999)
		soulCameraSubject.Size = v3new(1, 1, 1)
		soulCameraSubject.Transparency = 1
		soulCameraSubject.Anchored = true
		soulCameraSubject.CanCollide = false
		soulCameraSubject.Position = camera.CFrame.Position
		soulCameraSubject.Parent = workspace
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = soulCameraSubject
		soulHoverPosition = soulCameraSubject.Position
		-- Create soul clone (transparent copy of character)
		createSoulModel(soulHoverPosition)
		-- Connect render loop directly
		if flyRenderConn then
			flyRenderConn:Disconnect()
			flyRenderConn = nil
		end
		flyRenderConn = RunService.RenderStepped:Connect(function(dt)
			if not freecamEnabled then
				return
			end
			updateMoveDir()
			updateSoulModel()
			if soulCameraSubject then
				pcall(function()
					if moveDir.Magnitude > idleThreshold then
						soulCameraSubject.CFrame = soulCameraSubject.CFrame + moveDir * dt
						soulHoverPosition = soulCameraSubject.Position
					else
						soulCameraSubject.CFrame = cfNew(soulHoverPosition) * soulCameraSubject.CFrame.Rotation
					end
				end)
			end
		end)
		return true
	end
	-- Stop freecam mode
	local function stopFreecam()
		freecamEnabled = false
		-- Clean up loop connection
		if flyRenderConn then
			flyRenderConn:Disconnect()
			flyRenderConn = nil
		end
		local char, rootPart, humanoid = getCharParts()
		local camera = workspace.CurrentCamera
		if camera then
			local _sc1 = originalCameraType
			camera.CameraType = if originalCameraType then _sc1 else Enum.CameraType.Custom
			camera.CameraSubject = humanoid or originalCameraSubject
		end
		if rootPart then
			rootPart.Anchored = false
		end
		if soulCameraSubject then
			soulCameraSubject:Destroy()
			soulCameraSubject = nil
		end
		if soulModel then
			soulModel:Destroy()
			soulModel = nil
		end
		-- Reset keys
		for k in keysHeld do
			keysHeld[k] = false
		end
		moveDir = v3new()
	end
	-- Refresh dropdown with saved positions
	local function refreshDropdown()
		if TeleportDropdown then
			local names = {}
			for _, p in savedPositions do
				table.insert(names, p.name)
			end
			pcall(function()
				TeleportDropdown:Refresh(names)
			end)
		end
	end
	-- Save current position (saves soul position)
	local function saveCurrentPosition()
		if not freecamEnabled then
			Window:Notify({
	title = "Save Position",
	content = "Enable Freecam first to scout and save positions!",
	duration = 3,
	icon = getIcon("move"),
})
			return
		end
		local pos = soulHoverPosition
		local name = "Pos " .. #savedPositions + 1
		table.insert(savedPositions, { name = name, position = pos })
		Window:Notify({
	title = "Position Saved",
	content = strFormat("%s: (%.0f, %.0f, %.0f)", name, pos.X, pos.Y, pos.Z),
	duration = 3,
	icon = getIcon("save"),
})
		-- Refresh dropdown
		refreshDropdown()
	end
	-- Setup input handlers
	local function setupFlyInput()
		if flyInputBeganConn then
			flyInputBeganConn:Disconnect()
		end
		if flyInputEndedConn then
			flyInputEndedConn:Disconnect()
		end
		-- Mobile thumbstick tracking
		local isMobile = UserInputService.TouchEnabled
		-- Get move direction from mobile thumbstick/controls
		local function getMobileMovement()
			local success, moveVector = pcall(function()
				local _sc1 = LocalPlayer:FindFirstChild("PlayerScripts")
					and LocalPlayer.PlayerScripts:FindFirstChild("PlayerModule")
				local PlayerModule = _sc1
				if _sc1 then
					local ControlModule = require(PlayerModule):GetControls()
					if ControlModule and ControlModule.GetMoveVector then
						return ControlModule:GetMoveVector()
					end
				end
				return v3new()
			end)
			return success and moveVector or v3new()
		end
		-- Update movement direction including mobile input
		updateMoveDir = function()
			local camera = workspace.CurrentCamera
			if not camera then
				moveDir = v3new()
				return
			end
			local forward = camera.CFrame.LookVector
			local right = camera.CFrame.RightVector
			local up = v3new(0, 1, 0)
			local direction = v3new()
			-- Keyboard input
			if keysHeld.W then
				direction = direction + forward
			end
			if keysHeld.S then
				direction = direction - forward
			end
			if keysHeld.A then
				direction = direction - right
			end
			if keysHeld.D then
				direction = direction + right
			end
			if keysHeld.Space then
				direction = direction + up
			end
			if keysHeld.Shift then
				direction = direction - up
			end
			-- Mobile thumbstick input (if no keyboard input)
			if direction.Magnitude < 0.1 and isMobile then
				local mobileMove = getMobileMovement()
				if mobileMove.Magnitude > 0.1 then
					direction = direction + right * mobileMove.X
					direction = direction + forward * -mobileMove.Z
				end
				-- Negative because Z is inverted
			end
			moveDir = if direction.Magnitude > 0.1 then direction.Unit * flySpeed else v3new()
		end
		flyInputBeganConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end
			if not freecamEnabled then
				return
			end
			if input.UserInputType == Enum.UserInputType.Keyboard then
				local key = input.KeyCode
				if key == Enum.KeyCode.W then
					keysHeld.W = true
				elseif key == Enum.KeyCode.A then
					keysHeld.A = true
				elseif key == Enum.KeyCode.S then
					keysHeld.S = true
				elseif key == Enum.KeyCode.D then
					keysHeld.D = true
				elseif key == Enum.KeyCode.Space then
					keysHeld.Space = true
				else
					if key == Enum.KeyCode.LeftShift or key == Enum.KeyCode.LeftControl then
						keysHeld.Shift = true
					end
				end
			end
			-- Mobile: Jump button = go up
			if input.UserInputType == Enum.UserInputType.Touch then end
		end)
		flyInputEndedConn = UserInputService.InputEnded:Connect(function(input)
			if not freecamEnabled then
				return
			end
			if input.UserInputType == Enum.UserInputType.Keyboard then
				local key = input.KeyCode
				if key == Enum.KeyCode.W then
					keysHeld.W = false
				elseif key == Enum.KeyCode.A then
					keysHeld.A = false
				elseif key == Enum.KeyCode.S then
					keysHeld.S = false
				elseif key == Enum.KeyCode.D then
					keysHeld.D = false
				elseif key == Enum.KeyCode.Space then
					keysHeld.Space = false
				else
					if key == Enum.KeyCode.LeftShift or key == Enum.KeyCode.LeftControl then
						keysHeld.Shift = false
					end
				end
			end
		end)
		-- Mobile: Jump request = go up
		if isMobile then
			local jumpConn = UserInputService.JumpRequest:Connect(function()
				if freecamEnabled then
					-- Toggle Space held for 0.3 seconds
					keysHeld.Space = true
					task.delay(0.3, function()
						keysHeld.Space = false
					end)
				end
			end)
			-- Store connection for cleanup
			_G.FreecamMobileConns = _G.FreecamMobileConns or {}
			table.insert(_G.FreecamMobileConns, jumpConn)
		end
	end
	-- Initialize
	setupFlyInput()
	local freecamCharConnection
	local function setupFreecamCharConnection()
		if freecamCharConnection then
			pcall(function()
				freecamCharConnection:Disconnect()
			end)
		end
		freecamCharConnection = LocalPlayer.CharacterAdded:Connect(function()
			if freecamEnabled then
				stopFreecam()
				pcall(function()
					if FreecamToggle then
						FreecamToggle:Set(false)
					end
				end)
			end
			stopTeleportLoop()
			pcall(function()
				if LoopTeleportToggle then
					LoopTeleportToggle:Set(false)
				end
			end)
		end)
	end
	setupFreecamCharConnection()
	-- ===== UI ELEMENTS =====
	-- Freecam Toggle
	FreecamToggle = Tabs.LocalPlayer:CreateToggle({ icon = getIcon("ghost"),
	name = "Freecam Fly",
	description = "Freecam Fly to save positions.",
	value = false,
	flag = "Freecam",
	callback = function(state)
			if state then
				local success = startFreecam()
				if success then
					Window:Notify({
	title = "Freecam",
	content = "Flying.",
	duration = 4,
	icon = getIcon("move"),
})
				else
					Window:Notify({
	title = "Freecam",
	content = "Failed",
	duration = 3,
	icon = getIcon("alert"),
})
					pcall(function()
						FreecamToggle:Set(false)
					end)
				end
			else
				stopFreecam()
				Window:Notify({
	title = "Freecam",
	content = "Freecam disabled",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
})
	Toggles["Freecam"] = FreecamToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.Freecam = FreecamToggle
	-- Fly Speed Slider
	Tabs.LocalPlayer:CreateSlider({ icon = getIcon("zap"),
	name = "Fly Speed",
	description = "Adjust freecam fly speed",
	range = { 10, 200 },
	increment = 0.1,
	value = 25,
	flag = "FreecamFlySpeed",
	callback = function(value)
			flySpeed = value
		end,
})
	-- Save Position Button
	Tabs.LocalPlayer:CreateButton({ icon = getIcon("save"),
	name = "Save Position",
	description = "Save current position. Requires Freecam to be active.",
	callback = function()
			saveCurrentPosition()
		end,
})
	-- Select Position Dropdown (just selects, doesn't teleport)
	TeleportDropdown = Tabs.LocalPlayer:CreateDropdown({ icon = getIcon("pvp"),
	name = "Select Position",
	description = "Select a saved position for Loop Teleport",
	options = {},
	multiSelect = false,
	flag = "SelectPosition",
	callback = function(selected)
			if not selected or type(selected) ~= "string" or selected == "" then
				selectedPositionIndex = nil
				return
			end
			for i, posData in savedPositions do
				if posData.name == selected then
					selectedPositionIndex = i
					Window:Notify({
	title = "Selected",
	content = posData.name .. " selected for teleport",
	duration = 2,
	icon = getIcon("check"),
})
					break
				end
			end
		end,
})
	-- Loop Teleport Toggle
	LoopTeleportToggle = Tabs.LocalPlayer:CreateToggle({ icon = getIcon("move"),
	name = "Loop Teleport",
	description = "Continuously teleport to selected position",
	value = false,
	flag = "LoopTeleport",
	callback = function(state)
			if state then
				-- Exit freecam if active
				if freecamEnabled then
					stopFreecam()
					pcall(function()
						FreecamToggle:Set(false)
					end)
				end
				local success = startTeleportLoop()
				if success then
					Window:Notify({
	title = "Loop Teleport",
	content = "Looping to " .. savedPositions[selectedPositionIndex].name,
	duration = 3,
	icon = getIcon("move"),
})
				else
					pcall(function()
						LoopTeleportToggle:Set(false)
					end)
				end
			else
				stopTeleportLoop()
				Window:Notify({
	title = "Loop Teleport",
	content = "Loop stopped",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
})
	Toggles["LoopTeleport"] = LoopTeleportToggle
	_G.KatchiToggleElements.LoopTeleport = LoopTeleportToggle
	-- Clear Saved Positions Button
	Tabs.LocalPlayer:CreateButton({ icon = getIcon("save"),
	name = "Clear All Saved Positions",
	description = "Delete all saved teleport positions",
	callback = function()
			stopTeleportLoop()
			pcall(function()
				LoopTeleportToggle:Set(false)
			end)
			savedPositions = {}
			selectedPositionIndex = nil
			-- Clear dropdown
			refreshDropdown()
			Window:Notify({
	title = "Cleared",
	content = "All saved positions deleted",
	duration = 2,
	icon = getIcon("save"),
})
		end,
})
	-- ===== PROTECTION TAB — Self (Server Modifiers) =====
	local LP_SelfSection = (function() Tabs.Protection:CreateSection({ icon = getIcon("shield"), name = "Self Protection" }); return Tabs.Protection end)();
	-- === Server Modifiers ===
	noFallDamageEnabled = false
	-- Global for keybind access
	noFallDamageThread = nil
	-- Global for keybind access
	function noFallDamageLoop()
		-- Global for keybind access
		while noFallDamageEnabled do
			task.wait(1)
			local _sc1 = LocalPlayer and LocalPlayer.Character
			local char = _sc1
			if not _sc1 then
				continue
			end
			-- Guts & BlackPowder style "Health" instance with ForceSelfDamage
			local health = char:FindFirstChild("Health")
			if not health then
				continue
			end
			local forceSelfDamage = health:FindFirstChild("ForceSelfDamage")
			if not forceSelfDamage then
				continue
			end
			-- Send 0 damage repeatedly to neutralize fall damage
			pcall(function()
				forceSelfDamage:FireServer(0)
			end)
		end
	end
	local NoFallDamageToggle = Tabs.Protection:CreateToggle({ icon = getIcon("combat"),
	name = "No Fall Damage",
	description = "Removes fall damage",
	value = false,
	flag = "NoFallDamage",
	callback = function(state)
			noFallDamageEnabled = state
			if state then
				-- (Re)start the loop
				if noFallDamageThread then
					pcall(task.cancel, noFallDamageThread)
				end
				noFallDamageThread = task.spawn(noFallDamageLoop)
				Window:Notify({
	title = "Server Modifiers",
	content = "No Fall Damage enabled.",
	duration = 2,
	icon = getIcon("alert"),
})
			else
				-- Stop the loop
				if noFallDamageThread then
					pcall(task.cancel, noFallDamageThread)
					noFallDamageThread = nil
				end
				Window:Notify({
	title = "Server Modifiers",
	content = "No Fall Damage disabled.",
	duration = 2,
	icon = getIcon("alert"),
})
			end
		end,
})
	Toggles["NoFallDamage"] = NoFallDamageToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.NoFallDamage = NoFallDamageToggle
	-- ANTI BREAK LEGS (improved)
	local _abl_enabled = false
	-- master flag
	local _abl_renderConn
	-- RenderStepped connection
	local _abl_charConn
	-- CharacterAdded re-attach
	local ANTI_BREAK_LEGS_FALL_SPEED = -18
	-- Cached per-character state (rebuilt on each respawn)
	local _abl_hum, _abl_root, _abl_brokenLegs
	-- ObjectValue / BoolValue in UserStates
	local _abl_userStates
	-- Find and cache relevant instances for the current character
	local function _abl_rebuildCache(char)
		_abl_hum = char and char:FindFirstChildOfClass("Humanoid")
		_abl_root = char and char:FindFirstChild("HumanoidRootPart")
		_abl_userStates = LocalPlayer:FindFirstChild("UserStates")
		_abl_brokenLegs = _abl_userStates and _abl_userStates:FindFirstChild("BrokenLegs")
		-- Also try workspace.Players folder
		if not _abl_brokenLegs then
			local wsP = Workspace:FindFirstChild("Players")
			local _sc4 = wsP and wsP:FindFirstChild(LocalPlayer.Name)
			local pFolder = _sc4
			local _sc5 = _sc4 and pFolder:FindFirstChild("UserStates")
			local us2 = _sc5
			_abl_brokenLegs = _sc5 and us2:FindFirstChild("BrokenLegs")
		end
	end
	-- Cache refresh timer (avoids FindFirstChild every single frame)
	local _abl_cacheTimer = 0
	local CACHE_REFRESH_INTERVAL = 3
	-- seconds
	local function _abl_startConn()
		if _abl_renderConn then
			return
		end
		_abl_rebuildCache(LocalPlayer.Character)
		_abl_renderConn = RunService.RenderStepped:Connect(function()
			if not _abl_enabled then
				return
			end
			-- Periodically refresh cache in case values got re-created after map change
			local now = time()
			if now - _abl_cacheTimer >= CACHE_REFRESH_INTERVAL then
				_abl_cacheTimer = now
				_abl_rebuildCache(LocalPlayer.Character)
			end
			local hum = _abl_hum
			local root = _abl_root
			if not hum or not hum.Parent then
				return
			end
			if not root or not root.Parent then
				return
			end
			-- 1. Clear broken-legs flag (write only when true to avoid spam)
			local bl = _abl_brokenLegs
			if bl and bl.Value ~= false then
				pcall(function()
					bl.Value = false
				end)
			end
			local floorMat = hum.FloorMaterial
			if floorMat == Enum.Material.Air and root.AssemblyLinearVelocity.Y < ANTI_BREAK_LEGS_FALL_SPEED then
				pcall(function()
					hum:ChangeState(Enum.HumanoidStateType.Climbing)
				end)
			end
			if floorMat ~= Enum.Material.Air and root.AssemblyLinearVelocity.Y < ANTI_BREAK_LEGS_FALL_SPEED * 0.6 then
				pcall(function()
					hum:ChangeState(Enum.HumanoidStateType.GettingUp)
				end)
			end
		end)
	end
	local function _abl_stopConn()
		if _abl_renderConn then
			pcall(function()
				_abl_renderConn:Disconnect()
			end)
			_abl_renderConn = nil
		end
	end
	local function _abl_setupCharConn()
		if _abl_charConn then
			pcall(function()
				_abl_charConn:Disconnect()
			end)
		end
		_abl_charConn = LocalPlayer.CharacterAdded:Connect(function(newChar)
			_abl_hum = nil
			_abl_root = nil
			_abl_brokenLegs = nil
			_abl_userStates = nil
			_abl_cacheTimer = 0
			if _abl_enabled then
				task.wait(0.5)
				-- wait for UserStates to replicate
				_abl_rebuildCache(newChar)
			end
		end)
	end
	_abl_setupCharConn()
	local AntiBreakLegsToggle = Tabs.Protection:CreateToggle({ icon = getIcon("shield"),
	name = "Anti Break Legs",
	description = "Prevents broken legs on hard landings.",
	value = false,
	flag = "AntiBreakLegs",
	callback = function(state)
			_abl_enabled = state
			_G.AntiBreakLegsEnabled = state
			if state then
				_abl_startConn()
				Window:Notify({
	title = "Server Modifiers",
	content = "Anti Break Legs enabled.",
	duration = 2,
	icon = getIcon("alert"),
})
			else
				_abl_stopConn()
				Window:Notify({
	title = "Server Modifiers",
	content = "Anti Break Legs disabled.",
	duration = 2,
	icon = getIcon("alert"),
})
			end
		end,
})
	Toggles["AntiBreakLegs"] = AntiBreakLegsToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.AntiBreakLegs = AntiBreakLegsToggle
	-- expose for the Local Player tab shortcut
	_G.Katchi_AntiBreakLegsToggle = AntiBreakLegsToggle
	function _G.Katchi_AntiBreakLegsEnabled()
		return _abl_enabled
	end
	-- ------------------------------------------------------------
	-- ------------------------------------------------------------
	local LP_MiscSection = (function() Tabs.LocalPlayer:CreateSection({ icon = getIcon("player"), name = "Player Utilities" }); return Tabs.LocalPlayer end)();
	-- === Hotbar Always Visible + Force Equip (tool inventory bar) ===
	-- Game files: PlayerScripts.PlayerModule.BackpackModule drives
	-- PlayerGui.BackpackGui.Backpack.Hotbar (slots 1-0, e.g. Musket/Sabre).
	-- The server hides the bar via the LocalPlayer "GuiEnabled" attribute
	-- (Arrow/Hotbar.Visible = GuiEnabled) and blocks number-key/click equip
	-- while the character carries "NoEquip"/"NoTool" tags
	-- (BackpackModule:147-150, BackpackGui:792-796).
	-- This forces the bar visible and strips both tags every heartbeat (the
	-- server re-adds them), so tools equip at any time.
	-- _G.KatchiForceEquip(name) equips a backpack tool directly.
	local invA = { visible = false, charConn = nil, attrConn = nil, hbConn = nil, propConns = {}, loopToken = 0,
		saved = nil, applying = false, bmMod = nil, origToggle = nil
	}
	-- Forward declare: the re-hide hooks below call Apply, so it must resolve
	-- to this local (never a nil global).
	local invAlwaysApply
	local function invHotbarUI()
		if not LocalPlayer then
			return nil
		end
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local _sc1 = pg and pg:FindFirstChild("BackpackGui")
		local bg = _sc1
		local _sc2 = _sc1 and bg:FindFirstChild("Backpack")
		local bp = _sc2
		if not bg or not _sc2 then
			return nil
		end
		return { gui = bg, pack = bp, hot = bp:FindFirstChild("Hotbar"), arrow = bp:FindFirstChild("Arrow") }
	end
	local function invStripTags()
		pcall(function()
			local c = LocalPlayer.Character
			if c then
				if c:HasTag("NoEquip") then
					CollectionService:RemoveTag(c, "NoEquip")
				end
				if c:HasTag("NoTool") then
					CollectionService:RemoveTag(c, "NoTool")
				end
			end
		end)
	end
	_G.KatchiForceEquip = _G.KatchiForceEquip or function(name)
		invStripTags()
		local bp = LocalPlayer:FindFirstChild("Backpack")
		local ch = LocalPlayer.Character
		local _sc1 = ch and ch:FindFirstChildOfClass("Humanoid")
		local hum = _sc1
		if not bp or not _sc1 then
			return false
		end
		local tool = bp:FindFirstChild(name)
		if tool and tool:IsA("Tool") then
			hum:EquipTool(tool)
			return true
		end
		return false
	end
	-- PieceControlManager (pushing cannon, ladders, ropes, objectives...) hides the
	-- whole backpack via BackpackModule.Toggle(false). Swallow hide requests
	-- while enabled so the bar survives stun/pin/push/objective states.
	local function invHookModule()
		if invA.origToggle ~= nil then
			return
		end
		pcall(function()
			local bm = require(LocalPlayer.PlayerScripts.PlayerModule.BackpackModule)
			if type(bm) == "table" and type(bm.Toggle) == "function" then
				invA.bmMod = bm
				invA.origToggle = bm.Toggle
				function bm.Toggle(p1, p2)
					if invA.visible and p1 == false then
						return
					end
					return invA.origToggle(p1, p2)
				end
			end
		end)
	end
	local function invUnhookModule()
		pcall(function()
			if invA.bmMod and invA.origToggle then
				invA.bmMod.Toggle = invA.origToggle
			end
		end)
		invA.bmMod, invA.origToggle = nil, nil
	end
	local function invAlwaysClearProps()
		if invA.attrConn then
			pcall(function()
				invA.attrConn:Disconnect()
			end)
			invA.attrConn = nil
		end
		for i = 1, #invA.propConns do
			pcall(function()
				invA.propConns[i]:Disconnect()
			end)
			invA.propConns[i] = nil
		end
	end
	local function invAlwaysHook()
		invAlwaysClearProps()
		-- Re-show the instant the server hides the bar (menu/dead states).
		pcall(function()
			local u = invHotbarUI()
			if not u then
				return
			end
			if u.hot then
				invA.propConns[#invA.propConns + 1] = u.hot:GetPropertyChangedSignal("Visible"):Connect(function()
					if invA.visible and not invA.applying then
						invAlwaysApply()
					end
				end)
			end
			if u.pack then
				invA.propConns[#invA.propConns + 1] = u.pack:GetPropertyChangedSignal("Visible"):Connect(function()
					if invA.visible and not invA.applying then
						invAlwaysApply()
					end
				end)
			end
			invA.propConns[#invA.propConns + 1] = u.gui:GetPropertyChangedSignal("Enabled"):Connect(function()
				if invA.visible and not invA.applying then
					invAlwaysApply()
				end
			end)
		end)
		pcall(function()
			invA.attrConn = LocalPlayer:GetAttributeChangedSignal("GuiEnabled"):Connect(function()
				if invA.visible and not invA.applying then
					invAlwaysApply()
				end
			end)
		end)
	end
	invAlwaysApply = function()
		if not invA.visible or invA.applying then
			return
		end
		invA.applying = true
		pcall(function()
			invStripTags()
			-- Drive the game's own listeners: GuiEnabled shows Arrow/Hotbar.
			if LocalPlayer:GetAttribute("GuiEnabled") ~= true then
				LocalPlayer:SetAttribute("GuiEnabled", true)
			end
			local u = invHotbarUI()
			if not u then
				return
			end
			if not invA.saved then
				invA.saved = { gui = u.gui.Enabled, pack = u.pack.Visible, hot = u.hot and u.hot.Visible,
					arrow = u.arrow and u.arrow.Visible
				}
				invAlwaysHook()
				invHookModule()
			end
			if not u.gui.Enabled then
				u.gui.Enabled = true
			end
			if not u.pack.Visible then
				u.pack.Visible = true
			end
			if u.hot and not u.hot.Visible then
				u.hot.Visible = true
			end
			if u.arrow and not u.arrow.Visible then
				u.arrow.Visible = true
			end
		end)
		invA.applying = false
	end
	local function invAlwaysRestore()
		invAlwaysClearProps()
		invUnhookModule()
		if invA.hbConn then
			pcall(function()
				invA.hbConn:Disconnect()
			end)
			invA.hbConn = nil
		end
		local s = invA.saved
		invA.saved = nil
		if s then
			pcall(function()
				local u = invHotbarUI()
				if not u then
					return
				end
				u.gui.Enabled = s.gui
				u.pack.Visible = s.pack
				if u.hot and s.hot ~= nil then
					u.hot.Visible = s.hot
				end
				if u.arrow and s.arrow ~= nil then
					u.arrow.Visible = s.arrow
				end
			end)
		end
	end
	local function invAlwaysStart()
		if not invA.charConn then
			invA.charConn = LocalPlayer.CharacterAdded:Connect(function()
				-- Backpack rebuilds on spawn; keep saved visibility, re-assert.
				invAlwaysClearProps()
				invA.saved = nil
				task.wait(0.5)
				if invA.visible then
					invAlwaysApply()
				end
			end)
		end
		if not invA.hbConn then
			-- Server re-adds NoEquip/NoTool and flips GuiEnabled; win every frame.
			invA.hbConn = RunService.Heartbeat:Connect(function()
				if invA.visible then
					invAlwaysApply()
				end
			end)
		end
		invA.loopToken = invA.loopToken + 1
		local myToken = invA.loopToken
		task.spawn(function()
			while invA.visible and myToken == invA.loopToken do
				invAlwaysApply()
				task.wait(0.5)
			end
		end)
		invAlwaysApply()
	end
	local function invAlwaysStop()
		if invA.charConn then
			pcall(function()
				invA.charConn:Disconnect()
			end)
			invA.charConn = nil
		end
		if invA.hbConn then
			pcall(function()
				invA.hbConn:Disconnect()
			end)
			invA.hbConn = nil
		end
		invA.loopToken = invA.loopToken + 1
		invAlwaysRestore()
	end
	local InventoryAlwaysToggle = Tabs.LocalPlayer:CreateToggle({ icon = getIcon("settings"),
	name = "Inventory Always Visible",
	description = "Keeps the custom inventory UI up and lets you equip items (force equip).",
	value = false,
	flag = "InventoryAlwaysVisible",
	callback = function(state)
			invA.visible = state
			if state then
				invAlwaysStart()
			else
				invAlwaysStop()
			end
		end,
})
	Toggles["InventoryAlwaysVisible"] = InventoryAlwaysToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.InventoryAlwaysVisible = InventoryAlwaysToggle
end
-- ===== PROTECTION TAB — Zombie (Anti Grab) =====
do
	local LP_ZombieSection = (function() Tabs.Protection:CreateSection({ icon = getIcon("shield"), name = "Zombie Defense" }); return Tabs.Protection end)();
	-- ------------------------------------------------------------
	-- ------------------------------------------------------------
	local _antiGrabEnabled = false
	local _antiGrabConn
	local function _antiGrab_tick()
		if not _antiGrabEnabled then
			return
		end
		local char = LocalPlayer.Character
		if not char then
			return
		end
		local humanoid = char:FindFirstChild("Humanoid")
		if humanoid then
			pcall(function()
				humanoid:Move(v3new(0, 100000, 0))
			end)
		end
	end
	local function _antiGrab_start()
		if not _antiGrabConn then
			_antiGrabConn = RunService.Heartbeat:Connect(_antiGrab_tick)
		end
	end
	local function _antiGrab_stop()
		if _antiGrabConn then
			pcall(function()
				_antiGrabConn:Disconnect()
			end)
			_antiGrabConn = nil
		end
	end
	Tabs.Protection:CreateDivider({ text = "Grab Protection", icon = getIcon("alert") })
	Tabs.Protection:CreateToggle({ icon = getIcon("shield"),
	name = "Anti Grab",
	description = "Prevents shamblers from grabbing you by forcing them to scratch you.",
	value = false,
	flag = "AntiGrab",
	callback = function(state)
			_antiGrabEnabled = state
			if state then
				_antiGrab_start()
				Window:Notify({
	title = "Anti Grab",
	content = "Anti Grab enabled -- zombies can't hold you.",
	duration = 3,
	icon = getIcon("alert"),
})
			else
				_antiGrab_stop()
				Window:Notify({
	title = "Anti Grab",
	content = "Anti Grab disabled.",
	duration = 2,
	icon = getIcon("alert"),
})
			end
		end,
})

end
-- end Local Player tab block
-- // Classes Tab (Musician, Medic, Sapper, Chaplain)
do
	local ClassesTab = Tabs.Classes
	-- Musician scope (split to stay under 200 local registers)
	-- ===== CLASSES TAB — Musician (Auto Fife) =====
	local MusicianGroup = (function() Tabs.Classes:CreateSection({ icon = getIcon("music"), name = "Musician" }); return Tabs.Classes end)();
	-- start OFF by default; toggle controls everything
	local AutoInstrumentEnabled = false
	local autoplay = false
	local playInterval = 2
	-- re-issue Play often so the song never dies between loops
	local accuracyInterval = 0.5
	-- ping UpdateAccuracy fast enough that the buff never decays
	-- change this or wire a dropdown
	-- state & caches
	local guiCache = { fife = nil, drum = nil, bagpipe = nil }
	local heartbeatConn
	local currentSong = "La Marseillaise"
	local function safeDisconnect(conn)
		if conn and typeof(conn) == "RBXScriptConnection" then
			pcall(function()
				conn:Disconnect()
			end)
		end
	end
	local function instrumentTools()
		local _sc1 = LocalPlayer and LocalPlayer.Character
		local char = _sc1
		if not _sc1 then
			return {}
		end
		local list = {}
		for _, tool in char:GetChildren() do
			if tool:IsA("Tool") then
				local _sc3_s1 = tool.Name:find("Fife") or tool.Name:find("Drum")
				if _sc3_s1 or tool.Name:find("Bagpipe") then
					table.insert(list, tool)
				end
			end
		end
		return list
	end
	local function tintInstrumentGui(enabled)
		local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
		if not pg then
			return
		end
		local function handleGui(name, cacheKey)
			if enabled and guiCache[cacheKey] then
				return
			end
			local _sc3 = pg:FindFirstChild(name)
				or ReplicatedStorage:FindFirstChild("Modules")
				and ReplicatedStorage.Modules:FindFirstChild("Weapons")
				and ReplicatedStorage.Modules.Weapons:FindFirstChild(name:gsub("Gui", ""))
				and ReplicatedStorage.Modules.Weapons[name:gsub("Gui", "")]:FindFirstChild(name)
			local gui = _sc3
			if not _sc3 then
				return
			end
			local root = gui:FindFirstChild("Root")
			if not root then
				return
			end
			local bg = root:FindFirstChild("BG")
			if not bg then
				return
			end
			if enabled then
				if not guiCache[cacheKey] then
					guiCache[cacheKey] = { bg.BackgroundColor3, bg.BackgroundTransparency }
				end
				bg.BackgroundColor3 = c3rgb(255, 255, 255)
				bg.BackgroundTransparency = 0
			elseif guiCache[cacheKey] then
				bg.BackgroundColor3 = guiCache[cacheKey][1]
				bg.BackgroundTransparency = guiCache[cacheKey][2]
			end
		end
		handleGui("FifeGui", "fife")
		handleGui("DrumGui", "drum")
		handleGui("BagpipesGui", "bagpipe")
	end
	local function fireUpdateAccuracy()
		if not autoplay then
			return
		end
		local tools = instrumentTools()
		for _, tool in tools do
			local remote = tool:FindFirstChild("RemoteEvent") or tool:FindFirstChild("Remote")
			if remote then
				pcall(function()
					remote:FireServer("UpdateAccuracy", 100)
				end)
			end
		end
	end
	local function firePlay()
		if not autoplay then
			return
		end
		local tools = instrumentTools()
		for _, tool in tools do
			local remote = tool:FindFirstChild("RemoteEvent") or tool:FindFirstChild("Remote")
			if not remote then
				continue
			end
			local model = tool:FindFirstChild("Model")
			local _sc2 = model and model:FindFirstChild("Handle")
			local handle = _sc2
			local _sc3 = _sc2 and handle:FindFirstChild("SoundSource")
			local soundSource = _sc3
			if not _sc3 or not soundSource.IsPlaying then
				pcall(function()
					remote:FireServer("Play", currentSong)
				end)
			end
		end
	end
	-- single heartbeat loop (no spawn/wait spam)
	local function startAutoplayHeartbeat()
		if heartbeatConn then
			return
		end
		local playTimer = 0
		local accuracyTimer = 0
		local tintTimer = 0
		heartbeatConn = RunService.Heartbeat:Connect(function(dt)
			if not autoplay then
				return
			end
			playTimer = playTimer - dt
			accuracyTimer = accuracyTimer - dt
			tintTimer = tintTimer - dt
			if playTimer <= 0 then
				playTimer = playInterval
				firePlay()
			end
			if accuracyTimer <= 0 then
				accuracyTimer = accuracyInterval
				fireUpdateAccuracy()
			end
			if tintTimer <= 0 then
				tintTimer = 0.5
				tintInstrumentGui(true)
			end
		end)
	end
	local function stopAutoplayHeartbeat()
		safeDisconnect(heartbeatConn)
		heartbeatConn = nil
	end
	local function startAutoplay()
		if autoplay then
			return
		end
		autoplay = true
		AutoInstrumentEnabled = true
		tintInstrumentGui(true)
		startAutoplayHeartbeat()
	end
	local function stopAutoplay()
		if not autoplay then
			return
		end
		autoplay = false
		AutoInstrumentEnabled = false
		tintInstrumentGui(false)
		stopAutoplayHeartbeat()
	end
	-- song picker helper: call this from your UI when player picks a song
	local function setAutoInstrument(state)
		if state then
			startAutoplay()
		else
			stopAutoplay()
		end
	end
	Tabs.Classes:CreateToggle({ icon = getIcon("disc"),
	name = "Auto Play Fife/Drum/Bagpipe",
	description = "Automatically plays instruments.",
	value = AutoInstrumentEnabled,
	flag = "AutoInstrument",
	callback = function(state)
			setAutoInstrument(state)
			Window:Notify({
	title = "Gun Modifiers",
	content = state and "Auto instrument ON" or "Auto instrument OFF",
	duration = 2,
	icon = state and "music-2" or "x",
})
		end,
})
	-- end Musician scope
	-- Medic scope (split to stay under 200 local registers)
	-- ===== CLASSES TAB — Medic (Auto Heal) =====
	local MedicGroup = (function() Tabs.Classes:CreateSection({ icon = getIcon("heart"), name = "Medic" }); return Tabs.Classes end)();
	local AutoRequestHealEnabled = false
	local HealRange = 10
	local HealCooldown = 3
	local HealThreshold = 25
	-- Use weak keys so entries for players who left are garbage collected
	local HealData = setmetatable({}, { __mode = "k" })
	local HealNotify = setmetatable({}, { __mode = "k" })
	local function RequestHeal(player, humanoid)
		if not player or not humanoid then
			return
		end
		if humanoid.Health > humanoid.MaxHealth * (HealThreshold / 100) then
			return
		end
		if time() - (HealData[player] or 0) < HealCooldown then
			return
		end
		HealData[player] = time()
		local localChar = LocalPlayer.Character
		if not localChar then
			return
		end
		local localHRP = localChar:FindFirstChild("HumanoidRootPart")
		if not localHRP then
			return
		end
		local targetParent = humanoid.Parent
		if not targetParent then
			return
		end
		local _sc1_s1 = targetParent:FindFirstChild("HumanoidRootPart") or targetParent:FindFirstChild("Torso")
		local targetHRP = _sc1_s1
		if not _sc1_s1 then
			return
		end
		if (localHRP.Position - targetHRP.Position).Magnitude > HealRange then
			return
		end
		local medSupplies = localChar:FindFirstChild("Medical Supplies")
		if not medSupplies then
			return
		end
		local remote = medSupplies:FindFirstChild("RemoteEvent")
		if not remote then
			return
		end
		pcall(function()
			remote:FireServer("SendRequest", humanoid)
			if time() - (HealNotify[player] or 0) >= HealCooldown then
				HealNotify[player] = time()
				Window:Notify({
	title = "Auto Heal",
	content = "Requested heal for " .. player.Name,
	duration = 2,
	icon = getIcon("heart"),
})
			end
		end)
	end
	local autoHealLoopRunning = false
	local autoHealLoopThread
	local function stopAutoHealLoop()
		autoHealLoopRunning = false
		if autoHealLoopThread then
			pcall(function()
				task.cancel(autoHealLoopThread)
			end)
			autoHealLoopThread = nil
		end
	end
	_G.KatchiStopAutoHealLoop = stopAutoHealLoop
	local function startAutoHealLoop()
		if autoHealLoopThread then
			return
		end
		autoHealLoopRunning = true
		autoHealLoopThread = task.spawn(function()
			while autoHealLoopRunning and AutoRequestHealEnabled do
				-- PERF FIX: Increased from 0.35s to 0.7s - heal requests don't need sub-second polling
				task.wait(0.7)
				for _, player in Players:GetPlayers() do
					if player ~= LocalPlayer and player.Character then
						local humanoid = player.Character:FindFirstChildWhichIsA("Humanoid")
						if humanoid and humanoid.Health <= humanoid.MaxHealth * (HealThreshold / 100) then
							pcall(function()
								RequestHeal(player, humanoid)
							end)
						end
					end
				end
			end
			autoHealLoopThread = nil
		end)
	end
	Tabs.Classes:CreateToggle({ icon = getIcon("shield"),
	name = "Auto Request Heal Dying Players",
	description = "Automatically requests heal for players with low health when nearby",
	value = false,
	flag = "AutoRequestHeal",
	callback = function(state)
			AutoRequestHealEnabled = state
			if state then
				startAutoHealLoop()
			else
				stopAutoHealLoop()
			end
			Window:Notify({
	title = "Auto Heal",
	content = state and "Auto Request Heal Enabled" or "Auto Request Heal Disabled",
	duration = 2,
	icon = state and "heart" or "x",
})
		end,
})
	Tabs.Classes:CreateSlider({ icon = getIcon("heart"),
	name = "Heal Threshold (%)",
	description = "Health percentage threshold for auto heal",
	range = { 1, 100 },
	increment = 0.1,
	value = HealThreshold or 25,
	suffix = "%",
	flag = "HealThreshold",
	callback = function(val)
			HealThreshold = val
		end,
})
	-- Auto Pick Up Supplies feature
	local AutoPickUpSuppliesEnabled = false
	-- Cache for supply prompts to avoid searching all descendants every frame
	local cachedSupplyPrompts = {}
	local lastPromptCacheTime = 0
	local PROMPT_CACHE_DURATION = 60
	local function _doScanSupplyPrompts()
		cachedSupplyPrompts = {}
		local searchLocations = { Workspace:FindFirstChild("Supplies"), Workspace:FindFirstChild("SupplyBoxes"),
			Workspace:FindFirstChild("Interactables"), Workspace:FindFirstChild("Map")
		}
		local function searchIn(container)
			if not container then
				return
			end
			for _, obj in container:GetDescendants() do
				if obj:IsA("ProximityPrompt") then
					local name = obj.Name:lower()
					local _sc1_s1 = name:find("replenish") or name:find("supply")
					if _sc1_s1 or obj.Name == "ReplenishPrompt" then
						table.insert(cachedSupplyPrompts, obj)
					end
				end
			end
		end
		for _, loc in searchLocations do
			searchIn(loc)
		end
		-- Workspace fallback only if named folders didn't find anything
		if #cachedSupplyPrompts == 0 then
			for _, obj in Workspace:GetDescendants() do
				if obj:IsA("ProximityPrompt") then
					local name = obj.Name:lower()
					local _sc1_s1 = name:find("replenish") or name:find("supply")
					if _sc1_s1 or obj.Name == "ReplenishPrompt" then
						table.insert(cachedSupplyPrompts, obj)
					end
				end
			end
		end
	end
	local function RefreshPromptCache()
		local now = time()
		-- FIX: Skip expensive rescan if cache is fresh
		if now - lastPromptCacheTime < PROMPT_CACHE_DURATION then
			-- Validate existing cache: if any entry is gone, force a rescan now
			local allValid = true
			for _, p in cachedSupplyPrompts do
				if not p or not p.Parent then
					allValid = false
					break
				end
			end
			if allValid then
				return
			end
		end
		lastPromptCacheTime = now
		_doScanSupplyPrompts()
	end
	local function FireReplenishPrompt()
		local char = LocalPlayer.Character
		local _sc1 = char and char:FindFirstChild("HumanoidRootPart")
		local hrp = _sc1
		if not _sc1 then
			return
		end
		-- Refresh cache periodically
		RefreshPromptCache()
		-- Find the CLOSEST replenish/supply prompt to the player from cache
		local bestPrompt
		local bestDist = 8
		-- max search range in studs
		for _, prompt in cachedSupplyPrompts do
			if not (prompt and prompt.Parent) then
				continue
			end
			local parent = prompt.Parent
			local part
			if parent and parent:IsA("BasePart") then
				part = parent
			elseif parent and parent:IsA("Model") then
				local _sc4_s1 = parent:FindFirstChild("HumanoidRootPart") or parent.PrimaryPart
				part = _sc4_s1 or parent:FindFirstChildWhichIsA("BasePart")
			elseif parent then
				part = parent:FindFirstAncestorWhichIsA("BasePart") or parent:FindFirstChildWhichIsA("BasePart")
			end
			if part then
				local dist = (hrp.Position - part.Position).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestPrompt = prompt
				end
			end
		end
		-- No prompt found nearby
		if not bestPrompt then
			return
		end
		-- Fire the closest proximity prompt
		pcall(function()
			fireproximityprompt(bestPrompt)
		end)
	end
	-- FIX: Do not keep an idle picker loop alive when the feature is off.
	local autoPickupLoopRunning = false
	local autoPickupLoopThread
	local function stopAutoPickupLoop()
		autoPickupLoopRunning = false
		if autoPickupLoopThread then
			pcall(function()
				task.cancel(autoPickupLoopThread)
			end)
			autoPickupLoopThread = nil
		end
	end
	_G.KatchiStopAutoPickupLoop = stopAutoPickupLoop
	local function startAutoPickupLoop()
		if autoPickupLoopThread then
			return
		end
		autoPickupLoopRunning = true
		autoPickupLoopThread = task.spawn(function()
			while autoPickupLoopRunning and AutoPickUpSuppliesEnabled do
				FireReplenishPrompt()
				task.wait(0.2 + math.random() * 0.12)
			end
			-- Active: check every 0.25s
			autoPickupLoopThread = nil
		end)
	end
	Tabs.Classes:CreateToggle({ icon = getIcon("package"),
	name = "Auto Pick Up Supplies",
	description = "Automatically picks up supplies.",
	value = false,
	flag = "AutoPickUpSupplies",
	callback = function(state)
			AutoPickUpSuppliesEnabled = state
			if state then
				startAutoPickupLoop()
			else
				stopAutoPickupLoop()
			end
			Window:Notify({
	title = "Auto Pick Up Supplies",
	content = state and "Auto Pickup Supplies Enabled" or "Auto Pickup Supplies Disabled",
	duration = 2,
	icon = state and "package" or "x",
})
		end,
})
	-- end Medic scope
	do
		-- Sapper scope (split to stay under 200 local registers)
		-- ===== CLASSES TAB — Sapper (Auto Repair) =====
		local SapperGroup = (function() Tabs.Classes:CreateSection({ icon = getIcon("hammer"), name = "Sapper" }); return Tabs.Classes end)();
		local AutoRepairEnabled = false
		local AutoRepairConn
		local AutoRepairRange = 25
		-- Range to search for buildable structures
		local AutoRepairCooldown = 0.5
		-- OPTIMIZED: 0.5s instead of 0.15s (repairs happen server-side, no need for spam)
		local AutoRepairTargetMode = "None"
		-- OPTIMIZED: Cache hammer remote and folder references
		local cachedHammerRemote
		local cachedHammerRemoteTime = 0
		local HAMMER_CACHE_TTL = 2
		-- Re-check hammer every 2 seconds
		-- OPTIMIZED: Cache buildable folder references (they don't change during gameplay)
		local cachedBuildableFolders
		local cachedBuildableFoldersTime = 0
		local FOLDER_CACHE_TTL = 10
		-- Re-check folders every 10 seconds
		-- Helper: Find hammer remote (cached)
		local function getHammerRemote()
			local now = time()
			if cachedHammerRemote and now - cachedHammerRemoteTime < HAMMER_CACHE_TTL then
				-- Validate cached remote still exists
				if cachedHammerRemote.Parent then
					return cachedHammerRemote
				end
				cachedHammerRemote = nil
			end
			local char = LocalPlayer.Character
			if not char then
				return nil
			end
			-- Method 1: workspace.Players folder (where remotes actually are)
			local wsPlayers = Workspace:FindFirstChild("Players")
			if wsPlayers then
				local playerFolder = wsPlayers:FindFirstChild(LocalPlayer.Name)
				if playerFolder then
					local _sc2_s1 = playerFolder:FindFirstChild("Hammer") or playerFolder:FindFirstChild("Claw Hammer")
					local hammerFolder = _sc2_s1
					if _sc2_s1 then
						local re = hammerFolder:FindFirstChild("RemoteEvent")
						if re then
							cachedHammerRemote = re
							cachedHammerRemoteTime = now
							return re
						end
					end
				end
			end
			-- Method 2: backpack
			local backpack = LocalPlayer:FindFirstChild("Backpack")
			if backpack then
				local _sc2_s1 = backpack:FindFirstChild("Hammer") or backpack:FindFirstChild("Claw Hammer")
				local hammer = _sc2_s1
				if _sc2_s1 then
					local re = hammer:FindFirstChild("RemoteEvent")
					if re then
						cachedHammerRemote = re
						cachedHammerRemoteTime = now
						return re
					end
				end
			end
			-- Method 3: character (equipped)
			local _sc2 = char:FindFirstChild("Hammer")
			_sc2 = _sc2 or char:FindFirstChild("Claw Hammer")
			local hammer = _sc2
			if _sc2 then
				local re = hammer:FindFirstChild("RemoteEvent")
				if re then
					cachedHammerRemote = re
					cachedHammerRemoteTime = now
					return re
				end
			end
			return nil
		end
		-- OPTIMIZED: Get buildable folder references (cached)
		local function getBuildableFolders()
			local now = time()
			if cachedBuildableFolders and now - cachedBuildableFoldersTime < FOLDER_CACHE_TTL then
				return cachedBuildableFolders
			end
			local folders = {}
			local folderNames = { "Buildables", "Stakes", "Barricades", "Structures", "Buildings" }
			for _, name in folderNames do
				local folder = Workspace:FindFirstChild(name)
				if folder then
					folders[#folders + 1] = folder
				end
			end
			-- Check map-specific folders (Berezina, etc.) - only Modes sub-folders
			for _, mapFolder in Workspace:GetChildren() do
				if mapFolder:IsA("Folder") or mapFolder:IsA("Model") then
					local modes = mapFolder:FindFirstChild("Modes")
					if modes then
						folders[#folders + 1] = modes
					end
				end
			end
			cachedBuildableFolders = folders
			cachedBuildableFoldersTime = now
			return folders
		end
		local _richBuildBuf = {}
		-- reused result buffer
		local _richBuildSeen = {}
		-- reused dedup table
		local _richBuildCount = 0
		local MAX_RICH_BUILDABLES = 32
		-- Cap results to prevent excessive sorting
		local function getRichBuildables()
			local char = LocalPlayer.Character
			if not char then
				return _richBuildBuf, 0
			end
			local root = char:FindFirstChild("HumanoidRootPart")
			if not root then
				return _richBuildBuf, 0
			end
			local rootPos = root.Position
			local rangeSq = AutoRepairRange * AutoRepairRange
			-- Reset reusable buffers
			_richBuildCount = 0
			-- Clear seen table (wipe keys)
			for k in _richBuildSeen do
				_richBuildSeen[k] = nil
			end
			local folders = getBuildableFolders()
			-- Inline tryAdd to avoid closure creation
			local function tryAdd(inst)
				if _richBuildCount >= MAX_RICH_BUILDABLES then
					return
				end
				local pos
				if inst:IsA("BasePart") then
					pos = inst.Position
				elseif inst:IsA("Model") then
					local _sc1_s1 = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
					local p = _sc1_s1
					if _sc1_s1 then
						pos = p.Position
					end
				end
				if not pos then
					return
				end
				local dx, dy, dz = pos.X - rootPos.X, pos.Y - rootPos.Y, pos.Z - rootPos.Z
				local distSq = dx * dx + dy * dy + dz * dz
				if distSq > rangeSq then
					return
				end
				local _sc1 = inst:FindFirstChild("BuildingHealth")
				_sc1 = _sc1 or inst:FindFirstChild("ConstructHealth")
				local healthObj = _sc1
				if not _sc1 then
					local h = inst:FindFirstChild("Health")
					if h and h:IsA("NumberValue") then
						healthObj = h
					end
				end
				if not healthObj or _richBuildSeen[healthObj] then
					return
				end
				_richBuildSeen[healthObj] = true
				-- PERF FIX: Direct access instead of pcall (saves closure alloc per health object)
				local cur = healthObj.Value
				if not cur then
					return
				end
				local max = healthObj:GetAttribute("MaxHealth") or healthObj:GetAttribute("Max") or 100
				if max == 0 then
					return
				end
				if cur >= max then
					return
				end
				-- fully repaired, skip
				_richBuildCount = _richBuildCount + 1
				local entry = _richBuildBuf[_richBuildCount]
				if entry then
					-- Reuse existing table entry
					entry.obj = healthObj
					entry.cur = cur
					entry.max = max
					entry.ratio = cur / max
					entry.dist = distSq
				else
					-- First time: create entry (only happens once per slot)
					_richBuildBuf[_richBuildCount] = { obj = healthObj, cur = cur, max = max, ratio = cur / max, dist = distSq }
					-- Store squared dist, only sqrt when needed
				end
			end
			for _, folder in folders do
				if _richBuildCount >= MAX_RICH_BUILDABLES then
					break
				end
				for _, inst in folder:GetChildren() do
					if _richBuildCount >= MAX_RICH_BUILDABLES then
						break
					end
					tryAdd(inst)
					if inst:IsA("Model") or inst:IsA("Folder") then
						for _, sub in inst:GetChildren() do
							if _richBuildCount >= MAX_RICH_BUILDABLES then
								break
							end
							tryAdd(sub)
						end
					end
				end
			end
			-- Clear stale tail entries
			for i = _richBuildCount + 1, #_richBuildBuf do
				_richBuildBuf[i] = nil
			end
			return _richBuildBuf, _richBuildCount
		end
		local function doAutoRepair()
			if AutoRepairTargetMode == "None" then
				return
			end
			local hammerRemote = getHammerRemote()
			if not hammerRemote then
				return
			end
			local buf, count = getRichBuildables()
			if count == 0 then
				return
			end
			local target
			if AutoRepairTargetMode == "Closest" then
				-- Find min by dist (squared)  no sort needed for single best
				local bestDist = buf[1].dist
				target = buf[1].obj
				for i = 2, count do
					if buf[i].dist < bestDist then
						bestDist = buf[i].dist
						target = buf[i].obj
					end
				end
			elseif AutoRepairTargetMode == "LowestHealth" then
				-- Find min by ratio, tie-break by raw HP  no sort needed
				local bestRatio = buf[1].ratio
				local bestCur = buf[1].cur
				target = buf[1].obj
				for i = 2, count do
					local e = buf[i]
					if e.ratio < bestRatio or e.ratio == bestRatio and e.cur < bestCur then
						bestRatio = e.ratio
						bestCur = e.cur
						target = e.obj
					end
				end
			end
			if target then
				pcall(function()
					hammerRemote:FireServer("Repair", target)
				end)
			end
		end
		local autoRepairTicker = 0
		Tabs.Classes:CreateToggle({ icon = getIcon("automation"),
	name = "Auto Repair",
	description = "Auto repair's Buildings",
	value = false,
	flag = "AutoRepair",
	callback = function(state)
				AutoRepairEnabled = state
				if state then
					if AutoRepairConn then
						AutoRepairConn:Disconnect()
					end
					autoRepairTicker = 0
					AutoRepairConn = RunService.Heartbeat:Connect(function(dt)
						if not AutoRepairEnabled then
							return
						end
						autoRepairTicker = autoRepairTicker + (dt or 0)
						if autoRepairTicker < AutoRepairCooldown then
							return
						end
						autoRepairTicker = 0
						doAutoRepair()
					end)
					Window:Notify({
	title = "Auto Repair",
	content = "Auto Repair enabled",
	duration = 2,
	icon = getIcon("hammer"),
})
				else
					if AutoRepairConn then
						AutoRepairConn:Disconnect()
						AutoRepairConn = nil
					end
					Window:Notify({
	title = "Auto Repair",
	content = "Auto Repair disabled",
	duration = 2,
	icon = getIcon("hammer"),
})
				end
			end,
})
		Tabs.Classes:CreateDropdown({ icon = getIcon("hammer"),
	name = "Repair Target Mode",
	description = "Select A Target",
	options = { "Closest Structure", "Lowest Health Structure" },
	multiSelect = false,
	value = nil,
	flag = "AutoRepairMode",
	callback = function(value)
				if value == "Closest Structure" then
					AutoRepairTargetMode = "Closest"
				elseif value == "Lowest Health Structure" then
					AutoRepairTargetMode = "LowestHealth"
				else
					AutoRepairTargetMode = "None"
				end
			end,
})
		-- ===== SHOVE AURA ENGINE — config + loop =====
		-- config
		local ToolNamesPriority = { "Carbine", "Navy Pistol", "Axe", "Pickaxe", "Baguette" }
		local ShoveAuraRange = 12
		local ShoveTargets = 3
		local ShoveAuraCooldown = 0.1
		local ShovePreferEquipped = true
		local AutoParrySapperEnabled = false
		-- Carbine/Navy combo settings
		local ComboStunRange = 15
		local ComboStunMaxTargets = 10
		local ComboStunDelay = 0.1
		ShoveHitboxExpanderEnabled = ShoveHitboxExpanderEnabled or false
		ShoveHitboxExpanderRange = ShoveHitboxExpanderRange or 20
		ShoveHitboxExpanderTargets = ShoveHitboxExpanderTargets or 10
		ShoveHitboxExpanderDelay = ShoveHitboxExpanderDelay or 0.03
		ShoveHitboxAnimConnection = ShoveHitboxAnimConnection or nil
		AutoParrySapperMeleeEnabled = AutoParrySapperMeleeEnabled or false
		ShoveAuraEnabled = false
		-- Global for keybind access
		local function safeWait(t)
			t = tonumber(t) or 0
			if t > 0 then
				task.wait(t)
			end
		end
		local function GetBackpack()
			if not LocalPlayer then
				return nil
			end
			return LocalPlayer:FindFirstChild("Backpack") or LocalPlayer:FindFirstChild("BackPack")
		end
		local function FindToolInstanceByName(toolName)
			if type(toolName) ~= "string" or toolName == "" or not LocalPlayer then
				return nil
			end
			local function findToolIn(container)
				if not container then
					return nil
				end
				local tool = container:FindFirstChild(toolName)
				if tool and tool:IsA("Tool") then
					return tool
				end
				return nil
			end
			local tool = findToolIn(LocalPlayer.Character)
			if tool then
				return tool
			end
			local bp = GetBackpack()
			local tool_s1 = findToolIn(bp)
			if tool_s1 then
				return tool_s1
			end
			local wsPlayers = Workspace:FindFirstChild("Players")
			local tool_s2 = findToolIn(wsPlayers and wsPlayers:FindFirstChild(LocalPlayer.Name))
			if tool_s2 then
				return tool_s2
			end
			return nil
		end
		local function TryEquipToolInstance(tool)
			if not tool or not tool:IsA("Tool") or not LocalPlayer then
				return false
			end
			local toolName = tool.Name
			local function isEquipped(char, candidate)
				if not char then
					return false
				end
				if candidate and candidate.Parent == char then
					return true
				end
				local equipped = char:FindFirstChild(toolName)
				return equipped ~= nil and equipped:IsA("Tool")
			end
			local function waitForEquip(candidate)
				for _ = 1, 8 do
					if isEquipped(LocalPlayer.Character, candidate) then
						return true
					end
					safeWait(0.05)
				end
				return isEquipped(LocalPlayer.Character, candidate)
			end
			local char = LocalPlayer.Character
			if isEquipped(char, tool) then
				return true
			end
			if not char then
				return false
			end
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				local ok = pcall(function()
					humanoid:EquipTool(tool)
				end)
				if ok and waitForEquip(tool) then
					return true
				end
			end
			if LocalPlayer and LocalPlayer.EquipTool then
				local ok = pcall(function()
					LocalPlayer:EquipTool(tool)
				end)
				if ok and waitForEquip(tool) then
					return true
				end
			end
			local ok = pcall(function()
				tool.Parent = char
			end)
			if ok and waitForEquip(tool) then
				return true
			end
			local refreshedTool = FindToolInstanceByName(toolName)
			if refreshedTool and refreshedTool ~= tool and isEquipped(LocalPlayer.Character, refreshedTool) then
				return true
			end
			return false
		end
		local function TryEquipFromBackpack(timeout)
			timeout = mathMax(0, tonumber(timeout) or 0.8)
			if not LocalPlayer then
				return nil
			end
			local start = time()
			local attemptedTools = setmetatable({}, { __mode = "k" })
			while time() - start < timeout do
				local char = LocalPlayer.Character
				local _sc1 = char and char:FindFirstChildOfClass("Humanoid")
				local humanoid = _sc1
				local _sc2 = not char or not _sc1
				_sc2 = _sc2 or humanoid.Health <= 0
				if _sc2 then
					safeWait(0.05)
				else
					for _, name in ToolNamesPriority do
						local equipped = char:FindFirstChild(name)
						if equipped and equipped:IsA("Tool") then
							return name
						end
						local candidate = FindToolInstanceByName(name)
						if candidate and candidate:IsA("Tool") then
							if attemptedTools[candidate] == nil or candidate.Parent ~= attemptedTools[candidate] then
								attemptedTools[candidate] = candidate.Parent
								if TryEquipToolInstance(candidate) then
									safeWait(0.06)
									local equippedAfter = char:FindFirstChild(name)
									if equippedAfter and equippedAfter:IsA("Tool") then
										return name
									end
									local refreshedCandidate = FindToolInstanceByName(name)
									if refreshedCandidate
										and refreshedCandidate:IsA("Tool")
										and refreshedCandidate.Parent == char
									then
										return name
									end
								end
							end
						end
					end
					safeWait(0.06)
				end
			end
			do
				local char = LocalPlayer.Character
				if char then
					for _, name in ToolNamesPriority do
						local equipped = char:FindFirstChild(name)
						if equipped and equipped:IsA("Tool") then
							return name
						end
					end
				end
			end
			return nil
		end
		local RemoteFromToolInstance
		local function GetToolRemoteByName(toolName)
			if type(toolName) ~= "string" or toolName == "" or not LocalPlayer then
				return nil
			end
			local tool = FindToolInstanceByName(toolName)
			local remote = tool and RemoteFromToolInstance(tool) or nil
			if remote and remote:IsA("RemoteEvent") then
				return remote
			end
			local wsPlayers = Workspace:FindFirstChild("Players")
			local _sc3 = wsPlayers and wsPlayers:FindFirstChild(LocalPlayer.Name)
			local folder = _sc3
			local _sc4 = _sc3 and folder:FindFirstChild(toolName)
			local toolFolder = _sc4
			local _sc5 = _sc4 and toolFolder:FindFirstChild("RemoteEvent")
			local fallbackRemote = _sc5
			if _sc5 and fallbackRemote:IsA("RemoteEvent") then
				return fallbackRemote
			end
			return nil
		end
		local function FindNearestAgentParts(pos, maxRange, n)
			if not pos then
				return {}
			end
			n = n or 1
			local results, resultN = queryZombies(pos, maxRange or mathHuge, nil, n)
			local out = {}
			for i = 1, mathMin(n, resultN) do
				out[i] = results[i].root
			end
			return out
		end
		local function GetZombiesInComboRange(originPos, radius, maxTargets)
			if not originPos then
				return {}
			end
			radius = radius or ComboStunRange
			maxTargets = maxTargets or ComboStunMaxTargets
			local results, resultN = queryZombies(originPos, radius, nil, maxTargets)
			local out = {}
			for i = 1, mathMin(maxTargets, resultN) do
				out[i] = { model = results[i].model, part = results[i].root, dist = mathSqrt(results[i].d2) }
			end
			return out
		end
		local function PerformGunStunCombo(remote, originPos)
			if not remote or not originPos then
				return
			end
			local targets = GetZombiesInComboRange(originPos, ComboStunRange, ComboStunMaxTargets)
			for i, entry in targets do
				if entry.model and entry.part then
					pcall(function()
						remote:FireServer("FeedbackStun", entry.model, entry.part.Position)
					end)
					if i < #targets then
						safeWait(ComboStunDelay)
					end
				end
			end
		end
		-- Shove Aura: unchanged aside from using the same robust remote lookup and gun/melee behavior
		RemoteFromToolInstance = function(tool)
			return getToolRemote(tool)
		end
		local function GetBestToolRemoteAndName()
			if not LocalPlayer then
				return nil, nil
			end
			if ShovePreferEquipped and LocalPlayer.Character then
				local equipped = LocalPlayer.Character:FindFirstChildOfClass("Tool")
				if equipped then
					local r = RemoteFromToolInstance(equipped)
					if r then
						return r, equipped.Name
					end
				end
			end
			for _, name in ToolNamesPriority do
				local remote = GetToolRemoteByName(name)
				if remote then
					return remote, name
				end
			end
			return nil, nil
		end
		local function FireShove(remote, agentPart, toolName)
			if not remote then
				return
			end
			local tname = tostring(toolName or ""):lower()
			local char = LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			-- Baguette uses same shove mechanics as melee weapons
			if tname == "carbine" or tname == "navy pistol" then
				pcall(function()
					remote:FireServer("Shove")
				end)
				if hrp then
					PerformGunStunCombo(remote, hrp.Position)
				end
			else
				if not agentPart then
					return
				end
				pcall(function()
					remote:FireServer("FeedbackStun", agentPart.Parent, agentPart.Position)
				end)
				pcall(function()
					remote:FireServer("StopBraceBlock")
				end)
			end
		end
		-- ===== SHARED COORDINATION SYSTEM FOR KILL AURA + SHOVE AURA =====
		-- Shared state (accessible by both systems)
		_G.AuraCoordination = _G.AuraCoordination
			or { lastEquipAttempt = 0, equipCooldown = 0.5, currentEquipOwner = nil, shoveAuraLastFire = 0,
				killAuraLastFire = 0
			}
		-- Minimum time between equip attempts
		-- "KillAura" or "ShoveAura" or nil
		-- Track when Shove Aura last fired
		-- Track when Kill Aura last fired
		-- PERFORMANCE: Cache for Shove Aura remote (prevents expensive lookups every cycle)
		local ShoveAura_cachedRemote, ShoveAura_cachedRemoteName
		local ShoveAura_lastRemoteCheck = 0
		local SHOVE_AURA_REMOTE_CACHE_TIME = 2
		-- Recheck remote every 2 seconds
		local function ShoveAura_getRemote()
			local now = time()
			-- Check if cache is still valid
			if ShoveAura_cachedRemote
				and now - ShoveAura_lastRemoteCheck < SHOVE_AURA_REMOTE_CACHE_TIME
				and ShoveAura_cachedRemote.Parent
			then
				return ShoveAura_cachedRemote, ShoveAura_cachedRemoteName
			end
			-- Try to get remote from currently equipped tool FIRST (no equipping)
			local char = LocalPlayer.Character
			if char then
				local equipped = char:FindFirstChildOfClass("Tool")
				if equipped then
					local r = RemoteFromToolInstance(equipped)
					if r then
						ShoveAura_cachedRemote = r
						ShoveAura_cachedRemoteName = equipped.Name
						ShoveAura_lastRemoteCheck = now
						return r, equipped.Name
					end
				end
			end
			-- If Kill Aura is enabled, DON'T try to equip - let Kill Aura handle tools
			if KillAuraEnabled and KillAura_AutoEquipMelee then
				-- Just use any available remote from workspace or backpack (no equipping)
				local remote, rname = GetBestToolRemoteAndName()
				if remote then
					ShoveAura_cachedRemote = remote
					ShoveAura_cachedRemoteName = rname
					ShoveAura_lastRemoteCheck = now
					return remote, rname
				end
				return nil, nil
			end
			-- Kill Aura not active or not auto-equipping - Shove Aura can try to get a tool
			local remote, rname = GetBestToolRemoteAndName()
			if remote then
				ShoveAura_cachedRemote = remote
				ShoveAura_cachedRemoteName = rname
				ShoveAura_lastRemoteCheck = now
				return remote, rname
			end
			return nil, nil
		end
		local shoveAuraLoopRunning = false
		local shoveAuraLoopThread
		local function stopShoveAuraLoop()
			shoveAuraLoopRunning = false
			if shoveAuraLoopThread then
				pcall(function()
					task.cancel(shoveAuraLoopThread)
				end)
				shoveAuraLoopThread = nil
			end
		end
		_G.KatchiStopShoveAuraLoop = stopShoveAuraLoop
		local function startShoveAuraLoop()
			if shoveAuraLoopThread then
				return
			end
			shoveAuraLoopRunning = true
			shoveAuraLoopThread = task.spawn(function()
				while shoveAuraLoopRunning and ShoveAuraEnabled do
					local char = LocalPlayer.Character
					local _sc2 = char and char:FindFirstChild("HumanoidRootPart")
					local hrp = _sc2
					if _sc2 then
						-- COORDINATION: Check if Kill Aura just fired (avoid overlapping)
						local coord = _G.AuraCoordination
						local now = time()
						local timeSinceKillAura = now - (coord.killAuraLastFire or 0)
						if KillAuraEnabled and timeSinceKillAura < 0.03 then
							task.wait(0.05)
						end
						-- Use cached remote lookup (fast, non-blocking)
						local remote, rname = ShoveAura_getRemote()
						if remote then
							local targets = FindNearestAgentParts(hrp.Position, ShoveAuraRange, ShoveTargets)
							if #targets > 0 then
								-- Mark when Shove Aura fires
								coord.shoveAuraLastFire = time()
								-- Fire shoves directly (no spawn needed - already non-blocking)
								for _, part in targets do
									FireShove(remote, part, rname)
								end
							end
						end
					end
					if KillAuraEnabled then
						-- When Kill Aura is also active, use slightly longer cooldown to share time
						task.wait(mathMax(ShoveAuraCooldown, 0.15) * (0.85 + math.random() * 0.3))
					else
						-- Solo Shove Aura - use configured cooldown
						task.wait(ShoveAuraCooldown * (0.85 + math.random() * 0.3))
					end
				end
				-- Clear cache when disabled/stopped so dead remotes are not retained.
				ShoveAura_cachedRemote = nil
				ShoveAura_cachedRemoteName = nil
				shoveAuraLoopThread = nil
			end)
		end
		-- ===== SHOVE HITBOX EXPANDER - ANIMATION DETECTION =====
		-- Helper: Check if animation name contains "shove" (case insensitive)
		local function IsShoveAnimation(track)
			if not track then
				return false
			end
			if string.lower(track.Name or ""):find("shove") then
				return true
			end
			-- Also check animation object name
			local anim = track.Animation
			if anim and anim.Name and string.lower(anim.Name):find("shove") then
				return true
			end
			return false
		end
		-- Perform the extended shove (same logic as Shove Aura)
		local function PerformShoveHitboxExpander()
			if not ShoveHitboxExpanderEnabled then
				return
			end
			local char = LocalPlayer.Character
			local _sc1 = char and char:FindFirstChild("HumanoidRootPart")
			local hrp = _sc1
			if not _sc1 then
				return
			end
			-- Get remote and tool name (same as Shove Aura)
			local remote, rname = GetBestToolRemoteAndName()
			if not remote then
				return
			end
			-- Get zombies in extended range
			local targets = FindNearestAgentParts(hrp.Position, ShoveHitboxExpanderRange, ShoveHitboxExpanderTargets)
			if #targets == 0 then
				return
			end
			-- Fire at each target (same as Shove Aura)
			for i, part in targets do
				FireShove(remote, part, rname)
				if i < #targets and ShoveHitboxExpanderDelay > 0 then
					safeWait(ShoveHitboxExpanderDelay)
				end
			end
		end
		-- Animation detection callback
		local function OnShoveAnimationPlayed(track)
			if not ShoveHitboxExpanderEnabled then
				return
			end
			if not track then
				return
			end
			-- Check if this is a shove animation
			if IsShoveAnimation(track) then
				-- Fire extended shove immediately
				task.spawn(function()
					PerformShoveHitboxExpander()
				end)
			end
		end
		-- Attach animation watcher to humanoid (global so toggle can call it)
		function _G.AttachShoveHitboxWatcher()
			-- Disconnect previous connection if exists
			if ShoveHitboxAnimConnection then
				pcall(function()
					ShoveHitboxAnimConnection:Disconnect()
				end)
				ShoveHitboxAnimConnection = nil
			end
			-- Only attach watcher if feature is enabled
			if not ShoveHitboxExpanderEnabled then
				return
			end
			local char = LocalPlayer.Character
			if not char then
				return
			end
			local hum = char:FindFirstChildOfClass("Humanoid")
			if not hum then
				return
			end
			-- Connect to AnimationPlayed
			local ok, conn = pcall(function()
				return hum.AnimationPlayed:Connect(OnShoveAnimationPlayed)
			end)
			if ok and conn then
				ShoveHitboxAnimConnection = conn
			end
		end
		local shoveHitboxCharConnection
		local function setupShoveHitboxCharConnection()
			if shoveHitboxCharConnection then
				pcall(function()
					shoveHitboxCharConnection:Disconnect()
				end)
			end
			shoveHitboxCharConnection = LocalPlayer.CharacterAdded:Connect(function(newChar)
				task.wait(0.2)
				if ShoveHitboxExpanderEnabled then
					_G.AttachShoveHitboxWatcher()
				end
			end)
		end
		setupShoveHitboxCharConnection()
		-- Initial attach if character already loaded (only if feature is enabled)
		task.spawn(function()
			task.wait(0.5)
			if ShoveHitboxExpanderEnabled then
				_G.AttachShoveHitboxWatcher()
			end
		end)
		-- Auto Parry Zapper: spam BraceBlock when a zapper is close (uses ESP detection)
		local function FindNearestZapper(pos, maxRange)
			local zombiesFolder = Workspace:FindFirstChild("Zombies")
			if not zombiesFolder or not pos then
				return nil
			end
			local nearest
			local nearestDist = mathHuge
			for _, z in zombiesFolder:GetChildren() do
				if z and z:IsA("Model") and _G.isZombieOfType and _G.isZombieOfType(z, "Zapper") then
					local _sc2_s1 = z:FindFirstChild("HumanoidRootPart") or z:FindFirstChildWhichIsA("BasePart")
					local part = _sc2_s1
					if _sc2_s1 then
						local d = (part.Position - pos).Magnitude
						if d <= (maxRange or mathHuge) and d < nearestDist then
							nearestDist = d
							nearest = part
						end
					end
				end
			end
			return nearest, nearestDist
		end
		local autoParryZapperLoopRunning = false
		local autoParryZapperLoopThread
		function _G.KatchiStopAutoParryZapperLoop()
			autoParryZapperLoopRunning = false
			if autoParryZapperLoopThread then
				pcall(function()
					task.cancel(autoParryZapperLoopThread)
				end)
				autoParryZapperLoopThread = nil
			end
		end
		function _G.KatchiStartAutoParryZapperLoop()
			if autoParryZapperLoopThread then
				return
			end
			autoParryZapperLoopRunning = true
			autoParryZapperLoopThread = task.spawn(function()
				while autoParryZapperLoopRunning and AutoParrySapperEnabled do
					local char = LocalPlayer.Character
					local _sc1 = char and char:FindFirstChild("HumanoidRootPart")
					local hrp = _sc1
					if _sc1 then
						local threshold = ShoveAuraEnabled and 5 or 10
						local zapperPart, dist = FindNearestZapper(hrp.Position, threshold)
						if zapperPart and dist and dist <= threshold then
							local remote = GetBestToolRemoteAndName()
							if not remote then
								local equipName = TryEquipFromBackpack(0.4)
								remote = equipName and GetToolRemoteByName(equipName) or nil
							end
							if remote then
								pcall(function()
									remote:FireServer("BraceBlock")
								end)
							end
						end
					end
					-- Jittered parry cadence to avoid a perfectly periodic signature
					task.wait(0.1 + math.random() * 0.06)
				end
				autoParryZapperLoopThread = nil
			end)
		end
		-- Auto Parry Sapper (Melee only - Axe/Pickaxe): spam BraceBlock when any zombie is within 8 studs
		local function FindNearestZombieForParry(pos, maxRange)
			local zombiesFolder = Workspace:FindFirstChild("Zombies")
			if not zombiesFolder or not pos then
				return nil
			end
			local nearest
			local nearestDist = mathHuge
			local function checkZombie(z)
				if z and z:IsA("Model") then
					local _sc2_s1 = z:FindFirstChild("HumanoidRootPart") or z:FindFirstChildWhichIsA("BasePart")
					local part = _sc2_s1
					if _sc2_s1 then
						local d = (part.Position - pos).Magnitude
						if d <= (maxRange or mathHuge) and d < nearestDist then
							nearestDist = d
							nearest = part
						end
					end
				end
			end
			for _, topChild in zombiesFolder:GetChildren() do
				if topChild:IsA("Folder") then
					for _, z in topChild:GetChildren() do
						checkZombie(z)
					end
				elseif topChild:IsA("Model") then
					checkZombie(topChild)
				end
			end
			return nearest, nearestDist
		end
		-- Helper: Check if player has Axe or Pickaxe equipped
		local function HasMeleeEquipped()
			local char = LocalPlayer.Character
			if not char then
				return false, nil
			end
			local tool = char:FindFirstChildOfClass("Tool")
			if tool then
				local name = tool.Name
				if name == "Axe" or name == "Pickaxe" then
					return true, name
				end
			end
			return false, nil
		end
		-- Helper: Get remote for Axe or Pickaxe
		local function GetMeleeRemote()
			local hasMelee, toolName = HasMeleeEquipped()
			if not hasMelee then
				return nil, nil
			end
			local wsPlayers = Workspace:FindFirstChild("Players")
			if wsPlayers then
				local playerFolder = wsPlayers:FindFirstChild(LocalPlayer.Name)
				if playerFolder then
					local toolFolder = playerFolder:FindFirstChild(toolName)
					if toolFolder then
						local remote = toolFolder:FindFirstChild("RemoteEvent")
						if remote then
							return remote, toolName
						end
					end
				end
			end
			return nil, nil
		end
		local autoParrySapperMeleeLoopRunning = false
		local autoParrySapperMeleeLoopThread
		function _G.KatchiStopAutoParrySapperMeleeLoop()
			autoParrySapperMeleeLoopRunning = false
			if autoParrySapperMeleeLoopThread then
				pcall(function()
					task.cancel(autoParrySapperMeleeLoopThread)
				end)
				autoParrySapperMeleeLoopThread = nil
			end
		end
		function _G.KatchiStartAutoParrySapperMeleeLoop()
			if autoParrySapperMeleeLoopThread then
				return
			end
			autoParrySapperMeleeLoopRunning = true
			autoParrySapperMeleeLoopThread = task.spawn(function()
				while autoParrySapperMeleeLoopRunning and AutoParrySapperMeleeEnabled do
					local char = LocalPlayer.Character
					local _sc2 = char and char:FindFirstChild("HumanoidRootPart")
					local hrp = _sc2
					if _sc2 then
						local hasMelee = HasMeleeEquipped()
						if hasMelee then
							local zombiePart, dist = FindNearestZombieForParry(hrp.Position, 8)
							if zombiePart and dist and dist <= 8 then
								local remote = GetMeleeRemote()
								if remote then
									pcall(function()
										remote:FireServer("BraceBlock")
									end)
								end
							end
						end
					end
					-- Jittered parry cadence to avoid a perfectly periodic signature
					task.wait(0.1 + math.random() * 0.06)
				end
				autoParrySapperMeleeLoopThread = nil
			end)
		end
		_G.KatchiToggleElements = _G.KatchiToggleElements or {}
		Tabs.Classes:CreateDivider({ text = "Shove Aura", icon = getIcon("combat") })
		local ShoveAuraToggle = Tabs.Classes:CreateToggle({ icon = getIcon("pvp"),
	name = "Shove Aura",
	description = "Auto Shoves Zombies Near You.",
	value = ShoveAuraEnabled,
	flag = "ShoveAura",
	callback = function(v)
				ShoveAuraEnabled = v
				if v then
					startShoveAuraLoop()
				else
					stopShoveAuraLoop()
				end
				local _sc1 = v
				if v then
					_sc1 = "Enabled range: " .. tostring(ShoveAuraRange)
				end
				Window:Notify({
	title = "Shove Aura",
	content = _sc1 or "Disabled",
	duration = 2,
	icon = v and "zap" or "x",
})
			end,
})
		Toggles["ShoveAura"] = ShoveAuraToggle
		_G.KatchiToggleElements.ShoveAura = ShoveAuraToggle
		Tabs.Classes:CreateSlider({ icon = getIcon("zap"),
	name = "Shove Range",
	description = "How Far Shove Aura Will Shove",
	range = { 1, 30 },
	increment = 0.1,
	value = ShoveAuraRange or 12,
	flag = "ShoveAuraRange",
	callback = function(val)
				ShoveAuraRange = mathMax(1, mathFloor(tonumber(val) or 1))
				Window:Notify({
	title = "Shove Range",
	content = tostring(ShoveAuraRange) .. " studs",
	duration = 1,
})
			end,
})
		Tabs.Classes:CreateSlider({ icon = getIcon("combat"),
	name = "Shove Targets",
	description = "How many nearest Zombies to target in 1 shove.",
	range = { 1, 10 },
	increment = 0.1,
	value = ShoveTargets or 3,
	flag = "ShoveAuraTargets",
	callback = function(val)
				ShoveTargets = mathMax(1, mathFloor(tonumber(val) or 1))
			end,
})
		Tabs.Classes:CreateSlider({ icon = getIcon("zap"),
	name = "Shove Delay",
	description = "controls how fast to shove.",
	range = { 0.01, 0.5 },
	increment = 0.01,
	value = ShoveAuraCooldown or 0.1,
	flag = "ShoveDelay",
	callback = function(val)
				ShoveAuraCooldown = mathClamp(tonumber(val) or 0.1, 0.01, 0.5)
			end,
})
	end
	-- end Sapper scope
	-- Chaplain scope (split to stay under 200 local registers)
	-- ===== CLASSES TAB — Chaplain (Auto Bless) =====
	local ChaplainGroup = (function() Tabs.Classes:CreateSection({ icon = getIcon("classes"), name = "Chaplain" }); return Tabs.Classes end)();
	local AutoBlessEnabled = false
	local AutoMercyEnabled = false
	local BlessThreshold = 50
	-- numeric threshold
	local BlessCooldown = 2
	-- seconds between blessings to same player
	local MercyCooldown = 2
	-- seconds between mercy to same player
	local BlessRange = 15
	-- proximity requirement (studs)
	local MercyRange = 15
	-- proximity requirement for mercy (studs)
	local BlessData = {}
	local MercyData = {}
	-- PERF FIX: Clean up BlessData/MercyData when a player leaves so entries don't accumulate.
	Players.PlayerRemoving:Connect(function(player)
		local _sc1_s1 = player.UserId or player.Name
		BlessData[_sc1_s1] = nil
		MercyData[_sc1_s1] = nil
	end)
	-- Only look for the Blessing or Divinity tool when it's equipped (in Character). If not equipped, do nothing silently.
	local function GetEquippedBlessRemote()
		local _sc1 = LocalPlayer and LocalPlayer.Character
		local localChar = _sc1
		if not _sc1 then
			return nil
		end
		-- Check for Blessing tool
		local blessing = localChar:FindFirstChild("Blessing")
		if blessing and blessing:FindFirstChild("RemoteEvent") then
			return blessing:FindFirstChild("RemoteEvent")
		end
		-- Check for Divinity tool
		local divinity = localChar:FindFirstChild("Divinity")
		if divinity and divinity:FindFirstChild("RemoteEvent") then
			return divinity:FindFirstChild("RemoteEvent")
		end
		-- also accept tools with 'bless' or 'divinity' in the name (case-insensitive) when equipped
		for _, child in localChar:GetChildren() do
			if child:IsA("Tool") then
				local nameLower = child.Name:lower()
				if (nameLower:find("bless") or nameLower:find("divinity")) and child:FindFirstChild("RemoteEvent") then
					return child:FindFirstChild("RemoteEvent")
				end
			end
		end
		return nil
	end
	-- Get equipped Mercy tool remote
	local function GetEquippedMercyRemote()
		local _sc1 = LocalPlayer and LocalPlayer.Character
		local localChar = _sc1
		if not _sc1 then
			return nil
		end
		local mercy = localChar:FindFirstChild("Mercy")
		if mercy and mercy:FindFirstChild("RemoteEvent") then
			return mercy:FindFirstChild("RemoteEvent")
		end
		-- also accept tools with 'mercy' in the name (case-insensitive) when equipped
		for _, child in localChar:GetChildren() do
			if child:IsA("Tool") and child.Name:lower():find("mercy") and child:FindFirstChild("RemoteEvent") then
				return child:FindFirstChild("RemoteEvent")
			end
		end
		return nil
	end
	-- Helper: returns true if target player is within range of local player
	local function InRangeOfLocal(player, maxRange)
		local _sc1 = LocalPlayer and LocalPlayer.Character
		local localChar = _sc1
		if not (_sc1 and localChar:FindFirstChild("HumanoidRootPart")) then
			return false
		end
		if not (player and player.Character) then
			return false
		end
		local _sc4_s1 = player.Character:FindFirstChild("HumanoidRootPart") or player.Character:FindFirstChild("Torso")
		local targetHRP = _sc4_s1
		if not _sc4_s1 then
			return false
		end
		return (localChar.HumanoidRootPart.Position - targetHRP.Position).Magnitude <= (maxRange or BlessRange)
	end
	-- Fire bless using the player's humanoid. Fail silently if tool not equipped, out of range, or humanoid missing.
	local function FireBlessByPlayer_Silent(player)
		if not player then
			return false
		end
		-- require the blessing/divinity tool to be equipped (in character)
		local remote = GetEquippedBlessRemote()
		if not remote then
			return false
		end
		-- must be in range
		if not InRangeOfLocal(player, BlessRange) then
			return false
		end
		local humanoid = player.Character and player.Character:FindFirstChildWhichIsA("Humanoid")
		if not humanoid then
			return false
		end
		local ok = pcall(function()
			-- match Medic pattern: remote:FireServer("SendRequest", humanoid)
			remote:FireServer("SendRequest", humanoid)
		end)
		if not ok then
			-- fail silently
			return false
		end
		return true
	end
	-- Fire mercy using the player's humanoid. Fail silently if tool not equipped, out of range, or humanoid missing.
	local function FireMercyByPlayer_Silent(player)
		if not player then
			return false
		end
		-- require the mercy tool to be equipped (in character)
		local remote = GetEquippedMercyRemote()
		if not remote then
			return false
		end
		-- must be in range
		if not InRangeOfLocal(player, MercyRange) then
			return false
		end
		local humanoid = player.Character and player.Character:FindFirstChildWhichIsA("Humanoid")
		if not humanoid then
			return false
		end
		local ok = pcall(function()
			-- remote:FireServer("SendRequest", humanoid)
			remote:FireServer("SendRequest", humanoid)
		end)
		if not ok then
			-- fail silently
			return false
		end
		return true
	end
	-- Try common locations for a player's "Infected" value
	local function GetPlayerInfectedValue(player)
		local ok, val = pcall(function()
			local wsPlayers = Workspace:FindFirstChild("Players")
			if wsPlayers then
				local wsP = wsPlayers:FindFirstChild(player.Name)
				if wsP and wsP:FindFirstChild("UserStates") and wsP.UserStates:FindFirstChild("Infected") then
					return wsP.UserStates.Infected.Value
				end
			end
			if player:FindFirstChild("UserStates") and player.UserStates:FindFirstChild("Infected") then
				return player.UserStates.Infected.Value
			end
			if player.Character
				and player.Character:FindFirstChild("UserStates")
				and player.Character.UserStates:FindFirstChild("Infected")
			then
				return player.Character.UserStates.Infected.Value
			end
			return nil
		end)
		if ok then
			return val
		end
		return nil
	end
	local autoBlessLoopRunning = false
	local autoBlessLoopThread
	local function stopAutoBlessLoop()
		autoBlessLoopRunning = false
		if autoBlessLoopThread then
			pcall(function()
				task.cancel(autoBlessLoopThread)
			end)
			autoBlessLoopThread = nil
		end
	end
	_G.KatchiStopAutoBlessLoop = stopAutoBlessLoop
	local function startAutoBlessLoop()
		if autoBlessLoopThread then
			return
		end
		autoBlessLoopRunning = true
		autoBlessLoopThread = task.spawn(function()
			while autoBlessLoopRunning and AutoBlessEnabled do
				-- PERF FIX: Increased from 0.35s to 0.7s - bless checks don't need sub-second polling
				task.wait(0.7)
				for _, player in Players:GetPlayers() do
					if not (player and player ~= LocalPlayer) then
						continue
					end
					local infectedVal
					pcall(function()
						infectedVal = GetPlayerInfectedValue(player)
					end)
					if infectedVal == nil then
						continue
					end
					-- normalize infectedVal to number
					local numeric
					if type(infectedVal) == "number" then
						numeric = infectedVal
					elseif type(infectedVal) == "string" then
						numeric = tonumber(infectedVal)
					elseif type(infectedVal) == "boolean" then
						numeric = infectedVal and 1 or 0
					end
					local thresholdNum = tonumber(BlessThreshold) or 0
					if numeric and numeric >= thresholdNum and numeric < 100 then
						local _sc3_s1 = player.UserId or player.Name
						local uid = _sc3_s1
						local last = BlessData[_sc3_s1] or 0
						if time() - last >= (tonumber(BlessCooldown) or 0) then
							local success = false
							pcall(function()
								success = FireBlessByPlayer_Silent(player)
							end)
							if success then
								BlessData[uid] = time()
								Window:Notify({
	title = "Auto Bless",
	content = "Sent bless to " .. player.Name,
	duration = 2,
	icon = getIcon("heart"),
})
							end
						end
					end
				end
			end
			autoBlessLoopThread = nil
		end)
	end
	-- Auto Mercy loop (only for players with 100% infection)
	local autoMercyLoopRunning = false
	local autoMercyLoopThread
	local function stopAutoMercyLoop()
		autoMercyLoopRunning = false
		if autoMercyLoopThread then
			pcall(function()
				task.cancel(autoMercyLoopThread)
			end)
			autoMercyLoopThread = nil
		end
	end
	_G.KatchiStopAutoMercyLoop = stopAutoMercyLoop
	local function startAutoMercyLoop()
		if autoMercyLoopThread then
			return
		end
		autoMercyLoopRunning = true
		autoMercyLoopThread = task.spawn(function()
			while autoMercyLoopRunning and AutoMercyEnabled do
				-- PERF FIX: Increased from 0.35s to 0.7s - mercy checks don't need sub-second polling
				task.wait(0.7)
				for _, player in Players:GetPlayers() do
					if not (player and player ~= LocalPlayer) then
						continue
					end
					local infectedVal
					pcall(function()
						infectedVal = GetPlayerInfectedValue(player)
					end)
					if infectedVal == nil then
						continue
					end
					-- normalize infectedVal to number
					local numeric
					if type(infectedVal) == "number" then
						numeric = infectedVal
					elseif type(infectedVal) == "string" then
						numeric = tonumber(infectedVal)
					elseif type(infectedVal) == "boolean" then
						numeric = infectedVal and 100 or 0
					end
					-- Only mercy players with 100% infection
					if numeric and numeric >= 100 then
						local _sc3_s1 = player.UserId or player.Name
						local uid = _sc3_s1
						local last = MercyData[_sc3_s1] or 0
						if time() - last >= (tonumber(MercyCooldown) or 0) then
							local success = false
							pcall(function()
								success = FireMercyByPlayer_Silent(player)
							end)
							if success then
								MercyData[uid] = time()
								Window:Notify({
	title = "Auto Mercy",
	content = "Sent mercy to " .. player.Name,
	duration = 2,
	icon = getIcon("heart"),
})
							end
						end
					end
				end
			end
			autoMercyLoopThread = nil
		end)
	end
	-- UI Controls
	Tabs.Classes:CreateToggle({ icon = getIcon("heart"),
	name = "Auto Bless Infected Players",
	description = "Automatically bless players with infection",
	value = false,
	flag = "AutoBless",
	callback = function(state)
			AutoBlessEnabled = state
			if state then
				startAutoBlessLoop()
			else
				stopAutoBlessLoop()
			end
			Window:Notify({
	title = "Chaplain",
	content = state and "Auto Bless Enabled" or "Auto Bless Disabled",
	duration = 2,
	icon = state and "cross" or "x",
})
		end,
})
	Tabs.Classes:CreateToggle({ icon = getIcon("shield"),
	name = "Auto Mercy Fully Infected",
	description = "Automatically mercy players with 100% infection",
	value = false,
	flag = "AutoMercy",
	callback = function(state)
			AutoMercyEnabled = state
			if state then
				startAutoMercyLoop()
			else
				stopAutoMercyLoop()
			end
			Window:Notify({
	title = "Chaplain",
	content = state and "Auto Mercy Enabled" or "Auto Mercy Disabled",
	duration = 2,
	icon = state and "heart" or "x",
})
		end,
})
	Tabs.Classes:CreateSlider({ icon = getIcon("heart"),
	name = "Infected Threshold",
	description = "Threshold for auto bless (won't bless players at 100%)",
	range = { 0, 99 },
	increment = 0.1,
	value = BlessThreshold or 50,
	flag = "InfectedThreshold",
	callback = function(val)
			BlessThreshold = tonumber(val) or 0
		end,
})
end
-- end Chaplain scope
-- end Classes Tab block
do
	-- // Events Tab — Dracula (unified Kill Aura method + ESP)
	-- ===== SETTINGS (defaults) =====
	local DraculaLoopInterval = 0.1
	HitDraculaEnabled = _G.HitDraculaEnabled or false
	DraculaRange = _G.DraculaRange or 15
	-- Same pacing settings as Kill Aura (same defaults, same throttle).
	DraculaAttackSpeed = _G.DraculaAttackSpeed or KillAuraAttackSpeed or 0.1
	DraculaRandomness = _G.DraculaRandomness or KillAuraRandomness or 0
	DraculaEspEnabled = _G.DraculaEspEnabled or false
	SilverEspEnabled = _G.SilverEspEnabled or false
	SilverEspColor = _G.SilverEspColor or c3rgb(180, 220, 255)
	SilverEspShowDistance = _G.SilverEspShowDistance == nil and true or _G.SilverEspShowDistance
	SilverEspMaxDistance = _G.SilverEspMaxDistance or 2000
	DraculaHitboxEnabled = _G.DraculaHitboxEnabled or false
	DraculaHitboxSize = _G.DraculaHitboxSize or 10
	-- ===== INTERNALS =====
	local draculaHighlight, draculaHighlightModel
	-- Use weak keys so destroyed models get garbage collected
	local silverVisuals = setmetatable({}, { __mode = "k" })
	-- [Model] = {Highlight = hl, Billboard = bb, Text = txt, Part = part}
	-- ===== HELPERS =====
	local function getDracula()
		local trans = Workspace:FindFirstChild("Transylvania")
		local _sc5 = trans and trans:FindFirstChild("Modes")
		local modes = _sc5
		local _sc6 = _sc5 and modes:FindFirstChild("Boss")
		local boss = _sc6
		local _sc7 = _sc6 and boss:FindFirstChild("Dracula")
		local drac = _sc7
		if _sc7 then
			return drac
		end
		-- Fallback: boss folder may stream in late or sit elsewhere.
		if boss then
			for _, ch in boss:GetChildren() do
				if ch:IsA("Model") and string.find(string.lower(ch.Name), "dracula", 1, true) then
					return ch
				end
			end
		end
		return nil
	end
	-- Best part to aim at / attach ESP to. Never assigns PrimaryPart
	-- (mutating the game model is what made the old Silver ESP flaky).
	local function getDraculaHead(dracModel)
		if not (dracModel and dracModel:IsA("Model")) then
			return nil
		end
		local head = dracModel:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head
		end
		local hrp = dracModel:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp
		end
		if dracModel.PrimaryPart and dracModel.PrimaryPart:IsA("BasePart") then
			return dracModel.PrimaryPart
		end
		return dracModel:FindFirstChildWhichIsA("BasePart")
	end
	local function getSilverFolder()
		local trans = Workspace:FindFirstChild("Transylvania")
		local _sc5 = trans and trans:FindFirstChild("Modes")
		local modes = _sc5
		local _sc6 = _sc5 and modes:FindFirstChild("Boss")
		local boss = _sc6
		local _sc7 = _sc6 and boss:FindFirstChild("SilverTrinkets")
		local folder = _sc7
		if _sc7 then
			return folder
		end
		-- Fallback: search by name in case the event hierarchy changes.
		if boss then
			for _, ch in boss:GetChildren() do
				if string.find(string.lower(ch.Name), "silver", 1, true) then
					return ch
				end
			end
		end
		return nil
	end
	local function getTrinketPart(trinket)
		if not (trinket and trinket:IsA("Model")) then
			return nil
		end
		if trinket.PrimaryPart and trinket.PrimaryPart:IsA("BasePart") then
			return trinket.PrimaryPart
		end
		return trinket:FindFirstChildWhichIsA("BasePart")
	end
	-- ===== Unified Kill Aura method =====
	-- Dracula uses the EXACT same tool resolution + remote protocol as the
	-- main Kill Aura (Swing "Down" + PrepareSwing + HitZombieZM on "Head",
	-- or the bayonet pair when a bayonet tool is equipped). The old Dracula
	-- loop used Swing "Side" + HitZombie/"Collision" with random offsets,
	-- which is why it behaved differently.
	local function getDraculaToolAndRemote()
		local shared = _G.KatchiKillAura
		if type(shared) == "table" then
			local _sc5 = shared.getMeleeTool and shared.getMeleeTool()
			local tool = _sc5
			if _sc5 then
				local _sc6 = shared.getRemoteForTool and shared.getRemoteForTool(tool)
				local remote = _sc6
				if _sc6 then
					return tool, remote, shared.isBayonetTool and shared.isBayonetTool(tool)
				end
			end
			return nil, nil, false
		end
		-- Fallback (Kill Aura block not loaded): same lookup order, same protocol.
		do
			local _sc5 = LocalPlayer and LocalPlayer.Character
			local char = _sc5
			if not _sc5 then
				return nil, nil, false
			end
			for _, tool in char:GetChildren() do
				if tool:IsA("Tool") then
					local remote = getToolRemote(tool)
					if remote then
						return tool, remote, false
					end
				end
			end
		end
		return nil, nil, false
	end
	local function fireDraculaHit(remote, tool, dracModel, isBayonet)
		if not (remote and remote:IsA("RemoteEvent") and dracModel and dracModel.Parent) then
			return
		end
		local attackPart = getDraculaHead(dracModel)
		if not (attackPart and attackPart.Parent) then
			return
		end
		local attackPos = attackPart.Position
		local char = LocalPlayer.Character
		local playerHead = char and char:FindFirstChild("Head")
		local ok, dir = pcall(function()
			return (attackPos - playerHead.Position).Unit
		end)
		local Direction = if ok and dir and playerHead then dir else v3new(0, 1, 0)
		pcall(function()
			if isBayonet then
				local orig = dracModel:FindFirstChild("Orig")
				local ref = orig and orig.Value or dracModel
				remote:FireServer("ThrustBayonet")
				remote:FireServer("Bayonet_HitZombie", ref, attackPos, true, "Head", "Down")
				pcall(function()
					ref:SetAttribute("WepHitID", tick())
					ref:SetAttribute("WepHitDirection", Direction * 25)
					ref:SetAttribute("WepHitPos", attackPos)
				end)
			else
				remote:FireServer("Swing", "Down")
				remote:FireServer("PrepareSwing")
				if dracModel and dracModel.Parent then
					-- Same validation attributes the game sets around HitZombieZM.
					pcall(function()
						dracModel:SetAttribute("WepHitID", tick())
						dracModel:SetAttribute("WepHitDirection", Direction * 25)
						dracModel:SetAttribute("WepHitPos", attackPos)
					end)
					remote:FireServer("HitZombieZM", dracModel, attackPos, true, Direction * 25, "Head", Direction, "Down")
				end
			end
		end)
	end
	-- ===== ESP helpers (parented to the models themselves: no CoreGui risk) =====
	local function safeCreateHighlight(adornee, fillColor, outlineColor, fillTransparency)
		local ok, hl = pcall(function()
			local h = makeHighlight(adornee, fillColor or outlineColor, fillTransparency, nil)
			if outlineColor then
				h.OutlineColor = outlineColor
			end
			h.Parent = adornee
			return h
		end)
		if not ok then
			return nil
		end
		return hl
	end
	local function safeCreateBillboard(attachPart, text)
		local ok, bb, txt = pcall(function()
			local b, t = makeBillboard(attachPart, text or "", c3rgb(255, 255, 255), v3new(0, 3, 0))
			b.Size = UDim2.new(0, 200, 0, 30)
			b.Parent = attachPart
			t.Font = Enum.Font.GothamBold
			t.TextSize = 14
			t.TextScaled = false
			t.TextStrokeTransparency = 0
			return b, t
		end)
		if not ok then
			return nil, nil
		end
		return bb, txt
	end
	-- Dracula ESP: recreates on respawn (old code kept a stale highlight
	-- on the dead model forever because it early-returned when non-nil).
	local function updateDraculaESP()
		local drac = getDracula()
		if not DraculaEspEnabled or not drac then
			if draculaHighlight then
				pcall(function()
					draculaHighlight:Destroy()
				end)
				draculaHighlight = nil
				draculaHighlightModel = nil
			end
			return
		end
		if draculaHighlight and draculaHighlightModel == drac and draculaHighlight.Parent then
			return
		end
		if draculaHighlight then
			pcall(function()
				draculaHighlight:Destroy()
			end)
			draculaHighlight = nil
			draculaHighlightModel = nil
		end
		local hl = safeCreateHighlight(drac, c3rgb(255, 0, 0), c3rgb(255, 255, 255), 0.6)
		if not hl then
			return
		end
		draculaHighlight = hl
		draculaHighlightModel = drac
	end
	-- clear all silver visuals
	local function clearSilverESP()
		for model, data in silverVisuals do
			pcall(function()
				if data.Highlight then
					data.Highlight:Destroy()
				end
				if data.Billboard then
					data.Billboard:Destroy()
				end
			end)
			silverVisuals[model] = nil
		end
	end
	-- Improved Silver ESP: no PrimaryPart mutation, visuals live on the
	-- trinkets themselves, distance-culled, color + distance options.
	local function updateSilverESP()
		local silverFolderNow = getSilverFolder()
		if not silverFolderNow then
			clearSilverESP()
			return
		end
		if not SilverEspEnabled then
			clearSilverESP()
			return
		end
		local _sc5 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local hrp = _sc5
		local hrpPos = _sc5 and hrp.Position
		local maxDist = tonumber(SilverEspMaxDistance) or 2000
		local _sc7 = SilverEspColor
		local espColor = if SilverEspColor then _sc7 else c3rgb(180, 220, 255)
		for _, trinket in silverFolderNow:GetChildren() do
			if not trinket:IsA("Model") then
				continue
			end
			local mainPart = getTrinketPart(trinket)
			if not mainPart then
				continue
			end
			-- Distance cull before creating anything (saves instances).
			if hrpPos and (hrpPos - mainPart.Position).Magnitude > maxDist then
				local old = silverVisuals[trinket]
				if old then
					pcall(function()
						if old.Highlight then
							old.Highlight:Destroy()
						end
						if old.Billboard then
							old.Billboard:Destroy()
						end
					end)
					silverVisuals[trinket] = nil
				end
				continue
			end
			local data = silverVisuals[trinket]
			-- Recreate if the anchor part changed (model streamed a new part).
			if data and data.Part ~= mainPart then
				pcall(function()
					if data.Highlight then
						data.Highlight:Destroy()
					end
					if data.Billboard then
						data.Billboard:Destroy()
					end
				end)
				silverVisuals[trinket] = nil
				data = nil
			end
			local _sc9 = data
			if data then
				local _sc11_s1 = not data.Highlight or not data.Highlight.Parent
				local _sc10 = _sc11_s1
				if _sc11_s1 then
					_sc10 = not data.Billboard or not data.Billboard.Parent
				end
				_sc9 = _sc10
			end
			if _sc9 then
				silverVisuals[trinket] = nil
				data = nil
			end
			if not data then
				local hl = safeCreateHighlight(trinket, espColor, c3rgb(255, 255, 255), 0.4)
				local bb, txt = safeCreateBillboard(mainPart, "Silver")
				if not hl and not bb then
					continue
				end
				data = { Highlight = hl, Billboard = bb, Text = txt, Part = mainPart }
				silverVisuals[trinket] = data
			else
				-- Live-apply color changes without recreating.
				if data.Highlight then
					pcall(function()
						data.Highlight.FillColor = espColor
						data.Highlight.OutlineColor = c3rgb(255, 255, 255)
					end)
				end
				if data.Billboard and data.Billboard.Parent ~= mainPart then
					pcall(function()
						data.Billboard.Parent = mainPart
					end)
					data.Part = mainPart
				end
			end
		end
		-- Update labels and drop collected trinkets.
		for model, data in silverVisuals do
			local part = data.Part
			if not model.Parent or not (part and part.Parent) then
				pcall(function()
					if data.Highlight then
						data.Highlight:Destroy()
					end
					if data.Billboard then
						data.Billboard:Destroy()
					end
				end)
				silverVisuals[model] = nil
			elseif data.Text and data.Billboard then
				if SilverEspShowDistance == false then
					data.Text.Text = "Silver"
				elseif hrpPos and part then
					local dist = (hrpPos - part.Position).Magnitude
					if dist > maxDist then
						pcall(function()
							if data.Highlight then
								data.Highlight:Destroy()
							end
							if data.Billboard then
								data.Billboard:Destroy()
							end
						end)
						silverVisuals[model] = nil
					else
						data.Text.Text = strFormat("Silver \u{2022} %dm", mathFloor(dist + 0.5))
					end
				end
			end
		end
	end
	-- background updater for Silver ESP
	local silverEspLoopRunning = false
	local silverEspLoopThread
	local function stopSilverEspLoop()
		silverEspLoopRunning = false
		if silverEspLoopThread then
			pcall(function()
				task.cancel(silverEspLoopThread)
			end)
			silverEspLoopThread = nil
		end
	end
	_G.KatchiStopSilverEspLoop = stopSilverEspLoop
	local function startSilverEspLoop()
		if silverEspLoopThread then
			return
		end
		silverEspLoopRunning = true
		silverEspLoopThread = task.spawn(function()
			while silverEspLoopRunning and SilverEspEnabled do
				pcall(updateSilverESP)
				task.wait(0.25)
			end
			-- Active: update every 0.25s
			silverEspLoopThread = nil
		end)
	end
	-- ===== Dracula hitbox expander (same trick as the zombie one) =====
	-- Invisible Massless welded parts on HRP (full size) + Head (half size)
	-- so melee raycasts catch Dracula like the zombie Hitbox Expander does.
	local function addDraculaHitboxes(dracModel)
		dracModel = dracModel or getDracula()
		if not (dracModel and dracModel.Parent) then
			return
		end
		local size = mathClamp(tonumber(DraculaHitboxSize) or 10, 1, 30)
		local hrp = dracModel:FindFirstChild("HumanoidRootPart")
		local refs = hitboxParts[dracModel]
		if hrp and not (refs and refs.outer and refs.outer.Parent) then
			local ok, part = safeCreateHitbox(dracModel, size, hrp)
			if ok and part then
				refs = refs or {}
				refs.outer = part
				hitboxParts[dracModel] = refs
			end
		end
		local head = dracModel:FindFirstChild("Head") or getDraculaHead(dracModel)
		if head and not (refs and refs.head and refs.head.Parent) then
			local hs = size / 2
			local ok, part = safeCreateHitbox(dracModel, hs, head)
			if ok and part then
				refs = refs or {}
				refs.head = part
				hitboxParts[dracModel] = refs
			end
		end
	end
	local function removeDraculaHitboxes(dracModel)
		dracModel = dracModel or getDracula()
		if not dracModel then
			return
		end
		pcall(function()
			local refs = hitboxParts[dracModel]
			if refs then
				if refs.outer then refs.outer:Destroy() end
				if refs.head then refs.head:Destroy() end
				if refs.viz then refs.viz:Destroy() end
				hitboxParts[dracModel] = nil
			end
		end)
	end
	local function refreshDraculaHitboxes()
		if DraculaHitboxEnabled then
			pcall(addDraculaHitboxes)
		else
			pcall(removeDraculaHitboxes)
		end
	end
	-- Re-apply on respawn/stream-in (loop ensure covers it even if the
	-- boss folder appears later; ChildAdded makes it instant).
	local draculaHitboxLoopRunning = false
	local draculaHitboxLoopThread
	local function stopDraculaHitboxLoop()
		draculaHitboxLoopRunning = false
		if draculaHitboxLoopThread then
			pcall(function()
				task.cancel(draculaHitboxLoopThread)
			end)
			draculaHitboxLoopThread = nil
		end
	end
	_G.KatchiStopDraculaHitboxLoop = stopDraculaHitboxLoop
	local function startDraculaHitboxLoop()
		if draculaHitboxLoopThread then
			return
		end
		draculaHitboxLoopRunning = true
		draculaHitboxLoopThread = task.spawn(function()
			while draculaHitboxLoopRunning and DraculaHitboxEnabled do
				pcall(addDraculaHitboxes)
				task.wait(2.5 + math.random() * 1)
			end
			draculaHitboxLoopThread = nil
		end)
	end
	local function refreshDraculaHitboxLoop()
		if DraculaHitboxEnabled then
			startDraculaHitboxLoop()
			refreshDraculaHitboxes()
		else
			stopDraculaHitboxLoop()
			pcall(removeDraculaHitboxes)
		end
	end
	do
		local trans = Workspace:FindFirstChild("Transylvania")
		local _sc5 = trans and trans:FindFirstChild("Modes")
		local modes = _sc5
		local _sc6 = _sc5 and modes:FindFirstChild("Boss")
		local boss = _sc6
		if _sc6 then
			boss.ChildAdded:Connect(function(child)
				if not DraculaHitboxEnabled then
					return
				end
				if child:IsA("Model") and string.find(string.lower(child.Name), "dracula", 1, true) then
					task.delay(0.5, function()
						if DraculaHitboxEnabled then
							pcall(addDraculaHitboxes, child)
						end
					end)
				end
			end)
		end
	end
	-- ===== Dracula attack loop: same packets AND same pacing as Kill Aura =====
	local Dracula_nextTick = 0
	local draculaAttackLoopRunning = false
	local draculaAttackLoopThread
	local function stopDraculaAttackLoop()
		draculaAttackLoopRunning = false
		if draculaAttackLoopThread then
			pcall(function()
				task.cancel(draculaAttackLoopThread)
			end)
			draculaAttackLoopThread = nil
		end
	end
	_G.KatchiStopDraculaAttackLoop = stopDraculaAttackLoop
	local function startDraculaAttackLoop()
		if draculaAttackLoopThread then
			return
		end
		draculaAttackLoopRunning = true
		draculaAttackLoopThread = task.spawn(function()
			while draculaAttackLoopRunning and (if HitDraculaEnabled then HitDraculaEnabled else DraculaEspEnabled) do
				task.wait(DraculaLoopInterval)
				if not HitDraculaEnabled then
					-- keep ESP in sync (only if ESP enabled)
					if DraculaEspEnabled then
						pcall(updateDraculaESP)
					end
					continue
				end
				-- Same throttle as Kill Aura: attack-speed gate with random
				-- variation. One hit per cycle — this is what stops the aura
				-- running 5x spam × every 0.1s tick like before.
				local now = time()
				if now < Dracula_nextTick then
					pcall(updateDraculaESP)
					continue
				end
				local baseDelay = DraculaAttackSpeed or 0.1
				local randAmount = DraculaRandomness or 0
				if randAmount > 0 then
					local variation = baseDelay * randAmount
					baseDelay = baseDelay + (math.random() * variation * 2 - variation)
				end
				Dracula_nextTick = now + baseDelay
				local drac = getDracula()
				local _sc7 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
				local hrp = _sc7
				if not (drac and _sc7) then
					pcall(updateDraculaESP)
					continue
				end
				-- Keep expander parts on Dracula while the aura loop runs.
				if DraculaHitboxEnabled then
					pcall(addDraculaHitboxes, drac)
				end
				-- distance check on the aim part (same part we hit)
				local aimPart = getDraculaHead(drac)
				local _sc8 = aimPart and aimPart.Position
				local pivot = _sc8
				if not _sc8 then
					local ok, pv = pcall(function()
						return drac:GetPivot().Position
					end)
					pivot = ok and pv or nil
				end
				if not pivot or (pivot - hrp.Position).Magnitude > DraculaRange then
					pcall(updateDraculaESP)
					continue
				end
				-- COORDINATION: don't overlap Shove Aura's fire window.
				local coord = _G.AuraCoordination
				if coord and _G.ShoveAuraEnabled then
					local timeSinceShove = time() - (coord.shoveAuraLastFire or 0)
					if timeSinceShove < 0.02 then
						pcall(updateDraculaESP)
						continue
					end
				end
				-- Resolve tool + remote via the shared Kill Aura method.
				local tool, remote, isBayonet = getDraculaToolAndRemote()
				if not remote then
					pcall(updateDraculaESP)
					continue
				end
				-- update ESP
				pcall(updateDraculaESP)
				if coord then
					coord.killAuraLastFire = time()
				end
				-- Single hit per cycle, exactly like Kill Aura (no spam burst).
				if HitDraculaEnabled then
					fireDraculaHit(remote, tool, drac, isBayonet)
				end
			end
			draculaAttackLoopThread = nil
		end)
	end
	local function refreshDraculaWorkers()
		local _sc5 = HitDraculaEnabled
		if if HitDraculaEnabled then _sc5 else DraculaEspEnabled then
			startDraculaAttackLoop()
		else
			stopDraculaAttackLoop()
		end
		-- Dracula aura feeds the shared swing-speed buff (same as Kill Aura).
		pcall(function()
			if type(_G.KatchiRefreshKillAuraHeartbeat) == "function" then
				_G.KatchiRefreshKillAuraHeartbeat()
			end
		end)
	end
	-- ===== UI (Events tab — Dracula groupbox, left side) =====
	local DraculaBox = Tabs.EventsDracula
	Tabs.Events:CreateSection({ icon = getIcon("skull"), name = "Dracula" });
	Tabs.EventsDracula:CreateToggle({ icon = getIcon("ghost"),
	name = "Dracula Killaura",
	description = "dracula kill aura.",
	value = HitDraculaEnabled,
	flag = "HitDracula",
	callback = function(v)
			HitDraculaEnabled = v
			Dracula_nextTick = 0
			-- re-arm so the next tick fires promptly
			refreshDraculaWorkers()
			Window:Notify({
	title = "Dracula",
	content = v and "Hit Dracula Enabled" or "Hit Dracula Disabled",
	duration = 2,
	icon = v and "flame" or "x",
})
			pcall(updateDraculaESP)
		end,
})
	Tabs.EventsDracula:CreateSlider({ icon = getIcon("zap"),
	name = "Attack Speed",
	description = "Seconds between attacks (lower = faster).",
	range = { 0.05, 1 },
	increment = 0.001,
	value = DraculaAttackSpeed or 0.1,
	flag = "DraculaAttackSpeed",
	callback = function(v)
			DraculaAttackSpeed = v
			_G.DraculaAttackSpeed = v
		end,
})
	Tabs.EventsDracula:CreateSlider({ icon = getIcon("config"),
	name = "Randomness",
	description = "Random delay in attack timing.",
	range = { 0, 1 },
	increment = 0.01,
	value = DraculaRandomness or 0,
	flag = "DraculaRandomness",
	callback = function(v)
			DraculaRandomness = v
			_G.DraculaRandomness = v
		end,
})
	Tabs.EventsDracula:CreateSlider({ icon = getIcon("skull"),
	name = "Dracula Range",
	description = "Attack distance (25 studs).",
	range = { 1, 25 },
	increment = 0.1,
	value = DraculaRange or 15,
	flag = "DraculaRange",
	callback = function(v)
			DraculaRange = mathClamp(tonumber(v) or 1, 1, 25)
		end,
})
	local DraculaHitboxToggle = Tabs.EventsDracula:CreateToggle({ icon = getIcon("ghost"),
	name = "Dracula Hitbox Expander",
	description = "Expands Dracula hitbox.",
	value = DraculaHitboxEnabled,
	flag = "DraculaHitbox",
	callback = function(v)
			DraculaHitboxEnabled = v
			_G.DraculaHitboxEnabled = v
			refreshDraculaHitboxLoop()
			Window:Notify({
	title = "Dracula Hitbox",
	content = v and "Hitbox Expander enabled" or "Hitbox Expander disabled",
	duration = 2,
	icon = v and "scan" or "x",
})
		end,
})
	Toggles["DraculaHitbox"] = DraculaHitboxToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.DraculaHitbox = DraculaHitboxToggle
	Tabs.EventsDracula:CreateSlider({ icon = getIcon("skull"),
	name = "Dracula Hitbox Size",
	description = "Size of the expanded Dracula hitbox.",
	range = { 1, 30 },
	increment = 1,
	value = DraculaHitboxSize or 10,
	flag = "DraculaHitboxSize",
	callback = function(v)
			DraculaHitboxSize = mathClamp(mathFloor(tonumber(v) or 10), 1, 30)
			_G.DraculaHitboxSize = DraculaHitboxSize
			if DraculaHitboxEnabled then
				pcall(removeDraculaHitboxes)
				task.delay(0.05, function()
					if DraculaHitboxEnabled then
						pcall(addDraculaHitboxes)
					end
				end)
			end
		end,
})
	-- Dracula ESP lives in the Events tab now.
	Tabs.EventsDracula:CreateToggle({ icon = getIcon("target"),
	name = "Dracula ESP",
	description = "Highlight Dracula.",
	value = DraculaEspEnabled,
	flag = "DraculaEsp",
	callback = function(v)
			DraculaEspEnabled = v
			if not v and draculaHighlight then
				pcall(function()
					draculaHighlight:Destroy()
				end)
				draculaHighlight = nil
			end
			refreshDraculaWorkers()
			Window:Notify({
	title = "Dracula ESP",
	content = v and "Enabled" or "Disabled",
	duration = 2,
	icon = v and "eye" or "x",
})
			pcall(updateDraculaESP)
		end,
})
	Tabs.EventsDracula:CreateToggle({ icon = getIcon("skull"),
	name = "Silver ESP",
	description = "Highlights Silver Trinkets + shows distance.",
	value = SilverEspEnabled,
	flag = "SilverEsp",
	callback = function(v)
			SilverEspEnabled = v
			_G.SilverEspEnabled = v
			if v then
				startSilverEspLoop()
				pcall(updateSilverESP)
			else
				stopSilverEspLoop()
				clearSilverESP()
			end
			Window:Notify({
	title = "Silver ESP",
	content = v and "Enabled" or "Disabled",
	duration = 2,
	icon = v and "eye" or "x",
})
		end,
});
	(function() Tabs.EventsDracula:CreateText({ icon = getIcon("color"), text = "Silver Color" }); return Tabs.EventsDracula:CreateColorPicker({ icon = getIcon("target"),
	name = "SilverEspColor",
	color = SilverEspColor,
	flag = "SilverEspColor",
	callback = function(__c) return (function(color)
			SilverEspColor = color
			_G.SilverEspColor = color
		end)(__c) end,
}) end)();
	Tabs.EventsDracula:CreateToggle({ icon = getIcon("ghost"),
	name = "Show Silver Distance",
	description = "Show distance text under Silver trinkets.",
	value = SilverEspShowDistance,
	flag = "SilverEspDistance",
	callback = function(v)
			SilverEspShowDistance = v
			_G.SilverEspShowDistance = v
			if SilverEspEnabled then
				pcall(updateSilverESP)
			end
		end,
})
	Tabs.EventsDracula:CreateSlider({ icon = getIcon("skull"),
	name = "Silver Max Distance",
	description = "Hide Silver ESP past this distance.",
	range = { 100, 5000 },
	increment = 1,
	value = SilverEspMaxDistance or 2000,
	suffix = " studs",
	flag = "SilverEspMaxDistance",
	callback = function(v)
			SilverEspMaxDistance = mathClamp(tonumber(v) or 2000, 100, 5000)
			_G.SilverEspMaxDistance = SilverEspMaxDistance
		end,
})
end
-- end Dracula block (Events tab)
do
	-- // Players Tab
	local _ = Tabs.ESP
	-- ===== PLAYER ESP =====
	-- Player ESP controls live on the dedicated Player ESP tab
	-- flags (global for config save/load)
	ChamsESPEnabled = false
	BillboardESPEnabled = false
	NotifyLowHealthEnabled = false
	-- Use weak keys so entries for players who left are garbage collected
	local PlayerESPData = setmetatable({}, { __mode = "k" })
	-- New toggles for bars (default OFF) - global for config
	ShowHealthBarEnabled = false
	ShowInfectionBarEnabled = false
	-- Configuration variables - global for config
	ChamsFillTransparency = 0.45
	PerformanceModeEnabled = false
	BillboardShowDistance = 5
	-- Slider value for "too close" fade
	NotifyGrabbedPinnedEnabled = false
	-- CONFIG (tweak to taste)
	local BILLBOARD_MAX_DISTANCE = 1000
	-- generous native MaxDistance; script controls visibility
	-- sits above the player's head (matches Self ESP, which renders correctly)
	local HEALTH_BILLBOARD_OFFSET = v3new(0, 3, 0)
	local STUDS_SMOOTH_ALPHA = 0.22
	-- Make the whole billboard smaller per request
	local BILLBOARD_BASE_SIZE = v2new(120, 52)
	local BILLBOARD_ENABLE_DISTANCE = 1000
	-- Max distance to render billboard
	local BILLBOARD_MIN_SCALE = 0.4
	local BILLBOARD_MAX_SCALE = 1.5
	-- Fade animation configuration
	local FADE_DISTANCE_BUFFER = 10
	-- Studs for smooth fade transition
	local function CreatePlayerFollowPart(position)
		local part = Instance.new("Part")
		local _sc2 = _G.getRandomInstanceName and _G.getRandomInstanceName()
		part.Name = _sc2 or "P_" .. math.random(10000, 99999)
		part.Size = v3new(0.2, 0.2, 0.2)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Massless = true
		part.CastShadow = false
		part.CFrame = cfNew(position)
		part.Parent = workspace
		return part
	end
	-- Height BELOW the player where the follow part sits (below the legs).
	local PLAYER_FOLLOW_OFFSET = v3new(0, -6, 0)
	local function RemovePlayerESP(player)
		local data = PlayerESPData[player]
		if not data then
			return
		end
		pcall(function()
			if data.Highlight then
				data.Highlight:Destroy()
			end
			if data.Billboard then
				data.Billboard:Destroy()
			end
			if data.FollowPart then
				data.FollowPart:Destroy()
			end
		end)
		PlayerESPData[player] = nil
	end
	local function CreatePlayerESP(player)
		local char = player.Character
		if not char then
			return
		end
		local hum = char:FindFirstChildWhichIsA("Humanoid")
		if not hum then
			return
		end
		local head = char:FindFirstChild("Head")
		if not head then
			return
		end
		RemovePlayerESP(player)
		local highlight
		if ChamsESPEnabled then
			highlight = Instance.new("Highlight")
			-- Use stealth name for anti-detection
			local _sc2 = _G.getRandomInstanceName and _G.getRandomInstanceName()
			local _sc1 = _sc2
			highlight.Name = if _sc2 then _sc1 else "HL_" .. math.random(10000, 99999)
			highlight.Adornee = char
			highlight.FillColor = c3rgb(0, 255, 0)
			highlight.FillTransparency = ChamsFillTransparency
			highlight.OutlineColor = c3rgb(255, 255, 255)
			highlight.OutlineTransparency = 0
			highlight.Parent = char
		end
		local billboard, espFrame
		-- Declare outside to ensure it's in scope
		local nameLabel, distanceLabel, statusBg, statusLabel, followPart, healthOuter, healthInner, healthLabelInside, infectOuter, infectInner, infectLabelInside
		if BillboardESPEnabled then
			billboard = Instance.new("BillboardGui")
			-- Use stealth name for anti-detection
			local _sc2 = _G.getRandomInstanceName and _G.getRandomInstanceName()
			local _sc1 = _sc2
			billboard.Name = if _sc2 then _sc1 else "BB_" .. math.random(10000, 99999)
			billboard.Adornee = head
			billboard.Size = UDim2.new(0, BILLBOARD_BASE_SIZE.X, 0, BILLBOARD_BASE_SIZE.Y)
			billboard.StudsOffset = HEALTH_BILLBOARD_OFFSET
			billboard.AlwaysOnTop = true
			billboard.LightInfluence = 0
			billboard.MaxDistance = BILLBOARD_MAX_DISTANCE
			billboard.Enabled = true
			followPart = CreatePlayerFollowPart(head.Position + PLAYER_FOLLOW_OFFSET)
			billboard.Adornee = followPart
			billboard.StudsOffset = v3new(0, 0, 0)
			espFrame = Instance.new("Frame")
			-- Use randomized name for anti-detection
			espFrame.Name = "Frame_" .. math.random(10000, 99999)
			espFrame.Size = UDim2.new(1, 0, 1, 0)
			espFrame.BackgroundColor3 = c3rgb(0, 0, 0)
			espFrame.BackgroundTransparency = PerformanceModeEnabled and 1 or 0.6
			espFrame.BorderSizePixel = 0
			-- espFrame will be parented to billboard at end of block (FIX: deferred)
			local uiCorner = Instance.new("UICorner")
			uiCorner.CornerRadius = UDim.new(0, 8)
			uiCorner.Parent = espFrame
			-- Status background (semi-transparent rounded box) - used for center MERCY or full-cover grabbed
			statusBg = Instance.new("Frame")
			-- Use randomized name
			statusBg.Name = "Frame_" .. math.random(10000, 99999)
			statusBg.Size = UDim2.new(0.9, 0, 0.36, 0)
			statusBg.Position = UDim2.new(0.05, 0, 0.32, 0)
			-- centered vertically by default
			statusBg.BackgroundColor3 = c3rgb(0, 0, 0)
			statusBg.BorderSizePixel = 0
			statusBg.BackgroundTransparency = 0.45
			statusBg.Visible = false
			statusBg.Parent = espFrame
			local statusBgCorner = Instance.new("UICorner")
			statusBgCorner.CornerRadius = UDim.new(0, 8)
			statusBgCorner.Parent = statusBg
			-- Status label (centered inside statusBg)
			statusLabel = Instance.new("TextLabel")
			statusLabel.Name = "Status"
			statusLabel.Text = ""
			statusLabel.Size = UDim2.new(1, -8, 1, 0)
			statusLabel.Position = UDim2.new(0, 4, 0, 0)
			statusLabel.BackgroundTransparency = 1
			statusLabel.TextColor3 = c3rgb(255, 255, 255)
			statusLabel.TextStrokeTransparency = 0.3
			statusLabel.TextStrokeColor3 = c3rgb(0, 0, 0)
			statusLabel.TextSize = 16
			statusLabel.Font = Enum.Font.SourceSansBold
			statusLabel.TextWrapped = true
			statusLabel.TextXAlignment = Enum.TextXAlignment.Center
			statusLabel.TextYAlignment = Enum.TextYAlignment.Center
			statusLabel.Visible = false
			statusLabel.Parent = statusBg
			-- Name label (small, above the bars)
			nameLabel = Instance.new("TextLabel")
			nameLabel.Name = "Name"
			nameLabel.Text = player.Name
			nameLabel.Size = UDim2.new(1, 0, 0.14, 0)
			nameLabel.Position = UDim2.new(0, 0, 0.12, 0)
			nameLabel.BackgroundTransparency = 1
			nameLabel.TextColor3 = c3rgb(255, 255, 255)
			nameLabel.TextStrokeTransparency = 0.5
			nameLabel.TextStrokeColor3 = c3rgb(0, 0, 0)
			nameLabel.TextSize = 14
			nameLabel.Font = Enum.Font.SourceSansBold
			nameLabel.TextWrapped = true
			nameLabel.TextXAlignment = Enum.TextXAlignment.Center
			nameLabel.Parent = espFrame
			-- Health BAR (outer frame + inner fill + centered label)
			healthOuter = Instance.new("Frame")
			healthOuter.Name = "HealthOuter"
			healthOuter.Size = UDim2.new(0.9, 0, 0.16, 0)
			-- relative to billboard
			healthOuter.Position = UDim2.new(0.05, 0, 0.4, 0)
			healthOuter.BackgroundColor3 = c3rgb(30, 30, 30)
			healthOuter.BorderSizePixel = 0
			healthOuter.Parent = espFrame
			local healthOuterCorner = Instance.new("UICorner")
			healthOuterCorner.CornerRadius = UDim.new(0, 6)
			healthOuterCorner.Parent = healthOuter
			healthInner = Instance.new("Frame")
			healthInner.Name = "HealthInner"
			healthInner.Size = UDim2.new(0, 0, 1, 0)
			-- will be set per-health percent
			healthInner.Position = UDim2.new(0, 0, 0, 0)
			healthInner.BorderSizePixel = 0
			healthInner.BackgroundColor3 = c3rgb(0, 255, 0)
			healthInner.Parent = healthOuter
			local healthInnerCorner = Instance.new("UICorner")
			healthInnerCorner.CornerRadius = UDim.new(0, 6)
			healthInnerCorner.Parent = healthInner
			healthLabelInside = Instance.new("TextLabel")
			healthLabelInside.Name = "HealthLabelInside"
			healthLabelInside.Text = "100/100"
			healthLabelInside.Size = UDim2.new(1, 0, 1, 0)
			healthLabelInside.Position = UDim2.new(0, 0, 0, 0)
			healthLabelInside.BackgroundTransparency = 1
			healthLabelInside.TextColor3 = c3rgb(255, 255, 255)
			healthLabelInside.TextStrokeTransparency = 0.6
			healthLabelInside.TextStrokeColor3 = c3rgb(0, 0, 0)
			healthLabelInside.TextSize = 12
			healthLabelInside.Font = Enum.Font.SourceSansBold
			healthLabelInside.TextWrapped = false
			healthLabelInside.TextXAlignment = Enum.TextXAlignment.Center
			healthLabelInside.TextYAlignment = Enum.TextYAlignment.Center
			healthLabelInside.Parent = healthOuter
			-- Infection BAR (outer + inner + label)
			infectOuter = Instance.new("Frame")
			infectOuter.Name = "InfectOuter"
			infectOuter.Size = UDim2.new(0.9, 0, 0.16, 0)
			infectOuter.Position = UDim2.new(0.05, 0, 0.6, 0)
			infectOuter.BackgroundColor3 = c3rgb(30, 30, 30)
			infectOuter.BorderSizePixel = 0
			infectOuter.Parent = espFrame
			local infectOuterCorner = Instance.new("UICorner")
			infectOuterCorner.CornerRadius = UDim.new(0, 6)
			infectOuterCorner.Parent = infectOuter
			infectInner = Instance.new("Frame")
			infectInner.Name = "InfectInner"
			infectInner.Size = UDim2.new(0, 0, 1, 0)
			-- will be set by infection percent
			infectInner.Position = UDim2.new(0, 0, 0, 0)
			infectInner.BorderSizePixel = 0
			infectInner.BackgroundColor3 = c3rgb(0, 255, 0)
			infectInner.Parent = infectOuter
			local infectInnerCorner = Instance.new("UICorner")
			infectInnerCorner.CornerRadius = UDim.new(0, 6)
			infectInnerCorner.Parent = infectInner
			infectLabelInside = Instance.new("TextLabel")
			infectLabelInside.Name = "InfectLabelInside"
			infectLabelInside.Text = "0/100"
			infectLabelInside.Size = UDim2.new(1, 0, 1, 0)
			infectLabelInside.Position = UDim2.new(0, 0, 0, 0)
			infectLabelInside.BackgroundTransparency = 1
			infectLabelInside.TextColor3 = c3rgb(255, 255, 255)
			infectLabelInside.TextStrokeTransparency = 0.6
			infectLabelInside.TextStrokeColor3 = c3rgb(0, 0, 0)
			infectLabelInside.TextSize = 12
			infectLabelInside.Font = Enum.Font.SourceSansBold
			infectLabelInside.TextWrapped = false
			infectLabelInside.TextXAlignment = Enum.TextXAlignment.Center
			infectLabelInside.TextYAlignment = Enum.TextYAlignment.Center
			infectLabelInside.Parent = infectOuter
			-- Distance label (moved down a bit)
			distanceLabel = Instance.new("TextLabel")
			distanceLabel.Name = "Distance"
			distanceLabel.Text = "0 studs"
			distanceLabel.Size = UDim2.new(1, 0, 0.12, 0)
			distanceLabel.Position = UDim2.new(0, 0, 0.86, 0)
			distanceLabel.BackgroundTransparency = 1
			distanceLabel.TextColor3 = c3rgb(255, 255, 255)
			distanceLabel.TextStrokeTransparency = 0.5
			distanceLabel.TextStrokeColor3 = c3rgb(0, 0, 0)
			distanceLabel.TextSize = 12
			distanceLabel.Font = Enum.Font.SourceSans
			distanceLabel.TextWrapped = true
			distanceLabel.TextXAlignment = Enum.TextXAlignment.Center
			distanceLabel.Parent = espFrame
			espFrame.Parent = billboard
			-- full sub-tree enters billboard (still detached from workspace)
			-- Parent to the invisible follow part (escapes player-model scans).
			billboard.Parent = followPart
		end
		-- ONE reflow: entire billboard tree enters workspace
		-- Parent other objects to allow easy retrieval
		PlayerESPData[player] = { Char = char, Humanoid = hum, Head = head, Highlight = highlight, Billboard = billboard,
			FollowPart = followPart, ESPFrame = espFrame, NameLabel = nameLabel, HealthOuter = healthOuter,
			HealthInner = healthInner, HealthLabelInside = healthLabelInside, InfectOuter = infectOuter,
			InfectInner = infectInner, InfectLabelInside = infectLabelInside, DistanceLabel = distanceLabel,
			StatusBg = statusBg, StatusLabel = statusLabel, NotifState = nil, LastNotify = 0,
			CurrentStudsOffset = v3new(0, 0, 0), DesiredStudsOffset = v3new(0, 0, 0)
		}
		-- bars & labels (may be nil if billboard disabled)
		-- PROTECT Player ESP visuals from anti-cheat detection
		pcall(function()
			if _G.protectESP then
				if highlight then
					_G.protectESP(highlight)
				end
				if billboard then
					_G.protectESP(billboard)
				end
			end
		end)
		-- ensure initial visibility respects settings
		if PlayerESPData[player].HealthOuter then
			local _sc1 = ShowHealthBarEnabled
			local HealthOuter = PlayerESPData[player].HealthOuter
			if ShowHealthBarEnabled then
				local PlayerESPData_v1 = PlayerESPData
				_sc1 = BillboardESPEnabled
			end
			HealthOuter.Visible = _sc1
		end
		if PlayerESPData[player].InfectOuter then
			local _sc1 = ShowInfectionBarEnabled
			local InfectOuter = PlayerESPData[player].InfectOuter
			if ShowInfectionBarEnabled then
				local PlayerESPData_v1 = PlayerESPData
				_sc1 = BillboardESPEnabled
			end
			InfectOuter.Visible = _sc1
		end
	end
	local function EnsurePlayerBillboard(player)
		if not BillboardESPEnabled then
			return false
		end
		local char = player.Character
		if not char or not char.Parent then
			return false
		end
		local head = char:FindFirstChild("Head")
		if not head then
			return false
		end
		local data = PlayerESPData[player]
		local _sc2_s1 = not data or data.Char ~= char
		local _sc2_s2 = _sc2_s1 or not data.Billboard
		if _sc2_s2 or not data.Billboard.Parent then
			CreatePlayerESP(player)
			data = PlayerESPData[player]
		end
		if data and data.Billboard then
			data.Char = char
			data.Head = head
			-- Ensure the follow part exists, then re-assert the billboard on it.
			local fp = data.FollowPart
			if not fp or not fp.Parent then
				fp = CreatePlayerFollowPart(head.Position + PLAYER_FOLLOW_OFFSET)
				data.FollowPart = fp
			else
				fp.CFrame = cfNew(head.Position + PLAYER_FOLLOW_OFFSET)
			end
			data.Billboard.Adornee = fp
			if data.Billboard.Parent ~= fp then
				data.Billboard.Parent = fp
			end
			data.Billboard.Enabled = true
			return true
		end
		return false
	end
	-- Create/refresh ESP for all existing players immediately (used when enabling)
	local function CreatePlayerESPForAll()
		for _, pl in Players:GetPlayers() do
			if pl ~= LocalPlayer then
				pcall(CreatePlayerESP, pl)
			end
		end
	end
	-- Pre-built Color3 constants  avoids allocating new Color3 objects every update tick
	local C3_WHITE = c3rgb(255, 255, 255)
	-- Per-player health-gradient cache: skip c3rgb when pct hasn't changed enough
	local playerHealthPctCache = setmetatable({}, { __mode = "k" })
	-- Tolerant state check, same contract as the kill-aura side: boolean true,
	-- positive numbers, "true" (any case) and Runner attack states all count.
	-- (Pin keeps its own ~= "None" comparison; only Grabbed uses this.)
	local function espStateIndicatesTrue(v)
		if not v or v.Value == nil then
			return false
		end
		local val = v.Value
		if val == true then
			return true
		end
		local n = tonumber(val)
		if n and n > 0 then
			return true
		end
		local vs = tostring(val)
		if vs:lower() == "true" then
			return true
		end
		if vs == "RunnerAttack" or vs == "RunnerClaw" or vs == "RunnerVomit" then
			return true
		end
		return false
	end
	local function UpdateESPLoop()
		local _sc1 = ChamsESPEnabled
		if not (if ChamsESPEnabled then _sc1 else BillboardESPEnabled) then
			return
		end
		local _sc2 = LocalPlayer and LocalPlayer.Character
		local localChar = _sc2
		local localRoot = _sc2 and localChar:FindFirstChild("HumanoidRootPart")
		if not Workspace.CurrentCamera then
			return
		end
		-- PERFORMANCE: Cache workspace.Players reference once per update cycle
		local wPlayers = Workspace:FindFirstChild("Players")
		-- PERFORMANCE: Compute time() once for pulse animations
		time()
		for _, player in Players:GetPlayers() do
			if player == LocalPlayer then
				continue
			end
			local data = PlayerESPData[player]
			local char = player.Character
			if not char or not char.Parent then
				if data then
					RemovePlayerESP(player)
				end
				continue
			end
			-- Re-create ESP if character changed or components missing
			if not data or data.Char ~= char then
				CreatePlayerESP(player)
				data = PlayerESPData[player]
				if not data then
					continue
				end
			end
			local _sc6 = ChamsESPEnabled
			if ChamsESPEnabled then
				_sc6 = not data.Highlight or not data.Highlight.Parent
			end
			if _sc6 then
				CreatePlayerESP(player)
				data = PlayerESPData[player]
				if not data then
					continue
				end
			end
			if BillboardESPEnabled then
				EnsurePlayerBillboard(player)
				data = PlayerESPData[player]
				if not data or not data.Billboard then
					continue
				end
				-- Hard-repair the render attachment every update.
				local currentHead = char:FindFirstChild("Head")
				if currentHead then
					data.Head = currentHead
					local fp = data.FollowPart
					if not fp or not fp.Parent then
						fp = CreatePlayerFollowPart(currentHead.Position + PLAYER_FOLLOW_OFFSET)
						data.FollowPart = fp
					else
						fp.CFrame = cfNew(currentHead.Position + PLAYER_FOLLOW_OFFSET)
					end
					data.Billboard.Adornee = fp
					if data.Billboard.Parent ~= fp then
						data.Billboard.Parent = fp
					end
					data.Billboard.MaxDistance = BILLBOARD_MAX_DISTANCE
					data.Billboard.Enabled = true
				end
			end
			local hum = data.Humanoid
			if not hum then
				continue
			end
			local health, max
			local okH = true
			if not hum.Parent then
				okH = false
			end
			if okH then
				health = hum.Health
				max = hum.MaxHealth
			end
			if not okH or not health then
				continue
			end
			max = max and max > 0 and max or 1
			local percent = mathClamp(health / max, 0, 1)
			-- Check grabbed/pinned/infected
			local grabbed = false
			local pinned = false
			local infectionLevel = 0
			if wPlayers then
				-- PERF FIX: Cache workspace player folder to avoid FindFirstChild every tick
				local playerFolder = data._wsFolder
				if not playerFolder or not playerFolder.Parent then
					playerFolder = wPlayers:FindFirstChild(player.Name)
					data._wsFolder = playerFolder
				end
				if playerFolder then
					-- PERF FIX: Cache UserStates reference
					local userStates = data._userStates
					if not userStates or not userStates.Parent then
						userStates = playerFolder:FindFirstChild("UserStates")
						data._userStates = userStates
					end
					if userStates then
						local grabbedVal = data._grabbedVal
						if not grabbedVal or not grabbedVal.Parent then
							grabbedVal = userStates:FindFirstChild("Grabbed")
							data._grabbedVal = grabbedVal
						end
						grabbed = espStateIndicatesTrue(grabbedVal)
						local pinVal = data._pinVal
						if not pinVal or not pinVal.Parent then
							pinVal = userStates:FindFirstChild("Pin")
							data._pinVal = pinVal
						end
						local _sc13 = pinVal
						if pinVal then
							local tostring_v1 = tostring
							_sc13 = pinVal.Value
						end
						pinned = tostring(_sc13 or "None") ~= "None"
						local infectedVal = data._infectedVal
						if not infectedVal or not infectedVal.Parent then
							infectedVal = userStates:FindFirstChild("Infected")
							data._infectedVal = infectedVal
						end
						infectionLevel = infectedVal and tonumber(infectedVal.Value) or 0
					end
				end
			end
			-- distance calculation
			local playerRoot = char:FindFirstChild("HumanoidRootPart")
			local dist
			if localRoot and playerRoot then
				dist = (localRoot.Position - playerRoot.Position).Magnitude
			end
			-- CRITICAL FIX: Proper distance-based fade logic
			local fadeFactor = 1
			-- 1 = fully visible, 0 = fully transparent
			local shouldRender = true
			if dist then
				-- Disable if beyond max render distance
				if dist >= BILLBOARD_ENABLE_DISTANCE then
					shouldRender = false
				end
				-- Apply fade effect if within "too close" range (slider)
				if BillboardShowDistance > 0 and dist < BillboardShowDistance then
					local fadeStart = mathMax(BillboardShowDistance - FADE_DISTANCE_BUFFER, 0)
					fadeFactor = if dist <= fadeStart then 0.5 else mathClamp((dist - fadeStart) / (BillboardShowDistance - fadeStart), 0.5, 1)
				end
			end
			----------------------------------------------------------------
			----------------------------------------------------------------
			-- Determine base transparency just for the main background frame
			local isGrabbedPinned = grabbed or pinned
			local _sc9_s1 = isGrabbedPinned or infectionLevel >= 70
			-- if PerformanceModeEnabled => hide only the background frame
			local frameTransparency = (PerformanceModeEnabled and 1 or (_sc9_s1 and 0.4 or 0.6))
				+ (1 - fadeFactor) * 0.5
			-- FIX: Only write background transparency when fadeFactor changed
			local fadeChanged = data._lastFadeFactor ~= fadeFactor
			if fadeChanged then
				data._lastFadeFactor = fadeFactor
			end
			if data.ESPFrame and (fadeChanged or data._lastFrameTrans ~= frameTransparency) then
				data._lastFrameTrans = frameTransparency
				data.ESPFrame.BackgroundTransparency = frameTransparency
			end
			if data.StatusBg and fadeChanged then
				data.StatusBg.BackgroundTransparency = mathClamp((PerformanceModeEnabled and 0.7 or 0.45) + (1 - fadeFactor) * 0.3, 0, 1)
			end
			-- === Bars have their own transparency, independent from PerformanceModeEnabled ===
			if fadeChanged then
				-- Health bar
				if data.HealthOuter then
					local healthOuterTransp = 0.3 + (1 - fadeFactor) * 0.4
					data.HealthOuter.BackgroundTransparency = mathClamp(healthOuterTransp, 0, 1)
				end
				if data.HealthInner then
					local healthInnerTransp = (1 - fadeFactor) * 0.25
					data.HealthInner.BackgroundTransparency = mathClamp(healthInnerTransp, 0, 1)
				end
				if data.HealthLabelInside then
					data.HealthLabelInside.TextTransparency = 1 - fadeFactor
				end
				-- Infection bar
				if data.InfectOuter then
					local infectOuterTransp = 0.3 + (1 - fadeFactor) * 0.4
					data.InfectOuter.BackgroundTransparency = mathClamp(infectOuterTransp, 0, 1)
				end
				if data.InfectInner then
					local infectInnerTransp = (1 - fadeFactor) * 0.25
					data.InfectInner.BackgroundTransparency = mathClamp(infectInnerTransp, 0, 1)
				end
				if data.InfectLabelInside then
					data.InfectLabelInside.TextTransparency = 1 - fadeFactor
				end
			end
			----------------------------------------------------------------
			----------------------------------------------------------------
			-- Guard Visible writes  only write when value changes
			if data.StatusBg and data.StatusBg.Visible then
				data.StatusBg.Visible = false
			end
			if data.StatusLabel and data.StatusLabel.Visible then
				data.StatusLabel.Visible = false
			end
			if data.NameLabel and not data.NameLabel.Visible then
				data.NameLabel.Visible = true
			end
			if data.HealthOuter and data.HealthOuter.Visible ~= ShowHealthBarEnabled then
				data.HealthOuter.Visible = ShowHealthBarEnabled
			end
			if data.InfectOuter and data.InfectOuter.Visible ~= ShowInfectionBarEnabled then
				data.InfectOuter.Visible = ShowInfectionBarEnabled
			end
			if data.DistanceLabel and not data.DistanceLabel.Visible then
				data.DistanceLabel.Visible = true
			end
			-- ESPFrame BackgroundColor3 is always black  no need to reset it every frame
			-- Normal chams (skip gradient write if health hasn't moved >1%)
			if ChamsESPEnabled
				and data.Highlight
				and mathAbs(percent - (playerHealthPctCache[player] or -1)) >= 0.01
			then
				playerHealthPctCache[player] = percent
				local r = mathFloor(255 * (1 - percent))
				local g = mathFloor(255 * percent)
				local healthColor = c3rgb(r, g, 0)
				-- Team ESP: use team color if enabled
				if _G._PlayerESP_TeamESPEnabled and _G._PlayerESP_getTeamColor then
					local tc = _G._PlayerESP_getTeamColor(player)
					if tc then
						data.Highlight.FillColor = tc
						data.Highlight.OutlineColor = tc
					else
						data.Highlight.FillColor = healthColor
						data.Highlight.OutlineColor = C3_WHITE
					end
				else
					data.Highlight.FillColor = healthColor
					data.Highlight.OutlineColor = C3_WHITE
				end
				data.Highlight.FillTransparency = ChamsFillTransparency
			end
			-- Billboard updates
			if not (BillboardESPEnabled and data.Billboard) then
				continue
			end
			-- FIX: Only write .Enabled when it actually changes
			if data.Billboard.Enabled ~= shouldRender then
				data.Billboard.Enabled = shouldRender
			end
			if shouldRender then
				-- Scale calculation
				local scale = 1
				if dist and dist < BILLBOARD_ENABLE_DISTANCE then
					scale = mathClamp(40 / mathMax(dist, 1), BILLBOARD_MIN_SCALE, BILLBOARD_MAX_SCALE)
				end
				-- FIX: Only resize billboard when scale changes by more than 2px
				local w = mathFloor(BILLBOARD_BASE_SIZE.X * scale)
				local h = mathFloor(BILLBOARD_BASE_SIZE.Y * scale)
				if data._lastBBW ~= w or data._lastBBH ~= h then
					data._lastBBW = w
					data._lastBBH = h
					data.Billboard.Size = UDim2.new(0, w, 0, h)
					-- FIX: Only recompute text sizes when billboard size changed
					local baseTextSize = mathMax(mathFloor(12 * scale), 8)
					local nameTextSize = mathMax(mathFloor(14 * scale), 8)
					local statusSize = mathMax(mathFloor(16 * scale), 8)
					if data.StatusLabel then
						data.StatusLabel.TextSize = statusSize
					end
					if data.NameLabel then
						data.NameLabel.TextSize = nameTextSize
					end
					if data.DistanceLabel then
						data.DistanceLabel.TextSize = baseTextSize
					end
					if data.HealthLabelInside then
						data.HealthLabelInside.TextSize = mathMax(baseTextSize - 2, 8)
					end
					if data.InfectLabelInside then
						data.InfectLabelInside.TextSize = mathMax(baseTextSize - 2, 8)
					end
				end
				mathMax(mathFloor(12 * scale), 8)
				-- needed below
				-- FIX: player.Name never changes after join  only write once (first tick it's nil)
				if data.NameLabel and data._nameSet ~= player.Name then
					data._nameSet = player.Name
					data.NameLabel.Text = player.Name
				end
				-- FIX: Only write TextTransparency when fadeFactor actually changes
				if data.NameLabel then
					local newTrans = 1 - fadeFactor
					if data._lastFade ~= newTrans then
						data._lastFade = newTrans
						data.NameLabel.TextTransparency = newTrans
						data.NameLabel.TextStrokeTransparency = 0.5 + (1 - fadeFactor) * 0.5
					end
				end
				-- Health bar update (hide when grabbed/pinned or mercy)
				if data.HealthOuter and data.HealthInner and ShowHealthBarEnabled and not isGrabbedPinned then
					local healthPercent = percent
					data.HealthInner.Size = UDim2.new(percent, 0, 1, 0)
					-- Only recompute gradient color if health changed enough
					if mathAbs(percent - (playerHealthPctCache[player] or -1)) >= 0.01 then
						local healthR = mathFloor(255 * (1 - healthPercent))
						local healthG = mathFloor(255 * healthPercent)
						data.HealthInner.BackgroundColor3 = c3rgb(healthR, healthG, 0)
						if not (ChamsESPEnabled and data.Highlight) then
							playerHealthPctCache[player] = healthPercent
						end
					end
					if data.HealthLabelInside then
						-- PERF FIX #6: Only write .Text when value changes
						local healthText = mathFloor(health) .. "/" .. mathFloor(max)
						if data._lastHealthText ~= healthText then
							data._lastHealthText = healthText
							data.HealthLabelInside.Text = healthText
						end
						-- FIX: TextSize now set only when scale changes (above); skip here
						data.HealthLabelInside.TextTransparency = 1 - fadeFactor
					end
					data.HealthOuter.Visible = true
				elseif data.HealthOuter then
					data.HealthOuter.Visible = false
					if data.HealthInner then
						data.HealthInner.Size = UDim2.new(0, 0, 1, 0)
					end
				end
				-- Infection bar update (hide only when grabbed/pinned; show during mercy)
				if data.InfectOuter and data.InfectInner and ShowInfectionBarEnabled and not isGrabbedPinned then
					local infectPercent = mathClamp((infectionLevel or 0) / 100, 0, 1)
					data.InfectInner.Size = UDim2.new(infectPercent, 0, 1, 0)
					-- Only recompute if infection changed meaningfully
					if mathAbs(infectPercent - (data._lastInfectPct or -1)) >= 0.01 then
						data._lastInfectPct = infectPercent
						local infectR = mathFloor(255 * infectPercent)
						local infectG = mathFloor(255 * (1 - infectPercent))
						data.InfectInner.BackgroundColor3 = c3rgb(infectR, infectG, 0)
					end
					if data.InfectLabelInside then
						-- PERF FIX #6: Only write .Text when value changes
						local infectText = mathFloor(infectionLevel) .. "/100"
						if data._lastInfectText ~= infectText then
							data._lastInfectText = infectText
							data.InfectLabelInside.Text = infectText
						end
						-- FIX: TextSize now set only when scale changes (above); skip here
						data.InfectLabelInside.TextTransparency = 1 - fadeFactor
					end
					data.InfectOuter.Visible = true
				elseif data.InfectOuter then
					data.InfectOuter.Visible = false
					if data.InfectInner then
						data.InfectInner.Size = UDim2.new(0, 0, 1, 0)
					end
				end
				if data.DistanceLabel and data.DistanceLabel.Visible then
					-- PERF: Only rebuild string when distance changes by 1 stud
					local flooredDist = mathFloor(dist or 0)
					if flooredDist ~= (data._lastDist or -1) then
						data._lastDist = flooredDist
						data.DistanceLabel.Text = flooredDist .. " studs"
					end
					data.DistanceLabel.TextTransparency = 1 - fadeFactor
					data.DistanceLabel.TextStrokeTransparency = 0.5 + (1 - fadeFactor) * 0.5
				end
			end
			local curOff = data.CurrentStudsOffset
			if curOff then
				local cx, cy, cz = curOff.X, curOff.Y, curOff.Z
				if cx * cx + cy * cy + cz * cz > 0.0001 then
					curOff = curOff:Lerp(v3new(0, 0, 0), STUDS_SMOOTH_ALPHA)
					data.CurrentStudsOffset = curOff
					data.Billboard.StudsOffset = curOff
				end
			end
		end
	end
	-- PERFORMANCE: Throttle Player ESP updates
	local playerESPLastUpdate = 0
	local PLAYER_ESP_UPDATE_INTERVAL = 0.4
	-- PERF FIX: Increased from 0.25s to 0.4s - ESP updates don't need high frequency, reduces CPU usage significantly
	local playerESPHeartbeatConn
	-- stored so it can be disconnected if needed
	-- ===== DEDICATED PLAYER BILLBOARD FOLLOW LOOP =====
	local playerFollowConn
	local playerFollowLast = 0
	local PLAYER_FOLLOW_INTERVAL = 0.033
	local function UpdatePlayerFollowParts()
		if not BillboardESPEnabled then
			return
		end
		for player, data in PlayerESPData do
			if not (data and data.Billboard and data.Billboard.Parent) then
				continue
			end
			local char = player.Character
			if not (char and char.Parent) then
				continue
			end
			-- PERF: prefer the cached head ref; only re-resolve when stale
			local _sc3 = data.Head and data.Head.Parent and data.Head or char:FindFirstChild("Head")
			local head = _sc3
			if _sc3 and head ~= data.Head then
				data.Head = head
			end
			if head then
				local fp = data.FollowPart
				if not fp or not fp.Parent then
					fp = CreatePlayerFollowPart(head.Position + PLAYER_FOLLOW_OFFSET)
					data.FollowPart = fp
					data.Billboard.Adornee = fp
					data.Billboard.Parent = fp
				else
					fp.CFrame = cfNew(head.Position + PLAYER_FOLLOW_OFFSET)
				end
			end
		end
	end
	local function startPlayerFollowLoop()
		if playerFollowConn then
			return
		end
		playerFollowConn = RunService.Heartbeat:Connect(function()
			local now = time()
			if now - playerFollowLast < PLAYER_FOLLOW_INTERVAL then
				return
			end
			playerFollowLast = now
			UpdatePlayerFollowParts()
		end)
	end
	local function stopPlayerFollowLoop()
		if playerFollowConn then
			playerFollowConn:Disconnect()
			playerFollowConn = nil
		end
	end
	local function startPlayerESPLoop()
		if playerESPHeartbeatConn then
			return
		end
		-- already running
		-- PERF FIX: Only start if at least one ESP type is enabled
		if not ChamsESPEnabled and not BillboardESPEnabled then
			return
		end
		playerESPLastUpdate = 0
		-- reset so first tick runs immediately
		playerESPHeartbeatConn = RunService.Heartbeat:Connect(function()
			local now = time()
			if now - playerESPLastUpdate < PLAYER_ESP_UPDATE_INTERVAL then
				return
			end
			playerESPLastUpdate = now
			UpdateESPLoop()
		end)
		if BillboardESPEnabled then
			startPlayerFollowLoop()
		end
	end
	local function stopPlayerESPLoop()
		stopPlayerFollowLoop()
		if playerESPHeartbeatConn then
			playerESPHeartbeatConn:Disconnect()
			playerESPHeartbeatConn = nil
		end
	end
	_G.KatchiConns = _G.KatchiConns or {}
	if _G.KatchiConns.playerRemoving then
		pcall(function()
			_G.KatchiConns.playerRemoving:Disconnect()
		end)
	end
	if _G.KatchiConns.playerAdded then
		pcall(function()
			_G.KatchiConns.playerAdded:Disconnect()
		end)
	end
	_G.KatchiConns.playerRemoving = Players.PlayerRemoving:Connect(RemovePlayerESP)
	_G.KatchiConns.playerAdded = Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function(char)
			local _sc1 = ChamsESPEnabled
			if not (if ChamsESPEnabled then _sc1 else BillboardESPEnabled) then
				return
			end
			task.spawn(function()
				local hum = char:WaitForChild("Humanoid", 10)
				local head = char:WaitForChild("Head", 10)
				if hum and head and char.Parent and p.Character == char then
					pcall(CreatePlayerESP, p)
				end
			end)
		end)
		task.spawn(function()
			task.wait(0.4)
			local _sc2 = ChamsESPEnabled
			if (if ChamsESPEnabled then _sc2 else BillboardESPEnabled) and p.Character then
				pcall(CreatePlayerESP, p)
			end
		end)
	end)
	Tabs.PlayerESP:CreateSection({ icon = getIcon("player"), name = "Player ESP" });
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("color"),
	name = "Players Chams ESP",
	description = "Show Chams ESP on Players",
	value = false,
	flag = "ChamsESP",
	callback = function(state)
			ChamsESPEnabled = state
			if state then
				startPlayerESPLoop()
				-- PERF FIX: start heartbeat on demand
				CreatePlayerESPForAll()
				Window:Notify({
	title = "Player ESP",
	content = "Player Chams ESP enabled",
	duration = 2,
	icon = getIcon("esp"),
})
			else
				for p in PlayerESPData do
					local data = PlayerESPData[p]
					if data and data.Highlight then
						data.Highlight:Destroy()
						data.Highlight = nil
					end
				end
				-- PERF FIX: stop heartbeat if both ESP types are off
				if not BillboardESPEnabled then
					stopPlayerESPLoop()
				end
				Window:Notify({
	title = "Player ESP",
	content = "Player Chams ESP disabled",
	duration = 2,
	icon = getIcon("esp"),
})
			end
		end,
})
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("player"),
	name = "Players Billboard ESP",
	description = "Show Billboard Text On Players",
	value = false,
	flag = "BillboardESP",
	callback = function(state)
			BillboardESPEnabled = state
			if state then
				for _, player in Players:GetPlayers() do
					if player ~= LocalPlayer and player.Character then
						pcall(function()
							CreatePlayerESP(player)
							EnsurePlayerBillboard(player)
						end)
					end
				end
				startPlayerESPLoop()
				startPlayerFollowLoop()
				pcall(UpdateESPLoop)
				-- Refresh visibility after the rebuild.
				for _, data in PlayerESPData do
					if not data then
						continue
					end
					if data.Billboard then
						-- Re-assert onto the invisible follow part below the player.
						local fp = data.FollowPart
						if not fp or not fp.Parent then
							local char = data.Char
							local _sc2 = char and char:FindFirstChild("Head")
							local head = _sc2
							if _sc2 then
								fp = CreatePlayerFollowPart(head.Position + PLAYER_FOLLOW_OFFSET)
								data.FollowPart = fp
							end
						end
						if fp then
							data.Billboard.Adornee = fp
							data.Billboard.Parent = fp
						end
						data.Billboard.Enabled = true
					end
					if data.HealthOuter then
						data.HealthOuter.Visible = ShowHealthBarEnabled
					end
					if data.InfectOuter then
						data.InfectOuter.Visible = ShowInfectionBarEnabled
					end
				end
				Window:Notify({
	title = "Player ESP",
	content = "Player Billboard ESP enabled",
	duration = 2,
	icon = getIcon("esp"),
})
			else
				for _, data in PlayerESPData do
					if data and data.Billboard then
						data.Billboard.Enabled = false
					end
					if data and data.HealthOuter then
						data.HealthOuter.Visible = false
					end
					if data and data.InfectOuter then
						data.InfectOuter.Visible = false
					end
				end
				if not ChamsESPEnabled then
					stopPlayerESPLoop()
				end
				Window:Notify({
	title = "Player ESP",
	content = "Player Billboard ESP disabled",
	duration = 2,
	icon = getIcon("esp"),
})
			end
		end,
})
	-- ===== SELF ESP SECTION =====
	-- Self ESP controls live on the dedicated Player ESP tab
	local SelfESPEnabled = false
	local SelfBillboardEnabled = false
	local SelfNoBillboardBg = false
	local SelfHealthBarESPEnabled = false
	local SelfInfectionBarESPEnabled = false
	local selfESPData = { Highlight = nil, Billboard = nil, ESPFrame = nil, HealthInner = nil, HealthLabel = nil,
		HealthOuter = nil, InfectionInner = nil, InfectionLabel = nil, InfectionOuter = nil
	}
	local function RemoveSelfESP()
		if selfESPData.Highlight then
			pcall(function()
				selfESPData.Highlight:Destroy()
			end)
			selfESPData.Highlight = nil
		end
		if selfESPData.Billboard then
			pcall(function()
				selfESPData.Billboard:Destroy()
			end)
			selfESPData.Billboard = nil
			selfESPData.ESPFrame = nil
			selfESPData.HealthLabel = nil
			selfESPData.HealthInner = nil
			selfESPData.HealthOuter = nil
			selfESPData.InfectionOuter = nil
			selfESPData.InfectionInner = nil
			selfESPData.InfectionLabel = nil
		end
	end
	local function CreateSelfESP()
		local char = LocalPlayer.Character
		if not char then
			return
		end
		local head = char:FindFirstChild("Head")
		if not head then
			return
		end
		RemoveSelfESP()
		-- Create Highlight (Chams)
		if SelfESPEnabled then
			local hl = Instance.new("Highlight")
			local _sc2 = _G.getRandomInstanceName and _G.getRandomInstanceName()
			hl.Name = _sc2 or "HL_Self_" .. math.random(10000, 99999)
			hl.Adornee = char
			hl.FillColor = c3rgb(0, 200, 255)
			-- Cyan for self
			hl.OutlineColor = c3rgb(255, 255, 255)
			hl.FillTransparency = 0.45
			hl.OutlineTransparency = 0
			hl.Parent = char
			selfESPData.Highlight = hl
			pcall(function()
				if _G.protectESP then
					_G.protectESP(hl)
				end
			end)
		end
		-- Create Billboard (matching Player ESP style)
		if SelfBillboardEnabled then
			-- Compute height: 58 base (name+you) + 20 per bar row enabled
			local bbHeight = 58
			if SelfHealthBarESPEnabled then
				bbHeight = 78
			end
			if SelfInfectionBarESPEnabled then
				bbHeight = bbHeight + 20
			end
			local bb = Instance.new("BillboardGui")
			local _sc2 = _G.getRandomInstanceName and _G.getRandomInstanceName()
			bb.Name = _sc2 or "BB_Self_" .. math.random(10000, 99999)
			bb.Adornee = head
			bb.Size = UDim2.new(0, 160, 0, bbHeight)
			bb.StudsOffset = v3new(0, 3, 0)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.MaxDistance = 150
			-- PERF FIX #7: Do NOT parent yet  build entire child tree first, then parent for ONE reflow.
			selfESPData.Billboard = bb
			local espFrame = Instance.new("Frame")
			espFrame.Name = "Frame_" .. math.random(10000, 99999)
			espFrame.Size = UDim2.new(1, 0, 1, 0)
			espFrame.BackgroundColor3 = c3rgb(0, 0, 0)
			espFrame.BackgroundTransparency = SelfNoBillboardBg and 1 or 0.6
			espFrame.BorderSizePixel = 0
			espFrame.Parent = bb
			selfESPData.ESPFrame = espFrame
			local uiCorner = Instance.new("UICorner")
			uiCorner.CornerRadius = UDim.new(0, 8)
			uiCorner.Parent = espFrame
			-- Name label (absolute pixels for stable layout)
			local nameLabel = Instance.new("TextLabel")
			nameLabel.Name = "Name"
			nameLabel.Text = LocalPlayer.Name
			nameLabel.Size = UDim2.new(1, 0, 0, 20)
			nameLabel.Position = UDim2.new(0, 0, 0, 2)
			nameLabel.BackgroundTransparency = 1
			nameLabel.TextColor3 = c3rgb(0, 255, 255)
			nameLabel.TextStrokeTransparency = 0.5
			nameLabel.TextStrokeColor3 = c3rgb(0, 0, 0)
			nameLabel.TextSize = 16
			nameLabel.Font = Enum.Font.SourceSansBold
			nameLabel.TextWrapped = true
			nameLabel.TextXAlignment = Enum.TextXAlignment.Center
			nameLabel.Parent = espFrame
			-- (YOU) label
			local youLabel = Instance.new("TextLabel")
			youLabel.Name = "YouLabel"
			youLabel.Text = "(YOU)"
			youLabel.Size = UDim2.new(1, 0, 0, 14)
			youLabel.Position = UDim2.new(0, 0, 0, 23)
			youLabel.BackgroundTransparency = 1
			youLabel.TextColor3 = c3rgb(180, 255, 255)
			youLabel.TextStrokeTransparency = 0.5
			youLabel.TextStrokeColor3 = c3rgb(0, 0, 0)
			youLabel.TextSize = 13
			youLabel.Font = Enum.Font.SourceSans
			youLabel.TextWrapped = true
			youLabel.TextXAlignment = Enum.TextXAlignment.Center
			youLabel.Parent = espFrame
			--  Health Bar row (inside billboard)
			-- pixels from top of frame
			local healthOuter = Instance.new("Frame")
			healthOuter.Name = "HealthOuter"
			healthOuter.Size = UDim2.new(0, 144, 0, 15)
			healthOuter.Position = UDim2.new(0, 8, 0, 40)
			healthOuter.BackgroundColor3 = c3rgb(30, 30, 30)
			healthOuter.BorderSizePixel = 0
			healthOuter.Visible = SelfHealthBarESPEnabled
			healthOuter.Parent = espFrame
			Instance.new("UICorner", healthOuter).CornerRadius = UDim.new(0, 5)
			selfESPData.HealthOuter = healthOuter
			local healthInner = Instance.new("Frame")
			healthInner.Name = "HealthInner"
			healthInner.Size = UDim2.new(1, 0, 1, 0)
			healthInner.BorderSizePixel = 0
			healthInner.BackgroundColor3 = c3rgb(0, 255, 0)
			healthInner.Parent = healthOuter
			Instance.new("UICorner", healthInner).CornerRadius = UDim.new(0, 5)
			selfESPData.HealthInner = healthInner
			local healthLabel = Instance.new("TextLabel")
			healthLabel.Name = "HealthLabelInside"
			healthLabel.Text = "100/100"
			healthLabel.Size = UDim2.new(1, 0, 1, 0)
			healthLabel.BackgroundTransparency = 1
			healthLabel.TextColor3 = c3rgb(255, 255, 255)
			healthLabel.TextStrokeTransparency = 0.6
			healthLabel.TextStrokeColor3 = c3rgb(0, 0, 0)
			healthLabel.TextSize = 11
			healthLabel.Font = Enum.Font.SourceSansBold
			healthLabel.TextWrapped = false
			healthLabel.TextXAlignment = Enum.TextXAlignment.Center
			healthLabel.TextYAlignment = Enum.TextYAlignment.Center
			healthLabel.Parent = healthOuter
			selfESPData.HealthLabel = healthLabel
			--  Infection Bar row (inside billboard, below health bar)
			local infRowY = 40 + (SelfHealthBarESPEnabled and 18 or 0)
			local infOuter = Instance.new("Frame")
			infOuter.Name = "InfectionOuter"
			infOuter.Size = UDim2.new(0, 144, 0, 15)
			infOuter.Position = UDim2.new(0, 8, 0, infRowY)
			infOuter.BackgroundColor3 = c3rgb(30, 30, 30)
			infOuter.BorderSizePixel = 0
			infOuter.Visible = SelfInfectionBarESPEnabled
			infOuter.Parent = espFrame
			Instance.new("UICorner", infOuter).CornerRadius = UDim.new(0, 5)
			selfESPData.InfectionOuter = infOuter
			local infInner = Instance.new("Frame")
			infInner.Name = "InfInner"
			infInner.Size = UDim2.new(0, 0, 1, 0)
			infInner.BackgroundColor3 = c3rgb(0, 220, 80)
			infInner.BorderSizePixel = 0
			infInner.Parent = infOuter
			Instance.new("UICorner", infInner).CornerRadius = UDim.new(0, 5)
			selfESPData.InfectionInner = infInner
			local infLabel = Instance.new("TextLabel")
			infLabel.Name = "InfLabel"
			infLabel.Size = UDim2.new(1, 0, 1, 0)
			infLabel.BackgroundTransparency = 1
			infLabel.Text = "0%"
			infLabel.TextColor3 = c3rgb(200, 255, 200)
			infLabel.TextStrokeTransparency = 0.5
			infLabel.TextStrokeColor3 = c3rgb(0, 0, 0)
			infLabel.TextSize = 10
			infLabel.Font = Enum.Font.SourceSansBold
			infLabel.TextXAlignment = Enum.TextXAlignment.Center
			infLabel.TextYAlignment = Enum.TextYAlignment.Center
			infLabel.Parent = infOuter
			selfESPData.InfectionLabel = infLabel
			pcall(function()
				if _G.protectESP then
					_G.protectESP(bb)
				end
			end)
			-- PERF FIX #7: Parent billboard LAST  entire sub-tree enters workspace in ONE reflow.
			bb.Parent = head
		end
	end
	-- end of CreateSelfESP
	-- Update self health display (event-driven: no polling loop, no redundant writes)
	local selfHealthConn
	local selfLastHealthPct = -1
	-- cached to skip redundant Color3/Size writes
	local COLOR_GREEN = c3rgb(0, 255, 0)
	local COLOR_YELLOW = c3rgb(255, 255, 0)
	local COLOR_RED = c3rgb(255, 0, 0)
	local COLOR_WHITE = c3rgb(255, 255, 255)
	local function UpdateSelfHealth(hum)
		if not SelfBillboardEnabled then
			return
		end
		if not selfESPData.HealthLabel then
			return
		end
		local health = mathFloor(hum.Health)
		local maxHealth = mathFloor(hum.MaxHealth)
		local pct = mathClamp(hum.Health / mathMax(maxHealth, 1), 0, 1)
		if mathAbs(pct - selfLastHealthPct) < 0.005 then
			return
		end
		selfLastHealthPct = pct
		selfESPData.HealthLabel.Text = health .. "/" .. maxHealth
		if selfESPData.HealthInner then
			selfESPData.HealthInner.Size = UDim2.new(pct, 0, 1, 0)
			local HealthInner = selfESPData.HealthInner
			local _sc1 = pct > 0.5 and COLOR_GREEN
			HealthInner.BackgroundColor3 = _sc1 or pct > 0.25 and COLOR_YELLOW or COLOR_RED
		end
		selfESPData.HealthLabel.TextColor3 = COLOR_WHITE
	end
	-- Infection bar update (polls every 0.5s since Infected value may not fire events)
	local selfLastInfectionPct = -1
	local COLOR_INFECT_LOW = c3rgb(0, 220, 80)
	local COLOR_INFECT_MID = c3rgb(200, 100, 255)
	local COLOR_INFECT_HIGH = c3rgb(255, 30, 30)
	local COLOR_INFECT_TXT_LO = c3rgb(200, 255, 200)
	local COLOR_INFECT_TXT_HI = c3rgb(255, 200, 255)
	local function UpdateSelfInfection()
		if not SelfInfectionBarESPEnabled then
			return
		end
		if not selfESPData.InfectionInner or not selfESPData.InfectionLabel then
			return
		end
		-- Infected lives under Workspace.Players.<name>.UserStates (verified live:
		-- NumberValue). Fall back through the other two known locations.
		-- (Single-threaded between check and read, so the guarded lookups cannot
		-- throw the way the old pcall wrapper assumed.)
		local rawVal
		local wsPlayers = Workspace:FindFirstChild("Players")
		local _sc2 = wsPlayers and wsPlayers:FindFirstChild(LocalPlayer.Name)
		local wsP = _sc2
		local _sc3 = _sc2 and wsP:FindFirstChild("UserStates")
		local wsStates = _sc3
		local _sc4 = _sc3 and wsStates:FindFirstChild("Infected")
		local inf = _sc4
		if _sc4 then
			rawVal = inf.Value
		end
		if rawVal == nil and LocalPlayer:FindFirstChild("UserStates") then
			inf = LocalPlayer.UserStates:FindFirstChild("Infected")
			if inf then
				rawVal = inf.Value
			end
		end
		if rawVal == nil and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("UserStates") then
			inf = LocalPlayer.Character.UserStates:FindFirstChild("Infected")
			if inf then
				rawVal = inf.Value
			end
		end
		local numeric = tonumber(rawVal) or (rawVal == true and 100 or 0)
		local numeric_s1 = mathClamp(numeric, 0, 100)
		local pct = numeric_s1 / 100
		if mathAbs(pct - selfLastInfectionPct) < 0.005 then
			return
		end
		selfLastInfectionPct = pct
		selfESPData.InfectionInner.Size = UDim2.new(pct, 0, 1, 0)
		if pct <= 0.5 then
			selfESPData.InfectionInner.BackgroundColor3 = COLOR_INFECT_LOW:Lerp(COLOR_INFECT_MID, pct * 2)
		else
			selfESPData.InfectionInner.BackgroundColor3 = COLOR_INFECT_MID:Lerp(COLOR_INFECT_HIGH, (pct - 0.5) * 2)
		end
		selfESPData.InfectionLabel.Text = "" .. mathFloor(numeric_s1) .. "%"
		selfESPData.InfectionLabel.TextColor3 = pct < 0.5 and COLOR_INFECT_TXT_LO or COLOR_INFECT_TXT_HI
	end
	local selfInfectionEspLoopRunning = false
	local selfInfectionEspLoopThread
	local function stopSelfInfectionEspLoop()
		selfInfectionEspLoopRunning = false
		if selfInfectionEspLoopThread then
			pcall(function()
				task.cancel(selfInfectionEspLoopThread)
			end)
			selfInfectionEspLoopThread = nil
		end
	end
	_G.KatchiStopSelfInfectionEspLoop = stopSelfInfectionEspLoop
	local function startSelfInfectionEspLoop()
		if selfInfectionEspLoopThread then
			return
		end
		selfInfectionEspLoopRunning = true
		selfInfectionEspLoopThread = task.spawn(function()
			while selfInfectionEspLoopRunning and SelfInfectionBarESPEnabled do
				pcall(UpdateSelfInfection)
				task.wait(0.5)
			end
			selfInfectionEspLoopThread = nil
		end)
	end
	local function BindSelfHealthEvents()
		if selfHealthConn then
			selfHealthConn:Disconnect()
			selfHealthConn = nil
		end
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			UpdateSelfHealth(hum)
			-- immediate refresh
			selfHealthConn = hum.HealthChanged:Connect(function()
				UpdateSelfHealth(hum)
			end)
		end
	end
	-- Bind now for the current character, and re-bind on respawn
	BindSelfHealthEvents()
	_G.KatchiConns = _G.KatchiConns or {}
	if _G.KatchiConns.selfHealthRespawn then
		pcall(function()
			_G.KatchiConns.selfHealthRespawn:Disconnect()
		end)
	end
	_G.KatchiConns.selfHealthRespawn = LocalPlayer.CharacterAdded:Connect(function(char)
		selfLastHealthPct = -1
		-- wait for Humanoid to exist before binding
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then
			BindSelfHealthEvents()
		end
	end)
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("color"),
	name = "Self Highlight ESP",
	description = "Show cyan highlight on yourself",
	value = false,
	flag = "SelfHighlight",
	callback = function(state)
			SelfESPEnabled = state
			if state then
				CreateSelfESP()
				Window:Notify({
	title = "Self ESP",
	content = "Self Highlight enabled",
	duration = 2,
	icon = getIcon("esp"),
})
			elseif selfESPData.Highlight then
				pcall(function()
					selfESPData.Highlight:Destroy()
				end)
				selfESPData.Highlight = nil
			end
		end,
})
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("target"),
	name = "Self Billboard ESP",
	description = "Show billboard with your name and health",
	value = false,
	flag = "SelfBillboard",
	callback = function(state)
			SelfBillboardEnabled = state
			if state then
				CreateSelfESP()
				Window:Notify({
	title = "Self ESP",
	content = "Self Billboard enabled",
	duration = 2,
	icon = getIcon("esp"),
})
			elseif selfESPData.Billboard then
				pcall(function()
					selfESPData.Billboard:Destroy()
				end)
				selfESPData.Billboard = nil
				selfESPData.HealthLabel = nil
			end
		end,
})
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("target"),
	name = "No Billboard Background",
	description = "Removes the dark background from your self billboard",
	value = false,
	flag = "NoBillboardBg",
	callback = function(state)
			SelfNoBillboardBg = state
			if selfESPData.ESPFrame then
				selfESPData.ESPFrame.BackgroundTransparency = state and 1 or 0.6
			end
		end,
})
	local selfESPCharConnection
	local function setupSelfESPCharConnection()
		if selfESPCharConnection then
			pcall(function()
				selfESPCharConnection:Disconnect()
			end)
		end
		selfESPCharConnection = LocalPlayer.CharacterAdded:Connect(function()
			task.wait(1)
			-- Wait for character to fully load
			selfLastInfectionPct = -1
			if SelfESPEnabled or SelfBillboardEnabled or SelfHealthBarESPEnabled or SelfInfectionBarESPEnabled then
				CreateSelfESP()
			end
		end)
	end
	setupSelfESPCharConnection()
	-- Helper: recalculate billboard height and reposition infection row
	local function RefreshBillboardLayout()
		if not selfESPData.Billboard then
			return
		end
		local bbHeight = 58
		if SelfHealthBarESPEnabled then
			bbHeight = 78
		end
		if SelfInfectionBarESPEnabled then
			bbHeight = bbHeight + 20
		end
		selfESPData.Billboard.Size = UDim2.new(0, 160, 0, bbHeight)
		-- Reposition infection bar based on whether health bar is above it
		if selfESPData.InfectionOuter then
			local infRowY = 40 + (SelfHealthBarESPEnabled and 18 or 0)
			selfESPData.InfectionOuter.Position = UDim2.new(0, 8, 0, infRowY)
		end
	end
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("heart"),
	name = "Health Bar ESP",
	description = "Show your HP bar inside the self billboard",
	value = false,
	flag = "HealthBar",
	callback = function(state)
			SelfHealthBarESPEnabled = state
			selfLastHealthPct = -1
			if selfESPData.HealthOuter then
				-- Billboard exists: just toggle visibility + resize
				selfESPData.HealthOuter.Visible = state
				RefreshBillboardLayout()
				if state then
					-- Force an immediate health update
					local char = LocalPlayer.Character
					local _sc1 = char and char:FindFirstChildOfClass("Humanoid")
					local hum = _sc1
					if _sc1 then
						UpdateSelfHealth(hum)
					end
				end
			elseif SelfBillboardEnabled then
				-- Billboard not built yet  create it
				CreateSelfESP()
			end
		end,
})
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("target"),
	name = "Infection Bar ESP",
	description = "Show your infection level inside the self billboard",
	value = false,
	flag = "InfectionBar",
	callback = function(state)
			SelfInfectionBarESPEnabled = state
			selfLastInfectionPct = -1
			if state then
				startSelfInfectionEspLoop()
			else
				stopSelfInfectionEspLoop()
			end
			if selfESPData.InfectionOuter then
				-- Billboard exists: just toggle visibility + resize
				selfESPData.InfectionOuter.Visible = state
				RefreshBillboardLayout()
				if state then
					pcall(UpdateSelfInfection)
				end
			elseif SelfBillboardEnabled then
				CreateSelfESP()
			end
		end,
})
	-- ===== SETTINGS =====
	-- Player ESP settings live on the dedicated Player ESP tab
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("target"),
	name = "Notify Grabbed and Pinned Players",
	description = "Notifies when a player is grabbed or pinned, and shows in chams and billboard.",
	value = false,
	flag = "NotifyGrabbedPinned",
	callback = function(state)
			NotifyGrabbedPinnedEnabled = state
			Window:Notify({
	title = "Grabbed/Pinned Monitor",
	content = "Grabbed/Pinned monitor " .. (state and "ON" or "OFF"),
	duration = 2,
	icon = state and "eye" or "eye-off",
})
		end,
})
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("heart"),
	name = "Show Health Bar",
	description = "Shows Health Bar On BillBoard",
	value = false,
	flag = "ShowHealthBar",
	callback = function(state)
			ShowHealthBarEnabled = state
			Window:Notify({
	title = "Health Bar",
	content = state and "Health bar ON" or "Health bar OFF",
	duration = 2,
	icon = state and "heart" or "heart-off",
})
			-- update existing billboards immediately
			for _, data in PlayerESPData do
				if data and data.HealthOuter then
					local _sc2 = state
					local HealthOuter = data.HealthOuter
					if state then
						_sc2 = data.Billboard
					end
					if _sc2 then
						_sc2 = data.Billboard.Enabled
					end
					if _sc2 then
						_sc2 = not data.StatusLabel or not data.StatusLabel.Visible
					end
					HealthOuter.Visible = _sc2
				end
			end
		end,
})
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("send"),
	name = "Show Infection Bar",
	description = "Shows Infection Bar In BillBoard",
	value = false,
	flag = "ShowInfectionBar",
	callback = function(state)
			ShowInfectionBarEnabled = state
			Window:Notify({
	title = "Infection Bar",
	content = state and "Infection bar ON" or "Infection bar OFF",
	duration = 2,
	icon = state and "thermometer" or "thermometer-off",
})
			for _, data in PlayerESPData do
				if data and data.InfectOuter then
					local _sc2 = state
					local InfectOuter = data.InfectOuter
					if state then
						_sc2 = data.Billboard
					end
					if _sc2 then
						_sc2 = data.Billboard.Enabled
					end
					if _sc2 then
						_sc2 = not data.StatusLabel or not data.StatusLabel.Visible
					end
					InfectOuter.Visible = _sc2
				end
			end
		end,
})
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("heart"),
	name = "Notify Low Health Players",
	description = "Notify when players reach Low / Dying health",
	value = false,
	flag = "NotifyLowHealth",
	callback = function(state)
			NotifyLowHealthEnabled = state
			Window:Notify({
	title = "Low Health Notify",
	content = state and "Low health notifications ON" or "Low health notifications OFF",
	duration = 2,
	icon = state and "bell" or "bell-off",
})
		end,
})
	-- Team ESP Toggle
	local TeamESPEnabled = false
	local TeamESPColors = {}
	-- [teamName] = Color3
	-- Generate consistent colors for teams
	local function getTeamColor(player)
		if not player or not player.Team then
			return nil
		end
		local team = player.Team
		-- Use the team's actual TeamColor (BrickColor) if available
		local ok, color = pcall(function()
			return team.TeamColor.Color
		end)
		if ok and color then
			return color
		end
		-- Fallback: hash team name to a color
		local name = team.Name
		if not TeamESPColors[name] then
			local hash = 0
			for i = 1, #name do
				hash = hash + string.byte(name, i) * (i * 7)
			end
			local hue = hash % 360 / 360
			TeamESPColors[name] = Color3.fromHSV(hue, 0.8, 1)
		end
		return TeamESPColors[name]
	end
	-- Make getTeamColor accessible to UpdateESPLoop
	_G._PlayerESP_TeamESPEnabled = false
	_G._PlayerESP_getTeamColor = getTeamColor
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("player"),
	name = "Team ESP",
	description = "Color players by their team. Overrides health-based chams color.",
	value = false,
	flag = "TeamESP",
	callback = function(state)
			TeamESPEnabled = state
			_G._PlayerESP_TeamESPEnabled = state
			Window:Notify({
	title = "Team ESP",
	content = state and "Team colors ON" or "Team colors OFF",
	duration = 2,
	icon = state and "users" or "users",
})
			-- Update existing highlights immediately
			if ChamsESPEnabled then
				for player, data in PlayerESPData do
					if data.Highlight and player ~= LocalPlayer and state then
						local tc = getTeamColor(player)
						if tc then
							data.Highlight.FillColor = tc
							data.Highlight.OutlineColor = tc
						end
					end
				end
			end
		end,
})
	-- Performance Mode Toggle
	Tabs.PlayerESP:CreateToggle({ icon = getIcon("target"),
	name = "No billboard Background",
	description = "Removes billboard background",
	value = true,
	flag = "NoBillboardBgPlayers",
	callback = function(state)
			PerformanceModeEnabled = state
			-- Update existing billboards immediately (only touch backgrounds, not bars)
			for _, data in PlayerESPData do
				if data.ESPFrame then
					data.ESPFrame.BackgroundTransparency = state and 1 or 0.6
				end
				if data.StatusBg then
					data.StatusBg.BackgroundTransparency = state and 0.7 or 0.45
				end
			end
			Window:Notify({
	title = "Billboard",
	content = state and "Billboard Background hidden" or "Billboard Background shown.",
	duration = 2,
	icon = state and "zap" or "zap-off",
})
		end,
})
	-- Billboard Distance Slider
	Tabs.PlayerESP:CreateSlider({ icon = getIcon("zap"),
	name = "Billboard Showing Distance",
	description = "Hide billboard when closer than this distance",
	range = { 5, 50 },
	increment = 0.1,
	value = 5,
	flag = "BillboardDist",
	callback = function(value)
			-- Clamp value to avoid edge cases
			BillboardShowDistance = mathClamp(value, 0, 100)
		end,
})
	-- Player Chams Transparency Slider
	Tabs.PlayerESP:CreateSlider({ icon = getIcon("combat"),
	name = "Chams Transparency",
	description = "Controls the transparency of player chams/highlights",
	range = { 0, 1 },
	increment = 0.01,
	value = 0.45,
	flag = "PlayerChamsTransparency",
	callback = function(value)
			local transparency = mathClamp(value, 0, 1)
			ChamsFillTransparency = transparency
			-- <-- update global
			-- Update existing player highlights
			for _, data in PlayerESPData do
				if data.Highlight then
					data.Highlight.FillTransparency = transparency
				end
			end
		end,
})
end
-- end of Players Tab
-- // Headless Horseman (Events tab — right groupbox)
do
	local Camera = Workspace.CurrentCamera
	-- Headless features live in Tabs.EventsHeadless now.
	-- State
	HeadlessESPEnabled = _G.HeadlessESPEnabled or false
	HeadlessSilentAimEnabled = _G.HeadlessSilentAimEnabled or false
	-- Use weak keys so destroyed models get garbage collected
	local highlightInstances = setmetatable({}, { __mode = "k" })
	-- model -> Highlight
	-- separate ESP heartbeat connection so it isn't accidentally disconnected
	local espHeartbeatConn
	local function safeDestroy(obj)
		pcall(function()
			if obj then
				obj:Destroy()
			end
		end)
	end
	local _headlessFallbackFailCount = 0
	local _headlessFallbackNextRetry = 0
	local function findHeadlessBossModel()
		local rootNames = { "Sleepy Hollow", "SleepyHollow", "Sleepy_Hollow" }
		for _, rn in rootNames do
			local root = Workspace:FindFirstChild(rn)
			if not root then
				continue
			end
			local _sc1_s1 = root:FindFirstChild("Modes") or root:FindFirstChild("modes")
			local modes = _sc1_s1
			if _sc1_s1 then
				local _sc2_s1 = modes:FindFirstChild("Boss") or modes:FindFirstChild("boss")
				local bossFolder = _sc2_s1
				if _sc2_s1 then
					local _sc3_s1 = bossFolder:FindFirstChild("HeadlessHorsemanBoss")
						or bossFolder:FindFirstChild("HeadlessHorseman")
					local hh = _sc3_s1
					if _sc3_s1 then
						_headlessFallbackFailCount = 0
						return hh
					end
				end
				do
					local _sc3_s1 = modes:FindFirstChild("HeadlessHorsemanBoss")
						or modes:FindFirstChild("HeadlessHorseman")
					local hh2 = _sc3_s1
					if _sc3_s1 then
						_headlessFallbackFailCount = 0
						return hh2
					end
				end
			end
			do
				local _sc2_s1 = root:FindFirstChild("HeadlessHorsemanBoss") or root:FindFirstChild("HeadlessHorseman")
				local hh3 = _sc2_s1
				if _sc2_s1 then
					_headlessFallbackFailCount = 0
					return hh3
				end
			end
		end
		do
			local _sc1_s1 = Workspace:FindFirstChild("HeadlessHorsemanBoss")
				or Workspace:FindFirstChild("HeadlessHorseman")
			local top = _sc1_s1
			if _sc1_s1 then
				_headlessFallbackFailCount = 0
				return top
			end
		end
		local now = time()
		if _headlessFallbackFailCount >= 3 then
			if now < _headlessFallbackNextRetry then
				return nil
			end
			-- cooldown expired, try once more
			_headlessFallbackFailCount = 0
		end
		local zombiesFolder = Workspace:FindFirstChild("Zombies")
		for _, desc in (zombiesFolder or Workspace):GetDescendants() do
			if desc:IsA("Model") and desc:FindFirstChild("ZOMBIE_HITBOX") then
				_headlessFallbackFailCount = 0
				return desc
			end
		end
		-- Not found  increment failure counter and set cooldown
		_headlessFallbackFailCount = _headlessFallbackFailCount + 1
		if _headlessFallbackFailCount >= 3 then
			_headlessFallbackNextRetry = now + 30
		end
		-- wait 30s before trying again
		return nil
	end
	-- Heartbeat: manage ESP highlights (keeps reference to camera updated)
	local headlessLastCheck = 0
	local headlessCachedModel
	local HEADLESS_CHECK_INTERVAL = 0.5
	-- Only search for boss every 0.5 seconds instead of every frame
	local headlessEspCleanupFrame = 0
	local ESP_CLEANUP_INTERVAL = 30
	-- Only clean highlight table every ~0.5s (30 heartbeat frames)
	local function clearHeadlessESP()
		if tableHasEntries(highlightInstances) then
			for model, h in highlightInstances do
				safeDestroy(h)
				highlightInstances[model] = nil
			end
		end
		headlessCachedModel = nil
	end
	local function stopHeadlessESPHeartbeat()
		if espHeartbeatConn then
			pcall(function()
				espHeartbeatConn:Disconnect()
			end)
			espHeartbeatConn = nil
		end
		headlessEspCleanupFrame = 0
		clearHeadlessESP()
	end
	local function startHeadlessESPHeartbeat()
		if espHeartbeatConn then
			return
		end
		headlessEspCleanupFrame = 0
		espHeartbeatConn = RunService.Heartbeat:Connect(function()
			Camera = Workspace.CurrentCamera or Camera
			headlessEspCleanupFrame = headlessEspCleanupFrame + 1
			if headlessEspCleanupFrame >= ESP_CLEANUP_INTERVAL then
				headlessEspCleanupFrame = 0
				for model, h in highlightInstances do
					local _sc1 = not model
					_sc1 = _sc1 or not model.Parent
					if not _sc1 then
						_sc1 = h and not h.Parent
					end
					if _sc1 then
						safeDestroy(h)
						highlightInstances[model] = nil
					end
				end
			end
			do
				local now = time()
				if now - headlessLastCheck > HEADLESS_CHECK_INTERVAL
					or not headlessCachedModel
					or not headlessCachedModel.Parent
				then
					headlessLastCheck = now
					headlessCachedModel = findHeadlessBossModel()
				end
			end
			local hhModel = headlessCachedModel
			if not headlessCachedModel then
				clearHeadlessESP()
				return
			end
			if not highlightInstances[hhModel] then
				local h = Instance.new("Highlight")
				local _sc3 = _G.getRandomInstanceName and _G.getRandomInstanceName()
				h.Name = _sc3 or "HL_" .. math.random(10000, 99999)
				h.FillColor = c3rgb(255, 100, 100)
				h.OutlineColor = c3rgb(255, 255, 255)
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.Parent = hhModel
				highlightInstances[hhModel] = h
			end
		end)
	end
	local function refreshHeadlessESPHeartbeat()
		if HeadlessESPEnabled then
			startHeadlessESPHeartbeat()
		else
			stopHeadlessESPHeartbeat()
		end
	end
	task.defer(function()
		task.wait(1.5)
		-- Stagger start
		refreshHeadlessESPHeartbeat()
	end)
	-- safe helper to locate hitbox part (ZOMBIE_HITBOX)
	local _aimCachedModel, _aimCachedHitbox
	local function getHeadlessHitbox()
		local model = findHeadlessBossModel()
		if not model then
			_aimCachedModel = nil
			_aimCachedHitbox = nil
			return nil
		end
		if model == _aimCachedModel and _aimCachedHitbox and _aimCachedHitbox.Parent then
			return _aimCachedHitbox
		end
		local hh = model:FindFirstChild("HeadlessHorseman") or model
		local found
		if hh and hh:FindFirstChild("ZOMBIE_HITBOX") then
			found = hh:FindFirstChild("ZOMBIE_HITBOX")
		elseif model:FindFirstChild("ZOMBIE_HITBOX") then
			found = model:FindFirstChild("ZOMBIE_HITBOX")
		else
			-- fallback: search children
			for _, child in model:GetDescendants() do
				if child:IsA("BasePart") and child.Name == "ZOMBIE_HITBOX" then
					found = child
					break
				end
			end
		end
		_aimCachedModel = model
		_aimCachedHitbox = found
		return found
	end
	-- Headless targeting for Silent Aim (guns): the boss resolves through
	-- findHeadlessBossModel/getHeadlessHitbox above; selection happens in the
	-- Silent Aim loop via HeadlessSilentAimEnabled below.
	_G.KatchiFindHeadlessBoss = findHeadlessBossModel
	_G.KatchiGetHeadlessHitbox = getHeadlessHitbox
	-- Aimlock removed: Headless now uses the main Silent Aim (guns) instead.
	-- See the Headless Silent Aim toggle in the Events tab UI below.
	-- Events tab — Headless Horseman groupbox, right side)
	local HeadlessBox = Tabs.EventsHeadless
	Tabs.Events:CreateSection({ icon = getIcon("ghost"), name = "Headless Horseman" });
	local HeadlessSilentAimToggle = Tabs.EventsHeadless:CreateToggle({ icon = getIcon("ghost"),
	name = "Headless Silent Aim",
	description = "silent aim for headless horseman.",
	value = HeadlessSilentAimEnabled,
	flag = "HeadlessSilentAim",
	callback = function(state)
			HeadlessSilentAimEnabled = state
			_G.HeadlessSilentAimEnabled = state
			pcall(function()
				if type(_G.KatchiSetupSilentAimHooks) == "function" then
					_G.KatchiSetupSilentAimHooks()
				end
				if type(_G.KatchiRefreshSilentAimLoop) == "function" then
					_G.KatchiRefreshSilentAimLoop()
				end
			end)
			Window:Notify({
	title = "Headless Silent Aim",
	content = state and "Enabled (+0.2 prediction)" or "Disabled",
	duration = 2,
	icon = state and "crosshair" or "x",
})
		end,
})
	Toggles["HeadlessSilentAim"] = HeadlessSilentAimToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.HeadlessSilentAim = HeadlessSilentAimToggle
	Tabs.EventsHeadless:CreateToggle({ icon = getIcon("target"),
	name = "Headless Horseman ESP",
	description = "Highlight the Headless Horseman boss",
	value = HeadlessESPEnabled,
	flag = "HeadlessESP",
	callback = function(state)
			HeadlessESPEnabled = state
			refreshHeadlessESPHeartbeat()
			Window:Notify({
	title = "Headless ESP",
	content = state and "Headless Horseman ESP Enabled" or "Headless Horseman ESP Disabled",
	duration = 2,
	icon = state and "eye" or "eye-off",
})
		end,
})
	-- Cleanup entrypoint (ESP only; silent aim state is owned by the gun tab)
	local function cleanup()
		if espHeartbeatConn then
			pcall(function()
				espHeartbeatConn:Disconnect()
			end)
			espHeartbeatConn = nil
		end
		for model, h in highlightInstances do
			safeDestroy(h)
			highlightInstances[model] = nil
		end
	end
	_G.KatchiHeadlessAimlockCleanup = cleanup
end
-- end of Headless Horseman (Events tab)
-- ===== MISC TAB =====
do
	-- // Utilities Tab
	local MiscTab = Tabs.Misc
	local ServerModifiersSection = (function() Tabs.Misc:CreateSection({ icon = getIcon("link"), name = "Server" }); return Tabs.Misc end)();
	-- === Voivode Purchase ===
	Tabs.Misc:CreateButton({ icon = getIcon("skull"),
	name = "Get Voivode",
	description = "Purchase the Voivode item from the server",
	callback = function()
			pcall(function()
				local events = ReplicatedStorage:FindFirstChild("Events")
				local _sc1 = events and events:FindFirstChild("Customize")
				local customize = _sc1
				local _sc2 = _sc1 and customize:FindFirstChild("PurchaseEvent")
				local purchaseEvent = _sc2
				if _sc2 then
					purchaseEvent:FireServer("Voivode")
				end
			end)
			Window:Notify({
	title = "Server Modifiers",
	content = "Voivode purchase requested!",
	duration = 2,
	icon = getIcon("info"),
})
		end,
})
	-- === Iron Stake Purchase ===
	Tabs.Misc:CreateButton({ icon = getIcon("link"),
	name = "Get Iron Stake",
	description = "Purchase the Iron Stake item from the server",
	callback = function()
			pcall(function()
				local events = ReplicatedStorage:FindFirstChild("Events")
				local _sc1 = events and events:FindFirstChild("Customize")
				local customize = _sc1
				local _sc2 = _sc1 and customize:FindFirstChild("PurchaseEvent")
				local purchaseEvent = _sc2
				if _sc2 then
					purchaseEvent:FireServer("Iron Stake")
				end
			end)
			Window:Notify({
	title = "Server Modifiers",
	content = "Iron Stake purchase requested!",
	duration = 2,
	icon = getIcon("info"),
})
		end,
})
	-- === WALK NOCLIP (Independent from Fly) ===
	local WalkNoclipEnabled = false
	_G.KatchiWalkNoclipEnabled = false
	local walkNoclipConn, walkNoclipCollisionConn, walkNoclipTeleportConn
	-- Walk noclip state (using Fly Noclip bypass mechanics)
	local walkLastPosition, walkServerPosition
	local walkIsLoopTeleporting = false
	local walkTeleportEndTime = 0
	local walkHeadAnchored = false
	local walkIsInsideWall = false
	local walkWallEntryTime = 0
	local walkClearFrameCount = 0
	local WALK_WALL_COOLDOWN = 1
	-- 1 second cooldown
	local WALK_CLEAR_FRAMES_NEEDED = 5
	-- Need 5 frames clearly outside
	local walkNoclipSpeed = 16
	-- Speed for movement inside walls
	-- Walk noclip raycast params (separate from fly noclip)
	local walkNoclipRayParams
	local _walkNoclipRayParamsLastRebuild = 0
	local _walkNoclipRayParamsPlayerCount = 0
	local function setupWalkNoclipRayParams()
		local now = time()
		local playerCount = #Players:GetPlayers()
		-- Only rebuild if params don't exist, or enough time has passed, or player count changed
		if walkNoclipRayParams
			and now - _walkNoclipRayParamsLastRebuild < 3
			and playerCount == _walkNoclipRayParamsPlayerCount
		then
			return
		end
		_walkNoclipRayParamsLastRebuild = now
		_walkNoclipRayParamsPlayerCount = playerCount
		walkNoclipRayParams = RaycastParams.new()
		walkNoclipRayParams.FilterType = Enum.RaycastFilterType.Exclude
		local filterList = {}
		local char = LocalPlayer.Character
		if char then
			table.insert(filterList, char)
		end
		for _, plr in Players:GetPlayers() do
			if plr.Character and plr.Character ~= char then
				table.insert(filterList, plr.Character)
			end
		end
		local zombiesFolder = workspace:FindFirstChild("Zombies")
		if zombiesFolder then
			table.insert(filterList, zombiesFolder)
		end
		local cameraFolder = workspace:FindFirstChild("Camera")
		if cameraFolder then
			table.insert(filterList, cameraFolder)
		end
		walkNoclipRayParams.FilterDescendantsInstances = filterList
	end
	local function isWalkInWall(pos)
		-- Rebuild params only when needed (throttled), not every frame
		setupWalkNoclipRayParams()
		-- Use shared pre-built constant directions table (not rebuilt each call)
		for _, dir in _G.NOCLIP_DIRECTIONS_18 do
			local result = workspace:Raycast(pos, dir * 2, walkNoclipRayParams)
			if result and result.Instance and result.Instance.CanCollide then
				return true
			end
		end
		return false
	end
	local function isWalkClearlyOutside(pos)
		-- Reuse already-cached params (setupWalkNoclipRayParams was just called in isWalkInWall)
		if not walkNoclipRayParams then
			setupWalkNoclipRayParams()
		end
		-- Use shared pre-built constant directions table
		for _, dir in _G.NOCLIP_DIRECTIONS_18 do
			local result = workspace:Raycast(pos, dir * 4, walkNoclipRayParams)
			if result and result.Instance and result.Instance.CanCollide then
				return false
			end
		end
		return true
	end
	local function isWalkUnderground(pos)
		if not walkNoclipRayParams then
			setupWalkNoclipRayParams()
		end
		local char = LocalPlayer.Character
		walkNoclipRayParams.FilterDescendantsInstances = char and { char } or {}
		local floorCheck = workspace:Raycast(pos, v3new(0, -500, 0), walkNoclipRayParams)
		if floorCheck and floorCheck.Instance and floorCheck.Instance:IsA("Terrain") then
			return floorCheck.Distance < 0.1 or pos.Y < floorCheck.Position.Y
		end
		local ceilingCheck = workspace:Raycast(pos, v3new(0, 500, 0), walkNoclipRayParams)
		if ceilingCheck and ceilingCheck.Instance and ceilingCheck.Instance:IsA("Terrain") then
			return true
		end
		return false
	end
	-- Loop teleport to position (bypass mechanic from Fly Noclip)
	local function walkNoclipLoopTP(targetPos, duration)
		walkIsLoopTeleporting = true
		walkTeleportEndTime = time() + (duration or 1)
		if walkNoclipTeleportConn then
			walkNoclipTeleportConn:Disconnect()
		end
		walkNoclipTeleportConn = RunService.Heartbeat:Connect(function()
			if not walkIsLoopTeleporting or time() > walkTeleportEndTime then
				walkIsLoopTeleporting = false
				if walkNoclipTeleportConn then
					walkNoclipTeleportConn:Disconnect()
					walkNoclipTeleportConn = nil
				end
				return
			end
			local char = LocalPlayer.Character
			local _sc2 = char and char:FindFirstChild("HumanoidRootPart")
			local hrp = _sc2
			if _sc2 then
				local rot = hrp.CFrame - hrp.CFrame.Position
				hrp.CFrame = cfNew(targetPos) * rot
			end
		end)
	end
	local function stopWalkNoclipLoopTP()
		walkIsLoopTeleporting = false
		if walkNoclipTeleportConn then
			walkNoclipTeleportConn:Disconnect()
			walkNoclipTeleportConn = nil
		end
	end
	-- Enter CFrame mode (when going into wall) - bypass mechanic
	local function enterWalkCFrameMode()
		if walkHeadAnchored then
			return
		end
		local char = LocalPlayer.Character
		if not char then
			return
		end
		local head = char:FindFirstChild("Head")
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not head or not humanoid or not hrp then
			return
		end
		-- Store server position before entering wall
		walkServerPosition = hrp.Position
		walkLastPosition = hrp.Position
		-- Enable CFrame fly mode (bypass mechanic)
		humanoid.PlatformStand = true
		head.Anchored = true
		walkHeadAnchored = true
		walkIsInsideWall = true
		walkWallEntryTime = time()
	end
	-- Exit CFrame mode (when leaving wall) - bypass mechanic
	local function exitWalkCFrameMode()
		if not walkHeadAnchored then
			return
		end
		local char = LocalPlayer.Character
		if not char then
			return
		end
		local head = char:FindFirstChild("Head")
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		-- Restore character state
		if head then
			head.Anchored = false
		end
		if humanoid then
			humanoid.PlatformStand = false
		end
		walkHeadAnchored = false
		walkIsInsideWall = false
		-- Teleport to current visual position (bypass mechanic)
		if walkLastPosition then
			walkNoclipLoopTP(walkLastPosition, 1)
		end
	end
	-- Walk Noclip uses Fly Noclip bypass mechanics but stays grounded!
	local function startWalkNoclip()
		if walkNoclipConn then
			return
		end
		local char = LocalPlayer.Character
		if not char then
			return
		end
		local head = char:FindFirstChild("Head")
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not head or not humanoid or not hrp then
			return
		end
		_G.WalkNoclipBypassEnabled = true
		setupWalkNoclipRayParams()
		-- Initialize positions (bypass mechanic)
		walkServerPosition = hrp.Position
		walkLastPosition = hrp.Position
		walkIsInsideWall = false
		walkHeadAnchored = false
		local _walkWallCheckFrame = 0
		local _walkLastInWall = false
		-- PERF: cache character parts; rebuilt on character change or reparent
		local _walkCacheChar, _walkHum, _walkHead, _walkRoot
		walkNoclipConn = RunService.RenderStepped:Connect(function(deltaTime)
			if not WalkNoclipEnabled then
				return
			end
			local character = LocalPlayer.Character
			if not character then
				return
			end
			if character ~= _walkCacheChar then
				_walkCacheChar = character
				_walkHum = character:FindFirstChildOfClass("Humanoid")
				_walkHead = character:FindFirstChild("Head")
				_walkRoot = character:FindFirstChild("HumanoidRootPart")
			end
			local _walkRoot_v1 = _walkRoot
			local hum, headPart, rootPart = _walkHum, _walkHead, _walkRoot_v1
			if not _walkHum or not _walkHead or not _walkRoot_v1 then
				return
			end
			local _sc1_s1 = hum.Parent ~= character or headPart.Parent ~= character
			if _sc1_s1 or rootPart.Parent ~= character then
				_walkCacheChar = nil
				return
			end
			-- Get current position
			local currentPos = walkHeadAnchored and headPart.Position or rootPart.Position
			-- PERF: Only run expensive wall raycasts every 3 frames
			_walkWallCheckFrame = _walkWallCheckFrame + 1
			local inWall = _walkLastInWall
			if _walkWallCheckFrame >= 3 then
				_walkWallCheckFrame = 0
				inWall = isWalkInWall(currentPos)
				_walkLastInWall = inWall
			end
			if inWall and not walkIsInsideWall then
				-- Just entered a wall - start CFrame mode (BYPASS)
				walkClearFrameCount = 0
				enterWalkCFrameMode()
			elseif walkIsInsideWall and time() - walkWallEntryTime >= WALK_WALL_COOLDOWN then
				-- Cooldown passed, check if we CLEARLY left the wall
				if isWalkClearlyOutside(currentPos) then
					walkClearFrameCount = walkClearFrameCount + 1
					if walkClearFrameCount >= WALK_CLEAR_FRAMES_NEEDED then
						-- Been clearly outside for multiple frames, safe to exit
						exitWalkCFrameMode()
						walkClearFrameCount = 0
					end
				else
					-- Still near a wall, reset counter
					walkClearFrameCount = 0
				end
			end
			-- If in CFrame mode (inside wall), handle FULL 3D movement (like Fly Noclip)
			if walkHeadAnchored then
				-- Keep anchored and platform stand (BYPASS)
				if not headPart.Anchored then
					headPart.Anchored = true
				end
				if not hum.PlatformStand then
					hum.PlatformStand = true
				end
				-- Get movement from humanoid MoveDirection
				local step = walkNoclipSpeed * deltaTime
				local moveDirection = hum.MoveDirection * step
				-- Vertical movement (E = up, Q = down) - SAME AS FLY NOCLIP
				local verticalMove = 0
				if UserInputService:IsKeyDown(Enum.KeyCode.E) then
					verticalMove = step
				elseif UserInputService:IsKeyDown(Enum.KeyCode.Q) then
					verticalMove = -step
				end
				local headCFrame = headPart.CFrame
				local cameraCFrame = workspace.CurrentCamera.CFrame
				-- Calculate camera offset
				local cameraOffset = headCFrame:ToObjectSpace(cameraCFrame).Position
				local cameraCFrame_s1 = cameraCFrame * cfNew(-cameraOffset.X, -cameraOffset.Y, -cameraOffset.Z + 1)
				local cameraPosition = cameraCFrame_s1.Position
				local headPosition = headCFrame.Position
				-- Convert movement to camera-relative (FULL 3D like Fly Noclip)
				local objectSpaceVelocity = cfNew(cameraPosition, v3new(headPosition.X, cameraPosition.Y, headPosition.Z)):VectorToObjectSpace(moveDirection)
				objectSpaceVelocity = objectSpaceVelocity + v3new(0, verticalMove, 0)
				-- Calculate new position (full 3D movement)
				local newPos = headPosition + (cameraCFrame_s1 - cameraPosition):VectorToWorldSpace(objectSpaceVelocity)
				-- Prevent underground (safety check)
				if isWalkUnderground(newPos) then
					if objectSpaceVelocity.Y < 0 then
						objectSpaceVelocity = v3new(objectSpaceVelocity.X, 0, objectSpaceVelocity.Z)
					end
					newPos = headPosition + (cameraCFrame_s1 - cameraPosition):VectorToWorldSpace(objectSpaceVelocity)
					if isWalkUnderground(newPos) then
						newPos = headPosition
					end
				end
				-- Move head via CFrame (bypass mechanic - client-only movement)
				headPart.CFrame = cfNew(newPos) * (cameraCFrame_s1 - cameraPosition)
				-- Update last position
				walkLastPosition = headPart.Position
			else
				-- Not in CFrame mode, just track position
				walkLastPosition = rootPart.Position
				walkServerPosition = rootPart.Position
			end
			_G.WalkNoclipLastValidPosition = walkServerPosition
		end)
		local _walkNoclipCollisionChar
		local _walkNoclipCollisionParts = {}
		local function _rebuildWalkNoclipCollisionCache(char)
			_walkNoclipCollisionChar = char
			_walkNoclipCollisionParts = {}
			for _, partName in _G.NOCLIP_PARTS do
				local part = char:FindFirstChild(partName)
				if part and part:IsA("BasePart") then
					table.insert(_walkNoclipCollisionParts, part)
				end
			end
			for _, child in char:GetChildren() do
				if child:IsA("Accessory") or child:IsA("Hat") then
					local handle = child:FindFirstChild("Handle")
					if handle then
						table.insert(_walkNoclipCollisionParts, handle)
					end
				end
			end
		end
		walkNoclipCollisionConn = RunService.Stepped:Connect(function()
			if not WalkNoclipEnabled then
				return
			end
			local character = LocalPlayer.Character
			if not character then
				return
			end
			-- Rebuild cache if character changed
			if character ~= _walkNoclipCollisionChar then
				_rebuildWalkNoclipCollisionCache(character)
			end
			for _, part in _walkNoclipCollisionParts do
				if part.Parent and part.CanCollide then
					part.CanCollide = false
				end
			end
		end)
	end
	local function stopWalkNoclip()
		WalkNoclipEnabled = false
		_G.KatchiWalkNoclipEnabled = false
		_G.WalkNoclipBypassEnabled = false
		_G.WalkNoclipLastValidPosition = nil
		-- Get final position before cleanup (bypass mechanic)
		local finalPos = walkLastPosition
		local wasInCFrameMode = walkHeadAnchored
		-- Clean up connections
		if walkNoclipConn then
			walkNoclipConn:Disconnect()
			walkNoclipConn = nil
		end
		if walkNoclipCollisionConn then
			walkNoclipCollisionConn:Disconnect()
			walkNoclipCollisionConn = nil
		end
		-- Restore character state (bypass mechanic)
		local char = LocalPlayer.Character
		if char then
			local head = char:FindFirstChild("Head")
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if head and walkHeadAnchored then
				head.Anchored = false
			end
			if humanoid then
				humanoid.PlatformStand = false
			end
			-- Restore collision on all parts
			for _, partName in _G.NOCLIP_PARTS do
				local part = char:FindFirstChild(partName)
				if part and part:IsA("BasePart") then
					pcall(function()
						part.CanCollide = true
					end)
				end
			end
		end
		walkHeadAnchored = false
		walkIsInsideWall = false
		-- If we were in CFrame mode, teleport to final position (bypass mechanic)
		if wasInCFrameMode and finalPos then
			walkNoclipLoopTP(finalPos, 1)
		end
		-- Reset state
		walkLastPosition = nil
		walkServerPosition = nil
	end
	_G.KatchiStopWalkNoclip = stopWalkNoclip
	-- Re-setup on respawn (bypass mechanic)
	_G.KatchiConns = _G.KatchiConns or {}
	if _G.KatchiConns.walkNoclipRespawn then
		pcall(function()
			_G.KatchiConns.walkNoclipRespawn:Disconnect()
		end)
	end
	_G.KatchiConns.walkNoclipRespawn = LocalPlayer.CharacterAdded:Connect(function(newChar)
		stopWalkNoclipLoopTP()
		walkLastPosition = nil
		walkServerPosition = nil
		walkHeadAnchored = false
		walkIsInsideWall = false
		if WalkNoclipEnabled then
			task.wait(0.3)
			startWalkNoclip()
		end
	end)
	-- Walk Noclip Toggle (same as Fly Noclip but independent)
	local WalkNoclipToggle = Tabs.Misc:CreateToggle({ icon = getIcon("anims"),
	name = "Walk Noclip Bypass",
	description = "Fly through walls (doesn't require Fly enabled, Kinda unstable)",
	value = false,
	flag = "ServerMods_WalkNoclipBypass",
	callback = function(state)
			WalkNoclipEnabled = state
			_G.KatchiWalkNoclipEnabled = state
			if state then
				startWalkNoclip()
				Window:Notify({
	title = "Server Modifiers",
	content = "Walk Noclip enabled - fly through walls freely!",
	duration = 3,
	icon = getIcon("move"),
})
			else
				stopWalkNoclip()
				Window:Notify({
	title = "Server Modifiers",
	content = "Walk Noclip disabled.",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
})
	Toggles["ServerMods_WalkNoclipBypass"] = WalkNoclipToggle
	_G.KatchiToggleElements.WalkNoclipBypass = WalkNoclipToggle
	-- Walk Noclip Speed (controls movement speed in all directions)
	Tabs.Misc:CreateSlider({ icon = getIcon("zap"),
	name = "Walk Noclip Speed",
	description = "Speed when flying through walls",
	range = { 8, 35 },
	increment = 0.1,
	value = 16,
	flag = "ServerMods_WalkNoclipSpeed",
	callback = function(v)
			walkNoclipSpeed = tonumber(v) or 16
		end,
})
	-- ===== BYPASS SLOWDOWN =====
	_G.KatchiBypassSlowState = _G.KatchiBypassSlowState or { enabled = false, conn = nil, charConn = nil }
	function _G.KatchiAttachBypassSlow(character)
		local stateRef = _G.KatchiBypassSlowState
		if stateRef.conn then
			pcall(function()
				stateRef.conn:Disconnect()
			end)
		end
		stateRef.conn = nil
		if not stateRef.enabled then
			return
		end
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not hum then
			return
		end
		stateRef.conn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if not stateRef.enabled then
				return
			end
			if hum.WalkSpeed < 16 then
				pcall(function()
					hum.WalkSpeed = 16
				end)
			end
		end)
	end
	function _G.KatchiStartBypassSlow()
		local char = LocalPlayer.Character
		if char then
			_G.KatchiAttachBypassSlow(char)
		end
		if _G.KatchiBypassSlowState.charConn then
			pcall(function()
				_G.KatchiBypassSlowState.charConn:Disconnect()
			end)
		end
		_G.KatchiBypassSlowState.charConn = LocalPlayer.CharacterAdded:Connect(function(newChar)
			task.wait(0.5)
			_G.KatchiAttachBypassSlow(newChar)
		end)
	end
	function _G.KatchiStopBypassSlow()
		if _G.KatchiBypassSlowState.conn then
			pcall(function()
				_G.KatchiBypassSlowState.conn:Disconnect()
			end)
			_G.KatchiBypassSlowState.conn = nil
		end
		if _G.KatchiBypassSlowState.charConn then
			pcall(function()
				_G.KatchiBypassSlowState.charConn:Disconnect()
			end)
			_G.KatchiBypassSlowState.charConn = nil
		end
	end
	Tabs.Misc:CreateToggle({ icon = getIcon("info"),
	name = "Bypass Slowdown",
	description = "Prevents Lance/Cuirass, etc from slowing you.",
	value = false,
	flag = "ServerMods_BypassSlow",
	callback = function(state)
			_G.KatchiBypassSlowState.enabled = state
			if state then
				_G.KatchiStartBypassSlow()
				Window:Notify({
	title = "Server Modifiers",
	content = "Bypass Slowdown ON",
	duration = 3,
	icon = getIcon("alert"),
})
			else
				_G.KatchiStopBypassSlow()
				Window:Notify({
	title = "Server Modifiers",
	content = "Bypass Slowdown OFF",
	duration = 2,
	icon = getIcon("alert"),
})
			end
		end,
})
	local MovementSection = Tabs.LocalPlayer;
	local VisualSection = (function() Tabs.Misc:CreateSection({ icon = getIcon("settings"), name = "Visual" }); return Tabs.Misc end)();
	local ServerSection = Tabs.Misc;
	-- === Server utilities ===
	Tabs.Misc:CreateButton({ icon = getIcon("link"),
	name = "Rejoin Server",
	description = "Leave and rejoin the same game",
	callback = function()
			Window:Notify({
	title = "Server",
	content = "Rejoining server...",
	duration = 3,
	icon = getIcon("link"),
})
			pcall(function()
				TeleportService:Teleport(game.PlaceId, LocalPlayer)
			end)
		end,
})
	Tabs.Misc:CreateButton({ icon = getIcon("send"),
	name = "Server Hop",
	description = "Switch to a different server",
	callback = function()
			Window:Notify({
	title = "Server",
	content = "Finding new server...",
	duration = 3,
	icon = getIcon("link"),
})
			local servers = {}
			local success, result = pcall(function()
				return game:HttpGet(strFormat("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId))
			end)
			if success and result and type(result) == "string" then
				local ok, data = pcall(function()
					return HttpService:JSONDecode(result)
				end)
				if ok and data and data.data then
					for _, v in data.data do
						if v.playing < v.maxPlayers and v.id ~= game.JobId then
							table.insert(servers, v.id)
						end
					end
				end
			end
			if #servers > 0 then
				pcall(function()
					TeleportService:TeleportToPlaceInstance(game.PlaceId, servers[math.random(1, #servers)], LocalPlayer)
				end)
			else
				Window:Notify({
	title = "Error",
	content = "No available servers found.",
	duration = 5,
	icon = getIcon("info"),
})
			end
		end,
})
	-- === Simplified Visuals: Fullbright & NoFog (IMPROVED & OPTIMIZED) ===
	local fullbrightEnabled = false
	local noFogEnabled = false
	-- Save originals for restoration with better error handling
	local originalLighting = {}
	local atmosphereBackup = {}
	-- Store removed atmospheres for restoration (NoFog)
	local originalsSaved = false
	local function saveOriginalLighting()
		if originalsSaved then
			return
		end
		local success, err = pcall(function()
			originalLighting = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
				FogStart = Lighting.FogStart, GlobalShadows = Lighting.GlobalShadows,
				OutdoorAmbient = Lighting.OutdoorAmbient, Ambient = Lighting.Ambient
			}
			originalsSaved = true
		end)
		if not success then
			warn("[Visual Fix] Failed to save original lighting:", err)
		end
	end
	saveOriginalLighting()
	-- Stronger fullbright targets (3x brightness, bright ambient, noon).
	-- Brightness + ambient are both adjustable: on high graphics the
	-- Bloom/SunRays combo blows parts out white like the sun, so lower
	-- either slider until it looks right.
	local FB_BRIGHTNESS = 3
	local FB_CLOCKTIME = 12
	local FB_AMBIENT_LEVEL = 140
	-- grey 0-255 for Ambient; Outdoor = min(level+70, 255)
	local FB_FOGEND = 100000
	local function fbColors()
		local a = math.clamp(math.floor(tonumber(FB_AMBIENT_LEVEL) or 140), 0, 255)
		local o = math.clamp(a + 70, 0, 255)
		return c3rgb(a, a, a), c3rgb(o, o, o)
	end
	local function fullbrightTargetsMatch()
		local wantAmbient, wantOutdoor = fbColors()
		if Lighting.Brightness ~= FB_BRIGHTNESS then
			return false
		end
		if Lighting.ClockTime ~= FB_CLOCKTIME then
			return false
		end
		if Lighting.GlobalShadows ~= false then
			return false
		end
		if Lighting.OutdoorAmbient ~= wantOutdoor then
			return false
		end
		if Lighting.Ambient ~= wantAmbient then
			return false
		end
		if not noFogEnabled and Lighting.FogEnd ~= FB_FOGEND then
			return false
		end
		return true
	end
	-- IMPROVED: Fullbright now works independently from NoFog
	local function applyFullbright()
		local success, err = pcall(function()
			local wantAmbient, wantOutdoor = fbColors()
			Lighting.Brightness = FB_BRIGHTNESS
			Lighting.ClockTime = FB_CLOCKTIME
			-- Only set FogEnd if NoFog is NOT enabled (independent control)
			if not noFogEnabled then
				Lighting.FogEnd = FB_FOGEND
			end
			Lighting.GlobalShadows = false
			Lighting.OutdoorAmbient = wantOutdoor
			Lighting.Ambient = wantAmbient
		end)
		if not success then
			warn("[Visual Fix] Fullbright apply failed:", err)
			Window:Notify({
	title = "Visual Error",
	content = "Fullbright failed to apply",
	duration = 3,
	icon = getIcon("color"),
})
		end
	end
	local function restoreFullbright()
		local success, err = pcall(function()
			local wantAmbient, wantOutdoor = fbColors()
			Lighting.Brightness = originalLighting.Brightness or 1
			Lighting.ClockTime = originalLighting.ClockTime or 12
			-- Only restore FogEnd if NoFog is NOT enabled (independent control)
			if not noFogEnabled then
				Lighting.FogEnd = originalLighting.FogEnd or FB_FOGEND
			end
			Lighting.GlobalShadows = originalLighting.GlobalShadows ~= nil and originalLighting.GlobalShadows or true
			Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient or wantOutdoor
			Lighting.Ambient = originalLighting.Ambient or wantAmbient
		end)
		if not success then
			warn("[Visual Fix] Fullbright restore failed:", err)
		end
	end
	-- IMPROVED: NoFog with atmosphere backup and better error handling
	local function applyNoFog()
		local success, err = pcall(function()
			Lighting.FogEnd = 100000
			Lighting.FogStart = 0
			-- Backup and remove atmospheres (non-destructive)
			atmosphereBackup = {}
			for _, v in Lighting:GetDescendants() do
				if v:IsA("Atmosphere") then
					table.insert(atmosphereBackup, { Instance = v, Parent = v.Parent, Density = v.Density, Offset = v.Offset, Color = v.Color,
						Decay = v.Decay, Glare = v.Glare, Haze = v.Haze
					})
					v.Parent = nil
				end
				-- Hide instead of destroy
			end
		end)
		if not success then
			warn("[Visual Fix] NoFog apply failed:", err)
			Window:Notify({
	title = "Visual Error",
	content = "NoFog failed to apply",
	duration = 3,
	icon = getIcon("color"),
})
		end
	end
	local function restoreNoFog()
		local success, err = pcall(function()
			-- Only restore FogEnd if Fullbright is NOT enabled (independent control)
			if not fullbrightEnabled then
				Lighting.FogEnd = originalLighting.FogEnd or 100000
				Lighting.FogStart = originalLighting.FogStart or 0
			end
			-- Restore backed up atmospheres
			for _, backup in atmosphereBackup do
				if backup.Instance and backup.Parent then
					backup.Instance.Parent = backup.Parent
				end
			end
			atmosphereBackup = {}
		end)
		if not success then
			warn("[Visual Fix] NoFog restore failed:", err)
		end
	end
	-- ===== FULLBRIGHT & NOFOG: Signal-based (no polling loops) =====
	local fullbrightConns = {}
	-- active signal connections for fullbright
	local noFogConns = {}
	-- active signal connections for nofog
	local function disconnectAll(tbl)
		for _, c in tbl do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(tbl)
	end
	local function onFullbrightPropertyChanged()
		if not fullbrightEnabled then
			return
		end
		if fullbrightTargetsMatch() then
			return
		end
		pcall(applyFullbright)
	end
	local function onNoFogPropertyChanged()
		if not noFogEnabled then
			return
		end
		if Lighting.FogEnd == 100000 and Lighting.FogStart == 0 then
			local hasFoggedAtmosphere = false
			for _, v in Lighting:GetDescendants() do
				if v:IsA("Atmosphere") and v.Parent then
					hasFoggedAtmosphere = true
					break
				end
			end
			if not hasFoggedAtmosphere then
				return
			end
		end
		pcall(applyNoFog)
	end
	local function startFullbrightAutoRefresh()
		disconnectAll(fullbrightConns)
		-- Watch every property fullbright cares about
		local props = { "Brightness", "ClockTime", "GlobalShadows", "OutdoorAmbient", "Ambient", "FogEnd" }
		for _, prop in props do
			pcall(function()
				fullbrightConns[#fullbrightConns + 1] = Lighting:GetPropertyChangedSignal(prop):Connect(onFullbrightPropertyChanged)
			end)
		end
		-- Watch for new Atmosphere instances (map change can add one)
		pcall(function()
			fullbrightConns[#fullbrightConns + 1] = Lighting.DescendantAdded:Connect(function(inst)
				if inst:IsA("Atmosphere") then
					onFullbrightPropertyChanged()
				end
			end)
		end)
	end
	local function stopFullbrightAutoRefresh()
		disconnectAll(fullbrightConns)
	end
	local function startNoFogMonitor()
		disconnectAll(noFogConns)
		-- Watch fog properties
		for _, prop in { "FogEnd", "FogStart" } do
			pcall(function()
				noFogConns[#noFogConns + 1] = Lighting:GetPropertyChangedSignal(prop):Connect(onNoFogPropertyChanged)
			end)
		end
		-- Watch for new Atmosphere instances being added (map change adds one)
		pcall(function()
			noFogConns[#noFogConns + 1] = Lighting.DescendantAdded:Connect(function(inst)
				if inst:IsA("Atmosphere") then
					onNoFogPropertyChanged()
				end
			end)
		end)
	end
	local function stopNoFogMonitor()
		disconnectAll(noFogConns)
	end
	-- UI toggles with improved error handling
	Tabs.Misc:CreateToggle({ icon = getIcon("zap"),
	name = "Fullbright",
	description = "Enable fullbright lighting",
	value = false,
	flag = "Visual_1",
	callback = function(state)
			local success, err = pcall(function()
				fullbrightEnabled = state
				if state then
					applyFullbright()
					startFullbrightAutoRefresh()
					Window:Notify({
	title = "Visual",
	content = "Fullbright enabled.",
	duration = 2,
	icon = getIcon("color"),
})
				else
					stopFullbrightAutoRefresh()
					restoreFullbright()
					Window:Notify({
	title = "Visual",
	content = "Fullbright disabled.",
	duration = 2,
	icon = getIcon("color"),
})
				end
			end)
			if not success then
				warn("[Visual Fix] Fullbright toggle error:", err)
				Window:Notify({
	title = "Visual Error",
	content = "Fullbright toggle failed: " .. tostring(err),
	duration = 4,
	icon = getIcon("color"),
})
			end
		end,
})
	Tabs.Misc:CreateSlider({ icon = getIcon("color"),
	name = "Fullbright Brightness",
	description = "Adjust fullbright brightness",
	range = { 0, 5 },
	increment = 0.1,
	value = 3,
	flag = "Visual_FullbrightBrightness",
	callback = function(value)
			FB_BRIGHTNESS = tonumber(value) or 3
			if fullbrightEnabled then
				pcall(applyFullbright)
			end
		end,
})
	Tabs.Misc:CreateSlider({ icon = getIcon("zap"),
	name = "Fullbright Ambient",
	description = "Adjust fullbright ambient",
	range = { 0, 255 },
	increment = 1,
	value = 140,
	flag = "Visual_FullbrightAmbient",
	callback = function(value)
			FB_AMBIENT_LEVEL = math.clamp(math.floor(tonumber(value) or 140), 0, 255)
			if fullbrightEnabled then
				pcall(applyFullbright)
			end
		end,
})
	Tabs.Misc:CreateToggle({ icon = getIcon("zap"),
	name = "No Fog",
	description = "Remove fog and atmospheres",
	value = false,
	flag = "Visual_2",
	callback = function(state)
			local success, err = pcall(function()
				noFogEnabled = state
				if state then
					applyNoFog()
					startNoFogMonitor()
					-- Start monitoring for map changes
					Window:Notify({
	title = "Visual",
	content = "NoFog enabled with auto-reapply.",
	duration = 2,
	icon = getIcon("color"),
})
				else
					stopNoFogMonitor()
					-- Stop monitoring
					restoreNoFog()
					Window:Notify({
	title = "Visual",
	content = "NoFog disabled.",
	duration = 2,
	icon = getIcon("color"),
})
				end
			end)
			if not success then
				warn("[Visual Fix] NoFog toggle error:", err)
				Window:Notify({
	title = "Visual Error",
	content = "NoFog toggle failed: " .. tostring(err),
	duration = 4,
	icon = getIcon("color"),
})
			end
		end,
})
	-- === FOV Changer ===
	local originalFieldOfView
	local fovChangerEnabled = false
	local currentFOV = 70
	local fovLockConnection, fovCameraConnection, fovPropertyConnection
	pcall(function()
		originalFieldOfView = workspace.CurrentCamera.FieldOfView
	end)
	-- Force FOV on the current camera
	local function forceFOV()
		pcall(function()
			local cam = workspace.CurrentCamera
			if cam then
				cam.FieldOfView = currentFOV
			end
		end)
	end
	-- Hook into camera's FieldOfView property changes
	local function hookCameraFOV()
		if fovPropertyConnection then
			pcall(function()
				fovPropertyConnection:Disconnect()
			end)
		end
		pcall(function()
			local cam = workspace.CurrentCamera
			if cam then
				fovPropertyConnection = cam:GetPropertyChangedSignal("FieldOfView"):Connect(function()
					if fovChangerEnabled and cam.FieldOfView ~= currentFOV then
						cam.FieldOfView = currentFOV
					end
				end)
			end
		end)
	end
	-- Force FOV every frame to prevent game from overriding it
	local fovPollToken = 0
	local function startFOVLock()
		fovPollToken = fovPollToken + 1
		if fovLockConnection then
			fovLockConnection:Disconnect()
		end
		if fovCameraConnection then
			fovCameraConnection:Disconnect()
		end
		-- Hook current camera
		hookCameraFOV()
		-- Listen for camera changes (game might swap cameras)
		fovCameraConnection = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			if fovChangerEnabled then
				task.defer(function()
					forceFOV()
					hookCameraFOV()
				end)
			end
		end)
		-- Also force via polling as backup (avoids RenderStepped)
		local _myToken = fovPollToken
		task.spawn(function()
			while fovChangerEnabled and _myToken == fovPollToken do
				forceFOV()
				task.wait(0.17)
			end
		end)
	end
	local function stopFOVLock()
		if fovLockConnection then
			fovLockConnection:Disconnect()
			fovLockConnection = nil
		end
		if fovCameraConnection then
			fovCameraConnection:Disconnect()
			fovCameraConnection = nil
		end
		if fovPropertyConnection then
			pcall(function()
				fovPropertyConnection:Disconnect()
			end)
			fovPropertyConnection = nil
		end
	end
	local function applyFOV(fov)
		pcall(function()
			workspace.CurrentCamera.FieldOfView = fov
		end)
	end
	local function restoreFOV()
		pcall(function()
			workspace.CurrentCamera.FieldOfView = originalFieldOfView or 70
		end)
	end
	local fovChangerCharConnection
	local function setupFOVChangerCharConnection()
		if fovChangerCharConnection then
			pcall(function()
				fovChangerCharConnection:Disconnect()
			end)
		end
		fovChangerCharConnection = LocalPlayer.CharacterAdded:Connect(function()
			if fovChangerEnabled then
				task.delay(0.1, function()
					forceFOV()
					hookCameraFOV()
				end)
				task.delay(0.5, function()
					forceFOV()
				end)
				task.delay(1, function()
					forceFOV()
				end)
			end
		end)
	end
	setupFOVChangerCharConnection()
	Tabs.Misc:CreateToggle({ icon = getIcon("check"),
	name = "FOV Changer",
	description = "Change your camera field of view",
	value = false,
	flag = "Visual_FOVChanger",
	callback = function(state)
			fovChangerEnabled = state
			if state then
				applyFOV(currentFOV)
				startFOVLock()
				-- Lock FOV so nothing can change it
				Window:Notify({
	title = "Visual",
	content = "FOV Changer enabled (" .. currentFOV .. ") - Locked",
	duration = 2,
	icon = getIcon("target"),
})
			else
				stopFOVLock()
				restoreFOV()
				Window:Notify({
	title = "Visual",
	content = "FOV Changer disabled.",
	duration = 2,
	icon = getIcon("target"),
})
			end
		end,
})
	Tabs.Misc:CreateSlider({ icon = getIcon("config"),
	name = "FOV Value",
	description = "Adjust field of view (default: 70)",
	range = { 30, 120 },
	increment = 0.1,
	value = 70,
	flag = "Visual_FOVValue",
	callback = function(value)
			currentFOV = tonumber(value) or 70
			if fovChangerEnabled then
				applyFOV(currentFOV)
			end
		end,
})
	-- === Infinite Zoom ===
	do
		local infiniteZoomEnabled = false
		local originalMinZoomDistance, originalMaxZoomDistance, zoomConnection
		local function applyInfiniteZoom()
			pcall(function()
				local player = Players.LocalPlayer
				if not player then
					return
				end
				-- Store original values
				if originalMinZoomDistance == nil then
					originalMinZoomDistance = player.CameraMinZoomDistance
				end
				if originalMaxZoomDistance == nil then
					originalMaxZoomDistance = player.CameraMaxZoomDistance
				end
				-- Set infinite zoom
				player.CameraMinZoomDistance = 0.5
				player.CameraMaxZoomDistance = 9999
			end)
		end
		local function restoreZoom()
			pcall(function()
				local player = Players.LocalPlayer
				if not player then
					return
				end
				player.CameraMinZoomDistance = originalMinZoomDistance or 0.5
				player.CameraMaxZoomDistance = originalMaxZoomDistance or 128
			end)
		end
		Tabs.Misc:CreateToggle({ icon = getIcon("heart"),
	name = "Infinite Zoom",
	description = "Remove zoom distance limits",
	value = false,
	flag = "Visual_InfiniteZoom",
	callback = function(state)
				infiniteZoomEnabled = state
				if state then
					applyInfiniteZoom()
					-- Keep applying in case game resets it
					if zoomConnection then
						zoomConnection:Disconnect()
					end
					local _zoomFrameCounter = 0
					zoomConnection = RunService.Heartbeat:Connect(function()
						if not infiniteZoomEnabled then
							return
						end
						_zoomFrameCounter = _zoomFrameCounter + 1
						if _zoomFrameCounter < 30 then
							return
						end
						-- check every ~0.5s not every frame
						_zoomFrameCounter = 0
						pcall(function()
							local player = Players.LocalPlayer
							if player and player.CameraMaxZoomDistance < 9999 then
								player.CameraMaxZoomDistance = 9999
							end
						end)
					end)
					Window:Notify({
	title = "Visual",
	content = "Infinite Zoom enabled.",
	duration = 2,
	icon = getIcon("target"),
})
				else
					if zoomConnection then
						zoomConnection:Disconnect()
						zoomConnection = nil
					end
					restoreZoom()
					Window:Notify({
	title = "Visual",
	content = "Infinite Zoom disabled.",
	duration = 2,
	icon = getIcon("target"),
})
				end
			end,
})
	end
	-- === CUSTOM ANIMATION ID SECTION ===
	local CustomAnimSection = (function() Tabs.Anims:CreateSection({ icon = getIcon("automation"), name = "Animations" }); return Tabs.Anims end)();
	-- Custom Animation scope
	local customAnimId = ""
	local customLoopEnabled = false
	local customAnimTrack
	local customPlayingTracks = {}
	-- Input for custom animation ID
	Tabs.Anims:CreateInput({ icon = getIcon("anims"),
	name = "Animation ID",
	description = "Paste an animation ID (e.g. rbxassetid://123456)",
	value = "",
	placeholder = "rbxassetid://...",
	flag = "Misc_12",
	callback = function(text)
			customAnimId = text
		end,
})
	-- Loop toggle for custom animation
	Tabs.Anims:CreateToggle({ icon = getIcon("combat"),
	name = "Loop Animation",
	description = "Loop the custom animation until disabled",
	value = false,
	flag = "Misc_13",
	callback = function(state)
			customLoopEnabled = state
			if state then
				if not customAnimId or customAnimId == "" then
					Window:Notify({
	title = "Custom Animation",
	content = "No animation ID entered!",
	duration = 2,
	icon = getIcon("anims"),
})
					return
				end
				pcall(function()
					local char = LocalPlayer.Character
					if not char then
						return
					end
					local humanoid = char:FindFirstChildOfClass("Humanoid")
					if not humanoid then
						return
					end
					local animator = humanoid:FindFirstChildOfClass("Animator")
					if not animator then
						animator = Instance.new("Animator")
						animator.Parent = humanoid
					end
					local anim = Instance.new("Animation")
					anim.AnimationId = customAnimId
					customAnimTrack = animator:LoadAnimation(anim)
					customAnimTrack.Looped = true
					customAnimTrack:Play()
					table.insert(customPlayingTracks, customAnimTrack)
					-- FIX: Auto-remove track when it stops to prevent unbounded growth
					customAnimTrack.Stopped:Once(function()
						for i = #customPlayingTracks, 1, -1 do
							if customPlayingTracks[i] == customAnimTrack then
								table.remove(customPlayingTracks, i)
								break
							end
						end
					end)
					anim:Destroy()
					Window:Notify({
	title = "Custom Animation",
	content = "Looping animation!",
	duration = 2,
	icon = getIcon("anims"),
})
				end)
			else
				-- Stop the looping animation
				if customAnimTrack then
					pcall(function()
						customAnimTrack:Stop()
					end)
					customAnimTrack = nil
				end
				Window:Notify({
	title = "Custom Animation",
	content = "Stopped looping animation!",
	duration = 2,
	icon = getIcon("anims"),
})
			end
		end,
})
	-- Play custom animation button
	Tabs.Anims:CreateButton({ icon = getIcon("anims"),
	name = "Play Animation",
	description = "Play the custom animation once",
	callback = function()
			if not customAnimId or customAnimId == "" then
				Window:Notify({
	title = "Custom Animation",
	content = "No animation ID entered!",
	duration = 2,
	icon = getIcon("anims"),
})
				return
			end
			pcall(function()
				local char = LocalPlayer.Character
				if not char then
					return
				end
				local humanoid = char:FindFirstChildOfClass("Humanoid")
				if not humanoid then
					return
				end
				local animator = humanoid:FindFirstChildOfClass("Animator")
				if not animator then
					animator = Instance.new("Animator")
					animator.Parent = humanoid
				end
				local anim = Instance.new("Animation")
				anim.AnimationId = customAnimId
				local track = animator:LoadAnimation(anim)
				track:Play()
				table.insert(customPlayingTracks, track)
				-- FIX: Auto-remove track when it stops to prevent unbounded growth
				track.Stopped:Once(function()
					for i = #customPlayingTracks, 1, -1 do
						if customPlayingTracks[i] == track then
							table.remove(customPlayingTracks, i)
							break
						end
					end
				end)
				anim:Destroy()
				Window:Notify({
	title = "Custom Animation",
	content = "Playing animation!",
	duration = 2,
	icon = getIcon("anims"),
})
			end)
		end,
})
	-- Stop custom animation button
	Tabs.Anims:CreateButton({ icon = getIcon("stop"),
	name = "Stop Animation",
	description = "Stop all custom animations",
	callback = function()
			pcall(function()
				-- Stop tracked custom animations
				for _, track in customPlayingTracks do
					pcall(function()
						if track and track.Stop then
							track:Stop()
						end
					end)
				end
				customPlayingTracks = {}
				-- Stop the loop track too
				if customAnimTrack then
					pcall(function()
						customAnimTrack:Stop()
					end)
					customAnimTrack = nil
				end
			end)
			Window:Notify({
	title = "Custom Animation",
	content = "Stopped animations!",
	duration = 2,
	icon = getIcon("info"),
})
		end,
})
	-- End Custom Animation scope
	-- === ANIMATION PRESETS SECTION ===
	do
		local AnimPresetSection = Tabs.Anims;
		-- Animation Presets scope
		-- Animation preset state tracking
		local presetPlayingTracks = {}
		local presetLoopConnections = {}
		local presetActiveStates = {}
		local presetAnimCache = {}
		-- Helper function to get animator
		local function getAnimator()
			local char = LocalPlayer.Character
			if not char then
				return nil
			end
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if not humanoid then
				return nil
			end
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if not animator then
				animator = Instance.new("Animator")
				animator.Parent = humanoid
			end
			return animator, humanoid
		end
		local function stopAndDestroyTrack(track)
			if not track then
				return
			end
			pcall(function()
				if track.IsPlaying then
					track:Stop(0.05)
				end
			end)
			pcall(function()
				track:Destroy()
			end)
		end
		local function loadPresetTrack(animator, animationId, priority, looped)
			if not animator or not animationId then
				return nil
			end
			local animString = tostring(animationId)
			local _sc1 = string.find(animString, "rbxassetid://", 1, true) and animString
			local resolvedId = _sc1 or "rbxassetid://" .. animString
			local anim = presetAnimCache[resolvedId]
			if not anim then
				anim = Instance.new("Animation")
				anim.AnimationId = resolvedId
				presetAnimCache[resolvedId] = anim
			end
			local track
			local ok = pcall(function()
				track = animator:LoadAnimation(anim)
			end)
			if not ok or not track then
				return nil
			end
			if priority then
				track.Priority = priority
			end
			if looped ~= nil then
				track.Looped = looped
			end
			return track
		end
		-- Helper function to stop all preset animations
		local function stopAllPresets()
			for _, tracks in presetPlayingTracks do
				for _, track in tracks do
					stopAndDestroyTrack(track)
				end
			end
			presetPlayingTracks = {}
			for _, conn in presetLoopConnections do
				pcall(function()
					if type(conn) == "thread" then
						task.cancel(conn)
					elseif typeof(conn) == "RBXScriptConnection" then
						conn:Disconnect()
					elseif typeof(conn) == "Instance" then
						if conn:IsA("Sound") then
							conn:Stop()
						end
						conn:Destroy()
					end
				end)
			end
			presetLoopConnections = {}
			presetActiveStates = {}
			-- Restore walkspeed
			pcall(function()
				local char = LocalPlayer.Character
				if char then
					local humanoid = char:FindFirstChildOfClass("Humanoid")
					if humanoid then
						humanoid.WalkSpeed = 16
					end
				end
			end)
		end
		local function removePresetTrack(name, targetTrack)
			local tracks = presetPlayingTracks[name]
			if not tracks then
				return
			end
			for i = #tracks, 1, -1 do
				if tracks[i] == targetTrack then
					table.remove(tracks, i)
					break
				end
			end
			if #tracks == 0 then
				presetPlayingTracks[name] = nil
			end
		end
		local function finalizeCompletedPreset(name)
			local tracks = presetPlayingTracks[name]
			if tracks then
				for _, track in tracks do
					stopAndDestroyTrack(track)
				end
			end
			presetPlayingTracks[name] = nil
			presetLoopConnections[name] = nil
			presetActiveStates[name] = nil
		end
		-- Helper function to play idle/walk animation preset
		local function playIdleWalkPreset(name, idleId, walkId, priority, walkSpeed)
			local animator, humanoid = getAnimator()
			if not animator then
				return
			end
			stopAllPresets()
			presetActiveStates[name] = true
			presetPlayingTracks[name] = {}
			local _sc1 = priority
			if not priority then
				local loadPresetTrack_v1 = loadPresetTrack
				_sc1 = Enum.AnimationPriority.Action3
			end
			local idleTrack = loadPresetTrack(animator, idleId, _sc1, true)
			if not idleTrack then
				return
			end
			table.insert(presetPlayingTracks[name], idleTrack)
			local _sc2 = priority
			if not priority then
				local loadPresetTrack_v1 = loadPresetTrack
				_sc2 = Enum.AnimationPriority.Action3
			end
			local walkTrack = loadPresetTrack(animator, walkId, _sc2, true)
			if not walkTrack then
				stopAndDestroyTrack(idleTrack)
				presetPlayingTracks[name] = {}
				presetActiveStates[name] = nil
				return
			end
			table.insert(presetPlayingTracks[name], walkTrack)
			-- Set walk speed if specified
			if walkSpeed then
				humanoid.WalkSpeed = walkSpeed
			end
			-- Play based on movement
			local lastMoving = false
			idleTrack:Play()
			presetLoopConnections[name] = RunService.Heartbeat:Connect(function()
				if not presetActiveStates[name] then
					return
				end
				local isMoving = humanoid.MoveDirection.Magnitude > 0.1
				if isMoving ~= lastMoving then
					if isMoving then
						idleTrack:Stop()
						walkTrack:Play()
					else
						walkTrack:Stop()
						idleTrack:Play()
					end
					lastMoving = isMoving
				end
			end)
			Window:Notify({
	title = "Animation Preset",
	content = name .. " activated!",
	duration = 2,
	icon = getIcon("music"),
})
		end
		-- Helper function to play one-shot animation
		local function playOneShotPreset(name, animId, duration)
			local animator = getAnimator()
			if not animator then
				return
			end
			local track = loadPresetTrack(animator, animId, Enum.AnimationPriority.Action4, false)
			if not track then
				return
			end
			track:Play()
			if not presetPlayingTracks[name] then
				presetPlayingTracks[name] = {}
			end
			table.insert(presetPlayingTracks[name], track)
			track.Stopped:Once(function()
				removePresetTrack(name, track)
				pcall(function()
					track:Destroy()
				end)
			end)
			if duration then
				task.delay(duration, function()
					pcall(function()
						track:Stop()
					end)
				end)
			end
			Window:Notify({
	title = "Animation Preset",
	content = name .. " playing!",
	duration = 2,
	icon = getIcon("music"),
})
		end
		-- Helper function to play looping one-shot animation
		local function playLoopingPreset(name, animId, interval)
			local animator = getAnimator()
			if not animator then
				return
			end
			stopAllPresets()
			presetActiveStates[name] = true
			presetPlayingTracks[name] = {}
			local track = loadPresetTrack(animator, animId, Enum.AnimationPriority.Action4, false)
			if not track then
				presetActiveStates[name] = nil
				return
			end
			table.insert(presetPlayingTracks[name], track)
			presetLoopConnections[name] = task.spawn(function()
				while presetActiveStates[name] do
					track:Play()
					local _sc1 = interval
					local wait = task.wait
					if not interval then
						local task_v1 = task
						_sc1 = track.Length
					end
					wait(_sc1 or 1)
				end
			end)
			Window:Notify({
	title = "Animation Preset",
	content = name .. " activated!",
	duration = 2,
	icon = getIcon("music"),
})
		end
		-- Stop All Presets Button
		Tabs.Anims:CreateButton({ icon = getIcon("stop"),
	name = "Stop All Presets",
	description = "Stop all animation presets and restore normal state",
	callback = function()
				stopAllPresets()
				Window:Notify({
	title = "Animation Preset",
	content = "All presets stopped!",
	duration = 2,
	icon = getIcon("info"),
})
			end,
})
		-- ===== ZOMBIE ANIMATIONS =====
		Tabs.Anims:CreateButton({ icon = getIcon("automation"),
	name = "Zapper",
	description = "Zapper zombie animation with effect",
	callback = function()
				local animator = getAnimator()
				if not animator then
					return
				end
				playIdleWalkPreset("Zapper", "12333488814", "12333490576", Enum.AnimationPriority.Action2, nil)
				local effectTrack = loadPresetTrack(animator, "12638401607", Enum.AnimationPriority.Action3, true)
				if effectTrack and presetPlayingTracks.Zapper then
					effectTrack:Play()
					table.insert(presetPlayingTracks.Zapper, effectTrack)
				end
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("anims"),
	name = "Zapper Animation",
	description = "Standard Zapper zombie animation",
	callback = function()
				playIdleWalkPreset("Zapper", "14498563473", "14498289874", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("save"),
	name = "Zapper Effect",
	description = "Play Zapper special effect once",
	callback = function()
				playOneShotPreset("Zapper Effect", "14499470197", nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("anims"),
	name = "Shambler Animation",
	description = "Shambler zombie idle/walk",
	callback = function()
				playIdleWalkPreset("Shambler", "12333488814", "14463730540", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("music"),
	name = "Old Shambler",
	description = "Old Shambler zombie animation",
	callback = function()
				playIdleWalkPreset("Old Shambler", "12333488814", "12333490857", Enum.AnimationPriority.Idle, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("move"),
	name = "Shambler Eating",
	description = "Shambler eating animation (10 sec)",
	callback = function()
				playOneShotPreset("Shambler Eating", "18339432914", 10)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("hammer"),
	name = "Lantern",
	description = "Lantern zombie animation",
	callback = function()
				playIdleWalkPreset("Lantern", "14678879479", "14678880308", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("anims"),
	name = "Cuirassier Animation",
	description = "Cuirassier zombie animation",
	callback = function()
				playIdleWalkPreset("Cuirassier", "87579228279296", "102081698785465", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("package"),
	name = "Cuirassier Alt",
	description = "Alternate Cuirassier animation",
	callback = function()
				playIdleWalkPreset("Cuirassier Alt", "82800474630427", "118210337289087", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("ghost"),
	name = "Headless zombie",
	description = "Headless zombie animation",
	callback = function()
				playIdleWalkPreset("Headless zombie", "107080941320600", "74764025513892", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("disc"),
	name = "Crawler",
	description = "Crawling zombie animation",
	callback = function()
				playIdleWalkPreset("Crawler", "13726632691", "13726634549", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("anims"),
	name = "Bomber Animation",
	description = "Self-destruct bomber animation",
	callback = function()
				playIdleWalkPreset("Bomber Animation", "13211198049", "13211207597", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("esp"),
	name = "Default",
	description = "Default zombie animation",
	callback = function()
				playIdleWalkPreset("Default", "180435571", "180426354", Enum.AnimationPriority.Idle, nil)
			end,
})
		-- ===== CHARACTER ANIMATIONS =====
		Tabs.Anims:CreateButton({ icon = getIcon("key"),
	name = "Boxer",
	description = "Boxing animation (click to punch)",
	callback = function()
				playIdleWalkPreset("Boxer", "124381258015151", "127477273497271", Enum.AnimationPriority.Action3, 17)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("skull"),
	name = "Dracula",
	description = "Dracula vampire animation",
	callback = function()
				playIdleWalkPreset("Dracula", "14970033333", "15486477524", Enum.AnimationPriority.Action3, 16)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("move"),
	name = "Impaled walk",
	description = "Impaled walk (slow walk)",
	callback = function()
				playIdleWalkPreset("Impaled walk", "111210841378590", "139186204185685", Enum.AnimationPriority.Action3, 5)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("heart"),
	name = "Red Eyes",
	description = "Red eyes animation with speed boost (35)",
	callback = function()
				playIdleWalkPreset("Red Eyes", "12581784105", "12581785298", Enum.AnimationPriority.Action3, 35)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("info"),
	name = "Napoleon Hands Behind",
	description = "Napoleon hands behind back pose",
	callback = function()
				playIdleWalkPreset("Napoleon", "103557875332543", "103557875332543", Enum.AnimationPriority.Action4, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("music"),
	name = "Freezing/Cold",
	description = "Cold shivering animation",
	callback = function()
				playIdleWalkPreset("Cold", "16863977222", "16876434500", Enum.AnimationPriority.Action3, nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("heart"),
	name = "Low Health",
	description = "Injured/low health animation",
	callback = function()
				playIdleWalkPreset("Low Health", "14970034680", "15530089342", Enum.AnimationPriority.Idle, nil)
			end,
})
		-- ===== COMBAT ANIMATIONS =====
		Tabs.Anims:CreateButton({ icon = getIcon("chevron"),
	name = "Musket Charge",
	description = "Musket charging animation (speed 24)",
	callback = function()
				playIdleWalkPreset("Musket Charge", "14292935158", "14292937831", Enum.AnimationPriority.Action3, 24)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("copy"),
	name = "Greatsword Charge",
	description = "Greatsword charging animation (speed 24)",
	callback = function()
				playIdleWalkPreset("Greatsword Charge", "14284611111", "17406602570", Enum.AnimationPriority.Action3, 24)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("shield"),
	name = "Bayonet Charge",
	description = "Standard bayonet charge (speed 24)",
	callback = function()
				playIdleWalkPreset("Bayonet Charge", "14284611111", "14284623849", Enum.AnimationPriority.Idle, 24)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("combat"),
	name = "Fake Bayonet",
	description = "Fake bayonet stance (click for stab)",
	callback = function()
				playIdleWalkPreset("Fake Bayonet", "12333492041", "12333492041", Enum.AnimationPriority.Action3, 17)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("combat"),
	name = "Gun Spin",
	description = "Spinning gun trick (looping)",
	callback = function()
				playLoopingPreset("Gun Spin", "15827239870", 0.73)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("player"),
	name = "Elbow Strike",
	description = "Elbow strike combo (looping)",
	callback = function()
				playLoopingPreset("Elbow Strike", "15345113937", 0.6)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("skull"),
	name = "Skibidi Fast Slash Ahhh",
	description = "Super fast slashing with spin",
	callback = function()
				local animator = getAnimator()
				if not animator then
					return
				end
				local char = LocalPlayer.Character
				local rootPart = char and char:FindFirstChild("HumanoidRootPart")
				if not rootPart then
					return
				end
				stopAllPresets()
				presetActiveStates["Skibidi Fast Slash Ahhh"] = true
				presetPlayingTracks["Skibidi Fast Slash Ahhh"] = {}
				local track = loadPresetTrack(animator, "12591938344", Enum.AnimationPriority.Action4, false)
				if not track then
					presetActiveStates["Skibidi Fast Slash Ahhh"] = nil
					return
				end
				table.insert(presetPlayingTracks["Skibidi Fast Slash Ahhh"], track)
				local rotationSpeed = 1440
				presetLoopConnections["Skibidi Fast Slash Ahhh"] = task.spawn(function()
					while presetActiveStates["Skibidi Fast Slash Ahhh"] do
						track:Play()
						task.wait(0.1)
						if rootPart then
							rootPart.CFrame = rootPart.CFrame * CFrame.Angles(0, mathRad(rotationSpeed * 0.1), 0)
						end
					end
				end)
				Window:Notify({
	title = "Animation Preset",
	content = "Skibidi Fast Slash Ahhh activated!",
	duration = 2,
	icon = getIcon("info"),
})
			end,
})
		-- ===== SPECIAL ANIMATIONS =====
		Tabs.Anims:CreateButton({ icon = getIcon("combat"),
	name = "Play Dead",
	description = "Play dead/faint animation",
	callback = function()
				playOneShotPreset("Play Dead", "89945348540089", nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("pvp"),
	name = "Sad Dance",
	description = "Sad dance (20 sec)",
	callback = function()
				playOneShotPreset("Sad Dance", "14860627011", 20)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("ghost"),
	name = "Flying",
	description = "Flying pose animation (looping)",
	callback = function()
				playLoopingPreset("Flying", "110087359963835", nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("ghost"),
	name = "Headless Horseman",
	description = "Headless horseman with music (speed 38)",
	callback = function()
				local animator, humanoid = getAnimator()
				if not animator then
					return
				end
				local char = LocalPlayer.Character
				stopAllPresets()
				presetActiveStates["Headless Horseman"] = true
				presetPlayingTracks["Headless Horseman"] = {}
				-- Create and play music
				local music = Instance.new("Sound")
				music.SoundId = "rbxassetid://1836635087"
				music.Looped = true
				music.Volume = 5
				music.Parent = char:FindFirstChild("Head") or char
				music:Play()
				humanoid.WalkSpeed = 38
				playIdleWalkPreset("Headless Horseman", "13936362530", "13936362530", Enum.AnimationPriority.Action3, 38)
				-- Store music for cleanup
				presetLoopConnections["Headless Horseman Music"] = music
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("heart"),
	name = "Eating Long Stick",
	description = "Eating something long (Gagging Noises)",
	callback = function()
				local animator = getAnimator()
				if not animator then
					return
				end
				stopAllPresets()
				presetActiveStates.Eating = true
				presetPlayingTracks.Eating = {}
				local track = loadPresetTrack(animator, "16863982325", Enum.AnimationPriority.Action4, false)
				if not track then
					presetActiveStates.Eating = nil
					return
				end
				table.insert(presetPlayingTracks.Eating, track)
				presetLoopConnections.Eating = task.spawn(function()
					while presetActiveStates.Eating do
						track:Play()
						track:AdjustSpeed(0)
						track.TimePosition = 1.8
						track:AdjustSpeed(1)
						task.wait(0.1)
					end
				end)
				Window:Notify({
	title = "Animation Preset",
	content = "Eating activated!",
	duration = 2,
	icon = getIcon("info"),
})
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("skull"),
	name = "Cross Use",
	description = "Using a cross animation",
	callback = function()
				playOneShotPreset("Cross Use", "15210536563", nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("target"),
	name = "Zombie Breaking The Door",
	description = "Zombie breaking door animation",
	callback = function()
				playOneShotPreset("Door Breach", "15593727441", nil)
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("alert"),
	name = "Crawford",
	description = "Crawford special animation",
	callback = function()
				playOneShotPreset("Crawford", "77859967130018", nil)
			end,
})
		-- ===== INJURY ANIMATIONS =====
		Tabs.Anims:CreateButton({ icon = getIcon("anims"),
	name = "Cuirassier Stabbed",
	description = "Stabbed by cuirassier animation",
	callback = function()
				local animator, humanoid = getAnimator()
				if not animator then
					return
				end
				stopAllPresets()
				presetActiveStates.CuirassierStabbed = true
				presetPlayingTracks.CuirassierStabbed = {}
				humanoid.WalkSpeed = 0
				local track1 = loadPresetTrack(animator, "121955221153387", Enum.AnimationPriority.Action4, false)
				if not track1 then
					humanoid.WalkSpeed = 16
					presetActiveStates.CuirassierStabbed = nil
					presetPlayingTracks.CuirassierStabbed = nil
					return
				end
				table.insert(presetPlayingTracks.CuirassierStabbed, track1)
				track1:Play()
				track1.Stopped:Once(function()
					-- Check if preset was stopped manually
					if not presetActiveStates.CuirassierStabbed then
						humanoid.WalkSpeed = 16
						return
					end
					local track2 = loadPresetTrack(animator, "111210841378590", Enum.AnimationPriority.Action4, true)
					if not track2 then
						presetActiveStates.CuirassierStabbed = nil
						presetPlayingTracks.CuirassierStabbed = nil
						humanoid.WalkSpeed = 16
						return
					end
					table.insert(presetPlayingTracks.CuirassierStabbed, track2)
					track2:Play()
					track2.Stopped:Once(function()
						finalizeCompletedPreset("CuirassierStabbed")
						humanoid.WalkSpeed = 16
					end)
				end)
				Window:Notify({
	title = "Animation Preset",
	content = "Stabbed animation playing!",
	duration = 2,
	icon = getIcon("anims"),
})
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("combat"),
	name = "Breaking Bones",
	description = "Bone breaking/fracture animation",
	callback = function()
				local animator, humanoid = getAnimator()
				if not animator then
					return
				end
				stopAllPresets()
				presetActiveStates["Breaking Bones"] = true
				presetPlayingTracks["Breaking Bones"] = {}
				humanoid.WalkSpeed = 0
				local track1 = loadPresetTrack(animator, "12333490324", Enum.AnimationPriority.Action4, false)
				if not track1 then
					humanoid.WalkSpeed = 16
					presetActiveStates["Breaking Bones"] = nil
					return
				end
				table.insert(presetPlayingTracks["Breaking Bones"], track1)
				track1:Play()
				track1.Stopped:Once(function()
					local track2 = loadPresetTrack(animator, "12333489072", Enum.AnimationPriority.Action4, false)
					if not track2 then
						humanoid.WalkSpeed = 16
						finalizeCompletedPreset("Breaking Bones")
						return
					end
					table.insert(presetPlayingTracks["Breaking Bones"], track2)
					track2:Play()
					task.delay(3, function()
						humanoid.WalkSpeed = 16
						finalizeCompletedPreset("Breaking Bones")
					end)
				end)
				Window:Notify({
	title = "Animation Preset",
	content = "Fracture animation playing!",
	duration = 2,
	icon = getIcon("anims"),
})
			end,
})
		-- ===== CINEMATIC SEQUENCES =====
		Tabs.Anims:CreateButton({ icon = getIcon("link"),
	name = "Bl\u{C3}\u{BC}cher",
	description = "Bl\u{C3}\u{BC}cher cinematic sequence",
	callback = function()
				local animator, humanoid = getAnimator()
				if not animator then
					return
				end
				stopAllPresets()
				presetActiveStates.Blucher = true
				-- Stop all current animations
				for _, track in humanoid:GetPlayingAnimationTracks() do
					track:Stop()
				end
				local animIds = { "15603033178", "16168689655", "15680560478", "15688743558", "15637342030" }
				local tracks = {}
				presetPlayingTracks.Blucher = tracks
				for i, id in animIds do
					tracks[i] = loadPresetTrack(animator, id, Enum.AnimationPriority.Action4, false)
					if not tracks[i] then
						stopAllPresets()
						return
					end
				end
				presetLoopConnections.Blucher = task.spawn(function()
					if not presetActiveStates.Blucher then
						return
					end
					tracks[1]:Play()
					tracks[1].Stopped:Wait()
					if not presetActiveStates.Blucher then
						return
					end
					tracks[2]:Play()
					tracks[2].Stopped:Wait()
					if not presetActiveStates.Blucher then
						return
					end
					tracks[3]:Play()
					task.wait(3)
					if tracks[3].IsPlaying then
						tracks[3]:Stop()
					end
					if not presetActiveStates.Blucher then
						return
					end
					tracks[4]:Play()
					tracks[4].Stopped:Wait()
					if not presetActiveStates.Blucher then
						return
					end
					tracks[3]:Play()
					task.wait(3)
					if tracks[3].IsPlaying then
						tracks[3]:Stop()
					end
					if not presetActiveStates.Blucher then
						return
					end
					tracks[5]:Play()
					tracks[5].Stopped:Wait()
					finalizeCompletedPreset("Blucher")
					Window:Notify({
	title = "Animation Preset",
	content = "Bl\u{C3}\u{BC}cher sequence complete!",
	duration = 2,
	icon = getIcon("info"),
})
				end)
				Window:Notify({
	title = "Animation Preset",
	content = "Bl\u{C3}\u{BC}cher sequence started!",
	duration = 2,
	icon = getIcon("info"),
})
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("settings"),
	name = "idk",
	description = "idk officer cinematic sequence",
	callback = function()
				local animator, humanoid = getAnimator()
				if not animator then
					return
				end
				stopAllPresets()
				presetActiveStates.Adjutant = true
				for _, track in humanoid:GetPlayingAnimationTracks() do
					track:Stop()
				end
				local animIds = { "15603037116", "15622136729", "15688841016", "15637317651" }
				local tracks = {}
				presetPlayingTracks.Adjutant = tracks
				for i, id in animIds do
					tracks[i] = loadPresetTrack(animator, id, Enum.AnimationPriority.Action4, false)
					if not tracks[i] then
						stopAllPresets()
						return
					end
				end
				presetLoopConnections.Adjutant = task.spawn(function()
					if not presetActiveStates.Adjutant then
						return
					end
					tracks[1]:Play()
					tracks[1].Stopped:Wait()
					if not presetActiveStates.Adjutant then
						return
					end
					tracks[2]:Play()
					tracks[2].Stopped:Wait()
					if not presetActiveStates.Adjutant then
						return
					end
					tracks[3]:Play()
					task.wait(9)
					if tracks[3].IsPlaying then
						tracks[3]:Stop()
					end
					if not presetActiveStates.Adjutant then
						return
					end
					tracks[4]:Play()
					tracks[4].Stopped:Wait()
					finalizeCompletedPreset("Adjutant")
					Window:Notify({
	title = "Animation Preset",
	content = "idk sequence complete!",
	duration = 2,
	icon = getIcon("info"),
})
				end)
				Window:Notify({
	title = "Animation Preset",
	content = "idk sequence started!",
	duration = 2,
	icon = getIcon("info"),
})
			end,
})
		Tabs.Anims:CreateButton({ icon = getIcon("skull"),
	name = "Barry",
	description = "Barry getting bitten cinematic sequence",
	callback = function()
				local animator, humanoid = getAnimator()
				if not animator then
					return
				end
				stopAllPresets()
				presetActiveStates.Barry = true
				for _, track in humanoid:GetPlayingAnimationTracks() do
					track:Stop()
				end
				local animIds = { "14284371664", "14284387207", "14284382730", "14304936421" }
				local tracks = {}
				presetPlayingTracks.Barry = tracks
				for i, id in animIds do
					tracks[i] = loadPresetTrack(animator, id, Enum.AnimationPriority.Action4, false)
					if not tracks[i] then
						stopAllPresets()
						return
					end
				end
				presetLoopConnections.Barry = task.spawn(function()
					if not presetActiveStates.Barry then
						return
					end
					tracks[1]:Play()
					tracks[1].Stopped:Wait()
					if not presetActiveStates.Barry then
						return
					end
					tracks[2]:Play()
					task.wait(10)
					if tracks[2].IsPlaying then
						tracks[2]:Stop()
					end
					if not presetActiveStates.Barry then
						return
					end
					tracks[3]:Play()
					tracks[3].Stopped:Wait()
					if not presetActiveStates.Barry then
						return
					end
					tracks[2]:Play(0, 1, -1)
					-- Play reversed
					task.wait(3)
					if tracks[2].IsPlaying then
						tracks[2]:Stop()
					end
					if not presetActiveStates.Barry then
						return
					end
					tracks[4]:Play()
					tracks[4].Stopped:Wait()
					finalizeCompletedPreset("Barry")
					Window:Notify({
	title = "Animation Preset",
	content = "Barry sequence complete!",
	duration = 2,
	icon = getIcon("info"),
})
				end)
				Window:Notify({
	title = "Animation Preset",
	content = "Barry sequence started!",
	duration = 2,
	icon = getIcon("info"),
})
			end,
})
	end
	-- End Animation Presets scope
	-- WalkSpeed scope (split to stay under 200 local registers)
	-- === WalkSpeed forcing ===
	desiredWalkSpeed = 16
	-- Global for keybind access
	walkLoopEnabled = false
	-- Global for keybind access
	do
		local heartbeatConn
		-- Use weak keys so entries for destroyed humanoids are garbage collected
		local humPropConns = setmetatable({}, { __mode = "k" })
		-- [Humanoid] = connection
		local function safeSetWalk(hum, speed)
			if not (hum and hum.Parent) then
				return
			end
			-- Game owns WalkSpeed via UserStates.SpeedController (priority
			-- sort; highest priority wins). Raw hum.WalkSpeed sets lose to it,
			-- so drive the "Haste" modifier at priority 100 instead.
			local sc
			pcall(function()
				local wsPlayers = Workspace:FindFirstChild("Players")
				local _sc2 = wsPlayers and LocalPlayer and wsPlayers:FindFirstChild(LocalPlayer.Name)
				local pf = _sc2
				local _sc3 = _sc2 and pf:FindFirstChild("UserStates")
				local us = _sc3
				local _sc4 = _sc3 and us:FindFirstChild("SpeedController")
				local scMod = _sc4
				if not _sc4 and LocalPlayer and LocalPlayer.Character then
					local cus = LocalPlayer.Character:FindFirstChild("UserStates")
					scMod = cus and cus:FindFirstChild("SpeedController")
				end
				if scMod and scMod:IsA("ModuleScript") then
					sc = require(scMod)
				end
			end)
			if type(sc) == "table" and type(sc.SetModifier) == "function" then
				pcall(function()
					sc.SetModifier("Haste", speed, 100)
				end)
			else
				pcall(function()
					hum.WalkSpeed = speed
				end)
			end
		end
		local function clearWalkMod()
			pcall(function()
				local wsPlayers = Workspace:FindFirstChild("Players")
				local _sc1 = wsPlayers and LocalPlayer and wsPlayers:FindFirstChild(LocalPlayer.Name)
				local pf = _sc1
				local _sc2 = _sc1 and pf:FindFirstChild("UserStates")
				local us = _sc2
				local _sc3 = _sc2 and us:FindFirstChild("SpeedController")
				local scMod = _sc3
				if _sc3 and scMod:IsA("ModuleScript") then
					local sc = require(scMod)
					if type(sc) == "table" and type(sc.RemoveModifier) == "function" then
						sc.RemoveModifier("Haste")
					end
				end
			end)
		end
		local function onHumanoidPropChanged(hum)
			-- immediate restore if WalkSpeed changed by something else
			return hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
				if walkLoopEnabled then
					safeSetWalk(hum, desiredWalkSpeed)
				end
			end)
		end
		function attachToCharacter(character)
			-- Global for keybind access
			if not character then
				return
			end
			local hum = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 2)
			if hum then
				-- ensure no duplicate connection
				if humPropConns[hum] then
					pcall(function()
						humPropConns[hum]:Disconnect()
					end)
					humPropConns[hum] = nil
				end
				humPropConns[hum] = onHumanoidPropChanged(hum)
				-- immediate enforce
				safeSetWalk(hum, desiredWalkSpeed)
			end
		end
		local function detachAllHumanoidConns()
			for _, conn in humPropConns do
				pcall(function()
					conn:Disconnect()
				end)
			end
			humPropConns = setmetatable({}, { __mode = "k" })
		end
		function startWalkForceLoop()
			-- Global for keybind access
			if heartbeatConn then
				heartbeatConn:Disconnect()
			end
			local _walkForceLastCheck = 0
			heartbeatConn = RunService.Heartbeat:Connect(function()
				if not walkLoopEnabled then
					return
				end
				local now = time()
				if now - _walkForceLastCheck < 0.5 then
					return
				end
				_walkForceLastCheck = now
				local _sc1 = LocalPlayer and LocalPlayer.Character
				local char = _sc1
				if _sc1 then
					local hum = char:FindFirstChildOfClass("Humanoid")
					if hum then
						-- enforce periodically as a safety net
						safeSetWalk(hum, desiredWalkSpeed)
						-- ensure we have a property watcher attached
						if not humPropConns[hum] then
							humPropConns[hum] = onHumanoidPropChanged(hum)
						end
					end
				end
			end)
		end
		function stopWalkForceLoop()
			-- Global for keybind access
			if heartbeatConn then
				heartbeatConn:Disconnect()
				heartbeatConn = nil
			end
			detachAllHumanoidConns()
			clearWalkMod()
			-- restore default on toggle off
			pcall(function()
				local _sc1 = LocalPlayer and LocalPlayer.Character
				local char = _sc1
				if _sc1 then
					local hum = char:FindFirstChildOfClass("Humanoid")
					if hum then
						hum.WalkSpeed = 16
					end
				end
			end)
		end
		-- keep hooking on character spawn
		if LocalPlayer then
			_G.KatchiConns = _G.KatchiConns or {}
			if _G.KatchiConns.walkForceRespawn then
				pcall(function()
					_G.KatchiConns.walkForceRespawn:Disconnect()
				end)
			end
			_G.KatchiConns.walkForceRespawn = LocalPlayer.CharacterAdded:Connect(function(char)
				-- wait briefly for humanoid to exist
				task.wait(0.15)
				if walkLoopEnabled then
					attachToCharacter(char)
					startWalkForceLoop()
				end
			end)
		end
		-- Movement UI: slider max 60 via SpeedController "Haste" (does NOT immediately apply - waits for toggle)
		Tabs.LocalPlayer:CreateSlider({ icon = getIcon("anims"),
	name = "WalkSpeed",
	description = "Set walkspeed value",
	range = { 16, 60 },
	increment = 0.1,
	value = desiredWalkSpeed or 16,
	flag = "Movement_1",
	callback = function(v)
				local mathClamp_v1 = mathClamp
				local _sc1 = tonumber(v)
				desiredWalkSpeed = mathClamp_v1(_sc1 or desiredWalkSpeed, 16, 60)
				-- Only apply if the toggle is already enabled
				if walkLoopEnabled then
					local _sc2 = LocalPlayer and LocalPlayer.Character
					local char = _sc2
					if _sc2 then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum then
							safeSetWalk(hum, desiredWalkSpeed)
						end
					end
				end
			end,
})
	end
	local ApplyWalkSpeedToggle = Tabs.LocalPlayer:CreateToggle({ icon = getIcon("zap"),
	name = "Apply WalkSpeed",
	description = "Force Walkspeed",
	value = false,
	flag = "Movement_2",
	callback = function(state)
			walkLoopEnabled = state
			if state then
				-- attach to current character, start heartbeat enforcement
				if LocalPlayer and LocalPlayer.Character then
					attachToCharacter(LocalPlayer.Character)
				end
				startWalkForceLoop()
				Window:Notify({
	title = "Movement",
	content = "WalkSpeed enabled.",
	duration = 2,
	icon = getIcon("move"),
})
			else
				stopWalkForceLoop()
				Window:Notify({
	title = "Movement",
	content = "WalkSpeed disabled.",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end,
})
	Toggles["Movement_2"] = ApplyWalkSpeedToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.ApplyWalkSpeed = ApplyWalkSpeedToggle
	-- end WalkSpeed scope
	-- NoJump scope (split to stay under 200 local registers)
	-- === No Jump Cooldown ===
	-- Game files: Workspace.Players.<name>.Interact gates JumpRequest
	-- behind a 1s debounce (u186 flag): each accepted jump sets JumpPower
	-- 30 for one frame, then task.wait(1) before the next is allowed.
	-- While debounced the game zeroes JumpPower, so the impulse below
	-- re-asserts 30 AND forces the jump in the same frame (order-free).
	-- Pin lock and the impulse itself are untouched.
	NoJumpCooldownEnabled = false
	-- Global for keybind access
	do
		local jumpCooldownConn, njcPowerLockConn
		local njcCharHooked = false
		local njcLastImpulse = 0
		local njcReleaseHooked = false
		local function njcGetPin()
			local wp = Workspace:FindFirstChild("Players")
			local _sc1 = wp and LocalPlayer and wp:FindFirstChild(LocalPlayer.Name)
			local f = _sc1
			local _sc2 = _sc1 and f:FindFirstChild("UserStates")
			local us = _sc2
			return _sc2 and us:FindFirstChild("Pin")
		end
		-- Normal jump, no cooldown (diddy-style): JumpPower pinned at 30 so
		-- the game's debounce can never zero it, and the jump itself is a
		-- grounded velocity kick + ChangeState. Grounded-only means it never
		-- fights ladders, swimming or mid-air states (no sinking).
		local function njcImpulse()
			if not NoJumpCooldownEnabled then
				return false
			end
			local _sc1 = LocalPlayer and LocalPlayer.Character
			local char = _sc1
			local hum = _sc1 and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if not hum or not hum.Parent or not hrp then
				return false
			end
			local pin = njcGetPin()
			if pin and pin.Value ~= "None" then
				return false
			end
			if hum.FloorMaterial == Enum.Material.Air then
				return false
			end
			-- One clean hop per takeoff: stacked impulses right after liftoff
			-- would pile velocity and make held jumps higher than taps.
			local nowKick = os.clock()
			if nowKick - njcLastImpulse < 0.2 then
				return false
			end
			njcLastImpulse = nowKick
			return (pcall(function()
				hum.JumpPower = 30
				local v = hrp.AssemblyLinearVelocity
				hrp.AssemblyLinearVelocity = v3new(v.X, 30, v.Z)
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end))
		end
		local function njcOnJump()
			njcImpulse()
		end
		-- Mobile hold-to-bhop: the touch jump button only fires per tap, so
		-- holding it loops the impulse. Buttons are discovered at runtime
		-- (default TouchGui JumpButton + any custom jump button).
		local njcJumpHeld = false
		local njcJumpLoopRunning = false
		local njcHookedButtons = {}
		local function njcHoldLoop()
			if njcJumpLoopRunning then
				return
			end
			njcJumpLoopRunning = true
			-- Dead-man cap: a missed release can never stick the loop forever.
			local deadline = os.clock() + 5
			while njcJumpHeld and NoJumpCooldownEnabled and os.clock() < deadline do
				njcImpulse()
				task.wait(0.07)
			end
			njcJumpHeld = false
			njcJumpLoopRunning = false
		end
		local function njcHookButton(btn)
			if not btn or njcHookedButtons[btn] then
				return
			end
			njcHookedButtons[btn] = true
			pcall(function()
				btn.InputBegan:Connect(function(input)
					-- Hold-to-bhop is touch-only; mouse clicks fire one impulse
					-- so a desktop click can never stick the hold loop on.
					if input.UserInputType == Enum.UserInputType.Touch then
						njcImpulse()
						njcJumpHeld = true
						task.spawn(njcHoldLoop)
					elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
						njcImpulse()
					end
				end)
			end)
			pcall(function()
				btn.InputEnded:Connect(function(input)
					local t = input.UserInputType
					if t == Enum.UserInputType.Touch then
						njcFinishHop()
						njcJumpHeld = false
					elseif t == Enum.UserInputType.MouseButton1 then
						njcJumpHeld = false
					end
				end)
			end)
		end
		local function njcFindJumpButtons()
			local found = {}
			pcall(function()
				local _sc1 = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
				local pg = _sc1
				if _sc1 then
					local touchGui = pg:FindFirstChild("TouchGui")
					if touchGui then
						local frame = touchGui:FindFirstChild("TouchControlFrame")
						local _sc2 = frame and frame:FindFirstChild("JumpButton")
						local jb = _sc2
						if _sc2 then
							table.insert(found, jb)
						end
					end
					for _, d in pg:GetDescendants() do
						if d:IsA("TextButton") or d:IsA("ImageButton") then
							local nm = tostring(d.Name or ""):lower()
							local tx = ""
							pcall(function()
								tx = tostring(d.Text or ""):lower()
							end)
							if nm:find("jump", 1, true) or tx ~= "" and tx:find("jump", 1, true) then
								table.insert(found, d)
							end
						end
					end
				end
			end)
			return found
		end
		-- Hop completer: a quick tap releases mid-ascent and the engine cuts
		-- the hop short (tap = no jump, hold = full hop). Re-kick on early
		-- release so every tap delivers the same full hop as a hold.
		local function njcFinishHop()
			if not NoJumpCooldownEnabled then
				return
			end
			local nowRel = os.clock()
			if nowRel - njcLastImpulse > 0.3 then
				return
			end
			local _sc1 = LocalPlayer and LocalPlayer.Character
			local char = _sc1
			local hum = _sc1 and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if not hum or not hum.Parent or not hrp then
				return
			end
			local pin = njcGetPin()
			if pin and pin.Value ~= "None" then
				return
			end
			local v = hrp.AssemblyLinearVelocity
			if v.Y < 5 then
				return
			end
			njcLastImpulse = nowRel
			pcall(function()
				hum.JumpPower = 30
				hrp.AssemblyLinearVelocity = v3new(v.X, 30, v.Z)
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end)
		end
		-- Pin JumpPower at 30 on this humanoid; re-applied instantly on
		-- toggle (no respawn needed) and re-pinned after every respawn.
		local function njcLockPower(hum)
			if njcPowerLockConn then
				pcall(function()
					njcPowerLockConn:Disconnect()
				end)
				njcPowerLockConn = nil
			end
			if not hum or not hum.Parent then
				return
			end
			hum.JumpPower = 30
			njcPowerLockConn = hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
				if NoJumpCooldownEnabled and hum.Parent and hum.JumpPower ~= 30 then
					hum.JumpPower = 30
				end
			end)
		end
		function setNoJumpCooldown(state)
			-- Global for keybind access
			NoJumpCooldownEnabled = state
			if state then
				if jumpCooldownConn then
					pcall(function()
						jumpCooldownConn:Disconnect()
					end)
					jumpCooldownConn = nil
				end
				jumpCooldownConn = UserInputService.JumpRequest:Connect(njcOnJump)
				local _sc1 = LocalPlayer and LocalPlayer.Character
				local char = _sc1
				local _sc2 = _sc1
				if _sc1 then
					local njcLockPower_v1 = njcLockPower
					_sc2 = char:FindFirstChildOfClass("Humanoid")
				end
				njcLockPower(_sc2)
				if not njcCharHooked then
					njcCharHooked = true
					pcall(function()
						LocalPlayer.CharacterAdded:Connect(function(newChar)
							if not NoJumpCooldownEnabled then
								return
							end
							task.wait(0.3)
							if LocalPlayer.Character ~= newChar then
								return
							end
							local _sc3 = newChar
							if newChar then
								local njcLockPower_v1 = njcLockPower
								_sc3 = newChar:FindFirstChildOfClass("Humanoid")
							end
							njcLockPower(_sc3)
						end)
					end)
				end
				task.spawn(function()
					while NoJumpCooldownEnabled do
						for _, b in njcFindJumpButtons() do
							njcHookButton(b)
						end
						task.wait(2)
					end
				end)
				if not njcReleaseHooked then
					njcReleaseHooked = true
					pcall(function()
						UserInputService.InputEnded:Connect(function(input)
							if input.KeyCode == Enum.KeyCode.Space then
								njcFinishHop()
							end
						end)
					end)
				end
				Window:Notify({
	title = "Movement",
	content = "No Jump Cooldown enabled.",
	duration = 2,
	icon = getIcon("move"),
})
			else
				njcJumpHeld = false
				if jumpCooldownConn then
					pcall(function()
						jumpCooldownConn:Disconnect()
					end)
					jumpCooldownConn = nil
				end
				if njcPowerLockConn then
					pcall(function()
						njcPowerLockConn:Disconnect()
					end)
					njcPowerLockConn = nil
				end
				pcall(function()
					local _sc1 = LocalPlayer and LocalPlayer.Character
					local char = _sc1
					local _sc2 = _sc1 and char:FindFirstChildOfClass("Humanoid")
					local hum = _sc2
					if _sc2 then
						hum.JumpPower = 0
					end
				end)
				Window:Notify({
	title = "Movement",
	content = "No Jump Cooldown disabled.",
	duration = 2,
	icon = getIcon("move"),
})
			end
		end
	end
	local NoJumpCooldownToggle = Tabs.LocalPlayer:CreateToggle({ icon = getIcon("zap"),
	name = "No Jump Cooldown",
	description = "Removes the jump cooldown. Nothing else changed.",
	value = false,
	flag = "NoJumpCooldown",
	callback = function(state)
			setNoJumpCooldown(state)
		end,
})
	Toggles["NoJumpCooldown"] = NoJumpCooldownToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.NoJumpCooldown = NoJumpCooldownToggle
	-- end NoJump scope
	-- Music scope (split to stay under 200 local registers)
	-- === SHARED MUSIC SYSTEM VARIABLES (used by both Presets and Background Music sections) ===
	local currentMusicSound
	local musicEnabled = false
	local musicVolume = 0.5
	local selectedAudioData
	local function getMusicSound()
		if not currentMusicSound or not currentMusicSound.Parent then
			currentMusicSound = Instance.new("Sound")
			currentMusicSound.Name = "Ambient"
			currentMusicSound.Parent = SoundService
			currentMusicSound.Looped = true
			currentMusicSound.Volume = musicVolume
		end
		return currentMusicSound
	end
	-- === MUSIC PRESETS SECTION ===
	local MUSIC_PRESETS = { { name = "1812 Overture", id = "1838603000" },
		{ name = "Facing the Inevitable", id = "1848015112" },
		{ name = "Fraught Anxiety", id = "1835318303" }, { name = "Finale London", id = "1835264051" },
		{ name = "The Final Push", id = "1835172813" }, { name = "Winter", id = "1848052307" },
		{ name = "Summer", id = "1842159809" }, { name = "Egmont Overture", id = "1843531626" },
		{ name = "Bach's Fugue in G Minor", id = "107360532004113" },
		{ name = "Bach's Toccata and Fugue in D Minor", id = "1836635015" },
		{ name = "Pachelbel's Toccata and Fugue in D Minor", id = "1847145765" },
		{ name = "My Love Is but a Lassie Yet", id = "1840466666" },
		{ name = "Ode To Joy", id = "1848044822" }
	}
	local presetDropdownValues = {}
	local presetNameToData = {}
	for _, preset in MUSIC_PRESETS do
		table.insert(presetDropdownValues, preset.name)
		presetNameToData[preset.name] = preset
	end
	local selectedPreset
	local MusicPresetsSection = (function() Tabs.Music:CreateSection({ icon = getIcon("settings"), name = "Music" }); return Tabs.Music end)();
	Tabs.Music:CreateDropdown({ icon = getIcon("disc"),
	name = "Select Preset",
	description = "Choose a preset track to play",
	options = presetDropdownValues,
	multiSelect = false,
	flag = "BGMusic_Preset",
	callback = function(selected)
			if selected and presetNameToData[selected] then
				selectedPreset = presetNameToData[selected]
			end
		end,
})
	Tabs.Music:CreateButton({ icon = getIcon("anims"),
	name = "Play Preset",
	description = "Play the selected preset track",
	callback = function()
			if selectedPreset then
				pcall(function()
					local sound = getMusicSound()
					sound.SoundId = "rbxassetid://" .. selectedPreset.id
					sound.Volume = musicVolume
					sound:Play()
					selectedAudioData = { name = selectedPreset.name, id = tonumber(selectedPreset.id) }
					musicEnabled = true
					Window:Notify({
	title = "Music Presets",
	content = "Playing: " .. selectedPreset.name,
	duration = 3,
	icon = getIcon("info"),
})
				end)
			else
				Window:Notify({
	title = "Music Presets",
	content = "Select a preset first!",
	duration = 3,
	icon = getIcon("music"),
})
			end
		end,
})
	Tabs.Music:CreateButton({ icon = getIcon("stop"),
	name = "Stop All Music",
	description = "Stop all sounds playing in the game",
	callback = function()
			pcall(function()
				if currentMusicSound and currentMusicSound.Parent then
					currentMusicSound:Stop()
				end
				musicEnabled = false
				selectedAudioData = nil
				selectedPreset = nil
				local function stopAllSounds(parent)
					for _, child in parent:GetDescendants() do
						if child:IsA("Sound") then
							pcall(function()
								child:Stop()
							end)
						end
					end
				end
				stopAllSounds(game:GetService("Workspace"))
				stopAllSounds(SoundService)
			end)
			Window:Notify({
	title = "Music Presets",
	content = "All music stopped!",
	duration = 3,
	icon = getIcon("music"),
})
		end,
})
	-- === BACKGROUND MUSIC SYSTEM (Game Audio Scanner) ===
	local BackgroundMusicSection = Tabs.Music;
	-- Function to extract audio ID
	local function extractAudioId(soundIdString)
		if not soundIdString or soundIdString == "" then
			return nil
		end
		local id = string.match(soundIdString, "rbxassetid://(%d+)")
		if id then
			return tonumber(id)
		end
		local id_s1 = string.match(soundIdString, "^(%d+)$")
		if id_s1 then
			return tonumber(id_s1)
		end
		return nil
	end
	-- Play music
	local function playMusic(audioData)
		if not audioData then
			return
		end
		pcall(function()
			local sound = getMusicSound()
			sound.SoundId = "rbxassetid://" .. audioData.id
			sound.Volume = musicVolume
			sound:Play()
			selectedAudioData = audioData
			Window:Notify({
	title = "Background Music",
	content = "Playing: " .. audioData.name,
	duration = 2,
	icon = getIcon("info"),
})
		end)
	end
	-- Stop music
	local function stopMusic()
		if currentMusicSound and currentMusicSound.Parent then
			currentMusicSound:Stop()
		end
	end
	-- Update volume
	local function updateVolume(volume)
		musicVolume = volume
		if currentMusicSound and currentMusicSound.Parent then
			currentMusicSound.Volume = volume
		end
	end
	-- Cleanup
	local function cleanupMusic()
		stopMusic()
		if currentMusicSound and currentMusicSound.Parent then
			currentMusicSound:Destroy()
			currentMusicSound = nil
		end
	end
	-- Custom ID input
	local customAudioId = ""
	Tabs.Music:CreateText({ icon = getIcon("music"), text = "Custom Audio ID\nEnter any Roblox audio asset ID to play it directly" })
	Tabs.Music:CreateInput({ icon = getIcon("disc"),
	name = "Audio ID",
	description = "Paste a Roblox audio asset ID (numbers only)",
	value = "",
	placeholder = "e.g. 1836635087",
	flag = "Misc_71",
	callback = function(text)
			customAudioId = text:match("^%s*(.-)%s*$")
		end,
})
	-- trim whitespace
	Tabs.Music:CreateButton({ icon = getIcon("search"),
	name = "Play Custom ID",
	description = "Play the audio ID entered above",
	callback = function()
			local id = customAudioId:match("rbxassetid://(%d+)") or customAudioId:match("^(%d+)$")
			if id and id ~= "" then
				pcall(function()
					local sound = getMusicSound()
					sound.SoundId = "rbxassetid://" .. id
					sound.Volume = musicVolume
					sound:Play()
					selectedAudioData = { name = "Custom ID: " .. id, id = tonumber(id) }
					musicEnabled = true
					Window:Notify({
	title = "Background Music",
	content = "Playing Custom ID: " .. id,
	duration = 3,
	icon = getIcon("info"),
})
				end)
			else
				Window:Notify({
	title = "Background Music",
	content = "Enter a valid audio ID first!",
	duration = 3,
	icon = getIcon("music"),
})
			end
		end,
})
	-- Enable toggle
	Tabs.Music:CreateToggle({ icon = getIcon("play"),
	name = "Enable Background Music",
	description = "Play selected background music",
	value = false,
	flag = "BGMusic_Enable",
	callback = function(state)
			musicEnabled = state
			if state then
				if selectedAudioData then
					playMusic(selectedAudioData)
				end
			else
				stopMusic()
				Window:Notify({
	title = "Background Music",
	content = "Stopped",
	duration = 2,
	icon = getIcon("info"),
})
			end
		end,
})
	-- Volume
	Tabs.Music:CreateSlider({ icon = getIcon("disc"),
	name = "Volume",
	description = "Adjust volume (0-100%)",
	range = { 0, 100 },
	increment = 0.1,
	value = 50,
	flag = "BGMusic_Volume",
	callback = function(value)
			updateVolume(value / 100)
		end,
})
	-- Pause/Resume
	Tabs.Music:CreateButton({ icon = getIcon("package"),
	name = "Pause",
	description = "Pause music",
	callback = function()
			if currentMusicSound and currentMusicSound.Parent then
				currentMusicSound:Pause()
				Window:Notify({
	title = "Background Music",
	content = "Paused",
	duration = 2,
	icon = getIcon("info"),
})
			end
		end,
})
	Tabs.Music:CreateButton({ icon = getIcon("disc"),
	name = "Resume",
	description = "Resume music",
	callback = function()
			if currentMusicSound and currentMusicSound.Parent then
				currentMusicSound:Resume()
				Window:Notify({
	title = "Background Music",
	content = "Resumed",
	duration = 2,
	icon = getIcon("info"),
})
			end
		end,
})
	Tabs.Music:CreateButton({ icon = getIcon("send"),
	name = "Copy Audio ID",
	description = "Copy the current audio ID to clipboard",
	callback = function()
			if selectedAudioData and selectedAudioData.id then
				setclipboard(tostring(selectedAudioData.id))
				Window:Notify({
	title = "Background Music",
	content = "Copied ID: " .. tostring(selectedAudioData.id),
	duration = 3,
	icon = getIcon("info"),
})
			elseif currentMusicSound and currentMusicSound.Parent and currentMusicSound.SoundId ~= "" then
				local id = extractAudioId(currentMusicSound.SoundId)
				if id then
					setclipboard(tostring(id))
					Window:Notify({
	title = "Background Music",
	content = "Copied ID: " .. tostring(id),
	duration = 3,
	icon = getIcon("info"),
})
				else
					Window:Notify({
	title = "Background Music",
	content = "No audio ID found!",
	duration = 3,
	icon = getIcon("music"),
})
				end
			else
				Window:Notify({
	title = "Background Music",
	content = "No audio selected!",
	duration = 3,
	icon = getIcon("music"),
})
			end
		end,
})
	-- Cleanup
	game:GetService("Players").LocalPlayer.AncestryChanged:Connect(function()
		cleanupMusic()
	end)
	-- end Music scope
	-- Streamer scope (split to stay under 200 local registers)
	-- ===== STREAMER MODE =====
	local playerOriginalNames = setmetatable({}, { __mode = "k" })
	local playerAnonNames = setmetatable({}, { __mode = "k" })
	local streamerModeConnections = {}
	local streamerPlayerConnections = {}
	-- [player] = { charConn = ... }
	local anonymousNamePool = { "Player", "Gamer", "Soldier", "Warrior", "Fighter", "Guardian", "Knight", "Scout", "Hunter",
		"Ranger", "Trooper", "Captain", "Sergeant", "Private", "Recruit", "Veteran", "Hero", "Champion",
		"Legend", "Rookie", "Streamer", "Viewer", "Subscriber", "Chatter", "Anonymous", "Mystery", "Unknown",
		"Hidden", "Secret", "Shadow", "Ghost", "Phantom", "Alpha", "Bravo", "Charlie", "Delta", "Echo",
		"Foxtrot", "Golf", "Hotel", "RedTeam", "BlueTeam", "GreenTeam", "YellowTeam", "OrangeTeam",
		"PurpleTeam"
	}
	local function generateRandomName()
		local baseName = anonymousNamePool[math.random(1, #anonymousNamePool)]
		local suffix = math.random(1000, 9999)
		return baseName .. suffix
	end
	local function getAnonymousName(player)
		-- 1. Check if we already have an anonymous name for this player
		local anonName = playerAnonNames[player]
		-- 2. If we don't have one yet, generate it and store it directly
		if not anonName then
			anonName = generateRandomName()
			local playerOriginalNames_v1 = playerOriginalNames
			local _sc1 = player.DisplayName
			playerOriginalNames_v1[player] = _sc1 or player.Name
			playerAnonNames[player] = anonName
		end
		-- 3. Return the name (Super fast direct lookup!)
		return anonName
	end
	local function applyStreamerModeToPlayer(player)
		if not streamerModeEnabled then
			return
		end
		if not player or not player.Character then
			return
		end
		local anonymousName = getAnonymousName(player)
		-- PERF: already anonymized (periodic refresh) - nothing to do
		local _sc2 = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local currentHum = _sc2
		if _sc2 and currentHum.DisplayName == anonymousName then
			return
		end
		-- Find and modify all name displays on the character
		pcall(function()
			local char = player.Character
			-- Look for Humanoid and modify DisplayName (visual only, doesn't affect actual name)
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if humanoid then
				pcall(function()
					humanoid.DisplayName = anonymousName
				end)
			end
			-- Look for any BillboardGui with name labels
			for _, gui in char:GetDescendants() do
				if gui:IsA("BillboardGui") then
					for _, label in gui:GetDescendants() do
						if label:IsA("TextLabel") or label:IsA("TextButton") then
							-- Check if label contains the player's name
							local text = label.Text or ""
							if text:find(player.Name) or text:find(player.DisplayName or "") then
								local _t32406 = text:gsub(player.Name, anonymousName)
								local _sc6_s1 = player.DisplayName or player.Name
								label.Text = _t32406:gsub(_sc6_s1, anonymousName)
							end
						end
					end
				end
			end
		end)
	end
	local function restorePlayerName(player)
		if not player or not player.Character then
			return
		end
		local data = playerOriginalNames[player]
		if not data then
			return
		end
		pcall(function()
			local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				pcall(function()
					humanoid.DisplayName = data.original
				end)
			end
		end)
	end
	local function applyStreamerModeToAllPlayers()
		for _, player in Players:GetPlayers() do
			applyStreamerModeToPlayer(player)
		end
	end
	local function setupStreamerModeConnections()
		-- Clean up existing connections
		for _, conn in streamerModeConnections do
			pcall(function()
				conn:Disconnect()
			end)
		end
		streamerModeConnections = {}
		for _, conns in streamerPlayerConnections do
			for _, conn in conns do
				pcall(function()
					conn:Disconnect()
				end)
			end
		end
		streamerPlayerConnections = {}
		if not streamerModeEnabled then
			return
		end
		local function setupPlayerStreamerConn(player)
			if streamerPlayerConnections[player] then
				return
			end
			local conns = {}
			local charConn = player.CharacterAdded:Connect(function()
				task.wait(0.5)
				applyStreamerModeToPlayer(player)
			end)
			table.insert(conns, charConn)
			streamerPlayerConnections[player] = conns
		end
		-- Apply to new players
		table.insert(streamerModeConnections, Players.PlayerAdded:Connect(function(player)
			setupPlayerStreamerConn(player)
		end))
		-- Clean caches and dynamic connections for players that leave so they don't leak
		table.insert(streamerModeConnections, Players.PlayerRemoving:Connect(function(player)
			restorePlayerName(player)
			playerOriginalNames[player] = nil
			playerAnonNames[player] = nil
			local conns = streamerPlayerConnections[player]
			if conns then
				for _, conn in conns do
					pcall(function()
						conn:Disconnect()
					end)
				end
				streamerPlayerConnections[player] = nil
			end
		end))
		-- Re-apply when characters respawn for existing players
		for _, player in Players:GetPlayers() do
			setupPlayerStreamerConn(player)
		end
		-- Periodic refresh to catch any reset names - PERF: increased to 10s (was 2s)
		local _streamerLastRefresh = 0
		table.insert(streamerModeConnections, RunService.Heartbeat:Connect(function()
			if not streamerModeEnabled then
				return
			end
			local now = time()
			if now - _streamerLastRefresh < 10 then
				return
			end
			_streamerLastRefresh = now
			applyStreamerModeToAllPlayers()
		end))
	end
	-- Auto-enable streamer mode if _G.StreamerMode is true
	if streamerModeEnabled then
		task.defer(function()
			task.wait(0.5)
			-- Wait for UI to initialize
			applyStreamerModeToAllPlayers()
			setupStreamerModeConnections()
			Window:Notify({
	title = "Streamer Mode",
	content = "Enabled - All player names are anonymous",
	duration = 3,
	icon = getIcon("player"),
})
		end)
	end
end
-- end Streamer scope
-- end of Utilities Tab
-- // Maps Hacks Tab
do
	local MapsHacksTab = Tabs.Automation
	local BerezinaSection = (function() Tabs.Automation:CreateSection({ icon = getIcon("automation"), name = "Berezina" }); return Tabs.Automation end)();
	-- ===== BEREZINA MAP FEATURES =====
	-- Auto Repair Bridge
	local autoRepairBridgeEnabled = false
	local autoRepairBridgeConn
	-- Cache bridge reference to avoid repeated FindFirstChild calls
	local cachedBridge
	local lastBridgeCheck = 0
	local BRIDGE_CACHE_INTERVAL = 2
	-- Re-check bridge existence every 2 seconds
	local function getNearestBridgeConstruct()
		local char = LocalPlayer.Character
		if not char then
			return nil
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then
			return nil
		end
		local rootPos = root.Position
		-- Cache bridge reference
		local now = time()
		if now - lastBridgeCheck > BRIDGE_CACHE_INTERVAL then
			lastBridgeCheck = now
			cachedBridge = nil
			pcall(function()
				local berezina = Workspace:FindFirstChild("Berezina")
				if berezina then
					local modes = berezina:FindFirstChild("Modes")
					if modes then
						local holdout = modes:FindFirstChild("Holdout")
						if holdout then
							cachedBridge = holdout:FindFirstChild("Bridge")
						end
					end
				end
			end)
		end
		if not cachedBridge or not cachedBridge.Parent then
			cachedBridge = nil
			return nil
		end
		local nearest, dist = nil, mathHuge
		-- Use GetChildren once and iterate (avoids creating new table every call)
		local sections = cachedBridge:GetChildren()
		for i = 1, #sections do
			local section = sections[i]
			if not section then
				continue
			end
			-- Check Posts
			local posts = section:FindFirstChild("Posts")
			if posts then
				local postParts = posts:GetChildren()
				for j = 1, #postParts do
					local part = postParts[j]
					if part and part:IsA("BasePart") then
						local health = part:FindFirstChild("ConstructHealth")
						if health then
							local d = (part.Position - rootPos).Magnitude
							if d < dist then
								dist = d
								nearest = health
							end
						end
					end
				end
			end
			-- Check Beam
			local beam = section:FindFirstChild("Beam")
			if beam then
				local beamHealth = beam:FindFirstChild("ConstructHealth")
				if beamHealth then
					local d = (beam.Position - rootPos).Magnitude
					if d < dist then
						dist = d
						nearest = beamHealth
					end
				end
			end
			-- Check Joists
			local sectionChildren = section:GetChildren()
			for j = 1, #sectionChildren do
				local joists = sectionChildren[j]
				if joists and joists.Name == "Joists" then
					local joistsHealth = joists:FindFirstChild("ConstructHealth")
					if joistsHealth then
						local d = (joists.Position - rootPos).Magnitude
						if d < dist then
							dist = d
							nearest = joistsHealth
						end
					end
				end
			end
		end
		return nearest
	end
	local function doRepairBridge()
		local target = getNearestBridgeConstruct()
		if not target then
			return
		end
		local char = LocalPlayer.Character
		if not char then
			return
		end
		-- Method 1: Check workspace.Players folder (where remotes actually are)
		local hammerRemote
		local wsPlayers = Workspace:FindFirstChild("Players")
		if wsPlayers then
			local playerFolder = wsPlayers:FindFirstChild(LocalPlayer.Name)
			if playerFolder then
				local _sc1_s1 = playerFolder:FindFirstChild("Hammer") or playerFolder:FindFirstChild("Claw Hammer")
				local hammerFolder = _sc1_s1
				if _sc1_s1 and hammerFolder:FindFirstChild("RemoteEvent") then
					hammerRemote = hammerFolder.RemoteEvent
				end
			end
		end
		-- Method 2: Find hammer in backpack or character
		if not hammerRemote then
			local _sc1_s1 = LocalPlayer.Backpack:FindFirstChild("Hammer")
				or LocalPlayer.Backpack:FindFirstChild("Claw Hammer")
			local _sc1_s2 = _sc1_s1 or char:FindFirstChild("Hammer")
			local _sc1_s3 = _sc1_s2 or char:FindFirstChild("Claw Hammer")
			local hammer = _sc1_s3
			if _sc1_s3 and hammer:FindFirstChild("RemoteEvent") then
				hammerRemote = hammer.RemoteEvent
			end
		end
		if not hammerRemote then
			return
		end
		pcall(function()
			hammerRemote:FireServer("Repair", target)
		end)
	end
	local autoRepairBridgeTicker = 0
	local AutoRepairBridgeToggle = Tabs.Automation:CreateToggle({ icon = getIcon("hammer"),
	name = "Auto Repair Bridge",
	description = "Automatically repairs the bridge.",
	value = false,
	flag = "Berezina_AutoRepairBridge",
	callback = function(state)
			autoRepairBridgeEnabled = state
			if state then
				if autoRepairBridgeConn then
					autoRepairBridgeConn:Disconnect()
				end
				autoRepairBridgeTicker = 0
				autoRepairBridgeConn = RunService.Heartbeat:Connect(function(dt)
					if not autoRepairBridgeEnabled then
						return
					end
					-- Jittered throttle so the cadence is not perfectly periodic
					autoRepairBridgeTicker = autoRepairBridgeTicker + (dt or 0)
					if autoRepairBridgeTicker < 0.18 + math.random() * 0.12 then
						return
					end
					autoRepairBridgeTicker = -math.random() * 0.03
					doRepairBridge()
				end)
				Window:Notify({
	title = "Auto Repair Bridge",
	content = "Enabled",
	duration = 3,
	icon = getIcon("info"),
})
			elseif autoRepairBridgeConn then
				autoRepairBridgeConn:Disconnect()
				autoRepairBridgeConn = nil
			end
		end,
})
	Toggles["Berezina_AutoRepairBridge"] = AutoRepairBridgeToggle
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements.AutoRepairBridge = AutoRepairBridgeToggle
	-- Auto Grab Log (finds nearest log)
	local autoGrabLogEnabled = false
	local autoGrabLogThread
	local AUTO_GRAB_LOG_MAX_DISTANCE = 7
	-- Only fire if within 7 studs
	-- Helper: Find nearest log interact remote (returns remote and distance)
	local function findNearestLogInteract()
		local char = LocalPlayer.Character
		if not char or not char:FindFirstChild("HumanoidRootPart") then
			return nil, mathHuge
		end
		local root = char.HumanoidRootPart
		local _sc2 = Workspace:FindFirstChild("Berezina")
			and Workspace.Berezina:FindFirstChild("Modes")
			and Workspace.Berezina.Modes:FindFirstChild("Holdout")
		local holdout = _sc2
		if not _sc2 then
			return nil, mathHuge
		end
		local nearest, nearestDist = nil, mathHuge
		-- Search for all Log folders in Holdout
		for _, child in pairs(holdout:GetChildren()) do
			if not child.Name:find("Log") then
				continue
			end
			-- Check for Log model inside
			local logModel = child:FindFirstChild("Log")
			if logModel then
				local interact = logModel:FindFirstChild("Interact")
				if interact and interact:IsA("RemoteEvent") then
					-- Get position of log
					local logPart = logModel:FindFirstChildWhichIsA("BasePart")
					if logPart then
						local dist = (logPart.Position - root.Position).Magnitude
						if dist < nearestDist then
							nearestDist = dist
							nearest = interact
						end
					else
						-- No part found, just use this one
						nearest = nearest or interact
					end
				end
			end
			-- Also check if child itself has Interact
			local directInteract = child:FindFirstChild("Interact")
			if directInteract and directInteract:IsA("RemoteEvent") then
				local logPart = child:FindFirstChildWhichIsA("BasePart")
				if logPart then
					local dist = (logPart.Position - root.Position).Magnitude
					if dist < nearestDist then
						nearestDist = dist
						nearest = directInteract
					end
				end
			end
		end
		return nearest, nearestDist
	end
	local AutoGrabLogToggle = Tabs.Automation:CreateToggle({ icon = getIcon("package"),
	name = "Auto Grab Log",
	description = "Automatically grabs the nearest log.",
	value = false,
	flag = "Berezina_AutoGrabLog",
	callback = function(state)
			autoGrabLogEnabled = state
			if state then
				if autoGrabLogThread then
					pcall(function()
						task.cancel(autoGrabLogThread)
					end)
				end
				autoGrabLogThread = task.spawn(function()
					while autoGrabLogEnabled do
						pcall(function()
							local logInteract, dist = findNearestLogInteract()
							-- Only fire if within 7 studs
							if logInteract and logInteract.Parent and dist <= AUTO_GRAB_LOG_MAX_DISTANCE then
								logInteract:FireServer()
							end
						end)
						task.wait(0.05 + math.random() * 0.05)
					end
					-- Faster loop for quicker pickup
				end)
				Window:Notify({
	title = "Auto Grab Log",
	content = "Enabled - Grabs nearest log.",
	duration = 3,
	icon = getIcon("package"),
})
			elseif autoGrabLogThread then
				pcall(function()
					task.cancel(autoGrabLogThread)
				end)
				autoGrabLogThread = nil
			end
		end,
})
	Toggles["Berezina_AutoGrabLog"] = AutoGrabLogToggle
	_G.KatchiToggleElements.AutoGrabLog = AutoGrabLogToggle
	-- Auto Place Log (FIXED - no more memory leak from GetDescendants)
	local autoPlaceLogEnabled = false
	local autoPlaceLogThread
	local cachedPlaceLogPrompts = {}
	-- Simple table, cleared on disable
	local lastPromptScan = 0
	local PROMPT_SCAN_INTERVAL = 3
	-- Re-scan every 3 seconds (was 2)
	local cachedBerezinaRef
	-- Cache Berezina reference
	-- Helper: Find nearest PlaceLog prompt (optimized - no GetDescendants spam)
	local function findNearestPlaceLogPrompt()
		local char = LocalPlayer.Character
		if not char then
			return nil
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then
			return nil
		end
		local rootPos = root.Position
		local now = time()
		-- Re-scan for prompts periodically (but much less aggressively)
		if now - lastPromptScan > PROMPT_SCAN_INTERVAL then
			lastPromptScan = now
			-- Clear old cache properly
			for i = #cachedPlaceLogPrompts, 1, -1 do
				cachedPlaceLogPrompts[i] = nil
			end
			-- Cache Berezina reference
			if not cachedBerezinaRef or not cachedBerezinaRef.Parent then
				cachedBerezinaRef = Workspace:FindFirstChild("Berezina")
			end
			-- Only scan if Berezina exists
			if cachedBerezinaRef then
				local modes = cachedBerezinaRef:FindFirstChild("Modes")
				if modes then
					local holdout = modes:FindFirstChild("Holdout")
					if holdout then
						local bridge = holdout:FindFirstChild("Bridge")
						if bridge then
							-- Search only bridge sections for prompts
							local sections = bridge:GetChildren()
							for i = 1, #sections do
								local section = sections[i]
								if not section then
									continue
								end
								-- Check direct children and one level deep
								local children = section:GetChildren()
								for j = 1, #children do
									local child = children[j]
									if child then
										-- Check for prompt on this child
										local prompt = child:FindFirstChild("PlaceLogProximityPrompt")
										if prompt and prompt:IsA("ProximityPrompt") then
											table.insert(cachedPlaceLogPrompts, prompt)
										end
										-- Check grandchildren
										local grandchildren = child:GetChildren()
										for k = 1, #grandchildren do
											local gc = grandchildren[k]
											if gc then
												local gcPrompt = gc:FindFirstChild("PlaceLogProximityPrompt")
												if gcPrompt and gcPrompt:IsA("ProximityPrompt") then
													table.insert(cachedPlaceLogPrompts, gcPrompt)
												end
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
		-- Find nearest prompt from cache
		local nearest, nearestDist = nil, mathHuge
		local cacheSize = #cachedPlaceLogPrompts
		for i = cacheSize, 1, -1 do
			local prompt = cachedPlaceLogPrompts[i]
			if prompt and prompt.Parent then
				local promptPart = prompt:FindFirstAncestorWhichIsA("BasePart")
				if promptPart then
					local dist = (promptPart.Position - rootPos).Magnitude
					if dist < nearestDist then
						nearestDist = dist
						nearest = prompt
					end
				end
			else
				-- Prompt was destroyed, remove from cache (swap-remove for speed)
				cachedPlaceLogPrompts[i] = cachedPlaceLogPrompts[cacheSize]
				cachedPlaceLogPrompts[cacheSize] = nil
				cacheSize = cacheSize - 1
			end
		end
		return nearest, nearestDist
	end
	local AUTO_PLACE_LOG_MAX_DISTANCE = 10
	-- Only place if within 10 studs
	local AutoPlaceLogToggle = Tabs.Automation:CreateToggle({ icon = getIcon("hammer"),
	name = "Auto Place Log",
	description = "Automatically places logs on nearest bridge spot.",
	value = false,
	flag = "Berezina_AutoPlaceLog",
	callback = function(state)
			autoPlaceLogEnabled = state
			if state then
				if autoPlaceLogThread then
					pcall(function()
						task.cancel(autoPlaceLogThread)
					end)
				end
				-- Reset cache on enable
				for i = #cachedPlaceLogPrompts, 1, -1 do
					cachedPlaceLogPrompts[i] = nil
				end
				lastPromptScan = 0
				cachedBerezinaRef = nil
				autoPlaceLogThread = task.spawn(function()
					while autoPlaceLogEnabled do
						pcall(function()
							local prompt, dist = findNearestPlaceLogPrompt()
							-- Only place if within range
							if prompt
								and prompt.Parent
								and fireproximityprompt
								and dist <= AUTO_PLACE_LOG_MAX_DISTANCE
							then
								fireproximityprompt(prompt)
							end
						end)
						task.wait(0.08 + math.random() * 0.06)
					end
					-- Faster loop for quicker placement
				end)
				Window:Notify({
	title = "Auto Place Log",
	content = "Enabled - Places on nearest spot.",
	duration = 3,
	icon = getIcon("info"),
})
			else
				if autoPlaceLogThread then
					pcall(function()
						task.cancel(autoPlaceLogThread)
					end)
					autoPlaceLogThread = nil
				end
				-- Properly clear cache
				for i = #cachedPlaceLogPrompts, 1, -1 do
					cachedPlaceLogPrompts[i] = nil
				end
				cachedBerezinaRef = nil
			end
		end,
})
	Toggles["Berezina_AutoPlaceLog"] = AutoPlaceLogToggle
	_G.KatchiToggleElements.AutoPlaceLog = AutoPlaceLogToggle
	local buildingCharConnection
	local function setupBuildingCharConnection()
		if buildingCharConnection then
			pcall(function()
				buildingCharConnection:Disconnect()
			end)
		end
		buildingCharConnection = LocalPlayer.CharacterAdded:Connect(function()
			-- Disable all features properly on respawn and clear all caches
			-- Clear bridge cache
			cachedBridge = nil
			lastBridgeCheck = 0
			if autoRepairBridgeEnabled then
				autoRepairBridgeEnabled = false
				if autoRepairBridgeConn then
					autoRepairBridgeConn:Disconnect()
					autoRepairBridgeConn = nil
				end
				if AutoRepairBridgeToggle then
					pcall(function()
						AutoRepairBridgeToggle:Set(false)
					end)
				end
			end
			if autoGrabLogEnabled then
				autoGrabLogEnabled = false
				if autoGrabLogThread then
					pcall(function()
						task.cancel(autoGrabLogThread)
					end)
					autoGrabLogThread = nil
				end
				if AutoGrabLogToggle then
					pcall(function()
						AutoGrabLogToggle:Set(false)
					end)
				end
			end
			if autoPlaceLogEnabled then
				autoPlaceLogEnabled = false
				if autoPlaceLogThread then
					pcall(function()
						task.cancel(autoPlaceLogThread)
					end)
					autoPlaceLogThread = nil
				end
				-- Properly clear all cached data
				for i = #cachedPlaceLogPrompts, 1, -1 do
					cachedPlaceLogPrompts[i] = nil
				end
				cachedBerezinaRef = nil
				lastPromptScan = 0
				if AutoPlaceLogToggle then
					pcall(function()
						AutoPlaceLogToggle:Set(false)
					end)
				end
			end
		end)
	end
	setupBuildingCharConnection()
	-- ===== END BEREZINA FEATURES =====
	-- Berezina scope
	-- ===== VARDOHUS FORTRESS MAP FEATURES =====
	local VardohusSection = (function() Tabs.Automation:CreateSection({ icon = getIcon("automation"), name = "Vardohus Fortress" }); return Tabs.Automation end)();
	do
		local roundshotESPData = setmetatable({}, { __mode = "k" })
		-- Weak keys - auto GC
		local swabESPData = setmetatable({}, { __mode = "k" })
		-- Weak keys - auto GC
		local vardohusUpdateConn
		-- Track items pending removal (grace period to prevent flicker like zombie ESP)
		local ESPPendingRemoval = setmetatable({}, { __mode = "k" })
		-- [item] = time() when marked
		local ESP_REMOVAL_GRACE_PERIOD = 0.5
		-- Same as zombie ESP
		-- Performance constants (copied from zombie ESP pattern)
		local VARDOHUS_MAX_DISTANCE = 250
		-- Reduced to 250 studs for better performance
		local VARDOHUS_CREATION_MAX_DISTANCE = 250
		-- Create ESP within 250 studs
		local VARDOHUS_SCAN_BATCH_SIZE = 20
		-- Same as zombie ESP batch size
		local ChamsTransparency = 0.5
		-- Camera caching (same as zombie ESP)
		local cachedCameraPos = v3new(0, 0, 0)
		local lastCameraCacheTime = 0
		local CAMERA_CACHE_INTERVAL = 0.2
		-- Update camera cache every 0.2 seconds (these are static items)
		-- Colors
		local ROUNDSHOT_COLOR = c3rgb(255, 100, 100)
		-- Red for 12 lb. Roundshots
		local SWAB_COLOR = c3rgb(255, 255, 0)
		-- Yellow for swab
		-- Enabled state
		local roundshotESPEnabled = false
		local swabESPEnabled = false
		-- Cache Vardohus reference
		local cachedVardohusRef
		local lastVardohusScan = 0
		local VARDOHUS_SCAN_INTERVAL = 3
		-- Scan every 3 seconds (items are static, no need to scan fast)
		-- PERFORMANCE: Cache collected items to avoid GetDescendants() every scan
		local cachedRoundshots = {}
		local cachedSwabs = {}
		local lastItemCollectTime = 0
		local ITEM_COLLECT_INTERVAL = 5
		-- Re-collect items every 5 seconds (they rarely change)
		-- Get adorned part efficiently (copied from zombie ESP GetAdorneePart)
		local function GetItemPart(item)
			if not item or not item:IsA("Model") then
				return nil
			end
			-- Check PrimaryPart first
			if item.PrimaryPart and item.PrimaryPart:IsA("BasePart") then
				return item.PrimaryPart
			end
			-- Use GetChildren instead of GetDescendants (much faster)
			local children = item:GetChildren()
			local _ipArr1 = children
			for _ipI1 = 1, #children do
				local p = _ipArr1[_ipI1]
				if p:IsA("BasePart") then
					return p
				end
			end
			-- Fallback: check first-level folders only
			local _ipArr2 = children
			for _ipI2 = 1, #children do
				local child = _ipArr2[_ipI2]
				if child:IsA("Folder") or child:IsA("Model") then
					local _ipArr3 = child:GetChildren()
					for _ipI3 = 1, #_ipArr3 do
						local p = _ipArr3[_ipI3]
						if p:IsA("BasePart") then
							return p
						end
					end
				end
			end
			return nil
		end
		-- Create ESP visuals (copied zombie ESP CreateVisual pattern)
		local function createVardohusESP(item, espData, color, labelText)
			local _sc1_s1 = not item or not item:IsA("Model")
			if _sc1_s1 or espData[item] then
				return
			end
			local mainPart = GetItemPart(item)
			if not mainPart then
				return
			end
			local data = {}
			espData[item] = data
			data.maxDistance = VARDOHUS_MAX_DISTANCE
			local offset = v3new(0, 3, 0)
			-- CREATE HIGHLIGHT (same as zombie ESP)
			local hl = Instance.new("Highlight")
			local _sc3 = _G.getRandomStealthName and _G.getRandomStealthName()
			hl.Name = _sc3 or "HL_" .. math.random(10000, 99999)
			hl.Adornee = item
			hl.FillColor = color
			hl.OutlineColor = c3rgb(255, 255, 255)
			hl.FillTransparency = ChamsTransparency
			hl.OutlineTransparency = 0
			hl.Parent = item
			data.highlight = hl
			-- CREATE BILLBOARD (same as zombie ESP)
			local bb = Instance.new("BillboardGui")
			local _sc5 = _G.getRandomStealthName and _G.getRandomStealthName()
			bb.Name = _sc5 or "BB_" .. math.random(10000, 99999)
			bb.Adornee = mainPart
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.Size = UDim2.new(0, 120, 0, 50)
			bb.StudsOffset = offset
			bb.MaxDistance = VARDOHUS_MAX_DISTANCE
			bb.Parent = item
			data.billboard = bb
			local frame = Instance.new("Frame")
			frame.Size = UDim2.new(1, 0, 1, 0)
			frame.BackgroundColor3 = c3rgb(30, 30, 30)
			frame.BackgroundTransparency = 0.7
			frame.BorderSizePixel = 1
			frame.BorderColor3 = color
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = frame
			frame.Parent = bb
			local lbl = Instance.new("TextLabel")
			lbl.AnchorPoint = v2new(0.5, 0)
			lbl.Position = UDim2.new(0.5, 0, 0.1, 0)
			lbl.Size = UDim2.new(0.9, 0, 0.5, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = labelText
			lbl.TextColor3 = color
			lbl.TextStrokeTransparency = 0.8
			lbl.TextScaled = true
			lbl.Font = Enum.Font.GothamBold
			lbl.Parent = frame
			data.label = lbl
			local distLbl = Instance.new("TextLabel")
			distLbl.AnchorPoint = v2new(0.5, 1)
			distLbl.Position = UDim2.new(0.5, 0, 0.9, 0)
			distLbl.Size = UDim2.new(0.9, 0, 0.3, 0)
			distLbl.BackgroundTransparency = 1
			distLbl.Text = "0 studs"
			distLbl.TextColor3 = c3rgb(200, 200, 200)
			distLbl.TextScaled = true
			distLbl.Font = Enum.Font.Gotham
			distLbl.Parent = frame
			data.distLabel = distLbl
			-- PROTECT ESP from anti-cheat detection (same as zombie ESP)
			pcall(function()
				if _G.protectESP then
					if data.highlight then
						_G.protectESP(data.highlight)
					end
					if data.billboard then
						_G.protectESP(data.billboard)
					end
				end
			end)
		end
		-- Remove ESP (safe - destroys instances directly)
		local function removeVardohusESP(item, espData)
			local data = espData[item]
			if not data then
				return
			end
			-- Disable visuals FIRST so they disappear immediately even if Destroy fails
			if data.highlight then
				pcall(function()
					data.highlight.Enabled = false
				end)
			end
			if data.billboard then
				pcall(function()
					data.billboard.Enabled = false
				end)
			end
			-- Detach from game hierarchy before destroying
			if data.highlight then
				pcall(function()
					data.highlight.Parent = nil
				end)
			end
			if data.billboard then
				pcall(function()
					data.billboard.Parent = nil
				end)
			end
			-- Now destroy
			if data.highlight then
				pcall(function()
					data.highlight:Destroy()
				end)
			end
			if data.billboard then
				pcall(function()
					data.billboard:Destroy()
				end)
			end
			data.highlight = nil
			data.billboard = nil
			data.label = nil
			data.distLabel = nil
			espData[item] = nil
			ESPPendingRemoval[item] = nil
		end
		-- Safe clear all ESP from a table (collect first to avoid modifying during iteration)
		local function clearESPData(espData)
			local toRemove = {}
			for item in pairs(espData) do
				table.insert(toRemove, item)
			end
			local _ipArr4 = toRemove
			for _ipI4 = 1, #toRemove do
				removeVardohusESP(_ipArr4[_ipI4], espData)
			end
		end
		local function CollectVardohusItems(forceRefresh)
			-- Cache Vardohus reference
			if not cachedVardohusRef or not cachedVardohusRef.Parent then
				cachedVardohusRef = Workspace:FindFirstChild("Vardohus Fortress")
			end
			if not cachedVardohusRef then
				return {}, {}
			end
			local now = time()
			-- Return cached results if still fresh (items are static, no need to rescan often)
			if not forceRefresh and now - lastItemCollectTime < ITEM_COLLECT_INTERVAL then
				return cachedRoundshots, cachedSwabs
			end
			lastItemCollectTime = now
			local roundshots = {}
			local swabs = {}
			-- Collect all descendants once (expensive operation, cached for ITEM_COLLECT_INTERVAL)
			local descendants = cachedVardohusRef:GetDescendants()
			local _ipArr5 = descendants
			for _ipI5 = 1, #descendants do
				local obj = _ipArr5[_ipI5]
				if obj:IsA("Model") then
					local name = obj.Name:lower()
					-- Check for 12 lb. Roundshots
					if name:find("12 lb") or name:find("roundshot") then
						table.insert(roundshots, obj)
					elseif name:find("swab") then
						table.insert(swabs, obj)
						-- Check for Swab
					end
				end
			end
			-- Cache the results
			cachedRoundshots = roundshots
			cachedSwabs = swabs
			return roundshots, swabs
		end
		-- Scan and create ESP (same pattern as zombie ESP ScanAll)
		local function ScanAllVardohus()
			local now = time()
			-- Throttle scanning (same as zombie ESP)
			if now - lastVardohusScan < VARDOHUS_SCAN_INTERVAL then
				return
			end
			lastVardohusScan = now
			local roundshots, swabs = CollectVardohusItems()
			-- Update camera cache (same as zombie ESP)
			if now - lastCameraCacheTime >= CAMERA_CACHE_INTERVAL then
				local cam = workspace.CurrentCamera
				cachedCameraPos = cam and cam.CFrame.Position or v3new(0, 0, 0)
				lastCameraCacheTime = now
			end
			-- Build item sets for fast lookups (same pattern as zombie ESP)
			local roundshotSet = {}
			local _ipArr6 = roundshots
			for _ipI6 = 1, #roundshots do
				roundshotSet[_ipArr6[_ipI6]] = true
			end
			local swabSet = {}
			local _ipArr7 = swabs
			for _ipI7 = 1, #swabs do
				swabSet[_ipArr7[_ipI7]] = true
			end
			-- Process Roundshots ESP
			if roundshotESPEnabled then
				-- Safe remove: collect first, then remove
				local toRemove = {}
				for item in pairs(roundshotESPData) do
					if not roundshotSet[item] then
						table.insert(toRemove, item)
					end
				end
				local _ipArr8 = toRemove
				for _ipI8 = 1, #toRemove do
					removeVardohusESP(_ipArr8[_ipI8], roundshotESPData)
				end
				-- Add ESP for new items (with batch limiting like zombie ESP)
				local created = 0
				local _ipArr9 = roundshots
				for _ipI9 = 1, #roundshots do
					local item = _ipArr9[_ipI9]
					if created >= VARDOHUS_SCAN_BATCH_SIZE then
						break
					end
					-- Re-check flag here: the toggle may have flipped while we were iterating
					if not roundshotESPEnabled then
						clearESPData(roundshotESPData)
						break
					end
					if roundshotESPData[item] then
						continue
					end
					local itemPart = GetItemPart(item)
					if itemPart
						and (cachedCameraPos - itemPart.Position).Magnitude <= VARDOHUS_CREATION_MAX_DISTANCE
					then
						createVardohusESP(item, roundshotESPData, ROUNDSHOT_COLOR, "12 lb. Roundshots")
						created = created + 1
					end
				end
			else
				clearESPData(roundshotESPData)
			end
			-- Process Swab ESP (same logic)
			if swabESPEnabled then
				local toRemove = {}
				for item in pairs(swabESPData) do
					if not swabSet[item] then
						table.insert(toRemove, item)
					end
				end
				local _ipArr10 = toRemove
				for _ipI10 = 1, #toRemove do
					removeVardohusESP(_ipArr10[_ipI10], swabESPData)
				end
				local created = 0
				local _ipArr11 = swabs
				for _ipI11 = 1, #swabs do
					local item = _ipArr11[_ipI11]
					if created >= VARDOHUS_SCAN_BATCH_SIZE then
						break
					end
					-- Re-check flag here: the toggle may have flipped while we were iterating
					if not swabESPEnabled then
						clearESPData(swabESPData)
						break
					end
					if swabESPData[item] then
						continue
					end
					local itemPart = GetItemPart(item)
					if itemPart
						and (cachedCameraPos - itemPart.Position).Magnitude <= VARDOHUS_CREATION_MAX_DISTANCE
					then
						createVardohusESP(item, swabESPData, SWAB_COLOR, "Swab")
						created = created + 1
					end
				end
			else
				clearESPData(swabESPData)
			end
		end
		local _vardohusLastUpdate = 0
		local VARDOHUS_UPDATE_INTERVAL = 0.25
		-- 4fps is plenty for static item ESP (was 0.1)
		local function UpdateAllVardohus()
			local now = time()
			if now - _vardohusLastUpdate < VARDOHUS_UPDATE_INTERVAL then
				return
			end
			_vardohusLastUpdate = now
			local Camera = workspace.CurrentCamera
			if not Camera then
				return
			end
			local cameraPos = Camera.CFrame.Position
			local function updateTable(espData, enabled)
				local toRemove = {}
				for item, data in pairs(espData) do
					local _sc1 = not item
					_sc1 = _sc1 or not item.Parent
					if _sc1 then
						-- Grace period before removing
						if not ESPPendingRemoval[item] then
							ESPPendingRemoval[item] = now
						elseif now - ESPPendingRemoval[item] >= ESP_REMOVAL_GRACE_PERIOD then
							table.insert(toRemove, item)
						end
						if data.highlight then
							data.highlight.Enabled = false
						end
						if data.billboard then
							data.billboard.Enabled = false
						end
					elseif not enabled then
						-- ESP disabled  destroy immediately, don't just hide
						table.insert(toRemove, item)
					else
						if ESPPendingRemoval[item] then
							ESPPendingRemoval[item] = nil
						end
						local _sc1 = data.billboard and data.billboard.Adornee
						local adornee = _sc1
						if not _sc1 or not adornee.Parent then
							local newPart = GetItemPart(item)
							if newPart then
								if data.billboard then
									data.billboard.Adornee = newPart
								end
								adornee = newPart
							else
								table.insert(toRemove, item)
							end
						end
						if adornee then
							local dist = (cameraPos - adornee.Position).Magnitude
							local visible = dist <= (data.maxDistance or VARDOHUS_MAX_DISTANCE)
							if data.highlight then
								data.highlight.Enabled = visible
							end
							if data.billboard then
								data.billboard.Enabled = visible
								if visible and data.distLabel then
									data.distLabel.Text = mathFloor(dist) .. " studs"
								end
							end
						end
					end
				end
				-- Remove dead / disabled items safely after iteration
				local _ipArr12 = toRemove
				for _ipI12 = 1, #toRemove do
					removeVardohusESP(_ipArr12[_ipI12], espData)
				end
			end
			updateTable(roundshotESPData, roundshotESPEnabled)
			updateTable(swabESPData, swabESPEnabled)
		end
		-- PERFORMANCE: Single shared scan loop (instead of per-toggle loops)
		local sharedScanThread
		-- Start or stop the shared scan loop based on enabled state
		local function ensureSharedScanLoop()
			if (roundshotESPEnabled or swabESPEnabled) and not sharedScanThread then
				sharedScanThread = task.spawn(function()
					while roundshotESPEnabled or swabESPEnabled do
						pcall(ScanAllVardohus)
						task.wait(VARDOHUS_SCAN_INTERVAL)
					end
					sharedScanThread = nil
				end)
			end
		end
		-- If nothing is enabled, the loop will exit naturally on next iteration
		-- Force destroy all ESP instances in a table
		-- Brute-force scan Vardohus Fortress and remove ALL orphaned ESP visuals from items
		local function nukeAllVardohusESPVisuals()
			pcall(function()
				local fortress = Workspace:FindFirstChild("Vardohus Fortress")
				if not fortress then
					return
				end
				local _ipArr13 = fortress:GetDescendants()
				for _ipI13 = 1, #_ipArr13 do
					local desc = _ipArr13[_ipI13]
					if desc:IsA("Model") then
						local name = desc.Name:lower()
						local _sc1_s1 = name:find("12 lb") or name:find("roundshot")
						if _sc1_s1 or name:find("swab") then
							local _ipArr14 = desc:GetChildren()
							for _ipI14 = 1, #_ipArr14 do
								local child = _ipArr14[_ipI14]
								if child:IsA("Highlight") or child:IsA("BillboardGui") then
									pcall(function()
										child.Enabled = false
									end)
									pcall(function()
										child.Parent = nil
									end)
									pcall(function()
										child:Destroy()
									end)
								end
							end
						end
					end
				end
			end)
		end
		-- 12 lb. Roundshots ESP Toggle
		local RoundshotESPToggle = Tabs.Automation:CreateToggle({ icon = getIcon("target"),
	name = "12 lb. Roundshots ESP",
	description = "Shows red ESP for 12 lb. Roundshots (ammunition for cannon)",
	value = false,
	flag = "Vardohus_RoundshotESP",
	callback = function(state)
				roundshotESPEnabled = state
				if state then
					-- Start update connection (Heartbeat, not RenderStepped - less overhead)
					if not vardohusUpdateConn then
						vardohusUpdateConn = RunService.Heartbeat:Connect(UpdateAllVardohus)
					end
					-- Start shared scan loop (one loop for both toggles)
					ensureSharedScanLoop()
					Window:Notify({
	title = "12 lb. Roundshots ESP",
	content = "Enabled - Red markers show ammunition.",
	duration = 3,
	icon = getIcon("info"),
})
				else
					-- Force destroy all roundshot ESP (uses full removeVardohusESP path)
					clearESPData(roundshotESPData)
					-- Reset to fresh weak table to discard any stale weak references
					roundshotESPData = setmetatable({}, { __mode = "k" })
					-- Invalidate item cache so next enable does a fresh collect
					cachedRoundshots = {}
					lastItemCollectTime = 0
					-- Single deferred cleanup pass (not multiple expensive nukeAll calls)
					task.defer(function()
						if not roundshotESPEnabled then
							nukeAllVardohusESPVisuals()
						end
					end)
					-- Stop update connection if swab also disabled
					if not swabESPEnabled then
						if vardohusUpdateConn then
							vardohusUpdateConn:Disconnect()
							vardohusUpdateConn = nil
						end
						cachedVardohusRef = nil
					end
				end
			end,
})
		Toggles["Vardohus_RoundshotESP"] = RoundshotESPToggle
		_G.KatchiToggleElements.RoundshotESP = RoundshotESPToggle
		-- Swab ESP Toggle
		local SwabESPToggle = Tabs.Automation:CreateToggle({ icon = getIcon("target"),
	name = "Swab ESP (Yellow)",
	description = "Shows yellow ESP for Swab items.",
	value = false,
	flag = "Vardohus_SwabESP",
	callback = function(state)
				swabESPEnabled = state
				if state then
					-- Start update connection (Heartbeat, not RenderStepped - less overhead)
					if not vardohusUpdateConn then
						vardohusUpdateConn = RunService.Heartbeat:Connect(UpdateAllVardohus)
					end
					-- Start shared scan loop (one loop for both toggles)
					ensureSharedScanLoop()
					Window:Notify({
	title = "Swab ESP",
	content = "Enabled - Yellow markers show swabs.",
	duration = 3,
	icon = getIcon("info"),
})
				else
					-- Force destroy all swab ESP (uses full removeVardohusESP path)
					clearESPData(swabESPData)
					-- Reset to fresh weak table to discard any stale weak references
					swabESPData = setmetatable({}, { __mode = "k" })
					-- Invalidate item cache so next enable does a fresh collect
					cachedSwabs = {}
					lastItemCollectTime = 0
					-- Single deferred cleanup pass (not multiple expensive nukeAll calls)
					task.defer(function()
						if not swabESPEnabled then
							nukeAllVardohusESPVisuals()
						end
					end)
					-- Stop update connection if roundshot also disabled
					if not roundshotESPEnabled then
						if vardohusUpdateConn then
							vardohusUpdateConn:Disconnect()
							vardohusUpdateConn = nil
						end
						cachedVardohusRef = nil
					end
				end
			end,
})
		Toggles["Vardohus_SwabESP"] = SwabESPToggle
		_G.KatchiToggleElements.SwabESP = SwabESPToggle
		local vardohusCharConnection
		local function setupVardohusCharConnection()
			if vardohusCharConnection then
				pcall(function()
					vardohusCharConnection:Disconnect()
				end)
			end
			vardohusCharConnection = LocalPlayer.CharacterAdded:Connect(function()
				roundshotESPEnabled = false
				swabESPEnabled = false
				-- Stop shared scan loop (it will exit naturally since both flags are false)
				if sharedScanThread then
					pcall(function()
						task.cancel(sharedScanThread)
					end)
					sharedScanThread = nil
				end
				clearESPData(roundshotESPData)
				clearESPData(swabESPData)
				roundshotESPData = setmetatable({}, { __mode = "k" })
				swabESPData = setmetatable({}, { __mode = "k" })
				-- Single cleanup pass (not multiple)
				nukeAllVardohusESPVisuals()
				if vardohusUpdateConn then
					vardohusUpdateConn:Disconnect()
					vardohusUpdateConn = nil
				end
				-- Invalidate all caches
				cachedVardohusRef = nil
				cachedRoundshots = {}
				cachedSwabs = {}
				lastItemCollectTime = 0
				lastVardohusScan = 0
				if RoundshotESPToggle then
					pcall(function()
						RoundshotESPToggle:Set(false)
					end)
				end
				if SwabESPToggle then
					pcall(function()
						SwabESPToggle:Set(false)
					end)
				end
			end)
		end
		setupVardohusCharConnection()
	end
	-- ===== END VARDOHUS FORTRESS FEATURES =====
	-- Vardohus scope
	-- ===== SAINT PETERSBURG MAP FEATURES =====
	local SaintPetersburgSection = (function() Tabs.Automation:CreateSection({ icon = getIcon("automation"), name = "Saint Petersburg" }); return Tabs.Automation end)();
	local STPETE_ITEMS = { "LampLighter", "GrenadeBox", "BandageBox", "CanisterShot", "Roundshot" }
	local selectedSupply = "LampLighter"
	Tabs.Automation:CreateDropdown({ icon = getIcon("package"),
	name = "Supply Item",
	description = "Select the item to purchase from Hobo's Shop even when he isn't even there.",
	options = STPETE_ITEMS,
	multiSelect = false,
	value = "LampLighter",
	flag = "StPete_SupplyItem",
	callback = function(selection)
			selectedSupply = tostring(selection or "LampLighter")
		end,
})
	Tabs.Automation:CreateButton({ icon = getIcon("hammer"),
	name = "Buy Supply",
	callback = function()
			if not selectedSupply or selectedSupply == "" then
				Window:Notify({
	title = "Saint Petersburg",
	content = "Select an item first!",
	duration = 2,
	icon = getIcon("info"),
})
				return
			end
			local success = pcall(function()
				ReplicatedStorage.Remotes.HoldoutOrderShopEvent:FireServer("BuySupply", selectedSupply)
			end)
			if success then
				Window:Notify({
	title = "Saint Petersburg",
	content = "Purchased: " .. selectedSupply,
	duration = 2,
	icon = getIcon("info"),
})
			else
				Window:Notify({
	title = "Saint Petersburg",
	content = "Purchase failed \u{2014} wrong map?",
	duration = 3,
	icon = getIcon("automation"),
})
			end
		end,
})
	-- ===== CATACOMBES DE PARIS FEATURES =====
	-- Saint Petersburg scope
	local CatacombesSection = (function() Tabs.Automation:CreateSection({ icon = getIcon("automation"), name = "Catacombes" }); return Tabs.Automation end)();
	local autoKeyEnabled = false
	local autoKeyWeEnabledKA = false
	local autoKeyWeEnabledAutoEquip = false
	local autoKeyZombieConn, autoKeyAnchorPos
	local RS = RunService
	local function cdpSpamTP(targetPos, duration)
		local conn
		local endTime = time() + (duration or 1)
		conn = RS.Heartbeat:Connect(function()
			if time() > endTime then
				if conn then
					pcall(function()
						conn:Disconnect()
					end)
				end
				return
			end
			local c = LocalPlayer.Character
			local _sc1 = c and c:FindFirstChild("HumanoidRootPart")
			local hrp = _sc1
			if _sc1 then
				local rot = hrp.CFrame - hrp.CFrame.Position
				hrp.CFrame = cfNew(targetPos) * rot
			end
		end)
	end
	local function cdpFindKeyPrompt()
		local pk = workspace:FindFirstChild("Pickup")
		if pk and pk.Parent then
			local p = pk:FindFirstChildWhichIsA("ProximityPrompt")
			if p and p.Enabled then
				return p
			end
		end
		local _ipArr15 = workspace:GetDescendants()
		for _ipI15 = 1, #_ipArr15 do
			local p = _ipArr15[_ipI15]
			if p:IsA("ProximityPrompt") and p.Enabled then
				local at = string.lower(p.ActionText or "")
				if string.find(at, "take key") then
					return p
				end
			end
		end
		return nil
	end
	local function cdpFindZombies()
		-- Central cache instead of workspace:GetDescendants() (called per Heartbeat).
		local list = {}
		local cache = _G.CentralZombieCache
		for i = 1, _G.CentralZombieCount or 0 do
			local m = cache[i]
			if m and m.Parent and m:IsA("Model") and m.Name == "m_Zombie" then
				list[#list + 1] = m
			end
		end
		return list
	end
	local function cdpNearestZombie()
		local anchor = autoKeyAnchorPos
		if not autoKeyAnchorPos then
			local _sc1 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			local hrp = _sc1
			if not _sc1 then
				return nil
			end
			anchor = hrp.Position
		end
		local best, bd = nil, mathHuge
		local _ipArr17 = cdpFindZombies()
		for _ipI17 = 1, #_ipArr17 do
			local m = _ipArr17[_ipI17]
			local _sc1_s1 = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Torso")
			local _sc1_s2 = _sc1_s1 or m:FindFirstChild("Head")
			local root = _sc1_s2
			if _sc1_s2 then
				local d = (root.Position - anchor).Magnitude
				if d < bd then
					bd = d
					best = m
				end
			end
		end
		return best
	end
	local function cdpStartPin()
		if autoKeyZombieConn then
			autoKeyZombieConn:Disconnect()
		end
		autoKeyZombieConn = RS.Heartbeat:Connect(function()
			if not autoKeyEnabled then
				return
			end
			local c = LocalPlayer.Character
			local _sc1 = c and c:FindFirstChild("HumanoidRootPart")
			local h = _sc1
			if not _sc1 then
				return
			end
			local z = cdpNearestZombie()
			if not z then
				return
			end
			local _sc2_s1 = z:FindFirstChild("HumanoidRootPart") or z:FindFirstChild("Torso")
			local _sc2_s2 = _sc2_s1 or z:FindFirstChild("Head")
			local zr = _sc2_s2
			if not _sc2_s2 then
				return
			end
			local toPlayer = h.Position - zr.Position
			if toPlayer.Magnitude < 0.1 then
				toPlayer = v3new(0, 0, 1)
			end
			toPlayer = toPlayer.Unit
			h.CFrame = cfNew(zr.Position - toPlayer * 3, zr.Position)
		end)
	end
	local function cdpStopAutoKey()
		autoKeyEnabled = false
		autoKeyAnchorPos = nil
		if autoKeyZombieConn then
			pcall(function()
				autoKeyZombieConn:Disconnect()
			end)
			autoKeyZombieConn = nil
		end
		if autoKeyWeEnabledKA then
			pcall(function()
				_G.KatchiToggleElements.KillAura:Set(false)
			end)
			autoKeyWeEnabledKA = false
		end
		if autoKeyWeEnabledAutoEquip then
			pcall(function()
				_G.KatchiToggleElements.AutoEquipMelee:Set(false)
			end)
			autoKeyWeEnabledAutoEquip = false
		end
	end
	Tabs.Automation:CreateButton({ icon = getIcon("key"),
	name = "Auto get key objective",
	callback = function()
			if autoKeyEnabled then
				cdpStopAutoKey()
				Window:Notify({
	title = "Catacombes De Paris",
	content = "Auto get key stopped.",
	duration = 2,
	icon = getIcon("key"),
})
				return
			end
			if not workspace:FindFirstChild("Catacombes de Paris") then
				Window:Notify({
	title = "Error",
	content = "Please make sure you are on the right objective or map.",
	duration = 4,
	icon = getIcon("automation"),
})
				return
			end
			local char = LocalPlayer.Character
			local _sc1 = char and char:FindFirstChild("HumanoidRootPart")
			local hrp = _sc1
			if not _sc1 then
				Window:Notify({
	title = "Error",
	content = "Character not found. Try again.",
	duration = 3,
	icon = getIcon("info"),
})
				return
			end
			local KEY_POS = v3new(-586, 13, -373)
			if (hrp.Position - KEY_POS).Magnitude > 400 then
				Window:Notify({
	title = "Error",
	content = "Please make sure you are on the right objective or map.",
	duration = 4,
	icon = getIcon("automation"),
})
				return
			end
			if not KillAuraEnabled then
				pcall(function()
					_G.KatchiToggleElements.KillAura:Set(true)
				end)
				autoKeyWeEnabledKA = true
			end
			if not KillAura_AutoEquipMelee then
				pcall(function()
					_G.KatchiToggleElements.AutoEquipMelee:Set(true)
				end)
				autoKeyWeEnabledAutoEquip = true
			end
			autoKeyEnabled = true
			autoKeyAnchorPos = KEY_POS
			cdpSpamTP(KEY_POS, 1)
			task.wait(1.5)
			cdpStartPin()
			task.spawn(function()
				while autoKeyEnabled do
					local bp = LocalPlayer:FindFirstChild("Backpack")
					local keyTool = bp and bp:FindFirstChild("Key")
					if keyTool then
						if autoKeyZombieConn then
							pcall(function()
								autoKeyZombieConn:Disconnect()
							end)
							autoKeyZombieConn = nil
						end
						pcall(function()
							local _sc3 = LocalPlayer.Character
								and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
							local hum = _sc3
							if _sc3 then
								hum:EquipTool(keyTool)
							end
						end)
						local trigPos = v3new(-540.36, 20.13, -174.14)
						cdpSpamTP(trigPos, 1)
						do
							local map = workspace:FindFirstChild("Catacombes de Paris")
							local _sc3 = map and map:FindFirstChild("KeyTrigger", true)
							local trig = _sc3
							if _sc3 then
								cdpSpamTP(trig.Position, 1)
								local kp = trig:FindFirstChildWhichIsA("ProximityPrompt")
								if kp then
									pcall(function()
										kp:InputHoldBegin()
										task.wait(0.1)
										kp:InputHoldEnd()
									end)
								end
							end
						end
						cdpStopAutoKey()
						Window:Notify({
	title = "Catacombes De Paris",
	content = "Key objective complete!",
	duration = 3,
	icon = getIcon("key"),
})
						return
					end
					do
						local kp = cdpFindKeyPrompt()
						if kp then
							if autoKeyZombieConn then
								pcall(function()
									autoKeyZombieConn:Disconnect()
								end)
								autoKeyZombieConn = nil
							end
							local parent = kp.Parent
							local _sc4 = parent:IsA("Model") and parent:GetPivot().Position
							cdpSpamTP(_sc4 or parent.Position, 0.6)
							pcall(function()
								kp:InputHoldBegin()
								task.wait(0.1)
								kp:InputHoldEnd()
							end)
						elseif not autoKeyZombieConn then
							cdpStartPin()
						end
					end
					task.wait(0.15)
				end
			end)
			Window:Notify({
	title = "Catacombes De Paris",
	content = "Auto get key started.",
	duration = 2,
	icon = getIcon("key"),
})
		end,
})
	-- ===== CATACOMBES: AUTO BREAK WALL =====
	local autoBreakWallEnabled = false
	local autoBreakWallConn
	local autoBreakWallLast = 0
	local BREAK_POS = v3new(-624, 18, -260)
	local function cdpGetSledge()
		local c = LocalPlayer.Character
		local _sc1 = c and c:FindFirstChild("Sledgehammer")
		local tool = _sc1
		if not _sc1 then
			local bp = LocalPlayer:FindFirstChild("Backpack")
			tool = bp and bp:FindFirstChild("Sledgehammer")
		end
		return tool
	end
	local function cdpBreakWall()
		local tool = cdpGetSledge()
		if not tool then
			return false
		end
		local remote = tool:FindFirstChild("RemoteEvent")
		if not remote then
			return false
		end
		local _sc1 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local hrp = _sc1
		if not _sc1 then
			return false
		end
		remote:FireServer("Equip", hrp)
		remote:FireServer("PrepareSwing")
		remote:FireServer("Swing", "Side")
		local map = workspace:FindFirstChild("Catacombes de Paris")
		local _sc2 = map and map:FindFirstChild("Modes") and map.Modes:FindFirstChild("Objective")
		local obj = _sc2
		local _sc3 = _sc2 and obj:FindFirstChild("brickwall")
		local bw = _sc3
		if _sc3 then
			local kids = bw:GetChildren()
			if #kids > 0 then
				remote:FireServer("HitBreakable", kids, v3new(0.92962449789047, -0.14883053302765, -0.33711683750153))
			end
		end
		return true
	end
	Tabs.Automation:CreateToggle({ icon = getIcon("automation"),
	name = "Auto Break Wall",
	value = false,
	flag = "AutoBreakWall",
	callback = function(v)
			autoBreakWallEnabled = v
			if autoBreakWallConn then
				pcall(function()
					autoBreakWallConn:Disconnect()
				end)
				autoBreakWallConn = nil
			end
			if v then
				autoBreakWallConn = RS.Heartbeat:Connect(function()
					if not autoBreakWallEnabled then
						return
					end
					if time() - autoBreakWallLast < 1.2 then
						return
					end
					local _sc1 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
					local hrp = _sc1
					if not _sc1 then
						return
					end
					if (hrp.Position - BREAK_POS).Magnitude > 10 then
						return
					end
					if not LocalPlayer.Character:FindFirstChild("Sledgehammer") then
						return
					end
					autoBreakWallLast = time()
					cdpBreakWall()
				end)
			end
		end,
})
	-- ===== CATACOMBES: HOLDOUT SPAWN KILL =====
	local holdoutEnabled = false
	local holdoutConn, holdoutReturnConn, holdoutOriginalPos
	local holdoutWeEnabledKA = false
	local holdoutWeEnabledAutoEquip = false
	local HOLDOUT_POS = v3new(-360, 64, 63)
	Tabs.Automation:CreateToggle({ icon = getIcon("check"),
	name = "Spawn kill zombies in hold out (last part)",
	value = false,
	flag = "SpawnKillZombiesHoldout",
	callback = function(v)
			holdoutEnabled = v
			if holdoutConn then
				pcall(function()
					holdoutConn:Disconnect()
				end)
				holdoutConn = nil
			end
			if holdoutReturnConn then
				pcall(function()
					holdoutReturnConn:Disconnect()
				end)
				holdoutReturnConn = nil
			end
			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			if v then
				if hrp then
					holdoutOriginalPos = hrp.Position
				end
				if not KillAuraEnabled then
					pcall(function()
						_G.KatchiToggleElements.KillAura:Set(true)
					end)
					holdoutWeEnabledKA = true
				end
				if not KillAura_AutoEquipMelee then
					pcall(function()
						_G.KatchiToggleElements.AutoEquipMelee:Set(true)
					end)
					holdoutWeEnabledAutoEquip = true
				end
				holdoutConn = RS.Heartbeat:Connect(function()
					if not holdoutEnabled then
						return
					end
					local c = LocalPlayer.Character
					local _sc2 = c and c:FindFirstChild("HumanoidRootPart")
					local h = _sc2
					if _sc2 then
						local rot = h.CFrame - h.CFrame.Position
						h.CFrame = cfNew(HOLDOUT_POS) * rot
					end
				end)
			else
				if holdoutOriginalPos then
					local endTime = time() + 1.5
					holdoutReturnConn = RS.Heartbeat:Connect(function()
						if time() > endTime then
							if holdoutReturnConn then
								pcall(function()
									holdoutReturnConn:Disconnect()
								end)
								holdoutReturnConn = nil
							end
							return
						end
						local c = LocalPlayer.Character
						local _sc2 = c and c:FindFirstChild("HumanoidRootPart")
						local h = _sc2
						if _sc2 then
							local rot = h.CFrame - h.CFrame.Position
							h.CFrame = cfNew(holdoutOriginalPos) * rot
						end
					end)
				end
				if holdoutWeEnabledKA then
					pcall(function()
						_G.KatchiToggleElements.KillAura:Set(false)
					end)
					holdoutWeEnabledKA = false
				end
				if holdoutWeEnabledAutoEquip then
					pcall(function()
						_G.KatchiToggleElements.AutoEquipMelee:Set(false)
					end)
					holdoutWeEnabledAutoEquip = false
				end
			end
		end,
})
	-- ===== MOSS IRONWORKS OBJECTIVE FEATURES =====
	-- Catacombes scope
	local MossIronworksSection = (function() Tabs.Automation:CreateSection({ icon = getIcon("automation"), name = "Moss Ironworks" }); return Tabs.Automation end)();
	local mossObjectiveRunning = false
	local function mossSpamTP(targetPos, duration)
		local c = LocalPlayer.Character
		local _sc1 = c and c:FindFirstChild("HumanoidRootPart")
		local h = _sc1
		if not _sc1 then
			return
		end
		local endTime = time() + (duration or 1.5)
		while time() < endTime do
			if not mossObjectiveRunning then
				break
			end
			h.CFrame = cfNew(targetPos)
			task.wait(0.01)
		end
	end
	local function mossTweenTo(targetPos, duration)
		local c = LocalPlayer.Character
		local _sc1 = c and c:FindFirstChild("HumanoidRootPart")
		local h = _sc1
		if not _sc1 then
			return
		end
		local start = h.CFrame
		local t0 = time()
		local d = duration or 0.45
		while mossObjectiveRunning and time() - t0 < d do
			h.CFrame = start:Lerp(cfNew(targetPos), mathMin(1, (time() - t0) / d))
			task.wait(0.01)
		end
		-- Land right on target so we're actually in range to grab
		h.CFrame = cfNew(targetPos)
	end
	local function mossPromptPos(p)
		if not p then
			return nil
		end
		local holder = p.Parent
		if holder and holder:IsA("BasePart") then
			return holder.Position
		end
		if holder and holder:IsA("Attachment") then
			return holder.WorldPosition
		end
		return nil
	end
	-- TTL cache: full-workspace prompt scans are expensive; callers run per-Heartbeat.
	local _mossPromptCache = {}
	local _mossPromptCacheTime = 0
	local MOSS_PROMPT_CACHE_TTL = 0.5
	local function mossFindPrompt(sub, exact, skip)
		local now = time()
		local key = tostring(sub) .. "|" .. tostring(exact)
		local hit = _mossPromptCache[key]
		if hit and now - _mossPromptCacheTime < MOSS_PROMPT_CACHE_TTL and hit.Parent and not (skip and skip[hit]) then
			return hit
		end
		local c = LocalPlayer.Character
		local _sc2 = c and c:FindFirstChild("HumanoidRootPart")
		local h = _sc2
		local myPos = _sc2 and h.Position or v3new(0, 0, 0)
		local best, bestDist = nil, mathHuge
		local _ipArr18 = workspace:GetDescendants()
		for _ipI18 = 1, #_ipArr18 do
			local obj = _ipArr18[_ipI18]
			if obj:IsA("ProximityPrompt") and obj.Enabled then
				if not skip or not skip[obj] then
					local at = string.lower(obj.ActionText or "")
					if exact and at == sub or not exact and string.find(at, sub, 1, true) ~= nil then
						local pos = mossPromptPos(obj)
						if pos then
							local d = (myPos - pos).Magnitude
							if d < bestDist then
								bestDist = d
								best = obj
							end
						end
					end
				end
			end
		end
		if best then
			_mossPromptCache[key] = best
			_mossPromptCacheTime = now
		end
		return best
	end
	local function mossFirePrompt(p)
		if not p then
			return
		end
		pcall(function()
			p:InputHoldBegin()
			task.wait(0.03)
			p:InputHoldEnd()
		end)
	end
	local mossSaved
	local function mossSaveSettings()
		local _sc1 = KillAura_SelectedZombieTypes
		if KillAura_SelectedZombieTypes then
			local KillAuraAutoLook_v1 = KillAuraAutoLook
			local KillAura_AutoEquipMelee_v1 = KillAura_AutoEquipMelee
			local KillAuraEnabled_v1 = KillAuraEnabled
			local KillAuraRange_v1 = KillAuraRange
			local KillAuraAttackSpeed_v1 = KillAuraAttackSpeed
			_sc1 = KillAura_SelectedZombieTypes.Bomber
		end
		mossSaved = { autoLook = KillAuraAutoLook, autoEquip = KillAura_AutoEquipMelee, enabled = KillAuraEnabled,
			range = KillAuraRange, atkSpeed = KillAuraAttackSpeed, bomber = _sc1,
			priEnabled = KillAura_PriorityEnabled, pri = {}
		}
		if KillAura_ZombiePriority then
			for k, v in pairs(KillAura_ZombiePriority) do
				mossSaved.pri[k] = v
			end
		end
	end
	local function mossRestoreSettings()
		if not mossSaved then
			return
		end
		local te = _G.KatchiToggleElements or {}
		if te.AutoLook and te.AutoLook.value ~= mossSaved.autoLook then
			pcall(function()
				te.AutoLook:Set(mossSaved.autoLook)
			end)
		else
			KillAuraAutoLook = mossSaved.autoLook
		end
		if te.AutoEquipMelee and te.AutoEquipMelee.value ~= mossSaved.autoEquip then
			pcall(function()
				te.AutoEquipMelee:Set(mossSaved.autoEquip)
			end)
		else
			KillAura_AutoEquipMelee = mossSaved.autoEquip
		end
		KillAuraRange = mossSaved.range
		KillAuraAttackSpeed = mossSaved.atkSpeed
		if KillAura_SelectedZombieTypes then
			KillAura_SelectedZombieTypes.Bomber = mossSaved.bomber
		end
		for k in KillAura_ZombiePriority do
			KillAura_ZombiePriority[k] = 0
		end
		for k, v in pairs(mossSaved.pri) do
			KillAura_ZombiePriority[k] = v
		end
		KillAura_PriorityEnabled = mossSaved.priEnabled
		if te.KillAura and te.KillAura.value ~= mossSaved.enabled then
			pcall(function()
				te.KillAura:Set(mossSaved.enabled)
			end)
		else
			KillAuraEnabled = mossSaved.enabled
		end
		mossSaved = nil
	end
	local function mossEnableKillAura()
		mossSaveSettings()
		-- Auto look on (kills look behaviour while collecting)
		local te = _G.KatchiToggleElements or {}
		if te.AutoLook then
			pcall(function()
				if not te.AutoLook.value then
					te.AutoLook:Set(true)
				end
			end)
		else
			KillAuraAutoLook = true
		end
		-- Auto equip melee on (dont touch if already on)
		local meleeEl = te.AutoEquipMelee
		if meleeEl then
			pcall(function()
				if not meleeEl.value then
					meleeEl:Set(true)
				end
			end)
		else
			KillAura_AutoEquipMelee = true
		end
		-- Kill aura itself on last so the heartbeat refresher sees it
		local kaEl = te.KillAura
		if kaEl then
			pcall(function()
				if not kaEl.value then
					kaEl:Set(true)
				end
			end)
		else
			KillAuraEnabled = true
		end
		-- Temporary settings
		KillAuraRange = 26
		KillAuraAttackSpeed = 0.05
		-- Never target bombers (their explosion kills us)
		if KillAura_SelectedZombieTypes then
			KillAura_SelectedZombieTypes.Bomber = false
		end
		-- Prioritise runners while on the objective
		if KillAura_ZombiePriority then
			for k in KillAura_ZombiePriority do
				KillAura_ZombiePriority[k] = 0
			end
			KillAura_ZombiePriority.Runner = 1
		end
		KillAura_PriorityEnabled = true
	end
	local function mossCollectKindling()
		mossEnableKillAura()
		local done = {}
		local retries = {}
		local totalGuard = 0
		while mossObjectiveRunning and totalGuard < 150 do
			totalGuard = totalGuard + 1
			local p = mossFindPrompt("grab", true, done)
			if not p then
				break
			end
			local pos = mossPromptPos(p)
			if pos then
				local c = LocalPlayer.Character
				local _sc2 = c and c:FindFirstChild("HumanoidRootPart")
				local h = _sc2
				local dist = _sc2 and (h.Position - pos).Magnitude or mathHuge
				if dist > 10 then
					mossSpamTP(pos, 0.5)
				elseif dist < 5 then
					-- Close enough: glide in instead of teleporting so we end up closer
					mossTweenTo(pos)
				end
				local pickedUp = false
				local t0 = time()
				while mossObjectiveRunning and time() - t0 < 4 do
					if h and h.Parent and (h.Position - pos).Magnitude > 4 then
						h.CFrame = cfNew(pos)
					end
					mossFirePrompt(p)
					task.wait(0.05)
					if not p.Parent or not p.Enabled then
						pickedUp = true
						break
					end
				end
				if pickedUp then
					done[p] = true
				else
					retries[p] = (retries[p] or 0) + 1
					if retries[p] >= 3 then
						done[p] = true
					end
				end
			else
				done[p] = true
			end
		end
		return 0
	end
	local function mossPourVisible()
		return (mossFindPrompt("pour") or mossFindPrompt("powder")) ~= nil
	end
	local function mossPlaceKindlings()
		local p = mossFindPrompt("place")
		if not p then
			return
		end
		local pos = mossPromptPos(p)
		if pos then
			mossSpamTP(pos, 1.5)
		end
		local guard = 0
		while mossObjectiveRunning and guard < 40 do
			guard = guard + 1
			if mossPourVisible() then
				break
			end
			local pp = mossFindPrompt("place")
			if not pp then
				break
			end
			mossFirePrompt(pp)
			task.wait(0.15)
		end
	end
	local MOSS_SPARK_POS = v3new(-181, 98, 149)
	local function mossPourPowder()
		local _sc1_s1 = mossFindPrompt("pour") or mossFindPrompt("powder")
		local p = _sc1_s1
		if not _sc1_s1 then
			return false
		end
		-- Go to the pour prompt first so we actually reach it to pour.
		local pos = mossPromptPos(p)
		if pos then
			mossSpamTP(pos, 1.5)
		end
		mossFirePrompt(p)
		task.wait(0.25)
		mossSpamTP(MOSS_SPARK_POS, 1)
		return true
	end
	local function mossFindNewTool()
		local lp = LocalPlayer
		local _ipArr19 = { "Tinder Pistol", "TinderPistol", "Tinder" }
		for _ipI19 = 1, #_ipArr19 do
			local n = _ipArr19[_ipI19]
			local t = lp.Character and lp.Character:FindFirstChild(n) or lp.Backpack and lp.Backpack:FindFirstChild(n)
			if t and t:IsA("Tool") then
				return t
			end
		end
		-- Fallback: any non-melee tool that is not the Hammer
		if lp.Character then
			local _ipArr20 = lp.Character:GetChildren()
			for _ipI20 = 1, #_ipArr20 do
				local c = _ipArr20[_ipI20]
				if c:IsA("Tool") and c.Name ~= "Axe" and c.Name ~= "Hammer" then
					return c
				end
			end
		end
		if lp.Backpack then
			local _ipArr21 = lp.Backpack:GetChildren()
			for _ipI21 = 1, #_ipArr21 do
				local c = _ipArr21[_ipI21]
				if c:IsA("Tool") and c.Name ~= "Axe" and c.Name ~= "Hammer" then
					return c
				end
			end
		end
		return nil
	end
	local function mossTakeTinderPistol()
		local p = mossFindPrompt("tinder")
		if not p then
			return false, "No Tinder Pistol prompt found"
		end
		local pos = mossPromptPos(p)
		-- Keep spam teleporting to the Tinder pistol until we actually get it
		local got
		local t0 = time()
		while mossObjectiveRunning and time() - t0 < 6 do
			-- Re-approach the pistol if it (or we) moved, then grab it
			if pos then
				mossSpamTP(pos, 0.3)
			end
			mossFirePrompt(p)
			got = mossFindNewTool()
			if got then
				break
			end
			task.wait(0.15)
		end
		local char = LocalPlayer.Character
		if got and char and got.Parent ~= char then
			pcall(function()
				got.Parent = char
			end)
		end
		return got and true or false, got and "Tinder Pistol taken" or "Tinder Pistol did not appear"
	end
	local function mossBomberNearSpark()
		local zf = workspace:FindFirstChild("Zombies")
		if not zf then
			return false
		end
		local _ipArr22 = zf:GetDescendants()
		for _ipI22 = 1, #_ipArr22 do
			local m = _ipArr22[_ipI22]
			if m:IsA("Model") then
				local zt
				pcall(function()
					zt = KillAura_getZombieType(m)
				end)
				if zt == "Bomber" then
					local _sc1_s1 = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
					local rp = _sc1_s1
					if _sc1_s1 and rp:IsA("BasePart") and (rp.Position - MOSS_SPARK_POS).Magnitude <= 10 then
						return true
					end
				end
			end
		end
		return false
	end
	local function mossWaitForSpark(timeout)
		local t0 = time()
		while mossObjectiveRunning and time() - t0 < (timeout or 10) do
			local p = mossFindPrompt("spark")
			if p then
				local pos = mossPromptPos(p)
				-- Pause Kill Aura's auto-equip so it can't drop the Tinder pistol
				local autoEquipWas = KillAura_AutoEquipMelee
				KillAura_AutoEquipMelee = false
				local char = LocalPlayer.Character
				local pistol = mossFindNewTool()
				if pistol then
					pcall(function()
						if pistol.Parent ~= char then
							pistol.Parent = char
						end
						local _sc2 = char and char:FindFirstChildOfClass("Humanoid")
						local hum = _sc2
						if _sc2 then
							hum:EquipTool(pistol)
						end
					end)
					task.wait(0.2)
				end
				-- Now teleport to the spark prompt and fire it immediately
				if pos then
					mossSpamTP(pos, 1.5)
				end
				-- Spark vanished while holding the pistol (a teammate did it) - done
				if not p.Parent or not p.Enabled then
					KillAura_AutoEquipMelee = autoEquipWas
					return true
				end
				mossFirePrompt(p)
				KillAura_AutoEquipMelee = autoEquipWas
				task.spawn(function()
					local holdT = time() + 3
					while time() < holdT do
						local c1 = LocalPlayer.Character
						local _sc3 = c1 and c1:FindFirstChild("HumanoidRootPart")
						local h1 = _sc3
						if _sc3 then
							h1.CFrame = cfNew(MOSS_SPARK_POS)
						end
						task.wait(0.05)
					end
				end)
				return true
			end
			if mossBomberNearSpark() then
				task.wait(0.3)
			else
				mossSpamTP(MOSS_SPARK_POS, 0.8)
			end
			task.wait(0.1)
		end
		return false
	end
	Tabs.Automation:CreateButton({ icon = getIcon("hammer"),
	name = "Auto Kindling Objective",
	callback = function()
			if mossObjectiveRunning then
				mossObjectiveRunning = false
				Window:Notify({
	title = "Moss Ironworks",
	content = "Auto objective stopped.",
	duration = 2,
	icon = getIcon("info"),
})
				return
			end
			if not workspace:FindFirstChild("Moss Ironworks") then
				Window:Notify({
	title = "Error",
	content = "Please make sure you are on the Moss Ironworks map.",
	duration = 4,
	icon = getIcon("automation"),
})
				return
			end
			local _pg = LocalPlayer:FindFirstChild("PlayerGui")
			local _sc1 = _pg and _pg:FindFirstChild("RoundInfo")
			local _ri = _sc1
			local _o = _sc1 and _ri:FindFirstChild("Objective")
			local _objText = ""
			if _o then
				pcall(function()
					_objText = string.lower(_o.Text or "")
				end)
			end
			if not string.find(_objText, "find kindling", 1, true) then
				Window:Notify({
	title = "Moss Ironworks",
	content = "Not on the kindling objective yet.",
	duration = 3,
	icon = getIcon("info"),
})
				return
			end
			mossObjectiveRunning = true
			Window:Notify({
	title = "Moss Ironworks",
	content = "Auto objective started.",
	duration = 2,
	icon = getIcon("info"),
})
			-- Stop everything if we die mid-process so settings get reverted
			task.spawn(function()
				while mossObjectiveRunning do
					task.wait(0.25)
					local c = LocalPlayer.Character
					local _sc3 = c and c:FindFirstChildOfClass("Humanoid")
					local hum = _sc3
					if _sc3 and hum.Health <= 0 then
						mossObjectiveRunning = false
					end
				end
			end)
			task.spawn(function()
				local ok, err = pcall(function()
					if not mossTakeTinderPistol() then
						Window:Notify({
	title = "Moss Ironworks",
	content = "No Tinder Pistol prompt found.",
	duration = 3,
	icon = getIcon("info"),
})
					else
						mossCollectKindling()
						mossPlaceKindlings()
						if not mossPourPowder() then
							Window:Notify({
	title = "Moss Ironworks",
	content = "No pour powder prompt found.",
	duration = 3,
	icon = getIcon("info"),
})
						elseif not mossWaitForSpark(10) then
							Window:Notify({
	title = "Moss Ironworks",
	content = "No spark prompt appeared.",
	duration = 3,
	icon = getIcon("info"),
})
						end
					end
				end)
				mossObjectiveRunning = false
				mossRestoreSettings()
				if not ok then
					warn("Moss objective error: " .. tostring(err))
					Window:Notify({
	title = "Moss Ironworks",
	content = "Error: " .. tostring(err),
	duration = 4,
	icon = getIcon("info"),
})
				end
			end)
		end,
})
	local CROWBAR_OBJECTIVE = "steal a crowbar and pry the logs off the door"
	local crowbarHighlightRunning = false
	local crowbarHighlights = {}
	local function mossClearCrowbarHighlights()
		local _ipArr23 = crowbarHighlights
		for _ipI23 = 1, #crowbarHighlights do
			local h = _ipArr23[_ipI23]
			pcall(function()
				if h and h.Parent then
					h:Destroy()
				end
			end)
		end
		crowbarHighlights = {}
	end
	local function mossCrowbarObjectiveActive()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local _sc1 = pg and pg:FindFirstChild("RoundInfo")
		local ri = _sc1
		local o = _sc1 and ri:FindFirstChild("Objective")
		local t = ""
		if o then
			pcall(function()
				t = o.Text or ""
			end)
		end
		return string.lower(t):find(CROWBAR_OBJECTIVE) ~= nil
	end
	local function mossFindCrowbarModels()
		local found = {}
		-- Only look inside BoardedDoorObj (where the crowbar boxes live), not the whole map
		local map = workspace:FindFirstChild("Moss Ironworks")
		local _sc1 = map and map:FindFirstChild("Modes")
		local modes = _sc1
		local _sc2 = _sc1 and modes:FindFirstChild("Objective")
		local obj = _sc2
		local _sc3 = _sc2 and obj:FindFirstChild("BoardedDoorObj")
		local bd = _sc3
		local scope = _sc3 and bd:FindFirstChild("CrowbarBoxes") or bd or obj or map
		if not scope then
			return {}
		end
		local _ipArr24 = scope:GetDescendants()
		for _ipI24 = 1, #_ipArr24 do
			local c = _ipArr24[_ipI24]
			if c:IsA("ProximityPrompt") then
				local at = ""
				pcall(function()
					at = c.ActionText or ""
				end)
				if string.lower(at):find("crowbar") ~= nil then
					local model = c:FindFirstAncestorOfClass("Model")
					if model and not found[model] then
						found[model] = true
					end
				end
			end
		end
		local list = {}
		for m in pairs(found) do
			list[#list + 1] = m
		end
		return list
	end
	local function mossHighlightCrowbarModel(m)
		local _ipArr25 = crowbarHighlights
		for _ipI25 = 1, #crowbarHighlights do
			local h = _ipArr25[_ipI25]
			if h.Adornee == m and h.Parent then
				return
			end
		end
		do
			local h = Instance.new("Highlight")
			h.Name = "CrowbarHL"
			h.Adornee = m
			h.FillColor = c3rgb(255, 30, 30)
			h.FillTransparency = 0.45
			h.OutlineColor = c3rgb(255, 220, 40)
			h.OutlineTransparency = 0
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.Parent = m.Parent
			crowbarHighlights[#crowbarHighlights + 1] = h
		end
	end
	local function mossSyncCrowbarHighlights(models)
		local keep = {}
		local _ipArr26 = models
		for _ipI26 = 1, #models do
			local m = _ipArr26[_ipI26]
			keep[m] = true
		end
		local alive = {}
		local _ipArr27 = crowbarHighlights
		for _ipI27 = 1, #crowbarHighlights do
			local h = _ipArr27[_ipI27]
			local _sok = pcall(function()
				if h.Parent then
					if h.Adornee and keep[h.Adornee] then
						alive[#alive + 1] = h
					else
						pcall(function()
							if h.Parent then
								h:Destroy()
							end
						end)
					end
				end
			end)
			if not _sok then
				pcall(function()
					if h and h.Parent then
						h:Destroy()
					end
				end)
			end
		end
		crowbarHighlights = alive
	end
	local crowbarHighlightThread
	local function mossStartCrowbarHighlight()
		if crowbarHighlightThread then
			return
		end
		crowbarHighlightRunning = true
		crowbarHighlightThread = task.spawn(function()
			while crowbarHighlightRunning do
				if mossCrowbarObjectiveActive() then
					local models = mossFindCrowbarModels()
					local _ipArr28 = models
					for _ipI28 = 1, #models do
						local m = _ipArr28[_ipI28]
						pcall(function()
							mossHighlightCrowbarModel(m)
						end)
					end
					mossSyncCrowbarHighlights(models)
				else
					mossClearCrowbarHighlights()
				end
				task.wait(1)
			end
			mossClearCrowbarHighlights()
			crowbarHighlightThread = nil
		end)
	end
	local function mossStopCrowbarHighlight()
		crowbarHighlightRunning = false
		crowbarHighlightThread = nil
		mossClearCrowbarHighlights()
	end
	Tabs.Automation:CreateToggle({ icon = getIcon("color"),
	name = "Highlight Crowbar Location",
	value = false,
	flag = "Moss_HighlightCrowbar",
	callback = function(v)
			if v then
				mossStartCrowbarHighlight()
			else
				mossStopCrowbarHighlight()
			end
		end,
})
	local MOSS_LOGS_OBJECTIVE = "steal a crowbar and pry the logs off the door"
	local MOSS_DOOR_OBJECTIVE = "break down the locked door"
	local mossAutoBreakEnabled = false
	local mossAutoBreakConn
	local mossBreakLast = 0
	local function mossObjectiveText()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local _sc1 = pg and pg:FindFirstChild("RoundInfo")
		local ri = _sc1
		local o = _sc1 and ri:FindFirstChild("Objective")
		local t = ""
		if o then
			pcall(function()
				t = o.Text or ""
			end)
		end
		return string.lower(t)
	end
	local function mossObjFolder()
		local map = workspace:FindFirstChild("Moss Ironworks")
		local _sc1 = map and map:FindFirstChild("Modes")
		local modes = _sc1
		return _sc1 and modes:FindFirstChild("Objective")
	end
	local function mossBreakDoor()
		local obj = mossObjFolder()
		local _sc1 = obj and obj:FindFirstChild("BoardedDoorObj")
		local bd = _sc1
		local _sc2 = _sc1 and bd:FindFirstChild("HouseDoor")
		local hd = _sc2
		return _sc2 and hd:FindFirstChild("Door")
	end
	local function mossCollectLogParts()
		local obj = mossObjFolder()
		local _sc1 = obj and obj:FindFirstChild("BoardedDoorObj")
		local bd = _sc1
		local _sc2 = _sc1 and bd:FindFirstChild("Logs")
		local logs = _sc2
		local res = {}
		if _sc2 then
			local _ipArr29 = logs:GetChildren()
			for _ipI29 = 1, #_ipArr29 do
				local j = _ipArr29[_ipI29]
				local pp = j:IsA("Model") and j.PrimaryPart
				if pp and pp:IsA("BasePart") and pp.Anchored then
					local hp = 0
					pcall(function()
						hp = pp:GetAttribute("Health") or 0
					end)
					if hp > 0 then
						res[#res + 1] = pp
					end
				end
			end
		end
		return res
	end
	local function mossCollectDoorParts()
		local door = mossBreakDoor()
		local res = {}
		if door then
			local _ipArr30 = door:GetChildren()
			for _ipI30 = 1, #_ipArr30 do
				local c = _ipArr30[_ipI30]
				if c:IsA("BasePart") and c.Anchored then
					res[#res + 1] = c
				end
			end
		end
		return res
	end
	local function mossFindCrowbar()
		local char = LocalPlayer.Character
		local _sc1 = char and char:FindFirstChild("Crowbar")
		local crow = _sc1
		if not _sc1 then
			local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
			if bp then
				crow = bp:FindFirstChild("Crowbar")
			end
		end
		return crow
	end
	local function mossBreakCycle(mode, part)
		local crow = mossFindCrowbar()
		local char = LocalPlayer.Character
		if not crow or not char then
			return false
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return false
		end
		if (hrp.Position - part.Position).Magnitude > 14 then
			return false
		end
		if crow.Parent ~= char then
			pcall(function()
				crow.Parent = char
			end)
		end
		local remote = crow:FindFirstChild("RemoteEvent")
		if not remote then
			return false
		end
		-- Mirror the game's melee swing: prepare, swing, then report the hit
		pcall(function()
			remote:FireServer("Equip", hrp)
		end)
		pcall(function()
			remote:FireServer("PrepareSwing")
		end)
		pcall(function()
			remote:FireServer("Swing", "Over")
		end)
		if mode == "logs" then
			local dir = (part.Position - hrp.Position).Unit
			pcall(function()
				remote:FireServer("HitBreakable", { part }, dir)
			end)
		else
			local normal = (hrp.Position - part.Position).Unit
			pcall(function()
				remote:FireServer("HitCon", part, part.Position, normal)
			end)
		end
		return true
	end
	Tabs.Automation:CreateToggle({ icon = getIcon("automation"),
	name = "Auto Break Logs",
	value = false,
	flag = "Moss_AutoBreakLogs",
	callback = function(v)
			mossAutoBreakEnabled = v
			if mossAutoBreakConn then
				pcall(function()
					mossAutoBreakConn:Disconnect()
				end)
				mossAutoBreakConn = nil
			end
			if not v then
				return
			end
			mossAutoBreakConn = RunService.Heartbeat:Connect(function()
				if not mossAutoBreakEnabled then
					return
				end
				if time() - mossBreakLast < 0.05 then
					return
				end
				-- Pick a phase from the current objective, then do nothing on other objectives
				local t = mossObjectiveText()
				local mode
				if string.find(t, MOSS_LOGS_OBJECTIVE, 1, true) then
					mode = "logs"
				elseif string.find(t, MOSS_DOOR_OBJECTIVE, 1, true) then
					mode = "door"
				end
				if not mode then
					return
				end
				local _sc1 = mode == "logs" and mossCollectLogParts() or mossCollectDoorParts()
				local parts = _sc1
				-- Logs gone / door down: objective is done, stop swinging
				if #_sc1 == 0 then
					return
				end
				local _sc3 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
				local hrp = _sc3
				if not _sc3 then
					return
				end
				local best, bestDist = nil, mathHuge
				local _ipArr31 = parts
				for _ipI31 = 1, #parts do
					local p = _ipArr31[_ipI31]
					local d = (hrp.Position - p.Position).Magnitude
					if d < bestDist then
						bestDist = d
						best = p
					end
				end
				mossBreakLast = time()
				mossBreakCycle(mode, best)
			end)
		end,
})
	local MOSS_PUSH_OBJECTIVE = "push the sled"
	local mossAutoPushEnabled = false
	local mossAutoPushConn, mossAutoPushJumpConn
	local function mossFindPushBlock()
		local map = workspace:FindFirstChild("Moss Ironworks")
		local _sc1 = map and map:FindFirstChild("Modes")
		local modes = _sc1
		local _sc2 = _sc1 and modes:FindFirstChild("Objective")
		local obj = _sc2
		local _sc3 = _sc2 and obj:FindFirstChild("SledObj")
		local sled = _sc3
		local _sc4 = _sc3 and sled:FindFirstChild("SledCannon")
		local cannon = _sc4
		return _sc4 and cannon:FindFirstChild("PushBlock")
	end
	local function mossBypassPushAFK()
		local ok, ctrl = pcall(function()
			return require(game.ReplicatedStorage.Client.Modules.PieceControlManager.PushBlockController)
		end)
		local _sc1_s1 = not ok or type(ctrl) ~= "table"
		if _sc1_s1 or ctrl.__mossAFKBypassed then
			return
		end
		local function _pushUpdate(self, dt)
			if self and not self.destroying then
				self.nonPushTime = 0
				if self.humanoid then
					self.humanoid.AutoRotate = true
				end
				if self.animations then
					local a = self.animations
					local _ipArr32 = { "Pushing", "ToIdle", "Idle" }
					for _ipI32 = 1, #_ipArr32 do
						local anim = a[_ipArr32[_ipI32]]
						if anim then
							pcall(function()
								if anim.IsPlaying then
									anim:Stop(0)
								end
							end)
						end
					end
				end
			end
		end
		pcall(function()
			ctrl.Update = _pushUpdate
		end)
		pcall(function()
			ctrl.__mossAFKBypassed = true
		end)
	end
	Tabs.Automation:CreateToggle({ icon = getIcon("hammer"),
	name = "Auto Push Sled",
	value = false,
	flag = "Moss_AutoPushSled",
	callback = function(v)
			mossAutoPushEnabled = v
			if mossAutoPushConn then
				pcall(function()
					mossAutoPushConn:Disconnect()
				end)
				mossAutoPushConn = nil
			end
			if mossAutoPushJumpConn then
				pcall(function()
					mossAutoPushJumpConn:Disconnect()
				end)
				mossAutoPushJumpConn = nil
			end
			if not v then
				return
			end
			mossBypassPushAFK()
			mossAutoPushJumpConn = UserInputService.JumpRequest:Connect(function()
				if not mossAutoPushEnabled then
					return
				end
				mossAutoPushEnabled = false
				if mossAutoPushConn then
					pcall(function()
						mossAutoPushConn:Disconnect()
					end)
					mossAutoPushConn = nil
				end
				if mossAutoPushJumpConn then
					pcall(function()
						mossAutoPushJumpConn:Disconnect()
					end)
					mossAutoPushJumpConn = nil
				end
			end)
			mossAutoPushConn = RunService.Heartbeat:Connect(function()
				mossBypassPushAFK()
				if not mossAutoPushEnabled then
					return
				end
				if not string.find(mossObjectiveText(), MOSS_PUSH_OBJECTIVE, 1, true) then
					return
				end
				local block = mossFindPushBlock()
				if not block then
					return
				end
				-- Keep firing "Push true" each frame (credits progress per tick)
				local remote = block:FindFirstChild("RemoteEvent")
				if remote then
					pcall(function()
						remote:FireServer("Push", true)
					end)
				end
			end)
		end,
})
end
-- Moss Ironworks scope
-- ===== END SAINT PETERSBURG FEATURES =====
task.wait(0.1)
-- Delay to prevent lag
-- // PVP Tab
local PVPTab = Tabs.PVP
local PVPSection = (function() Tabs.PVP:CreateSection({ icon = getIcon("pvp"), name = "Combat" }); return Tabs.PVP end)();
-- ===== PVP FEATURES =====
-- Shared PVP Settings (used by both Melee and Bayonet)
local PVP_RANGE = 15
local PVP_DELAY = 0.05
local PVP_MULTI_TARGET = 3
-- PVP Kill Aura (Melee)
local pvpMeleeEnabled = false
local pvpAutoEquipEnabled = true
-- Default to true for better UX
local pvpMeleeConn
local function getMeleeWeapon()
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	-- Check equipped
	local _ipArr33 = char:GetChildren()
	for _ipI33 = 1, #_ipArr33 do
		local tool = _ipArr33[_ipI33]
		if tool:IsA("Tool") and tool:FindFirstChild("MeleeBase") then
			return tool
		end
	end
	-- Check backpack
	local _ipArr34 = LocalPlayer.Backpack:GetChildren()
	for _ipI34 = 1, #_ipArr34 do
		local tool = _ipArr34[_ipI34]
		if tool:IsA("Tool") and tool:FindFirstChild("MeleeBase") then
			return tool
		end
	end
	return nil
end
local function isSameTeam(targetPlayer)
	if not LocalPlayer.Team or not targetPlayer.Team then
		return false
	end
	return LocalPlayer.Team == targetPlayer.Team
end
local function attackPlayerMelee(targetPlayer)
	if not targetPlayer or not targetPlayer.Character then
		return
	end
	if isSameTeam(targetPlayer) then
		return
	end
	local weapon = getMeleeWeapon()
	if not weapon then
		return
	end
	local char = LocalPlayer.Character
	if not char then
		return
	end
	-- PERF FIX: Wrapped in task.spawn so task.wait() does NOT stall the heartbeat thread
	task.spawn(function()
		-- Auto-equip if enabled and weapon is in backpack
		if pvpAutoEquipEnabled and weapon.Parent ~= char then
			weapon.Parent = char
			task.wait(0.1)
		end
		-- Wait for tool to be ready
		-- If still not equipped (auto-equip off or failed), don't attack
		if weapon.Parent ~= char then
			return
		end
		local remoteEvent = weapon:FindFirstChild("RemoteEvent")
		if not remoteEvent then
			return
		end
		pcall(function()
			remoteEvent:FireServer("PrepareSwing")
			remoteEvent:FireServer("Swing", "Side")
			local _sc3 = targetPlayer.Character and targetPlayer.Character:FindFirstChild("Head")
			local head = _sc3
			if _sc3 then
				remoteEvent:FireServer("HitPlayer", targetPlayer.Character:FindFirstChild("Humanoid"), head.Position)
			end
		end)
	end)
end
-- Pre-allocated buffers for getNearbyEnemyPlayers (reused each tick, no GC)
local _pvpTargetsBuf = {}
local _pvpDistsBuf = {}
local _pvpResultBuf = {}
-- Get sorted list of nearby enemy players
local function getNearbyEnemyPlayers(range, maxTargets)
	local char = LocalPlayer.Character
	if not char then
		return _pvpResultBuf
	end
	local myRoot = char:FindFirstChild("HumanoidRootPart")
	if not myRoot then
		return _pvpResultBuf
	end
	-- Clear buffers without allocating new tables
	local tCount = 0
	for i = #_pvpTargetsBuf, 1, -1 do
		_pvpTargetsBuf[i] = nil
	end
	for i = #_pvpDistsBuf, 1, -1 do
		_pvpDistsBuf[i] = nil
	end
	for i = #_pvpResultBuf, 1, -1 do
		_pvpResultBuf[i] = nil
	end
	local _ipArr35 = Players:GetPlayers()
	for _ipI35 = 1, #_ipArr35 do
		local targetPlayer = _ipArr35[_ipI35]
		if targetPlayer ~= LocalPlayer and targetPlayer.Character then
			local targetHumanoid = targetPlayer.Character:FindFirstChild("Humanoid")
			local targetRoot = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
			if targetHumanoid and targetHumanoid.Health > 0 and targetRoot and not isSameTeam(targetPlayer) then
				local dist = (targetRoot.Position - myRoot.Position).Magnitude
				if dist <= range then
					tCount = tCount + 1
					_pvpTargetsBuf[tCount] = targetPlayer
					_pvpDistsBuf[tCount] = dist
				end
			end
		end
	end
	-- Sort by distance using parallel arrays (insertion sort - fast for small N)
	if tCount > 1 then
		for i = 2, tCount do
			local tp, td = _pvpTargetsBuf[i], _pvpDistsBuf[i]
			local j = i - 1
			while j >= 1 and _pvpDistsBuf[j] > td do
				_pvpTargetsBuf[j + 1] = _pvpTargetsBuf[j]
				_pvpDistsBuf[j + 1] = _pvpDistsBuf[j]
				j = j - 1
			end
			_pvpTargetsBuf[j + 1] = tp
			_pvpDistsBuf[j + 1] = td
		end
	end
	-- Return up to maxTargets
	local rCount = mathMin(tCount, maxTargets)
	for i = 1, rCount do
		_pvpResultBuf[i] = _pvpTargetsBuf[i]
	end
	return _pvpResultBuf
end
local pvpMeleeLastAttack = 0
local function pvpMeleeUpdate()
	if not pvpMeleeEnabled then
		return
	end
	if time() - pvpMeleeLastAttack < PVP_DELAY then
		return
	end
	local char = LocalPlayer.Character
	if not char then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	pvpMeleeLastAttack = time()
	local targets = getNearbyEnemyPlayers(PVP_RANGE, PVP_MULTI_TARGET)
	local _ipArr36 = targets
	for _ipI36 = 1, #targets do
		attackPlayerMelee(_ipArr36[_ipI36])
	end
end
local PVPMeleeToggle = Tabs.PVP:CreateToggle({ icon = getIcon("move"),
	name = "PVP Kill Aura",
	description = "Automatically attacks nearby enemy players with melee",
	value = false,
	flag = "PVP_MeleeKillAura",
	callback = function(state)
		pvpMeleeEnabled = state
		if state then
			if pvpMeleeConn then
				pvpMeleeConn:Disconnect()
			end
			pvpMeleeConn = RunService.Heartbeat:Connect(pvpMeleeUpdate)
			Window:Notify({
	title = "PVP Kill Aura",
	content = "Enabled PVP Kill Aura.",
	duration = 3,
	icon = getIcon("combat"),
})
		elseif pvpMeleeConn then
			pvpMeleeConn:Disconnect()
			pvpMeleeConn = nil
		end
	end,
})
Toggles["PVP_MeleeKillAura"] = PVPMeleeToggle
_G.KatchiToggleElements.PVPMelee = PVPMeleeToggle
local PVPAutoEquipToggle = Tabs.PVP:CreateToggle({ icon = getIcon("pvp"),
	name = "PVP Auto Equip",
	description = "Automatically equips melee weapon from backpack for Kill Aura",
	value = true,
	flag = "PVP_AutoEquip",
	callback = function(state)
		pvpAutoEquipEnabled = state
	end,
})
Toggles["PVP_AutoEquip"] = PVPAutoEquipToggle
_G.KatchiToggleElements.PVPAutoEquip = PVPAutoEquipToggle
-- PVP Kill Aura (Bayonet)
local pvpBayonetEnabled = false
local pvpBayonetConn
local function getMusket()
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	local _ipArr37 = char:GetChildren()
	for _ipI37 = 1, #_ipArr37 do
		local tool = _ipArr37[_ipI37]
		if tool:IsA("Tool") and tool.Name == "Musket" then
			return tool
		end
	end
	local _ipArr38 = LocalPlayer.Backpack:GetChildren()
	for _ipI38 = 1, #_ipArr38 do
		local tool = _ipArr38[_ipI38]
		if tool:IsA("Tool") and tool.Name == "Musket" then
			return tool
		end
	end
	return nil
end
local function attackPlayerBayonet(targetPlayer)
	if not targetPlayer or not targetPlayer.Character then
		return
	end
	if isSameTeam(targetPlayer) then
		return
	end
	local weapon = getMusket()
	if not weapon then
		return
	end
	local char = LocalPlayer.Character
	if not char then
		return
	end
	-- PERF FIX: Wrapped in task.spawn so task.wait() does NOT stall the heartbeat thread
	task.spawn(function()
		if weapon.Parent ~= char then
			weapon.Parent = char
			task.wait(0.1)
		end
		local remoteEvent = weapon:FindFirstChild("RemoteEvent")
		if not remoteEvent then
			return
		end
		pcall(function()
			remoteEvent:FireServer("ThrustBayonet")
			local _sc2 = targetPlayer.Character and targetPlayer.Character:FindFirstChild("Head")
			local head = _sc2
			if _sc2 then
				remoteEvent:FireServer("Bayonet_HitPlayer", targetPlayer.Character:FindFirstChild("Humanoid"), head.Position)
			end
		end)
	end)
end
local pvpBayonetLastAttack = 0
local function pvpBayonetUpdate()
	if not pvpBayonetEnabled then
		return
	end
	if time() - pvpBayonetLastAttack < PVP_DELAY then
		return
	end
	local char = LocalPlayer.Character
	if not char then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	pvpBayonetLastAttack = time()
	local targets = getNearbyEnemyPlayers(PVP_RANGE, PVP_MULTI_TARGET)
	local _ipArr39 = targets
	for _ipI39 = 1, #targets do
		attackPlayerBayonet(_ipArr39[_ipI39])
	end
end
local PVPBayonetToggle = Tabs.PVP:CreateToggle({ icon = getIcon("key"),
	name = "PVP Kill Aura Bayonet",
	description = "Automatically attacks nearby enemy players with bayonet",
	value = false,
	flag = "PVP_BayonetKillAura",
	callback = function(state)
		pvpBayonetEnabled = state
		if state then
			if pvpBayonetConn then
				pvpBayonetConn:Disconnect()
			end
			pvpBayonetConn = RunService.Heartbeat:Connect(pvpBayonetUpdate)
			Window:Notify({
	title = "PVP Kill Aura Bayonet",
	content = "Enabled PVP Kill Aura Bayonet.",
	duration = 3,
	icon = getIcon("combat"),
})
		elseif pvpBayonetConn then
			pvpBayonetConn:Disconnect()
			pvpBayonetConn = nil
		end
	end,
})
Toggles["PVP_BayonetKillAura"] = PVPBayonetToggle
_G.KatchiToggleElements.PVPBayonet = PVPBayonetToggle
-- Shared PVP Settings Sliders
Tabs.PVP:CreateSlider({ icon = getIcon("pvp"),
	name = "PVP Range",
	description = "Attack range for both Melee and Bayonet Kill Aura",
	range = { 5, 30 },
	increment = 1,
	value = PVP_RANGE or 15,
	flag = "PVP_Range",
	callback = function(value)
		PVP_RANGE = value
	end,
})
Tabs.PVP:CreateSlider({ icon = getIcon("zap"),
	name = "PVP Delay",
	description = "Delay between attacks",
	range = { 0.01, 0.5 },
	increment = 0.01,
	value = PVP_DELAY or 0.05,
	flag = "PVP_Delay",
	callback = function(value)
		PVP_DELAY = value
	end,
})
Tabs.PVP:CreateSlider({ icon = getIcon("alert"),
	name = "PVP Multi-Target",
	description = "Number of players to attack per swing",
	range = { 1, 10 },
	increment = 1,
	value = PVP_MULTI_TARGET,
	flag = "PVP_MultiTarget",
	callback = function(value)
		PVP_MULTI_TARGET = value
	end,
})
-- ===== PVP WHITELIST SYSTEM =====
local PVP_Whitelist = {}
-- Array of player names to NOT attack
local PVP_WhitelistDropdown
local isPVPWhitelistRefreshing = false
-- Helper: Check if player is whitelisted
local function isPVPWhitelisted(playerName)
	local _ipArr40 = PVP_Whitelist
	for _ipI40 = 1, #PVP_Whitelist do
		if _ipArr40[_ipI40] == playerName then
			return true
		end
	end
	return false
end
-- Helper: Get list of enemy players for dropdown (not same team)
local function getPVPWhitelistPlayers()
	local names = { "None" }
	local _ipArr41 = Players:GetPlayers()
	for _ipI41 = 1, #_ipArr41 do
		local player = _ipArr41[_ipI41]
		if player ~= LocalPlayer then
			table.insert(names, player.Name)
		end
	end
	return names
end
-- Helper: Refresh whitelist dropdown values
local function refreshPVPWhitelistDropdown()
	if isPVPWhitelistRefreshing then
		return
	end
	isPVPWhitelistRefreshing = true
	pcall(function()
		if PVP_WhitelistDropdown and PVP_WhitelistDropdown.Refresh then
			PVP_WhitelistDropdown:Refresh(getPVPWhitelistPlayers())
		end
	end)
	isPVPWhitelistRefreshing = false
end
-- Listen for player joins/leaves to update dropdown
Players.PlayerAdded:Connect(function()
	task.delay(0.5, refreshPVPWhitelistDropdown)
end)
Players.PlayerRemoving:Connect(function(player)
	-- Remove from whitelist if they leave
	local _ipArr42 = PVP_Whitelist
	for i = 1, #PVP_Whitelist do
		if _ipArr42[i] == player.Name then
			table.remove(PVP_Whitelist, i)
			break
		end
	end
	task.delay(0.1, refreshPVPWhitelistDropdown)
end)
-- PVP Whitelist Dropdown
PVP_WhitelistDropdown = Tabs.PVP:CreateDropdown({ icon = getIcon("shield"),
	name = "PVP Whitelist",
	description = "Players who won't be attacked by any PVP feature",
	options = getPVPWhitelistPlayers(),
	multiSelect = true,
	value = {},
	flag = "PVP_Whitelist",
	callback = function(__arr) return (function(selection)
		local filtered = {}
		local hasNone = false
		for name in pairs(selection or {}) do
			if name == "None" then
				hasNone = true
			else
				table.insert(filtered, name)
			end
		end
		if hasNone then
			filtered = {}
		end
		PVP_Whitelist = filtered
	end)(_toSet(__arr)) end,
})
-- Update getNearbyEnemyPlayers to respect whitelist
local function getNearbyEnemyPlayersFiltered(range, maxTargets)
	-- PERF: reuse the pre-allocated parallel buffers (no per-call allocations)
	local tCount = 0
	for i = #_pvpTargetsBuf, 1, -1 do
		_pvpTargetsBuf[i] = nil
	end
	for i = #_pvpDistsBuf, 1, -1 do
		_pvpDistsBuf[i] = nil
	end
	for i = #_pvpResultBuf, 1, -1 do
		_pvpResultBuf[i] = nil
	end
	local char = LocalPlayer.Character
	if not char then
		return _pvpResultBuf
	end
	local myRoot = char:FindFirstChild("HumanoidRootPart")
	if not myRoot then
		return _pvpResultBuf
	end
	local _ipArr43 = Players:GetPlayers()
	for _ipI43 = 1, #_ipArr43 do
		local targetPlayer = _ipArr43[_ipI43]
		if targetPlayer ~= LocalPlayer and targetPlayer.Character then
			-- Skip whitelisted players
			if isPVPWhitelisted(targetPlayer.Name) then
				continue
			end
			local targetHumanoid = targetPlayer.Character:FindFirstChild("Humanoid")
			local targetRoot = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
			if targetHumanoid and targetHumanoid.Health > 0 and targetRoot and not isSameTeam(targetPlayer) then
				local dist = (targetRoot.Position - myRoot.Position).Magnitude
				if dist <= range then
					tCount = tCount + 1
					_pvpTargetsBuf[tCount] = targetPlayer
					_pvpDistsBuf[tCount] = dist
				end
			end
		end
	end
	-- Sort by distance (closest first) - insertion sort on parallel arrays
	if tCount > 1 then
		for i = 2, tCount do
			local tp, td = _pvpTargetsBuf[i], _pvpDistsBuf[i]
			local j = i - 1
			while j >= 1 and _pvpDistsBuf[j] > td do
				_pvpTargetsBuf[j + 1] = _pvpTargetsBuf[j]
				_pvpDistsBuf[j + 1] = _pvpDistsBuf[j]
				j = j - 1
			end
			_pvpTargetsBuf[j + 1] = tp
			_pvpDistsBuf[j + 1] = td
		end
	end
	-- Return up to maxTargets
	local rCount = mathMin(tCount, maxTargets)
	for i = 1, rCount do
		_pvpResultBuf[i] = _pvpTargetsBuf[i]
	end
	return _pvpResultBuf
end
-- Override the original function to use filtered version
getNearbyEnemyPlayers = getNearbyEnemyPlayersFiltered
-- God Mode Teleport Section
local GodModeSection = (function() Tabs.PVP:CreateSection({ icon = getIcon("settings"), name = "Teleport" }); return Tabs.PVP end)();
local godTeleportEnabled = false
local godTeleportConn, currentGodTarget
local lastTargetSwitch = 0
local floatOffset = 0
local _godLastTargetScan = 0
local _godCachedTargets = {}
local GOD_SAFE_DISTANCE = 3
local GOD_FLOAT_HEIGHT = 3
local GOD_FLOAT_SPEED = 15
local GOD_COOLDOWN = 0.6
local _validPVPTargetsBuf = {}
local function getValidPVPTargets()
	-- Clear without allocating new table
	for i = #_validPVPTargetsBuf, 1, -1 do
		_validPVPTargetsBuf[i] = nil
	end
	local count = 0
	local _ipArr44 = Players:GetPlayers()
	for _ipI44 = 1, #_ipArr44 do
		local targetPlayer = _ipArr44[_ipI44]
		local _sc1 = targetPlayer ~= LocalPlayer
			and targetPlayer.Character
			and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
		if _sc1 then
			local _sc2_s1 = not LocalPlayer.Team or not targetPlayer.Team
			_sc1 = _sc2_s1 or targetPlayer.Team ~= LocalPlayer.Team
		end
		if _sc1 then
			_sc1 = not isPVPWhitelisted(targetPlayer.Name)
		end
		if _sc1 then
			count = count + 1
			_validPVPTargetsBuf[count] = targetPlayer
		end
	end
	return _validPVPTargetsBuf
end
local function godTeleport()
	local char = LocalPlayer.Character
	if not char then
		return
	end
	local myRoot = char:FindFirstChild("HumanoidRootPart")
	if not myRoot then
		return
	end
	-- Only rescan players every 0.5s - player list rarely changes mid-combat
	local now = time()
	if now - _godLastTargetScan >= 0.5 then
		_godLastTargetScan = now
		_godCachedTargets = getValidPVPTargets()
	end
	local targets = _godCachedTargets
	if #_godCachedTargets == 0 then
		return
	end
	if time() - lastTargetSwitch >= GOD_COOLDOWN then
		currentGodTarget = targets[math.random(1, #targets)]
		lastTargetSwitch = time()
		floatOffset = 0
	end
	if currentGodTarget and currentGodTarget.Character then
		local targetRoot = currentGodTarget.Character:FindFirstChild("HumanoidRootPart")
		if targetRoot then
			floatOffset = math.sin(time() * GOD_FLOAT_SPEED) * GOD_FLOAT_HEIGHT
			local backVector = targetRoot.CFrame.LookVector * -GOD_SAFE_DISTANCE
			local floatVector = v3new(0, floatOffset, 0)
			myRoot.CFrame = cfNew(targetRoot.Position + backVector + floatVector, targetRoot.Position + floatVector)
		end
	end
end
local GodTeleportToggle = Tabs.PVP:CreateToggle({ icon = getIcon("move"),
	name = "Orbit Teleport",
	description = "Orbits random enemy players and floats around them",
	value = false,
	flag = "PVP_GodTeleport",
	callback = function(state)
		godTeleportEnabled = state
		if state then
			currentGodTarget = nil
			lastTargetSwitch = 0
			if godTeleportConn then
				godTeleportConn:Disconnect()
			end
			godTeleportConn = RunService.Heartbeat:Connect(function()
				if godTeleportEnabled then
					godTeleport()
				end
			end)
			Window:Notify({
	title = "Orbit Teleport",
	content = "Enabled - Orbiting around enemies.",
	duration = 3,
	icon = getIcon("info"),
})
		else
			if godTeleportConn then
				godTeleportConn:Disconnect()
				godTeleportConn = nil
			end
			currentGodTarget = nil
		end
	end,
})
Toggles["PVP_GodTeleport"] = GodTeleportToggle
_G.KatchiToggleElements.GodTeleport = GodTeleportToggle
-- ===== END PVP FEATURES =====
task.wait(0.1)
-- Delay to prevent lag
-- // Keybinds and UI Tab
local KeybindsTab = Tabs.Misc
-- Mobile Button UI System
-- One shared ScreenGui + one shared settings panel for every button.  Buttons
-- are reused when a toggle is switched back on; only the button itself is
-- destroyed when its toggle goes off.  The GUI lives in gethui() (CoreGui /
-- PlayerGui fallback) with a DisplayOrder above the hub so taps land on it.
-- Dragging uses UIDragDetector when the runtime has it, with the original
-- manual InputBegan/InputChanged drag kept as a fallback.
local MobileButtonUI = {
	Buttons = {},
	Settings = { Transparency = 0.1, Size = 52 },
	Labels = {
		["Head Hit"] = "HEAD", ["Auto Jump"] = "JUMP", ["Hitbox Expander"] = "HB",
		["Shove Hitbox"] = "SHB", ["Auto Parry Sapper"] = "PARRY", ["Kill Aura"] = "KA",
		["Reach"] = "RCH", ["Auto Equip Melee"] = "EQUIP", ["Bayonet Kill Aura"] = "BAY",
		["Auto Look"] = "LOOK", ["Shove Aura"] = "SHVE", ["Apply WalkSpeed"] = "SPD",
		["Auto Remove Horses"] = "HORSE", ["No Fall Damage"] = "NFL", ["Fly"] = "FLY",
		["Noclip"] = "NCLP",
	},
	Gui = nil, Blur = nil, Panel = nil, Overlay = nil, ActiveButton = nil,
	ExtraConnections = {},
}
local MobileButtons = MobileButtonUI.Buttons
local MobileButtonSettings = MobileButtonUI.Settings
local PANEL_W, PANEL_H = 300, 330
local GRID_GAP = 10
local GRID_MARGIN = 12
local DRAG_THRESHOLD = 10  -- px of travel before a press becomes a drag
local TAP_TIMEOUT = 0.5    -- a short, still press is a tap; a long one opens settings

local function disconnectConnections(list)
	if not list then
		return
	end
	for i = #list, 1, -1 do
		local conn = list[i]
		list[i] = nil
		if conn then
			pcall(function()
				conn:Disconnect()
			end)
		end
	end
end
local function bindUIConnection(conn)
	MobileButtonUI.ExtraConnections[#MobileButtonUI.ExtraConnections + 1] = conn
	return conn
end
-- Short, shared animation timings. Tweens are created once per button on a
-- state change and replayed; nothing here runs per frame.
MobileButtonUI.Anim = {
	Press = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Smooth = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
}
MobileButtonUI.playTween = function(instance, info, props)
	if not instance then
		return
	end
	local ok, tween = pcall(function()
		return TweenService:Create(instance, info, props)
	end)
	if ok and tween then
		pcall(function()
			tween:Play()
		end)
	end
end
MobileButtonUI.playCached = function(tween, others)
	if not tween then
		return
	end
	pcall(function()
		if others then
			for _, other in ipairs(others) do
				if other and other ~= tween then
					other:Cancel()
				end
			end
		end
		tween:Play()
	end)
end
-- Same palette as the Rayfield window (KATCHI_THEME) so the mobile cards and
-- settings panel read as part of the same interface. Derived shades are lerps
-- of those theme colors rather than new hardcoded colors.
local Colors = { Background = KATCHI_THEME.WindowColor, Surface = KATCHI_THEME.ElementGradient, SurfaceLight = KATCHI_THEME.ElementStroke,
	Primary = KATCHI_THEME.AccentColor, PrimaryDark = KATCHI_THEME.AccentColor:Lerp(KATCHI_THEME.WindowColor, 0.3),
	Text = KATCHI_THEME.ContentColor, TextMuted = KATCHI_THEME.ContentColor:Lerp(KATCHI_THEME.ElementGradient, 0.55),
	Border = KATCHI_THEME.ElementStroke, AccentSoft = KATCHI_THEME.TabStroke, Success = KATCHI_THEME.AccentColor,
	Shadow = c3rgb(0, 0, 0)
}
-- UIDragDetector is preferred when available; older executors keep the manual path.
local dragDetectorSupported = false
pcall(function()
	local probe = Instance.new("UIDragDetector")
	dragDetectorSupported = true
	probe:Destroy()
end)
local function applyMobileButtonAppearance()
	local size = math.max(40, MobileButtonSettings.Size)
	local transparency = MobileButtonSettings.Transparency
	for _, data in pairs(MobileButtons) do
		if data.Button and data.Button.Parent then
			MobileButtonUI.playTween(data.Button, MobileButtonUI.Anim.Smooth, { Size = UDim2.new(0, size, 0, size),
				BackgroundTransparency = transparency
			})
			if data.Shadow and data.Shadow.Parent then
				MobileButtonUI.playTween(data.Shadow, MobileButtonUI.Anim.Smooth, { Transparency = 0.45 + transparency * 0.4 })
			end
		end
	end
end
local function getGridMetrics()
	local cell = math.max(40, MobileButtonSettings.Size) + GRID_GAP
	local viewSize = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or v2new(720, 1280)
	local cols = math.max(1, math.floor((viewSize.X - GRID_MARGIN * 2 + GRID_GAP) / cell))
	local rows = math.max(1, math.floor((viewSize.Y - GRID_MARGIN * 2 + GRID_GAP) / cell))
	return cell, cols, rows
end
local function getGridPosition(index)
	local cell, cols = getGridMetrics()
	return UDim2.new(0, GRID_MARGIN + (index % cols) * cell, 0, GRID_MARGIN + math.floor(index / cols) * cell)
end
local function resetMobileButtonLayout()
	local names = {}
	for name in pairs(MobileButtons) do
		names[#names + 1] = name
	end
	table.sort(names)
	for i, name in ipairs(names) do
		local data = MobileButtons[name]
		if data and data.Button and data.Button.Parent then
			local pos = getGridPosition(i - 1)
			data.OriginalPos = pos
			pcall(function()
				TweenService:Create(data.Button, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = pos }):Play()
			end)
		end
	end
end
local function closeMobileButtonSettings(data)
	data = data or MobileButtonUI.ActiveButton
	if not data or not data.SettingsOpen then
		return
	end
	data.SettingsOpen = false
	if data.Detector then
		pcall(function()
			data.Detector.Enabled = true
		end)
	end
	if MobileButtonUI.ActiveButton == data then
		MobileButtonUI.ActiveButton = nil
	end
	local size = math.max(40, MobileButtonSettings.Size)
	if MobileButtonUI.Blur then
		MobileButtonUI.playTween(MobileButtonUI.Blur, MobileButtonUI.Anim.Smooth, { Size = 0 })
	end
	if MobileButtonUI.Overlay then
		MobileButtonUI.playTween(MobileButtonUI.Overlay, MobileButtonUI.Anim.Smooth, { BackgroundTransparency = 1 })
	end
	if data.Button and data.Button.Parent then
		MobileButtonUI.playTween(data.Button, MobileButtonUI.Anim.Smooth, { Position = data.OriginalPos or data.Button.Position,
			Size = UDim2.new(0, size, 0, size)
		})
	end
	-- Version guard so a fast close->reopen cannot hide the freshly opened panel.
	MobileButtonUI.PanelVersion = (MobileButtonUI.PanelVersion or 0) + 1
	local version = MobileButtonUI.PanelVersion
	local panel = MobileButtonUI.Panel
	if panel then
		MobileButtonUI.playTween(panel, MobileButtonUI.Anim.Fast, {
			Position = UDim2.new(0.5, -PANEL_W / 2, 0.5, -PANEL_H / 2 + 14),
			BackgroundTransparency = 1,
		})
		MobileButtonUI.playTween(MobileButtonUI.PanelScale, MobileButtonUI.Anim.Fast, { Scale = 0.94 })
		if MobileButtonUI.PanelStroke then
			MobileButtonUI.playTween(MobileButtonUI.PanelStroke, MobileButtonUI.Anim.Fast, { Transparency = 1 })
		end
		local layer = MobileButtonUI.PanelLayer
		if layer and layer:IsA("CanvasGroup") then
			MobileButtonUI.playTween(layer, MobileButtonUI.Anim.Smooth, { GroupTransparency = 1 })
		end
		task.delay(0.25, function()
			if version == MobileButtonUI.PanelVersion and not MobileButtonUI.ActiveButton and panel.Parent then
				panel.Visible = false
				if layer then
					layer.Visible = false
				end
			end
		end)
	end
	if MobileButtonUI.Overlay then
		task.delay(0.25, function()
			if not MobileButtonUI.ActiveButton and MobileButtonUI.Overlay then
				MobileButtonUI.Overlay.Visible = false
			end
		end)
	end
end
local function openMobileButtonSettings(data)
	if not data or data.SettingsOpen then
		return
	end
	if MobileButtonUI.ActiveButton and MobileButtonUI.ActiveButton ~= data then
		closeMobileButtonSettings(MobileButtonUI.ActiveButton)
	end
	data.SettingsOpen = true
	MobileButtonUI.ActiveButton = data
	if data.Detector then
		pcall(function()
			data.Detector.Enabled = false
		end)
	end
	if MobileButtonUI.Overlay then
		MobileButtonUI.Overlay.Visible = true
	end
	data.OriginalPos = data.Button.Position
	local size = math.max(40, MobileButtonSettings.Size)
	if MobileButtonUI.Blur then
		MobileButtonUI.playTween(MobileButtonUI.Blur, MobileButtonUI.Anim.Smooth, { Size = 20 })
	end
	if MobileButtonUI.Overlay then
		MobileButtonUI.playTween(MobileButtonUI.Overlay, MobileButtonUI.Anim.Smooth, { BackgroundTransparency = 0.5 })
	end
	local centerPos = UDim2.new(0.5, -size / 2, 0.5, -PANEL_H / 2 - size - 12)
	MobileButtonUI.playTween(data.Button, MobileButtonUI.Anim.Smooth, { Position = centerPos })
	MobileButtonUI.PanelVersion = (MobileButtonUI.PanelVersion or 0) + 1
	local panel = MobileButtonUI.Panel
	if panel then
		panel.Position = UDim2.new(0.5, -PANEL_W / 2, 0.5, -PANEL_H / 2 + 14)
		panel.BackgroundTransparency = 1
		panel.Visible = true
		if MobileButtonUI.PanelScale then
			MobileButtonUI.PanelScale.Scale = 0.94
		end
		if MobileButtonUI.PanelStroke then
			MobileButtonUI.PanelStroke.Transparency = 1
		end
		local layer = MobileButtonUI.PanelLayer
		if layer then
			layer.Visible = true
		end
		if layer and layer:IsA("CanvasGroup") then
			layer.GroupTransparency = 1
		end
		MobileButtonUI.playTween(panel, MobileButtonUI.Anim.Smooth, {
			Position = UDim2.new(0.5, -PANEL_W / 2, 0.5, -PANEL_H / 2),
			BackgroundTransparency = 0,
		})
		MobileButtonUI.playTween(MobileButtonUI.PanelScale, MobileButtonUI.Anim.Smooth, { Scale = 1 })
		if MobileButtonUI.PanelStroke then
			MobileButtonUI.playTween(MobileButtonUI.PanelStroke, MobileButtonUI.Anim.Smooth, { Transparency = 0.25 })
		end
		if layer and layer:IsA("CanvasGroup") then
			MobileButtonUI.playTween(layer, MobileButtonUI.Anim.Smooth, { GroupTransparency = 0 })
		end
	end
end
local function ensureMobileButtonGui()
	local gui = MobileButtonUI.Gui
	if gui and gui.Parent then
		return gui
	end
	local parent = safeGuiParent()
	if not parent then
		return nil
	end
	gui = Instance.new("ScreenGui")
	gui.Name = stealthName("mobile")
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UI_ORDER_BASE + 17
	-- Keep the secure-mode hook if the executor supplies one, but always end up
	-- with a real parent (protectGUI alone can leave the ScreenGui unparented).
	if _G.protectGUI then
		pcall(_G.protectGUI, gui)
	end
	if not gui.Parent then
		gui.Parent = parent
	end
	MobileButtonUI.Gui = gui
	local blur = Instance.new("BlurEffect")
	blur.Name = "Effect_" .. math.random(10000, 99999)
	blur.Size = 0
	blur.Parent = Lighting
	MobileButtonUI.Blur = blur
	local overlay = Instance.new("Frame")
	overlay.Name = "Overlay"
	overlay.Size = UDim2.new(1, 0, 1, 0)
	overlay.Position = UDim2.new(0, 0, 0, 0)
	overlay.BackgroundColor3 = c3rgb(0, 0, 0)
	overlay.BackgroundTransparency = 1
	overlay.BorderSizePixel = 0
	overlay.ZIndex = 400
	overlay.Active = true
	overlay.Visible = false
	overlay.Parent = gui
	MobileButtonUI.Overlay = overlay
	-- ===== SHARED SETTINGS PANEL (same card language as the main window) =====
	-- CanvasGroup fades every child (header, sliders, buttons) with one tween;
	-- a plain Frame is the fallback if the runtime does not have CanvasGroup.
	local panelLayer
	pcall(function()
		panelLayer = Instance.new("CanvasGroup")
	end)
	if not panelLayer then
		panelLayer = Instance.new("Frame")
	end
	panelLayer.Name = "PanelLayer"
	panelLayer.Size = UDim2.new(1, 0, 1, 0)
	panelLayer.BackgroundTransparency = 1
	panelLayer.BorderSizePixel = 0
	panelLayer.ZIndex = 500
	-- A CanvasGroup sinks input; keep it hidden until the modal is actually up
	-- so the on-screen buttons stay tappable/draggable at all other times.
	panelLayer.Visible = false
	if panelLayer:IsA("CanvasGroup") then
		panelLayer.GroupTransparency = 1
	end
	panelLayer.Parent = gui
	MobileButtonUI.PanelLayer = panelLayer
	local settingsPanel = Instance.new("Frame")
	settingsPanel.Name = "SettingsPanel"
	settingsPanel.Size = UDim2.new(0, PANEL_W, 0, PANEL_H)
	settingsPanel.Position = UDim2.new(0.5, -PANEL_W / 2, 0.5, -PANEL_H / 2)
	settingsPanel.BackgroundColor3 = Colors.Background
	settingsPanel.BorderSizePixel = 0
	settingsPanel.Active = true
	settingsPanel.ClipsDescendants = true
	settingsPanel.Visible = false
	settingsPanel.ZIndex = 500
	settingsPanel.Parent = panelLayer
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 14)
	panelCorner.Parent = settingsPanel
	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Colors.Border
	panelStroke.Thickness = 1
	panelStroke.Transparency = 0.25
	panelStroke.Parent = settingsPanel
	local panelScale = Instance.new("UIScale")
	panelScale.Scale = 1
	panelScale.Parent = settingsPanel
	MobileButtonUI.PanelStroke = panelStroke
	MobileButtonUI.PanelScale = panelScale
	pcall(function()
		local panelShadow = Instance.new("UIShadow")
		panelShadow.Name = "CardShadow"
		panelShadow.Color = Colors.Shadow
		panelShadow.Transparency = 0.45
		panelShadow.BlurRadius = UDim.new(0, 16)
		panelShadow.Offset = UDim2.new(0, 0, 0, 7)
		panelShadow.ShowBehindParent = true
		panelShadow.Parent = settingsPanel
	end)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = Colors.Surface
	header.BorderSizePixel = 0
	header.ZIndex = 501
	header.Parent = settingsPanel
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 14)
	headerCorner.Parent = header
	local headerBottom = Instance.new("Frame")
	headerBottom.Size = UDim2.new(1, 0, 0, 14)
	headerBottom.Position = UDim2.new(0, 0, 1, -14)
	headerBottom.BackgroundColor3 = Colors.Surface
	headerBottom.BorderSizePixel = 0
	headerBottom.ZIndex = 501
	headerBottom.Parent = header
	local iconBg = Instance.new("Frame")
	iconBg.Size = UDim2.new(0, 32, 0, 32)
	iconBg.Position = UDim2.new(0, 14, 0.5, -16)
	iconBg.BackgroundColor3 = Colors.Primary
	iconBg.BorderSizePixel = 0
	iconBg.ZIndex = 502
	iconBg.Parent = header
	local iconCorner = Instance.new("UICorner")
	iconCorner.CornerRadius = UDim.new(0, 8)
	iconCorner.Parent = iconBg
	local iconAsset = getIcon("settings")
	if iconAsset then
		local headerIcon = Instance.new("ImageLabel")
		headerIcon.Name = "Icon"
		headerIcon.Size = UDim2.new(0, 18, 0, 18)
		headerIcon.Position = UDim2.new(0.5, -9, 0.5, -9)
		headerIcon.BackgroundTransparency = 1
		headerIcon.Image = iconAsset
		headerIcon.ImageColor3 = Colors.Text
		headerIcon.Active = false
		headerIcon.ZIndex = 503
		headerIcon.Parent = iconBg
	else
		local iconText = Instance.new("TextLabel")
		iconText.Size = UDim2.new(1, 0, 1, 0)
		iconText.BackgroundTransparency = 1
		iconText.Text = "M"
		iconText.TextColor3 = Colors.Text
		iconText.TextSize = 15
		iconText.Font = Enum.Font.GothamBold
		iconText.ZIndex = 503
		iconText.Parent = iconBg
	end
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -104, 0, 22)
	title.Position = UDim2.new(0, 54, 0, 10)
	title.BackgroundTransparency = 1
	title.Text = "Mobile Buttons"
	title.TextColor3 = Colors.Text
	title.TextSize = 16
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 502
	title.Parent = header
	local subtitle = Instance.new("TextLabel")
	subtitle.Size = UDim2.new(1, -104, 0, 16)
	subtitle.Position = UDim2.new(0, 54, 0, 30)
	subtitle.BackgroundTransparency = 1
	subtitle.Text = "Tap toggles  ·  hold 0.5s for settings"
	subtitle.TextColor3 = Colors.TextMuted
	subtitle.TextSize = 10
	subtitle.Font = Enum.Font.Gotham
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.ZIndex = 502
	subtitle.Parent = header
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "Close"
	closeBtn.Size = UDim2.new(0, 32, 0, 32)
	closeBtn.Position = UDim2.new(1, -44, 0.5, -16)
	closeBtn.BackgroundColor3 = Colors.SurfaceLight
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Colors.Text
	closeBtn.TextSize = 14
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.ZIndex = 502
	closeBtn.AutoButtonColor = false
	closeBtn.Parent = header
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 8)
	closeCorner.Parent = closeBtn
	local closeStroke = Instance.new("UIStroke")
	closeStroke.Color = Colors.Border
	closeStroke.Thickness = 1
	closeStroke.Transparency = 0.3
	closeStroke.Parent = closeBtn
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.new(1, -32, 0, 208)
	content.Position = UDim2.new(0, 16, 0, 64)
	content.BackgroundTransparency = 1
	content.ZIndex = 501
	content.Parent = settingsPanel
	local function makeSectionLabel(text, y)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 0, 14)
		label.Position = UDim2.new(0, 0, 0, y)
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextColor3 = Colors.AccentSoft
		label.TextSize = 10
		label.Font = Enum.Font.GothamBold
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.ZIndex = 501
		label.Parent = content
	end
	-- Grouped section card: same surface/stroke/corner recipe as the main UI.
	local function makeSectionCard(y, height)
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, height)
		card.Position = UDim2.new(0, 0, 0, y)
		card.BackgroundColor3 = Colors.Surface
		card.BorderSizePixel = 0
		card.ZIndex = 501
		card.Parent = content
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = card
		local stroke = Instance.new("UIStroke")
		stroke.Color = Colors.Border
		stroke.Thickness = 1
		stroke.Transparency = 0.4
		stroke.Parent = card
		return card
	end
	local function makeSlider(parent, y, labelText, minVal, maxVal, isSize, get, set)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -100, 0, 18)
		label.Position = UDim2.new(0, 12, 0, y)
		label.BackgroundTransparency = 1
		label.Text = labelText
		label.TextColor3 = Colors.Text
		label.TextSize = 12
		label.Font = Enum.Font.GothamMedium
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.ZIndex = 502
		label.Parent = parent
		local valueBox = Instance.new("TextBox")
		valueBox.Size = UDim2.new(0, 62, 0, 26)
		valueBox.Position = UDim2.new(1, -74, 0, y - 4)
		valueBox.BackgroundColor3 = Colors.Background
		valueBox.BorderSizePixel = 0
		valueBox.TextColor3 = Colors.Text
		valueBox.TextSize = 12
		valueBox.Font = Enum.Font.GothamMedium
		valueBox.ZIndex = 503
		valueBox.Parent = parent
		local valueCorner = Instance.new("UICorner")
		valueCorner.CornerRadius = UDim.new(0, 6)
		valueCorner.Parent = valueBox
		local valueStroke = Instance.new("UIStroke")
		valueStroke.Color = Colors.Border
		valueStroke.Thickness = 1
		valueStroke.Parent = valueBox
		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, -24, 0, 8)
		track.Position = UDim2.new(0, 12, 0, y + 26)
		track.BackgroundColor3 = Colors.SurfaceLight
		track.BorderSizePixel = 0
		track.Active = true
		track.ZIndex = 502
		track.Parent = parent
		local trackCorner = Instance.new("UICorner")
		trackCorner.CornerRadius = UDim.new(1, 0)
		trackCorner.Parent = track
		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0, 0, 1, 0)
		fill.BackgroundColor3 = Colors.Primary
		fill.BorderSizePixel = 0
		fill.Active = false
		fill.ZIndex = 502
		fill.Parent = track
		local fillCorner = Instance.new("UICorner")
		fillCorner.CornerRadius = UDim.new(1, 0)
		fillCorner.Parent = fill
		local fillGradient = Instance.new("UIGradient")
		fillGradient.Color = ColorSequence.new(Colors.Border, Colors.Primary)
		fillGradient.Parent = fill
		local knob = Instance.new("Frame")
		knob.Size = UDim2.new(0, 16, 0, 16)
		knob.Position = UDim2.new(0, -8, 0.5, -8)
		knob.BackgroundColor3 = Colors.Text
		knob.BorderSizePixel = 0
		knob.Active = false
		knob.ZIndex = 503
		knob.Parent = track
		local knobCorner = Instance.new("UICorner")
		knobCorner.CornerRadius = UDim.new(1, 0)
		knobCorner.Parent = knob
		local knobStroke = Instance.new("UIStroke")
		knobStroke.Color = Colors.Primary
		knobStroke.Thickness = 1.5
		knobStroke.Parent = knob
		local sliderConn = nil
		local draggingSlider = false
		local focused = false
		local function refresh()
			local current = math.clamp(get(), minVal, maxVal)
			local ratio = (current - minVal) / (maxVal - minVal)
			fill.Size = UDim2.new(ratio, 0, 1, 0)
			knob.Position = UDim2.new(ratio, -8, 0.5, -8)
			if not focused then
				valueBox.Text = isSize and tostring(math.floor(current)) or string.format("%.2f", current)
			end
		end
		local function applyFromX(x)
			local width = track.AbsoluteSize.X
			if width <= 0 then
				return
			end
			local ratio = math.clamp((x - track.AbsolutePosition.X) / width, 0, 1)
			local raw = minVal + (maxVal - minVal) * ratio
			set(isSize and math.floor(raw) or math.floor(raw * 100) / 100)
			refresh()
		end
		local function finishSlider()
			if not draggingSlider then
				return
			end
			draggingSlider = false
			if sliderConn then
				sliderConn:Disconnect()
				for i, conn in ipairs(MobileButtonUI.ExtraConnections) do
					if conn == sliderConn then
						table.remove(MobileButtonUI.ExtraConnections, i)
						break
					end
				end
				sliderConn = nil
			end
		end
		bindUIConnection(track.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			draggingSlider = true
			applyFromX(input.Position.X)
			if sliderConn then
				sliderConn:Disconnect()
			end
			sliderConn = bindUIConnection(UserInputService.InputChanged:Connect(function(changed)
				if draggingSlider and (changed == input or changed.UserInputType == Enum.UserInputType.MouseMovement) then
					applyFromX(changed.Position.X)
				end
			end))
		end))
		bindUIConnection(track.InputChanged:Connect(function(input)
			if draggingSlider and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
				applyFromX(input.Position.X)
			end
		end))
		bindUIConnection(track.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				finishSlider()
			end
		end))
		bindUIConnection(valueBox.Focused:Connect(function()
			focused = true
			MobileButtonUI.playTween(valueStroke, MobileButtonUI.Anim.Fast, { Color = Colors.Primary })
		end))
		bindUIConnection(valueBox.FocusLost:Connect(function()
			focused = false
			MobileButtonUI.playTween(valueStroke, MobileButtonUI.Anim.Fast, { Color = Colors.Border })
			local val = tonumber(valueBox.Text)
			if val and val >= minVal and val <= maxVal then
				set(isSize and math.floor(val) or val)
			end
			refresh()
		end))
		refresh()
	end
	makeSectionLabel("APPEARANCE", 0)
	local appearanceCard = makeSectionCard(16, 128)
	makeSlider(appearanceCard, 10, "Transparency", 0, 1, false, function()
		return MobileButtonSettings.Transparency
	end, function(v)
		MobileButtonSettings.Transparency = v
		applyMobileButtonAppearance()
	end)
	makeSlider(appearanceCard, 70, "Button Size", 40, 100, true, function()
		return MobileButtonSettings.Size
	end, function(v)
		MobileButtonSettings.Size = v
		applyMobileButtonAppearance()
	end)
	makeSectionLabel("LAYOUT", 150)
	local layoutCard = makeSectionCard(166, 42)
	local resetBtn = Instance.new("TextButton")
	resetBtn.Name = "ResetLayout"
	resetBtn.Size = UDim2.new(1, -12, 0, 32)
	resetBtn.Position = UDim2.new(0, 6, 0, 5)
	resetBtn.BackgroundColor3 = Colors.Background
	resetBtn.BorderSizePixel = 0
	resetBtn.Text = "Reset Layout"
	resetBtn.TextColor3 = Colors.Text
	resetBtn.TextSize = 12
	resetBtn.Font = Enum.Font.GothamMedium
	resetBtn.ZIndex = 502
	resetBtn.AutoButtonColor = false
	resetBtn.Parent = layoutCard
	local resetCorner = Instance.new("UICorner")
	resetCorner.CornerRadius = UDim.new(0, 8)
	resetCorner.Parent = resetBtn
	local resetStroke = Instance.new("UIStroke")
	resetStroke.Color = Colors.Border
	resetStroke.Thickness = 1
	resetStroke.Parent = resetBtn
	local function doClose()
		closeMobileButtonSettings(MobileButtonUI.ActiveButton)
	end
	local function doReset()
		resetMobileButtonLayout()
		doClose()
	end
	bindUIConnection(resetBtn.Activated:Connect(doReset))
	bindUIConnection(resetBtn.MouseButton1Click:Connect(doReset))
	bindUIConnection(resetBtn.TouchTap:Connect(doReset))
	bindUIConnection(closeBtn.Activated:Connect(doClose))
	bindUIConnection(closeBtn.MouseButton1Click:Connect(doClose))
	bindUIConnection(closeBtn.TouchTap:Connect(doClose))
	local applyBtn = Instance.new("TextButton")
	applyBtn.Name = "ApplyClose"
	applyBtn.Size = UDim2.new(1, -32, 0, 42)
	applyBtn.Position = UDim2.new(0, 16, 1, -58)
	applyBtn.BackgroundColor3 = Colors.Primary
	applyBtn.BorderSizePixel = 0
	applyBtn.Text = "Apply & Close"
	applyBtn.TextColor3 = Colors.Text
	applyBtn.TextSize = 13
	applyBtn.Font = Enum.Font.GothamMedium
	applyBtn.ZIndex = 502
	applyBtn.AutoButtonColor = false
	applyBtn.Parent = settingsPanel
	local applyCorner = Instance.new("UICorner")
	applyCorner.CornerRadius = UDim.new(0, 8)
	applyCorner.Parent = applyBtn
	local applyStroke = Instance.new("UIStroke")
	applyStroke.Color = Colors.AccentSoft
	applyStroke.Thickness = 1
	applyStroke.Transparency = 0.4
	applyStroke.Parent = applyBtn
	bindUIConnection(overlay.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			doClose()
		end
	end))
	bindUIConnection(applyBtn.Activated:Connect(doClose))
	bindUIConnection(applyBtn.MouseButton1Click:Connect(doClose))
	bindUIConnection(applyBtn.TouchTap:Connect(doClose))
	local function applyHover(button, normal, hover)
		bindUIConnection(button.MouseEnter:Connect(function()
			MobileButtonUI.playTween(button, MobileButtonUI.Anim.Fast, { BackgroundColor3 = hover })
		end))
		bindUIConnection(button.MouseLeave:Connect(function()
			MobileButtonUI.playTween(button, MobileButtonUI.Anim.Fast, { BackgroundColor3 = normal })
		end))
	end
	applyHover(applyBtn, Colors.Primary, Colors.PrimaryDark)
	applyHover(resetBtn, Colors.Background, Colors.SurfaceLight)
	applyHover(closeBtn, Colors.SurfaceLight, Colors.Background)
	MobileButtonUI.Panel = settingsPanel
	return gui
end
local function positionMoved(a, b)
	if not a or not b then
		return false
	end
	return math.abs(a.X.Offset - b.X.Offset) > 2 or math.abs(a.Y.Offset - b.Y.Offset) > 2
		or math.abs(a.X.Scale - b.X.Scale) > 0.002 or math.abs(a.Y.Scale - b.Y.Scale) > 0.002
end
local function createMobileButton(name, toggleKey, getStateFunc, iconKey)
	-- Reuse the existing button instead of tearing down and rebuilding the UI.
	if MobileButtons[name] then
		return MobileButtons[name]
	end
	local gui = ensureMobileButtonGui()
	if not gui then
		return nil
	end
	local btnSize = math.max(40, MobileButtonSettings.Size)
	-- A TextButton gives us Activated/MouseButton1Click on both touch and mouse.
	local button = Instance.new("TextButton")
	button.Name = "MobileButton"
	button.Size = UDim2.new(0, btnSize, 0, btnSize)
	local cell, cols, rows = getGridMetrics()
	local slot = 0
	while slot < rows * cols do
		local pos = getGridPosition(slot)
		local taken = false
		for _, other in pairs(MobileButtons) do
			local otherButton = other.Button
			if otherButton and otherButton.Parent then
				local px = pos.X.Offset
				local py = pos.Y.Offset
				local ox = otherButton.Position.X.Offset + otherButton.Position.X.Scale * gui.AbsoluteSize.X
				local oy = otherButton.Position.Y.Offset + otherButton.Position.Y.Scale * gui.AbsoluteSize.Y
				if math.abs(ox - px) < cell and math.abs(oy - py) < cell then
					taken = true
					break
				end
			end
		end
		if not taken then
			button.Position = pos
			break
		end
		slot = slot + 1
	end
	if slot >= rows * cols then
		button.Position = UDim2.new(0, GRID_MARGIN, 0.5, -btnSize / 2)
	end
	button.BackgroundColor3 = Colors.Surface
	button.BackgroundTransparency = MobileButtonSettings.Transparency
	button.BorderSizePixel = 0
	button.Text = ""
	button.AutoButtonColor = false
	button.ZIndex = 100
	button.Active = true
	button.Selectable = false
	pcall(function()
		button.Interactable = true
	end)
	pcall(function()
		button.Draggable = false
	end)
	button.Parent = gui
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 12)
	buttonCorner.Parent = button
	local buttonStroke = Instance.new("UIStroke")
	buttonStroke.Color = Colors.Border
	buttonStroke.Thickness = 1.25
	buttonStroke.Transparency = 0.55
	buttonStroke.Parent = button
	-- Soft card shadow on current clients; an accent glow stroke is the fallback.
	local cardShadow = nil
	local glowStroke = nil
	pcall(function()
		cardShadow = Instance.new("UIShadow")
		cardShadow.Name = "CardShadow"
		cardShadow.Color = Colors.Shadow
		cardShadow.Transparency = 0.45 + MobileButtonSettings.Transparency * 0.4
		cardShadow.BlurRadius = UDim.new(0, 7)
		cardShadow.Offset = UDim2.new(0, 0, 0, 3)
		cardShadow.ShowBehindParent = true
		cardShadow.Parent = button
	end)
	if not cardShadow or not cardShadow.Parent then
		cardShadow = nil
		pcall(function()
			glowStroke = Instance.new("UIStroke")
			glowStroke.Name = "CardGlow"
			glowStroke.Color = Colors.Primary
			glowStroke.Thickness = 3
			glowStroke.Transparency = 0.7
			glowStroke.Parent = button
		end)
	end
	-- UIScale drives press/lift animations: settings changes never invalidate
	-- the cached tweens, and drags only move Position.
	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = button
	-- Same Lucide-style asset the window uses for elements, tinted to the theme.
	local iconAsset = getIcon(iconKey or "key")
	if iconAsset then
		local cardIcon = Instance.new("ImageLabel")
		cardIcon.Name = "Icon"
		cardIcon.Size = UDim2.new(0, 16, 0, 16)
		cardIcon.Position = UDim2.new(0.5, -8, 0, 5)
		cardIcon.BackgroundTransparency = 1
		cardIcon.Image = iconAsset
		cardIcon.ImageColor3 = Colors.AccentSoft
		cardIcon.Active = false
		cardIcon.ZIndex = 101
		cardIcon.Parent = button
	end
	local buttonLabel = Instance.new("TextLabel")
	buttonLabel.Name = "Label"
	buttonLabel.Size = UDim2.new(1, -8, 0, 18)
	buttonLabel.Position = UDim2.new(0, 4, 0.38, 0)
	buttonLabel.BackgroundTransparency = 1
	buttonLabel.Active = false
	buttonLabel.Text = MobileButtonUI.Labels[name] or string.upper(string.sub(name, 1, 4))
	buttonLabel.TextColor3 = Colors.Text
	buttonLabel.TextSize = 12
	buttonLabel.Font = Enum.Font.GothamBold
	buttonLabel.TextScaled = true
	buttonLabel.ZIndex = 101
	buttonLabel.Parent = button
	local stateBar = Instance.new("Frame")
	stateBar.Name = "StateBar"
	stateBar.Size = UDim2.new(0.6, 0, 0, 3)
	stateBar.Position = UDim2.new(0.2, 0, 0.7, 0)
	stateBar.BackgroundColor3 = Colors.Border
	stateBar.BorderSizePixel = 0
	stateBar.Active = false
	stateBar.ZIndex = 101
	stateBar.Parent = button
	local stateBarCorner = Instance.new("UICorner")
	stateBarCorner.CornerRadius = UDim.new(1, 0)
	stateBarCorner.Parent = stateBar
	local stateText = Instance.new("TextLabel")
	stateText.Name = "StateText"
	stateText.Size = UDim2.new(1, 0, 0, 14)
	stateText.Position = UDim2.new(0, 0, 0.76, 0)
	stateText.BackgroundTransparency = 1
	stateText.Active = false
	stateText.Text = "OFF"
	stateText.TextColor3 = Colors.TextMuted
	stateText.TextSize = 9
	stateText.Font = Enum.Font.GothamMedium
	stateText.ZIndex = 101
	stateText.Parent = button
	-- Reused flash overlay and tweens: no GUI or tween allocation per frame.
	local flash = Instance.new("Frame")
	flash.Name = "AccentFlash"
	flash.Size = UDim2.new(1, 0, 1, 0)
	flash.BackgroundColor3 = Colors.Primary
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Active = false
	flash.ZIndex = 102
	flash.Parent = button
	local flashCorner = Instance.new("UICorner")
	flashCorner.CornerRadius = UDim.new(0, 12)
	flashCorner.Parent = flash
	local dragging = false
	local dragInput, dragStart, startPos, holdStart
	local isHolding = false
	local releaseHandled = false
	local hasMoved = false
	local detector = nil
	local useDetector = false
	if dragDetectorSupported then
		pcall(function()
			detector = Instance.new("UIDragDetector")
			detector.Name = "DragDetector"
			detector.DragStyle = Enum.UIDragDetectorDragStyle.TranslatePlane
			detector.ResponseStyle = Enum.UIDragDetectorResponseStyle.Offset
			detector.Enabled = true
			detector.BoundingUI = gui
			detector.Parent = button
			useDetector = true
		end)
		if not useDetector then
			pcall(function()
				if detector then
					detector:Destroy()
				end
			end)
			detector = nil
		end
	end
	local buttonConnections = {}
	local activeInputStateConn, lastIndicatorState
	local data = { Name = name, Button = button, Detector = detector, Shadow = cardShadow, Connections = buttonConnections, SettingsOpen = false, OriginalPos = button.Position }
	local anim = {}
	pcall(function()
		anim = {
			Press = TweenService:Create(cardScale, MobileButtonUI.Anim.Press, { Scale = 0.94 }),
			Release = TweenService:Create(cardScale, MobileButtonUI.Anim.Fast, { Scale = 1 }),
			Lift = TweenService:Create(cardScale, MobileButtonUI.Anim.Fast, { Scale = 1.04 }),
			FlashIn = TweenService:Create(flash, MobileButtonUI.Anim.Press, { BackgroundTransparency = 0.4 }),
			FlashOut = TweenService:Create(flash, MobileButtonUI.Anim.Smooth, { BackgroundTransparency = 1 }),
			LiftStroke = TweenService:Create(buttonStroke, MobileButtonUI.Anim.Fast, { Transparency = 0.1, Thickness = 1.75 }),
			SettleOn = TweenService:Create(buttonStroke, MobileButtonUI.Anim.Fast, { Transparency = 0.2, Thickness = 1.25 }),
			SettleOff = TweenService:Create(buttonStroke, MobileButtonUI.Anim.Fast, { Transparency = 0.55, Thickness = 1.25 }),
		}
	end)
	data.Anim = anim
	local function bindConnection(conn)
		buttonConnections[#buttonConnections + 1] = conn
		return conn
	end
	local function disconnectActiveInputStateConn()
		if activeInputStateConn then
			pcall(function()
				activeInputStateConn:Disconnect()
			end)
			activeInputStateConn = nil
			data.InputStateConn = nil
		end
	end
	local function setShadowLift(lifted)
		if cardShadow and cardShadow.Parent then
			pcall(function()
				cardShadow.Transparency = (0.45 + MobileButtonSettings.Transparency * 0.4) - (lifted and 0.15 or 0)
				cardShadow.BlurRadius = UDim.new(0, lifted and 11 or 7)
				cardShadow.Offset = UDim2.new(0, 0, 0, lifted and 6 or 3)
			end)
		elseif glowStroke and glowStroke.Parent then
			pcall(function()
				glowStroke.Transparency = lifted and 0.35 or 0.7
				glowStroke.Color = lifted and Colors.AccentSoft or Colors.Primary
			end)
		end
	end
	local function liftCard()
		MobileButtonUI.playCached(anim.Lift, { anim.Press, anim.Release })
		MobileButtonUI.playCached(anim.LiftStroke, { anim.SettleOn, anim.SettleOff })
		setShadowLift(true)
	end
	local function settleCard()
		MobileButtonUI.playCached(anim.Release, { anim.Press, anim.Lift })
		MobileButtonUI.playCached((lastIndicatorState and anim.SettleOn or anim.SettleOff), { anim.LiftStroke })
		setShadowLift(false)
	end
	if useDetector and detector then
		-- UIDragDetector moves the card itself; mirror the same lift/settle
		-- feedback the manual drag path uses. Both signals are torn down with
		-- the button via bindConnection.
		bindConnection(detector.DragStart:Connect(liftCard))
		bindConnection(detector.DragEnd:Connect(settleCard))
	end
	local function updateStateIndicator(force)
		local state = getStateFunc and getStateFunc() or false
		if not force and state == lastIndicatorState then
			return
		end
		local changed = lastIndicatorState ~= nil and state ~= lastIndicatorState
		lastIndicatorState = state
		local indicatorColor = state and Colors.Primary or Colors.Border
		local bgColor = state and Colors.SurfaceLight or Colors.Surface
		if force then
			button.BackgroundColor3 = bgColor
			buttonStroke.Color = indicatorColor
			stateBar.BackgroundColor3 = indicatorColor
		else
			MobileButtonUI.playTween(button, MobileButtonUI.Anim.Fast, { BackgroundColor3 = bgColor })
			MobileButtonUI.playTween(buttonStroke, MobileButtonUI.Anim.Fast, { Color = indicatorColor })
			MobileButtonUI.playTween(stateBar, MobileButtonUI.Anim.Fast, { BackgroundColor3 = indicatorColor })
		end
		stateText.Text = state and "ON" or "OFF"
		stateText.TextColor3 = state and Colors.AccentSoft or Colors.TextMuted
		if changed then
			data.FlashVersion = (data.FlashVersion or 0) + 1
			local version = data.FlashVersion
			MobileButtonUI.playCached(anim.FlashIn, { anim.FlashOut })
			task.delay(0.12, function()
				if version == data.FlashVersion and button.Parent then
					MobileButtonUI.playCached(anim.FlashOut, { anim.FlashIn })
				end
			end)
		end
	end
	local function updateDrag(input)
		-- Only start moving after the threshold so a tap with slight finger
		-- jitter stays a tap and never shifts the button.
		if not dragging or not startPos or useDetector or not hasMoved then
			return
		end
		local delta = input.Position - dragStart
		button.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
	local function handleRelease()
		if not isHolding or releaseHandled then
			return
		end
		releaseHandled = true
		isHolding = false
		dragging = false
		disconnectActiveInputStateConn()
		settleCard()
		local heldDuration = holdStart and time() - holdStart or 1
		local dragged = hasMoved or positionMoved(startPos, button.Position)
		if dragged or data.SettingsOpen or heldDuration >= TAP_TIMEOUT then
			return
		end
		local toggle = _G.KatchiToggleElements and _G.KatchiToggleElements[toggleKey]
		if toggle and toggle.Set then
			local currentState = getStateFunc and getStateFunc() or false
			pcall(function()
				toggle:Set(not currentState)
			end)
		end
		task.delay(0.1, updateStateIndicator)
	end
	bindConnection(button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if data.SettingsOpen then
			return
		end
		releaseHandled = false
		hasMoved = false
		dragging = true
		isHolding = true
		dragStart = input.Position
		startPos = button.Position
		holdStart = time()
		MobileButtonUI.playCached(anim.Press, { anim.Release, anim.Lift })
		task.spawn(function()
			while isHolding and not hasMoved and time() - holdStart < TAP_TIMEOUT do
				task.wait(0.02)
			end
			if isHolding and not hasMoved and not data.SettingsOpen and time() - holdStart >= TAP_TIMEOUT then
				releaseHandled = true
				isHolding = false
				dragging = false
				disconnectActiveInputStateConn()
				MobileButtonUI.playCached(anim.Release, { anim.Press, anim.Lift })
				MobileButtonUI.playCached(anim.LiftStroke, { anim.SettleOn, anim.SettleOff })
				task.delay(0.08, function()
					if button.Parent then
						MobileButtonUI.playCached((lastIndicatorState and anim.SettleOn or anim.SettleOff), { anim.LiftStroke })
					end
				end)
				openMobileButtonSettings(data)
			end
		end)
		disconnectActiveInputStateConn()
		activeInputStateConn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				handleRelease()
			end
		end)
		data.InputStateConn = activeInputStateConn
	end))
	local function trackDrag(input)
		if not isHolding or releaseHandled or not dragStart then
			return
		end
		if (input.Position - dragStart).Magnitude >= DRAG_THRESHOLD then
			if not hasMoved then
				hasMoved = true
				liftCard()
			end
		end
		updateDrag(input)
	end
	bindConnection(button.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement then
			dragInput = input
			trackDrag(input)
		end
	end))
	bindConnection(UserInputService.InputChanged:Connect(function(input)
		if input == dragInput then
			trackDrag(input)
		end
	end))
	bindConnection(button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			handleRelease()
		end
	end))
	bindConnection(button.Activated:Connect(function()
		if isHolding and not releaseHandled then
			handleRelease()
		end
	end))
	bindConnection(button.MouseButton1Click:Connect(function()
		if isHolding and not releaseHandled then
			handleRelease()
		end
	end))
	data.StateLoopThread = task.spawn(function()
		while button.Parent do
			updateStateIndicator()
			task.wait(0.5)
		end
	end)
	updateStateIndicator(true)
	MobileButtons[name] = data
	return data
end
local function destroyMobileButton(name)
	local data = MobileButtons[name]
	if not data then
		return
	end
	if data.SettingsOpen then
		closeMobileButtonSettings(data)
	end
	pcall(function()
		if data.StateLoopThread then
			task.cancel(data.StateLoopThread)
		end
	end)
	pcall(function()
		if data.InputStateConn then
			data.InputStateConn:Disconnect()
		end
	end)
	disconnectConnections(data.Connections)
	pcall(function()
		if data.Anim then
			for _, tween in pairs(data.Anim) do
				tween:Cancel()
			end
		end
	end)
	pcall(function()
		if data.Button then
			data.Button:Destroy()
		end
	end)
	data.Detector = nil
	data.Shadow = nil
	data.Anim = nil
	MobileButtons[name] = nil
	if not next(MobileButtons) then
		pcall(function()
			if MobileButtonUI.Gui then
				MobileButtonUI.Gui:Destroy()
			end
			if MobileButtonUI.Blur then
				MobileButtonUI.Blur:Destroy()
			end
		end)
		disconnectConnections(MobileButtonUI.ExtraConnections)
		MobileButtonUI.Gui = nil
		MobileButtonUI.Blur = nil
		MobileButtonUI.Panel = nil
		MobileButtonUI.PanelLayer = nil
		MobileButtonUI.PanelScale = nil
		MobileButtonUI.PanelStroke = nil
		MobileButtonUI.Overlay = nil
		MobileButtonUI.ActiveButton = nil
	end
end
-- Button UI settings: grouped by purpose, no repeated per-button settings
-- panels, and no duplicated "Button UI" wording in every toggle name.
local function addMobileButtonToggle(name, toggleKey, flag, iconKey, getStateFunc)
	local toggle = Tabs.Misc:CreateToggle({ icon = getIcon(iconKey or "key"),
		name = name,
		description = "Mobile button for " .. name,
		value = false,
		flag = flag,
		callback = function(v)
			if v then
				createMobileButton(name, toggleKey, getStateFunc, iconKey)
			else
				destroyMobileButton(name)
			end
		end,
	})
	_G.KatchiToggleElements = _G.KatchiToggleElements or {}
	_G.KatchiToggleElements[flag] = toggle
	return toggle
end
Tabs.Misc:CreateSection({ icon = getIcon("key"), name = "Mobile Buttons" })
Tabs.Misc:CreateText({ icon = getIcon("info"), text = "Mobile buttons: tap to toggle a feature, hold 0.5s for settings, drag from anywhere to reposition. One shared settings panel (transparency, size, Reset Layout, close). Buttons survive respawn." })
Tabs.Misc:CreateSection({ icon = getIcon("combat"), name = "Mobile Buttons - Combat" })
addMobileButtonToggle("Head Hit", "HeadHit", "ButtonUI_HeadHit", "key", function()
	return HeadHitEnabled
end)
addMobileButtonToggle("Auto Jump", "AutoJump", "ButtonUI_AutoJump", "key", function()
	return game:GetService("Players").LocalPlayer:GetAttribute("AutoJumpEnabled") or false
end)
addMobileButtonToggle("Hitbox Expander", "HitboxExpander", "ButtonUI_HitboxExpander", "key", function()
	return hitboxEnabled
end)
addMobileButtonToggle("Shove Hitbox", "ShoveHitbox", "ButtonUI_ShoveHitbox", "key", function()
	return ShoveHitboxExpanderEnabled
end)
addMobileButtonToggle("Auto Parry Sapper", "AutoParrySapper", "ButtonUI_AutoParrySapper", "classes", function()
	return AutoParrySapperMeleeEnabled
end)
addMobileButtonToggle("Kill Aura", "KillAura", "ButtonUI_KillAura", "key", function()
	return KillAuraEnabled
end)
addMobileButtonToggle("Reach", "Reach", "ButtonUI_Reach", "key", function()
	return KillAura_HitboxExpanderEnabled
end)
addMobileButtonToggle("Auto Equip Melee", "AutoEquipMelee", "ButtonUI_AutoEquipMelee", "key", function()
	return KillAura_AutoEquipMelee
end)
addMobileButtonToggle("Bayonet Kill Aura", "BayonetKillAura", "ButtonUI_BayonetKillAura", "key", function()
	return KillAura_EnableBayonet
end)
addMobileButtonToggle("Auto Look", "AutoLook", "ButtonUI_AutoLook", "key", function()
	return KillAuraAutoLook
end)
addMobileButtonToggle("Shove Aura", "ShoveAura", "ButtonUI_ShoveAura", "key", function()
	return ShoveAuraEnabled
end)
Tabs.Misc:CreateSection({ icon = getIcon("move"), name = "Mobile Buttons - Movement" })
addMobileButtonToggle("Apply WalkSpeed", "ApplyWalkSpeed", "ButtonUI_ApplyWalkSpeed", "anims", function()
	return walkLoopEnabled
end)
addMobileButtonToggle("Fly", "Fly", "ButtonUI_Fly", "ghost", function()
	return FlyEnabled
end)
addMobileButtonToggle("Noclip", "NoclipBypass", "ButtonUI_Noclip", "key", function()
	return _G.KatchiNoclipEnabled or false
end)
Tabs.Misc:CreateSection({ icon = getIcon("settings"), name = "Mobile Buttons - Utility" })
addMobileButtonToggle("Auto Remove Horses", "AutoRemoveHorses", "ButtonUI_AutoRemoveHorses", "key", function()
	return AutoRemoveHorsesEnabled
end)
addMobileButtonToggle("No Fall Damage", "NoFallDamage", "ButtonUI_NoFallDamage", "key", function()
	return noFallDamageEnabled
end)
-- end of Keybinds Tab
task.wait(0.1)
-- Delay to prevent lag
-- // Feedback Tab
local FeedbackSection = Tabs.Home;
Tabs.Home:CreateText({ icon = getIcon("send"), text = "Why Feedback Matters\n\nYour feedback helps us improve the interface.\nPlease be as clear and detailed as possible when submitting suggestions, bug reports, or general thoughts. All feedback will be reviewed by the developer." })
local webhookUrl = ""
local feedbackText = ""
Tabs.Home:CreateInput({ icon = getIcon("link"),
	name = "Feedback Message",
	description = "Enter your suggestions or issues here",
	value = "",
	placeholder = "Write your feedback...",
	flag = "FeedbackMessage",
	callback = function(value)
		feedbackText = value
	end,
})
Tabs.Home:CreateButton({ icon = getIcon("send"),
	name = "Submit Feedback",
	callback = function()
		if webhookUrl == "" then
			Window:Notify({
				title = "Info",
				content = "Feedback is unavailable.",
				duration = 2,
				icon = getIcon("send"),
			})
			return
		end
		if feedbackText == "" then
			Window:Notify({
	title = "Error",
	content = "Feedback cannot be empty.",
	duration = 2,
	icon = getIcon("send"),
})
			return
		end
		local gameInfo = { Name = "Unknown Game" }
		pcall(function()
			gameInfo = MarketplaceService:GetProductInfo(game.PlaceId)
		end)
		local gameName = gameInfo and gameInfo.Name or "Unknown Game"
		local jobId = game.JobId ~= "" and game.JobId or "N/A"
		local region = LocalPlayer.LocaleId ~= "" and LocalPlayer.LocaleId or "Unknown"
		local timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ")
		local accountAge = LocalPlayer.AccountAge
		local ageString = if accountAge < 365 then strFormat("%dm", mathFloor(accountAge / 30)) else strFormat("%dy %dm", mathFloor(accountAge / 365), mathFloor(accountAge % 365 / 30))
		local lower = feedbackText:lower()
		local _sc5_s1 = lower:find("bug", 1, true) or lower:find("broken", 1, true)
		local _sc5_s2 = _sc5_s1 or lower:find("fix", 1, true)
		local _sc5_s3 = _sc5_s2 or lower:find("crash", 1, true)
		local _sc4 = (_sc5_s3 or lower:find("error", 1, true)) and 16724016
		if not _sc4 then
			local _sc6_s1 = lower:find("love", 1, true) or lower:find("great", 1, true)
			local _sc6_s2 = _sc6_s1 or lower:find("amazing", 1, true)
			local _sc6_s3 = _sc6_s2 or lower:find("good", 1, true)
			_sc4 = (_sc6_s3 or lower:find("clean", 1, true)) and 5763719
		end
		local color = _sc4 or 5793266
		local data = { username = "Feedback",
			embeds = { 
				{ title = #feedbackText < 10 and "New Feedback Received" or "New Feedback Received",
					description = strFormat("**Feedback Message:**\n```\n%s\n```", feedbackText:sub(1, 2000)),
					color = color,
					thumbnail = { 
						url =
							"https://api.newstargeted.com/roblox/users/v1/avatar-headshot?userid="
							.. LocalPlayer.UserId
							.. "&size=150x150&format=Png&isCircular=false"
					},
					
					fields = { 
						{ name = "User Info",
							value = strFormat("**Display Name:** %s\n**Username:** %s\n**Account Age:** %s", LocalPlayer.DisplayName, LocalPlayer.Name, ageString),
							inline = true
						},
						
						{ name = "Technical",
							value = strFormat("**Region:** %s\n**Length:** %d chars", region, #feedbackText),
							inline = true
						},
						
						{ name = "Game Info",
							value = strFormat("**Game:** %s\n**Place ID:** %d\n**Server ID:** %s", gameName, game.PlaceId, jobId),
							inline = false
						}
					},
					 footer = { text = "Feedback \u{2022} " .. os.date("%Y-%m-%d %H:%M:%S UTC") },
					timestamp = timestamp
				}
			}
		}
		local request = syn and syn.request or http and http.request or request
		if request then
			local success, err = pcall(function()
				request({ Url = webhookUrl, Method = "POST", Headers = { ["Content-Type"] = "application/json" },
					Body = HttpService:JSONEncode(data)
				})
			end)
			if success then
				Window:Notify({
	title = "Success",
	content = "Your feedback has been submitted successfully!",
	duration = 3,
	icon = getIcon("send"),
})
				feedbackText = ""
			else
				Window:Notify({
	title = "Error",
	content = "Failed to send feedback: " .. tostring(err),
	duration = 5,
	icon = getIcon("send"),
})
			end
		else
			Window:Notify({
	title = "Error",
	content = "Your exploit does not support HTTP requests.",
	duration = 3,
	icon = getIcon("info"),
})
		end
	end,
})
-- end of Feedback Tab
-- silent
-- ------------------------------------------------------------
-- ------------------------------------------------------------
-- ===== PRE-INITIALIZE GLOBAL ZOMBIE TYPE VARIABLES =====
SilentAimZombieTypes = { "Bomber", "Cuirassier", "Runner", "Zapper", "Igniter", "Shambler" }
SilentAimSelectedTypes = {}
SilentAimEnabledTypes = {}
local _ipArr45 = SilentAimZombieTypes
for _ipI45 = 1, #SilentAimZombieTypes do
	SilentAimEnabledTypes[_ipArr45[_ipI45]] = false
end
ShootTypeList = { "Bomber", "Cuirassier", "Runner", "Zapper", "Igniter", "Shambler" }
SelectedShootTypes = {}
EnabledShootTypes = {}
local _ipArr46 = ShootTypeList
for _ipI46 = 1, #ShootTypeList do
	EnabledShootTypes[_ipArr46[_ipI46]] = false
end
task.defer(function()
	do
		-- // Auto Gun Aim Section
		local LocalPlayer = Players.LocalPlayer
		-- === CONFIG (core timings) ===
		local MAX_TARGET_RANGE = 200
		local CHECK_INTERVAL = 0.12
		local APPEAR_DELAY = 0.5
		-- Auto Shoot Delay: total time from starting aim to firing (in seconds)
		local AUTO_SHOOT_DELAY = 0.5
		-- UI-exposed toggles (defaults) - Global for keybind access
		CHECK_WALLS = true
		AUTO_RELOAD_ENABLED = false
		USER_AUTO_SHOOT_TOGGLE = false
		-- Instant shoot toggle
		INSTANT_SHOOT_ENABLED = false
		-- Silent Aim settings (redirects user shots instead of auto-shooting)
		SILENT_AIM_ENABLED = false
		SILENT_AIM_SAVE_PLAYERS_ENABLED = false
		SILENT_AIM_BOMBER_NEAR_ENABLED = false
		SILENT_AIM_AUTO_AIM = false
		-- When true, character aims at target. When false, only bullet is redirected.
		local silentAimCurrentTarget
		-- Current target part for silent aim redirection
		local silentAimCurrentModel
		-- Current target model for silent aim
		local silentAimIsPlayerTarget = false
		-- Whether current target is for saving a player
		local silentAimSavedPlayer
		-- The player being saved (if any)
		-- (Zombie type variables moved before task.defer for UI access)
		-- Silent Aim FOV settings (must be GLOBAL so Gun Tab UI callbacks update the loop)
		SILENT_AIM_USE_FOV = false
		SILENT_AIM_SHOW_FOV = false
		SILENT_AIM_MOBILE_FOV = false
		SILENT_AIM_FOV_SIZE = 50
		-- Shared FOV check function (global so UI section can replace it with real impl)
		isWorldPosInSilentAimFov = function(worldPos)
			-- Stub that returns true (no FOV restriction) until the real function is defined
			if not SILENT_AIM_USE_FOV then
				return true
			end
			-- Basic screen-center FOV check as fallback
			local cam = Workspace.CurrentCamera
			if not cam then
				return true
			end
			local screenPos, onScreen = cam:WorldToViewportPoint(worldPos)
			if not onScreen then
				return false
			end
			local viewportSize = cam.ViewportSize
			local centerVec = v2new(viewportSize.X / 2, viewportSize.Y / 2)
			local dist = (v2new(screenPos.X, screenPos.Y) - centerVec).Magnitude
			local sizePx = mathClamp(SILENT_AIM_FOV_SIZE, 10, 120) / 40 * 250
			return dist <= sizePx / 2
		end
		-- Auto Shoot target (for VirtualInputManager shooting - hooks redirect to this)
		local autoShootCurrentTarget
		-- Current target part for auto shoot redirection
		local autoShootCurrentModel
		-- Current target model for auto shoot
		local autoShootActive = false
		-- Whether auto shoot is currently firing
		-- VirtualInputManager for simulating mouse clicks
		game:GetService("VirtualInputManager")
		-- Bomber Safety settings (global for config)
		BOMBER_SAFE_TEAMMATES = false
		-- Don't shoot bombers near teammates
		BOMBER_SAFE_SELF = false
		-- Don't shoot bombers near self
		BOMBER_SAFE_RADIUS = 10
		-- Radius to check for teammates/self
		BOMBER_VISUALIZE_RADIUS = false
		-- Show explosion radius visualization (global for UI access)
		-- Use weak keys so entries for destroyed bombers are garbage collected
		BomberRadiusVisuals = setmetatable({}, { __mode = "k" })
		-- Store visual parts for bomber radius (global for UI access)
		local SHOOT_BOMBER_NEAR_TEAMMATES = false
		-- ONLY shoot bombers when near teammates (opposite behavior)
		local BomberSafetyWhitelist = {}
		-- array of player names to protect from bomber shots (Don't Shoot Near)
		local ShootBomberNearWhitelist = {}
		-- array of player names to trigger bomber shots (Shoot Bomber Near)
		local AutoSaveWhitelist = {}
		-- array of player names to auto-save (empty = save all)
		-- Auto Save Players settings - Global for keybind access
		AUTO_SAVE_PLAYERS_ENABLED = false
		local MAX_SAVE_PLAYERS_RANGE = MAX_TARGET_RANGE
		local INSTANT_SAVE_PLAYERS_ENABLED = false
		-- Save player delay slider
		PREDICTION_DISTANCE = 0
		-- seconds to lead target positions (global for config)
		SA_PREDICTION_LEAD = 0
		-- Silent Aim lead time in seconds (global for config)
		HEADLESS_SILENT_LEAD = 0.2
		-- extra auto lead for the Headless Horseman (fast boss)
		local PREDICTION_MIN_SPEED = 2
		-- studs/sec; below this we treat targets as stationary
		local PREDICTION_STILLNESS_WINDOW = 0.4
		-- seconds of low movement before treating as stationary
		-- Wall check thresholds
		local WALL_CHECK_TRANSPARENCY_THRESHOLD = 0.95
		local WALL_CHECK_SAMPLE_AXIS_SCALE = 0.35
		-- percentage of part size to offset LOS samples by
		local WALL_CHECK_MIN_SAMPLE_OFFSET = 0.4
		-- studs; prevents offsets from collapsing on tiny parts
		local WALL_CHECK_MAX_SAMPLE_OFFSET = 2.75
		-- studs; avoids overextending samples into other cover
		local WALL_CHECK_REQUIRED_CLEAR_RATIO = 0.6
		-- at least this fraction of samples must be unobstructed
		local EPS = 0.0001
		-- State management
		local isAiming = false
		-- Use weak tables so dead tool/connection references get garbage collected
		local watchedTools = setmetatable({}, { __mode = "k" })
		-- LAG FIX: Track tool shot connections so we can mass-disconnect them when Auto Reload is turned off
		local toolShotConnections = setmetatable({}, { __mode = "k" })
		local activeConnections = {}
		local characterAddedConn
		local reloadInProgress = setmetatable({}, { __mode = "k" })
		-- Track which tools are currently reloading
		-- (Shooting type selection state moved before task.defer for UI access)
		local getPredictedAimPosition
		-- forward declaration
		local getAimPosition
		-- forward declaration
		local PartVelocityCache = setmetatable({}, { __mode = "k" })
		local PartVelocityCacheCount = 0
		local MAX_VELOCITY_CACHE = 500
		local function getHistoricalVelocity(part)
			if not part or not part.Parent then
				return nil
			end
			local now = time()
			local pos = part.Position
			local entry = PartVelocityCache[part]
			if entry then
				local dt = mathMax(now - entry.time, EPS)
				if dt < 1 / 240 then
					return entry.vel
				end
				local vel = (pos - entry.pos) / dt
				entry.pos = pos
				entry.time = now
				entry.vel = vel
				entry.lastSpeed = vel.Magnitude
				if entry.lastSpeed >= PREDICTION_MIN_SPEED then
					entry.lastMoveTime = now
				end
				return vel
			end
			if PartVelocityCacheCount >= MAX_VELOCITY_CACHE then
				local toRemove = {}
				local count = 0
				for p, _ in pairs(PartVelocityCache) do
					count = count + 1
					if count > MAX_VELOCITY_CACHE * 0.75 then
						table.insert(toRemove, p)
					end
				end
				local _ipArr47 = toRemove
				for _ipI47 = 1, #toRemove do
					PartVelocityCache[_ipArr47[_ipI47]] = nil
					PartVelocityCacheCount = PartVelocityCacheCount - 1
				end
			end
			PartVelocityCache[part] = { pos = pos, time = now, vel = v3new(0, 0, 0), lastSpeed = 0, lastMoveTime = nil }
			PartVelocityCacheCount = PartVelocityCacheCount + 1
			return nil
		end
		local function hasRecentMovement(part)
			local entry = PartVelocityCache[part]
			if not entry or not entry.lastMoveTime then
				return false
			end
			return time() - entry.lastMoveTime <= PREDICTION_STILLNESS_WINDOW
		end
		local function getModelVelocityFromPart(part)
			if not part then
				return nil
			end
			local model = part:FindFirstAncestorWhichIsA("Model")
			if not model then
				return nil
			end
			local _sc1_s1 = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
			local _sc1_s2 = _sc1_s1 or model:FindFirstChild("UpperTorso")
			local _sc1_s3 = _sc1_s2 or model.PrimaryPart
			local root = _sc1_s3
			if _sc1_s3 and root:IsA("BasePart") then
				local _sc3_s1 = root.AssemblyLinearVelocity or v3new(0, 0, 0)
				local vel = _sc3_s1
				if _sc3_s1.Magnitude > EPS then
					return vel
				end
			end
			return nil
		end
		-- ===== FOV SETTINGS ===== (Global for keybind access)
		USE_FOV = false
		-- "Use Fov" toggle
		SHOW_FOV = false
		-- "Show Fov" toggle
		MOBILE_FOV = false
		-- "Mobile Fov" toggle (centered) / off = follow cursor
		FOV_SIZE_DEG = 50
		-- default FOV angle in degrees (global for config)
		local FOV_MIN_DEG, FOV_MAX_DEG = 10, 120
		local fovGui, fovCircle, fovUpdateConn
		local function ensureFovGui()
			local entry = getFovCircle("autoShoot", c3rgb(255, 255, 0))
			if not entry then
				return nil
			end
			fovGui, fovCircle = entry.gui, entry.frame
			return fovGui, fovCircle
		end
		local function getFovScreenCenter()
			return getFovScreenCenterShared(MOBILE_FOV)
		end
		local fovFrameCounter = 0
		local FOV_UPDATE_INTERVAL = 2
		-- Update every N frames for performance
		local function stopFovUpdateLoop()
			if fovUpdateConn then
				fovUpdateConn:Disconnect()
				fovUpdateConn = nil
			end
			if fovGui then
				fovGui.Enabled = false
			end
		end
		do
			local function ensureFovUpdateLoop()
				if fovUpdateConn then
					return
				end
				fovUpdateConn = RunService.RenderStepped:Connect(function()
					-- FIX: Guard OUTSIDE pcall so disabled state returns at zero cost (no coroutine alloc)
					if not (USE_FOV and SHOW_FOV) then
						if fovGui then
							fovGui.Enabled = false
						end
						return
					end
					fovFrameCounter = fovFrameCounter + 1
					if fovFrameCounter < FOV_UPDATE_INTERVAL then
						return
					end
					fovFrameCounter = 0
					pcall(function()
						local gui, circle = ensureFovGui()
						if not gui or not circle then
							return
						end
						gui.Enabled = true
						local cam = Workspace.CurrentCamera
						if not cam then
							return
						end
						local clamped = mathClamp(FOV_SIZE_DEG, FOV_MIN_DEG, FOV_MAX_DEG)
						local sizePx = mathFloor(clamped / 40 * 250)
						circle.Size = UDim2.new(0, sizePx, 0, sizePx)
						local viewportSize = cam.ViewportSize
						local centerVec = getFovScreenCenter()
						circle.Position = UDim2.new(centerVec.X / viewportSize.X, 0, centerVec.Y / viewportSize.Y, 0)
					end)
				end)
			end
			function updateFovCircle()
				-- Global for keybind access
				if not (USE_FOV and SHOW_FOV) then
					-- FIX: disconnect the RenderStepped loop entirely when not needed
					stopFovUpdateLoop()
					return
				end
				ensureFovUpdateLoop()
			end
		end
		-- FOV check that matches the circle on screen (pixel-based)
		local function isWorldPosInFov(worldPos)
			if not USE_FOV then
				return true
			end
			local cam = Workspace.CurrentCamera
			if not cam then
				return true
			end
			local viewportSize = cam.ViewportSize
			local _sc1_s1 = not viewportSize or viewportSize.X <= 0
			if _sc1_s1 or viewportSize.Y <= 0 then
				return true
			end
			local screenPos, onScreen = cam:WorldToViewportPoint(worldPos)
			if not onScreen then
				-- if it's behind us / off screen, just treat as outside FOV
				return false
			end
			-- same center used as the circle
			local centerVec = getFovScreenCenter()
			local dist = (v2new(screenPos.X, screenPos.Y) - centerVec).Magnitude
			local clamped = mathClamp(FOV_SIZE_DEG, FOV_MIN_DEG, FOV_MAX_DEG)
			return dist <= clamped / 40 * 250 / 2
		end
		-- ===== TARGET VISUALS (TARGET ESP) =====
		TARGET_ESP_ENABLED = false
		-- global for config
		AIM_DOT_ENABLED = false
		-- Show dot at aim position (global for config)
		-- Make these global so they can be accessed from multiple places
		activeAimModel = nil
		activeAimPart = nil
		activeHighlight = nil
		-- Highlight instance for target esp
		local activeAimDot
		-- BillboardGui for aim position dot
		local activeAimDotPart
		-- Invisible part to attach billboard to
		local activeAimDotCurrentPos
		-- Current interpolated position
		TARGET_ESP_FILL_COLOR = c3rgb(240, 50, 50)
		TARGET_ESP_OUTLINE_COLOR = c3rgb(255, 255, 255)
		local TARGET_CHAMS_TRANSPARENCY = 0.5
		local TARGET_CHAMS_COLOR = c3rgb(255, 220, 50)
		-- yellow
		local AIM_DOT_COLOR = c3rgb(255, 0, 0)
		-- red dot
		TARGET_AIM_PART = "Auto"
		local AIM_DOT_SIZE = 10
		-- pixels
		local AIM_DOT_LERP_SPEED = 15
		-- How fast the dot moves to target (higher = faster)
		-- Get player head position as default dot position
		local function getPlayerHeadPosition()
			local _sc1 = LocalPlayer and LocalPlayer.Character
			local char = _sc1
			if not _sc1 then
				return nil
			end
			local head = char:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				return head.Position + v3new(0, 1, 0)
			end
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				return hrp.Position + v3new(0, 2, 0)
			end
			return nil
		end
		-- Create billboard aim dot
		local function createAimDot()
			if activeAimDot and activeAimDot.Parent then
				return activeAimDot
			end
			local startPos = getPlayerHeadPosition() or v3new(0, 100, 0)
			-- Create invisible anchor part
			local anchorPart = Instance.new("Part")
			-- Use stealth name for anti-detection
			local _sc4 = _G.getRandomStealthName and _G.getRandomStealthName()
			anchorPart.Name = _sc4 or "Anchor_" .. math.random(10000, 99999)
			anchorPart.Size = v3new(0.1, 0.1, 0.1)
			anchorPart.Position = startPos
			anchorPart.Anchored = true
			anchorPart.CanCollide = false
			anchorPart.CanQuery = false
			anchorPart.CanTouch = false
			anchorPart.Transparency = 1
			anchorPart.Parent = Workspace.CurrentCamera
			activeAimDotPart = anchorPart
			-- Create billboard GUI
			local billboard = Instance.new("BillboardGui")
			-- Use stealth name for anti-detection
			local _sc6 = _G.getRandomStealthName and _G.getRandomStealthName()
			billboard.Name = _sc6 or "DotBB_" .. math.random(10000, 99999)
			billboard.Adornee = anchorPart
			billboard.Size = UDim2.new(0, AIM_DOT_SIZE * 2, 0, AIM_DOT_SIZE * 2)
			billboard.StudsOffset = v3new(0, 0, 0)
			billboard.AlwaysOnTop = true
			billboard.LightInfluence = 0
			billboard.Parent = anchorPart
			-- Create circular dot frame
			local dot = Instance.new("Frame")
			dot.Name = "Dot"
			dot.AnchorPoint = v2new(0.5, 0.5)
			dot.Position = UDim2.new(0.5, 0, 0.5, 0)
			dot.Size = UDim2.new(0, AIM_DOT_SIZE, 0, AIM_DOT_SIZE)
			dot.BackgroundColor3 = AIM_DOT_COLOR
			dot.BorderSizePixel = 0
			dot.Parent = billboard
			-- Make it circular
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = dot
			-- Add outline/stroke
			local stroke = Instance.new("UIStroke")
			stroke.Color = c3rgb(255, 255, 255)
			stroke.Thickness = 2
			stroke.Transparency = 0.3
			stroke.Parent = dot
			activeAimDot = billboard
			activeAimDotCurrentPos = startPos
			-- PROTECT aim dot visuals from anti-cheat detection
			pcall(function()
				if _G.protectESP then
					_G.protectESP(anchorPart)
					_G.protectESP(billboard)
				end
			end)
			return billboard
		end
		-- Clear/destroy aim dot
		local function clearAimDot()
			if activeAimDot then
				pcall(function()
					activeAimDot:Destroy()
				end)
				activeAimDot = nil
			end
			if activeAimDotPart then
				pcall(function()
					activeAimDotPart:Destroy()
				end)
				activeAimDotPart = nil
			end
			activeAimDotCurrentPos = nil
		end
		-- RenderStepped loop to continuously update aim dot position with smooth lerp
		local aimDotUpdateConn
		local aimDotFrameCounter = 0
		local AIM_DOT_BASE_UPDATE_INTERVAL = 2
		-- Update every N frames when no target
		local AIM_DOT_IDLE_LOWEND_INTERVAL = 6
		-- Throttle harder when idle on low-end
		local function getAimDotInterval()
			return
				(_G.KatchiPerf and _G.KatchiPerf.lowEndMode or _G.LowEndMode == true) and AIM_DOT_IDLE_LOWEND_INTERVAL
				or AIM_DOT_BASE_UPDATE_INTERVAL
		end
		local function startAimDotUpdateLoop()
			if aimDotUpdateConn then
				return
			end
			-- PERFORMANCE FIX: Only connect when AIM_DOT_ENABLED is true
			if not AIM_DOT_ENABLED then
				return
			end
			aimDotUpdateConn = RunService.RenderStepped:Connect(function(deltaTime)
				-- If disabled mid-run, disconnect and clear
				if not AIM_DOT_ENABLED then
					if activeAimDot then
						clearAimDot()
					end
					if aimDotUpdateConn then
						aimDotUpdateConn:Disconnect()
						aimDotUpdateConn = nil
					end
					return
				end
				-- Ensure dot exists
				local _sc1_s1 = not activeAimDot or not activeAimDot.Parent
				local _sc1_s2 = _sc1_s1 or not activeAimDotPart
				if _sc1_s2 or not activeAimDotPart.Parent then
					createAimDot()
				end
				if not activeAimDotPart then
					return
				end
				-- Determine target position
				local targetPos
				local hasActiveTarget = false
				-- Priority 1: Auto shoot active target (when auto shooting is in progress)
				if autoShootActive and autoShootCurrentTarget and autoShootCurrentTarget.Parent then
					targetPos = autoShootCurrentTarget.Position
					hasActiveTarget = true
					if type(getPredictedAimPosition) == "function" then
						local predicted = getPredictedAimPosition(autoShootCurrentTarget)
						if predicted then
							targetPos = predicted
						end
					end
				elseif silentAimCurrentTarget and silentAimCurrentTarget.Parent then
					local _sc4 = SILENT_AIM_ENABLED
					local _sc4_s1 = if SILENT_AIM_ENABLED then _sc4 else SILENT_AIM_SAVE_PLAYERS_ENABLED
					local _sc4_s2 = _sc4_s1 or SILENT_AIM_BOMBER_NEAR_ENABLED
					-- Priority 2: Silent aim target (when silent aim is enabled and has a target)
					if _sc4_s2 then
						targetPos = silentAimCurrentTarget.Position
						hasActiveTarget = true
						-- Use SA-specific lead time if set, otherwise fall back to global prediction
						if SA_PREDICTION_LEAD > 0 then
							local part = silentAimCurrentTarget
							local _sc5_s1 = silentAimCurrentTarget.AssemblyLinearVelocity or v3new(0, 0, 0)
							local vel = _sc5_s1
							if _sc5_s1.Magnitude < PREDICTION_MIN_SPEED then
								local mv = getModelVelocityFromPart(part)
								if mv and mv.Magnitude >= PREDICTION_MIN_SPEED then
									vel = mv
								end
							end
							targetPos = part.Position + vel * SA_PREDICTION_LEAD
						elseif type(getPredictedAimPosition) == "function" then
							local predicted = getPredictedAimPosition(silentAimCurrentTarget)
							if predicted then
								targetPos = predicted
							end
						end
					end
				elseif activeAimPart and activeAimPart.Parent then
					-- We have a target - get predicted aim position
					targetPos = activeAimPart.Position
					-- Priority 3: Active aim part from auto shoot system
					hasActiveTarget = true
					-- Try to get predicted position with velocity
					if type(getPredictedAimPosition) == "function" then
						local predicted = getPredictedAimPosition(activeAimPart)
						if predicted then
							targetPos = predicted
						end
					elseif type(getAimPosition) == "function" then
						local predicted = getAimPosition(activeAimPart)
						if predicted then
							targetPos = predicted
						end
					end
				end
				-- Performance: Skip frames when no active target (dot just resting at head)
				if not hasActiveTarget then
					aimDotFrameCounter = aimDotFrameCounter + 1
					local interval = getAimDotInterval()
					if aimDotFrameCounter < interval then
						return
					end
				end
				aimDotFrameCounter = 0
				-- Reset counter when we have a target
				-- Fallback: rest at player's head if no target
				if not targetPos then
					targetPos = getPlayerHeadPosition()
				end
				if not targetPos then
					targetPos = getPlayerHeadPosition() or v3new(0, 100, 0)
				end
				-- Initialize current position if needed
				if not activeAimDotCurrentPos then
					activeAimDotCurrentPos = activeAimDotPart.Position
				end
				-- Smoothly interpolate to target position
				local lerpAlpha = mathClamp(deltaTime * AIM_DOT_LERP_SPEED, 0, 1)
				activeAimDotCurrentPos = activeAimDotCurrentPos:Lerp(targetPos, lerpAlpha)
				-- Update anchor part position (billboard follows it)
				activeAimDotPart.Position = activeAimDotCurrentPos
			end)
		end
		local function clearActiveTargetVisuals()
			activeAimModel = nil
			activeAimPart = nil
			if activeHighlight then
				pcall(function()
					activeHighlight:Destroy()
				end)
				activeHighlight = nil
			end
		end
		-- Don't clear aim dot here - it will smoothly return to head position
		do
			local function createTargetHighlight(model)
				if not model or not model.Parent then
					return nil
				end
				if activeHighlight then
					pcall(function()
						activeHighlight:Destroy()
					end)
					activeHighlight = nil
				end
				local hl = Instance.new("Highlight")
				-- Use stealth name for anti-detection
				local _sc3 = _G.getRandomStealthName and _G.getRandomStealthName()
				hl.Name = _sc3 or "TgtHL_" .. math.random(10000, 99999)
				hl.Adornee = model
				hl.Parent = model
				hl.FillColor = TARGET_CHAMS_COLOR
				hl.OutlineColor = c3rgb(255, 255, 255)
				hl.FillTransparency = mathClamp(TARGET_CHAMS_TRANSPARENCY, 0, 1)
				hl.OutlineTransparency = 0
				activeHighlight = hl
				-- PROTECT target highlight from anti-cheat detection
				pcall(function()
					if _G.protectESP then
						_G.protectESP(hl)
					end
				end)
				return hl
			end
			local function updateActiveTargetVisuals(model, part)
				if not model or not part then
					clearActiveTargetVisuals()
					return
				end
				-- same target: just ensure state matches toggles
				if activeAimModel == model and activeAimPart == part then
					if TARGET_ESP_ENABLED and not activeHighlight then
						pcall(function()
							createTargetHighlight(model)
						end)
					end
					-- Aim dot is handled by RenderStepped loop - no need to update here
					return
				end
				-- new target
				clearActiveTargetVisuals()
				activeAimModel = model
				activeAimPart = part
				if TARGET_ESP_ENABLED then
					pcall(function()
						createTargetHighlight(model)
					end)
				end
			end
			-- Aim dot position is handled by RenderStepped loop automatically
			-- Notification helper
			local lastReloadNotify = 0
			local NOTIFY_COOLDOWN = 4
			local function notifyReload()
				local now = time()
				if now - lastReloadNotify < NOTIFY_COOLDOWN then
					return
				end
				lastReloadNotify = now
				pcall(function()
					if type(Window.Notify) == "function" then
						pcall(function()
							Window:Notify({
	title = "Auto Reload",
	content = "A Round Has Been Reloaded.",
	duration = 3,
	icon = getIcon("info"),
})
						end)
						return
					end
					pcall(function()
						StarterGui:SetCore("SendNotification", { Title = "Auto Reload", Text = "A Round Has Been Reloaded.", Time = 3 })
					end)
				end)
			end
			-- Helper: is this tool a gun?
			local function isGun(tool)
				return isGunTool(tool)
			end
			local _baseIgnoreCache
			local _baseIgnoreCacheTime = -mathHuge
			local BASE_IGNORE_CACHE_TTL = 2
			-- rebuild at most once every 2 seconds
			-- PERF FIX: Pre-allocate buffer to reuse instead of creating new table each cache refresh
			local _baseIgnoreBuffer = {}
			local _sharedPlayersBuf = {}
			local _sharedOtherPlayersBuf = {}
			local _sharedPlayersCacheTime = -mathHuge
			local PLAYERS_CACHE_TTL = 0.25
			local function getCachedPlayers(includeLocalPlayer)
				local now = time()
				if now - _sharedPlayersCacheTime >= PLAYERS_CACHE_TTL then
					local livePlayers = Players:GetPlayers()
					local totalCount = 0
					local otherCount = 0
					for i = 1, #livePlayers do
						local player = livePlayers[i]
						totalCount = totalCount + 1
						_sharedPlayersBuf[totalCount] = player
						if player ~= LocalPlayer then
							otherCount = otherCount + 1
							_sharedOtherPlayersBuf[otherCount] = player
						end
					end
					for i = totalCount + 1, #_sharedPlayersBuf do
						_sharedPlayersBuf[i] = nil
					end
					for i = otherCount + 1, #_sharedOtherPlayersBuf do
						_sharedOtherPlayersBuf[i] = nil
					end
					_sharedPlayersCacheTime = now
				end
				if includeLocalPlayer then
					return _sharedPlayersBuf
				end
				return _sharedOtherPlayersBuf
			end
			Players.PlayerAdded:Connect(function()
				_sharedPlayersCacheTime = -mathHuge
			end)
			Players.PlayerRemoving:Connect(function()
				_sharedPlayersCacheTime = -mathHuge
			end)
			local function getCachedZombieModels()
				return _G.CentralZombieCache, _G.CentralZombieCount
			end
			local function buildBaseIgnore()
				local now = time()
				if _baseIgnoreCache and now - _baseIgnoreCacheTime < BASE_IGNORE_CACHE_TTL then
					return _baseIgnoreCache
				end
				-- Reuse buffer: clear by setting indices to nil (preserves table identity for cache)
				for i = 1, #_baseIgnoreBuffer do
					_baseIgnoreBuffer[i] = nil
				end
				local bi = 0
				local playersBuf = getCachedPlayers(true)
				for i = 1, #playersBuf do
					local ch = playersBuf[i].Character
					if ch and ch:IsA("Model") then
						bi = bi + 1
						_baseIgnoreBuffer[bi] = ch
					end
				end
				local camZombies, camCount = getCachedZombieModels()
				for i = 1, camCount do
					local z = camZombies[i]
					if z and z.Name == "m_Zombie" then
						bi = bi + 1
						_baseIgnoreBuffer[bi] = z
					end
				end
				_baseIgnoreCache = _baseIgnoreBuffer
				_baseIgnoreCacheTime = now
				return _baseIgnoreCache
			end
			local function getWallCheckOrigin()
				if LocalPlayer and LocalPlayer.Character and LocalPlayer.Character.Parent then
					local head = LocalPlayer.Character:FindFirstChild("Head")
					if head and head:IsA("BasePart") then
						return head.Position
					end
				end
				local cam = Workspace.CurrentCamera
				if cam then
					return cam.CFrame.Position
				end
				return nil
			end
			local _sharedRaycastParams = RaycastParams.new()
			_sharedRaycastParams.FilterType = Enum.RaycastFilterType.Blacklist
			-- Reusable filter array for FilterDescendantsInstances - avoids allocating {} on every raycast call.
			local _sharedRaycastFilter = {}
			local function isObstructedBetweenIterative(origin, targetPos, targetModel, baseIgnore)
				if not CHECK_WALLS then
					return false
				end
				if not targetPos then
					return false
				end
				-- Always use player's head as the origin for wall checks (more accurate detection)
				local actualOrigin = origin
				if LocalPlayer and LocalPlayer.Character then
					local head = LocalPlayer.Character:FindFirstChild("Head")
					if head and head:IsA("BasePart") then
						actualOrigin = head.Position
					end
				end
				if not actualOrigin then
					return false
				end
				local dir = targetPos - actualOrigin
				local dist = dir.Magnitude
				if dist <= 0 then
					return false
				end
				local params = _sharedRaycastParams
				-- Reuse the shared filter buffer: clear by shrinking length, no new table
				local fi = 0
				if baseIgnore then
					for i = 1, #baseIgnore do
						fi = fi + 1
						_sharedRaycastFilter[fi] = baseIgnore[i]
					end
				end
				-- always ignore the local player's character
				if LocalPlayer and LocalPlayer.Character then
					fi = fi + 1
					_sharedRaycastFilter[fi] = LocalPlayer.Character
				end
				-- Nil-terminate extra slots from a previous longer call
				for i = fi + 1, #_sharedRaycastFilter do
					_sharedRaycastFilter[i] = nil
				end
				params.FilterDescendantsInstances = _sharedRaycastFilter
				local remainingDistance = dist
				local originPos = actualOrigin
				local dirUnit = dir.Unit
				local epsilon = 0.25
				local playersBuf = getCachedPlayers(true)
				local playerCount = #playersBuf
				for _ = 1, 16 do
					-- PERF FIX: Removed pcall entirely as Raycast is safe and pcall allocates coroutines
					local result = Workspace:Raycast(originPos, dirUnit * remainingDistance, params)
					-- If no hit -> clear line of sight
					if not result then
						return false
					end
					local hitInst = result.Instance
					if not hitInst then
						return false
					end
					-- If the part belongs to the targetModel, treat as clear
					if targetModel and hitInst:IsDescendantOf(targetModel) then
						return false
					end
					-- Whitelist: transparent or non-collidable parts are ignored
					local isBasePart = hitInst:IsA("BasePart")
					local transparency = isBasePart and hitInst.Transparency or 0
					local canCollide = isBasePart and hitInst.CanCollide
					local _sc6 = isBasePart and transparency >= WALL_CHECK_TRANSPARENCY_THRESHOLD
					local nonBlocking = false
					-- If part is non-collidable or effectively invisible, ignore it
					if isBasePart and (not canCollide or _sc6) then
						nonBlocking = true
					end
					-- If part belongs to a player model or camera m_Zombie but is not the target, ignore it
					local ancestor = hitInst
					while ancestor and ancestor.Parent do
						if ancestor:IsA("Model") and ancestor.Name == "m_Zombie" then
							nonBlocking = true
							break
						end
						ancestor = ancestor.Parent
					end
					-- If hit is part of any Player character (not the target) we consider it non-blocking for aim checks
					for j = 1, playerCount do
						local _sc8 = playersBuf[j] and playersBuf[j].Character
						local ch = _sc8
						if _sc8 and hitInst:IsDescendantOf(ch) then
							nonBlocking = true
							break
						end
					end
					if nonBlocking then
						-- add this instance to the filter and continue the ray
						fi = fi + 1
						params.FilterDescendantsInstances[fi] = hitInst
						local advancePos = result.Position + dirUnit * epsilon
						if (advancePos - actualOrigin).Magnitude >= dist - EPS then
							return false
						end
						originPos = advancePos
						remainingDistance = (targetPos - advancePos).Magnitude
					else
						-- this is a blocking object
						return true
					end
				end
				-- conservative: assume obstructed if we reached iteration limit
				return true
			end
			local _wallCheckOffsets = { false, false, false, false, false, false, false }
			-- placeholder; populated below
			local _wallCheckSamples = { false, false, false, false, false, false, false }
			local function getWallCheckSamplePositions(part, aimPosOverride)
				if not part or not part.Parent then
					return _wallCheckSamples, 0
				end
				local basePos = aimPosOverride or part.Position
				local cf = part.CFrame
				local _sc3_s1 = part.Size or v3new(1, 1, 1)
				local function axisOffset(component)
					local scaled = component * WALL_CHECK_SAMPLE_AXIS_SCALE
					if scaled < WALL_CHECK_MIN_SAMPLE_OFFSET then
						scaled = WALL_CHECK_MIN_SAMPLE_OFFSET
					end
					if scaled > WALL_CHECK_MAX_SAMPLE_OFFSET then
						scaled = WALL_CHECK_MAX_SAMPLE_OFFSET
					end
					return scaled
				end
				local xOff = axisOffset(_sc3_s1.X)
				local yOff = axisOffset(_sc3_s1.Y)
				local zOff = axisOffset(_sc3_s1.Z)
				-- Overwrite offsets in-place (no new table)
				_wallCheckOffsets[1] = v3new(0, 0, 0)
				_wallCheckOffsets[2] = v3new(0, yOff, 0)
				_wallCheckOffsets[3] = v3new(0, -yOff, 0)
				_wallCheckOffsets[4] = v3new(xOff, 0, 0)
				_wallCheckOffsets[5] = v3new(-xOff, 0, 0)
				_wallCheckOffsets[6] = v3new(0, 0, zOff)
				_wallCheckOffsets[7] = v3new(0, 0, -zOff)
				for i = 1, 7 do
					local worldOffset = cf:VectorToWorldSpace(_wallCheckOffsets[i])
					_wallCheckSamples[i] = basePos + worldOffset
				end
				return _wallCheckSamples, 7
			end
			local ClearShotCache = setmetatable({}, { __mode = "k" })
			local ClearShotCacheCount = 0
			local MAX_CLEAR_SHOT_CACHE = 500
			local CLEAR_SHOT_CACHE_TTL = 0.08
			local CLEAR_SHOT_ORIGIN_SNAP_SQ = 6.25
			local function hasClearShotOnPart(originPos, aimPart, targetModel, baseIgnore, aimPosOverride)
				if not CHECK_WALLS then
					return true
				end
				if not originPos or not aimPart or not aimPart.Parent then
					return false
				end
				local cacheKey
				if not aimPosOverride then
					cacheKey = aimPart
					local cached = ClearShotCache[cacheKey]
					if cached
						and cached.targetModel == targetModel
						and time() - cached.time < CLEAR_SHOT_CACHE_TTL
						and (cached.originX - originPos.X) * (cached.originX - originPos.X)
						+ (cached.originY - originPos.Y) * (cached.originY - originPos.Y)
						+ (cached.originZ - originPos.Z) * (cached.originZ - originPos.Z)
						<= CLEAR_SHOT_ORIGIN_SNAP_SQ
					then
						return cached.result
					end
				end
				local function storeResult(result)
					if cacheKey then
						if not ClearShotCache[cacheKey] then
							if ClearShotCacheCount >= MAX_CLEAR_SHOT_CACHE then
								local toRemove = {}
								local count = 0
								for k, _ in pairs(ClearShotCache) do
									count = count + 1
									if count > MAX_CLEAR_SHOT_CACHE * 0.75 then
										table.insert(toRemove, k)
									end
								end
								local _ipArr48 = toRemove
								for _ipI48 = 1, #toRemove do
									ClearShotCache[_ipArr48[_ipI48]] = nil
									ClearShotCacheCount = ClearShotCacheCount - 1
								end
							end
							ClearShotCacheCount = ClearShotCacheCount + 1
						end
						ClearShotCache[cacheKey] = { time = time(), result = result, targetModel = targetModel, originX = originPos.X,
							originY = originPos.Y, originZ = originPos.Z
						}
					end
					return result
				end
				local samples, sampleCount = getWallCheckSamplePositions(aimPart, aimPosOverride)
				if sampleCount == 0 then
					return storeResult(false)
				end
				local requiredClear = mathMax(1, mathCeil(sampleCount * WALL_CHECK_REQUIRED_CLEAR_RATIO))
				local clearCount = 0
				for i = 1, sampleCount do
					local obstructed = isObstructedBetweenIterative(originPos, samples[i], targetModel, baseIgnore)
					if obstructed then
						continue
					end
					clearCount = clearCount + 1
					if clearCount >= requiredClear then
						return storeResult(true)
					end
				end
				return storeResult(false)
			end
			local ZombiePartCache = setmetatable({}, { __mode = "k" })
			local ZOMBIE_PART_CACHE_TTL = 0.75
			local function getCachedZombieParts(zombie)
				if not zombie or not zombie.Parent then
					return nil
				end
				local now = time()
				local cached = ZombiePartCache[zombie]
				if cached and now - cached.time < ZOMBIE_PART_CACHE_TTL then
					local headValid = not cached.head or cached.head.Parent
					local torsoValid = not cached.torso or cached.torso.Parent
					local barrelValid = not cached.barrel or cached.barrel.Parent
					local rootValid = not cached.root or cached.root.Parent
					local _sc7_s1 = not cached.anyPart or cached.anyPart.Parent
					if headValid and torsoValid and barrelValid and rootValid and _sc7_s1 then
						return cached
					end
				end
				local entry = { time = now, head = nil, torso = nil, barrel = nil, root = nil, anyPart = nil }
				local children = zombie:GetChildren()
				for i = 1, #children do
					local child = children[i]
					if child:IsA("BasePart") then
						if not entry.anyPart then
							entry.anyPart = child
						end
						local name = child.Name
						if not entry.head and name == "Head" then
							entry.head = child
						elseif not entry.barrel and name == "Barrel" then
							entry.barrel = child
						end
						if not entry.torso
							and (name == "Torso" or name == "UpperTorso" or name == "HumanoidRootPart")
						then
							entry.torso = child
						end
						if not entry.root and name == "HumanoidRootPart" then
							entry.root = child
						end
					end
				end
				if not (entry.head and entry.torso and entry.barrel) then
					local descendants = zombie:GetDescendants()
					for i = 1, #descendants do
						local desc = descendants[i]
						if desc:IsA("BasePart") then
							if not entry.anyPart then
								entry.anyPart = desc
							end
							local name = desc.Name
							if not entry.head and name == "Head" then
								entry.head = desc
							elseif not entry.barrel and name == "Barrel" then
								entry.barrel = desc
							elseif not entry.torso
								and (name == "Torso" or name == "UpperTorso" or name == "HumanoidRootPart")
							then
								entry.torso = desc
							end
							if not entry.root and name == "HumanoidRootPart" then
								entry.root = desc
							end
							if entry.head and entry.torso and entry.barrel and entry.root and entry.anyPart then
								break
							end
						end
					end
				end
				if not entry.root then
					local _sc4 = entry.torso
					entry.root = _sc4 or entry.anyPart
				end
				if not entry.torso then
					local _sc4 = entry.root
					entry.torso = _sc4 or entry.anyPart
				end
				ZombiePartCache[zombie] = entry
				return entry
			end
			-- Helper: check if a zombie model is moving
			local function isZombieMoving(zombie)
				if not zombie or not zombie.Parent then
					return false
				end
				local partRefs = getCachedZombieParts(zombie)
				local _sc2 = partRefs
				if partRefs then
					local _sc3_s1 = partRefs.root or partRefs.torso
					_sc2 = _sc3_s1 or partRefs.anyPart
				end
				local movementPart = _sc2 or nil
				if movementPart and movementPart:IsA("BasePart") then
					local vel = movementPart.AssemblyLinearVelocity
					if vel and vel.Magnitude > 0.5 then
						return true
					end
				end
				return false
			end
			local function findBestAimPart(zombie)
				if not zombie or not zombie.Parent then
					return nil
				end
				local partRefs = getCachedZombieParts(zombie)
				local head = partRefs and partRefs.head or nil
				local torso = partRefs and partRefs.torso or nil
				local barrel = partRefs and partRefs.barrel or nil
				local root = partRefs and partRefs.root or nil
				local anyPart = partRefs and partRefs.anyPart or nil
				if TARGET_AIM_PART == "Head" then
					if head and head:IsA("BasePart") then
						return head
					end
					if torso and torso:IsA("BasePart") then
						return torso
					end
				elseif TARGET_AIM_PART == "Torso" then
					if torso and torso:IsA("BasePart") then
						return torso
					end
					if head and head:IsA("BasePart") then
						return head
					end
				elseif TARGET_AIM_PART == "Random" then
					local hasHead = head and head:IsA("BasePart")
					local _sc8 = torso and torso:IsA("BasePart")
					local hasTorso = _sc8
					if hasHead and _sc8 then
						return math.random(1, 2) == 1 and head or torso
					elseif hasHead then
						return head
					elseif hasTorso then
						return torso
					end
				else
					local moving = isZombieMoving(zombie)
					if moving then
						if torso and torso:IsA("BasePart") then
							return torso
						end
						if head and head:IsA("BasePart") then
							return head
						end
					else
						if head and head:IsA("BasePart") then
							return head
						end
						if torso and torso:IsA("BasePart") then
							return torso
						end
					end
				end
				if barrel and barrel:IsA("BasePart") then
					return barrel
				end
				if zombie.PrimaryPart and zombie.PrimaryPart:IsA("BasePart") then
					return zombie.PrimaryPart
				end
				return root or anyPart
			end
			getPredictedAimPosition = function(part)
				local _sc1_s1 = not part or not part.Parent
				if _sc1_s1 or not part:IsA("BasePart") then
					return nil
				end
				local position = part.Position
				local leadTime = tonumber(PREDICTION_DISTANCE) or 0
				if leadTime <= EPS then
					return position
				end
				local _sc2_s1 = part.AssemblyLinearVelocity or v3new(0, 0, 0)
				local vel = _sc2_s1
				local historical = getHistoricalVelocity(part)
				local recentlyMoving = hasRecentMovement(part)
				local entry = PartVelocityCache[part]
				local function isValidVelocity(v)
					return v and v.Magnitude >= PREDICTION_MIN_SPEED
				end
				if not isValidVelocity(_sc2_s1) then
					local fallback = getModelVelocityFromPart(part)
					if isValidVelocity(fallback) then
						vel = fallback
					end
				end
				if not isValidVelocity(vel) and isValidVelocity(historical) then
					vel = historical
				end
				local movingNow = isValidVelocity(vel)
				if movingNow and entry then
					entry.lastSpeed = vel.Magnitude
					entry.lastMoveTime = time()
				end
				if not movingNow and not recentlyMoving then
					return position
				end
				return position + vel * leadTime
			end
			local function getAimPosition(part, opts)
				local _sc1_s1 = not part or not part.Parent
				if _sc1_s1 or not part:IsA("BasePart") then
					return nil
				end
				opts = opts or {}
				if opts.skipPrediction then
					return part.Position
				end
				return getPredictedAimPosition(part) or part.Position
			end
			local ZombieTypeCache = setmetatable({}, { __mode = "k" })
			local function GetZombieTypeFromModel(model)
				if not model or not model:IsA("Model") then
					return nil
				end
				-- PERFORMANCE: Return cached type if available
				local cached = ZombieTypeCache[model]
				if cached then
					return cached
				end
				local parent = model.Parent
				-- Cuirassier: any model under Zombies.Slim
				if parent and parent.Name == "Slim" and parent.Parent and parent.Parent.Name == "Zombies" then
					ZombieTypeCache[model] = "Cuirassier"
					return "Cuirassier"
				end
				-- Accepts the game's short names and the full display names.
				local function aliasType(raw)
					local t = string.lower(raw or "")
					if t == "normal" or t == "shambler" then
						return "Shambler"
					elseif t == "barrel" or t == "bomber" then
						return "Bomber"
					elseif t == "fast" or t == "runner" then
						return "Runner"
					elseif t == "sapper" or t == "zapper" then
						return "Zapper"
					elseif t == "igniter" then
						return "Igniter"
					elseif t == "cuirassier" then
						return "Cuirassier"
					end
					return nil
				end
				-- Agent types: check Agent folder inside the zombie model for Type
				local agent = model:FindFirstChild("Agent")
				if agent then
					local typeValue = agent:FindFirstChild("Type")
					if typeValue and typeValue:IsA("StringValue") then
						local result = aliasType(typeValue.Value)
						if result then
							ZombieTypeCache[model] = result
							return result
						end
					end
				end
				-- Fallback: check model attribute
				if typeof(model.GetAttribute) == "function" then
					local t = model:GetAttribute("Type")
					if type(t) == "string" then
						local result = aliasType(t)
						if result then
							ZombieTypeCache[model] = result
							return result
						end
					end
				end
				-- Fallback heuristics: single GetDescendants pass instead of 5-6 separate recursive FindFirstChild calls
				do
					local result = "Shambler"
					local hasBarrel, hasLantern, hasSword, hasAxe, hasEye = false, false, false, false, false
					local _ipArr49 = model:GetChildren()
					for _ipI49 = 1, #_ipArr49 do
						local n = _ipArr49[_ipI49].Name
						if n == "Barrel" then
							hasBarrel = true
						elseif n == "Whale Oil Lantern" then
							hasLantern = true
						elseif n == "Sword" then
							hasSword = true
						elseif n == "Axe" then
							hasAxe = true
						elseif n == "Eye" then
							hasEye = true
						end
					end
					if not (hasBarrel or hasLantern or hasSword or hasAxe or hasEye) then
						local _ipArr50 = model:GetDescendants()
						for _ipI50 = 1, #_ipArr50 do
							local n = _ipArr50[_ipI50].Name
							if n == "Barrel" then
								hasBarrel = true
							elseif n == "Whale Oil Lantern" then
								hasLantern = true
							elseif n == "Sword" then
								hasSword = true
							elseif n == "Axe" then
								hasAxe = true
							elseif n == "Eye" then
								hasEye = true
							end
						end
					end
					if hasBarrel then
						result = "Bomber"
					elseif hasLantern then
						result = "Igniter"
					elseif hasSword then
						result = "Cuirassier"
					elseif hasAxe then
						result = "Zapper"
					elseif hasEye then
						result = "Runner"
					end
					ZombieTypeCache[model] = result
					return result
				end
			end
			_G.GetZombieTypeFromModel = GetZombieTypeFromModel
			-- Helper: check if model matches a given typeName
			-- Helper: Check if a bomber is near any teammate (within radius)
			local function isBomberNearTeammate(bomberModel, radius)
				if not bomberModel then
					return false
				end
				radius = radius or BOMBER_SAFE_RADIUS
				local bomberRefs = getCachedZombieParts(bomberModel)
				local _sc2 = bomberRefs
				if bomberRefs then
					local _sc3_s1 = bomberRefs.root or bomberRefs.torso
					_sc2 = _sc3_s1 or bomberRefs.anyPart
				end
				local bomberPart = _sc2 or nil
				if not bomberPart then
					return false
				end
				local bomberPos = bomberPart.Position
				local _ipArr51 = getCachedPlayers(false)
				for _ipI51 = 1, #_ipArr51 do
					local player = _ipArr51[_ipI51]
					if player and player.Character then
						local hrp = player.Character:FindFirstChild("HumanoidRootPart")
						if hrp and (hrp.Position - bomberPos).Magnitude <= radius then
							return true
						end
					end
				end
				return false
			end
			-- Helper: Check if a bomber is near the local player (within radius)
			local function isBomberNearSelf(bomberModel, radius)
				if not bomberModel then
					return false
				end
				radius = radius or BOMBER_SAFE_RADIUS
				local bomberRefs = getCachedZombieParts(bomberModel)
				local _sc2 = bomberRefs
				if bomberRefs then
					local _sc3_s1 = bomberRefs.root or bomberRefs.torso
					_sc2 = _sc3_s1 or bomberRefs.anyPart
				end
				local bomberPart = _sc2 or nil
				if not bomberPart then
					return false
				end
				local bomberPos = bomberPart.Position
				local char = LocalPlayer.Character
				if not char then
					return false
				end
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if not hrp then
					return false
				end
				return (hrp.Position - bomberPos).Magnitude <= radius
			end
			-- Helper: Check if bomber should be skipped due to safety settings
			local function shouldSkipBomberForSafety(model, zombieType)
				if zombieType ~= "Bomber" then
					return false
				end
				local bomberRefs = getCachedZombieParts(model)
				local _sc1 = bomberRefs
				if bomberRefs then
					local _sc2_s1 = bomberRefs.root or bomberRefs.torso
					_sc1 = _sc2_s1 or bomberRefs.anyPart
				end
				local bomberPart = _sc1 or nil
				if BOMBER_SAFE_TEAMMATES and isBomberNearTeammate(model, BOMBER_SAFE_RADIUS) then
					return true
				end
				if BOMBER_SAFE_SELF and isBomberNearSelf(model, BOMBER_SAFE_RADIUS) then
					return true
				end
				-- Check "Don't Shoot Near" whitelist - skip if any whitelisted player is near the bomber
				if #BomberSafetyWhitelist > 0 then
					local _ipArr52 = getCachedPlayers(false)
					for _ipI52 = 1, #_ipArr52 do
						local player = _ipArr52[_ipI52]
						if not player then
							continue
						end
						local isWhitelisted = false
						local _ipArr53 = BomberSafetyWhitelist
						for _ipI53 = 1, #BomberSafetyWhitelist do
							local name = _ipArr53[_ipI53]
							if player.Name == name or player.DisplayName == name then
								isWhitelisted = true
								break
							end
						end
						if isWhitelisted then
							local char = player.Character
							if char and bomberPart then
								local hrp = char:FindFirstChild("HumanoidRootPart")
								if hrp and (hrp.Position - bomberPart.Position).Magnitude <= BOMBER_SAFE_RADIUS then
									return true
								end
							end
						end
					end
				end
				-- If SHOOT_BOMBER_NEAR_TEAMMATES is enabled, check whitelist or all teammates
				if SHOOT_BOMBER_NEAR_TEAMMATES then
					-- If whitelist has entries, only shoot if whitelisted player is near
					if #ShootBomberNearWhitelist > 0 then
						local whitelistedPlayerNear = false
						local _ipArr54 = getCachedPlayers(false)
						for _ipI54 = 1, #_ipArr54 do
							local player = _ipArr54[_ipI54]
							if not player then
								continue
							end
							local isWhitelisted = false
							local _ipArr55 = ShootBomberNearWhitelist
							for _ipI55 = 1, #ShootBomberNearWhitelist do
								local name = _ipArr55[_ipI55]
								if player.Name == name or player.DisplayName == name then
									isWhitelisted = true
									break
								end
							end
							if isWhitelisted then
								local char = player.Character
								if char and bomberPart then
									local hrp = char:FindFirstChild("HumanoidRootPart")
									if hrp and (hrp.Position - bomberPart.Position).Magnitude <= BOMBER_SAFE_RADIUS then
										whitelistedPlayerNear = true
										break
									end
								end
							end
						end
						-- Skip if no whitelisted player is near
						if not whitelistedPlayerNear then
							return true
						end
					elseif not isBomberNearTeammate(model, BOMBER_SAFE_RADIUS) then
						return true
					end
				end
				return false
			end
			local _seenBombersBuf = {}
			local BOMBER_RADIUS_DEFAULT_COLOR = c3rgb(255, 100, 0)
			local BOMBER_RADIUS_TEAMMATE_COLOR = c3rgb(255, 255, 0)
			local BOMBER_RADIUS_SELF_COLOR = c3rgb(255, 0, 0)
			local BOMBER_RADIUS_ROTATION = CFrame.Angles(0, 0, mathRad(90))
			local function getBomberRadiusPart(model)
				if not model then
					return nil
				end
				return model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
			end
			local function ensureBomberRadiusVisual(model)
				local visual = BomberRadiusVisuals[model]
				if visual and visual.Parent then
					return visual
				end
				local visual_s1 = Instance.new("Part")
				local _sc3 = _G.getRandomStealthName and _G.getRandomStealthName()
				visual_s1.Name = _sc3 or "RadVis_" .. math.random(10000, 99999)
				visual_s1.Shape = Enum.PartType.Cylinder
				visual_s1.Size = v3new(0.2, BOMBER_SAFE_RADIUS * 2, BOMBER_SAFE_RADIUS * 2)
				visual_s1.Anchored = true
				visual_s1.CanCollide = false
				visual_s1.Transparency = 0
				visual_s1.Material = Enum.Material.Neon
				visual_s1.Color = BOMBER_RADIUS_DEFAULT_COLOR
				visual_s1.Parent = Workspace
				BomberRadiusVisuals[model] = visual_s1
				return visual_s1
			end
			local function getBomberRadiusColor(model)
				if BOMBER_SAFE_SELF and isBomberNearSelf(model, BOMBER_SAFE_RADIUS) then
					return BOMBER_RADIUS_SELF_COLOR
				end
				if BOMBER_SAFE_TEAMMATES and isBomberNearTeammate(model, BOMBER_SAFE_RADIUS) then
					return BOMBER_RADIUS_TEAMMATE_COLOR
				end
				return BOMBER_RADIUS_DEFAULT_COLOR
			end
			local function updateBomberRadiusVisualForModel(model)
				local _sc1_s1 = not model or not model:IsA("Model")
				if _sc1_s1 or GetZombieTypeFromModel(model) ~= "Bomber" then
					return
				end
				_seenBombersBuf[model] = true
				local bomberPart = getBomberRadiusPart(model)
				if not bomberPart then
					return
				end
				local bomberPos = bomberPart.Position
				local visual = ensureBomberRadiusVisual(model)
				visual.Size = v3new(0.2, BOMBER_SAFE_RADIUS * 2, BOMBER_SAFE_RADIUS * 2)
				visual.CFrame = cfNew(bomberPos.X, bomberPos.Y - 3, bomberPos.Z) * BOMBER_RADIUS_ROTATION
				visual.Color = getBomberRadiusColor(model)
			end
			local function scanBomberRadiusVisuals(zombiesFolder)
				local _ipArr56 = zombiesFolder:GetChildren()
				for _ipI56 = 1, #_ipArr56 do
					local topChild = _ipArr56[_ipI56]
					if topChild:IsA("Folder") then
						local _ipArr57 = topChild:GetChildren()
						for _ipI57 = 1, #_ipArr57 do
							updateBomberRadiusVisualForModel(_ipArr57[_ipI57])
						end
					else
						updateBomberRadiusVisualForModel(topChild)
					end
				end
			end
			local function cleanupBomberRadiusVisuals()
				for model, visual in pairs(BomberRadiusVisuals) do
					if not _seenBombersBuf[model] or not model or not model.Parent then
						pcall(function()
							visual:Destroy()
						end)
						BomberRadiusVisuals[model] = nil
					end
				end
			end
			local function updateBomberRadiusVisuals()
				local results = table.pack(pcall(function()
					if not BOMBER_VISUALIZE_RADIUS then
						return
					end
					local zombiesFolder = Workspace:FindFirstChild("Zombies")
					if not zombiesFolder then
						return
					end
					-- Reuse buffer instead of creating new table every call
					table.clear(_seenBombersBuf)
					scanBomberRadiusVisuals(zombiesFolder)
					cleanupBomberRadiusVisuals()
				end))
				if not results[1] then
					error(results[2], 0)
				end
				return _tableUnpack(results, 2, results.n)
			end
			local bomberVisualizationRunning = false
			local bomberVisualizationThread
			local function stopBomberVisualization()
				bomberVisualizationRunning = false
				if bomberVisualizationThread then
					pcall(function()
						task.cancel(bomberVisualizationThread)
					end)
					bomberVisualizationThread = nil
				end
			end
			_G.KatchiStopBomberVisualization = stopBomberVisualization
			local function startBomberVisualization()
				if bomberVisualizationThread then
					return
				end
				bomberVisualizationRunning = true
				bomberVisualizationThread = task.spawn(function()
					task.wait(0.1)
					-- Small yield so enabling stays responsive without startup spam
					while bomberVisualizationRunning and BOMBER_VISUALIZE_RADIUS do
						pcall(updateBomberRadiusVisuals)
						task.wait(0.5)
					end
					-- Update at normal rate when active
					bomberVisualizationThread = nil
				end)
			end
			_G.KatchiStartBomberVisualization = startBomberVisualization
			-- Helper: Check if zombie is still spawning (skip if State == "Spawn")
			local function isZombieSpawning(model)
				if not model then
					return false
				end
				-- Check direct State on model (workspace.Zombies.ZombieName.State)
				local state = model:FindFirstChild("State")
				if state and state:IsA("StringValue") and state.Value == "Spawn" then
					return true
				end
				-- Also check Agent.State (for some zombie types)
				local agent = model:FindFirstChild("Agent")
				if agent then
					local agentState = agent:FindFirstChild("State")
					if agentState and agentState:IsA("StringValue") and agentState.Value == "Spawn" then
						return true
					end
				end
				return false
			end
			local _nearestSelBuf = {}
			local _saCandParts = {}
			local _saCandModels = {}
			local _saCandTypes = {}
			local _saCandDistSq = {}
			local _saCandPos = {}
			local MAX_LOS_CHECKS_PER_SCAN = 3
			local function getNearestSelectedZombie(range, selectionList, useFovFlag, fovChecker)
				local results = table.pack(pcall(function()
					range = range or MAX_TARGET_RANGE
					local rangeSq = range * range
					local cam = Workspace.CurrentCamera
					local originPos
					if LocalPlayer and LocalPlayer.Character and LocalPlayer.Character.Parent then
						local head = LocalPlayer.Character:FindFirstChild("Head")
						if head and head:IsA("BasePart") then
							originPos = head.Position
						end
					end
					if not originPos and cam then
						originPos = cam.CFrame.Position
					end
					if not originPos then
						return nil, nil, nil
					end
					local baseIgnore = buildBaseIgnore()
					local bestPart, bestDistSq, bestModel, bestType = nil, rangeSq + EPS, nil, nil
					-- PERF FIX: Reuse pre-allocated sel buffer; clear it without creating a new table
					local sel = _nearestSelBuf
					table.clear(sel)
					local _sc2 = selectionList
					local _sc2_s1 = if selectionList then _sc2 else SelectedShootTypes
					local selection = _sc2_s1
					if type(_sc2_s1) == "table" then
						local hasArrayValues = false
						local _ipArr58 = selection
						for _ipI58 = 1, #selection do
							local t = _ipArr58[_ipI58]
							sel[t] = true
							hasArrayValues = true
						end
						if not hasArrayValues then
							for t, enabled in pairs(selection) do
								if enabled then
									sel[t] = true
								end
							end
						end
					end
					if not next(sel) then
						return nil, nil, nil
					end
					-- choose FOV config (defaults to auto-shoot FOV)
					local useFov = useFovFlag ~= nil and useFovFlag or USE_FOV
					local fovFunc = fovChecker or isWorldPosInFov
					-- Scan real zombies using a short-lived flattened cache.
					local zombieModels, zombieModelCount = getCachedZombieModels()
					if zombieModelCount == 0 then
						return nil, nil, nil
					end
					local candCount = 0
					local function collectModel(model)
						local _sc4_s1 = not model or not model.Parent
						if _sc4_s1 or not model:IsA("Model") then
							return
						end
						-- Skip zombies that are still spawning
						if isZombieSpawning(model) then
							return
						end
						-- Use GetZombieTypeFromModel which checks GetAttribute("Type") first
						local matchedType = GetZombieTypeFromModel(model)
						-- Check if this zombie type is selected
						if not (matchedType and sel[matchedType]) then
							return
						end
						-- Check bomber safety before targeting (skip if too close to teammate/self)
						if shouldSkipBomberForSafety(model, matchedType) then
							return
						end
						local aimPart = findBestAimPart(model)
						if not (aimPart and aimPart:IsA("BasePart")) then
							return
						end
						local aimPos = getAimPosition(aimPart)
						if not aimPos then
							return
						end
						local offset = aimPos - originPos
						local dSq = offset.X * offset.X + offset.Y * offset.Y + offset.Z * offset.Z
						if dSq > rangeSq + EPS then
							return
						end
						if useFov and not fovFunc(aimPos) then
							return
						end
						candCount += 1
						_saCandParts[candCount] = aimPart
						_saCandModels[candCount] = model
						_saCandTypes[candCount] = matchedType
						_saCandDistSq[candCount] = dSq
						_saCandPos[candCount] = aimPos
					end
					for i = 1, zombieModelCount do
						collectModel(zombieModels[i])
					end
					if candCount == 0 then
						return nil, nil, nil
					end
					-- Closest-first insertion sort on the parallel buffers.
					for i = 2, candCount do
						local p, m, t, d = _saCandParts[i], _saCandModels[i], _saCandTypes[i], _saCandDistSq[i]
						local j = i - 1
						while j >= 1 and _saCandDistSq[j] > d do
							_saCandParts[j + 1] = _saCandParts[j]
							_saCandModels[j + 1] = _saCandModels[j]
							_saCandTypes[j + 1] = _saCandTypes[j]
							_saCandDistSq[j + 1] = _saCandDistSq[j]
							j -= 1
						end
						_saCandParts[j + 1] = p
						_saCandModels[j + 1] = m
						_saCandTypes[j + 1] = t
						_saCandDistSq[j + 1] = d
					end
					for i = 1, mathMin(candCount, MAX_LOS_CHECKS_PER_SCAN) do
						if hasClearShotOnPart(originPos, _saCandParts[i], _saCandModels[i], baseIgnore, _saCandPos[i]) then
							bestPart, bestDistSq, bestModel, bestType = _saCandParts[i], _saCandDistSq[i], _saCandModels[i], _saCandTypes[i]
							break
						end
					end
					return bestPart, bestModel, bestType
				end))
				if not results[1] then
					error(results[2], 0)
				end
				return _tableUnpack(results, 2, results.n)
			end
			local _autoSaveCandidatePlayersBuf = {}
			local _autoSaveCandidateRootsBuf = {}
			local _autoSaveCandidateCount = 0
			local _autoSaveCandidateCacheTime = -mathHuge
			local AUTO_SAVE_CANDIDATE_CACHE_TTL = 0.1
			local function isPlayerGrabbedOrPinned(userStates)
				if not userStates then
					return false
				end
				local grabbedVal = userStates:FindFirstChild("Grabbed")
				local pinVal = userStates:FindFirstChild("Pin")
				local grabbed = (grabbedVal and tonumber(grabbedVal.Value) or 0) ~= 0
				local pinnedVal = pinVal and pinVal.Value or ""
				return grabbed
					or (pinnedVal == "RunnerAttack" or pinnedVal == "RunnerClaw" or pinnedVal == "RunnerVomit")
			end
			local function collectAutoSaveCandidates(originPos, wsPlayersFolder, baseIgnore)
				local now = time()
				if now - _autoSaveCandidateCacheTime < AUTO_SAVE_CANDIDATE_CACHE_TTL then
					return _autoSaveCandidatePlayersBuf, _autoSaveCandidateRootsBuf, _autoSaveCandidateCount
				end
				local count = 0
				local otherPlayers = getCachedPlayers(false)
				for i = 1, #otherPlayers do
					local player = otherPlayers[i]
					local shouldSavePlayer = true
					if #AutoSaveWhitelist > 0 then
						shouldSavePlayer = false
						local _ipArr59 = AutoSaveWhitelist
						for _ipI59 = 1, #AutoSaveWhitelist do
							local name = _ipArr59[_ipI59]
							if player.Name == name or player.DisplayName == name then
								shouldSavePlayer = true
								break
							end
						end
					end
					if shouldSavePlayer then
						local playerFolder = wsPlayersFolder:FindFirstChild(player.Name)
						if isPlayerGrabbedOrPinned(playerFolder and playerFolder:FindFirstChild("UserStates")) then
							local character = player.Character
							local _sc2 = character and character:FindFirstChildOfClass("Humanoid")
							local humanoid = _sc2
							if _sc2 and humanoid.Health >= 1 and character and character:IsA("Model") then
								local playerRoot = character:FindFirstChild("HumanoidRootPart")
								if playerRoot and playerRoot:IsA("BasePart") then
									local hasClearToPlayer = hasClearShotOnPart(originPos, playerRoot, character, baseIgnore)
									if hasClearToPlayer then
										count = count + 1
										_autoSaveCandidatePlayersBuf[count] = player
										_autoSaveCandidateRootsBuf[count] = playerRoot
									end
								end
							end
						end
					end
				end
				for i = count + 1, #_autoSaveCandidatePlayersBuf do
					_autoSaveCandidatePlayersBuf[i] = nil
				end
				for i = count + 1, #_autoSaveCandidateRootsBuf do
					_autoSaveCandidateRootsBuf[i] = nil
				end
				_autoSaveCandidateCount = count
				_autoSaveCandidateCacheTime = now
				return _autoSaveCandidatePlayersBuf, _autoSaveCandidateRootsBuf, _autoSaveCandidateCount
			end
			local function getNearestZombieToSavePlayer(range)
				-- (unchanged from original)
				local cam = Workspace.CurrentCamera
				local originPos
				if LocalPlayer and LocalPlayer.Character and LocalPlayer.Character.Parent then
					local head = LocalPlayer.Character:FindFirstChild("Head")
					if head and head:IsA("BasePart") then
						originPos = head.Position
					end
				end
				if not originPos and cam then
					originPos = cam.CFrame.Position
				end
				if not originPos then
					return nil, nil, nil
				end
				local wsPlayersFolder = Workspace:FindFirstChild("Players")
				local zombiesFolder = Workspace:FindFirstChild("Zombies")
				if not wsPlayersFolder or not zombiesFolder then
					return nil, nil, nil
				end
				local baseIgnore = buildBaseIgnore()
				local candidatePlayers, candidateRoots, candidateCount = collectAutoSaveCandidates(originPos, wsPlayersFolder, baseIgnore)
				if candidateCount == 0 then
					return nil, nil, nil
				end
				local bestZombieTorso, bestZombieModel, bestPlayer, bestDist = nil, nil, nil, range + EPS
				local zombieModels, zombieModelCount = getCachedZombieModels()
				local function checkZombieModel(model)
					local _sc2_s1 = not model or not model.Parent
					if _sc2_s1 or not model:IsA("Model") then
						return
					end
					if isZombieSpawning(model) then
						return
					end
					local _sc3_s1 = model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
					local _sc3_s2 = _sc3_s1 or model:FindFirstChild("HumanoidRootPart")
					local zombieTorso = _sc3_s2
					if _sc3_s2 and zombieTorso:IsA("BasePart") then
						local zombiePos = getAimPosition(zombieTorso, { skipPrediction = true })
						for i = 1, candidateCount do
							local player = candidatePlayers[i]
							local playerRoot = candidateRoots[i]
							if player and playerRoot and playerRoot.Parent then
								local d = (zombiePos - playerRoot.Position).Magnitude
								if d <= range + EPS and d < bestDist then
									local hasClearToZombie = hasClearShotOnPart(originPos, zombieTorso, model, baseIgnore)
									if hasClearToZombie then
										bestZombieTorso = zombieTorso
										bestZombieModel = model
										bestPlayer = player
										bestDist = d
									end
								end
							end
						end
					end
				end
				for i = 1, zombieModelCount do
					checkZombieModel(zombieModels[i])
				end
				-- If no result from real zombies, fallback to Camera folder
				if not bestZombieTorso then
					local camFolder = Workspace:FindFirstChild("Camera")
					if camFolder then
						local cameraModels = camFolder:GetChildren()
						for i = 1, candidateCount do
							local player = candidatePlayers[i]
							local playerRoot = candidateRoots[i]
							if not (player and playerRoot and playerRoot.Parent) then
								continue
							end
							for j = 1, #cameraModels do
								local model = cameraModels[j]
								if not (model:IsA("Model") and model.Name == "m_Zombie") then
									continue
								end
								-- Skip zombies that are still spawning
								if isZombieSpawning(model) then
									continue
								end
								local _sc4_s1 = model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
								local zombieTorso = _sc4_s1
								if _sc4_s1 and zombieTorso:IsA("BasePart") then
									local zombiePos = getAimPosition(zombieTorso, { skipPrediction = true })
									local d = (zombiePos - playerRoot.Position).Magnitude
									if d <= range + EPS and d < bestDist then
										local hasClearToZombie = hasClearShotOnPart(originPos, zombieTorso, model, baseIgnore)
										if hasClearToZombie then
											bestZombieTorso = zombieTorso
											bestZombieModel = model
											bestPlayer = player
											bestDist = d
										end
									end
								end
							end
						end
					end
				end
				return bestZombieTorso, bestZombieModel, bestPlayer
			end
			-- ShotsLoaded helper, findRemote, reload/watch functions (unchanged)
			local function getShotsLoadedForTool(tool)
				if not tool then
					return 0
				end
				local s = tool:FindFirstChild("ShotsLoaded")
				local _sc1 = s
				if s then
					_sc1 = s:IsA("IntValue") or s:IsA("NumberValue")
				end
				if _sc1 then
					return s.Value
				end
				local wsPlayersFolder = Workspace:FindFirstChild("Players")
				if not wsPlayersFolder then
					return 0
				end
				local playerFolder = wsPlayersFolder:FindFirstChild(LocalPlayer.Name)
				if not playerFolder then
					return 0
				end
				local toolFolder = playerFolder:FindFirstChild(tool.Name)
				if not toolFolder then
					return 0
				end
				local shots = toolFolder:FindFirstChild("ShotsLoaded")
				local _sc3 = shots
				if shots then
					_sc3 = shots:IsA("IntValue") or shots:IsA("NumberValue")
				end
				if _sc3 then
					return shots.Value
				end
				return 0
			end
			local function findRemoteForTool(tool)
				return getToolRemote(tool)
			end
			-- Special reload handlers for specific gun types
			local function spamReloadUntil(tool, targetShots, useStartReload)
				if not tool then
					return
				end
				if reloadInProgress[tool] then
					return
				end
				reloadInProgress[tool] = true
				local shots = getShotsLoadedForTool(tool)
				if not (targetShots > 2 and shots < targetShots or shots == 0) and targetShots <= 2 and shots ~= 0 then
					reloadInProgress[tool] = nil
					return
				end
				if targetShots > 2 and shots >= targetShots then
					reloadInProgress[tool] = nil
					return
				end
				local remote = getToolRemote(tool)
				if not remote then
					reloadInProgress[tool] = nil
					return
				end
				if useStartReload then
					pcall(function()
						remote:FireServer("StartReload")
					end)
					task.wait(0.1)
				end
				local attempts, maxAttempts = 0, 50
				while attempts < maxAttempts do
					if getShotsLoadedForTool(tool) >= targetShots then
						reloadInProgress[tool] = nil
						if tool and tool.Parent == LocalPlayer.Character then
							pcall(function()
								tool.Parent = LocalPlayer.Backpack
							end)
							task.wait(0.02)
							pcall(function()
								tool.Parent = LocalPlayer.Character
							end)
							task.wait(0.1)
						end
						return
					end
					pcall(function()
						remote:FireServer("Reload")
					end)
					task.wait(0.05)
					attempts = attempts + 1
				end
				reloadInProgress[tool] = nil
			end
			local function reloadNockGun(tool)
				-- Nock Gun: StartReload, then spam Reload until ShotsLoaded reaches 7 (only if under 7)
				return spamReloadUntil(tool, 7, true)
			end
			local function reloadDoubleBarrelPistol(tool)
				-- Double Barrel Pistol: spam Reload until ShotsLoaded reaches 2 (only if at 0)
				return spamReloadUntil(tool, 2, false)
			end
			local function reloadHorseArtilleryPistol(tool)
				-- Horse Artillery Pistol: StartReload, then spam Reload until ShotsLoaded reaches 2 (only if at 0)
				return spamReloadUntil(tool, 2, true)
			end
			local function quickUnequipReequip(tool)
				-- Quickly move tool from Character to Backpack and back
				if not tool or not tool.Parent then
					return
				end
				task.spawn(function()
					pcall(function()
						-- Move to Backpack
						tool.Parent = LocalPlayer.Backpack
					end)
					task.wait(0.02)
					-- Very fast unequip
					pcall(function()
						-- Move back to Character
						tool.Parent = LocalPlayer.Character
					end)
				end)
			end
			local function reloadNormalGun(tool)
				-- All other guns: just fire Reload once
				if not tool then
					return
				end
				-- Prevent overlapping reloads for the same tool
				if reloadInProgress[tool] then
					return
				end
				reloadInProgress[tool] = true
				local remote = getToolRemote(tool)
				if not remote then
					reloadInProgress[tool] = nil
					return
				end
				pcall(function()
					remote:FireServer("Reload")
				end)
				-- When ShotsLoaded reaches 1, unequip and re-equip the gun
				task.wait(0.2)
				local shots = getShotsLoadedForTool(tool)
				if shots == 1 then
					quickUnequipReequip(tool)
				end
				reloadInProgress[tool] = nil
			end
			local ReloadStrategies
			local function tryReloadTool(tool)
				if not tool then
					return
				end
				if not AUTO_RELOAD_ENABLED then
					return
				end
				if not isGun(tool) then
					return
				end
				if not ReloadStrategies then
					ReloadStrategies = { ["Nock Gun"] = { fn = reloadNockGun, emptyOnly = false, target = 7 },
						["Double Barrel Pistol"] = { fn = reloadDoubleBarrelPistol, emptyOnly = true },
						["Horse Artillery Pistol"] = { fn = reloadHorseArtilleryPistol, emptyOnly = true }
					}
				end
				local shots = getShotsLoadedForTool(tool)
				local strat = ReloadStrategies[tool.Name]
				if strat and (strat.emptyOnly and shots == 0 or not strat.emptyOnly and shots < strat.target)
					or not strat and shots == 0
				then
					local _sc4 = strat
					local spawn = task.spawn
					if strat then
						local task_v1 = task
						_sc4 = strat.fn
					end
					spawn(_sc4 or reloadNormalGun, tool)
				end
			end
			local function disconnectAllToolWatches()
				for tool, conn in pairs(toolShotConnections) do
					pcall(function()
						conn:Disconnect()
					end)
					toolShotConnections[tool] = nil
				end
				-- Clear watchedTools so they can be re-watched if re-enabled
				table.clear(watchedTools)
			end
			local function watchShotsForTool(tool)
				if not tool then
					return
				end
				if not isGun(tool) then
					return
				end
				if watchedTools[tool] then
					return
				end
				-- LAG FIX: Do not attach shot watchers if Auto Reload is disabled
				if not AUTO_RELOAD_ENABLED then
					return
				end
				watchedTools[tool] = true
				local function attach(shotsObj, reloadRemote)
					if not shotsObj then
						return
					end
					local prevVal = shotsObj.Value ~= nil and shotsObj.Value or 0
					-- Initial check: reload if below threshold for this gun
					if AUTO_RELOAD_ENABLED and reloadRemote then
						pcall(tryReloadTool, tool)
					end
					local reloadDebounce = false
					local conn = shotsObj.Changed:Connect(function()
						local v = shotsObj.Value
						if AUTO_RELOAD_ENABLED
							and type(v) == "number"
							and type(prevVal) == "number"
							and v > prevVal
						then
							-- PERFORMANCE FIX: Cap notification spawns to prevent burst if value jumps significantly
							local notifyCount = mathMin(v - prevVal, 3)
							for _ = 1, notifyCount do
								task.spawn(notifyReload)
							end
						end
						if reloadRemote and not reloadDebounce then
							reloadDebounce = true
							if AUTO_RELOAD_ENABLED then
								pcall(tryReloadTool, tool)
							end
							task.delay(1.2, function()
								reloadDebounce = false
							end)
						end
						prevVal = v
					end)
					-- LAG FIX: Store connection for mass cleanup
					toolShotConnections[tool] = conn
					tool.AncestryChanged:Connect(function(_, parent)
						if not parent and conn then
							conn:Disconnect()
							toolShotConnections[tool] = nil
						end
					end)
				end
				local shotsInst = tool:FindFirstChild("ShotsLoaded")
				local remoteInst = tool:FindFirstChild("RemoteEvent")
				local _sc1 = shotsInst
				if shotsInst then
					_sc1 = shotsInst:IsA("IntValue") or shotsInst:IsA("NumberValue")
				end
				if _sc1 then
					attach(shotsInst, remoteInst)
					return
				end
				local wsPlayersFolder = Workspace:FindFirstChild("Players")
				if not wsPlayersFolder then
					return
				end
				local playerFolder = wsPlayersFolder:FindFirstChild(LocalPlayer.Name)
				if not playerFolder then
					return
				end
				local toolFolder = playerFolder:FindFirstChild(tool.Name)
				local serverRemote = toolFolder and toolFolder:FindFirstChild("RemoteEvent") or remoteInst
				if toolFolder then
					local shots = toolFolder:FindFirstChild("ShotsLoaded")
					local _sc4 = shots
					if shots then
						_sc4 = shots:IsA("IntValue") or shots:IsA("NumberValue")
					end
					if _sc4 then
						attach(shots, serverRemote)
						return
					end
				end
			end
			-- Smoothing + animation helpers - improved with smoother easing
			local _smoothLookQueue = {}
			local _smoothLookConn
			local function _smoothLookStep()
				if #_smoothLookQueue == 0 then
					if _smoothLookConn then
						_smoothLookConn:Disconnect()
						_smoothLookConn = nil
					end
					return
				end
				local now = time()
				for i = #_smoothLookQueue, 1, -1 do
					local entry = _smoothLookQueue[i]
					local rootPart = entry.rootPart
					if not rootPart or not rootPart.Parent then
						table.remove(_smoothLookQueue, i)
						continue
					end
					local t = mathClamp((now - entry.start) / entry.duration, 0, 1)
					local curPos
					pcall(function()
						curPos = entry.getPosFunc()
					end)
					if not curPos then
						curPos = entry.initTarget
					end
					local desired = cfNew(rootPart.Position, v3new(curPos.X, rootPart.Position.Y, curPos.Z))
					local smoothT = entry.easeInOutQuint(t)
					local lerped = entry.startCFrame:Lerp(desired, smoothT)
					local safeCFrame = cfNew(rootPart.Position, rootPart.Position + lerped.LookVector)
					pcall(function()
						rootPart.CFrame = safeCFrame
					end)
					if t >= 1 then
						local finalPos
						pcall(function()
							finalPos = entry.getPosFunc()
						end)
						if finalPos then
							pcall(function()
								rootPart.CFrame = cfNew(rootPart.Position, rootPart.Position
									+ cfNew(rootPart.Position, v3new(finalPos.X, rootPart.Position.Y, finalPos.Z)).LookVector)
							end)
						end
						table.remove(_smoothLookQueue, i)
					end
				end
			end
			local function _ensureSmoothLookConn()
				if _smoothLookConn then
					return
				end
				_smoothLookConn = RunService.RenderStepped:Connect(_smoothLookStep)
			end
			local function smoothLookAtDynamic(rootPart, getPosFunc, duration)
				if not rootPart or not getPosFunc then
					return
				end
				local ok, initTarget = pcall(getPosFunc)
				if not ok or not initTarget then
					return
				end
				local function easeInOutQuint(t)
					if t < 0.5 then
						return 16 * t * t * t * t * t
					end
					local f = 2 * t - 2
					return 0.5 * f * f * f * f * f + 1
				end
				table.insert(_smoothLookQueue, { rootPart = rootPart, getPosFunc = getPosFunc, duration = duration, start = time(),
					startCFrame = rootPart.CFrame, initTarget = initTarget, easeInOutQuint = easeInOutQuint
				})
				_ensureSmoothLookConn()
			end
			local animationCache = setmetatable({}, { __mode = "v" })
			local animationCacheLastClean = 0
			local function playAnimation(animId, animator)
				if not animId or not animator then
					return nil
				end
				local cacheKey = animId .. tostring(animator)
				-- Periodic cache cleanup (every 30 seconds)
				local now = time()
				if now - animationCacheLastClean > 30 then
					animationCacheLastClean = now
					for key, track in pairs(animationCache) do
						if not track or not track.IsPlaying then
							animationCache[key] = nil
						end
					end
				end
				-- Check cache first
				if animationCache[cacheKey] and animationCache[cacheKey].Parent then
					local track = animationCache[cacheKey]
					if track.IsPlaying then
						track:Stop(0.02)
					end
					track:Play(0.02, 1, 1)
					return track
				end
				local anim = Instance.new("Animation")
				anim.AnimationId = animId
				local track
				local ok = pcall(function()
					track = animator:LoadAnimation(anim)
				end)
				anim:Destroy()
				if not ok or not track then
					return nil
				end
				track.Priority = Enum.AnimationPriority.Action
				track:Play(0.02, 1, 1)
				animationCache[cacheKey] = track
				return track
			end
			-- aimThenShootGun  Uses animations (Aim, Aiming, Fire) + remote:FireServer("Fire") with silent aim hooks
			local function aimThenShootGun(targetModel, initialPart, tool, isPlayerTarget, savedPlayer)
				if not targetModel or not targetModel.Parent then
					return
				end
				local _sc2_s1 = not initialPart or not initialPart.Parent
				if _sc2_s1 or not initialPart:IsA("BasePart") then
					return
				end
				local _sc3_s1 = not tool or not tool.Parent
				if _sc3_s1 or not tool:IsDescendantOf(LocalPlayer.Character) then
					return
				end
				if not isGun(tool) then
					return
				end
				-- Bomber safety: abort if targeting a bomber that's near me or teammates
				local zombieType = GetZombieTypeFromModel and GetZombieTypeFromModel(targetModel) or nil
				if zombieType == "Bomber" and shouldSkipBomberForSafety(targetModel, zombieType) then
					return
				end
				local char = LocalPlayer.Character
				if not char then
					return
				end
				local humanoid = char:FindFirstChildOfClass("Humanoid")
				if not humanoid then
					return
				end
				local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
				pcall(watchShotsForTool, tool)
				local remote = tool:FindFirstChild("RemoteEvent") or findRemoteForTool(tool)
				-- Discover animations from tool
				local animFolder = tool:FindFirstChild("Animations")
				local animAId, animBId, fireAnimId
				if animFolder then
					local aim = animFolder:FindFirstChild("Aim")
					local aiming = animFolder:FindFirstChild("Aiming")
					local fire = animFolder:FindFirstChild("Fire")
					if aim and aim:IsA("Animation") then
						animAId = aim.AnimationId
					end
					if aiming and aiming:IsA("Animation") then
						animBId = aiming.AnimationId
					end
					if fire and fire:IsA("Animation") then
						fireAnimId = fire.AnimationId
					end
				end
				-- Fallback animation IDs
				animAId = animAId or "rbxassetid://83511222574103"
				animBId = animBId or "rbxassetid://136849639865723"
				-- Origin function
				local function getAimOrigin()
					if LocalPlayer and LocalPlayer.Character and LocalPlayer.Character.Parent then
						local head = LocalPlayer.Character:FindFirstChild("Head")
						if head and head:IsA("BasePart") then
							return head.Position
						end
					end
					local cam = Workspace.CurrentCamera
					if cam then
						return cam.CFrame.Position
					end
					return nil
				end
				local currentTargetPart = initialPart
				local currentTargetModel = targetModel
				-- Helper to resolve aim position (with prediction for zombies, without for players)
				local function resolveAimPos(part)
					local _sc8_s1 = not part or not part.Parent
					if _sc8_s1 or not part:IsA("BasePart") then
						return nil
					end
					if isPlayerTarget then
						return getAimPosition(part, { skipPrediction = true })
					end
					return getAimPosition(part)
				end
				-- Wall check
				local origin = getAimOrigin()
				if CHECK_WALLS and origin and currentTargetPart and currentTargetPart.Parent then
					local baseIgnore = buildBaseIgnore()
					local hasClear = hasClearShotOnPart(origin, currentTargetPart, currentTargetModel, baseIgnore)
					if not hasClear then
						return
					end
				end
				-- Check zombie still alive
				local _sc9 = currentTargetModel and currentTargetModel:FindFirstChildOfClass("Humanoid")
				local finalHum = _sc9
				if _sc9 and finalHum.Health and finalHum.Health < 1 then
					return
				end
				-- Final bomber safety check right before firing
				if zombieType == "Bomber" and shouldSkipBomberForSafety(currentTargetModel, zombieType) then
					return
				end
				-- Set silent aim target so hooks redirect Mouse.Hit/Target/Raycast
				autoShootCurrentTarget = currentTargetPart
				autoShootCurrentModel = currentTargetModel
				autoShootActive = true
				-- Animation tracks
				local trackB, fireTrack
				-- Shared abort path: stop the aiming pose and release the silent-aim target
				local function abortShot()
					if trackB and trackB.IsPlaying then
						pcall(function()
							trackB:Stop(0.1)
						end)
					end
					autoShootActive = false
					autoShootCurrentTarget = nil
					autoShootCurrentModel = nil
				end
				-- Calculate timing based on AUTO_SHOOT_DELAY
				local totalDelay = AUTO_SHOOT_DELAY or 0.5
				local rotationTime = mathMax(totalDelay * 0.7, 0.2)
				-- Start Aim animation (trackA)
				local trackA = playAnimation(animAId, animator)
				-- Smooth rotation to target
				local root = char:FindFirstChild("HumanoidRootPart")
				if root then
					local originalAutoRotate = humanoid.AutoRotate
					humanoid.AutoRotate = false
					local function getPosFunc()
						if currentTargetPart and currentTargetPart.Parent then
							return resolveAimPos(currentTargetPart)
						end
						return nil
					end
					-- Start rotation in parallel
					task.spawn(function()
						pcall(function()
							smoothLookAtDynamic(root, getPosFunc, rotationTime)
						end)
					end)
					-- Wait for Aim animation to finish briefly
					task.wait(0.15)
					-- Stop trackA and start trackB (Aiming pose)
					if trackA and trackA.IsPlaying then
						pcall(function()
							trackA:Stop(0.1)
						end)
					end
					trackB = playAnimation(animBId, animator)
					-- Wait remaining time for the total delay
					local remainingWait = totalDelay - 0.15 - 0.03
					if remainingWait > 0 then
						task.wait(remainingWait)
					end
					humanoid.AutoRotate = originalAutoRotate
				end
				-- Wait for shots to be loaded
				local WAIT_TIMEOUT = 3
				local waited = 0
				local POLL_INTERVAL = 0.06
				local shotsNow = getShotsLoadedForTool(tool)
				while (not shotsNow or shotsNow < 1) and waited < WAIT_TIMEOUT do
					if not tool or not tool.Parent then
						break
					end
					local _sc15 = USER_AUTO_SHOOT_TOGGLE
					if not (if USER_AUTO_SHOOT_TOGGLE then _sc15 else AUTO_SAVE_PLAYERS_ENABLED) then
						break
					end
					task.wait(POLL_INTERVAL)
					waited = waited + POLL_INTERVAL
					shotsNow = getShotsLoadedForTool(tool)
				end
				local _sc14 = not shotsNow
				_sc14 = _sc14 or shotsNow < 1
				if _sc14 then
					abortShot()
					return
				end
				-- Final checks before firing
				local _sc15 = not currentTargetPart
				_sc15 = _sc15 or not currentTargetPart.Parent
				if _sc15 then
					abortShot()
					return
				end
				if not currentTargetModel or not currentTargetModel.Parent then
					abortShot()
					return
				end
				local hum = currentTargetModel:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health and hum.Health < 1 then
					abortShot()
					return
				end
				-- Play Fire animation
				if fireAnimId then
					fireTrack = playAnimation(fireAnimId, animator)
				end
				-- Fire the remote
				pcall(function()
					local modelRef = char:FindFirstChild("Model") or char
					local t = Workspace:GetServerTimeNow()
					local aimPos = resolveAimPos(currentTargetPart)
					if remote and aimPos then
						remote:FireServer("Fire", modelRef, aimPos, t)
					end
				end)
				-- Cleanup
				if fireTrack then
					task.delay(0.35, function()
						pcall(function()
							fireTrack:Stop(0.07)
						end)
					end)
				end
				if trackB and trackB.IsPlaying then
					pcall(function()
						trackB:Stop(0.1)
					end)
				end
				task.delay(0.1, function()
					autoShootActive = false
					autoShootCurrentTarget = nil
					autoShootCurrentModel = nil
				end)
			end
			-- instantShootGun  Fires remote directly with silent aim (no animations for speed)
			local function instantShootGun(targetModel, initialPart, tool, skipPrediction)
				if not targetModel or not targetModel.Parent then
					return
				end
				local _sc2_s1 = not initialPart or not initialPart.Parent
				if _sc2_s1 or not initialPart:IsA("BasePart") then
					return
				end
				local _sc3_s1 = not tool or not tool.Parent
				if _sc3_s1 or not tool:IsDescendantOf(LocalPlayer.Character) then
					return
				end
				if not isGun(tool) then
					return
				end
				-- Bomber safety: abort if targeting a bomber that's near me or teammates
				local zombieType = GetZombieTypeFromModel and GetZombieTypeFromModel(targetModel) or nil
				if zombieType == "Bomber" and shouldSkipBomberForSafety(targetModel, zombieType) then
					return
				end
				pcall(watchShotsForTool, tool)
				local char = LocalPlayer.Character
				if not char then
					return
				end
				local _sc6 = LocalPlayer.Character
					and LocalPlayer.Character:FindFirstChild("Head")
					and LocalPlayer.Character.Head.Position
					or Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position
				local origin = _sc6
				if _sc6 and CHECK_WALLS then
					local baseIgnore = buildBaseIgnore()
					local hasClear = hasClearShotOnPart(origin, initialPart, targetModel, baseIgnore)
					if not hasClear then
						return
					end
				end
				-- additional check: alive
				if targetModel and not targetModel.Parent then
					return
				end
				local hum = targetModel and targetModel:FindFirstChildOfClass("Humanoid") or nil
				if hum and hum.Health and hum.Health < 1 then
					return
				end
				-- Set silent aim flags so hooks redirect Mouse.Hit/Target/Raycast
				autoShootCurrentTarget = initialPart
				autoShootCurrentModel = targetModel
				autoShootActive = true
				-- Get aim position
				local aimPos = getAimPosition(initialPart, skipPrediction and { skipPrediction = true })
					or initialPart.Position
				aimPos = aimPos + Vector3.new((math.random() - 0.5) * 0.1, (math.random() - 0.5) * 0.1, (math.random() - 0.5) * 0.1)
				-- Fire the remote directly
				pcall(function()
					local _sc14_s1 = tool:FindFirstChild("RemoteEvent") or findRemoteForTool(tool)
					local remote = _sc14_s1
					local modelRef = char:FindFirstChild("Model") or char
					local t = Workspace:GetServerTimeNow()
					if _sc14_s1 and initialPart and initialPart.Parent then
						remote:FireServer("Fire", modelRef, aimPos, t)
					end
				end)
				-- Clear flags
				task.delay(0.05, function()
					autoShootActive = false
					autoShootCurrentTarget = nil
					autoShootCurrentModel = nil
				end)
			end
			-- Cleanup function for profile load
			local function cleanupConnections()
				local _ipArr60 = activeConnections
				for _ipI60 = 1, #activeConnections do
					local conn = _ipArr60[_ipI60]
					pcall(function()
						conn:Disconnect()
					end)
				end
				activeConnections = {}
				watchedTools = setmetatable({}, { __mode = "k" })
				isAiming = false
				-- FIX: Clear base ignore cache so stale character refs are released
				_baseIgnoreCache = nil
				_baseIgnoreCacheTime = -mathHuge
			end
			-- MAIN LOOP  updated to use selected types rather than bombers only
			local mainLoopRunning = false
			local mainLoopThread
			local function stopMainLoop()
				mainLoopRunning = false
				if mainLoopThread then
					pcall(function()
						task.cancel(mainLoopThread)
					end)
					mainLoopThread = nil
				end
				isAiming = false
				pcall(function()
					clearActiveTargetVisuals()
				end)
			end
			local function shouldRunMainLoop()
				local hasSelectedShootTypes = SelectedShootTypes and #SelectedShootTypes > 0
				local _sc2 = AUTO_RELOAD_ENABLED
				local _sc2_s1 = if AUTO_RELOAD_ENABLED then _sc2 else AUTO_SAVE_PLAYERS_ENABLED
				return _sc2_s1 or USER_AUTO_SHOOT_TOGGLE and hasSelectedShootTypes
			end
			local function targetHasClearLOS(targetPart, targetModel, customIgnore)
				if not CHECK_WALLS then
					return true
				end
				if not targetPart or not targetPart.Parent then
					return false
				end
				local originPos = getWallCheckOrigin()
				if not originPos then
					return true
				end
				local ignoreList = customIgnore or buildBaseIgnore()
				local ok, res = pcall(function()
					return hasClearShotOnPart(originPos, targetPart, targetModel, ignoreList)
				end)
				return ok and res
			end
			local function startMainLoop()
				if mainLoopThread then
					return
				end
				mainLoopRunning = true
				mainLoopThread = task.spawn(function()
					while mainLoopRunning do
						-- LAG FIX: Immediately break if we no longer need to run
						if not shouldRunMainLoop() then
							mainLoopRunning = false
							break
						end
						local okRun, errRun = pcall(function()
							-- FIX: Skip all work (FindFirstChildOfClass, isGun, etc.) when every feature is off
							if not USER_AUTO_SHOOT_TOGGLE
								and not AUTO_SAVE_PLAYERS_ENABLED
								and not AUTO_RELOAD_ENABLED
							then
								return
							end
							local _sc2 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
							local equippedTool = _sc2
							local _sc3 = _sc2 and isGun(equippedTool)
							local equippedIsGun = _sc3
							local shotsForEquipped = equippedTool and _sc3 and getShotsLoadedForTool(equippedTool) or 0
							-- Check if silent aim is handling targeting (don't auto-shoot if using silent aim)
							local usingSilentAimForZombies = SILENT_AIM_ENABLED
								and SilentAimSelectedTypes
								and #SilentAimSelectedTypes > 0
							local _sc7 = SILENT_AIM_ENABLED and SILENT_AIM_SAVE_PLAYERS_ENABLED
							-- Only auto-shoot if NOT using silent aim for that feature
							local shouldAutoShootZombies = USER_AUTO_SHOOT_TOGGLE and not usingSilentAimForZombies
							local shouldAutoSavePlayers = AUTO_SAVE_PLAYERS_ENABLED and not _sc7
							local effectiveAutoShoot = equippedTool ~= nil
								and equippedIsGun
								and shotsForEquipped >= 1
								and (shouldAutoShootZombies or shouldAutoSavePlayers)
							-- Attempt to auto-reload on equip if requested
							if AUTO_RELOAD_ENABLED and equippedTool and equippedIsGun then
								pcall(tryReloadTool, equippedTool)
							end
							if effectiveAutoShoot and not isAiming then
								local targetPart, targetModel, isPlayerTarget, savedPlayer = nil, nil, false, nil
								-- Save players ALWAYS first (use pcall to avoid crashes from unexpected runtime errors)
								if shouldAutoSavePlayers then
									local ok, zPart, zModel, pl = pcall(getNearestZombieToSavePlayer, MAX_SAVE_PLAYERS_RANGE)
									if ok and zPart and zModel then
										targetPart, targetModel, isPlayerTarget, savedPlayer = zPart, zModel, true, pl
									end
								end
								-- Only check selected types if no save target found
								if not targetPart
									and shouldAutoShootZombies
									and SelectedShootTypes
									and #SelectedShootTypes > 0
								then
									local sPart, sModel = getNearestSelectedZombie(MAX_TARGET_RANGE)
									if sPart and sModel then
										targetPart, targetModel, isPlayerTarget = sPart, sModel, false
									end
								end
								if targetPart and targetModel then
									isAiming = true
									-- update visuals immediately
									pcall(function()
										updateActiveTargetVisuals(targetModel, targetPart)
									end)
									-- smarter appear delay: poll during delay so we can abort quickly
									local appearDelay = isPlayerTarget and INSTANT_SAVE_PLAYERS_ENABLED and 0.1
										or not isPlayerTarget and INSTANT_SHOOT_ENABLED and 0.1
										or APPEAR_DELAY
									local startT = time()
									local aborted = false
									local targetZombieType =
										GetZombieTypeFromModel and GetZombieTypeFromModel(targetModel)
										or nil
									while time() - startT < appearDelay do
										-- abort if target removed
										if not targetModel or not targetModel.Parent then
											aborted = true
											break
										end
										-- if target became dead
										local hum = targetModel and targetModel:FindFirstChildOfClass("Humanoid") or nil
										if hum and hum.Health and hum.Health < 1 then
											aborted = true
											break
										end
										-- Bomber safety: abort if targeting a bomber that enters safety zone
										if targetZombieType == "Bomber"
											and shouldSkipBomberForSafety(targetModel, targetZombieType)
										then
											aborted = true
											break
										end
										-- if player target: ensure still grabbed
										if isPlayerTarget and savedPlayer then
											local wsPlayersFolder = Workspace:FindFirstChild("Players")
											local playerFolder =
												wsPlayersFolder and wsPlayersFolder:FindFirstChild(savedPlayer.Name)
												or nil
											local stillGrabbed = false
											if playerFolder then
												local userStates = playerFolder:FindFirstChild("UserStates")
												if userStates then
													local grabbedVal = userStates:FindFirstChild("Grabbed")
													local pinVal = userStates:FindFirstChild("Pin")
													local grabbed = (grabbedVal and tonumber(grabbedVal.Value) or 0)
														~= 0
													local pinState = pinVal and pinVal.Value or ""
													stillGrabbed = grabbed
														or (pinState == "RunnerAttack"
															or pinState == "RunnerClaw"
															or pinState == "RunnerVomit")
												end
											end
											local plChar = savedPlayer.Character
											local _sc17 = plChar and plChar:FindFirstChildOfClass("Humanoid")
											local plHum = _sc17
											if not stillGrabbed or not _sc17 or plHum.Health < 1 then
												aborted = true
												break
											end
										end
										if CHECK_WALLS and not targetHasClearLOS(targetPart, targetModel) then
											aborted = true
											break
										end
										task.wait(0.03)
									end
									if aborted then
										pcall(function()
											clearActiveTargetVisuals()
										end)
									else
										-- Final wall check before shooting
										if CHECK_WALLS then
											local freshIgnore = buildBaseIgnore()
											if not targetHasClearLOS(targetPart, targetModel, freshIgnore) then
												pcall(function()
													clearActiveTargetVisuals()
												end)
												isAiming = false
											end
										end
										-- Final bomber safety check
										if isAiming
											and targetZombieType == "Bomber"
											and shouldSkipBomberForSafety(targetModel, targetZombieType)
										then
											pcall(function()
												clearActiveTargetVisuals()
											end)
											isAiming = false
										end
										-- Only proceed if still aiming (not aborted by wall check)
										if isAiming
											and equippedTool
											and equippedTool.Parent
											and isGun(equippedTool)
										then
											local currentTool = LocalPlayer.Character
												and LocalPlayer.Character:FindFirstChildOfClass("Tool")
											if currentTool and currentTool == equippedTool then
												task.spawn(function()
													local success, err = pcall(function()
														if isPlayerTarget and INSTANT_SAVE_PLAYERS_ENABLED
															or not isPlayerTarget and INSTANT_SHOOT_ENABLED
														then
															instantShootGun(targetModel, targetPart, currentTool, isPlayerTarget)
														else
															aimThenShootGun(targetModel, targetPart, currentTool, isPlayerTarget, savedPlayer)
														end
													end)
													if not success then
														warn("Error in shoot function: " .. tostring(err))
													end
													task.wait(0.05)
													pcall(function()
														clearActiveTargetVisuals()
													end)
													isAiming = false
												end)
											else
												pcall(function()
													clearActiveTargetVisuals()
												end)
												isAiming = false
											end
										else
											pcall(function()
												clearActiveTargetVisuals()
											end)
											isAiming = false
										end
									end
									isAiming = false
								end
							end
						end)
						if not okRun then
							local now = time()
							if now - (_lastGunLoopErrorWarn or 0) > 5 then
								_lastGunLoopErrorWarn = now
								warn("[ui] Gun loop tick error:", errRun)
							end
						end
						if not USER_AUTO_SHOOT_TOGGLE and not AUTO_SAVE_PLAYERS_ENABLED and not AUTO_RELOAD_ENABLED then
							task.wait(0.45)
						end
						task.wait(CHECK_INTERVAL)
					end
					mainLoopThread = nil
				end)
			end
			local function refreshMainLoop()
				if shouldRunMainLoop() then
					startMainLoop()
				else
					stopMainLoop()
				end
			end
			_G.KatchiRefreshMainLoop = refreshMainLoop
			_G.KatchiClearActiveTargetVisuals = clearActiveTargetVisuals
			_G.KatchiCreateTargetHighlight = createTargetHighlight
			_G.KatchiCreateAimDot = createAimDot
			_G.KatchiStartAimDotUpdateLoop = startAimDotUpdateLoop
			_G.KatchiDisconnectAllToolWatches = disconnectAllToolWatches
			_G.KatchiStopFovUpdateLoop = stopFovUpdateLoop
			-- Attach watchers for tools that might be on character when script loads (and watch Equip)
			local function monitorCharacterTools(char)
				if not char then
					return
				end
				-- Clean up existing connections for this character
				cleanupConnections()
				-- LAG FIX: If absolutely no gun features are enabled, do not monitor tools or attach watchers at all
				local _sc1 = AUTO_RELOAD_ENABLED
				local _sc1_s1 = if AUTO_RELOAD_ENABLED then _sc1 else USER_AUTO_SHOOT_TOGGLE
				local _sc1_s2 = _sc1_s1 or AUTO_SAVE_PLAYERS_ENABLED
				if not (_sc1_s2 or SILENT_AIM_ENABLED) then
					return
				end
				-- Attach hand mortar watcher once per character (not per tool) only if enabled
				if HAND_MORTAR_TIMING_ENABLED then
					pcall(function()
						attachHandMortarWatcher()
					end)
				end
				-- Watch existing tools
				local _ipArr61 = char:GetChildren()
				for _ipI61 = 1, #_ipArr61 do
					local c = _ipArr61[_ipI61]
					if c:IsA("Tool") and isGun(c) then
						-- LAG FIX: Only watch shots if auto reload is on
						if AUTO_RELOAD_ENABLED then
							pcall(watchShotsForTool, c)
						end
						pcall(tryReloadTool, c)
						-- Equip listener
						local ok, eqConn = pcall(function()
							return c.Equipped:Connect(function()
								pcall(tryReloadTool, c)
							end)
						end)
						if ok and eqConn then
							table.insert(activeConnections, eqConn)
						end
					end
				end
				-- Set up new connections for tools added later
				local childAddedConn = char.ChildAdded:Connect(function(child)
					if child and child:IsA("Tool") and isGun(child) then
						-- LAG FIX: Only watch shots if auto reload is on
						if AUTO_RELOAD_ENABLED then
							pcall(watchShotsForTool, child)
						end
						pcall(tryReloadTool, child)
						local ok, eqConn = pcall(function()
							return child.Equipped:Connect(function()
								pcall(tryReloadTool, child)
							end)
						end)
						if ok and eqConn then
							table.insert(activeConnections, eqConn)
						end
					end
				end)
				table.insert(activeConnections, childAddedConn)
			end
			-- Set up character monitoring
			local function setupCharacterMonitoring()
				-- Disconnect any existing CharacterAdded connection if present
				local _ipArr62 = activeConnections
				for i = 1, #activeConnections do
					local conn = _ipArr62[i]
					if conn == characterAddedConn then
						pcall(function()
							conn:Disconnect()
						end)
						table.remove(activeConnections, i)
						break
					end
				end
				characterAddedConn = LocalPlayer.CharacterAdded:Connect(monitorCharacterTools)
				table.insert(activeConnections, characterAddedConn)
				if LocalPlayer.Character then
					monitorCharacterTools(LocalPlayer.Character)
				end
			end
			-- Start the script
			setupCharacterMonitoring()
			refreshMainLoop()
			-- ===== SILENT AIM HOOKS (ZOMBIE) =====
			-- Silent Aim target update loop (updates current target for redirection)
			local silentAimUpdateConn
			local silentAimFrameCounter = 0
			local SILENT_AIM_UPDATE_INTERVAL = UserInputService.TouchEnabled and 15 or 5
			-- Update every N frames to reduce lag
			local function stopSilentAimLoop()
				if silentAimUpdateConn then
					silentAimUpdateConn:Disconnect()
					silentAimUpdateConn = nil
				end
				silentAimFrameCounter = 0
				silentAimCurrentTarget = nil
				silentAimCurrentModel = nil
				silentAimIsPlayerTarget = false
				silentAimSavedPlayer = nil
				if TARGET_ESP_ENABLED and not autoShootActive then
					pcall(function()
						clearActiveTargetVisuals()
					end)
				end
			end
			local function shouldRunSilentAimLoop()
				local _sc1 = SILENT_AIM_ENABLED
				if not (if SILENT_AIM_ENABLED then _sc1 else HeadlessSilentAimEnabled) then
					return false
				end
				local _sc3_s1 = SILENT_AIM_ENABLED and SilentAimSelectedTypes and #SilentAimSelectedTypes > 0
					or SILENT_AIM_SAVE_PLAYERS_ENABLED
					or SILENT_AIM_BOMBER_NEAR_ENABLED
				return _sc3_s1 or HeadlessSilentAimEnabled
			end
			local function startSilentAimLoop()
				if silentAimUpdateConn then
					return
				end
				silentAimUpdateConn = RunService.Heartbeat:Connect(function()
					local hasZombieSelection = SILENT_AIM_ENABLED
						and SilentAimSelectedTypes
						and #SilentAimSelectedTypes > 0
					local _sc4 = SILENT_AIM_ENABLED
					if SILENT_AIM_ENABLED then
						_sc4 = hasZombieSelection or SILENT_AIM_SAVE_PLAYERS_ENABLED or SILENT_AIM_BOMBER_NEAR_ENABLED
					end
					local _sc3 = _sc4 or HeadlessSilentAimEnabled
					local active = _sc3
					if not _sc3 then
						if silentAimCurrentTarget
							or silentAimCurrentModel
							or silentAimIsPlayerTarget
							or silentAimSavedPlayer
						then
							silentAimCurrentTarget = nil
							silentAimCurrentModel = nil
							silentAimIsPlayerTarget = false
							silentAimSavedPlayer = nil
						end
						return
					end
					-- Throttle updates to every N frames for performance
					silentAimFrameCounter = silentAimFrameCounter + 1
					if silentAimFrameCounter < SILENT_AIM_UPDATE_INTERVAL then
						return
					end
					silentAimFrameCounter = 0
					if not active then
						silentAimCurrentTarget = nil
						silentAimCurrentModel = nil
						silentAimIsPlayerTarget = false
						silentAimSavedPlayer = nil
						return
					end
					local _sc6 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
					local equippedTool = _sc6
					if not (_sc6 and isGun(equippedTool)) then
						silentAimCurrentTarget = nil
						silentAimCurrentModel = nil
						return
					end
					local okRun, errRun = pcall(function()
						local targetPart, targetModel, isPlayerTarget, savedPlayer = nil, nil, false, nil
						-- Priority 0: Headless Horseman (Events tab toggle, guns only).
						-- Strictly the RIDER model: anything under the Horse model is
						-- rejected so shots never magnetize to the horse.
						if HeadlessSilentAimEnabled then
							local okB, bPart, bModel = pcall(function()
								local findBoss = _G.KatchiFindHeadlessBoss
								local boss = type(findBoss) == "function" and findBoss() or nil
								if not (boss and boss.Parent) then
									return nil, nil
								end
								local rider = boss:FindFirstChild("HeadlessHorseman")
								if not (rider and rider.Parent) then
									return nil, nil
								end
								local getBox = _G.KatchiGetHeadlessHitbox
								local part = type(getBox) == "function" and getBox() or nil
								local function isRiderPart(p)
									return p
										and p:IsA("BasePart")
										and p.Parent
										and p:FindFirstAncestor("HeadlessHorseman") == rider
										and p:FindFirstAncestor("Horse") == nil
								end
								if not isRiderPart(part) then
									part = rider:FindFirstChild("ZOMBIE_HITBOX")
								end
								if not isRiderPart(part) then
									return nil, nil
								end
								return part, rider
							end)
							if okB and bPart and bModel then
								targetPart, targetModel, isPlayerTarget = bPart, bModel, false
							end
						end
						-- Priority 1: Save players (if silent aim save players enabled)
						if SILENT_AIM_SAVE_PLAYERS_ENABLED and AUTO_SAVE_PLAYERS_ENABLED then
							local ok, zPart, zModel, pl = pcall(getNearestZombieToSavePlayer, MAX_SAVE_PLAYERS_RANGE)
							if ok and zPart and zModel then
								targetPart, targetModel, isPlayerTarget, savedPlayer = zPart, zModel, true, pl
							end
						end
						-- Priority 2: Zombie targeting (if silent aim zombie enabled)
						if not targetPart
							and hasZombieSelection
							and SilentAimSelectedTypes
							and #SilentAimSelectedTypes > 0
						then
							local sPart, sModel = getNearestSelectedZombie(MAX_TARGET_RANGE, SilentAimSelectedTypes, SILENT_AIM_USE_FOV, isWorldPosInSilentAimFov)
							if sPart and sModel then
								-- Check bomber safety if targeting bomber with silent aim bomber near
								local zombieType = GetZombieTypeFromModel and GetZombieTypeFromModel(sModel) or nil
								local skipBomber = false
								if zombieType == "Bomber" then
									local _tw0 = SILENT_AIM_BOMBER_NEAR_ENABLED
									if _tw0 and not isBomberNearTeammate(sModel, BOMBER_SAFE_RADIUS)
										or not _tw0 and shouldSkipBomberForSafety(sModel, zombieType)
									then
										skipBomber = true
									end
								end
								if not skipBomber then
									targetPart, targetModel, isPlayerTarget = sPart, sModel, false
								end
							end
						end
						-- Wall check
						if targetPart and CHECK_WALLS then
							local origin = getWallCheckOrigin()
							if origin then
								local baseIgnore = buildBaseIgnore()
								local hasClear = hasClearShotOnPart(origin, targetPart, targetModel, baseIgnore)
								if not hasClear then
									targetPart = nil
									targetModel = nil
								end
							end
						end
						-- FOV check (Silent Aim-specific)
						if targetPart and SILENT_AIM_USE_FOV then
							local _sc11_s1 = getAimPosition(targetPart) or targetPart.Position
							if not isWorldPosInSilentAimFov(_sc11_s1) then
								targetPart = nil
								targetModel = nil
							end
						end
						silentAimCurrentTarget = targetPart
						silentAimCurrentModel = targetModel
						silentAimIsPlayerTarget = isPlayerTarget
						silentAimSavedPlayer = savedPlayer
						-- Update visuals if target ESP is enabled and not fighting auto-shoot
						if TARGET_ESP_ENABLED then
							if targetPart and targetModel then
								pcall(function()
									updateActiveTargetVisuals(targetModel, targetPart)
								end)
							elseif not autoShootActive then
								-- Only clear visuals if auto shoot isn't currently using them
								pcall(function()
									clearActiveTargetVisuals()
								end)
							end
						end
						-- Auto Aim: Make character look at target if enabled
						if SILENT_AIM_AUTO_AIM and targetPart and targetPart.Parent then
							pcall(function()
								local char = LocalPlayer.Character
								local _sc12 = char and char:FindFirstChild("HumanoidRootPart")
								local hrp = _sc12
								if _sc12 then
									local aimPos = targetPart.Position
									local flatAimPos = v3new(aimPos.X, hrp.Position.Y, aimPos.Z)
									if (flatAimPos - hrp.Position).Magnitude > 0.1 then
										hrp.CFrame = cfNew(hrp.Position, flatAimPos)
									end
								end
							end)
						end
					end)
					if not okRun then
						local now = time()
						if now - (_lastSilentAimErrorWarn or 0) > 5 then
							_lastSilentAimErrorWarn = now
							warn("[ui] Silent Aim tick error:", errRun)
						end
					end
				end)
			end
			local setupSilentAimHooks
			local function refreshSilentAimLoop()
				if shouldRunSilentAimLoop() then
					setupSilentAimHooks()
					startSilentAimLoop()
				else
					stopSilentAimLoop()
				end
			end
			_G.KatchiRefreshSilentAimLoop = refreshSilentAimLoop
			task.defer(function()
				task.wait(0.25)
				refreshSilentAimLoop()
			end)
			-- ===== SILENT AIM HOOKS =====
			-- Recursion guards to prevent C stack overflow
			setupSilentAimHooks = function()
				-- SAFE SILENT AIM (no global hookmetamethod).
				-- Old code hooked game __namecall/__index globally. In Guts & Blackpowder
				-- that trips the anti-cheat / breaks the client within seconds (every
				-- Workspace:Raycast and every RemoteEvent "Fire" got hijacked, including
				-- game-internal calls). Guns compute shots as
				--   remote:FireServer("Fire", model, self:GetMousePos(), time)
				-- so hooking the per-weapon GetMousePos closures via hookfunction redirects
				-- only gun aim with zero global surface. No Raycast hook, no Mouse hook.
				if type(hookfunction) ~= "function" then
					-- silent: no hookfunction on this executor
					return
				end
				local newcclosureFn = type(newcclosure) == "function" and newcclosure or function(f)
					return f
				end
				local _sc2 = _silentHookedGetMousePos
				_silentHookedGetMousePos = if _silentHookedGetMousePos then _sc2 else setmetatable({}, { __mode = "k" })
				local function resolveTargetPos()
					local _sc3 = SILENT_AIM_ENABLED
					if not (if SILENT_AIM_ENABLED then _sc3 else HeadlessSilentAimEnabled) then
						return nil
					end
					local t = silentAimCurrentTarget
					if not t then
						return nil
					end
					local okPart, isPart = pcall(function()
						return t:IsA("BasePart")
					end)
					if not okPart or not isPart then
						return nil
					end
					local okPar, par = pcall(function()
						return t.Parent
					end)
					if not okPar or par == nil then
						return nil
					end
					local okPos, pos = pcall(function()
						return t.Position
					end)
					if not okPos or typeof(pos) ~= "Vector3" then
						return nil
					end
					local lead = tonumber(SA_PREDICTION_LEAD) or 0
					-- Headless Horseman always gets +0.2 auto lead: the boss rides fast
					-- and plain silent aim lands behind it. Rider only, never the horse.
					local isHeadless = false
					pcall(function()
						isHeadless = t.Name == "ZOMBIE_HITBOX"
							and t:FindFirstAncestor("Horse") == nil
							and t:FindFirstAncestor("HeadlessHorseman") ~= nil
					end)
					if isHeadless then
						lead = lead + (tonumber(HEADLESS_SILENT_LEAD) or 0.2)
					end
					if lead > 0 then
						local okV, vel = pcall(function()
							return t.AssemblyLinearVelocity
						end)
						if okV and typeof(vel) == "Vector3" and vel.Magnitude >= 2 then
							if lead > 1 then
								lead = 1
							end
							pos = pos + vel * lead
						end
					end
					return pos
				end
				local function hookOne(fn)
					if not fn or _silentHookedGetMousePos[fn] then
						return
					end
					-- orig MUST receive the hookfunction return value: without this every
					-- passthrough call is orig(nil) -> "attempt to call a nil value",
					-- which breaks Flintlock update and disables shooting.
					local orig
					local ok, res = pcall(function()
						return hookfunction(fn, newcclosureFn(function(self, ...)
							local redir = resolveTargetPos()
							if redir then
								return redir
							end
							return orig(self, ...)
						end))
					end)
					if ok and type(res) == "function" then
						orig = res
						_silentHookedGetMousePos[fn] = res
					end
				end
				-- Collect EVERY GetMousePos closure (one per weapon module: Flintlock,
				-- Revolver, Nockgun, MeleeBase, ...). The exclusive filtergc form returns
				-- only ONE of them, so union all scan forms with dedupe. Missing this
				-- meant only 1/6 guns got redirected.
				local seen = {}
				local fns = {}
				local function addFn(fn)
					if type(fn) == "function" and not seen[fn] then
						seen[fn] = true
						fns[#fns + 1] = fn
					end
				end
				if type(filtergc) == "function" then
					pcall(function()
						local r = filtergc("function", { Name = "GetMousePos" }, true)
						if type(r) == "function" then
							addFn(r)
						elseif type(r) == "table" then
							for _, v in pairs(r) do
								addFn(v)
							end
						end
					end)
					pcall(function()
						local r2 = filtergc("function", { Name = "GetMousePos" })
						if type(r2) == "function" then
							addFn(r2)
						elseif type(r2) == "table" then
							for _, v in pairs(r2) do
								addFn(v)
							end
						end
					end)
				end
				for i = 1, #fns do
					pcall(hookOne, fns[i])
				end
				-- Late-loaded weapon modules (equipped after enable): rescan once after
				-- modules have had time to require.
				task.delay(3, function()
					local _sc3 = SILENT_AIM_ENABLED
					if not (if SILENT_AIM_ENABLED then _sc3 else HeadlessSilentAimEnabled) then
						return
					end
					local fns2, seen2 = {}, {}
					for fn in pairs(_silentHookedGetMousePos) do
						seen2[fn] = true
					end
					if type(filtergc) == "function" then
						pcall(function()
							local r = filtergc("function", { Name = "GetMousePos" })
							if type(r) == "table" then
								for _, v in pairs(r) do
									if type(v) == "function" and not seen2[v] then
										fns2[#fns2 + 1] = v
									end
								end
							end
						end)
					end
					for i = 1, #fns2 do
						pcall(hookOne, fns2[i])
					end
				end)
				if #fns == 0 then
					-- silent: no GetMousePos closures found yet
				end
				-- Debug probe (readable from outside the chunk): _G.KatchiSilentDebug()
				function _G.KatchiSilentDebug()
					local n = 0
					local hookTbl = _silentHookedGetMousePos
					if _silentHookedGetMousePos then
						for _ in pairs(hookTbl) do
							n = n + 1
						end
					end
					local sel = 0
					pcall(function()
						sel = SilentAimSelectedTypes and #SilentAimSelectedTypes or 0
					end)
					local hasT = false
					pcall(function()
						hasT = silentAimCurrentTarget ~= nil and silentAimCurrentTarget.Parent ~= nil
					end)
					return { hooked = n, enabled = SILENT_AIM_ENABLED == true, selected = sel, hasTarget = hasT }
				end
				-- Reachable from the Events tab (Headless Silent Aim toggle).
				_G.KatchiSetupSilentAimHooks = setupSilentAimHooks
			end
		end
	end
	-- End Auto Gun Aim Logic scope
	-- Gun Tab UI Section scope
	local GunTab = Tabs.Gun
	do
		local function dictToArray(sel)
			local arr = {}
			if typeof(sel) == "table" then
				if #sel > 0 then
					local _ipArr63 = sel
					for _ipI63 = 1, #sel do
						local v = _ipArr63[_ipI63]
						table.insert(arr, v)
					end
				else
					for k, v in next, sel do
						if v then
							table.insert(arr, tostring(k))
						end
					end
				end
			end
			return arr
		end
		local refreshMainLoop = _G.KatchiRefreshMainLoop or function() end
		local refreshSilentAimLoop = _G.KatchiRefreshSilentAimLoop or function() end
		local startBomberVisualization = _G.KatchiStartBomberVisualization or function() end
		local stopBomberVisualization = _G.KatchiStopBomberVisualization or function() end
		local clearActiveTargetVisuals = _G.KatchiClearActiveTargetVisuals or function() end
		local createTargetHighlight = _G.KatchiCreateTargetHighlight or function() end
		local createAimDot = _G.KatchiCreateAimDot or function() end
		local startAimDotUpdateLoop = _G.KatchiStartAimDotUpdateLoop or function() end
		local disconnectAllToolWatches = _G.KatchiDisconnectAllToolWatches or function() end
		local GunModSection, AutoShootSection, SilentAimSection, SavePlayersSection, SafetyTrollingSection, TargetsSection
		-- PERFORMANCE FIX: Flag to suppress notifications during UI initialization
		local GunTab_InitComplete = false
		-- Silent Aim FOV GUI elements (local to UI section)
		local silentAimFovGui, silentAimFovCircle, silentAimFovUpdateConn
		local function stopSilentAimFovLoop()
			if silentAimFovUpdateConn then
				silentAimFovUpdateConn:Disconnect()
				silentAimFovUpdateConn = nil
			end
			if silentAimFovGui then
				silentAimFovGui.Enabled = false
			end
		end
		-- Silent Aim whitelists
		local SilentAimSavePlayersWhitelist = {}
		-- empty = all
		local SilentAimBomberNearWhitelist = {}
		-- empty = all
		-- Auto Save Players FOV settings
		local AUTO_SAVE_USE_FOV = false
		local AUTO_SAVE_SHOW_FOV = false
		AUTO_SAVE_MOBILE_FOV = false
		local AUTO_SAVE_FOV_SIZE = 50
		local autoSaveFovGui, autoSaveFovCircle, autoSaveFovUpdateConn
		local function stopAutoSaveFovLoop()
			if autoSaveFovUpdateConn then
				autoSaveFovUpdateConn:Disconnect()
				autoSaveFovUpdateConn = nil
			end
			if autoSaveFovGui then
				autoSaveFovGui.Enabled = false
			end
		end
		-- Forward declarations for whitelist dropdown references (for mutual exclusion)
		local DontShootNearWhitelistDropdown, ShootBomberNearWhitelistDropdown, ShootBomberNearTeammatesToggle
		-- Helper: Get available players excluding those in another whitelist
		local function getAvailablePlayersExcluding(excludeList)
			local names = {}
			local _ipArr64 = Players:GetPlayers()
			for _ipI64 = 1, #_ipArr64 do
				local player = _ipArr64[_ipI64]
				if player ~= LocalPlayer then
					local isExcluded = false
					local _ipArr65 = excludeList or {}
					for _ipI65 = 1, #_ipArr65 do
						local excludedName = _ipArr65[_ipI65]
						if player.Name == excludedName or player.DisplayName == excludedName then
							isExcluded = true
							break
						end
					end
					if not isExcluded then
						table.insert(names, player.Name)
					end
				end
			end
			return names
		end
		local isRefreshingWhitelistDropdowns = false
		local function refreshWhitelistDropdowns()
			-- Prevent infinite recursion - if we're already refreshing, don't re-enter
			if isRefreshingWhitelistDropdowns then
				return
			end
			isRefreshingWhitelistDropdowns = true
			pcall(function()
				if DontShootNearWhitelistDropdown and DontShootNearWhitelistDropdown.Refresh then
					local availableForDontShoot = getAvailablePlayersExcluding(ShootBomberNearWhitelist)
					table.insert(availableForDontShoot, 1, "None")
					DontShootNearWhitelistDropdown:Refresh(availableForDontShoot)
				end
			end)
			pcall(function()
				if ShootBomberNearWhitelistDropdown and ShootBomberNearWhitelistDropdown.Refresh then
					local availableForShootNear = getAvailablePlayersExcluding(BomberSafetyWhitelist)
					table.insert(availableForShootNear, 1, "None")
					ShootBomberNearWhitelistDropdown:Refresh(availableForShootNear)
				end
			end)
			isRefreshingWhitelistDropdowns = false
		end
		-- Helper: Lock/unlock toggle with notification
		local function lockToggleWithNotify(toggle, title, reason)
			pcall(function()
				if Window then
					Window:Notify({
	title = title,
	content = reason,
	duration = 3,
	icon = getIcon("info"),
})
				end
			end)
			pcall(function()
				if toggle and toggle.Lock then
					pcall(function()
						toggle:Lock()
					end)
				end
			end)
		end
		local function unlockToggle(toggle)
			pcall(function()
				if toggle and toggle.Lock then
					pcall(function()
						toggle:Unlock()
					end)
				end
			end)
		end
		-- Silent Aim FOV functions
		local function ensureSilentAimFovGui()
			local entry = getFovCircle("silentAim", c3rgb(0, 200, 255))
			if not entry then
				return nil
			end
			silentAimFovGui, silentAimFovCircle = entry.gui, entry.frame
			return silentAimFovGui, silentAimFovCircle
		end
		local function getSilentAimFovScreenCenter()
			return getFovScreenCenterShared(SILENT_AIM_MOBILE_FOV)
		end
		local silentAimFovFrameCounter = 0
		local SILENT_AIM_FOV_UPDATE_INTERVAL = 2
		-- Update every N frames
		local function ensureSilentAimFovUpdateLoop()
			if silentAimFovUpdateConn then
				return
			end
			-- PERF FIX: Only start loop if both Use FOV and Show FOV are enabled
			if not (SILENT_AIM_USE_FOV and SILENT_AIM_SHOW_FOV) then
				return
			end
			silentAimFovUpdateConn = RunService.RenderStepped:Connect(function()
				if not (SILENT_AIM_USE_FOV and SILENT_AIM_SHOW_FOV) then
					if silentAimFovGui then
						silentAimFovGui.Enabled = false
					end
					return
				end
				silentAimFovFrameCounter = silentAimFovFrameCounter + 1
				if silentAimFovFrameCounter < SILENT_AIM_FOV_UPDATE_INTERVAL then
					return
				end
				silentAimFovFrameCounter = 0
				pcall(function()
					local gui, circle = ensureSilentAimFovGui()
					if not gui or not circle then
						return
					end
					gui.Enabled = true
					local cam = Workspace.CurrentCamera
					if not cam then
						return
					end
					local viewportSize = cam.ViewportSize
					local clamped = mathClamp(SILENT_AIM_FOV_SIZE, 10, 120)
					local sizePx = mathFloor(clamped / 40 * 250)
					circle.Size = UDim2.new(0, sizePx, 0, sizePx)
					local center = getSilentAimFovScreenCenter()
					circle.Position = UDim2.new(center.X / viewportSize.X, 0, center.Y / viewportSize.Y, 0)
				end)
			end)
		end
		local function updateSilentAimFovCircle()
			if not (SILENT_AIM_USE_FOV and SILENT_AIM_SHOW_FOV) then
				-- FIX: disconnect the RenderStepped loop entirely when not needed
				stopSilentAimFovLoop()
				return
			end
			ensureSilentAimFovUpdateLoop()
		end
		-- Replace the forward declaration stub with the real implementation
		isWorldPosInSilentAimFov = function(worldPos)
			if not SILENT_AIM_USE_FOV then
				return true
			end
			local cam = Workspace.CurrentCamera
			if not cam then
				return true
			end
			local viewportSize = cam.ViewportSize
			local _sc1_s1 = not viewportSize or viewportSize.X <= 0
			if _sc1_s1 or viewportSize.Y <= 0 then
				return true
			end
			local screenPos, onScreen = cam:WorldToViewportPoint(worldPos)
			if not onScreen then
				return false
			end
			local centerVec = getSilentAimFovScreenCenter()
			local dist = (v2new(screenPos.X, screenPos.Y) - centerVec).Magnitude
			local clamped = mathClamp(SILENT_AIM_FOV_SIZE, FOV_MIN_DEG, FOV_MAX_DEG)
			return dist <= clamped / 40 * 250 / 2
		end
		-- Auto Save FOV functions
		local function ensureAutoSaveFovGui()
			local entry = getFovCircle("autoSave", c3rgb(0, 255, 100))
			if not entry then
				return nil
			end
			autoSaveFovGui, autoSaveFovCircle = entry.gui, entry.frame
			return autoSaveFovGui, autoSaveFovCircle
		end
		local function getAutoSaveFovScreenCenter()
			return getFovScreenCenterShared(AUTO_SAVE_MOBILE_FOV)
		end
		local autoSaveFovFrameCounter = 0
		local AUTO_SAVE_FOV_UPDATE_INTERVAL = 2
		-- Update every N frames
		local function ensureAutoSaveFovUpdateLoop()
			if autoSaveFovUpdateConn then
				return
			end
			-- PERF FIX: Only start loop if both Use FOV and Show FOV are enabled
			if not (AUTO_SAVE_USE_FOV and AUTO_SAVE_SHOW_FOV) then
				return
			end
			autoSaveFovUpdateConn = RunService.RenderStepped:Connect(function()
				if not (AUTO_SAVE_USE_FOV and AUTO_SAVE_SHOW_FOV) then
					if autoSaveFovGui then
						autoSaveFovGui.Enabled = false
					end
					return
				end
				autoSaveFovFrameCounter = autoSaveFovFrameCounter + 1
				if autoSaveFovFrameCounter < AUTO_SAVE_FOV_UPDATE_INTERVAL then
					return
				end
				autoSaveFovFrameCounter = 0
				pcall(function()
					local gui, circle = ensureAutoSaveFovGui()
					if not gui or not circle then
						return
					end
					gui.Enabled = true
					local cam = Workspace.CurrentCamera
					if not cam then
						return
					end
					local viewportSize = cam.ViewportSize
					local clamped = mathClamp(AUTO_SAVE_FOV_SIZE, 10, 120)
					local sizePx = mathFloor(clamped / 40 * 250)
					circle.Size = UDim2.new(0, sizePx, 0, sizePx)
					local center = getAutoSaveFovScreenCenter()
					circle.Position = UDim2.new(center.X / viewportSize.X, 0, center.Y / viewportSize.Y, 0)
				end)
			end)
		end
		local function updateAutoSaveFovCircle()
			if not (AUTO_SAVE_USE_FOV and AUTO_SAVE_SHOW_FOV) then
				-- FIX: disconnect the RenderStepped loop entirely when not needed
				stopAutoSaveFovLoop()
				return
			end
			ensureAutoSaveFovUpdateLoop()
		end
		if GunTab then
			-- ===== TARGET SETTINGS SECTION =====
			-- Scoped block to reduce local register count
			TargetsSection = (function() Tabs.Gun:CreateSection({ icon = getIcon("search"), name = "Gun Targets" }); return Tabs.Gun end)();
			Tabs.Gun:CreateDropdown({ icon = getIcon("target"),
	name = "Target Part",
	description = "Choose which body part to aim for.",
	options = { "Auto", "Head", "Torso", "Random" },
	multiSelect = false,
	value = "Auto",
	flag = "Targets_AimPart",
	callback = function(val)
					TARGET_AIM_PART = val
					Window:Notify({
	title = "Target settings",
	content = "Set to " .. tostring(val),
	duration = 2,
	icon = getIcon("info"),
})
				end,
})
			Tabs.Gun:CreateToggle({ icon = getIcon("settings"),
	name = "Visualize Bomber Explosion Radius",
	description = "Shows a circle around bombers showing the explosion radius.",
	value = BOMBER_VISUALIZE_RADIUS,
	flag = "Targets_BomberVisualize",
	callback = function(state)
					BOMBER_VISUALIZE_RADIUS = state
					if state then
						startBomberVisualization()
					else
						stopBomberVisualization()
						-- Clear all visuals when disabled
						for _, visual in pairs(BomberRadiusVisuals) do
							pcall(function()
								visual:Destroy()
							end)
						end
						BomberRadiusVisuals = {}
					end
					Window:Notify({
	title = "Bomber Visualization",
	content = state and "Showing explosion radius" or "Hidden",
	duration = 2,
	icon = state and "eye" or "eye-off",
})
				end,
})
			Tabs.Gun:CreateToggle({ icon = getIcon("target"),
	name = "Target ESP",
	description = "Shows the zombie its currently targeting.",
	value = TARGET_ESP_ENABLED,
	flag = "Targets_TargetEsp",
	callback = function(state)
					TARGET_ESP_ENABLED = state
					if not state then
						pcall(function()
							clearActiveTargetVisuals()
						end)
					elseif activeAimModel then
						pcall(function()
							createTargetHighlight(activeAimModel)
						end)
					end
				end,
})
			Tabs.Gun:CreateToggle({ icon = getIcon("move"),
	name = "Show Aim Position",
	description = "Shows a red dot at the aim position.",
	value = AIM_DOT_ENABLED,
	flag = "Targets_AimDot",
	callback = function(state)
					AIM_DOT_ENABLED = state
					if state then
						pcall(function()
							createAimDot()
						end)
						startAimDotUpdateLoop()
						-- LAG FIX: Explicitly start loop
						Window:Notify({
	title = "Aim Dot",
	content = "Aim position dot enabled",
	duration = 2,
	icon = getIcon("target"),
})
					else
						pcall(function()
							clearAimDot()
						end)
						-- LAG FIX: Immediately disconnect aim dot loop instead of waiting one frame
						if aimDotUpdateConn then
							pcall(function()
								aimDotUpdateConn:Disconnect()
							end)
							aimDotUpdateConn = nil
						end
						Window:Notify({
	title = "Aim Dot",
	content = "Aim position dot disabled",
	duration = 2,
	icon = getIcon("target"),
})
					end
				end,
})
			-- End Target Settings scoped block
			-- ===== SAFETY & TROLLING SECTION =====
			-- Scoped block to reduce local register count
			SafetyTrollingSection = (function() Tabs.Gun:CreateSection({ icon = getIcon("save"), name = "Safety & Trolling" }); return Tabs.Gun end)();
			-- Don't Shoot Bomber Near Teammates toggle
			Tabs.Gun:CreateToggle({ icon = getIcon("shield"),
	name = "Don't Shoot Bomber Near Teammates",
	description = "Won't shoot bombers within the safety radius of teammates.",
	value = BOMBER_SAFE_TEAMMATES,
	flag = "Safety_BomberSafeTeammates",
	callback = function(state)
					BOMBER_SAFE_TEAMMATES = state
					-- If enabled, lock and disable the opposite toggle
					if state then
						if SHOOT_BOMBER_NEAR_TEAMMATES then
							SHOOT_BOMBER_NEAR_TEAMMATES = false
							if ShootBomberNearTeammatesToggle then
								pcall(function()
									ShootBomberNearTeammatesToggle:Set(false)
								end)
							end
						end
						if ShootBomberNearTeammatesToggle then
							lockToggleWithNotify(ShootBomberNearTeammatesToggle, "Safety Conflict", "Cannot use 'Shoot Bomber Near Teammates' while 'Don't Shoot' is enabled.")
						end
					elseif ShootBomberNearTeammatesToggle then
						unlockToggle(ShootBomberNearTeammatesToggle)
					end
					Window:Notify({
	title = "Bomber Safety",
	content = state and "Won't shoot bombers near teammates" or "Disabled",
	duration = 2,
	icon = state and "shield" or "x",
})
				end,
})
			-- Don't Shoot Near Teammates Whitelist (mutual exclusion with Shoot Near)
			DontShootNearWhitelistDropdown = Tabs.Gun:CreateDropdown({ icon = getIcon("shield"),
	name = "Don't Shoot Near Teammates Whitelist",
	description = "Won't shoot bombers if these specific players are within blast radius",
	options = (function()
					local names = { "None" }
					local _ipArr66 = Players:GetPlayers()
					for _ipI66 = 1, #_ipArr66 do
						local player = _ipArr66[_ipI66]
						if player ~= LocalPlayer then
							table.insert(names, player.Name)
						end
					end
					return names
				end)(),
	value = {},
	callback = function(selection)
					local filtered = {}
					local hasNone = false
					local _ipArr67 = dictToArray(selection)
					for _ipI67 = 1, #_ipArr67 do
						local name = _ipArr67[_ipI67]
						if name == "None" then
							hasNone = true
						else
							table.insert(filtered, name)
						end
					end
					if hasNone then
						filtered = {}
					end
					BomberSafetyWhitelist = filtered
					-- Refresh the opposite whitelist to exclude these players (only after init complete)
					if GunTab_InitComplete then
						refreshWhitelistDropdowns()
						pcall(function()
							local _sc1 = #BomberSafetyWhitelist > 0
							if _sc1 then
										_sc1 = "Protecting: " .. table.concat(BomberSafetyWhitelist, ", ")
							end
							Window:Notify({
	title = "Don't Shoot Near Whitelist",
	content = _sc1 or "No players whitelisted",
	icon = getIcon("alert"),
	duration = 2,
})
						end)
					end
				end,
	multiSelect = true,
	flag = "Safety_DontShootNear_Whitelist",
})
			-- Shoot Bomber Near Teammates toggle
			ShootBomberNearTeammatesToggle = Tabs.Gun:CreateToggle({ icon = getIcon("shield"),
	name = "Shoot Bomber Near Teammates",
	description = "ONLY shoot bombers when teammates are within the safety radius (trolling feature).",
	value = SHOOT_BOMBER_NEAR_TEAMMATES,
	flag = "Safety_ShootBomberNearTeammates",
	callback = function(state)
					SHOOT_BOMBER_NEAR_TEAMMATES = state
					Window:Notify({
	title = "Bomber Targeting",
	content = state and "Will ONLY shoot bombers near teammates" or "Normal bomber targeting",
	duration = 2,
	icon = state and "crosshair" or "target",
})
				end,
})
			Toggles["Safety_ShootBomberNearTeammates"] = ShootBomberNearTeammatesToggle
			-- Lock it initially if Don't Shoot is enabled
			if BOMBER_SAFE_TEAMMATES and ShootBomberNearTeammatesToggle then
				task.defer(function()
					lockToggleWithNotify(ShootBomberNearTeammatesToggle, "Safety Conflict", "Cannot use while 'Don't Shoot Bomber Near Teammates' is enabled.")
				end)
			end
			-- Shoot Bomber Near Teammates Whitelist (mutual exclusion with Don't Shoot Near)
			ShootBomberNearWhitelistDropdown = Tabs.Gun:CreateDropdown({ icon = getIcon("shield"),
	name = "Shoot Bomber Near Teammates Whitelist",
	description = "ONLY shoot bombers when these specific players are within blast radius",
	options = (function()
					local names = { "None" }
					local _ipArr68 = Players:GetPlayers()
					for _ipI68 = 1, #_ipArr68 do
						local player = _ipArr68[_ipI68]
						if player ~= LocalPlayer then
							table.insert(names, player.Name)
						end
					end
					return names
				end)(),
	value = {},
	callback = function(selection)
					local filtered = {}
					local hasNone = false
					local _ipArr69 = dictToArray(selection)
					for _ipI69 = 1, #_ipArr69 do
						local name = _ipArr69[_ipI69]
						if name == "None" then
							hasNone = true
						else
							table.insert(filtered, name)
						end
					end
					if hasNone then
						filtered = {}
					end
					ShootBomberNearWhitelist = filtered
					-- Refresh the opposite whitelist to exclude these players (only after init complete)
					if GunTab_InitComplete then
						refreshWhitelistDropdowns()
						pcall(function()
							local _sc1 = #ShootBomberNearWhitelist > 0
							if _sc1 then
										_sc1 = "Will shoot bombers near: " .. table.concat(ShootBomberNearWhitelist, ", ")
							end
							Window:Notify({
	title = "Shoot Near Whitelist",
	content = _sc1 or "Will shoot near any teammate",
	icon = getIcon("alert"),
	duration = 2,
})
						end)
					end
				end,
	multiSelect = true,
	flag = "Safety_ShootBomberNear_Whitelist",
})
			-- Don't Shoot Bomber Near Me toggle
			Tabs.Gun:CreateDivider({ text = "Bomber Safety", icon = getIcon("shield") })
			Tabs.Gun:CreateToggle({ icon = getIcon("shield"),
	name = "Don't Shoot Bomber Near Me",
	description = "Won't shoot bombers within the safety radius of yourself.",
	value = BOMBER_SAFE_SELF,
	flag = "Safety_BomberSafeSelf",
	callback = function(state)
					BOMBER_SAFE_SELF = state
					Window:Notify({
	title = "Bomber Safety",
	content = state and "Won't shoot bombers near you" or "Disabled",
	duration = 2,
	icon = state and "shield" or "x",
})
				end,
})
			-- Bomber Safety Radius slider
			Tabs.Gun:CreateSlider({ icon = getIcon("shield"),
	name = "Bomber Safety Radius",
	description = "The radius (in studs) for all bomber safety/trolling features.",
	range = { 5, 30 },
	increment = 1,
	value = BOMBER_SAFE_RADIUS or 10,
	flag = "Safety_BomberSafeRadius",
	callback = function(val)
					BOMBER_SAFE_RADIUS = val
					-- Update any existing bomber visualizations to reflect new radius
					for _, visual in pairs(BomberRadiusVisuals) do
						if visual and visual.Parent then
							visual.Size = v3new(0.2, BOMBER_SAFE_RADIUS * 2, BOMBER_SAFE_RADIUS * 2)
						end
					end
				end,
})
			-- End Safety & Trolling scoped block
			-- ===== SAVE PLAYERS SECTION =====
			-- Save Players Section scope
			SavePlayersSection = (function() Tabs.Gun:CreateSection({ icon = getIcon("save"), name = "Save Players" }); return Tabs.Gun end)();
			local AutoSavePlayersToggle = Tabs.Gun:CreateToggle({ icon = getIcon("save"),
	name = "Auto Save Players",
	description = "Shoot Zombies Grabbing The player.",
	value = AUTO_SAVE_PLAYERS_ENABLED,
	flag = "SavePlayers_AutoSavePlayers",
	callback = function(state)
					AUTO_SAVE_PLAYERS_ENABLED = state
					refreshMainLoop()
				end,
})
			Toggles["SavePlayers_AutoSavePlayers"] = AutoSavePlayersToggle
			_G.KatchiToggleElements.AutoSavePlayers = AutoSavePlayersToggle
			Tabs.Gun:CreateToggle({ icon = getIcon("save"),
	name = "Instant Save Players",
	description = "Instantly shoot the zombie grabbing the player (No Animations)",
	value = INSTANT_SAVE_PLAYERS_ENABLED,
	flag = "SavePlayers_InstantSavePlayers",
	callback = function(state)
					INSTANT_SAVE_PLAYERS_ENABLED = state
				end,
})
			Tabs.Gun:CreateSlider({ icon = getIcon("player"),
	name = "Save Player Delay",
	description = "Delay before shooting when saving player (seconds)",
	range = { 0, 5 },
	increment = 0.1,
	value = SAVE_PLAYER_DELAY or 0.5,
	flag = "SavePlayers_Delay",
	callback = function(val)
					SAVE_PLAYER_DELAY = val
				end,
})
			Tabs.Gun:CreateSlider({ icon = getIcon("save"),
	name = "Max Save Players Range",
	description = "Max save players distance.",
	range = { 50, 600 },
	increment = 1,
	value = MAX_SAVE_PLAYERS_RANGE or 200,
	flag = "SavePlayers_MaxRange",
	callback = function(val)
					MAX_SAVE_PLAYERS_RANGE = val
				end,
})
			-- Auto Save Players FOV settings
			Tabs.Gun:CreateToggle({ icon = getIcon("player"),
	name = "Use Fov",
	description = "Only save players if zombie is inside the FOV.",
	value = AUTO_SAVE_USE_FOV,
	flag = "SavePlayers_UseFov",
	callback = function(state)
					AUTO_SAVE_USE_FOV = state
					updateAutoSaveFovCircle()
				end,
})
			Tabs.Gun:CreateToggle({ icon = getIcon("target"),
	name = "Mobile Fov",
	description = "Fov stays in the middle (can be used in pc too).",
	value = AUTO_SAVE_MOBILE_FOV,
	flag = "SavePlayers_MobileFov",
	callback = function(state)
					AUTO_SAVE_MOBILE_FOV = state
					updateAutoSaveFovCircle()
				end,
})
			Tabs.Gun:CreateToggle({ icon = getIcon("target"),
	name = "Show Fov",
	description = "Show the Auto Save FOV circle (green).",
	value = AUTO_SAVE_SHOW_FOV,
	flag = "SavePlayers_ShowFov",
	callback = function(state)
					AUTO_SAVE_SHOW_FOV = state
					updateAutoSaveFovCircle()
				end,
})
			Tabs.Gun:CreateSlider({ icon = getIcon("key"),
	name = "Fov Size",
	description = "Change the Auto Save FOV circle size.",
	range = { 10, 120 },
	increment = 1,
	value = 50,
	flag = "SavePlayers_FovSize",
	callback = function(val)
					AUTO_SAVE_FOV_SIZE = mathClamp(tonumber(val) or 50, 10, 120)
				end,
})
			-- RenderStepped loop picks up the new size automatically next frame
			-- Auto Save Whitelist Dropdown
			local function getAutoSavePlayerNames()
				local names = { "All" }
				-- Add All option first (default = save all)
				local _ipArr70 = Players:GetPlayers()
				for _ipI70 = 1, #_ipArr70 do
					local player = _ipArr70[_ipI70]
					if player ~= LocalPlayer then
						table.insert(names, player.Name)
					end
				end
				return names
			end
			Tabs.Gun:CreateDropdown({ icon = getIcon("save"),
	name = "Auto Save Whitelist",
	description = "Only save these players",
	options = getAutoSavePlayerNames(),
	multiSelect = true,
	value = { "All" },
	flag = "SavePlayers_Whitelist",
	callback = function(__arr) return (function(selection)
					local filtered = {}
					local hasAll = false
					local _ipArr71 = dictToArray(selection)
					for _ipI71 = 1, #_ipArr71 do
						local name = _ipArr71[_ipI71]
						if name == "All" then
							hasAll = true
						else
							table.insert(filtered, name)
						end
					end
					AutoSaveWhitelist = if hasAll then {} else filtered
					if GunTab_InitComplete then
						pcall(function()
							local _sc1 = #AutoSaveWhitelist > 0
							if _sc1 then
										_sc1 = "Will only save: " .. table.concat(AutoSaveWhitelist, ", ")
							end
							Window:Notify({
	title = "Auto Save Whitelist",
	content = _sc1 or "Will save all players",
	icon = getIcon("save"),
	duration = 2,
})
						end)
					end
				end)(_toSet(__arr)) end,
})
			-- End Save Players Section scope
			-- ===== SILENT AIM SECTION =====
			-- Silent Aim Section scope
			SilentAimSection = (function() Tabs.Gun:CreateSection({ icon = getIcon("play"), name = "Silent Aim" }); return Tabs.Gun end)();
			local SilentAimToggle = Tabs.Gun:CreateToggle({ icon = getIcon("play"),
	name = "Enable Silent Aim",
	description = "Master toggle for Silent Aim. Must be enabled for any silent aim features to work.",
	value = SILENT_AIM_ENABLED,
	flag = "SilentAim_Master",
	callback = function(state)
					SILENT_AIM_ENABLED = state
					refreshSilentAimLoop()
					Window:Notify({
	title = "Silent Aim",
	content = state and "Silent Aim Enabled - Your shots will be redirected to targets"
							or "Silent Aim Disabled",
	duration = 2,
	icon = state and "crosshair" or "x",
})
				end,
})
			Toggles["SilentAim_Master"] = SilentAimToggle
			_G.KatchiToggleElements = _G.KatchiToggleElements or {}
			_G.KatchiToggleElements.SilentAim = SilentAimToggle
			-- Silent Aim zombie type dropdown (separate from auto shoot)
			Tabs.Gun:CreateDropdown({ icon = getIcon("target"),
	name = "Select Zombie Types",
	description = "Choose which zombie types Silent Aim will target.",
	options = SilentAimZombieTypes,
	multiSelect = true,
	value = {},
	flag = "SilentAim_Type_Select",
	callback = function(__arr) return (function(selection)
					local newSelection = dictToArray(selection)
					SilentAimSelectedTypes = {}
					local _ipArr72 = newSelection
					for _ipI72 = 1, #newSelection do
						local v = _ipArr72[_ipI72]
						table.insert(SilentAimSelectedTypes, tostring(v))
					end
					local _ipArr73 = SilentAimZombieTypes
					for _ipI73 = 1, #SilentAimZombieTypes do
						local t = _ipArr73[_ipI73]
						local found = false
						local _ipArr74 = SilentAimSelectedTypes
						for _ipI74 = 1, #SilentAimSelectedTypes do
							if _ipArr74[_ipI74] == t then
								found = true
								break
							end
						end
						if not found then
							SilentAimEnabledTypes[t] = false
						else
							SilentAimEnabledTypes[t] = true
						end
					end
					if GunTab_InitComplete then
						pcall(function()
							local _sc1 = #SilentAimSelectedTypes > 0
							if _sc1 then
										_sc1 = "Selected: " .. table.concat(SilentAimSelectedTypes, ", ")
							end
							Window:Notify({
	title = "Silent Aim Selection",
	content = _sc1 or "No selection",
	icon = getIcon("target"),
	duration = 1,
})
						end)
					end
					refreshSilentAimLoop()
				end)(_toSet(__arr)) end,
})
			-- Silent Aim FOV settings
			Tabs.Gun:CreateToggle({ icon = getIcon("player"),
	name = "Use Fov",
	description = "Only target zombies inside the FOV for Silent Aim.",
	value = SILENT_AIM_USE_FOV,
	flag = "SilentAim_UseFov",
	callback = function(state)
					SILENT_AIM_USE_FOV = state
					updateSilentAimFovCircle()
				end,
})
			Tabs.Gun:CreateToggle({ icon = getIcon("target"),
	name = "Mobile Fov",
	description = "Fov stays in the middle (can be used in pc too).",
	value = SILENT_AIM_MOBILE_FOV,
	flag = "SilentAim_MobileFov",
	callback = function(state)
					SILENT_AIM_MOBILE_FOV = state
					updateSilentAimFovCircle()
				end,
})
			Tabs.Gun:CreateDivider({ text = "FOV Settings", icon = getIcon("target") })
			Tabs.Gun:CreateToggle({ icon = getIcon("target"),
	name = "Show Fov",
	description = "Show the Silent Aim FOV circle (cyan).",
	value = SILENT_AIM_SHOW_FOV,
	flag = "SilentAim_ShowFov",
	callback = function(state)
					SILENT_AIM_SHOW_FOV = state
					updateSilentAimFovCircle()
				end,
})
			Tabs.Gun:CreateSlider({ icon = getIcon("key"),
	name = "Fov Size",
	description = "Change the Silent Aim FOV circle size.",
	range = { 10, 120 },
	increment = 1,
	value = 50,
	flag = "SilentAim_FovSize",
	callback = function(val)
					SILENT_AIM_FOV_SIZE = mathClamp(tonumber(val) or 50, 10, 120)
				end,
})
			-- RenderStepped loop picks up the new size automatically next frame
			Tabs.Gun:CreateSection({ icon = getIcon("save"), name = "Silent Aim - Save Players" });
			Tabs.Gun:CreateToggle({ icon = getIcon("save"),
	name = "Silent Aim Save Players",
	description = "Redirect shots to zombies grabbing players (higher priority than zombie targeting).",
	value = SILENT_AIM_SAVE_PLAYERS_ENABLED,
	flag = "SilentAim_SavePlayers",
	callback = function(state)
					SILENT_AIM_SAVE_PLAYERS_ENABLED = state
					refreshSilentAimLoop()
					Window:Notify({
	title = "Silent Aim Save Players",
	content = state and "Shots will redirect to zombies grabbing players" or "Disabled",
	duration = 2,
	icon = state and "shield" or "x",
})
				end,
})
			-- Silent Aim Save Players Whitelist
			local function getSilentAimSavePlayersNames()
				local names = { "All" }
				local _ipArr75 = Players:GetPlayers()
				for _ipI75 = 1, #_ipArr75 do
					local player = _ipArr75[_ipI75]
					if player ~= LocalPlayer then
						table.insert(names, player.Name)
					end
				end
				return names
			end
			Tabs.Gun:CreateDropdown({ icon = getIcon("save"),
	name = "Save Players Whitelist",
	description = "Only redirect shots to save these players",
	options = getSilentAimSavePlayersNames(),
	multiSelect = true,
	value = { "All" },
	flag = "SilentAim_SavePlayers_Whitelist",
	callback = function(__arr) return (function(selection)
					local filtered = {}
					local hasAll = false
					local _ipArr76 = dictToArray(selection)
					for _ipI76 = 1, #_ipArr76 do
						local name = _ipArr76[_ipI76]
						if name == "All" then
							hasAll = true
						else
							table.insert(filtered, name)
						end
					end
					SilentAimSavePlayersWhitelist = if hasAll then {} else filtered
					if GunTab_InitComplete then
						pcall(function()
							local _sc1 = #SilentAimSavePlayersWhitelist > 0
							if _sc1 then
										_sc1 = "Will only save: " .. table.concat(SilentAimSavePlayersWhitelist, ", ")
							end
							Window:Notify({
	title = "Silent Aim Save Whitelist",
	content = _sc1 or "Will save all players",
	icon = getIcon("alert"),
	duration = 2,
})
						end)
					end
				end)(_toSet(__arr)) end,
})
			Tabs.Gun:CreateToggle({ icon = getIcon("automation"),
	name = "Silent Aim Bomber Near Teammates",
	description = "Only redirect shots to bombers when they are near teammates.",
	value = SILENT_AIM_BOMBER_NEAR_ENABLED,
	flag = "SilentAim_BomberNear",
	callback = function(state)
					SILENT_AIM_BOMBER_NEAR_ENABLED = state
					refreshSilentAimLoop()
					Window:Notify({
	title = "Silent Aim Bomber",
	content = state and "Will only target bombers near teammates" or "Normal bomber targeting",
	duration = 2,
	icon = state and "crosshair" or "x",
})
				end,
})
			-- Silent Aim Bomber Near Whitelist
			local function getSilentAimBomberNearNames()
				local names = { "All" }
				local _ipArr77 = Players:GetPlayers()
				for _ipI77 = 1, #_ipArr77 do
					local player = _ipArr77[_ipI77]
					if player ~= LocalPlayer then
						table.insert(names, player.Name)
					end
				end
				return names
			end
			Tabs.Gun:CreateDropdown({ icon = getIcon("shield"),
	name = "Bomber Near Whitelist",
	description = "Only shoot bombers near these teammates",
	options = getSilentAimBomberNearNames(),
	multiSelect = true,
	value = { "All" },
	flag = "SilentAim_BomberNear_Whitelist",
	callback = function(__arr) return (function(selection)
					local filtered = {}
					local hasAll = false
					local _ipArr78 = dictToArray(selection)
					for _ipI78 = 1, #_ipArr78 do
						local name = _ipArr78[_ipI78]
						if name == "All" then
							hasAll = true
						else
							table.insert(filtered, name)
						end
					end
					SilentAimBomberNearWhitelist = if hasAll then {} else filtered
					if GunTab_InitComplete then
						pcall(function()
							local _sc1 = #SilentAimBomberNearWhitelist > 0
							if _sc1 then
										_sc1 = "Will shoot bombers near: " .. table.concat(SilentAimBomberNearWhitelist, ", ")
							end
							Window:Notify({
	title = "Silent Aim Bomber Near",
	content = _sc1 or "Will shoot near any teammate",
	icon = getIcon("alert"),
	duration = 2,
})
						end)
					end
				end)(_toSet(__arr)) end,
})
			Tabs.Gun:CreateSlider({ icon = getIcon("zap"),
	name = "Prediction",
	description = "Movement lead time in seconds (0.20 is recommended)",
	range = { 0, 1 },
	increment = 0.01,
	value = SA_PREDICTION_LEAD or 0,
	flag = "SilentAim_Prediction",
	callback = function(val)
					SA_PREDICTION_LEAD = mathClamp(tonumber(val) or 0, 0, 1)
				end,
})
			-- End Silent Aim Section scope
			-- ===== AUTO SHOOT SECTION =====
			-- Auto Shoot Section scope
			-- End Auto Shoot Section scope
			-- ===== GUN MOD SECTION =====
			-- Gun Mod Section scope
			GunModSection = (function() Tabs.Gun:CreateSection({ icon = getIcon("disc"), name = "Auto Shoot" }); return Tabs.Gun end)();
			AutoShootSection = Tabs.Gun;
			-- Multi-select dropdown for zombie types to auto-shoot
			Tabs.Gun:CreateDropdown({ icon = getIcon("play"),
	name = "Select Zombie Types To AutoShoot",
	description = "Choose which zombie types to target.",
	options = ShootTypeList,
	multiSelect = true,
	value = {},
	flag = "Shooting_Type_Select",
	callback = function(__arr) return (function(selection)
					local newSelection = dictToArray(selection)
					SelectedShootTypes = {}
					local _ipArr79 = newSelection
					for _ipI79 = 1, #newSelection do
						local v = _ipArr79[_ipI79]
						table.insert(SelectedShootTypes, tostring(v))
					end
					-- Keep EnabledShootTypes consistent: if some types were deselected, disable them
					local _ipArr80 = ShootTypeList
					for _ipI80 = 1, #ShootTypeList do
						local t = _ipArr80[_ipI80]
						local found = false
						local _ipArr81 = SelectedShootTypes
						for _ipI81 = 1, #SelectedShootTypes do
							if _ipArr81[_ipI81] == t then
								found = true
								break
							end
						end
						if not found then
							EnabledShootTypes[t] = false
						end
					end
					if GunTab_InitComplete then
						pcall(function()
							local _sc1 = #SelectedShootTypes > 0
							if _sc1 then
										_sc1 = "Selected: " .. table.concat(SelectedShootTypes, ", ")
							end
							Window:Notify({
	title = "Shooting Selection",
	content = _sc1 or "No selection",
	icon = getIcon("info"),
	duration = 1,
})
						end)
					end
					refreshMainLoop()
				end)(_toSet(__arr)) end,
})
			-- Toggle: enables/disables auto-shoot for selected types
			local AutoShootToggle = Tabs.Gun:CreateToggle({ icon = getIcon("play"),
	name = "Enable Auto Shoot",
	description = "Enable Auto Shooting for the selected zombie types.",
	value = USER_AUTO_SHOOT_TOGGLE,
	flag = "Shooting_Enable_Selected",
	callback = function(state)
					USER_AUTO_SHOOT_TOGGLE = state
					-- If disabled, clear per-type enabled flags
					if not state then
						for t, _ in pairs(EnabledShootTypes) do
							EnabledShootTypes[t] = false
						end
					else
						-- enable all selected types for simplicity
						local _ipArr82 = SelectedShootTypes
						for _ipI82 = 1, #SelectedShootTypes do
							EnabledShootTypes[_ipArr82[_ipI82]] = true
						end
					end
					refreshMainLoop()
				end,
})
			Toggles["Shooting_Enable_Selected"] = AutoShootToggle
			_G.KatchiToggleElements = _G.KatchiToggleElements or {}
			_G.KatchiToggleElements.AutoShoot = AutoShootToggle
			-- Keep "Instant Shoot" behavior but generalized: instant for any selected type
			local InstantShootToggle = Tabs.Gun:CreateToggle({ icon = getIcon("zap"),
	name = "Instant Shoot",
	description = "Instantly shoot selected zombies (No Animations)",
	value = INSTANT_SHOOT_ENABLED,
	flag = "Shooting_Instant",
	callback = function(state)
					INSTANT_SHOOT_ENABLED = state
					APPEAR_DELAY = INSTANT_SHOOT_ENABLED and 0.1 or APPEAR_DELAY_DEFAULT
				end,
})
			Toggles["Shooting_Instant"] = InstantShootToggle
			_G.KatchiToggleElements.InstantShoot = InstantShootToggle
			Tabs.Gun:CreateSlider({ icon = getIcon("zap"),
	name = "Auto Shoot Delay",
	description = "Total time from aiming to firing (seconds). Set higher for smoother rotation.",
	range = { 0.5, 5 },
	increment = 0.1,
	value = AUTO_SHOOT_DELAY or 0.5,
	flag = "Shooting_AutoShootDelay",
	callback = function(val)
					AUTO_SHOOT_DELAY = mathClamp(tonumber(val) or 0.5, 0.3, 10)
				end,
})
			Tabs.Gun:CreateSlider({ icon = getIcon("zap"),
	name = "Prediction",
	description = "Movement lead time in seconds (0.20 is recommended)",
	range = { 0, 1 },
	increment = 0.1,
	value = PREDICTION_DISTANCE or 0,
	flag = "Shooting_Prediction",
	callback = function(val)
					PREDICTION_DISTANCE = mathClamp(tonumber(val) or 0, 0, 50)
				end,
})
			Tabs.Gun:CreateSlider({ icon = getIcon("target"),
	name = "Max Target Range",
	description = "Maximum detection range.",
	range = { 1, 600 },
	increment = 1,
	value = MAX_TARGET_RANGE or 200,
	flag = "Shooting_MaxRange",
	callback = function(val)
					MAX_TARGET_RANGE = val
				end,
})
			-- ===== AUTO SHOOT FOV UI =====
			Tabs.Gun:CreateSection({ icon = getIcon("target"), name = "Prediction / FOV" });
			local UseFovToggle = Tabs.Gun:CreateToggle({ icon = getIcon("player"),
	name = "Use Fov",
	description = "Only target zombies inside the FOV.",
	value = USE_FOV,
	flag = "Shooting_UseFov",
	callback = function(state)
					USE_FOV = state
					updateFovCircle()
				end,
})
			Toggles["Shooting_UseFov"] = UseFovToggle
			_G.KatchiToggleElements.UseFov = UseFovToggle
			Tabs.Gun:CreateToggle({ icon = getIcon("target"),
	name = "Mobile Fov",
	description = "Fov stays in the middle (can be used in pc too).",
	value = MOBILE_FOV,
	flag = "Shooting_MobileFov",
	callback = function(state)
					MOBILE_FOV = state
					updateFovCircle()
				end,
})
			local ShowFovToggle = Tabs.Gun:CreateToggle({ icon = getIcon("target"),
	name = "Show Fov",
	description = "Show the fov circle.",
	value = SHOW_FOV,
	flag = "Shooting_ShowFov",
	callback = function(state)
					SHOW_FOV = state
					updateFovCircle()
				end,
})
			Toggles["Shooting_ShowFov"] = ShowFovToggle
			_G.KatchiToggleElements.ShowFov = ShowFovToggle
			Tabs.Gun:CreateSlider({ icon = getIcon("key"),
	name = "Fov Size",
	description = "Change the FOV circle size.",
	range = { 10, 120 },
	increment = 1,
	value = 50,
	flag = "Shooting_FovSize",
	callback = function(val)
					FOV_SIZE_DEG = mathClamp(tonumber(val) or 50, 10, 120)
				end,
})
			-- RenderStepped loop picks up the new size automatically next frame
			Tabs.Gun:CreateSection({ icon = getIcon("pvp"), name = "Gun Mods / Reload" });
			local WallCheckToggle = Tabs.Gun:CreateToggle({ icon = getIcon("pvp"),
	name = "Wall Check (Raycast)",
	description = "Selected zombies behind walls will be ignored.",
	value = CHECK_WALLS,
	flag = "Shooting_WallCheck",
	callback = function(state)
					CHECK_WALLS = state
				end,
})
			Toggles["Shooting_WallCheck"] = WallCheckToggle
			_G.KatchiToggleElements.WallCheck = WallCheckToggle
			local AutoReloadToggle = Tabs.Gun:CreateToggle({ icon = getIcon("pvp"),
	name = "Auto Reload",
	description = "Automatically reload.",
	value = AUTO_RELOAD_ENABLED,
	flag = "GunMod_AutoReload",
	callback = function(state)
					AUTO_RELOAD_ENABLED = state
					-- LAG FIX: If turning off, immediately disconnect all shot watchers
					if not state then
						disconnectAllToolWatches()
					end
					refreshMainLoop()
				end,
})
			Toggles["GunMod_AutoReload"] = AutoReloadToggle
			_G.KatchiToggleElements.AutoReload = AutoReloadToggle
		end
		-- End Gun Mod Section scope
		-- Hand Mortar Feature scope (reduces local register count)
		do
			local HAND_MORTAR_TIMING_ENABLED = false
			local HAND_MORTAR_DURATION = 5
			-- seconds, displayed with milliseconds
			local HAND_MORTAR_ANIM_IDS = { ["rbxassetid://117522716162453"] = true, ["rbxassetid://83761082384320"] = true }
			local handMortarGui, handMortarUpdateConn, handMortarCameraConn, handMortarEndTick
			local handMortarRunning = false
			local handMortarAnimConn
			-- AnimationPlayed connection
			-- Ensure PlayerGui exists
			local function getPlayerGui()
				local _c = _G.KatchiCachedPlayerGui
				if _c and _c.Parent then
					return _c
				end
				if not LocalPlayer then
					return nil
				end
				local _sc2_s1 = safeGuiParent() or (LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5))
				local pg = _sc2_s1
				if _sc2_s1 then
					_G.KatchiCachedPlayerGui = pg
				end
				return pg
			end
			-- Detect first-person by checking camera position relative to head
			local function isFirstPerson()
				local cam = Workspace.CurrentCamera
				if not cam then
					return false
				end
				local char = LocalPlayer.Character
				if not char then
					return false
				end
				local head = char:FindFirstChild("Head")
				if not head or not head:IsA("BasePart") then
					return false
				end
				-- threshold: if camera is very close to head (inside head), treat as first-person
				return (cam.CFrame.Position - head.Position).Magnitude < 0.7
			end
			-- Create (or reuse) the BillboardGui + ScreenGui
			local function createHandMortarGui()
				-- if existing and parented, return it
				if handMortarGui
					and (handMortarGui.billboard and handMortarGui.billboard.Parent
						or handMortarGui.screen and handMortarGui.screen.Parent)
				then
					return handMortarGui
				end
				local playerGui = getPlayerGui()
				-- BILLBOARD (for 3rd-person)
				local bg = Instance.new("BillboardGui")
				-- Use stealth name for anti-detection
				local _sc6 = _G.getRandomStealthName and _G.getRandomStealthName()
				bg.Name = _sc6 or "TimerBB_" .. math.random(10000, 99999)
				bg.Size = UDim2.new(0, 90, 0, 60)
				bg.StudsOffset = v3new(2.2, 0, 0)
				bg.AlwaysOnTop = true
				bg.MaxDistance = 200
				bg.Parent = playerGui
				local frame = Instance.new("Frame")
				frame.Name = "BG"
				frame.Size = UDim2.new(1, 0, 1, 0)
				frame.BackgroundTransparency = 1
				frame.BorderSizePixel = 0
				frame.Parent = bg
				local plate = Instance.new("Frame")
				plate.Name = "Plate"
				plate.Size = UDim2.new(0, 70, 0, 46)
				plate.Position = UDim2.new(0, 0, 0, 6)
				plate.BackgroundTransparency = 0.5
				plate.BackgroundColor3 = c3rgb(10, 10, 10)
				plate.BorderSizePixel = 0
				plate.Parent = frame
				local barBg = Instance.new("Frame")
				barBg.Name = "BarBg"
				barBg.Size = UDim2.new(0, 10, 0, 36)
				barBg.Position = UDim2.new(0, 6, 0, 5)
				barBg.BackgroundColor3 = c3rgb(40, 40, 40)
				barBg.BorderSizePixel = 0
				barBg.Parent = plate
				barBg.AnchorPoint = v2new(0, 0)
				local fill = Instance.new("Frame")
				fill.Name = "Fill"
				fill.Size = UDim2.new(1, 0, 1, 0)
				fill.Position = UDim2.new(0, 0, 0, 0)
				fill.BackgroundColor3 = c3rgb(180, 80, 0)
				fill.BorderSizePixel = 0
				fill.Parent = barBg
				fill.AnchorPoint = v2new(0, 1)
				fill.Position = UDim2.new(0, 0, 1, 0)
				local lbl = Instance.new("TextLabel")
				lbl.Name = "Timer"
				lbl.Size = UDim2.new(0, 44, 0, 18)
				lbl.Position = UDim2.new(0, 22, 0, 8)
				lbl.BackgroundTransparency = 1
				lbl.TextScaled = false
				lbl.Font = Enum.Font.SourceSansBold
				lbl.TextSize = 16
				lbl.Text = ""
				lbl.TextColor3 = c3rgb(255, 255, 255)
				lbl.Parent = plate
				local title = Instance.new("TextLabel")
				title.Name = "Title"
				title.Size = UDim2.new(0, 44, 0, 14)
				title.Position = UDim2.new(0, 22, 0, 27)
				title.BackgroundTransparency = 1
				title.TextScaled = false
				title.Font = Enum.Font.SourceSans
				title.TextSize = 12
				title.Text = "Hand Mortar"
				title.TextColor3 = c3rgb(200, 200, 200)
				title.Parent = plate
				-- SCREEN (for first-person)  overlay in PlayerGui
				local screen = Instance.new("ScreenGui")
				screen.ResetOnSpawn = false
				if _G.protectGUI then
					_G.protectGUI(screen)
				else
					screen.Parent = playerGui
				end
				-- Use stealth protection
				local sFrame = Instance.new("Frame")
				sFrame.Name = "Plate"
				sFrame.Size = UDim2.new(0, 120, 0, 60)
				-- Position: right of screen center (adjust as needed)
				sFrame.Position = UDim2.new(0.55, 0, 0.45, 0)
				sFrame.AnchorPoint = v2new(0, 0)
				sFrame.BackgroundTransparency = 0.25
				sFrame.BackgroundColor3 = c3rgb(10, 10, 10)
				sFrame.BorderSizePixel = 0
				sFrame.Parent = screen
				local sBarBg = Instance.new("Frame")
				sBarBg.Name = "BarBg"
				sBarBg.Size = UDim2.new(0, 10, 0, 36)
				sBarBg.Position = UDim2.new(0, 6, 0, 12)
				sBarBg.BackgroundColor3 = c3rgb(40, 40, 40)
				sBarBg.BorderSizePixel = 0
				sBarBg.Parent = sFrame
				local sFill = Instance.new("Frame")
				sFill.Name = "Fill"
				sFill.Size = UDim2.new(1, 0, 1, 0)
				sFill.Position = UDim2.new(0, 0, 0, 0)
				sFill.BackgroundColor3 = c3rgb(180, 80, 0)
				sFill.BorderSizePixel = 0
				sFill.Parent = sBarBg
				sFill.AnchorPoint = v2new(0, 1)
				sFill.Position = UDim2.new(0, 0, 1, 0)
				local sTimer = Instance.new("TextLabel")
				sTimer.Name = "Timer"
				sTimer.Size = UDim2.new(0, 80, 0, 24)
				sTimer.Position = UDim2.new(0, 22, 0, 12)
				sTimer.BackgroundTransparency = 1
				sTimer.TextScaled = false
				sTimer.Font = Enum.Font.SourceSansBold
				sTimer.TextSize = 18
				sTimer.Text = ""
				sTimer.TextColor3 = c3rgb(255, 255, 255)
				sTimer.Parent = sFrame
				local sTitle = Instance.new("TextLabel")
				sTitle.Name = "Title"
				sTitle.Size = UDim2.new(0, 80, 0, 16)
				sTitle.Position = UDim2.new(0, 22, 0, 38)
				sTitle.BackgroundTransparency = 1
				sTitle.TextScaled = false
				sTitle.Font = Enum.Font.SourceSans
				sTitle.TextSize = 12
				sTitle.Text = "Hand Mortar"
				sTitle.TextColor3 = c3rgb(200, 200, 200)
				sTitle.Parent = sFrame
				handMortarGui = { billboard = bg, screen = screen }
				-- hide both initially; startHandMortarTimer will set visibility
				bg.Enabled = false
				screen.Enabled = false
				return handMortarGui
			end
			local function destroyHandMortarGui()
				if handMortarUpdateConn then
					pcall(function()
						handMortarUpdateConn:Disconnect()
					end)
					handMortarUpdateConn = nil
				end
				if handMortarCameraConn then
					pcall(function()
						handMortarCameraConn:Disconnect()
					end)
					handMortarCameraConn = nil
				end
				if handMortarGui then
					if handMortarGui.billboard and handMortarGui.billboard.Parent then
						pcall(function()
							handMortarGui.billboard:Destroy()
						end)
					end
					if handMortarGui.screen and handMortarGui.screen.Parent then
						pcall(function()
							handMortarGui.screen:Destroy()
						end)
					end
					handMortarGui = nil
				end
				handMortarRunning = false
				handMortarEndTick = nil
			end
			-- Start/restart the timer for given duration (seconds, float)
			local function startHandMortarTimer(duration)
				if not HAND_MORTAR_TIMING_ENABLED then
					return
				end
				if not duration or type(duration) ~= "number" then
					duration = HAND_MORTAR_DURATION
				end
				-- create gui if not present
				local gui = createHandMortarGui()
				-- attach billboard to head if possible
				local char = LocalPlayer.Character
				if char then
					local _sc2_s1 = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
					local head = _sc2_s1
					if _sc2_s1 and head:IsA("BasePart") and gui.billboard then
						gui.billboard.Adornee = head
					end
				end
				-- mark end tick
				handMortarEndTick = time() + duration
				handMortarRunning = true
				-- Decide initial visibility depending on first/third person
				local _ = (function()
					local fp = isFirstPerson()
					if gui.billboard then
						gui.billboard.Enabled = not fp
					end
					if gui.screen then
						gui.screen.Enabled = fp
					end
				end)();
				-- Listen for camera changes so it toggles during countdown
				if not handMortarCameraConn then
					handMortarCameraConn = RunService.RenderStepped:Connect(function()
						if not handMortarRunning then
							return
						end
						if handMortarGui then
							local fp = isFirstPerson()
							if handMortarGui.billboard then
								handMortarGui.billboard.Enabled = not fp
							end
							if handMortarGui.screen then
								handMortarGui.screen.Enabled = fp
							end
						end
					end)
				end
				-- ensure update connection for fill + text
				if handMortarUpdateConn then
					-- already updating; just restart (the loop will pick new end tick)
					return
				end
				handMortarUpdateConn = RunService.RenderStepped:Connect(function()
					if not handMortarRunning or not handMortarGui then
						destroyHandMortarGui()
						return
					end
					local remaining = mathMax(0, handMortarEndTick - time())
					local ratio = remaining / duration
					ratio = mathClamp(ratio, 0, 1)
					pcall(function()
						-- billboard
						if handMortarGui.billboard and handMortarGui.billboard.Parent then
							local _sc3 = handMortarGui.billboard:FindFirstChild("BG")
								and handMortarGui.billboard.BG:FindFirstChild("Plate")
							local plate = _sc3
							if _sc3 then
								local barBg = plate:FindFirstChild("BarBg")
								if barBg then
									local fillFrame = barBg:FindFirstChild("Fill")
									if fillFrame then
										fillFrame.Size = UDim2.new(1, 0, ratio, 0)
									end
								end
								local timerLabel = plate:FindFirstChild("Timer")
								if timerLabel then
									local ms = mathFloor(remaining * 1000 + 0.5)
									local sec = mathFloor(ms / 1000)
									timerLabel.Text = strFormat("%d.%03ds", sec, ms - sec * 1000)
								end
							end
						end
						-- screen
						if handMortarGui.screen and handMortarGui.screen.Parent then
							local sFrame = handMortarGui.screen:FindFirstChild("Plate")
							if sFrame then
								local sBarBg = sFrame:FindFirstChild("BarBg")
								if sBarBg then
									local sFill = sBarBg:FindFirstChild("Fill")
									if sFill then
										sFill.Size = UDim2.new(1, 0, ratio, 0)
									end
								end
								local sTimer = sFrame:FindFirstChild("Timer")
								if sTimer then
									local ms = mathFloor(remaining * 1000 + 0.5)
									local sec = mathFloor(ms / 1000)
									sTimer.Text = strFormat("%d.%03ds", sec, ms - sec * 1000)
								end
							end
						end
					end)
					if remaining <= 0 then
						-- finished
						destroyHandMortarGui()
					end
				end)
			end
			---------------------------------------------------------------------
			---------------------------------------------------------------------
			local function disconnectHandMortarWatcher()
				if handMortarAnimConn then
					pcall(function()
						handMortarAnimConn:Disconnect()
					end)
					handMortarAnimConn = nil
				end
			end
			local function attachHandMortarWatcher()
				if not HAND_MORTAR_TIMING_ENABLED then
					return
				end
				-- We only need one AnimationPlayed connection; ignore extra calls
				if handMortarAnimConn then
					return
				end
				local char = LocalPlayer.Character
				if not char then
					return
				end
				local hum = char:FindFirstChildOfClass("Humanoid")
				if not hum then
					return
				end
				local function onAnimPlayed(track)
					local _sc1 = track and track.Animation
					local anim = _sc1
					if not _sc1 then
						return
					end
					local id = string.lower(tostring(anim.AnimationId or ""))
					-- If this is one of our Hand Mortar fuse animations, wait 1s then start the 5s countdown
					if HAND_MORTAR_ANIM_IDS[id] then
						-- we wait 1s from the animation start, then show the 5s countdown
						task.delay(1, function()
							-- safety checks
							if not HAND_MORTAR_TIMING_ENABLED then
								return
							end
							if not LocalPlayer.Character then
								return
							end
							-- start the 5s countdown after 1 second delay
							startHandMortarTimer(HAND_MORTAR_DURATION)
						end)
					end
				end
				local ok, conn = pcall(function()
					return hum.AnimationPlayed:Connect(onAnimPlayed)
				end)
				if ok and conn then
					handMortarAnimConn = conn
				end
			end
			local handMortarCharConnection
			local _ = (function()
				if handMortarCharConnection then
					pcall(function()
						handMortarCharConnection:Disconnect()
					end)
				end
				handMortarCharConnection = LocalPlayer.CharacterAdded:Connect(function(newChar)
					task.wait(0.1)
					disconnectHandMortarWatcher()
					if HAND_MORTAR_TIMING_ENABLED then
						attachHandMortarWatcher()
					end
					destroyHandMortarGui()
				end)
			end)();
			-- initial attach if character already loaded
			pcall(function()
				if HAND_MORTAR_TIMING_ENABLED then
					attachHandMortarWatcher()
				end
			end)
			-- UI: Misc section and toggle (only if GunTab exists)
			if GunTab then
			Tabs.Gun:CreateSection({ icon = getIcon("settings"), name = "Misc Gun" });
				MiscGunSection = Tabs.Gun;
				-- UI Toggle
				Tabs.Gun:CreateToggle({ icon = getIcon("activity"),
	name = "Hand Mortar Timing",
	description = "Shows The Timer Of The Mortar Before Blowing Up.",
	value = HAND_MORTAR_TIMING_ENABLED,
	flag = "Misc_HandMortarTiming",
	callback = function(state)
						HAND_MORTAR_TIMING_ENABLED = state
						if state then
							attachHandMortarWatcher()
						else
							disconnectHandMortarWatcher()
							-- cleanup UI if disabled
							destroyHandMortarGui()
						end
					end,
})
			end
		end
		-- End Hand Mortar Feature scope
		-- End hand mortar feature
		-- PERFORMANCE FIX: Mark Gun Tab initialization as complete to enable notifications
		GunTab_InitComplete = true
	end
	_G.KatchiGunUIReady = true
end)
-- ===== UNIVERSAL OBJECTIVE ESP + WAYPOINT =====
do
	local objTab = Tabs.Objective
	objTab:CreateSection({ icon = getIcon("target"), name = "Objective Tools" })

	local statusText = objTab:CreateText({ icon = getIcon("info"), name = "Objective", text = "Scanning..." })

	-- Universal signal: the game broadcasts its objective text to clients. We read
	-- it instead of hardcoding stage names for each map.
	local objectiveText = ""
	local function noteObjectiveText(value)
		if type(value) ~= "string" then
			return
		end
		local lower = value:lower()
		if lower:find("objective", 1, true) or lower:find("destroy", 1, true)
			or lower:find("repair", 1, true) or lower:find("collect", 1, true)
			or lower:find("horde", 1, true) or lower:find("launch", 1, true)
			or lower:find("raise", 1, true) or lower:find("bridge", 1, true)
			or lower:find("survive", 1, true) or lower:find("escort", 1, true) then
			objectiveText = value
		end
	end
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		local systemMessage = rs.Remotes and rs.Remotes:FindFirstChild("SystemMessage")
		if systemMessage and systemMessage.OnClientEvent then
			systemMessage.OnClientEvent:Connect(function(a, b)
				noteObjectiveText(a)
				noteObjectiveText(b)
			end)
		end
		local subtitles = rs.Remotes and rs.Remotes:FindFirstChild("CallForSubtitles")
		if subtitles and subtitles.OnClientEvent then
			subtitles.OnClientEvent:Connect(function(text) noteObjectiveText(text) end)
		end
		local gameplay = rs.Events and rs.Events.Gameplay
		local visualize = gameplay and gameplay:FindFirstChild("VisualizeAction")
		if visualize and visualize.OnClientEvent then
			visualize.OnClientEvent:Connect(function(a, b) noteObjectiveText(a) end)
		end
	end)

	local espEnabled, waypointEnabled = false, false
	local highlights, billboards = {}, {}
	local wpGui, wpHolder, wpArrow, wpLabel

	local function ensureWaypointGui()
		if wpGui and wpGui.Parent then
			return wpGui
		end
		pcall(function()
			local parent = gethui and gethui() or game:GetService("CoreGui")
			wpGui = Instance.new("ScreenGui")
			wpGui.Name = stealthName("waypoint")
			wpGui.IgnoreGuiInset = true
			wpGui.ResetOnSpawn = false
			wpGui.DisplayOrder = UI_ORDER_BASE + 16
			wpGui.Parent = parent

			wpHolder = Instance.new("Frame")
			wpHolder.Size = UDim2.fromOffset(150, 54)
			wpHolder.AnchorPoint = Vector2.new(0.5, 0.5)
			wpHolder.BackgroundTransparency = 1
			wpHolder.Parent = wpGui

			wpArrow = Instance.new("TextLabel")
			wpArrow.Size = UDim2.fromOffset(28, 28)
			wpArrow.Position = UDim2.new(0.5, 0, 0, 0)
			wpArrow.AnchorPoint = Vector2.new(0.5, 0.5)
			wpArrow.BackgroundTransparency = 1
			wpArrow.Text = "▲"
			wpArrow.Font = Enum.Font.GothamBlack
			wpArrow.TextSize = 22
			wpArrow.TextColor3 = c3rgb(249, 38, 114)
			wpArrow.Parent = wpHolder

			wpLabel = Instance.new("TextLabel")
			wpLabel.Size = UDim2.new(1, 0, 0, 22)
			wpLabel.Position = UDim2.new(0.5, 0, 1, -2)
			wpLabel.AnchorPoint = Vector2.new(0.5, 1)
			wpLabel.BackgroundTransparency = 1
			wpLabel.Text = ""
			wpLabel.Font = Enum.Font.GothamBold
			wpLabel.TextSize = 12
			wpLabel.TextColor3 = c3rgb(255, 255, 255)
			wpLabel.Parent = wpHolder
		end)
		return wpGui
	end

	local function clearEsp()
		for i = 1, #highlights do
			pcall(function() highlights[i]:Destroy() end)
		end
		for i = 1, #billboards do
			pcall(function() billboards[i]:Destroy() end)
		end
		table.clear(highlights)
		table.clear(billboards)
	end

	local function clearWaypoint()
		if wpGui then
			pcall(function() wpGui:Destroy() end)
		end
		wpGui, wpHolder, wpArrow, wpLabel = nil, nil, nil, nil
	end

	local function getObjectiveFolder()
		local mapName = workspace:GetAttribute("Map")
		if not mapName or mapName == "" then
			return nil, "Unknown"
		end
		local map = workspace:FindFirstChild(tostring(mapName))
		if not map then
			return nil, tostring(mapName)
		end
		local modes = map:FindFirstChild("Modes")
		local folder = modes and modes:FindFirstChild("Objective")
		return folder, tostring(mapName)
	end

	local function partOf(inst)
		if not inst then
			return nil
		end
		if inst:IsA("BasePart") then
			return inst
		end
		local ok, part = pcall(function()
			return inst:FindFirstChildWhichIsA("BasePart", true)
		end)
		return ok and part or nil
	end

	-- Stage resolver for San Sebastian, derived from the game's Objectives module.
	local function sanSebastian(folder, out)
		local objectives = folder:FindFirstChild("Objectives")
		local gateProg = objectives and objectives:FindFirstChild("GateProgression")
		local gate = folder:FindFirstChild("Gate")
		local hoist = folder:FindFirstChild("GateHoist")
		local shed = folder:FindFirstChild("GunpowderShed")
		local exploded = folder:FindFirstChild("ExpodedShed")
		local planks = folder:FindFirstChild("Planks")
		local crane = folder:FindFirstChild("CraneObj1")
		local rocketTrigger = folder:FindFirstChild("RocketEventTrigger")
		local rocket = folder:FindFirstChild("Rocket")
		local winchTrigger = folder:FindFirstChild("WinchEventTrigger")
		local winch = folder:FindFirstChild("WinchObj")
		local townHorde = folder:FindFirstChild("TownHordeTrigger")
		local horde = folder:FindFirstChild("HordeTrigger")

		local function add(inst, label)
			local part = partOf(inst)
			if part then
				out[#out + 1] = { part = part, label = label }
			end
		end

		if gate and (not gateProg or gateProg.Value < 1) then
			add(hoist or gate, "Raise the gate")
		elseif shed then
			add(shed, "Blow up the gunpowder shed")
		elseif exploded or (planks and #planks:GetChildren() > 0) then
			local found = false
			for _, prompt in folder:GetDescendants() do
				if prompt:IsA("ProximityPrompt") and prompt.Enabled and prompt.Parent then
					local par = prompt.Parent
					if par.Name == "Plank" or tostring(par.Name):find("plank", 1, true) then
						add(par, "Place the bridge planks")
						found = true
						break
					end
				end
			end
			if not found then
				add(planks or exploded, "Use the planks to make a bridge")
			end
		elseif crane then
			local lift = crane:FindFirstChild("Lift")
			local pending
			if lift then
				for _, push in lift:GetChildren() do
					local reached = push:FindFirstChild("Reached")
					if reached and reached.Value == false then
						pending = push
						break
					end
				end
			end
			if pending then
				add(pending, "Roll the barrels to the wall")
			else
				add(crane:FindFirstChild("Capstan") or crane, "Shoot the barrel / work the crane")
			end
		elseif townHorde or horde then
			add(townHorde or horde, "Fend off the horde")
		elseif rocketTrigger or rocket then
			add(rocketTrigger or rocket, "Launch the rocket")
		elseif winchTrigger or winch then
			add(winchTrigger or winch, "Operate the winch / final horde")
		end
	end

	-- Universal fallback: any live objective interactables / trigger parts.
	local function generic(folder, out)
		local seen = {}
		for _, d in folder:GetDescendants() do
			local candidate
			local label
			if d:IsA("ProximityPrompt") and d.Enabled and d.Parent then
				candidate = d.Parent
				label = d.ActionText ~= "" and d.ActionText or "Interact"
			elseif d:IsA("BasePart") and (tostring(d.Name):find("Trigger", 1, true) or tostring(d.Name):find("Event", 1, true)) then
				candidate = d
				label = d.Name
			end
			if candidate and not seen[candidate] then
				local part = partOf(candidate)
				if part and part.Parent then
					seen[candidate] = true
					out[#out + 1] = { part = part, label = label }
				end
			end
			if #out >= 8 then
				break
			end
		end
	end

	local function collectTargets()
		local out = {}
		local folder, mapName = getObjectiveFolder()
		if not folder then
			return out, mapName
		end
		if mapName == "San Sebastian" then
			sanSebastian(folder, out)
		end
		if #out == 0 or objectiveText ~= "" then
			local extra = {}
			generic(folder, extra)
			if objectiveText ~= "" and #extra > 0 then
				local words = {}
				for word in objectiveText:lower():gmatch("%a+") do
					if #word > 3 then
						words[#words + 1] = word
					end
				end
				local scored = {}
				for _, candidate in extra do
					local hay = tostring(candidate.label .. " " .. candidate.part.Name):lower()
					local score = 0
					for _, word in words do
						if hay:find(word, 1, true) then
							score += 1
						end
					end
					candidate.score = score
					scored[#scored + 1] = candidate
				end
				table.sort(scored, function(a, b) return (a.score or 0) > (b.score or 0) end)
				if scored[1] and (scored[1].score or 0) > 0 then
					out = { scored[1] }
				elseif #out == 0 then
					out = { extra[1] }
				end
			elseif #out == 0 and #extra > 0 then
				out = { extra[1] }
			end
		end
		return out, mapName
	end

	local function setEsp(i, target)
		local hl = highlights[i]
		if not hl then
			hl = Instance.new("Highlight")
			hl.FillColor = c3rgb(249, 38, 114)
			hl.OutlineColor = c3rgb(255, 255, 255)
			hl.FillTransparency = 0.72
			hl.OutlineTransparency = 0.1
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlights[i] = hl

			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(190, 38)
			bb.StudsOffset = v3new(0, 3, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 500
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 13
			lbl.TextColor3 = c3rgb(255, 255, 255)
			lbl.Parent = bb
			billboards[i] = { gui = bb, label = lbl }
		end
		hl.Adornee = target.part
		hl.Parent = target.part
		local bb = billboards[i]
		bb.gui.Adornee = target.part
		bb.gui.Parent = target.part
		bb.label.Text = target.label .. "\n" .. tostring(mathFloor((LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") and (target.part.Position - LocalPlayer.Character.HumanoidRootPart.Position).Magnitude) or 0)) .. "m"
	end

	local running = false
	task.spawn(function()
		while true do
			task.wait(0.2)
			if not (espEnabled or waypointEnabled) then
				if running then
					running = false
					clearEsp()
					clearWaypoint()
					pcall(function() statusText:Set("Objective ESP off") end)
				end
				continue
			end
			running = true
			local targets, mapName = collectTargets()
			local cam = workspace.CurrentCamera
			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

			if espEnabled then
				for i = #highlights, 1, -1 do
					if i > #targets then
						pcall(function() highlights[i]:Destroy() end)
						pcall(function() billboards[i].gui:Destroy() end)
						table.remove(highlights, i)
						table.remove(billboards, i)
					end
				end
				for i, target in targets do
					pcall(setEsp, i, target)
				end
			elseif #highlights > 0 then
				clearEsp()
			end

			local names = {}
			for _, t in targets do
				names[#names + 1] = t.label
			end
			pcall(function()
				statusText:Set(mapName .. "\n" .. (#names > 0 and table.concat(names, " | ") or "No active objective found"))
			end)

			if waypointEnabled and cam and hrp and #targets > 0 then
				ensureWaypointGui()
				-- nearest target
				local best, bestD = targets[1], mathHuge
				for _, t in targets do
					local d = (t.part.Position - hrp.Position).Magnitude
					if d < bestD then best, bestD = t, d end
				end
				pcall(function()
					local screen, onScreen = cam:WorldToScreenPoint(best.part.Position)
					local vp = cam.ViewportSize
					local x = mathClamp(screen.X, 90, vp.X - 90)
					local y = mathClamp(screen.Y, 70, vp.Y - 70)
					if not onScreen and screen.Z < 0 then
						x, y = vp.X - x, vp.Y - y
					end
					wpHolder.Position = UDim2.fromOffset(x, y)
					wpArrow.Rotation = onScreen and 0 or 180
					wpLabel.Text = best.label .. "  " .. tostring(mathFloor(bestD)) .. "m"
				end)
			elseif wpGui then
				clearWaypoint()
			end
		end
	end)

	objTab:CreateToggle({ icon = getIcon("esp"), name = "Objective ESP", flag = "ObjectiveEsp",
		description = "Highlights the current objective target with a label and distance.",
		callback = function(v) espEnabled = v end })
	objTab:CreateToggle({ icon = getIcon("target"), name = "Objective Waypoint", flag = "ObjectiveWaypoint",
		description = "Screen-space arrow pointing to the nearest objective.",
		callback = function(v) waypointEnabled = v end })

	_G.KatchiObjectiveCleanup = function()
		espEnabled, waypointEnabled = false, false
		clearEsp()
		clearWaypoint()
	end
end

-- End Gun Tab UI Section scope
-- ==================== end Gun Modifiers port ====================
-- First autoload ran before the UI existed; re-apply now that every element
-- is built (restores late-created elements + stashes lazy toggle keybinds).
do
	local t0 = os.clock()
	while not _G.KatchiGunUIReady and os.clock() - t0 < 5 do
		task.wait(0.1)
	end
end
_G.KatchiSuppressConfigNotify = true
-- Re-apply the saved configuration now that every element exists.
pcall(function()
	Window:Load(KATCHI_CONFIG_NAME)
end)
task.wait(0.5)
-- arm autosave only after the load's silent window has passed
task.delay(1.2, function()
	_G.KatchiSuppressConfigNotify = false
	_G.KatchiAutoSaveArmed = true
end)
task.wait(0.35)
-- Modern notification renderer (Jnkie-style cards). Kept as a plain local
-- function and a plain global hook: the obfuscator cannot parse the loader's
-- macro form of this registration, so the loader hook is not referenced at
-- all - anything that wants the renderer can use the global.
local function katchiModernNotify(title, message, duration, kind)
	local parent
	local huiOk, hui = pcall(function()
		if gethui then
			return gethui()
		end
	end)
	if huiOk and hui then
		parent = hui
	end
	if not parent then
		parent = game:GetService("CoreGui")
	end
	local TS = game:GetService("TweenService")
	local _sc1_s1 = parent:FindFirstChild(stealthName("notify")) or Instance.new("ScreenGui")
	local gui = _sc1_s1
	_sc1_s1.Name, _sc1_s1.ResetOnSpawn, _sc1_s1.DisplayOrder, _sc1_s1.Parent = stealthName("notify"), false, UI_ORDER_BASE, parent
	local _sc2_s1 = _sc1_s1:FindFirstChild("Holder") or Instance.new("Frame")
	local holder = _sc2_s1
	_sc2_s1.Name, _sc2_s1.BackgroundTransparency = "Holder", 1
	_sc2_s1.AnchorPoint, _sc2_s1.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 16)
	_sc2_s1.Size = UDim2.new(0, math.min(320, math.max(180, (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 360) - 24)), 1, -32)
	holder.Parent = gui
	if not holder:FindFirstChildOfClass("UIListLayout") then
		local list = Instance.new("UIListLayout", holder)
		list.VerticalAlignment, list.Padding = Enum.VerticalAlignment.Top, UDim.new(0, 8)
	end
	local _sc4_s1 = ({ Info = Color3.fromRGB(100, 160, 255), Success = Color3.fromRGB(70, 210, 110),
		Warning = Color3.fromRGB(255, 190, 60), Error = Color3.fromRGB(255, 80, 90)
	})[kind] or Color3.fromRGB(100, 160, 255)
	local body = tostring(message or ""):sub(1, 400)
	local height = math.clamp(game:GetService("TextService"):GetTextSize(
			body,
			13,
			Enum.Font.Gotham,
			Vector2.new(holder.Size.X.Offset - 40, 1000)
		).Y
		+ 48, 72, 190)
	local n = Instance.new("Frame", holder)
	n.Size, n.BackgroundColor3, n.BorderSizePixel = UDim2.new(1, 0, 0, height), Color3.fromRGB(16, 16, 20), 0
	n.BackgroundTransparency, n.ClipsDescendants = 1, true
	Instance.new("UICorner", n).CornerRadius = UDim.new(0, 12)
	local stroke = Instance.new("UIStroke", n)
	stroke.Color, stroke.Transparency = _sc4_s1, 0.55
	local accent = Instance.new("Frame", n)
	accent.Size, accent.BackgroundColor3, accent.BorderSizePixel = UDim2.new(0, 4, 1, 0), _sc4_s1, 0
	local heading = Instance.new("TextLabel", n)
	heading.BackgroundTransparency, heading.Position, heading.Size = 1, UDim2.new(0, 16, 0, 9), UDim2.new(1, -28, 0, 21)
	heading.Font, heading.TextSize, heading.TextColor3 = Enum.Font.GothamBold, 14, Color3.fromRGB(245, 245, 250)
	heading.Text, heading.TextXAlignment, heading.TextTruncate = tostring(title or "Notification"):sub(1, 80), Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
	local detail = Instance.new("TextLabel", n)
	detail.BackgroundTransparency, detail.Position, detail.Size = 1, UDim2.new(0, 16, 0, 33), UDim2.new(1, -28, 0, height - 40)
	detail.Font, detail.TextSize, detail.TextColor3 = Enum.Font.Gotham, 13, Color3.fromRGB(170, 170, 182)
	detail.Text, detail.TextWrapped = body, true
	detail.TextXAlignment, detail.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	duration = math.clamp(tonumber(duration) or 5, 2, 15)
	TS:Create(n, TweenInfo.new(0.2), { BackgroundTransparency = 0 }):Play()
	task.delay(duration, function()
		if not n.Parent then
			return
		end
		TS:Create(n, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		task.wait(0.22)
		n:Destroy()
	end)
end
-- Expose the renderer for anything that wants it (loader included).
_G.KatchiModernNotify = katchiModernNotify