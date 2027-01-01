if Engine.GetCurrentMap() ~= "core_frontend" then
	return
end

local PRIVACY_VAR = "party_privacyStatus"

-- Writes the same profile var as the stock dropdown under Social; native_party.cpp follows it
local function createPrivacySetting(controller)
	local id = "BoiiiLobbySettings_privacy"
	local title = Engine.Localize("MPUI_LOBBY_PRIVACY")
	local desc = "Who can join your lobby and the matches you host. This is the same setting as under Social, and you can also change it in the pause menu."

	DataSources[id] = DataSourceHelpers.ListSetup(id, function()
		local current = tonumber(Engine.ProfileValueAsString(controller, PRIVACY_VAR))
		local levels = {}
		for _, level in ipairs({
			{Enum.PartyPrivacy.PARTY_PRIVACY_OPEN, "MENU_PARTY_PRIVACY_OPEN"},
			{Enum.PartyPrivacy.PARTY_PRIVACY_FRIENDS_ONLY, "MENU_PARTY_PRIVACY_FRIENDS_ONLY"},
			{Enum.PartyPrivacy.PARTY_PRIVACY_INVITE_ONLY, "MENU_PARTY_PRIVACY_INVITE_ONLY"},
			{Enum.PartyPrivacy.PARTY_PRIVACY_CLOSED, "MENU_PARTY_PRIVACY_CLOSED"},
		}) do
			table.insert(levels, {
				models = {text = level[2]},
				properties = {
					title = title,
					desc = desc,
					value = level[1],
					selectIndex = level[1] == current,
					loopEdges = false,
					action = function(self, element, controller)
						UpdateInfoModels(element)
						if tonumber(Engine.ProfileValueAsString(controller, PRIVACY_VAR)) ~= element.value then
							Engine.SetProfileVar(controller, PRIVACY_VAR, element.value)
							Engine.Exec(controller, "updategamerprofile")
						end
					end
				}
			})
		end
		levels[1].properties.first = true
		levels[#levels].properties.last = true
		return levels
	end)

	return {models = {name = title, desc = desc, optionsDatasource = id}}
end

DataSources.BoiiiLobbySettings = DataSourceHelpers.ListSetup("BoiiiLobbySettings", function(controller)
	local optionsTable = {}

	local updateDvar = function(f1_arg0, f1_arg1, f1_arg2, dvarName, f1_arg4)
		UpdateInfoModels(f1_arg1)
		if Engine.DvarInt(nil, dvarName) == f1_arg1.value then
			return
		end
		Engine.SetDvar(dvarName, f1_arg1.value)
	end

	table.insert(optionsTable, createPrivacySetting(controller))

	local sessionMode = Engine.CurrentSessionMode()
	if sessionMode == Enum.eModes.MODE_ZOMBIES or sessionMode == Enum.eModes.MODE_CAMPAIGN then
		-- 0 means "use the live lobby count", which has no meaning without a lobby; show it as 1.
		if Engine.DvarInt(nil, "lobby_min_players") == 0 then
			Engine.SetDvar("lobby_min_players", 1)
		end

		local minPlayerOptions = {}
		for count = 1, 4 do
			table.insert(minPlayerOptions, {
				option = tostring(count),
				value = count,
				default = count == 1
			})
		end

		table.insert(optionsTable,
			CoD.OptionsUtility.CreateDvarSettings(controller, "Players To Start",
				"The match waits for this many players to join before it starts. Set it above 1 only if friends are joining.",
				"BoiiiLobbySettings_min_players", "lobby_min_players", minPlayerOptions, nil, updateDvar))
	end

	return optionsTable
end)

LUI.createMenu.BoiiiLobbySettingsMenu = function(controller)
	local self = CoD.Menu.NewForUIEditor("BoiiiLobbySettingsMenu")
	if PreLoadFunc then
		PreLoadFunc(self, controller)
	end
	self.soundSet = "ChooseDecal"
	self:setOwner(controller)
	self:setLeftRight(true, true, 0, 0)
	self:setTopBottom(true, true, 0, 0)
	self:playSound("menu_open", controller)
	self.buttonModel = Engine.CreateModel(Engine.GetModelForController(controller), "BoiiiLobbySettingsMenu.buttonPrompts")
	self.anyChildUsesUpdateState = true

	local GameSettingsBackground = CoD.GameSettings_Background.new(self, controller)
	GameSettingsBackground:setLeftRight(true, true, 0, 0)
	GameSettingsBackground:setTopBottom(true, true, 0, 0)
	GameSettingsBackground.MenuFrame.titleLabel:setText(Engine.Localize("MATCH SETTINGS"))
	GameSettingsBackground.MenuFrame.cac3dTitleIntermediary0.FE3dTitleContainer0.MenuTitle.TextBox1.Label0:setText(
	Engine.Localize("MATCH SETTINGS"))
	GameSettingsBackground.GameSettingsSelectedItemInfo.GameModeInfo:setAlpha(0)
	GameSettingsBackground.GameSettingsSelectedItemInfo.GameModeName:setAlpha(0)
	self:addElement(GameSettingsBackground)
	self.GameSettingsBackground = GameSettingsBackground

	local Options = CoD.Competitive_SettingsList.new(self, controller)
	Options:setLeftRight(true, false, 26, 741)
	Options:setTopBottom(true, false, 135, 720)
	Options.Title.DescTitle:setText(Engine.Localize("Match"))
	Options.ButtonList:setVerticalCount(6)
	Options.ButtonList:setDataSource("BoiiiLobbySettings")
	self:addElement(Options)
	self.Options = Options

	self:AddButtonCallbackFunction(self, controller, Enum.LUIButton.LUI_KEY_XBB_PSCIRCLE, nil,
		function(element, menu, controller, model)
			GoBack(self, controller)
			SetPerControllerTableProperty(controller, "disableGameSettingsOptions", nil)
			return true
		end, function(element, menu, controller)
			CoD.Menu.SetButtonLabel(menu, Enum.LUIButton.LUI_KEY_XBB_PSCIRCLE, "MENU_BACK")
			return true
		end, false)

	GameSettingsBackground.MenuFrame:setModel(self.buttonModel, controller)
	Options.id = "Options"

	self:processEvent({
		name = "menu_loaded",
		controller = controller
	})
	self:processEvent({
		name = "update_state",
		menu = self
	})
	-- No restoreState: it would put back an old slider position and write that level again
	self.Options:processEvent({
		name = "gain_focus",
		controller = controller
	})

	LUI.OverrideFunction_CallOriginalSecond(self, "close", function(element)
		element.GameSettingsBackground:close()
		element.Options:close()
		Engine.UnsubscribeAndFreeModel(Engine.GetModel(Engine.GetModelForController(controller),
			"BoiiiLobbySettingsMenu.buttonPrompts"))
	end)

	if PostLoadFunc then
		PostLoadFunc(self, controller)
	end

	return self
end
