local scriptUrl = "https://raw.githubusercontent.com/broketoe123/General/refs/heads/main/scripts/test/treasurefarm.luau"
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Window = WindUI:CreateWindow({
	Title = "Unnamed Hub - " .. game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name,
	Icon = "compass",
	Author = "stun3d",
	Folder = "+1LFT",
	Size = UDim2.fromOffset(580, 460),
	Theme = "Dark"
})
Window:ToggleTransparency(true)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")

local LP = Players.LocalPlayer

local CONFIG = {
	MinLuck = 430,
	MinBaseLuck = 0,
	MinRarity = "Divine",
	MinMutation = "Galaxy",
	MaxPick = 3,
	BreakLimit = 30,
	FastFarm = true,
	MaxStageSkip = 15,
	StopLuck = 0,
	FastLimit = 0.05,
	FastWait = 0.15,
	BreakDelay = 0.35,
	EarlyStopDelay = 0.8,
	PickInterval = 0.05,
	TeleportDelay = 0.0001,
	PickTimeout = 10,
	AllowNonStage = false,
	DamagePerSecond = 1,
	StartCF = CFrame.new(83, 122, -746),
	LowerBy = 30,
}

local RT = {
	reportedErrors = {},
	biomeLastTry = 0,
	fuseLock = false,
	biomeMergeRunning = false,
	biomeMachineRunning = false,
	fuseLoopRunning = false,
	placeLoopRunning = false,
	strengthCache = 0,
	strengthTick = 0,
	lastFastSkip = 0,
}

local SUFFIX = {
	[""] = 1, K = 1e3, M = 1e6, B = 1e9, T = 1e12, Q = 1e15, Qa = 1e15, Qi = 1e18,
	Sx = 1e21, Sp = 1e24, Oc = 1e27, No = 1e30, Dc = 1e33,
}

local Stones = nil
pcall(function()
	Stones = require(ReplicatedStorage.Shared.Data.Stones)
end)

local function findModule(names)
	for _, m in ipairs(ReplicatedStorage:GetDescendants()) do
		if m:IsA("ModuleScript") then
			for _, n in ipairs(names) do
				if m.Name:lower() == n then
					local ok, data = pcall(require, m)
					if ok and type(data) == "table" then
						return data
					end
				end
			end
		end
	end
	return nil
end

local TreasureData = findModule({ "treasures", "treasure", "treasuredata", "treasureitems" })
local VariantData = findModule({ "variants", "variant", "treasurevariants", "variantdata", "mutations" })
local RarityModule = findModule({ "rarities", "rarity", "raritydata", "tiers", "tierdata" })
local IndexModule = findModule({ "index", "indexdata" })

do
	local function requirePath(fn)
		return function()
			local ok, v = pcall(fn)
			return ok and v ~= nil
		end
	end

	local checks = {
		{ "Treasures", function() return type(TreasureData) == "table" and type(TreasureData.Items) == "table" end },
		{ "Variants", function() return type(VariantData) == "table" end },
		{ "Rarities", function() return type(RarityModule) == "table" end },
		{ "Index.FullBoost", function() return type(IndexModule) == "table" and type(IndexModule.FullBoost) == "table" end },
		{ "Stones", function() return type(Stones) == "table" end },
		{ "Relics", requirePath(function() return require(ReplicatedStorage.Shared.Data.Relics) end) },
		{ "BiomeUtils", requirePath(function() return require(ReplicatedStorage.Shared.Modules.BiomeUtils) end) },
		{ "CraftingSelection", requirePath(function() return require(ReplicatedStorage.Shared.Modules.CraftingSelection) end) },
		{ "CraftingUtils", requirePath(function() return require(ReplicatedStorage.Shared.Modules.CraftingUtils) end) },
		{ "CraftingJobs", requirePath(function() return require(ReplicatedStorage.Shared.Modules.CraftingJobs) end) },
		{ "UpgradeUtils", requirePath(function() return require(ReplicatedStorage.Shared.Modules.UpgradeUtils) end) },
		{ "DataAggregation", requirePath(function() return require(LP.PlayerScripts.ClientModules.DataAggregation) end) },
	}

	local function missingList()
		local miss = {}
		for _, c in ipairs(checks) do
			local ok, res = pcall(c[2])
			if not (ok and res) then
				table.insert(miss, c[1])
			end
		end
		return miss
	end

	-- Cho game load tối đa 20s trước khi từ chối
	local deadline = os.clock() + 20
	local miss = missingList()
	while #miss > 0 and os.clock() < deadline do
		task.wait(1)
		TreasureData = TreasureData and type(TreasureData.Items) == "table" and TreasureData
			or findModule({ "treasures", "treasure", "treasuredata", "treasureitems" })
		VariantData = VariantData or findModule({ "variants", "variant", "treasurevariants", "variantdata", "mutations" })
		RarityModule = RarityModule or findModule({ "rarities", "rarity", "raritydata", "tiers", "tierdata" })
		IndexModule = IndexModule or findModule({ "index", "indexdata" })
		if not Stones then
			pcall(function()
				Stones = require(ReplicatedStorage.Shared.Data.Stones)
			end)
		end
		miss = missingList()
	end

	if #miss > 0 then
		local msg = "Missing modules: " .. table.concat(miss, ", ") .. ". Script stopped, settings untouched."
		warn("[Unnamed Hub] " .. msg)
		pcall(function()
			WindUI:Notify({ Title = "Script refused to run", Content = msg, Duration = 15 })
		end)
		task.wait(0.5)
		pcall(function()
			Window:Destroy()
		end)
		do return end
	end
end

local RARITY_LIST = {}
local RARITY_ORDER = {}

do
	local entries = {}
	if type(RarityModule) == "table" then
		local src = type(RarityModule.Rarities) == "table" and RarityModule.Rarities or RarityModule
		for key, data in pairs(src) do
			if type(data) == "table" then
				local name = data.DisplayName or data.Name or (type(key) == "string" and key)
				local rank = tonumber(data.id or data.Order or data.Rank or data.Index) or 999
				local multi = tonumber(data.Multiplier or data.MutationMulti or data.Multi or data.LuckMulti) or 0
				if type(name) == "string" then
					table.insert(entries, { name = name, rank = rank, multi = multi })
				end
			end
		end
	end
	table.sort(entries, function(a, b)
		if a.multi ~= b.multi then
			return a.multi > b.multi
		end
		if a.rank ~= b.rank then
			return a.rank > b.rank
		end
		return a.name < b.name
	end)
	for _, item in ipairs(entries) do
		table.insert(RARITY_LIST, item.name)
		RARITY_ORDER[item.name] = item.rank
	end
	if #RARITY_LIST > 0 and not RARITY_ORDER[CONFIG.MinRarity] then
		CONFIG.MinRarity = RARITY_LIST[1]
	end
end

local MUTATION_LIST = {}
local MUTATION_ORDER = {}
local MUTATION_BOOST = {}
local MUTATION_MULTI = {}

do
	local entries = {}
	local names = {}
	local seen = {}

	if type(VariantData) == "table" then
		for key, data in pairs(VariantData) do
			if type(data) == "table" then
				local mName = type(data.DisplayName) == "string" and data.DisplayName or (type(key) == "string" and key)
				local multi = tonumber(data.MutationMulti or data.Multiplier or data.Multi)
				if mName and not seen[mName] then
					seen[mName] = true
					table.insert(names, mName)
					if type(multi) == "number" then
						MUTATION_MULTI[mName] = multi
					end
				end
			end
		end
	end

	local boostTbl = type(IndexModule) == "table" and type(IndexModule.FullBoost) == "table" and IndexModule.FullBoost or nil
	if boostTbl then
		for mName, boost in pairs(boostTbl) do
			if type(mName) == "string" and type(boost) == "number" then
				MUTATION_BOOST[mName] = boost
				if not seen[mName] then
					seen[mName] = true
					table.insert(names, mName)
				end
				if not MUTATION_MULTI[mName] then
					MUTATION_MULTI[mName] = (mName == "Normal") and 1 or (0.8 + boost)
				end
			end
		end
	end

	for _, mName in ipairs(names) do
		local multi = MUTATION_MULTI[mName] or 1
		MUTATION_MULTI[mName] = multi
		table.insert(entries, { name = mName, multi = multi })
	end

	table.sort(entries, function(a, b)
		if a.multi ~= b.multi then
			return a.multi < b.multi
		end
		return a.name < b.name
	end)

	for idx, item in ipairs(entries) do
		table.insert(MUTATION_LIST, item.name)
		MUTATION_ORDER[item.name] = idx
	end

	if not MUTATION_ORDER[CONFIG.MinMutation] then
		if MUTATION_ORDER["Galaxy"] then
			CONFIG.MinMutation = "Galaxy"
		elseif MUTATION_ORDER["Rainbow"] then
			CONFIG.MinMutation = "Rainbow"
		elseif #MUTATION_LIST > 0 then
			CONFIG.MinMutation = MUTATION_LIST[#MUTATION_LIST]
		end
	end
end

local whitelistMutations = {}

local function fillMutationsFrom(name)
	table.clear(whitelistMutations)
	local minRank = MUTATION_ORDER[name] or 0
	for mName, rank in pairs(MUTATION_ORDER) do
		if rank >= minRank then
			whitelistMutations[mName] = true
		end
	end
end

fillMutationsFrom(CONFIG.MinMutation)

local TREASURE_LIST = {}
local TREASURE_BASE = {}

do
	local seenNames = {}
	local entries = {}
	local items = type(TreasureData) == "table" and TreasureData.Items
	if type(items) == "table" then
		for key, entry in pairs(items) do
			local name = type(entry) == "table" and entry.DisplayName or key
			if type(name) == "string" and not seenNames[name] then
				seenNames[name] = true
				local base = 0
				if type(entry) == "table" then
					local raw = entry.LuckBonus or entry.Luck or entry.BaseLuck or entry.MinimumLuckBonus
					if type(raw) == "number" then
						base = raw * 100
					end
				end
				TREASURE_BASE[name] = base
				table.insert(entries, { name = name, base = base })
			end
		end
	end
	table.sort(entries, function(a, b)
		if a.base ~= b.base then
			return a.base > b.base
		end
		return a.name < b.name
	end)
	for _, e in ipairs(entries) do
		table.insert(TREASURE_LIST, e.name)
	end
end

local PRIORITY_OPTIONS = {
	"Filter (Luck/Rarity)",
	"Whitelist",
	"New Index",
	"Biome Required",
	"Relic Required",
}

local collectPriorityOrder = table.clone(PRIORITY_OPTIONS)

local RELIC_ITEMS = {}
local RELIC_ORDER = {}

do
	local ok, mod = pcall(function()
		return require(ReplicatedStorage.Shared.Data.Relics)
	end)
	local items = ok and type(mod) == "table" and mod.Items
	if type(items) == "table" then
		for key, entry in pairs(items) do
			if type(entry) == "table" then
				local cash = type(entry.CashBonus) == "table" and entry.CashBonus[0] or 0
				RELIC_ITEMS[key] = { name = entry.DisplayName or key, rarity = entry.Rarity or "", cash = cash }
				table.insert(RELIC_ORDER, key)
			end
		end
	end
	table.sort(RELIC_ORDER, function(a, b)
		local x, y = RELIC_ITEMS[a], RELIC_ITEMS[b]
		if x.cash ~= y.cash then
			return x.cash > y.cash
		end
		return x.name < y.name
	end)
end

local running = false
local stopFlag = false
local autoFarmEnabled = false
local earlyStopEnabled = true
local autoIndexEnabled = false
local farmUntilStageId = nil
local noclipConn = nil
local fastSkipped = {}
local frozenStrength = nil
local invisibleOn = true
local hideStonesOn = true
local autoFuseEnabled = false
local autoPlaceEnabled = false
local selectedBiomes = {}
local keepBiomeStar = true
local minBaseItem = nil
local blacklistTreasures = {}
local blacklistMutations = {}
local holdSaveAmount = 1
local holdWhitelist = { Ultimates = true }
local function treasureRarityOfKey(key)
	local data = TreasureData
	local items = type(data) == "table" and data.Items
	local alias = type(data) == "table" and data.KeyAliases
	local entry = items and (items[key] or (alias and alias[key] and items[alias[key]]))
	return type(entry) == "table" and type(entry.Rarity) == "string" and entry.Rarity or ""
end
local function treasureNameOfKey(key)
	local items = type(TreasureData) == "table" and TreasureData.Items
	local entry = items and (items[key] or items[tonumber(key)])
	return type(entry) == "table" and entry.DisplayName or tostring(key)
end
local function holdAllowed(key, star)
	if star ~= 0 then
		return false
	end
	if holdWhitelist.Ultimates and treasureRarityOfKey(key):lower() == "ultimate" then
		return true
	end
	return holdWhitelist[treasureNameOfKey(key)] == true
end
local FavRemote
pcall(function()
	FavRemote = ReplicatedStorage.Shared.Packages.TypedRemote.ToggleFavorite
end)
local function setFavorite(uuid, value)
	task.spawn(function()
		pcall(function()
			FavRemote:FireServer(uuid, value)
		end)
	end)
end
local farmBlacklistMutations = {}
do
	local lowerToName = {}
	for name in pairs(MUTATION_ORDER) do
		lowerToName[name:lower()] = name
	end
	for _, n in ipairs({ "Gold", "Diamond", "Galaxy", "Halloween", "Chromatic", "Glitch" }) do
		local real = lowerToName[n:lower()] or (next(MUTATION_ORDER) == nil and n or nil)
		if real and real:lower() ~= "normal" then
			farmBlacklistMutations[real] = true
		end
	end
end
local autoCollectRequired = false
local autoMergeTarget = false
local autoUseMachine = false
local maxStarFuse = 5
local whitelistTreasures = {}
local whitelistRarity = {}
local whitelistRelics = {}
local autoCollectRelics = false
local autoMergeRelic = false
local autoUseRelicMachine = false

local Ext = {
	walkSpeed = 50,
	jumpPower = 100,
	autoWalk = false,
	autoJump = false,
	infJump = false,
	instantPrompt = false,
	antiAfk = false,
	autoBoost = false,
	autoClick = false,
	autoRejoin = false,
	autoExec = false,
	execQueued = false,
	rejoinQueued = false,
	rejoining = false,
}

local DBG = {
	collectLogOn = false,
	stageLogOn = false,
	dbItemWhitelist = {},
	dbMutWhitelist = {},
	dbOn = false,
	dbAlways = false,
}

local function keysOf(set)
	local out = {}
	for k in pairs(set) do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

local function fillSet(set, list, excludeNormal)
	table.clear(set)
	if type(list) == "table" then
		for _, v in ipairs(list) do
			if type(v) == "string" and not (excludeNormal and v:lower() == "normal") then
				set[v] = true
			end
		end
	end
end

local function normalizePriorityOrder(list)
	local out, seen = {}, {}
	if type(list) == "table" then
		for _, name in ipairs(list) do
			if table.find(PRIORITY_OPTIONS, name) and not seen[name] then
				seen[name] = true
				table.insert(out, name)
			end
		end
	end
	for _, name in ipairs(PRIORITY_OPTIONS) do
		if not seen[name] then
			seen[name] = true
			table.insert(out, name)
		end
	end
	return out
end

local Store = {
	dir = "stun3d_TreasureFarm",
	default = "main",
	legacy = "stun3d_TreasureFarm.json",
	name = "main",
	autoSave = true,
	autoLoad = true,
	loading = false,
}

function Store.path(name)
	return Store.dir .. "/" .. name .. ".json"
end

function Store.cleanName(text)
	local name = tostring(text or ""):gsub("[^%w%-_ ]", ""):gsub("^[%s_]+", ""):gsub("%s+$", "")
	return name ~= "" and name or nil
end

function Store.ensureDir()
	if makefolder and isfolder and not isfolder(Store.dir) then
		pcall(makefolder, Store.dir)
	end
end

function Store.writeMeta()
	if not writefile then
		return
	end
	Store.ensureDir()
	pcall(function()
		writefile(
			Store.dir .. "/_meta.json",
			HttpService:JSONEncode({
				Current = Store.name,
				AutoSave = Store.autoSave,
				AutoLoad = Store.autoLoad,
				AutoExecute = Ext.autoExec,
			})
		)
	end)
end

function Store.loaderSource()
	if type(scriptUrl) == "string" and scriptUrl:match("^https?://") then
		return 'loadstring(game:HttpGet("' .. scriptUrl .. '"))()'
	end
	return nil
end

function Store.list()
	local names = {}
	if listfiles then
		pcall(function()
			for _, path in ipairs(listfiles(Store.dir)) do
				local name = path:match("([^/\\]+)%.json$")
				if name and name:sub(1, 1) ~= "_" then
					table.insert(names, name)
				end
			end
		end)
	end
	if not table.find(names, Store.name) then
		table.insert(names, Store.name)
	end
	table.sort(names)
	return names
end

function Store.read(name)
	if type(name) ~= "string" or name:sub(1, 1) == "_" or not (isfile and readfile) then
		return nil
	end
	local file = Store.path(name)
	if not isfile(file) then
		if name ~= Store.default or not isfile(Store.legacy) then
			return nil
		end
		file = Store.legacy
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(file))
	end)
	return ok and type(data) == "table" and data or nil
end

if isfile and readfile and isfile(Store.dir .. "/_meta.json") then
	local ok, meta = pcall(function()
		return HttpService:JSONDecode(readfile(Store.dir .. "/_meta.json"))
	end)
	if ok and type(meta) == "table" then
		if type(meta.Current) == "string" and Store.cleanName(meta.Current) == meta.Current then
			Store.name = meta.Current
		end
		if type(meta.AutoSave) == "boolean" then
			Store.autoSave = meta.AutoSave
		end
		if type(meta.AutoLoad) == "boolean" then
			Store.autoLoad = meta.AutoLoad
		end
	end
end

local function writeConfig(name)
	if not writefile then
		return
	end
	Store.ensureDir()
	pcall(function()
		writefile(Store.path(name), HttpService:JSONEncode({
			MinLuck = CONFIG.MinLuck,
			MinBaseItem = minBaseItem,
			KeepBiomeStar = keepBiomeStar,
			BlacklistTreasures = keysOf(blacklistTreasures),
			BlacklistMutations = keysOf(blacklistMutations),
			HoldSaveAmount = holdSaveAmount,
			HoldWhitelist = keysOf(holdWhitelist),
			FarmBlacklistMutations = keysOf(farmBlacklistMutations),
			MinRarity = CONFIG.MinRarity,
			WhitelistMutations = keysOf(whitelistMutations),
			FastFarm = CONFIG.FastFarm,
			EarlyStop = earlyStopEnabled,
			AutoIndex = autoIndexEnabled,
			Invisible = invisibleOn,
			HideStones = hideStonesOn,
			MaxStage = farmUntilStageId,
			MaxStageSkip = CONFIG.MaxStageSkip,
			StopLuck = CONFIG.StopLuck,
			AutoFuse = autoFuseEnabled,
			AutoPlace = autoPlaceEnabled,
			Biomes = keysOf(selectedBiomes),
			AutoCollectRequired = autoCollectRequired,
			AutoMergeTarget = autoMergeTarget,
			MaxStarFuse = maxStarFuse,
			WhitelistTreasures = keysOf(whitelistTreasures),
			WhitelistRarity = keysOf(whitelistRarity),
			CollectPriority = collectPriorityOrder,
			WhitelistRelics = keysOf(whitelistRelics),
			AutoCollectRelics = autoCollectRelics,
			AutoMergeRelic = autoMergeRelic,
			AutoUseRelicMachine = autoUseRelicMachine,
			WalkSpeed = Ext.walkSpeed,
			JumpPower = Ext.jumpPower,
			AutoWalkSpeed = Ext.autoWalk,
			AutoJumpPower = Ext.autoJump,
			InfinityJump = Ext.infJump,
			InstantPrompt = Ext.instantPrompt,
			AntiAFK = Ext.antiAfk,
			AutoBoostTrain = Ext.autoBoost,
			AutoClickTrain = Ext.autoClick,
			AutoRejoin = Ext.autoRejoin,
			AutoExecute = Ext.autoExec,
			LastRejoin = Ext.lastRejoin or 0,
			AutoFarm = Ext.autoRejoin and autoFarmEnabled or false,
			AutoUseMachine = Ext.autoRejoin and autoUseMachine or false,
			BlackScreen = Ext.autoRejoin and game:GetService("CoreGui"):FindFirstChild("MobileBlackScreen") ~= nil or false,
			LogCollect = DBG.collectLogOn,
			LogStage = DBG.stageLogOn,
			LogDatabase = DBG.dbOn,
			LogDatabaseAlways = DBG.dbAlways,
			DbItemWhitelist = keysOf(DBG.dbItemWhitelist),
			DbMutWhitelist = keysOf(DBG.dbMutWhitelist),
		}))
	end)
end

local function saveSettings()
	if not Store.autoSave or Store.loading then
		return
	end
	writeConfig(Store.name)
end

local function loadSettings(name)
	local data = Store.read(name)
	if not data then
		return false
	end
	if type(data.MinLuck) == "number" then
		CONFIG.MinLuck = data.MinLuck
	end
	if type(data.MinBaseItem) == "string" and TREASURE_BASE[data.MinBaseItem] then
		minBaseItem = data.MinBaseItem
		CONFIG.MinBaseLuck = TREASURE_BASE[data.MinBaseItem]
	end
	if type(data.KeepBiomeStar) == "boolean" then
		keepBiomeStar = data.KeepBiomeStar
	end
	fillSet(blacklistTreasures, data.BlacklistTreasures)
	fillSet(blacklistMutations, data.BlacklistMutations, true)
	if type(data.HoldSaveAmount) == "number" then
		holdSaveAmount = math.clamp(math.floor(data.HoldSaveAmount), 1, 10)
	end
	if type(data.HoldWhitelist) == "table" then
		table.clear(holdWhitelist)
		fillSet(holdWhitelist, data.HoldWhitelist)
	end
	if type(data.FarmBlacklistMutations) == "table" then
		fillSet(farmBlacklistMutations, data.FarmBlacklistMutations)
	end
	if RARITY_ORDER[data.MinRarity] then
		CONFIG.MinRarity = data.MinRarity
	end
	if type(data.WhitelistMutations) == "table" then
		fillSet(whitelistMutations, data.WhitelistMutations)
	elseif MUTATION_ORDER[data.MinMutation] then
		fillMutationsFrom(data.MinMutation)
	end
	if type(data.FastFarm) == "boolean" then
		CONFIG.FastFarm = data.FastFarm
	end
	if type(data.EarlyStop) == "boolean" then
		earlyStopEnabled = data.EarlyStop
	end
	if type(data.AutoIndex) == "boolean" then
		autoIndexEnabled = data.AutoIndex
	end
	if type(data.Invisible) == "boolean" then
		invisibleOn = data.Invisible
	end
	if type(data.HideStones) == "boolean" then
		hideStonesOn = data.HideStones
	end
	if type(data.MaxStage) == "number" then
		farmUntilStageId = data.MaxStage
	end
	if type(data.MaxStageSkip) == "number" then
		CONFIG.MaxStageSkip = data.MaxStageSkip
	end
	if type(data.StopLuck) == "number" and data.StopLuck >= 0 then
		CONFIG.StopLuck = data.StopLuck
	end
	if type(data.AutoFuse) == "boolean" then
		autoFuseEnabled = data.AutoFuse
	end
	if type(data.AutoPlace) == "boolean" then
		autoPlaceEnabled = data.AutoPlace
	end
	fillSet(selectedBiomes, data.Biomes)
	if type(data.AutoCollectRequired) == "boolean" then
		autoCollectRequired = data.AutoCollectRequired
	end
	if type(data.AutoMergeTarget) == "boolean" then
		autoMergeTarget = data.AutoMergeTarget
	end
	if type(data.MaxStarFuse) == "number" then
		maxStarFuse = math.clamp(data.MaxStarFuse, 1, 5)
	end
	fillSet(whitelistTreasures, data.WhitelistTreasures)
	fillSet(whitelistRarity, data.WhitelistRarity)
	if type(data.CollectPriority) == "table" then
		collectPriorityOrder = normalizePriorityOrder(data.CollectPriority)
	end
	fillSet(whitelistRelics, data.WhitelistRelics)
	if type(data.AutoCollectRelics) == "boolean" then
		autoCollectRelics = data.AutoCollectRelics
	end
	if type(data.AutoMergeRelic) == "boolean" then
		autoMergeRelic = data.AutoMergeRelic
	end
	if type(data.AutoUseRelicMachine) == "boolean" then
		autoUseRelicMachine = data.AutoUseRelicMachine
	end
	if type(data.WalkSpeed) == "number" then
		Ext.walkSpeed = math.clamp(data.WalkSpeed, 16, 100)
	end
	if type(data.JumpPower) == "number" then
		Ext.jumpPower = math.clamp(data.JumpPower, 100, 200)
	end
	for key, field in pairs({
		AutoWalkSpeed = "autoWalk",
		AutoJumpPower = "autoJump",
		InfinityJump = "infJump",
		InstantPrompt = "instantPrompt",
		AntiAFK = "antiAfk",
		AutoBoostTrain = "autoBoost",
		AutoClickTrain = "autoClick",
		AutoRejoin = "autoRejoin",
		AutoExecute = "autoExec",
	}) do
		if type(data[key]) == "boolean" then
			Ext[field] = data[key]
		end
	end
	Ext.lastRejoin = tonumber(data.LastRejoin) or 0
	Ext.resume = {
		AutoFarm = data.AutoFarm == true,
		AutoUseMachine = data.AutoUseMachine == true,
		Black = data.BlackScreen == true,
	}
	for key, field in pairs({
		LogCollect = "collectLogOn",
		LogStage = "stageLogOn",
		LogDatabase = "dbOn",
		LogDatabaseAlways = "dbAlways",
	}) do
		if type(data[key]) == "boolean" then
			DBG[field] = data[key]
		end
	end
	fillSet(DBG.dbItemWhitelist, data.DbItemWhitelist)
	fillSet(DBG.dbMutWhitelist, data.DbMutWhitelist)
	return true
end

if Store.autoLoad then
	loadSettings(Store.name)
end

local function parseNumber(text)
	if type(text) ~= "string" then
		return nil
	end
	local n, suf = text:match("^%s*([%d%.]+)%s*(%a*)%s*$")
	n = tonumber(n)
	local mult = SUFFIX[suf or ""]
	if not n or not mult then
		return nil
	end
	return n * mult
end

local function getRoot()
	local char = LP.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function readStrength()
	local ls = LP:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild("Strength")
	if ls and not v then
		for _, c in ipairs(ls:GetChildren()) do
			if c.Name:lower():find("strength") then
				v = c
				break
			end
		end
	end
	if v then
		if v:IsA("ValueBase") and type(v.Value) == "number" then
			return v.Value
		end
		local n = parseNumber(tostring(v.Value))
		if n then
			return n
		end
	end
	local attr = LP:GetAttribute("Strength")
	if type(attr) == "number" then
		return attr
	end
	local best = 0
	local pg = LP:FindFirstChild("PlayerGui")
	if pg then
		for _, d in ipairs(pg:GetDescendants()) do
			if d:IsA("TextLabel") then
				local num, suf = d.Text:match("^%s*([%d%.]+)(%a*)%s+Strength%s*$")
				if num and SUFFIX[suf] then
					local n = tonumber(num) * SUFFIX[suf]
					if n > best then
						best = n
					end
				end
			end
		end
	end
	return best
end

local function getStrength()
	if frozenStrength then
		return frozenStrength
	end
	local now = os.clock()
	if now - RT.strengthTick > 0.25 then
		RT.strengthTick = now
		RT.strengthCache = readStrength()
	end
	return RT.strengthCache
end

local function getStages()
	local folder = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Stages")
	local list = {}
	if not folder then
		return list
	end
	for _, m in ipairs(folder:GetChildren()) do
		local id = tonumber(m.Name:match("^Stage(%d+)$"))
		if id then
			table.insert(list, { id = id, model = m })
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

local function getZone(st)
	return st and st.model and st.model:FindFirstChild("LiftZone")
end

local function needsBreak(st)
	local lz = getZone(st)
	return lz ~= nil and lz:GetAttribute("LiftDisabled") == false
end

local function stoneInfo(id)
	return Stones and Stones["Stone" .. id]
end

local function getProgress(st)
	local ok, text = pcall(function()
		return st.model.Progress.SurfaceGui.Progress.Amount.Text
	end)
	if not ok then
		return nil, nil
	end
	local a, b = tostring(text):match("^%s*(%S+)%s*/%s*(%S+)%s*$")
	return parseNumber(a), parseNumber(b)
end

local function estimate(st)
	local cur, max = getProgress(st)
	local info = stoneInfo(st.id)
	local weight = max or (info and info.Weight)
	if not weight then
		return 0
	end
	local remaining = math.max(weight - (cur or 0), 0)
	local strength = getStrength() * CONFIG.DamagePerSecond
	if strength <= 0 then
		return math.huge
	end
	return remaining / strength
end

local function setNoclip(on)
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end
	if on then
		noclipConn = RunService.Stepped:Connect(function()
			local char = LP.Character
			if char then
				for _, p in ipairs(char:GetDescendants()) do
					if p:IsA("BasePart") then
						p.CanCollide = false
					end
				end
			end
		end)
	end
end

local function hold(cf)
	local root = getRoot()
	if root and cf then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cf
	end
end

local function teleportTo(cf)
	if not stopFlag and cf then
		hold(cf)
	end
end

local function zoneCF(st)
	local lz = getZone(st)
	if not lz then
		return nil
	end
	local pos = lz:GetPivot().Position
	local half = lz:IsA("BasePart") and lz.Size.Y / 2 or 0
	local cf = CFrame.new(pos + Vector3.new(0, half + 3.5 - CONFIG.LowerBy, 0)) * CFrame.Angles(0, math.rad(90), 0)
	if invisibleOn then
		cf = cf * CFrame.Angles(math.pi, 0, 0)
	end
	return cf
end

local function numberOf(v, fields)
	if type(v) == "number" then
		return v
	end
	if type(v) ~= "table" then
		return nil
	end
	for _, f in ipairs(fields) do
		if type(v[f]) == "number" then
			return v[f]
		end
	end
	for k, x in pairs(v) do
		if type(k) == "string" and type(x) == "number" then
			local l = k:lower()
			if l:find("luck") or l:find("mult") or l:find("boost") then
				return x
			end
		end
	end
	return nil
end

local function getEntry(data, key)
	if not data or key == nil then
		return nil
	end
	if data[key] ~= nil then
		return data[key]
	end
	for _, sub in pairs(data) do
		if type(sub) == "table" and sub[key] ~= nil then
			return sub[key]
		end
	end
	return nil
end

local function resolveTreasureEntry(item)
	local items = TreasureData and TreasureData.Items
	if type(items) ~= "table" then
		return nil
	end
	local alias = TreasureData and TreasureData.KeyAliases
	local key = item:GetAttribute("Key")
	if key ~= nil then
		if items[key] ~= nil then
			return items[key]
		end
		if alias and alias[key] ~= nil and items[alias[key]] ~= nil then
			return items[alias[key]]
		end
	end
	local resolvedName = (alias and alias[item.Name]) or item.Name
	if items[resolvedName] ~= nil then
		return items[resolvedName]
	end
	for _, entry in pairs(items) do
		if type(entry) == "table" and (entry.DisplayName == item.Name or entry.FallbackModelKey == item.Name) then
			return entry
		end
	end
	return nil
end

local function isWhitelisted(item)
	if next(whitelistTreasures) == nil then
		return false
	end
	local key = item:GetAttribute("Key")
	if key ~= nil and whitelistTreasures[tostring(key)] then
		return true
	end
	local entry = resolveTreasureEntry(item)
	if type(entry) == "table" and type(entry.DisplayName) == "string" and whitelistTreasures[entry.DisplayName] then
		return true
	end
	return whitelistTreasures[item.Name] == true
end

local function getItemMutationName(item)
	local attr = item:GetAttribute("Variant") or item:GetAttribute("Mutation")
	if type(attr) == "string" and attr ~= "" then
		if MUTATION_MULTI[attr] or MUTATION_BOOST[attr] then
			return attr
		end
		for mName in pairs(MUTATION_MULTI) do
			if mName:lower() == attr:lower() then
				return mName
			end
		end
		for mName in pairs(MUTATION_BOOST) do
			if mName:lower() == attr:lower() then
				return mName
			end
		end
		return attr
	end
	for _, desc in ipairs(item:GetDescendants()) do
		if desc:IsA("TextLabel") then
			for mName in pairs(MUTATION_MULTI) do
				if desc.Text:lower():find(mName:lower(), 1, true) then
					return mName
				end
			end
		end
	end
	return "Normal"
end

local function getVariantMultiplier(item, mutation)
	if not mutation or mutation == "" or mutation == "Normal" then
		return 1
	end
	if type(MUTATION_MULTI[mutation]) == "number" then
		return MUTATION_MULTI[mutation]
	end
	local vEntry = getEntry(VariantData, mutation) or getEntry(VariantData, item.Name)
	local fromVariant = numberOf(vEntry, { "MutationMulti", "Multiplier", "Multi" })
	if type(fromVariant) == "number" then
		return fromVariant
	end
	if type(MUTATION_BOOST[mutation]) == "number" then
		return 0.8 + MUTATION_BOOST[mutation]
	end
	return 1
end

local function GetItemLuck(itemEntry, stageId)
	local mutation = getItemMutationName(itemEntry)
	local entry = resolveTreasureEntry(itemEntry)
	local base = numberOf(entry, { "LuckBonus", "Luck", "BaseLuck", "MinimumLuckBonus" })
	if base then
		local baseLuck = base * 100
		return baseLuck * getVariantMultiplier(itemEntry, mutation), baseLuck, mutation
	end
	local own = itemEntry:GetAttribute("Luck")
	if type(own) == "number" then
		return own, 0, mutation
	end
	local info = stoneInfo(stageId)
	local stageLuck = info and info.Luck or 0
	return stageLuck, 0, mutation
end

local function itemValue(item, mutation)
	local ownVal = item:GetAttribute("Value")
	if type(ownVal) == "number" then
		return ownVal
	end
	local entry = resolveTreasureEntry(item)
	local baseVal = type(entry) == "table" and (entry.Value or entry.MinimumValue) or 0
	if type(baseVal) ~= "number" then
		baseVal = 0
	end
	return baseVal * getVariantMultiplier(item, mutation)
end

local function isItemNew(item)
	local infoGui = item:FindFirstChild("InfoGUI", true)
	local textLabels = infoGui and infoGui:FindFirstChild("TextLabels")
	local newObj = textLabels and textLabels:FindFirstChild("New")
	if newObj and newObj:IsA("GuiObject") then
		return newObj.Visible == true
	end
	for _, desc in ipairs(item:GetDescendants()) do
		if desc.Name == "New" and desc:IsA("GuiObject") then
			return desc.Visible == true
		end
	end
	return false
end

local function getItemRarityRank(item)
	local rarity = item:GetAttribute("Rarity")
	if type(rarity) == "string" and RARITY_ORDER[rarity] then
		return RARITY_ORDER[rarity]
	end
	local entry = resolveTreasureEntry(item)
	if type(entry) == "table" and type(entry.Rarity) == "string" and RARITY_ORDER[entry.Rarity] then
		return RARITY_ORDER[entry.Rarity]
	end
	for _, desc in ipairs(item:GetDescendants()) do
		if desc:IsA("TextLabel") then
			local txt = desc.Text:lower()
			for rName, rRank in pairs(RARITY_ORDER) do
				if txt:find(rName:lower(), 1, true) then
					return rRank
				end
			end
		end
	end
	return 0
end

local function matchesBaseLuck(baseLuck)
	return CONFIG.MinBaseLuck <= 0 or baseLuck >= CONFIG.MinBaseLuck - 1e-6
end

local function matchesFilterOnly(item, luck, baseLuck, mutation)
	if mutation and farmBlacklistMutations[mutation] == true then
		return false
	end
	if not matchesBaseLuck(baseLuck) then
		return false
	end
	if luck < CONFIG.MinLuck then
		return false
	end
	local minRank = RARITY_ORDER[CONFIG.MinRarity] or 0
	local rank = getItemRarityRank(item)
	if minRank > 0 and rank < minRank then
		return false
	end
	if rank > 0 and minRank > 0 and rank <= minRank then
		return next(whitelistMutations) == nil or whitelistMutations[mutation] == true
	end
	return true
end

local function stageIdOf(inst)
	local sid = inst:GetAttribute("StageId")
	if type(sid) == "number" then
		return sid
	end
	local p = inst.Parent
	while p and p ~= workspace do
		local n = tonumber(p.Name:match("^Stage(%d+)$"))
		if n then
			return n
		end
		p = p.Parent
	end
	return 0
end

local relicRequiredKeySet

local function earlyItemMatches(d, stageId, relicKeys)
	if isWhitelisted(d) then
		return true
	end
	local luck, baseLuck, mutation = GetItemLuck(d, stageId)
	if CONFIG.StopLuck > 0 and luck < CONFIG.StopLuck then
		return false
	end
	if matchesFilterOnly(d, luck, baseLuck, mutation) then
		return true
	end
	if autoIndexEnabled and isItemNew(d) then
		return true
	end
	local key = d:GetAttribute("Key")
	return key ~= nil and relicKeys[key] == true and mutation:lower() == "normal"
end

local function stageQualifies(stageId)
	local relicKeys = relicRequiredKeySet()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:GetAttribute("ItemType") == "Treasure" and stageIdOf(d) == stageId and earlyItemMatches(d, stageId, relicKeys) then
			return true
		end
	end
	return false
end

local DEBUG_MAX = 12
local PRIORITY_CHECK = {
	["Filter (Luck/Rarity)"] = "Filter",
	["Whitelist"] = "Whitelist",
	["New Index"] = "NewIndex",
	["Biome Required"] = "Biome",
	["Relic Required"] = "Relic",
}
DBG.debugRows = {}
DBG.debugOrder = 0
DBG.dbItems = {}
DBG.dbMuts = {}
DBG.dbData = {}
local FX = {
	ANIM_IDLE = "rbxassetid://73046372853980",
	ANIM_FARM = "rbxassetid://122976208384043",
	invisibleConn = nil,
	invisibleTracks = {},
	invisibleChar = nil,
	liftPatches = {},
	hidden = {},
	hideConn = nil,
	earlyCheckAt = 0,
	earlyCheckStage = nil,
	earlyCheckResult = false,
}

function DBG.makeDraggable(handle, frame)
	local dragging, dragStart, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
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
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

function DBG.makeScreenGui(name)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9e8
	if not pcall(function()
		gui.Parent = game:GetService("CoreGui")
	end) or gui.Parent == nil then
		gui.Parent = LP:FindFirstChildOfClass("PlayerGui")
	end
	return gui
end

function Store.notify(title, content)
	pcall(function()
		WindUI:Notify({ Title = title, Content = content, Duration = 3 })
	end)
end

function Store.showLoading(on, text)
	if on and not Store.loadGui then
		Store.loadGui = DBG.makeScreenGui("StunnedLoading")
		Store.loadGui.IgnoreGuiInset = true
		local block = Instance.new("TextButton")
		block.Size = UDim2.fromScale(1, 1)
		block.BackgroundColor3 = Color3.new(0, 0, 0)
		block.BackgroundTransparency = 0.45
		block.AutoButtonColor = false
		block.Text = ""
		block.Parent = Store.loadGui
		Store.loadLabel = Instance.new("TextLabel")
		Store.loadLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		Store.loadLabel.Position = UDim2.fromScale(0.5, 0.5)
		Store.loadLabel.Size = UDim2.fromOffset(320, 40)
		Store.loadLabel.BackgroundTransparency = 1
		Store.loadLabel.TextColor3 = Color3.new(1, 1, 1)
		Store.loadLabel.Font = Enum.Font.GothamBold
		Store.loadLabel.TextSize = 20
		Store.loadLabel.Parent = Store.loadGui
	end
	if Store.loadGui then
		Store.loadGui.Enabled = on
		if on and text then
			Store.loadLabel.Text = text
		end
	end
end

function DBG.makeHeader(parent, text)
	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, 0, 0, 18)
	header.BackgroundColor3 = Color3.new(0, 0, 0)
	header.BackgroundTransparency = 0.2
	header.TextColor3 = Color3.fromRGB(0, 255, 0)
	header.Font = Enum.Font.Code
	header.TextSize = 12
	header.Text = text
	header.Parent = parent
	return header
end

function DBG.fmtDebugNum(n)
	local s = string.format("%.2f", n or 0):gsub("%.?0+$", "")
	return s == "" and "0" or s
end

function DBG.updateDebugPanel()
	local on = DBG.collectLogOn or DBG.stageLogOn
	if on and not DBG.debugGui then
		DBG.debugGui = DBG.makeScreenGui("StunnedDebugLog")
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(1, 0)
		frame.Position = UDim2.new(1, -8, 0, 8)
		frame.Size = UDim2.new(0, 380, 0, 240)
		frame.BackgroundTransparency = 1
		frame.Parent = DBG.debugGui
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 1
		stroke.Parent = frame
		local header = DBG.makeHeader(frame, "Debug")
		DBG.debugContainer = Instance.new("ScrollingFrame")
		DBG.debugContainer.Position = UDim2.new(0, 0, 0, 18)
		DBG.debugContainer.Size = UDim2.new(1, 0, 1, -18)
		DBG.debugContainer.BackgroundColor3 = Color3.new(0, 0, 0)
		DBG.debugContainer.BackgroundTransparency = 0.2
		DBG.debugContainer.BorderSizePixel = 0
		DBG.debugContainer.ScrollBarThickness = 4
		DBG.debugContainer.CanvasSize = UDim2.new(0, 0, 0, 0)
		DBG.debugContainer.AutomaticCanvasSize = Enum.AutomaticSize.Y
		DBG.debugContainer.Parent = frame
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = DBG.debugContainer
		DBG.makeDraggable(header, frame)
	end
	if DBG.debugGui then
		DBG.debugGui.Enabled = on
	end
end

function DBG.clearDebugRows()
	for _, row in ipairs(DBG.debugRows) do
		row:Destroy()
	end
	table.clear(DBG.debugRows)
end

function DBG.dbgLog(text)
	if not DBG.debugContainer then
		return
	end
	DBG.debugOrder += 1
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -6, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundTransparency = 1
	row.LayoutOrder = DBG.debugOrder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -52, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(0, 255, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextWrapped = true
	label.Font = Enum.Font.Code
	label.TextSize = 12
	label.Text = text
	label.Parent = row
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 46, 0, 20)
	btn.Position = UDim2.new(1, -46, 0, 0)
	btn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	btn.TextColor3 = Color3.fromRGB(0, 255, 0)
	btn.Font = Enum.Font.Code
	btn.TextSize = 12
	btn.Text = "Copy"
	btn.Parent = row
	btn.Activated:Connect(function()
		pcall(setclipboard, text)
		btn.Text = "Copied"
		task.delay(1, function()
			if btn.Parent then
				btn.Text = "Copy"
			end
		end)
	end)
	row.Parent = DBG.debugContainer
	table.insert(DBG.debugRows, row)
	while #DBG.debugRows > DEBUG_MAX do
		table.remove(DBG.debugRows, 1):Destroy()
	end
end

function DBG.dbgStage(text)
	if DBG.stageLogOn then
		DBG.dbgLog(text)
	end
end

function DBG.dbgCollect(e)
	if not DBG.collectLogOn then
		return
	end
	local first = "-"
	for _, name in ipairs(collectPriorityOrder) do
		local key = PRIORITY_CHECK[name]
		if key and e.checks[key] then
			first = key
			break
		end
	end
	DBG.dbgLog(string.format("* %s [%s][BL:%s][TL:%s][%s]", tostring(e.name), first, DBG.fmtDebugNum(e.base), DBG.fmtDebugNum(e.luck), tostring(e.mut)))
end

function DBG.dbVisible(item, mut)
	local itemOk = next(DBG.dbItemWhitelist) == nil or DBG.dbItemWhitelist[item] == true
	local mutOk = next(DBG.dbMutWhitelist) == nil or DBG.dbMutWhitelist[mut] == true
	return itemOk and mutOk
end

function DBG.dbLists()
	local items = {}
	for item in pairs(DBG.dbData) do
		if next(DBG.dbItemWhitelist) == nil or DBG.dbItemWhitelist[item] == true then
			table.insert(items, item)
		end
	end
	local muts, seenMuts = {}, {}
	local function addMut(name)
		if not seenMuts[name] and (next(DBG.dbMutWhitelist) == nil or DBG.dbMutWhitelist[name] == true) then
			seenMuts[name] = true
			table.insert(muts, name)
		end
	end
	for _, name in ipairs(MUTATION_LIST) do
		addMut(name)
	end
	addMut("Normal")
	for _, byMut in pairs(DBG.dbData) do
		for mut in pairs(byMut) do
			addMut(mut)
		end
	end
	table.sort(items, function(a, b)
		local x, y = TREASURE_BASE[a] or 0, TREASURE_BASE[b] or 0
		if x ~= y then
			return x > y
		end
		return a < b
	end)
	table.sort(muts, function(a, b)
		local x = a == "Normal" and 1 or MUTATION_MULTI[a] or 0
		local y = b == "Normal" and 1 or MUTATION_MULTI[b] or 0
		if x ~= y then
			return x > y
		end
		return a < b
	end)
	return items, muts
end

function DBG.dbCellLuck(item, mut)
	local multi = mut == "Normal" and 1 or MUTATION_MULTI[mut] or 1
	return (TREASURE_BASE[item] or 0) * multi
end

function DBG.dbTotal()
	local total = 0
	for item, byMut in pairs(DBG.dbData) do
		for mut, cellData in pairs(byMut) do
			if DBG.dbVisible(item, mut) then
				total += cellData.count
			end
		end
	end
	return total
end

function DBG.refreshDatabase()
	if not DBG.dbScroll then
		return
	end
	for _, c in ipairs(DBG.dbScroll:GetChildren()) do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	local W, H = 84, 22
	local function cell(x, y, text)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(0, W, 0, H)
		l.Position = UDim2.new(0, x, 0, y)
		l.BackgroundColor3 = Color3.new(1, 1, 1)
		l.BorderSizePixel = 2
		l.BorderColor3 = Color3.new(0, 0, 0)
		l.TextColor3 = Color3.new(0, 0, 0)
		l.Font = Enum.Font.Code
		l.TextSize = 11
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.Text = text
		l.Parent = DBG.dbScroll
		return l
	end
	local items, muts = DBG.dbLists()
	DBG.dbItems, DBG.dbMuts = items, muts
	DBG.dbCells = {}
	DBG.dbTotalLabel = cell(0, 0, DBG.dbTotal() .. " collected")
	for i, item in ipairs(items) do
		cell(i * W, 0, item)
	end
	for j, mut in ipairs(muts) do
		cell(0, j * H, mut)
		for i, item in ipairs(items) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, W, 0, H)
			btn.Position = UDim2.new(0, i * W, 0, j * H)
			btn.BackgroundColor3 = Color3.new(1, 1, 1)
			btn.BorderSizePixel = 1
			btn.BorderColor3 = Color3.new(0, 0, 0)
			btn.Font = Enum.Font.Code
			btn.TextSize = 11
			local data = DBG.dbData[item] and DBG.dbData[item][mut]
			local count = data and data.count or 0
			btn.TextColor3 = count > 0 and Color3.new(0, 0, 0) or Color3.fromRGB(150, 150, 150)
			btn.Text = tostring(count)
			btn.Parent = DBG.dbScroll
			btn.Activated:Connect(function()
				local current = DBG.dbData[item] and DBG.dbData[item][mut]
				btn.Text = DBG.fmtDebugNum(current and current.luck or DBG.dbCellLuck(item, mut))
				task.delay(0.5, function()
					if btn.Parent then
						local now = DBG.dbData[item] and DBG.dbData[item][mut]
						btn.Text = tostring(now and now.count or 0)
					end
				end)
			end)
			DBG.dbCells[item] = DBG.dbCells[item] or {}
			DBG.dbCells[item][mut] = btn
		end
	end
	DBG.dbScroll.CanvasSize = UDim2.new(0, (#items + 1) * W, 0, (#muts + 1) * H)
end

function DBG.updateDatabasePanel()
	if DBG.dbOn and not DBG.dbGui then
		DBG.dbGui = DBG.makeScreenGui("StunnedDatabase")
		local frame = Instance.new("Frame")
		frame.Position = UDim2.new(0, 8, 0.4, 0)
		frame.Size = UDim2.new(0, 420, 0, 220)
		frame.BackgroundTransparency = 1
		frame.Parent = DBG.dbGui
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.new(0, 0, 0)
		stroke.Thickness = 1
		stroke.Parent = frame
		local header = DBG.makeHeader(frame, "Database")
		header.BackgroundColor3 = Color3.new(1, 1, 1)
		header.TextColor3 = Color3.new(0, 0, 0)
		DBG.dbScroll = Instance.new("ScrollingFrame")
		DBG.dbScroll.Position = UDim2.new(0, 0, 0, 18)
		DBG.dbScroll.Size = UDim2.new(1, 0, 1, -18)
		DBG.dbScroll.BackgroundColor3 = Color3.new(1, 1, 1)
		DBG.dbScroll.BackgroundTransparency = 0.2
		DBG.dbScroll.BorderSizePixel = 0
		DBG.dbScroll.ScrollBarThickness = 4
		DBG.dbScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
		DBG.dbScroll.Parent = frame
		DBG.makeDraggable(header, frame)
		DBG.refreshDatabase()
	end
	if DBG.dbGui then
		DBG.dbGui.Enabled = DBG.dbOn
	end
end

function DBG.recordCollected(e)
	local item, mut = e.display or e.name, e.mut
	DBG.dbData[item] = DBG.dbData[item] or {}
	local cellData = DBG.dbData[item][mut]
	if cellData then
		cellData.count += 1
	else
		cellData = { count = 1, luck = e.luck }
		DBG.dbData[item][mut] = cellData
	end
	if not DBG.dbVisible(item, mut) then
		return
	end
	local btn = DBG.dbCells and DBG.dbCells[item] and DBG.dbCells[item][mut]
	if btn and btn.Parent then
		btn.Text = tostring(cellData.count)
		btn.TextColor3 = Color3.new(0, 0, 0)
		if DBG.dbTotalLabel then
			DBG.dbTotalLabel.Text = DBG.dbTotal() .. " collected"
		end
	else
		DBG.refreshDatabase()
	end
end

function DBG.clearDatabase()
	table.clear(DBG.dbData)
	DBG.refreshDatabase()
end

local function waitForStageItem(stageId, timeout)
	local t0 = os.clock()
	while os.clock() - t0 < timeout and not stopFlag do
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:GetAttribute("ItemType") == "Treasure" and stageIdOf(d) == stageId then
				task.wait(0.1)
				return true
			end
		end
		task.wait(0.2)
	end
	return false
end

local function getLastBreakableStageId(activeStages)
	local lastId = nil
	for _, st in ipairs(activeStages) do
		if needsBreak(st) then
			if estimate(st) > CONFIG.BreakLimit then
				break
			end
			lastId = st.id
		end
	end
	return lastId
end

local function isPendingStage(st)
	if not needsBreak(st) then
		return false
	end
	local t = fastSkipped[st.id]
	if t and os.clock() - t < CONFIG.BreakDelay then
		return false
	end
	return estimate(st) <= CONFIG.BreakLimit
end

local function findEarlierUnbrokenStage(activeStages, currentStageId)
	for _, st in ipairs(activeStages) do
		if st.id < currentStageId and isPendingStage(st) then
			return st
		end
	end
	return nil
end

local function shouldEarlyStop(st, isLastBreakable, liftStart)
	if not (earlyStopEnabled and isLastBreakable) then
		return false
	end
	if os.clock() - liftStart < CONFIG.EarlyStopDelay then
		return false
	end
	local now = os.clock()
	if FX.earlyCheckStage == st.id and now - FX.earlyCheckAt < 0.25 then
		return FX.earlyCheckResult
	end
	FX.earlyCheckAt = now
	FX.earlyCheckStage = st.id
	FX.earlyCheckResult = not stageQualifies(st.id)
	return FX.earlyCheckResult
end

local function settleFast()
	if RT.lastFastStart then
		while not stopFlag and os.clock() - RT.lastFastStart < CONFIG.FastWait do
			hold(RT.lastFastCF)
			task.wait()
		end
	end
	RT.lastFastStart = nil
	RT.lastFastCF = nil
end

local function breakStage(st, activeStages, force, isLastBreakable)
	local est = estimate(st)
	if est > CONFIG.BreakLimit then
		settleFast()
		return "slow"
	end

	local cf = zoneCF(st)
	if not cf then
		return "done"
	end

	if CONFIG.FastFarm and not force and st.id <= CONFIG.MaxStageSkip and est <= CONFIG.FastLimit then
		settleFast()
		if stopFlag then
			return "done"
		end
		teleportTo(cf)
		if isLastBreakable and not waitForStageItem(st.id, 2) then
			DBG.dbgStage(string.format("[Skip] stage %d failed: item timeout", st.id))
		end
		RT.lastFastStart = os.clock()
		RT.lastFastCF = cf
		if needsBreak(st) then
			RT.lastFastSkip = RT.lastFastStart
			fastSkipped[st.id] = RT.lastFastSkip
			return "pending"
		end
		return "done"
	end

	settleFast()
	teleportTo(cf)
	local liftStart = os.clock()

	while needsBreak(st) and os.clock() - liftStart < CONFIG.BreakLimit and not stopFlag do
		if findEarlierUnbrokenStage(activeStages, st.id) then
			return "backtrack"
		end
		if shouldEarlyStop(st, isLastBreakable, liftStart) then
			DBG.dbgStage(string.format("[EarlyStop] stage %d min luck %s", st.id, DBG.fmtDebugNum(CONFIG.StopLuck)))
			return "early_stop"
		end
		hold(zoneCF(st) or cf)
		task.wait()
	end
	return needsBreak(st) and "slow" or "done"
end

local function loadBiomeModules()
	if RT.biomeModules then
		return RT.biomeModules
	end
	local ok, mods = pcall(function()
		return {
			BU = require(ReplicatedStorage.Shared.Modules.BiomeUtils),
			CS = require(ReplicatedStorage.Shared.Modules.CraftingSelection),
		}
	end)
	if ok then
		RT.biomeModules = mods
	end
	return RT.biomeModules
end

local BIOME_LIST = {}

do
	local m = loadBiomeModules()
	if m and type(m.BU.Order) == "table" then
		for _, name in ipairs(m.BU.Order) do
			table.insert(BIOME_LIST, name)
		end
	end
	if #BIOME_LIST == 0 then
		BIOME_LIST = { "Lava", "Carnival" }
	end
	for name in pairs(selectedBiomes) do
		if not table.find(BIOME_LIST, name) then
			selectedBiomes[name] = nil
		end
	end
end

local function selectedBiomeList()
	local out = {}
	for _, name in ipairs(BIOME_LIST) do
		if selectedBiomes[name] then
			table.insert(out, name)
		end
	end
	return out
end

local function getData()
	if not RT.dataModule then
		local ok, mod = pcall(function()
			return require(LP.PlayerScripts.ClientModules.DataAggregation)
		end)
		if not ok then
			return nil
		end
		RT.dataModule = mod
	end
	local ok, data = pcall(function()
		return RT.dataModule.WaitForReplica().Data
	end)
	return ok and data or nil
end

local function reportError(tag, err)
	if RT.reportedErrors[tag] == tostring(err) then
		return
	end
	RT.reportedErrors[tag] = tostring(err)
	pcall(function()
		WindUI:Notify({
			Title = tag,
			Content = tostring(err):sub(1, 120),
			Duration = 6,
		})
	end)
end

local function variantMultiplierValue(variant)
	if variant == nil or variant == "" or variant == "Normal" then
		return 1
	end
	if type(MUTATION_MULTI[variant]) == "number" then
		return MUTATION_MULTI[variant]
	end
	if type(MUTATION_BOOST[variant]) == "number" then
		return 0.8 + MUTATION_BOOST[variant]
	end
	return 1
end

local function variantRank(variant, favorite)
	local rank = 0
	if variant ~= nil and variant ~= "Normal" then
		rank = variantMultiplierValue(variant)
	end
	if favorite then
		rank += 1000
	end
	return rank
end

local function isBlacklistedKey(key)
	if key == nil or next(blacklistTreasures) == nil then
		return false
	end
	if blacklistTreasures[tostring(key)] then
		return true
	end
	local items = type(TreasureData) == "table" and TreasureData.Items
	local alias = type(TreasureData) == "table" and TreasureData.KeyAliases
	local entry = type(items) == "table" and (items[key] or (alias and alias[key] and items[alias[key]]))
	return type(entry) == "table" and type(entry.DisplayName) == "string" and blacklistTreasures[entry.DisplayName] == true
end

local function buildPlan(data, recipe)
	local m = loadBiomeModules()
	local ok, plan = pcall(m.CS.Build, data, recipe.Requirements, LP.UserId, {})
	if not ok or type(plan) ~= "table" then
		return nil
	end
	local picks = {}
	local changed = false
	local blocked = false
	for i, slot in ipairs(plan.Slots or {}) do
		local best, bestRank = nil, math.huge
		local anyCandidate = false
		for _, c in ipairs(slot.Candidates or {}) do
			local item = type(c) == "table" and (c.UUID and c or c.Item) or nil
			local variant = item and (item.Variant or "Normal") or "Normal"
			local blockedByMutation = item
				and variant:lower() ~= "normal"
				and blacklistMutations[variant] == true
			if item and item.UUID and not isBlacklistedKey(item.Key) and not blockedByMutation then
				anyCandidate = true
				local r = variantRank(variant, item.IsFavorite)
				if r < bestRank then
					best, bestRank = item.UUID, r
				end
			end
		end
		if best then
			picks[i] = best
			changed = true
		elseif not anyCandidate and #(slot.Candidates or {}) > 0 then
			blocked = true
		end
	end
	local result = plan
	if changed then
		local ok2, plan2 = pcall(m.CS.Build, data, recipe.Requirements, LP.UserId, picks)
		if ok2 and type(plan2) == "table" then
			result = plan2
		end
	end
	if blocked then
		pcall(function()
			result.Ready = false
		end)
	end
	return result
end

local function biomeState(name)
	local m = loadBiomeModules()
	if not (m and name) then
		return nil
	end
	local data = getData()
	if not data then
		return nil
	end
	local ok, recipe = pcall(m.BU.GetRecipe, name, workspace:GetServerTimeNow())
	if not ok or type(recipe) ~= "table" then
		return nil
	end
	return data, recipe, buildPlan(data, recipe)
end

local function biomeRemaining(name)
	local remaining = nil
	pcall(function()
		local decoded = HttpService:JSONDecode(ReplicatedStorage.ServerState.Biomes.Value)
		local ev = decoded.Events and decoded.Events[name]
		if type(ev) == "table" and type(ev.EndsAt) == "number" then
			remaining = ev.EndsAt - workspace:GetServerTimeNow()
		end
	end)
	return remaining
end

local function invokeFuse(ids)
	while RT.fuseLock do
		task.wait(0.05)
	end
	RT.fuseLock = true
	local ok
	spawn(function()
	 ok = pcall(function()
		ReplicatedStorage.Shared.Packages.TypedRemote.FuseItems:InvokeServer(ids)
	end)
	end)
	task.wait()
	RT.fuseLock = false
	return ok
end

local function isBlockedItem(item)
	if not item then
		return false
	end
	local variant = item.Variant or "Normal"
	if variant:lower() ~= "normal" and blacklistMutations[variant] == true then
		return true
	end
	return isBlacklistedKey(item.Key)
end

local function addMissingKeys(set, plan)
	for _, slot in ipairs(plan and plan.Slots or {}) do
		if (not slot.Item or isBlockedItem(slot.Item)) and slot.Key then
			set[slot.Key] = true
		end
	end
end

local function requiredKeySet()
	local set = {}
	if not autoCollectRequired then
		return set
	end
	for _, name in ipairs(selectedBiomeList()) do
		local _, _, plan = biomeState(name)
		addMissingKeys(set, plan)
	end
	return set
end

local function rarityOfKey(key)
	local items = type(TreasureData) == "table" and TreasureData.Items
	if type(items) ~= "table" then
		return ""
	end
	local alias = TreasureData.KeyAliases
	local entry = items[key] or (alias and alias[key] and items[alias[key]])
	return type(entry) == "table" and type(entry.Rarity) == "string" and entry.Rarity or ""
end

local function inventoryGroups(data)
	local favs = {}
	for _, it in pairs(data.Inventory or {}) do
		if type(it) == "table" and it.IsFavorite then
			favs[it.UUID] = true
		end
	end
	local meta = {}
	for _, g in pairs(data.FuseMaschine or {}) do
		if type(g) == "table" then
			meta[tostring(g.Key) .. "|" .. tostring(g.Variant or "Normal") .. "|" .. (g.StarLevel or 0)] = g
		end
	end
	local groups = {}
	for _, it in pairs(data.Inventory or {}) do
		if type(it) == "table" and it.UUID and it.Key and not favs[it.UUID] and it.UUID ~= data.EquippedPrimaryUUID then
			local star = it.StarLevel or 0
			local id = tostring(it.Key) .. "|" .. tostring(it.Variant or "Normal") .. "|" .. star
			local g = groups[id]
			if not g then
				local m = meta[id]
				g = {
					key = it.Key,
					variant = it.Variant or "Normal",
					star = star,
					ids = {},
					affordable = not (m and (m.CanAfford == false or m.IsPendingPurchase == true)),
					maxStar = m and m.MaxStarLevel or 5,
				}
				groups[id] = g
			end
			table.insert(g.ids, it.UUID)
		end
	end
	return groups
end

local function mergePlanStep(data, plan)
	local groups = inventoryGroups(data)
	for _, slot in ipairs(plan.Slots or {}) do
		local need = slot.StarLevel or 0
		if not slot.Item and need > 0 then
			local best, bestScore = nil, -math.huge
			for _, g in pairs(groups) do
				if g.key == slot.Key and g.star < need and g.star < g.maxStar and #g.ids >= 3 and g.affordable then
					local score = g.star * 10000 - variantRank(g.variant, false)
					if score > bestScore then
						best, bestScore = g, score
					end
				end
			end
			if best then
				return invokeFuse({ best.ids[1], best.ids[2], best.ids[3] })
			end
		end
	end
	return false
end

local function biomeMergeStep()
	for _, name in ipairs(selectedBiomeList()) do
		local data, _, plan = biomeState(name)
		if data and plan and not data.PendingFusePurchase then
			if mergePlanStep(data, plan) then
				return true
			end
		end
	end
	return false
end

local function startBiomeMergeLoop()
	if RT.biomeMergeRunning then
		return
	end
	RT.biomeMergeRunning = true
	task.spawn(function()
		while autoMergeTarget do
			local ok, err = pcall(biomeMergeStep)
			if not ok then
				reportError("Merge To Target Star", err)
			end
			task.wait(1.5)
		end
		RT.biomeMergeRunning = false
	end)
end

local function fireButton(btn, signals)
	for _, sig in ipairs(signals) do
		local fired = false
		if firesignal then
			fired = pcall(firesignal, btn[sig])
		end
		if not fired and getconnections then
			pcall(function()
				for _, c in ipairs(getconnections(btn[sig])) do
					c:Fire()
				end
			end)
		end
	end
end

local function getMenu(name)
	local ok, frame = pcall(function()
		return LP.PlayerGui.MainUI.Menus[name]
	end)
	return ok and frame or nil
end

local function openMenu(frame, name)
	if frame.Visible then
		return false
	end
	pcall(function()
		local im = require(LP.PlayerScripts.ClientModules.InterfaceModule)
		if im.OpenFrame then
			im.OpenFrame(name)
		end
	end)
	task.wait(0.15)
	if not frame.Visible then
		frame.Visible = true
		task.wait(0.15)
	end
	return true
end

local function closeMenu(frame, name)
	pcall(function()
		local im = require(LP.PlayerScripts.ClientModules.InterfaceModule)
		if im.CloseFrame then
			im.CloseFrame(name)
		end
	end)
	if frame.Visible then
		frame.Visible = false
	end
end

local function isFavoriteNow(uuid)
	local data = getData()
	for _, it in pairs(data and data.Inventory or {}) do
		if type(it) == "table" and it.UUID == uuid then
			return it.IsFavorite == true
		end
	end
	return false
end

-- Inventory items the machine could pick by mistake: same Key and star as a
-- recipe slot, but carrying a blacklisted (non-Normal) mutation.
local function favoriteCandidates(plan)
	local found, seen = {}, {}
	local data = getData()
	if not data or type(data.Inventory) ~= "table" then
		return found
	end
	for _, slot in ipairs(plan and plan.Slots or {}) do
		if slot.Key ~= nil then
			for _, it in pairs(data.Inventory) do
				local variant = type(it) == "table" and (it.Variant or "Normal") or "Normal"
				if type(it) == "table" and it.UUID and not seen[it.UUID]
					and tostring(it.Key) == tostring(slot.Key)
					and (it.StarLevel or 0) == (slot.StarLevel or 0)
					and variant:lower() ~= "normal" and blacklistMutations[variant] == true then
					seen[it.UUID] = true
					table.insert(found, it.UUID)
				end
			end
		end
	end
	return found
end

-- Favourite every candidate that is not already favourite, then wait until the server
-- confirms all of them. Returns the UUIDs we changed and whether confirmation arrived.
local function favoriteBeforeMachine(plan)
	local changed = {}
	for _, uuid in ipairs(favoriteCandidates(plan)) do
		if not isFavoriteNow(uuid) then
			table.insert(changed, uuid)
			setFavorite(uuid, true)
		end
	end
	local deadline, lastSend = os.clock() + 6, os.clock()
	while os.clock() < deadline do
		local allOk = true
		for _, uuid in ipairs(changed) do
			if not isFavoriteNow(uuid) then
				allOk = false
				break
			end
		end
		if allOk then
			return changed, true
		end
		if os.clock() - lastSend > 1 then
			for _, uuid in ipairs(changed) do
				if not isFavoriteNow(uuid) then
					setFavorite(uuid, true)
				end
			end
			lastSend = os.clock()
		end
		task.wait(0.1)
	end
	return changed, false
end

-- Only undo what we changed; items that were already favourite stay untouched.
local function restoreFavorites(changed)
	for _, uuid in ipairs(changed) do
		setFavorite(uuid, false)
	end
end

local function biomeTick(standalone)
	if not autoUseMachine or os.clock() - RT.biomeLastTry < 3 then
		return
	end
	RT.biomeLastTry = os.clock()
	local chosen = nil
	for _, name in ipairs(selectedBiomeList()) do
		local remaining = biomeRemaining(name)
		if not remaining or remaining <= 60 then
			local data, recipe, plan = biomeState(name)
			if data and recipe and plan and plan.Ready and not data.PendingFusePurchase then
				chosen = name
				break
			end
		end
	end
	if not chosen then
		return
	end
	local machine = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("BiomeMachine")
	local frame = getMenu("BiomeMachine")
	if not (machine and frame and getRoot()) then
		return
	end
	local _, _, favPlan = biomeState(chosen)
	local favChanged, favOk = favoriteBeforeMachine(favPlan)
	if not favOk then
		restoreFavorites(favChanged)
		RT.biomeLastTry = os.clock() + 3
		return
	end
	local zone = machine:FindFirstChild("Zone") or machine
	local origin = standalone and getRoot().CFrame or CONFIG.StartCF
	local before = biomeRemaining(chosen)
	hold(zone:GetPivot() * CFrame.new(0, 3, 0))
	task.wait(0.4)
	local opened = openMenu(frame, "BiomeMachine")
	local choices = frame:FindFirstChild("BiomeList") and frame.BiomeList:FindFirstChild("Choices")
	local choice = choices and choices:FindFirstChild(chosen)
	local details = frame:FindFirstChild("Details")
	local summon = details and details:FindFirstChild("Summon")
	local success = false
	if choice and summon then
		fireButton(choice, { "Activated", "MouseButton1Click" })
		task.wait(0.4)
		fireButton(summon, { "Activated" })
		local t0 = os.clock()
		while os.clock() - t0 < 2.5 do
			local after = biomeRemaining(chosen)
			if after and after > 0 and (not before or before <= 0 or after > before + 5) then
				success = true
				break
			end
			task.wait(0.1)
		end
	end
	if opened then
		closeMenu(frame, "BiomeMachine")
	end
	restoreFavorites(favChanged)
	if success then
		RT.biomeLastTry = os.clock() - 2
	else
		RT.biomeLastTry = os.clock() + 7
	end
	hold(origin)
end

local function startBiomeMachineLoop()
	if RT.biomeMachineRunning then
		return
	end
	RT.biomeMachineRunning = true
	task.spawn(function()
		while autoUseMachine do
			if not autoFarmEnabled and not running then
				local ok, err = pcall(biomeTick, true)
				if not ok then
					reportError("Auto Use Machine", err)
				end
			end
			task.wait(0.2)
		end
		RT.biomeMachineRunning = false
	end)
end

local relicRecipes, relicWanted, relicTick, startRelicMergeLoop, startRelicMachineLoop

do
	local relicModules = nil

	local function loadRelicModules()
		if relicModules then
			return relicModules
		end
		local ok, mods = pcall(function()
			return {
				CU = require(ReplicatedStorage.Shared.Modules.CraftingUtils),
				CJ = require(ReplicatedStorage.Shared.Modules.CraftingJobs),
			}
		end)
		if ok then
			relicModules = mods
		end
		return relicModules
	end

	function relicWanted(key)
		return next(whitelistRelics) == nil or whitelistRelics[key] == true
	end

	function relicRecipes()
		local m = loadRelicModules()
		local data = getData()
		if not (m and data) then
			return nil
		end
		local ok, res = pcall(m.CU.GetRecipes, workspace:GetServerTimeNow())
		if not ok or type(res) ~= "table" then
			return nil
		end
		local jobs = {}
		pcall(function()
			jobs = m.CJ.GetAll(data.Crafting) or {}
		end)
		local list = {}
		for _, recipe in ipairs(res.Recipes or {}) do
			local info = RELIC_ITEMS[recipe.Key]
			if info and recipe.Requirements ~= nil then
				table.insert(list, {
					key = recipe.Key,
					info = info,
					recipe = recipe,
					plan = buildPlan(data, recipe),
					busy = jobs[recipe.Key] ~= nil,
				})
			end
		end
		table.sort(list, function(a, b)
			return a.info.cash > b.info.cash
		end)
		return data, res, list
	end

	function relicRequiredKeySet()
		local set = {}
		if not autoCollectRelics then
			return set
		end
		local _, _, list = relicRecipes()
		for _, r in ipairs(list or {}) do
			if relicWanted(r.key) then
				addMissingKeys(set, r.plan)
			end
		end
		return set
	end

	local function relicMergeStep()
		local data, _, list = relicRecipes()
		if not data or data.PendingFusePurchase then
			return false
		end
		for _, r in ipairs(list or {}) do
			if relicWanted(r.key) and r.plan and mergePlanStep(data, r.plan) then
				return true
			end
		end
		return false
	end

	local relicMergeRunning = false

	function startRelicMergeLoop()
		if relicMergeRunning then
			return
		end
		relicMergeRunning = true
		task.spawn(function()
			while autoMergeRelic do
				local ok, err = pcall(relicMergeStep)
				if not ok then
					reportError("Relic Merge", err)
				end
				task.wait(1.5)
			end
			relicMergeRunning = false
		end)
	end

	local function findCraftingMachine()
		local map = workspace:FindFirstChild("Map")
		local machine = map and map:FindFirstChild("CraftingMachine")
		if machine then
			return machine
		end
		for _, d in ipairs(workspace:GetDescendants()) do
			if d.Name == "CraftingMachine" then
				return d
			end
		end
		return nil
	end

	local relicLastTry = 0

	local function relicCrafting(key)
		local m = loadRelicModules()
		local data = getData()
		if not (m and data) then
			return false
		end
		local ok, jobs = pcall(m.CJ.GetAll, data.Crafting)
		return ok and type(jobs) == "table" and jobs[key] ~= nil
	end

	function relicTick(standalone)
		if not autoUseRelicMachine or os.clock() - relicLastTry < 3 then
			return
		end
		relicLastTry = os.clock()
		local data, res, list = relicRecipes()
		if not (data and res and list) or data.PendingFusePurchase then
			return
		end
		local chosen = nil
		for _, r in ipairs(list) do
			if relicWanted(r.key) and not r.busy and r.plan and r.plan.Ready then
				chosen = r
				break
			end
		end
		if not chosen then
			return
		end
		local machine = findCraftingMachine()
		if not (machine and getRoot()) then
			reportError("Relic Machine", "Crafting machine not found")
			return
		end
		local zone = machine:FindFirstChild("Zone") or machine
		local origin = standalone and getRoot().CFrame or CONFIG.StartCF
		hold(zone:GetPivot() * CFrame.new(0, 3, 0))
		task.wait(0.4)
		local success = false
		local ok, result = pcall(function()
			return ReplicatedStorage.Shared.Packages.TypedRemote.CraftRelic:InvokeServer(chosen.key, res.Rotation, table.clone(chosen.plan.UUIDs))
		end)
		if ok and type(result) == "table" and result.Success then
			success = true
		else
			if ok and type(result) == "table" and result.Message then
				reportError("Relic Machine", result.Message)
			end
			local frame = getMenu("CraftingMachine")
			if frame then
				local opened = openMenu(frame, "CraftingMachine")
				local relicList = frame:FindFirstChild("RelicList")
				local choices = relicList and relicList:FindFirstChild("Choices")
				local choice = choices and choices:FindFirstChild(chosen.key)
				local details = frame:FindFirstChild("Details")
				local craft = details and details:FindFirstChild("Craft")
				if choice and craft then
					fireButton(choice, { "Activated", "MouseButton1Click" })
					task.wait(0.4)
					fireButton(craft, { "Activated" })
					local t0 = os.clock()
					while os.clock() - t0 < 2.5 do
						if relicCrafting(chosen.key) then
							success = true
							break
						end
						task.wait(0.1)
					end
				end
				if opened then
					closeMenu(frame, "CraftingMachine")
				end
			end
		end
		relicLastTry = success and (os.clock() - 2) or (os.clock() + 7)
		hold(origin)
	end

	local relicMachineRunning = false

	function startRelicMachineLoop()
		if relicMachineRunning then
			return
		end
		relicMachineRunning = true
		task.spawn(function()
			while autoUseRelicMachine do
				if not autoFarmEnabled and not running then
					local ok, err = pcall(relicTick, true)
					if not ok then
						reportError("Relic Machine", err)
					end
				end
				task.wait(0.2)
			end
			relicMachineRunning = false
		end)
	end
end

local function waitForStage1Breakable(stages)
	local stage1 = nil
	for _, st in ipairs(stages) do
		if st.id == 1 then
			stage1 = st
			break
		end
	end
	if not stage1 then
		return
	end
	teleportTo(CONFIG.StartCF)
	while not stopFlag and not needsBreak(stage1) do
		pcall(biomeTick)
		pcall(relicTick)
		hold(CONFIG.StartCF)
		task.wait(0.05)
	end
end

local function pickLimit()
	local ok, left = pcall(function()
		local mod = require(LP.PlayerScripts.ClientModules.DataAggregation)
		local upgrades = require(ReplicatedStorage.Shared.Modules.UpgradeUtils)
		local carried = mod.WaitForSessionReplica().Data.TemporaryBackpack or {}
		return upgrades.GetValue(mod.WaitForReplica().Data, "Backpack") - #carried
	end)
	if ok and type(left) == "number" then
		return math.max(left, 0)
	end
	local okText, text = pcall(function()
		return LP.PlayerGui.MainUI.Left.Backpack.Backpack.Amount.Text
	end)
	if okText then
		local cur, max = tostring(text):match("^%s*(%S+)%s*/%s*(%S+)%s*$")
		cur, max = parseNumber(cur), parseNumber(max)
		if cur and max then
			return math.max(max - cur, 0)
		end
	end
	return CONFIG.MaxPick
end

local function collectItem(item)
	local t0 = os.clock()
	local fired = false
	local lastFire = 0
	while os.clock() - t0 < CONFIG.PickTimeout and not stopFlag do
		if not item.Parent or not item:IsDescendantOf(workspace) then
			return fired
		end
		local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			local root = getRoot()
			if root then
				local target = item:GetPivot() * CFrame.new(0, 3, 0)
				if invisibleOn then
					target = target * CFrame.Angles(math.pi, 0, 0)
				end
				root.CFrame = target
				root.AssemblyLinearVelocity = Vector3.zero
			end
			if os.clock() - lastFire >= CONFIG.PickInterval then
				lastFire = os.clock()
				prompt.Enabled = true
				prompt.HoldDuration = 0
				fireproximityprompt(prompt)
				fired = true
			end
		elseif fired then
			return true
		end
		task.wait(CONFIG.TeleportDelay)
	end
	return false
end

local function collectAll(stages, stopAt)
	local groups = {
		["Whitelist"] = {},
		["Filter (Luck/Rarity)"] = {},
		["New Index"] = {},
		["Biome Required"] = {},
		["Relic Required"] = {},
	}
	local requiredKeys = requiredKeySet()
	local relicKeys = relicRequiredKeySet()

	for _, d in ipairs(workspace:GetDescendants()) do
		if d:GetAttribute("ItemType") == "Treasure" then
			local id = stageIdOf(d)
			local isNew = isItemNew(d)
			local luck, baseLuck, mutation = GetItemLuck(d, id)
			local allowedStage = (id > 0 or CONFIG.AllowNonStage) and (not stopAt or id < stopAt or (autoIndexEnabled and isNew))

			if allowedStage then
				local itemKey = d:GetAttribute("Key")
				local normal = mutation:lower() == "normal"
				local rank = getItemRarityRank(d)
				local minRank = RARITY_ORDER[CONFIG.MinRarity] or 0
				local keyLabel = itemKey ~= nil and tostring(itemKey) or d.Name
				local tEntry = resolveTreasureEntry(d)
				local displayName = type(tEntry) == "table" and type(tEntry.DisplayName) == "string" and tEntry.DisplayName or keyLabel
				local entry = {
					item = d,
					luck = luck,
					value = itemValue(d, mutation),
					id = id,
					name = keyLabel,
					display = displayName,
					base = baseLuck,
					mut = mutation,
					isNormal = normal,
				}
				entry.checks = {
					NewIndex = autoIndexEnabled and isNew,
					Rarity = minRank <= 0 or rank >= minRank,
					MinLuck = luck >= CONFIG.MinLuck,
					MinBaseLuck = matchesBaseLuck(baseLuck),
					Mutation = next(whitelistMutations) == nil or whitelistMutations[mutation] == true,
					Filter = matchesFilterOnly(d, luck, baseLuck, mutation),
					Whitelist = isWhitelisted(d),
					Biome = itemKey ~= nil and requiredKeys[itemKey] and normal,
					Relic = itemKey ~= nil and relicKeys[itemKey] and normal,
				}

				if isWhitelisted(d) then
					table.insert(groups["Whitelist"], entry)
				end
				if matchesFilterOnly(d, luck, baseLuck, mutation) then
					table.insert(groups["Filter (Luck/Rarity)"], entry)
				end
				if autoIndexEnabled and isNew then
					table.insert(groups["New Index"], entry)
				end
				if itemKey ~= nil and requiredKeys[itemKey] and normal then
					table.insert(groups["Biome Required"], entry)
				end
				if itemKey ~= nil and relicKeys[itemKey] and normal then
					table.insert(groups["Relic Required"], entry)
				end
			end
		end
	end

	for _, group in pairs(groups) do
		table.sort(group, function(a, b)
			if a.luck ~= b.luck then
				return a.luck > b.luck
			end
			return a.value > b.value
		end)
	end

	local seen = {}
	local finalQueue = {}

	for _, catName in ipairs(collectPriorityOrder) do
		local group = groups[catName]
		if group then
			for _, e in ipairs(group) do
				if not seen[e.item] then
					seen[e.item] = true
					table.insert(finalQueue, e)
				end
			end
		end
	end

	local picked = 0
	for _, e in ipairs(finalQueue) do
		if stopFlag or pickLimit() <= 0 then
			break
		end
		DBG.dbgCollect(e)
		if collectItem(e.item) then
			picked += 1
			if DBG.dbOn or DBG.dbAlways then
				DBG.recordCollected(e)
			end
		end
	end
	return picked
end

local function rarityAllowed(rarity)
	if next(whitelistRarity) == nil then
		return true
	end
	for name in pairs(whitelistRarity) do
		if name:lower() == rarity:lower() then
			return true
		end
	end
	return false
end

local function addNeeds(need, plan)
	for _, slot in ipairs(plan and plan.Slots or {}) do
		if slot.Key ~= nil then
			local id = tostring(slot.Key) .. "|" .. (slot.StarLevel or 0)
			need[id] = (need[id] or 0) + 1
		end
	end
end

local function reservedNeeds()
	local need = {}
	if not keepBiomeStar then
		return need
	end
	for _, name in ipairs(selectedBiomeList()) do
		local _, _, plan = biomeState(name)
		addNeeds(need, plan)
	end
	if autoCollectRelics or autoMergeRelic or autoUseRelicMachine then
		local _, _, list = relicRecipes()
		for _, r in ipairs(list or {}) do
			if relicWanted(r.key) then
				addNeeds(need, r.plan)
			end
		end
	end
	for id in pairs(need) do
		local key, star = id:match("^(.*)|(%-?%d+)$")
		if key and holdAllowed(key, tonumber(star)) then
			need[id] = holdSaveAmount
		else
			need[id] = nil
		end
	end
	return need
end

local function fuseItems()
	local data = getData()
	if not data or data.PendingFusePurchase then
		return 0
	end
	local need = reservedNeeds()
	local fused = 0
	for _, g in pairs(inventoryGroups(data)) do
		local rarity = rarityOfKey(g.key)
		if g.affordable and rarity:lower() ~= "exclusive" and rarityAllowed(rarity) and g.star < maxStarFuse and g.star < g.maxStar then
			local id = tostring(g.key) .. "|" .. g.star
			local keep = g.variant == "Normal" and math.min(need[id] or 0, #g.ids) or 0
			if keep > 0 then
				need[id] -= keep
			end
			local sets = math.floor((#g.ids - keep) / 3)
			for i = 1, sets do
				if not autoFuseEnabled then
					return fused
				end
				if invokeFuse({ g.ids[i * 3 - 2], g.ids[i * 3 - 1], g.ids[i * 3] }) then
					fused += 1
				end
			end
		end
	end
	return fused
end

local function startFuseLoop()
	if RT.fuseLoopRunning then
		return
	end
	RT.fuseLoopRunning = true
	task.spawn(function()
		while autoFuseEnabled do
			local ok, err = pcall(fuseItems)
			if not ok then
				reportError("Auto Merge", err)
			end
			task.wait()
		end
		RT.fuseLoopRunning = false
	end)
end

local function startPlaceLoop()
	if RT.placeLoopRunning then
		return
	end
	RT.placeLoopRunning = true
	task.spawn(function()
		while autoPlaceEnabled do
			pcall(function()
				ReplicatedStorage.Shared.Packages.TypedRemote.PlaceBestLuck:FireServer()
			end)
			task.wait(2)
		end
		RT.placeLoopRunning = false
	end)
end

local function runOnce()
	if running then
		return
	end
	running = true
	stopFlag = false
	fastSkipped = {}
	RT.lastFastSkip = 0
	RT.lastFastStart = nil
	RT.lastFastCF = nil
	frozenStrength = nil
	if CONFIG.FreezeStrength ~= false then
		frozenStrength = readStrength()
	end
	setNoclip(true)

	local ok = pcall(function()
		local stopAt = nil
		local passes = 0
		repeat
			task.wait(0.01)
			if stopFlag then
				break
			end

			local stages = getStages()
			if passes > 0 then
				waitForStage1Breakable(stages)
				if stopFlag then
					break
				end
				stages = getStages()
			end

			local activeStages = {}
			for _, st in ipairs(stages) do
				table.insert(activeStages, st)
				if farmUntilStageId and st.id == farmUntilStageId then
					break
				end
			end

			local idx = 1
			while idx <= #activeStages and not stopFlag do
				local st = activeStages[idx]
				local lastBreakableId = earlyStopEnabled and getLastBreakableStageId(activeStages) or nil
				local isLastBreakable = (lastBreakableId ~= nil and st.id == lastBreakableId)

				if needsBreak(st) then
					local r = breakStage(st, activeStages, passes > 0, isLastBreakable)

					if r == "backtrack" then
						local earlierIdx = nil
						for i = 1, idx - 1 do
							local cand = activeStages[i]
							if cand and isPendingStage(cand) then
								earlierIdx = i
								break
							end
						end
						if earlierIdx then
							DBG.dbgStage(string.format("[Backtrack] stage %d -> back to stage %d (skipped, not broken yet)", st.id, activeStages[earlierIdx].id))
							idx = earlierIdx
						else
							idx += 1
						end
					elseif r == "slow" or r == "early_stop" then
						stopAt = st.id
						break
					else
						if farmUntilStageId and st.id == farmUntilStageId and not needsBreak(st) then
							break
						end
						idx += 1
					end
				else
					if farmUntilStageId and st.id == farmUntilStageId then
						break
					end
					idx += 1
				end
			end

			settleFast()
			passes += 1
			local remain = CONFIG.BreakDelay - (os.clock() - RT.lastFastSkip)
			if remain > 0 and not stopFlag then
				task.wait(remain)
			end
			local any = false
			for _, st in ipairs(activeStages) do
				if needsBreak(st) then
					any = true
					break
				end
			end
			if farmUntilStageId and not any then
				break
			end
		until stopAt or stopFlag or not any or passes > 6

		if not stopFlag then
			collectAll(getStages(), stopAt)
		end
		if not stopFlag then
			hold(CONFIG.StartCF)
			waitForStage1Breakable(getStages())
		end
	end)

	if not ok then
		pcall(hold, CONFIG.StartCF)
	end
	frozenStrength = nil
	RT.lastFastStart = nil
	RT.lastFastCF = nil
	setNoclip(false)
	running = false
end

local function startAutoFarm()
	if autoFarmEnabled then
		return
	end
	autoFarmEnabled = true
	stopFlag = false
	task.spawn(function()
		while autoFarmEnabled and not stopFlag do
			task.wait(0.01)
			if not autoFarmEnabled or stopFlag then
				break
			end
			runOnce()
			if not autoFarmEnabled or stopFlag then
				break
			end
			task.wait(0.25)
		end
		autoFarmEnabled = false
	end)
end

local function stopAll()
	stopFlag = true
	autoFarmEnabled = false
	setNoclip(false)
	task.spawn(function()
		local t0 = os.clock()
		while running and os.clock() - t0 < 3 do
			task.wait()
		end
		local root = getRoot()
		local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
		if root then
			local _, yaw = root.CFrame:ToEulerAnglesYXZ()
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		end
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		local t1 = os.clock()
		while os.clock() - t1 < 0.1 do
			if root then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

local function setCollide(char, value)
	if not char then
		return
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = value
		end
	end
end

local function getInvisibleTrack(char, id)
	if FX.invisibleChar ~= char then
		FX.invisibleTracks = {}
		FX.invisibleChar = char
	end
	if FX.invisibleTracks[id] then
		return FX.invisibleTracks[id]
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 2))
	if not animator then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local track = animator:LoadAnimation(anim)
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action4
	FX.invisibleTracks[id] = track
	return track
end

local function atStartCF()
	local root = getRoot()
	return root ~= nil and (root.Position - CONFIG.StartCF.Position).Magnitude < 10
end

local function invisibleStep()
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum) then
		return
	end
	local mine = getInvisibleTrack(char, (autoFarmEnabled or running) and not atStartCF() and FX.ANIM_FARM or FX.ANIM_IDLE)
	local animator = hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
			if t ~= mine then
				t:Stop(0)
			end
		end
	end
	if mine then
		if not mine.IsPlaying then
			mine:Play(0)
		end
		mine:AdjustSpeed(0)
	end
	setCollide(char, false)
end

local function setLiftBlock(on)
	if on then
		if #FX.liftPatches > 0 then
			return
		end
		local function patch(path, field)
			local ok, mod = pcall(function()
				return require(path())
			end)
			if ok and type(mod) == "table" and type(mod[field]) == "function" then
				table.insert(FX.liftPatches, { mod = mod, field = field, orig = mod[field] })
				mod[field] = function()
					return nil
				end
			end
		end
		patch(function()
			return ReplicatedStorage.Shared.Modules.EmoteUtils
		end, "PlayToProgress")
		patch(function()
			return LP.PlayerScripts.ClientControllers.RockLiftingController.LiftPose
		end, "Open")
		patch(function()
			return LP.PlayerScripts.ClientControllers.RockLiftingController.AnimationIsolation
		end, "Open")
	else
		for _, p in ipairs(FX.liftPatches) do
			p.mod[p.field] = p.orig
		end
		FX.liftPatches = {}
	end
end

local function setInvisible(on)
	invisibleOn = on
	setLiftBlock(on)
	if on then
		if not FX.invisibleConn then
			FX.invisibleConn = RunService.Stepped:Connect(invisibleStep)
		end
	else
		if FX.invisibleConn then
			FX.invisibleConn:Disconnect()
			FX.invisibleConn = nil
		end
		for _, track in pairs(FX.invisibleTracks) do
			track:Stop(0)
		end
		setCollide(LP.Character, true)
	end
end

local function hideInstance(d)
	if (d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture")) and FX.hidden[d] == nil then
		FX.hidden[d] = d.Transparency
		d.Transparency = 1
	end
end

local function hideStone(d)
	hideInstance(d)
	for _, sub in ipairs(d:GetDescendants()) do
		hideInstance(sub)
	end
end

local function setHideStones(on)
	if FX.hideConn then
		FX.hideConn:Disconnect()
		FX.hideConn = nil
	end
	if on then
		local stagesFolder = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Stages")
		if not stagesFolder then
			return
		end
		for _, d in ipairs(stagesFolder:GetDescendants()) do
			if d.Name:find("Stone") then
				hideStone(d)
			end
		end
		FX.hideConn = stagesFolder.DescendantAdded:Connect(function(d)
			if d.Name:find("Stone") then
				hideStone(d)
			end
		end)
	else
		for d, original in pairs(FX.hidden) do
			if d.Parent then
				d.Transparency = original
			end
		end
		FX.hidden = {}
	end
end

local LUCK_UNITS = { { 1e15, "Q" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "k" } }

local function fmtNum(n)
	for _, u in ipairs(LUCK_UNITS) do
		if n >= u[1] then
			return (string.format("%.2f", n / u[1]):gsub("%.?0+$", "")) .. u[2]
		end
	end
	return (string.format("%.2f", n):gsub("%.?0+$", ""))
end

local function stageLabel(id)
	local info = stoneInfo(id)
	if info and type(info.Luck) == "number" then
		return "Stage " .. id .. " - " .. fmtNum(info.Luck) .. " luck"
	end
	return "Stage " .. id
end

local function getStageDropdownOptions(withMax)
	local opts = withMax and { "Max" } or {}
	local stages = getStages()
	for i = #stages, 1, -1 do
		table.insert(opts, stageLabel(stages[i].id))
	end
	return opts
end

do
	local stepConn, jumpConn, promptConn, afkConn = nil, nil, nil, nil
	local boostRunning, clickRunning = false, false

	local function humanoid()
		local char = LP.Character
		return char and char:FindFirstChildOfClass("Humanoid")
	end

	local function step()
		local hum = humanoid()
		if not hum then
			return
		end
		if Ext.autoWalk then
			hum.WalkSpeed = Ext.walkSpeed
		end
		if Ext.autoJump then
			hum.UseJumpPower = true
			hum.JumpPower = Ext.jumpPower
		end
	end

	local function syncStep()
		local needed = Ext.autoWalk or Ext.autoJump
		if needed and not stepConn then
			stepConn = RunService.Heartbeat:Connect(step)
		elseif not needed and stepConn then
			stepConn:Disconnect()
			stepConn = nil
		end
	end

	function Ext.setWalkSpeed(value)
		Ext.walkSpeed = value
		local hum = humanoid()
		if hum then
			hum.WalkSpeed = value
		end
	end

	function Ext.setJumpPower(value)
		Ext.jumpPower = value
		local hum = humanoid()
		if hum then
			hum.UseJumpPower = true
			hum.JumpPower = value
		end
	end

	function Ext.setAutoWalk(on)
		Ext.autoWalk = on
		syncStep()
	end

	function Ext.setAutoJump(on)
		Ext.autoJump = on
		syncStep()
	end

	function Ext.setInfJump(on)
		Ext.infJump = on
		if on and not jumpConn then
			jumpConn = UIS.JumpRequest:Connect(function()
				local hum = humanoid()
				if hum then
					hum:ChangeState(Enum.HumanoidStateType.Jumping)
				end
			end)
		elseif not on and jumpConn then
			jumpConn:Disconnect()
			jumpConn = nil
		end
	end

	function Ext.setInstantPrompt(on)
		Ext.instantPrompt = on
		if on and not promptConn then
			promptConn = game:GetService("ProximityPromptService").PromptButtonHoldBegan:Connect(function(prompt)
				fireproximityprompt(prompt)
			end)
		elseif not on and promptConn then
			promptConn:Disconnect()
			promptConn = nil
		end
	end

	function Ext.setAntiAfk(on)
		Ext.antiAfk = on
		if afkConn then
			afkConn:Disconnect()
			afkConn = nil
		end
		if not on then
			return
		end
		if getconnections then
			for _, connection in ipairs(getconnections(LP.Idled)) do
				pcall(function()
					connection:Disable()
				end)
				pcall(function()
					connection:Disconnect()
				end)
			end
		end
		afkConn = LP.Idled:Connect(function()
			local virtualUser = game:GetService("VirtualUser")
			virtualUser:CaptureController()
			virtualUser:ClickButton2(Vector2.zero)
		end)
	end

	local function waitTrainReady()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		LP:WaitForChild("PlayerGui"):WaitForChild("MainUI")
		if not LP.Character then
			LP.CharacterAdded:Wait()
		end
		task.wait(2)
	end

	function Ext.setAutoBoost(on)
		Ext.autoBoost = on
		if not on or boostRunning then
			return
		end
		boostRunning = true
		task.spawn(function()
			pcall(waitTrainReady)
			while Ext.autoBoost do
				pcall(function()
					for _, d in ipairs(LP.PlayerGui:GetDescendants()) do
						if d.Name == "MultiGain" and d:IsA("GuiButton") and d.Visible and d.Active and d.Interactable then
							if firesignal then
								firesignal(d.Activated)
							else
								d:Activate()
							end
							break
						end
					end
				end)
				task.wait(0.15)
			end
			boostRunning = false
		end)
	end

	function Ext.setAutoClick(on)
		Ext.autoClick = on
		if not on or clickRunning then
			return
		end
		clickRunning = true
		task.spawn(function()
			pcall(waitTrainReady)
			local remote = nil
			while Ext.autoClick do
				pcall(function()
					if not remote or not remote.Parent then
						remote = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Packages"):WaitForChild("TypedRemote"):WaitForChild("TrainingTap")
					end
					local mainUI = LP.PlayerGui:FindFirstChild("MainUI")
					local train = mainUI and mainUI:FindFirstChild("Train")
					if train then
						for _, v in ipairs(train:GetChildren()) do
							if v.Name == "TrainingGainAnimation" then
								v:Destroy()
							end
						end
					end
					remote:FireServer(Vector2.new(0.80978262424468994, 0.4906485378742218))
				end)
				task.wait(0.05)
			end
			clickRunning = false
		end)
	end

	function Ext.setBlack(on)
		local CoreGui = game:GetService("CoreGui")
		local old = CoreGui:FindFirstChild("MobileBlackScreen")
		if old then
			old:Destroy()
		end
		if not on then
			return
		end

		local ScreenGui = Instance.new("ScreenGui")
		ScreenGui.Name = "MobileBlackScreen"
		ScreenGui.Parent = CoreGui
		ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		ScreenGui.DisplayOrder = 9e9
		ScreenGui.IgnoreGuiInset = true
		ScreenGui.ResetOnSpawn = false

		local BlackFrame = Instance.new("TextButton")
		BlackFrame.Name = "BlackOverlay"
		BlackFrame.Parent = ScreenGui
		BlackFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		BlackFrame.Size = UDim2.new(1, 0, 1, 0)
		BlackFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
		BlackFrame.BackgroundColor3 = Color3.new(0, 0, 0)
		BlackFrame.BorderColor3 = Color3.new(0, 0, 0)
		BlackFrame.BorderSizePixel = 100000
		BlackFrame.ZIndex = 9e9
		BlackFrame.Text = ""
		BlackFrame.AutoButtonColor = false
		BlackFrame.Modal = true
		BlackFrame.Active = true

		pcall(function()
			RunService:Set3dRenderingEnabled(false)
		end)

		local tapCount = 0
		local lastTapTime = 0

		BlackFrame.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				local now = tick()
				tapCount = now - lastTapTime <= 1 and tapCount + 1 or 1
				lastTapTime = now
				if tapCount >= 3 then
					Ext.setBlack(false)
					if Ext.blackToggle then
						pcall(function()
							Ext.blackToggle:Set(false)
						end)
					end
				end
			end
		end)

		ScreenGui.Destroying:Connect(function()
			pcall(function()
				RunService:Set3dRenderingEnabled(true)
			end)
		end)
	end

	function Ext.queueLoader(checkMeta)
		local source = Store.loaderSource()
		if not (source and queue_on_teleport) then
			return
		end
		local metaCheck = ""
		if checkMeta then
			metaCheck = 'local okMeta, meta = pcall(function() return game:GetService("HttpService"):JSONDecode(readfile("' .. Store.dir .. '/_meta.json")) end) if okMeta and type(meta) == "table" and meta.AutoExecute == false then return end '
		end
		local guard = 'local env = getgenv() if env.__StunnedQueued and tick() - env.__StunnedQueued < 15 then return end env.__StunnedQueued = tick() '
		pcall(queue_on_teleport, metaCheck .. guard .. source)
	end

	function Ext.setAutoExec(on)
		Ext.autoExec = on
		Store.writeMeta()
		if on and not Ext.execQueued then
			Ext.execQueued = true
			Ext.queueLoader(true)
		end
	end

	function Ext.rejoin()
		if Ext.rejoining or not Store.loaderSource() then
			return
		end
		Ext.rejoining = true
		Ext.lastRejoin = os.time()
		writeConfig(Store.name)
		if not Ext.rejoinQueued then
			Ext.rejoinQueued = true
			Ext.queueLoader(false)
		end
		task.spawn(function()
			while true do
				pcall(function()
					game:GetService("TeleportService"):Teleport(game.PlaceId, LP)
				end)
				task.wait(8)
			end
		end)
	end

	function Ext.watchDisconnect()
		game:GetService("GuiService").ErrorMessageChanged:Connect(function(message)
			if Ext.autoRejoin and message and message ~= "" then
				Ext.rejoin()
			end
		end)
	end

	function Ext.restore()
		local elapsed = os.time() - (Ext.lastRejoin or 0)
		local fresh = elapsed >= 0 and elapsed <= 600
		if not (Ext.autoRejoin and Ext.resume and fresh) then
			return
		end
		task.spawn(function()
			if not game:IsLoaded() then
				game.Loaded:Wait()
			end
			task.wait(.1)
			Ext.lastRejoin = 0
			while Store.loading do
				task.wait(0.1)
			end
			for _, entry in ipairs({
				{ "AutoUseMachine", Ext.biomeToggle },
				{ "Black", Ext.blackToggle },
				{ "AutoFarm", Ext.farmToggle },
			}) do
				if Ext.resume[entry[1]] == true and entry[2] then
					pcall(function()
						entry[2]:Set(true)
					end)
					task.wait(0.5)
				end
			end
		end)
	end

	function Ext.sync()
		syncStep()
		Ext.watchDisconnect()
		Ext.setInfJump(Ext.infJump)
		Ext.setInstantPrompt(Ext.instantPrompt)
		Ext.setAntiAfk(Ext.antiAfk)
		Ext.setAutoBoost(Ext.autoBoost)
		Ext.setAutoClick(Ext.autoClick)
		if Store.loaderSource() then
			Ext.setAutoExec(Ext.autoExec)
		end
	end
end

-- ================= TRADE =================
local Trade = {}

Trade.exclusive = { ["Chinese Lion"] = 1.1, ["Infinity Skull"] = 1.7 }
Trade.fixed = { ["Infinity Skull"] = 600, ["Chinese Lion"] = 200 } -- 6x và 2x Rainbow Freddy 0★
-- Mốc RAP Rainbow 0★: Freddy = 100, Pyramid = Freddy / 27 (27 Pyramid 0★ = 1 Freddy)
Trade.ANCHOR_HI = { name = "Freddy", rap = 100 }
Trade.ANCHOR_LO = { name = "Pyramid", rap = 100 / 27 }
Trade.rap = {} -- RAP Rainbow 0★ của từng item (tự tính)
Trade.ovr = {} -- RAP Rainbow 0★ do bạn gõ "Item = số"
Trade.giveText, Trade.getText, Trade.bestText = "", "", ""
Trade.inventory = {}
Trade.itemAlias, Trade.itemAmbiguous = {}, {}
Trade.mutAlias, Trade.mutAmbiguous = {}, {}

local function normKey(s)
	return (tostring(s):lower():gsub("[%s%p]", ""))
end

Trade.STOP = { of = true, the = true, a = true }

-- Viết tắt thủ công (ưu tiên cao nhất)
Trade.itemHand = {
	["Infinity Skull"] = { "IS", "Inf", "Infinity", "InfSkull", "Inf Skull" },
	["Chinese Lion"] = { "CL", "Lion", "ChLion" },
	["Freddy"] = { "Fred", "FF" },
	["Statue of Liberty"] = { "SoL", "SL", "Statue", "Liberty" },
	["Domino Crown"] = { "DC", "Domino" },
	["Death Scythe"] = { "DS", "Scythe" },
	["Hero Sword"] = { "HS", "Hero" },
	["War Hammer"] = { "WH", "Hammer" },
	["Pop Cat"] = { "PC", "Pop" },
	["Greek Temple"] = { "GT", "Temple" },
	["Ghost Ship"] = { "GS", "Ghost" },
	["Mona Lisa"] = { "ML", "Mona" },
	["Eiffel Tower"] = { "ET", "Eiffel" },
	["Mage Horns"] = { "MH", "Horns" },
	["Pyramid"] = { "Pyra", "Pyr" },
	["Spaceship"] = { "SS", "Space" },
	["Meteorite"] = { "Meteor", "Met" },
	["Witches Cauldron"] = { "WC", "Cauldron" },
	["Magic Lamp"] = { "Lamp", "ML2" },
}
Trade.mutHand = {
	Rainbow = { "RB", "Rbow" },
	Aqua = { "Aq" },
	Galaxy = { "Gal", "Gx" },
	Golden = { "Gold", "Gld" },
	Diamond = { "Dia", "Dmd" },
	Carnival = { "Carn", "Cv" },
	Chromatic = { "Chrom", "Chr" },
	Halloween = { "Hal", "Hw" },
	Glitch = { "Gli", "Gl" },
	Normal = { "Norm", "N" },
	Lava = { "Lv" },
}

function Trade.makeAliases(names, hand)
	local alias, ambiguous, auto = {}, {}, {}
	for _, n in ipairs(names) do
		alias[normKey(n)] = n
	end
	for target, list in pairs(hand) do
		if alias[normKey(target)] then
			for _, a in ipairs(list) do
				alias[normKey(a)] = target
			end
		end
	end
	for _, n in ipairs(names) do
		local words = {}
		for w in n:gmatch("%S+") do
			table.insert(words, w)
		end
		local ini, ini2 = "", ""
		for _, w in ipairs(words) do
			ini ..= w:sub(1, 1)
			if not Trade.STOP[w:lower()] then
				ini2 ..= w:sub(1, 1)
			end
		end
		local cands = { [normKey(ini)] = true, [normKey(ini2)] = true, [normKey(n:sub(1, 3))] = true }
		if #words > 1 then
			cands[normKey(words[1])] = true
		end
		for c in pairs(cands) do
			if #c >= 2 and not alias[c] then
				auto[c] = auto[c] or {}
				if not table.find(auto[c], n) then
					table.insert(auto[c], n)
				end
			end
		end
	end
	for c, owners in pairs(auto) do
		if #owners == 1 then
			alias[c] = owners[1]
		else
			ambiguous[c] = owners
		end
	end
	return alias, ambiguous
end

function Trade.setup()
	local items, seen = {}, {}
	for _, n in ipairs(TREASURE_LIST) do
		if not seen[n] then
			seen[n] = true
			table.insert(items, n)
		end
	end
	for n in pairs(Trade.exclusive) do
		if not seen[n] then
			seen[n] = true
			table.insert(items, n)
		end
	end
	local muts, seenM = { "Normal" }, { Normal = true }
	for _, n in ipairs(MUTATION_LIST) do
		if not seenM[n] then
			seenM[n] = true
			table.insert(muts, n)
		end
	end
	Trade.itemAlias, Trade.itemAmbiguous = Trade.makeAliases(items, Trade.itemHand)
	Trade.mutAlias, Trade.mutAmbiguous = Trade.makeAliases(muts, Trade.mutHand)
end
Trade.setup()

function Trade.baseOf(name)
	local b = TREASURE_BASE[name]
	return type(b) == "number" and b > 0 and b or nil
end

local warnedMut = {}
function Trade.mutMulti(mut)
	if mut == "Normal" then
		return 1
	end
	local m = MUTATION_MULTI[mut]
	if not m and not warnedMut[mut] then
		warnedMut[mut] = true
		warn("[Trade] no multiplier found for mutation '" .. tostring(mut) .. "', using 1")
	end
	return m or 1
end

-- Hệ số RAP của mutation so với Normal: Normal = 1, còn lại = 10 x luck multi
-- (Rainbow 3.5 -> 35 lần Normal, Aqua 3.7 -> 37 lần Normal)
function Trade.mutFactor(mut)
	if mut == "Normal" then
		return 1
	end
	return 10 * Trade.mutMulti(mut)
end

function Trade.num(n)
	local s = string.format(n < 0.1 and "%.4f" or "%.2f", n):gsub("%.?0+$", "")
	return s == "" and "0" or s
end

-- RAP tự tính (Rainbow 0★), 3 đoạn, giữ mốc Freddy = 100 và Pyramid = 100/27:
--  * luck <= Pyramid : giảm theo bình phương  RAP = RAP_Pyramid * (luck / luck_Pyramid)^2
--  * Pyramid..Freddy : cấp số nhân qua 2 mốc  RAP = 100 * exp(k * (luck - luck_Freddy))
--  * luck >= Freddy  : tuyến tính, món luck cao nhất = TOP_RAP (thấp hơn Infinity Skull = 600)
-- Mutation: Normal = 1, còn lại = 10 x multi (Rainbow 35, Aqua 37).
Trade.TOP_RAP = 500
Trade.LOW_POWER = 2

function Trade.autoRap()
	table.clear(Trade.rap)
	local hi, lo = Trade.ANCHOR_HI, Trade.ANCHOR_LO
	local lHi, lLo = Trade.baseOf(hi.name), Trade.baseOf(lo.name)
	if not (lHi and lLo and lHi ~= lLo) then
		return "RAP: anchors " .. hi.name .. "/" .. lo.name .. " not found in module"
	end
	local maxLuck = lHi
	for _, name in ipairs(TREASURE_LIST) do
		local base = Trade.baseOf(name)
		if base and not Trade.exclusive[name] and base > maxLuck then
			maxLuck = base
		end
	end
	local k = math.log(hi.rap / lo.rap) / (lHi - lLo)
	local slope = maxLuck > lHi and (Trade.TOP_RAP - hi.rap) / (maxLuck - lHi) or 0
	local count = 0
	for _, name in ipairs(TREASURE_LIST) do
		local base = Trade.baseOf(name)
		if base and not Trade.exclusive[name] then
			local v
			if base >= lHi then
				v = hi.rap + slope * (base - lHi)
			elseif base >= lLo then
				v = hi.rap * math.exp(k * (base - lHi))
			else
				v = lo.rap * (base / lLo) ^ Trade.LOW_POWER
			end
			Trade.rap[name] = math.max(0.001, v)
			count += 1
		end
	end
	return "RAP computed for " .. count .. " items"
end

-- "2x Rainbow Freddy 1★"  (& * ★ "star" đều tính là star; hỗ trợ viết tắt: 2x RB Fred 1&, IS, ...)
function Trade.parseEntry(text)
	local s = tostring(text):gsub("★", "*"):gsub("&", "*"):gsub("(%d)%s*[Ss][Tt][Aa][Rr][Ss]?%s*$", "%1*")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then
		return nil, nil
	end
	local count = 1
	local c, rest = s:match("^(%d+)%s*[xX]%s+(.+)$")
	if c then
		count, s = tonumber(c), rest
	end
	local star = 0
	local body, st = s:match("^(.-)%s*(%d)%s*%*$")
	if body then
		star, s = tonumber(st), body
	end
	if star > 5 then
		return nil, "Star > 5: " .. text
	end
	local mut = "Normal"
	local key = normKey(s)
	local name = Trade.itemAlias[key]
	if not name then
		local first, rem = s:match("^(%S+)%s+(.+)$")
		if first then
			local fk = normKey(first)
			local m = Trade.mutAlias[fk]
			if m then
				mut, key = m, normKey(rem)
				name = Trade.itemAlias[key]
			elseif Trade.mutAmbiguous[fk] then
				return nil, "Ambiguous mutation '" .. first .. "': " .. table.concat(Trade.mutAmbiguous[fk], ", ")
			end
		end
	end
	if not name then
		if Trade.itemAmbiguous[key] then
			return nil, "Ambiguous '" .. s .. "': " .. table.concat(Trade.itemAmbiguous[key], ", ")
		end
		return nil, "Unknown item: " .. s
	end
	if Trade.exclusive[name] then
		mut, star = "Normal", 0
	end
	return { name = name, mut = mut, star = star, count = count }
end

-- Cho phép "Chinese Lion = 250" để tự đặt giá (điểm) cho món chưa có RAP
function Trade.parseList(text)
	local list, errs = {}, {}
	for part in tostring(text):gmatch("[^%+,]+") do
		local lhs, rhs = part:match("^(.-)=(.+)$")
		local e, err = Trade.parseEntry(lhs or part)
		if e then
			local v = rhs and (tonumber(rhs) or parseNumber(rhs))
			if v then
				if Trade.exclusive[e.name] then
					Trade.fixed[e.name] = v
				else
					Trade.ovr[e.name] = v / (Trade.mutMulti(e.mut) / Trade.mutMulti("Rainbow")) / 1.5 ^ e.star
				end
			end
			table.insert(list, e)
		elseif err then
			table.insert(errs, err)
		end
	end
	return list, errs
end

function Trade.points(e)
	if Trade.fixed[e.name] then
		return Trade.fixed[e.name]
	end
	local base = Trade.baseOf(e.name)
	local rainbow0 = Trade.ovr[e.name] or (base and base * Trade.mutMulti("Rainbow")) or Trade.rap[e.name]
	if not rainbow0 then
		return nil
	end
	return rainbow0 * Trade.mutMulti(e.mut) / Trade.mutMulti("Rainbow") * 1.5 ^ e.star
end

function Trade.luckOf(e, best)
	local ex = Trade.exclusive[e.name]
	if ex then
		return best and best * ex or nil
	end
	local base = Trade.baseOf(e.name)
	if not base then
		return nil
	end
	return base * Trade.mutMulti(e.mut) * 1.5 ^ e.star
end

function Trade.label(e)
	local s = (e.count and e.count > 1) and (e.count .. "x ") or ""
	if not Trade.exclusive[e.name] then
		if e.mut ~= "Normal" then
			s ..= e.mut .. " "
		end
		return s .. e.name .. " " .. e.star .. "★"
	end
	return s .. e.name
end

function Trade.nameOfKey(key)
	local items = type(TreasureData) == "table" and TreasureData.Items
	local alias = type(TreasureData) == "table" and TreasureData.KeyAliases
	local entry = items and (items[key] or (alias and alias[key] and items[alias[key]]))
	if type(entry) == "table" and type(entry.DisplayName) == "string" then
		return entry.DisplayName, entry
	end
	return nil
end

function Trade.readInventory()
	local data = getData()
	if not data then
		return nil
	end
	local groups, list = {}, {}
	for _, it in pairs(data.Inventory or {}) do
		if type(it) == "table" and it.Key ~= nil then
			local name = Trade.nameOfKey(it.Key)
			if name then
				local mut = (type(it.Variant) == "string" and it.Variant ~= "") and it.Variant or "Normal"
				local star = it.StarLevel or 0
				if Trade.exclusive[name] then
					mut, star = "Normal", 0
				end
				local id = name .. "|" .. mut .. "|" .. star
				local g = groups[id]
				if not g then
					g = { name = name, mut = mut, star = star, count = 0, locked = 0 }
					groups[id] = g
					table.insert(list, g)
				end
				g.count += 1
				if it.IsFavorite or it.UUID == data.EquippedPrimaryUUID then
					g.locked += 1
				end
			end
		end
	end
	Trade.inventory = list
	return list
end

function Trade.autoBest()
	local data = getData()
	if not data then
		return nil
	end
	local best = 0
	for _, it in pairs(data.Inventory or {}) do
		if type(it) == "table" and it.Key ~= nil then
			local name = Trade.nameOfKey(it.Key)
			local base = name and not Trade.exclusive[name] and Trade.baseOf(name)
			if base then
				local l = base * Trade.mutMulti(it.Variant or "Normal") * 1.5 ^ (it.StarLevel or 0)
				best = math.max(best, l)
			end
		end
	end
	return best > 0 and best or nil
end

function Trade.getBest()
	if Trade.bestText ~= "" then
		local list = Trade.parseList(Trade.bestText)
		local top = 0
		for _, e in ipairs(list) do
			local l = not Trade.exclusive[e.name] and Trade.luckOf(e)
			if l then
				top = math.max(top, l)
			end
		end
		if top > 0 then
			return top, "typed"
		end
	end
	local auto = Trade.autoBest()
	if auto then
		return auto, "inventory"
	end
	return nil
end

function Trade.side(list, best)
	local lines, pts, luck = {}, 0, 0
	local missing, needBest = {}, false
	for _, e in ipairs(list) do
		local p = Trade.points(e)
		local l = Trade.luckOf(e, best)
		local parts = {}
		if p then
			pts += p * e.count
			table.insert(parts, Trade.num(p * e.count) .. " pts")
		else
			table.insert(missing, Trade.label({ name = e.name, mut = e.mut, star = e.star, count = 1 }))
			table.insert(parts, "? pts")
		end
		if l then
			luck += l * e.count
			table.insert(parts, fmtNum(l * e.count) .. " luck")
		elseif Trade.exclusive[e.name] then
			needBest = true
			table.insert(parts, "? luck")
		end
		table.insert(lines, "  " .. Trade.label(e) .. " — " .. table.concat(parts, " | "))
	end
	return lines, pts, luck, missing, needBest
end

function Trade.verdict(give, get)
	local diff = (get - give) / give * 100
	local v = diff > 5 and "W" or (diff < -5 and "L" or "F (Fair)")
	return v, diff
end

function Trade.check()
	local give, e1 = Trade.parseList(Trade.giveText)
	local get, e2 = Trade.parseList(Trade.getText)
	local errs = {}
	for _, e in ipairs(e1) do table.insert(errs, e) end
	for _, e in ipairs(e2) do table.insert(errs, e) end
	if #errs > 0 then
		return "Cannot read:\n  " .. table.concat(errs, "\n  ")
	end
	if #give == 0 or #get == 0 then
		return "Enter both Give and Get. Example: RB Fred 1& + 2x Aq Pyra 3&"
	end
	local best, src = Trade.getBest()
	local gl, gp, gluck, gm, gb = Trade.side(give, best)
	local rl, rp, rluck, rm, rb = Trade.side(get, best)
	local out = { "GIVE:" }
	for _, l in ipairs(gl) do table.insert(out, l) end
	table.insert(out, "GET:")
	for _, l in ipairs(rl) do table.insert(out, l) end
	local missing = {}
	for _, m in ipairs(gm) do table.insert(missing, m) end
	for _, m in ipairs(rm) do table.insert(missing, m) end
	if #missing > 0 then
		table.insert(out, "")
		table.insert(out, "No rate yet. Type it like \"Chinese Lion = 250\" in Give/Get:")
		for _, m in ipairs(missing) do table.insert(out, "  " .. m) end
		return table.concat(out, "\n")
	end
	table.insert(out, "")
	table.insert(out, "Give: " .. Trade.num(gp) .. " pts | " .. fmtNum(gluck) .. " luck")
	table.insert(out, "Get: " .. Trade.num(rp) .. " pts | " .. fmtNum(rluck) .. " luck")
	if gb or rb then
		table.insert(out, "Need Best for exclusive luck. Enter Best item (e.g. Aq PC 2&).")
	elseif best then
		table.insert(out, "Best = " .. fmtNum(best) .. " luck (" .. src .. ")")
	end
	if gp <= 0 then
		table.insert(out, "Give has 0 pts.")
		return table.concat(out, "\n")
	end
	local v, diff = Trade.verdict(gp, rp)
	table.insert(out, string.format("Result: %s  (%+.2f%%)", v, diff))
	return table.concat(out, "\n")
end

function Trade.inventoryText()
	local list = Trade.readInventory()
	if not list then
		return "Cannot read inventory."
	end
	if #list == 0 then
		return "Inventory is empty."
	end
	local total, pieces = 0, 0
	for _, g in ipairs(list) do
		g.p = Trade.points(g)
		pieces += g.count
		if g.p then
			total += g.p * g.count
		end
	end
	table.sort(list, function(a, b)
		local x, y = a.p or -1, b.p or -1
		if x ~= y then
			return x > y
		end
		return a.name < b.name
	end)
	local best = Trade.autoBest()
	local lines = { string.format("%d items (%d kinds) | total %s pts%s", pieces, #list, Trade.num(total), best and (" | best " .. fmtNum(best) .. " luck") or "") }
	for _, g in ipairs(list) do
		local line = Trade.label(g) .. " — " .. (g.p and (Trade.num(g.p * g.count) .. " pts") or "? pts")
		if g.locked > 0 then
			line ..= " (locked " .. g.locked .. ")"
		end
		table.insert(lines, line)
	end
	return table.concat(lines, "\n")
end

-- Gợi ý: từ inventory (bỏ món favorite/đang cầm), tìm bộ Give có tổng pts gần Get nhất
-- và không bị L (Get >= 95% Give). Cần nhập Get trước.
function Trade.suggest()
	local list = Trade.readInventory()
	if not list then
		return "Cannot read inventory."
	end
	local get, errs = Trade.parseList(Trade.getText)
	if #errs > 0 then
		return "Cannot read Get:\n  " .. table.concat(errs, "\n  ")
	end
	if #get == 0 then
		return "Enter what you want in Get first."
	end
	local _, target, _, missing = Trade.side(get, nil)
	if #missing > 0 or target <= 0 then
		return "No rate for: " .. table.concat(missing, ", ")
	end
	local stacks = {}
	for _, g in ipairs(list) do
		local p = Trade.points(g)
		local avail = g.count - g.locked
		if p and p > 0 and avail > 0 then
			table.insert(stacks, { e = g, p = p, avail = avail })
		end
	end
	table.sort(stacks, function(a, b)
		return a.p > b.p
	end)
	if #stacks == 0 then
		return "No tradable items in inventory."
	end
	local results, nodes = {}, 0
	local limit = target / 0.95
	local function keep(cand)
		table.insert(results, cand)
		table.sort(results, function(a, b)
			if a.err ~= b.err then
				return a.err < b.err
			end
			return a.n < b.n
		end)
		while #results > 3 do
			table.remove(results)
		end
	end
	local chosen = {}
	local function dfs(i, total, n)
		nodes += 1
		if nodes > 30000 then
			return
		end
		if total > 0 then
			local snapshot = {}
			for k, c in ipairs(chosen) do
				snapshot[k] = c
			end
			keep({ err = math.abs(total - target), total = total, n = n, items = snapshot })
		end
		if n >= 6 then
			return
		end
		for j = i, #stacks do
			local s = stacks[j]
			for c = 1, math.min(s.avail, 6 - n) do
				local t = total + s.p * c
				if t > limit then
					break
				end
				table.insert(chosen, { s = s, c = c })
				dfs(j + 1, t, n + c)
				table.remove(chosen)
			end
		end
	end
	dfs(1, 0, 0)
	if #results == 0 then
		return "No combination of your items fits " .. Trade.num(target) .. " pts."
	end
	local lines = { "Target (Get): " .. Trade.num(target) .. " pts" }
	for idx, r in ipairs(results) do
		local names = {}
		for _, c in ipairs(r.items) do
			table.insert(names, Trade.label({ name = c.s.e.name, mut = c.s.e.mut, star = c.s.e.star, count = c.c }))
		end
		local v, diff = Trade.verdict(r.total, target)
		table.insert(lines, string.format("%d) Give %s = %s pts → %s (%+.2f%%)", idx, table.concat(names, " + "), Trade.num(r.total), v, diff))
	end
	return table.concat(lines, "\n")
end

function Trade.build(TradeTab)
	Trade.autoRap()
	local result = TradeTab:Paragraph({ Title = "Result", Desc = "Enter Give and Get." })
	local function refresh()
		if Trade.giveText ~= "" and Trade.getText ~= "" then
			pcall(function()
				result:SetDesc(Trade.check())
			end)
		end
	end

	TradeTab:Input({
		Title = "Give",
		Desc = "Ex: RB Fred 1& + 2x Aq Pyra 3&   (RB=Rainbow, IS=Infinity Skull, & or * = star, no mutation = Normal)",
		Value = "",
		Callback = function(Value)
			Trade.giveText = tostring(Value)
			refresh()
		end,
	})

	TradeTab:Input({
		Title = "Get",
		Desc = "Same format as Give. Add \"= points\" to set a price, ex: Chinese Lion = 250.",
		Value = "",
		Callback = function(Value)
			Trade.getText = tostring(Value)
			refresh()
		end,
	})

	TradeTab:Input({
		Title = "Best (optional)",
		Desc = "Your best non-exclusive item. Empty = auto from inventory. Used for exclusive luck.",
		Value = "",
		Callback = function(Value)
			Trade.bestText = tostring(Value)
			refresh()
		end,
	})

	TradeTab:Section({ Title = "Inventory" })

	local invPanel = TradeTab:Paragraph({ Title = "Inventory", Desc = "Press Get Inventory items." })
	TradeTab:Button({
		Title = "Get Inventory items",
		Callback = function()
			pcall(function()
				invPanel:SetDesc(Trade.inventoryText())
			end)
		end,
	})

	local sugPanel = TradeTab:Paragraph({ Title = "Suggested trade", Desc = "Fill Get, then press the button." })
	TradeTab:Button({
		Title = "Suggest best trade from inventory",
		Desc = "Finds what to Give (not favorite/equipped) to match Get without an L.",
		Callback = function()
			pcall(function()
				sugPanel:SetDesc(Trade.suggest())
			end)
		end,
	})
end
-- ================= END TRADE =================

local function buildUI()
	local FarmTab = Window:Tab({ Title = "Farm", Icon = "pickaxe" })
	local MiscTab = Window:Tab({ Title = "Misc", Icon = "sliders-horizontal" })
	local TrainTab = Window:Tab({ Title = "Training", Icon = "dumbbell" })
	local TradeTab = Window:Tab({ Title = "Trading", Icon = "repeat" })
	local TreasuresTab = Window:Tab({ Title = "Treasures", Icon = "gem" })
	local RelicsTab = Window:Tab({ Title = "Relics", Icon = "award" })
	local PlayerTab = Window:Tab({ Title = "LocalPlayer", Icon = "user" })
	local ConfigTab = Window:Tab({ Title = "Config", Icon = "save" })
	local DebugTab = Window:Tab({ Title = "Log", Icon = "bug" })

	local refreshers = {}

	local function onRefresh(fn)
		table.insert(refreshers, fn)
	end

	local function refreshUI()
		if Store.loading then
			return
		end
		Store.loading = true
		Store.showLoading(true, "Loading settings...")
		Store.notify("Config", "Loading settings, please wait...")
		task.spawn(function()
			for _, fn in ipairs(refreshers) do
				pcall(fn)
			end
			Store.loading = false
			Store.showLoading(false)
			Store.notify("Config", "Settings loaded")
		end)
	end

	local function track(get, set)
		local shown = get()
		onRefresh(function()
			local now = get()
			if now ~= shown then
				shown = now
				set(now)
			end
		end)
		return function()
			shown = get()
		end
	end

	local function slider(tab, title, min, max, get, apply)
		local mark
		local element = tab:Slider({
			Title = title,
			Step = 1,
			Value = {
				Min = min,
				Max = max,
				Default = get(),
			},
			Callback = function(Value)
				apply(Value)
				if mark then
					mark()
				end
				saveSettings()
			end,
		})
		mark = track(get, function(now)
			element:Set(now)
		end)
	end

	local function toggle(tab, title, desc, get, apply, persist)
		local mark
		local initial = get
		if type(get) == "function" then
			initial = get()
		end
		local element = tab:Toggle({
			Title = title,
			Desc = desc,
			Value = initial,
			Callback = function(Value)
				apply(Value)
				if mark then
					mark()
				end
				if persist ~= false then
					saveSettings()
				end
			end,
		})
		if type(get) == "function" then
			mark = track(get, function(now)
				element:Set(now)
			end)
		end
		return element
	end

	local function numberInput(title, desc, get, apply)
		local mark
		local element = FarmTab:Input({
			Title = title,
			Desc = desc,
			Value = tostring(get()),
			Callback = function(Value)
				local parsed = tonumber(Value) or parseNumber(tostring(Value))
				if parsed and parsed >= 0 then
					apply(parsed)
					if mark then
						mark()
					end
					saveSettings()
				end
			end,
		})
		mark = track(get, function(now)
			element:Set(tostring(now))
		end)
	end

	local function multiDropdown(tab, title, desc, options, selected, display, onChange)
		local labels, rawOf, labelOf = {}, {}, {}
		for _, raw in ipairs(options) do
			local label = display and display[raw] or raw
			table.insert(labels, label)
			rawOf[label] = raw
			labelOf[raw] = label
		end
		local function chosen()
			local list = {}
			for _, raw in ipairs(options) do
				if selected[raw] then
					table.insert(list, labelOf[raw])
				end
			end
			return list
		end
		local shown = table.concat(chosen(), "|")
		local element = tab:Dropdown({
			Title = title,
			Desc = desc,
			Values = labels,
			Value = chosen(),
			Multi = true,
			AllowNone = true,
			Callback = function(list)
				table.clear(selected)
				if type(list) == "table" then
					for _, label in ipairs(list) do
						local raw = rawOf[label]
						if raw then
							selected[raw] = true
						end
					end
				end
				shown = table.concat(chosen(), "|")
				saveSettings()
				if onChange then
					onChange()
				end
			end,
		})
		onRefresh(function()
			local now = chosen()
			if table.concat(now, "|") ~= shown then
				shown = table.concat(now, "|")
				element:Select(now)
			end
		end)
	end

	local function treasureNameOfKey(key)
		local items = type(TreasureData) == "table" and TreasureData.Items
		local alias = type(TreasureData) == "table" and TreasureData.KeyAliases
		local entry = type(items) == "table" and (items[key] or (alias and alias[key] and items[alias[key]]))
		return type(entry) == "table" and type(entry.DisplayName) == "string" and entry.DisplayName or tostring(key)
	end

	local function slotIssue(slot)
		local item = slot.Item
		if item then
			if isBlacklistedKey(item.Key) then
				return "Blacklisted Item"
			end
			local variant = item.Variant or "Normal"
			if variant:lower() ~= "normal" and blacklistMutations[variant] == true then
				return "Ignored " .. variant
			end
		elseif slot.Key ~= nil and isBlacklistedKey(slot.Key) then
			return "Blacklisted Item"
		end
		return nil
	end

	local function planRows(plan)
		local rows, byId = {}, {}
		local filled, total = 0, 0
		for _, slot in ipairs(plan and plan.Slots or {}) do
			local star = slot.StarLevel or 0
			local id = tostring(slot.Key) .. "|" .. star
			local row = byId[id]
			if not row then
				row = { name = treasureNameOfKey(slot.Key), star = star, need = 0, have = 0, notes = {}, noteSeen = {} }
				byId[id] = row
				table.insert(rows, row)
			end
			row.need += 1
			total += 1
			local issue = slotIssue(slot)
			if issue then
				if not row.noteSeen[issue] then
					row.noteSeen[issue] = true
					table.insert(row.notes, issue)
				end
			elseif slot.Item then
				row.have += 1
				filled += 1
			end
		end
		return rows, filled, total
	end

	local function addRows(lines, rows, indent)
		for _, row in ipairs(rows) do
			local line = indent .. row.name .. " " .. row.star .. " star: " .. row.have .. "/" .. row.need
			if row.notes and #row.notes > 0 then
				line = line .. " (" .. table.concat(row.notes, ", ") .. ")"
			end
			table.insert(lines, line)
		end
	end

	local function keepUpdated(panel, getText)
		task.spawn(function()
			while true do
				local ok, text = pcall(getText)
				if ok and type(text) == "string" then
					pcall(function()
						panel:SetDesc(text)
					end)
				end
				task.wait(3)
			end
		end)
	end

	local treasureLabels, labelToTreasure, baseOptions = {}, {}, { "Off" }
	for _, name in ipairs(TREASURE_LIST) do
		local label = name .. " (" .. fmtNum(TREASURE_BASE[name] or 0) .. "%)"
		treasureLabels[name] = label
		labelToTreasure[label] = name
		table.insert(baseOptions, label)
	end

	local rarityNames = {}
	local mergeRarities = {}
	for i = 1, #RARITY_LIST do
		local name = RARITY_LIST[i]
		table.insert(rarityNames, name)
		if name:lower() ~= "exclusive" then
			table.insert(mergeRarities, name)
		end
	end

	local mutationNames, mutationLabels = {}, {}
	local blacklistMutationNames = {}
	for i = #MUTATION_LIST, 1, -1 do
		local name = MUTATION_LIST[i]
		table.insert(mutationNames, name)
		if name:lower() ~= "normal" then
			table.insert(blacklistMutationNames, name)
		end
		local mult = MUTATION_MULTI[name]
		if type(mult) == "number" then
			mutationLabels[name] = name .. " (x" .. fmtNum(mult) .. " luck)"
		end
	end

	local relicLabels = {}
	for key, info in pairs(RELIC_ITEMS) do
		relicLabels[key] = info.name .. " (" .. info.rarity .. ", +" .. string.format("%.0f", info.cash * 100) .. "% cash)"
	end

	local function buildFarmTab()
		Ext.farmToggle = toggle(FarmTab, "Auto Farm", nil, false, function(Value)
			if Value then
				startAutoFarm()
			else
				stopAll()
			end
		end)

		toggle(FarmTab, "Skip Farm", nil, function()
			return CONFIG.FastFarm
		end, function(Value)
			CONFIG.FastFarm = Value
		end)

		toggle(FarmTab, "Early Stop", nil, function()
			return earlyStopEnabled
		end, function(Value)
			earlyStopEnabled = Value
		end)

		toggle(FarmTab, "Auto Index", nil, function()
			return autoIndexEnabled
		end, function(Value)
			autoIndexEnabled = Value
		end)

		numberInput(
			"Early Stop Min Luck",
			"A rock is not skipped if it has at least 1 treasure that is in the Whitelist, or has luck ≥ this value and matches Filter, New Index or Relic Required. 0 disables the luck limit.",
			function()
				return CONFIG.StopLuck
			end,
			function(parsed)
				CONFIG.StopLuck = parsed
			end
		)

		FarmTab:Section({ Title = "Collect Order" })

		local priorityDropdowns = {}
		local priorityBusy = false

		local markPriority = track(function()
			return table.concat(collectPriorityOrder, "|")
		end, function()
			priorityBusy = true
			for i, dropdown in ipairs(priorityDropdowns) do
				pcall(function()
					dropdown:Select(collectPriorityOrder[i])
				end)
			end
			priorityBusy = false
		end)

		for i = 1, #PRIORITY_OPTIONS do
			priorityDropdowns[i] = FarmTab:Dropdown({
				Title = "Priority " .. i,
				Values = PRIORITY_OPTIONS,
				Value = collectPriorityOrder[i],
				Callback = function(Value)
					if priorityBusy or type(Value) ~= "string" then
						return
					end
					local j = table.find(collectPriorityOrder, Value)
					if not j or j == i then
						return
					end
					collectPriorityOrder[j], collectPriorityOrder[i] = collectPriorityOrder[i], collectPriorityOrder[j]
					priorityBusy = true
					pcall(function()
						priorityDropdowns[j]:Select(collectPriorityOrder[j])
					end)
					priorityBusy = false
					markPriority()
					saveSettings()
				end,
			})
		end

		FarmTab:Section({ Title = "Filter" })

		local markMaxLiftStage
		local MaxLiftStageDropdown = FarmTab:Dropdown({
			Title = "Max Lift Stage",
			Desc = "Stop farming after this stage.",
			Values = getStageDropdownOptions(true),
			Value = farmUntilStageId and stageLabel(farmUntilStageId) or "Max",
			Callback = function(Value)
				if not Value or Value == "Max" then
					farmUntilStageId = nil
				else
					farmUntilStageId = tonumber(tostring(Value):match("(%d+)"))
				end
				if markMaxLiftStage then
					markMaxLiftStage()
				end
				saveSettings()
			end,
		})
		markMaxLiftStage = track(function()
			return farmUntilStageId and stageLabel(farmUntilStageId) or "Max"
		end, function(now)
			MaxLiftStageDropdown:Select(now)
		end)

		local markMaxStageSkip
		local MaxStageSkipDropdown = FarmTab:Dropdown({
			Title = "Max Stage Skip",
			Desc = "Skip Farm only runs up to this stage.",
			Values = getStageDropdownOptions(false),
			Value = stageLabel(CONFIG.MaxStageSkip),
			Callback = function(Value)
				local id = Value and tonumber(tostring(Value):match("(%d+)"))
				if id then
					CONFIG.MaxStageSkip = id
					if markMaxStageSkip then
						markMaxStageSkip()
					end
					saveSettings()
				end
			end,
		})
		markMaxStageSkip = track(function()
			return stageLabel(CONFIG.MaxStageSkip)
		end, function(now)
			MaxStageSkipDropdown:Select(now)
		end)

		local markMinRarity
		local MinRarityDropdown = FarmTab:Dropdown({
			Title = "Min Rarity",
			Desc = "Minimum rarity to collect.",
			Values = rarityNames,
			Value = CONFIG.MinRarity,
			Callback = function(Value)
				if Value and RARITY_ORDER[Value] then
					CONFIG.MinRarity = Value
					if markMinRarity then
						markMinRarity()
					end
					saveSettings()
				end
			end,
		})
		markMinRarity = track(function()
			return CONFIG.MinRarity
		end, function(now)
			MinRarityDropdown:Select(now)
		end)

		multiDropdown(
			FarmTab,
			"Whitelist Mutation",
			"At Min Rarity, only these mutations are collected. Empty to disable.",
			mutationNames,
			whitelistMutations,
			mutationLabels
		)

		multiDropdown(
			FarmTab,
			"Mutation Blacklist",
			"Farm Filter ignores treasures with these mutations. Does not affect Whitelist, New Index or Required items.",
			mutationNames,
			farmBlacklistMutations,
			mutationLabels
		)

		numberInput("Min Luck", "Minimum luck to collect. Supports K, M, B.", function()
			return CONFIG.MinLuck
		end, function(parsed)
			CONFIG.MinLuck = parsed
		end)

		local markMinBaseLuck
		local MinBaseLuckDropdown = FarmTab:Dropdown({
			Title = "Min Base Luck",
			Desc = "Minimum base luck, without mutation. Off to disable.",
			Values = baseOptions,
			Value = minBaseItem and treasureLabels[minBaseItem] or "Off",
			Callback = function(Value)
				local name = labelToTreasure[Value]
				minBaseItem = name
				CONFIG.MinBaseLuck = name and TREASURE_BASE[name] or 0
				if markMinBaseLuck then
					markMinBaseLuck()
				end
				saveSettings()
			end,
		})
		markMinBaseLuck = track(function()
			return minBaseItem and treasureLabels[minBaseItem] or "Off"
		end, function(now)
			MinBaseLuckDropdown:Select(now)
		end)

		multiDropdown(
			FarmTab,
			"Whitelist Treasures",
			"Always collected, ignoring filters. Empty to disable.",
			TREASURE_LIST,
			whitelistTreasures,
			treasureLabels
		)

		FarmTab:Section({ Title = "Biome" })

		Ext.biomeToggle = toggle(FarmTab, "Auto Use Machine", "Summons ready biomes when 1 minute or less is left.", false, function(Value)
			autoUseMachine = Value
			if Value then
				startBiomeMachineLoop()
			end
		end)

		local requirementsPanel = FarmTab:Paragraph({
			Title = "Biome Requirements",
			Desc = "No biome selected.",
		})

		multiDropdown(FarmTab, "Select Biome", "Biomes used by the options below.", BIOME_LIST, selectedBiomes)

		toggle(FarmTab, "Auto Collect Required Items", "Collects Normal treasures missing from the recipe.", function()
			return autoCollectRequired
		end, function(Value)
			autoCollectRequired = Value
		end)

		toggle(FarmTab, "Keep Biome Treasure Star", "Merge keeps only the amount the recipe needs.", function()
			return keepBiomeStar
		end, function(Value)
			keepBiomeStar = Value
		end)

		multiDropdown(
			FarmTab,
			"Treasure Blacklist",
			"Never used as machine ingredients.",
			TREASURE_LIST,
			blacklistTreasures,
			treasureLabels
		)

		multiDropdown(
			FarmTab,
			"Blacklist Mutation",
			"Machine always skips items with these mutations.",
			blacklistMutationNames,
			blacklistMutations,
			mutationLabels
		)

		toggle(FarmTab, "Auto Merge To Target Star", "Merges up to the star the recipe needs.", function()
			return autoMergeTarget
		end, function(Value)
			autoMergeTarget = Value
			if Value then
				startBiomeMergeLoop()
			end
		end)

		keepUpdated(requirementsPanel, function()
			local names = selectedBiomeList()
			if #names == 0 then
				return "No biome selected."
			end
			local lines = {}
			for _, biome in ipairs(names) do
				local _, _, plan = biomeState(biome)
				if not plan then
					table.insert(lines, biome .. ": no data")
				else
					local rows, filled, total = planRows(plan)
					table.insert(lines, biome .. " (" .. filled .. "/" .. total .. ")" .. ((plan.Ready and filled == total) and " Ready" or ""))
					addRows(lines, rows, "  ")
				end
			end
			return table.concat(lines, "\n")
		end)
	end

	local function buildTreasuresTab()
		local markHold
		local holdSlider = TreasuresTab:Slider({
			Title = "Hold item",
			Desc = "Keeps this many 0★ treasures from merging.",
			Step = 1,
			Value = { Min = 1, Max = 10, Default = math.clamp(holdSaveAmount, 1, 10) },
			Callback = function(Value)
				holdSaveAmount = math.clamp(math.floor(Value), 1, 10)
				if markHold then
					markHold()
				end
				saveSettings()
			end,
		})
		markHold = track(function()
			return holdSaveAmount
		end, function(now)
			holdSlider:Set(math.clamp(now, 1, 10))
		end)

		local holdOptions = { "Ultimates" }
		for _, name in ipairs(TREASURE_LIST) do
			table.insert(holdOptions, name)
		end
		multiDropdown(
			TreasuresTab,
			"Hold Whitelist",
			"Ultimates = every treasure with Ultimate rarity. Only 0★ items are held.",
			holdOptions,
			holdWhitelist,
			treasureLabels
		)
	end

	local function buildMiscTab()
		toggle(MiscTab, "Invisible", nil, function()
			return invisibleOn
		end, setInvisible)

		toggle(MiscTab, "Hide Stones", nil, function()
			return hideStonesOn
		end, function(Value)
			hideStonesOn = Value
			setHideStones(Value)
		end)

		if Store.loaderSource() then
			toggle(MiscTab, "Auto Rejoin", nil, function()
				return Ext.autoRejoin
			end, function(Value)
				Ext.autoRejoin = Value
			end)

			toggle(MiscTab, "Auto Execute", nil, function()
				return Ext.autoExec
			end, Ext.setAutoExec)
		end

		toggle(MiscTab, "Instant Prompt", nil, function()
			return Ext.instantPrompt
		end, Ext.setInstantPrompt)

		toggle(MiscTab, "Anti AFK", nil, function()
			return Ext.antiAfk
		end, Ext.setAntiAfk)

		toggle(TrainTab, "Auto Boost Train", nil, function()
			return Ext.autoBoost
		end, Ext.setAutoBoost)

		toggle(TrainTab, "Auto Click Train", nil, function()
			return Ext.autoClick
		end, Ext.setAutoClick)

		Ext.blackToggle = toggle(MiscTab, "Black Screen", "Tap the screen 3 times to turn off.", false, Ext.setBlack)
	end

	local function buildTreasuresTab()
		toggle(TreasuresTab, "Auto Merge Treasures", nil, function()
			return autoFuseEnabled
		end, function(Value)
			autoFuseEnabled = Value
			if Value then
				startFuseLoop()
			end
		end)

		toggle(TreasuresTab, "Auto Place Best Luck", nil, function()
			return autoPlaceEnabled
		end, function(Value)
			autoPlaceEnabled = Value
			if Value then
				startPlaceLoop()
			end
		end)

		TreasuresTab:Section({ Title = "Filter" })

		multiDropdown(
			TreasuresTab,
			"Whitelist Rarity",
			"Only these rarities are merged. Empty for all except Exclusive.",
			mergeRarities,
			whitelistRarity
		)

		local markStar
		local starSlider = TreasuresTab:Slider({
			Title = "Max Star Fuse",
			Desc = "Merges only treasures below this star.",
			Step = 1,
			Value = {
				Min = 1,
				Max = 5,
				Default = maxStarFuse,
			},
			Callback = function(Value)
				maxStarFuse = Value
				if markStar then
					markStar()
				end
				saveSettings()
			end,
		})

		markStar = track(function()
			return maxStarFuse
		end, function(now)
			starSlider:Set(now)
		end)
	end

	local function buildRelicsTab()
		multiDropdown(
			RelicsTab,
			"Whitelist Relics",
			"Only these relics are used, strongest first. Empty for all.",
			RELIC_ORDER,
			whitelistRelics,
			relicLabels
		)

		local relicPanel = RelicsTab:Paragraph({
			Title = "Relic Requirements",
			Desc = "Loading...",
		})

		toggle(
			RelicsTab,
			"Auto Collect Items for Relics",
			"Only works while Auto Farm is on. Collects Normal treasures missing for wanted relics.",
			function()
				return autoCollectRelics
			end,
			function(Value)
				autoCollectRelics = Value
			end
		)

		toggle(
			RelicsTab,
			"Auto Merge To Target Star",
			"Merges up to the star the wanted relic recipes need.",
			function()
				return autoMergeRelic
			end,
			function(Value)
				autoMergeRelic = Value
				if Value then
					startRelicMergeLoop()
				end
			end
		)

		toggle(RelicsTab, "Auto Use Machine", "Crafts the strongest wanted relic whose recipe is ready.", function()
			return autoUseRelicMachine
		end, function(Value)
			autoUseRelicMachine = Value
			if Value then
				startRelicMachineLoop()
			end
		end)

		keepUpdated(relicPanel, function()
			local _, _, list = relicRecipes()
			if not list then
				return "No data."
			end
			local lines = {}
			for _, r in ipairs(list) do
				local mark = relicWanted(r.key) and "* " or "  "
				local state = r.busy and " crafting" or ""
				table.insert(lines, mark .. r.info.name .. " +" .. string.format("%.0f", r.info.cash * 100) .. "% cash" .. state)
				addRows(lines, (planRows(r.plan)), "    ")
			end
			if #lines == 0 then
				return "No recipes."
			end
			return table.concat(lines, "\n")
		end)
	end

	local function buildPlayerTab()
		slider(PlayerTab, "WalkSpeed", 16, 100, function()
			return Ext.walkSpeed
		end, Ext.setWalkSpeed)

		toggle(PlayerTab, "Auto WalkSpeed", "Keeps WalkSpeed at the slider value.", function()
			return Ext.autoWalk
		end, Ext.setAutoWalk)

		slider(PlayerTab, "JumpPower", 100, 200, function()
			return Ext.jumpPower
		end, Ext.setJumpPower)

		toggle(PlayerTab, "Auto JumpPower", "Keeps JumpPower at the slider value.", function()
			return Ext.autoJump
		end, Ext.setAutoJump)

		toggle(PlayerTab, "Infinity Jump", nil, function()
			return Ext.infJump
		end, Ext.setInfJump)
	end

	local function buildConfigTab()
		local function notify(content)
			pcall(function()
				WindUI:Notify({ Title = "Config", Content = content, Duration = 3 })
			end)
		end

		local configDropdown
		local pendingName = Store.name

		local function refreshConfigList()
			local was = Store.loading
			Store.loading = true
			pcall(function()
				configDropdown:Refresh(Store.list())
				configDropdown:Select(Store.name)
			end)
			Store.loading = was
		end

		local function applyConfig(name)
			Store.name = name
			Store.writeMeta()
			if loadSettings(name) then
				refreshUI()
				notify("Loaded " .. name)
			else
				notify("Config not found: " .. name)
			end
		end

		configDropdown = ConfigTab:Dropdown({
			Title = "Select Config",
			Values = Store.list(),
			Value = Store.name,
			Callback = function(Value)
				if Store.loading or type(Value) ~= "string" or Value == Store.name then
					return
				end
				applyConfig(Value)
			end,
		})

		ConfigTab:Input({
			Title = "Config Name",
			Value = Store.name,
			Callback = function(Value)
				pendingName = tostring(Value)
			end,
		})

		ConfigTab:Button({
			Title = "Create New Config",
			Desc = "Saves the current settings under Config Name.",
			Callback = function()
				local name = Store.cleanName(pendingName)
				if not name then
					notify("Invalid name")
					return
				end
				if table.find(Store.list(), name) then
					notify("Config already exists: " .. name)
					return
				end
				Store.name = name
				writeConfig(name)
				Store.writeMeta()
				refreshConfigList()
				notify("Created " .. name)
			end,
		})

		ConfigTab:Button({
			Title = "Edit Config",
			Desc = "Overwrites the selected config with the current settings.",
			Callback = function()
				writeConfig(Store.name)
				notify("Saved " .. Store.name)
			end,
		})

		ConfigTab:Button({
			Title = "Load Config",
			Desc = "Reloads the selected config from file.",
			Callback = function()
				applyConfig(Store.name)
			end,
		})

		ConfigTab:Button({
			Title = "Delete Config",
			Desc = "Deletes the selected config. The default config cannot be deleted.",
			Callback = function()
				if Store.name == Store.default then
					notify("The default config cannot be deleted")
					return
				end
				local deleted = Store.name
				pcall(delfile, Store.path(deleted))
				Store.name = Store.default
				applyConfig(Store.default)
				refreshConfigList()
				notify("Deleted " .. deleted)
			end,
		})

		ConfigTab:Toggle({
			Title = "Auto Save Config",
			Desc = "Saves the selected config on every change.",
			Value = Store.autoSave,
			Callback = function(Value)
				Store.autoSave = Value
				Store.writeMeta()
				saveSettings()
			end,
		})

		ConfigTab:Toggle({
			Title = "Auto Load Config",
			Desc = "Loads the selected config when the script starts.",
			Value = Store.autoLoad,
			Callback = function(Value)
				Store.autoLoad = Value
				Store.writeMeta()
			end,
		})
	end

	buildTreasuresTab()
	buildFarmTab()
	buildMiscTab()
	buildTreasuresTab()
	buildRelicsTab()
	buildPlayerTab()
	buildConfigTab()
	Trade.build(TradeTab)

	toggle(DebugTab, "Item collect log", nil, function()
		return DBG.collectLogOn
	end, function(Value)
		DBG.collectLogOn = Value
		DBG.updateDebugPanel()
	end)

	toggle(DebugTab, "Stage log", nil, function()
		return DBG.stageLogOn
	end, function(Value)
		DBG.stageLogOn = Value
		DBG.updateDebugPanel()
	end)

	toggle(DebugTab, "Database log", "Shows the database panel. Recording needs this on or Database always log.", function()
		return DBG.dbOn
	end, function(Value)
		DBG.dbOn = Value
		DBG.updateDatabasePanel()
	end)

	toggle(DebugTab, "Database always log", "Records items even when the Database log is off.", function()
		return DBG.dbAlways
	end, function(Value)
		DBG.dbAlways = Value
	end)

	multiDropdown(
		DebugTab,
		"Whitelist Item Database Logs",
		"Database shows only these items. Empty to show every logged item.",
		TREASURE_LIST,
		DBG.dbItemWhitelist,
		treasureLabels,
		DBG.refreshDatabase
	)

	multiDropdown(
		DebugTab,
		"Whitelist Mutation Database Logs",
		"Database shows only these mutations. Empty to show all mutations.",
		mutationNames,
		DBG.dbMutWhitelist,
		mutationLabels,
		DBG.refreshDatabase
	)

	DebugTab:Button({
		Title = "Clear log",
		Callback = function()
			DBG.clearDebugRows()
		end,
	})

	DebugTab:Button({
		Title = "Clear database",
		Callback = function()
			DBG.clearDatabase()
		end,
	})
end

Store.loading = true
Store.showLoading(true, "Loading settings...")
Store.notify("Unnamed Hub", "Loading settings, please wait...")
buildUI()
DBG.updateDebugPanel()
DBG.updateDatabasePanel()

setInvisible(invisibleOn)
setHideStones(hideStonesOn)
Ext.sync()
Ext.restore()
Store.loading = false
Store.showLoading(false)
Store.notify("Unnamed Hub", "Settings loaded")
if autoFuseEnabled then
	startFuseLoop()
end
if autoPlaceEnabled then
	startPlaceLoop()
end
if autoUseRelicMachine then
	startRelicMachineLoop()
end
if autoMergeTarget then
	startBiomeMergeLoop()
end
if autoMergeRelic then
	startRelicMergeLoop()
end

