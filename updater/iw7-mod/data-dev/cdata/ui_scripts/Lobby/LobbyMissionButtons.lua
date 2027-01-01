function CONDITIONS.IsMatchSimToolEnabled(self)
	return false
end

-- Party members only follow, everything here is their leader's to set up
local function is_member()
	return Lobby.IsInPrivateParty() and not Lobby.IsPrivatePartyHost()
end

local function lock_for_members(self, button, controller_index)
	local function update()
		button:SetButtonDisabled(is_member())
	end

	self:SubscribeToModel(LUI.DataSourceInGlobalModel.new("frontEnd.lobby.areWeGameHost"):GetModel(controller_index), update)
	self:SubscribeToModel(DataSources.frontEnd.lobby.memberCount:GetModel(controller_index), update)
	update()
end

local set_matchmaking_dvars = function()
	Engine.Exec("online_matchmaking_dedi_required 0")
	Engine.Exec("online_matchmaking_disband_on_update_failure 1")
	Engine.Exec("online_matchmaking_no_dedi_search 1")
	Engine.Exec("online_matchmaking_use_pruning 0")
	Engine.Exec("online_matchmaking_start_when_dw_is_ready 1")
	Engine.Exec("online_matchmaking_turn_on_broken_beta 0")
	Engine.Exec("online_matchmaking_allow_lobby_merging 0")
	Engine.Exec("online_matchmaking_updatehostdocs_check 0")
	Engine.Exec("online_matchmaking_do_not_use_dlc_mming 1")
	Engine.Exec("online_acquire_ds_during_intermission 0")
	Engine.Exec("pt_maxSearchTier 0")
	Engine.Exec("pt_searchConnectAttempts 0")
	Engine.Exec("mming_minplayers_to_lobby 1")
	Engine.Exec("scr_default_maxagents 24")
	Engine.Exec("pt_migrateBeforeAdvertise 0")
	Engine.Exec("party_minplayers 1")
end

local MatchSimulator = {}
MatchSimulator.ShowGameOverScreen = function()
	SyncCombatTrainingMatchRules()
	Engine.Exec("party_minplayers 1")
	LUI.UIRoot.BlockButtonInput(Engine.GetLuiRoot(), false, "TransitionToGame")
	Engine.Exec("xpartygo")
end

local LobbyMissionButtons = function(menu, controller)
	local self = LUI.UIVerticalNavigator.new()
	self:SetAnchorsAndPosition(0, 1, 0, 1, 0, 600 * _1080p, 0, 643 * _1080p)
	self.id = "LobbyMissionButtons"

	local controller_index = controller and controller.controllerIndex
	if not controller_index and not Engine.InFrontend() then
		controller_index = self:getRootController()
	end
	assert(controller_index)

	local LobbyMissionVerticalLayout = MenuBuilder.BuildRegisteredType("LobbyMissionVerticalLayout", {
		controllerIndex = controller_index,
	})
	LobbyMissionVerticalLayout.id = "LobbyMissionVerticalLayout"
	LobbyMissionVerticalLayout:SetAnchorsAndPosition(0, 1, 0, 1, 0, _1080p * 600, 0, _1080p * 564)
	self:addElement(LobbyMissionVerticalLayout)
	self.LobbyMissionVerticalLayout = LobbyMissionVerticalLayout

	local StartButton = MenuBuilder.BuildRegisteredType("GenericButton", {
		controllerIndex = controller_index,
	})
	StartButton.id = "StartButton"
	StartButton.Text:setText(ToUpperCase(Engine.Localize("MENU_START_MATCH")), 0)
	StartButton.buttonDescription = Engine.Localize("MENU_START_MATCH")
	StartButton:SetAnchorsAndPosition(0, 1, 0, 1, 0, _1080p * 500, _1080p * 40, _1080p * 70)
	LUI.UIElement.addElementBefore(StartButton, LobbyMissionVerticalLayout:getChildById("CAC"))
	LobbyMissionVerticalLayout.StartButton = StartButton
	StartButton:addEventHandler("button_action", function(f14_arg0, f14_arg1)
		LUI.UIRoot.BlockButtonInput(Engine.GetLuiRoot(), false, "TransitionToGame")
		SyncCombatTrainingMatchRules()
		Engine.Exec("party_minplayers 1")
		Engine.Exec("xpartygo")
	end)

	local GameSetupButton = MenuBuilder.BuildRegisteredType("GenericButton", {
		controllerIndex = controller_index,
	})
	GameSetupButton.id = "GameSetupButton"
	GameSetupButton.Text:setText(ToUpperCase(Engine.Localize("LUA_MENU_GAME_SETUP_CAPS")), 0)
	GameSetupButton.buttonDescription = Engine.Localize("LUA_MENU_DESC_GAME_SETUP")
	GameSetupButton:SetAnchorsAndPosition(0, 1, 0, 1, 0, _1080p * 500, _1080p * 40, _1080p * 70)
	LUI.UIElement.addElementBefore(GameSetupButton, LobbyMissionVerticalLayout:getChildById("CAC"))
	LobbyMissionVerticalLayout.GameSetupButton = GameSetupButton
	GameSetupButton:addEventHandler("button_action", function(f14_arg0, f14_arg1)
		LUI.FlowManager.RequestAddMenu("CombatTrainingGameSetup", true, f14_arg1.controller, false, {
			isSoloMode = false,
		})
	end)

	lock_for_members(self, StartButton, controller_index)
	lock_for_members(self, GameSetupButton, controller_index)

	if is_member() then
		-- The status line counts missing players with it
		Engine.Exec("party_minplayers 1")
	else
		set_matchmaking_dvars()
		SyncCombatTrainingMatchRules()

		if not CombatTrainingVoteRequested then
			CombatTrainingVoteRequested = true
			Engine.Exec("xpartystartvote 15")
		end
	end

	local CRMMain = MenuBuilder.BuildRegisteredType("CRMMain", {
		controllerIndex = controller_index,
	})
	CRMMain.id = "CRMMain"
	CRMMain:SetAnchorsAndPosition(0, 1, 0, 1, _1080p * 6, _1080p * 317, _1080p * 529, _1080p * 723)
	self:addElement(CRMMain)
	self.CRMMain = CRMMain

	if CONDITIONS.AreContractsEnabled(self) then
		ACTIONS.AnimateSequenceByElement(self, {
			elementName = "CRMMain",
			sequenceName = "Minimize",
			elementPath = "CRMMain",
		})
	end

	return self
end

MenuBuilder.m_types["LobbyMissionButtons"] = LobbyMissionButtons

-- The stock question only names the lobby, but a member leaves the party with it
local LeaveMissionLobby_original = MenuBuilder.m_types["LeaveMissionLobby"]
MenuBuilder.m_types["LeaveMissionLobby"] = function(menu, options)
	if not is_member() then
		return LeaveMissionLobby_original(menu, options)
	end

	local popup = MenuBuilder.BuildRegisteredType("PopupYesNo", {
		title = Engine.Localize("MENU_NOTICE"),
		message = Engine.Localize("XBOXLIVE_LEAVEPARTYANDLOBBY"),
		yesAction = function()
			Lobby.LeavePublicLobby()
			LUI.FlowManager.RequestLeaveMenu(options.LobbyMission, true, true)
		end,
		noAction = function() end,
	})
	popup.id = "LeaveMissionLobby"
	return popup
end
