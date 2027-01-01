local PRIVACY_OVERLAY = "BoiiiLobbyPrivacy"

local privacyLevels = {
	{value = Enum.PartyPrivacy.PARTY_PRIVACY_OPEN, name = "MENU_PARTY_PRIVACY_OPEN"},
	{value = Enum.PartyPrivacy.PARTY_PRIVACY_FRIENDS_ONLY, name = "MENU_PARTY_PRIVACY_FRIENDS_ONLY"},
	{value = Enum.PartyPrivacy.PARTY_PRIVACY_INVITE_ONLY, name = "MENU_PARTY_PRIVACY_INVITE_ONLY"},
	{value = Enum.PartyPrivacy.PARTY_PRIVACY_CLOSED, name = "MENU_PARTY_PRIVACY_CLOSED"}
}

local function getPrivacyText()
	local title = Engine.Localize("MPUI_LOBBY_PRIVACY_CAPS")
	local current = game.getLobbyPrivacy()
	for _, level in ipairs(privacyLevels) do
		if level.value == current then
			return title .. ": " .. LocalizeToUpperString(level.name)
		end
	end
	return title
end

CoD.OverlayUtility.AddSystemOverlay(PRIVACY_OVERLAY, {
	menuName = "SystemOverlay_Full",
	categoryType = CoD.OverlayUtility.OverlayTypes.Settings,
	title = Engine.Localize("MPUI_LOBBY_PRIVACY_CAPS"),
	description = "Who can join your lobby and the matches you host. Players who are already in stay.",
	listDatasource = function(textModel)
		DataSources[PRIVACY_OVERLAY] = DataSourceHelpers.ListSetup(PRIVACY_OVERLAY, function(controller)
			local current = game.getLobbyPrivacy()
			local options = {}
			for _, level in ipairs(privacyLevels) do
				table.insert(options, {
					models = {displayText = LocalizeToUpperString(level.name)},
					properties = {
						action = function(element, event, controller, param, menu)
							game.setLobbyPrivacy(level.value)
							if textModel then
								Engine.SetModelValue(textModel, getPrivacyText())
							end
							GoBack(menu, controller)
						end,
						selectIndex = level.value == current
					}
				})
			end
			return options
		end, true, nil)
		return PRIVACY_OVERLAY
	end,
	[CoD.OverlayUtility.GoBackPropertyName] = CoD.OverlayUtility.DefaultGoBack
})

local function insertLobbyPrivacy(options, index)
	-- An older boiii.exe lacks this, and an error here would take the whole pause menu with it
	if not game.getLobbyPrivacy then
		return
	end

	table.insert(options, index or #options + 1, {models = {
		displayText = getPrivacyText(),
		action = function(self, element, controller, param, menu)
			CoD.OverlayUtility.CreateOverlay(controller, menu, PRIVACY_OVERLAY, element:getModel(controller, "displayText"))
		end
	}})
end

DataSources.StartMenuGameOptions = ListHelper_SetupDataSource("StartMenuGameOptions", function (controller)
	local options = {}
	local isLobbyHost = Dvar.cl_isLobbyHost:get()
	if Engine.IsDemoPlaying() then
		if not IsDemoRestrictedBasicMode() then
			table.insert(options, {models = {displayText = Engine.ToUpper(Engine.Localize("MENU_UPLOAD_CLIP", Engine.GetDemoSegmentCount())), action = StartMenuUploadClip, disabledFunction = IsUploadClipButtonDisabled}, properties = {hideHelpItemLabel = true}})
		end
		if Engine.IsDemoHighlightReelMode() then
			table.insert(options, {models = {displayText = Engine.ToUpper(Engine.Localize("MENU_DEMO_CUSTOMIZE_HIGHLIGHT_REEL")), action = StartMenuOpenCustomizeHighlightReel, disabledFunction = IsCustomizeHighlightReelButtonDisabled}})
		end
		table.insert(options, {models = {displayText = Engine.ToUpper(Engine.ToUpper(Engine.Localize("MENU_JUMP_TO_START"))), action = StartMenuJumpToStart, disabledFunction = IsJumpToStartButtonDisabled}, properties = {hideHelpItemLabel = true}})
		local endDemoButtonText = nil
		if Engine.IsDemoClipPlaying() then
			endDemoButtonText = Engine.ToUpper(Engine.Localize("MENU_END_CLIP"))
		else
			endDemoButtonText = Engine.ToUpper(Engine.Localize("MENU_END_FILM"))
		end
		table.insert(options, {models = {displayText = Engine.ToUpper(endDemoButtonText), action = StartMenuEndDemo}})
	elseif CoD.isCampaign then
		table.insert(options, {models = {displayText = "MENU_RESUMEGAME_CAPS", action = StartMenuGoBack_ListElement}})
		local inTrainingSim = CoD.SafeGetModelValue(Engine.GetModelForController(controller), "safehouse.inTrainingSim")
		if not inTrainingSim then
			inTrainingSim = 0
		end
		if isLobbyHost then
			if not CoD.isSafehouse and controller == Engine.GetPrimaryController() then
				table.insert(options, {models = {displayText = "MENU_RESTART_MISSION_CAPS", action = RestartMission}})
				if LUI.DEV ~= nil then
					table.insert(options, {models = {displayText = "MENU_RESTART_CHECKPOINT_CAPS", action = RestartFromCheckpoint}})
				end
			end
			if controller == Engine.GetPrimaryController() then
				table.insert(options, {models = {displayText = "MENU_CHANGE_DIFFICULTY_CAPS", action = OpenDifficultySelect}})
			end
			if controller == Engine.GetPrimaryController() and not (CoD.isSafehouse and inTrainingSim == 1) then
				insertLobbyPrivacy(options)
			end
			if CoD.isSafehouse and inTrainingSim == 1 then
				table.insert(options, {models = {displayText = "MENU_END_TRAINING_SIM", action = EndTrainingSim}})
			elseif controller == Engine.GetPrimaryController() then
				if Engine.DvarBool(0, "ui_blocksaves") then
					table.insert(options, {models = {displayText = "MENU_EXIT_CAPS", action = SaveAndQuitGame}})
				else
					table.insert(options, {models = {displayText = "MENU_SAVE_AND_QUIT_CAPS", action = SaveAndQuitGame}})
				end
			end
		elseif CoD.isSafehouse and inTrainingSim == 1 then
			table.insert(options, {models = {displayText = "MENU_END_TRAINING_SIM", action = EndTrainingSim}})
		else
			table.insert(options, {models = {displayText = "MENU_LEAVE_PARTY_AND_EXIT_CAPS", action = QuitGame}})
		end
	elseif CoD.isMultiplayer then
		if Engine.Team(controller, "name") ~= "TEAM_SPECTATOR" and Engine.GetGametypeSetting("disableClassSelection") ~= 1 then
			table.insert(options, {models = {displayText = "MPUI_CHOOSE_CLASS_BUTTON_CAPS", action = ChooseClass}})
		end
		if not Engine.IsVisibilityBitSet(controller, Enum.UIVisibilityBit.BIT_ROUND_END_KILLCAM) and not Engine.IsVisibilityBitSet(controller, Enum.UIVisibilityBit.BIT_FINAL_KILLCAM) and CoD.IsTeamChangeAllowed() then
			table.insert(options, {models = {displayText = "MPUI_CHANGE_TEAM_BUTTON_CAPS", action = ChooseTeam}})
		end
		if controller == 0 then
			if isLobbyHost then
				insertLobbyPrivacy(options)
			end
			local endGameText = "MENU_QUIT_GAME_CAPS"
			if isLobbyHost then
				endGameText = "MENU_END_GAME_CAPS"
			end
			table.insert(options, {models = {displayText = endGameText, action = QuitGame_MP}})
		end
	elseif CoD.isZombie then
		table.insert(options, {models = {displayText = "MENU_RESUMEGAME_CAPS", action = StartMenuGoBack_ListElement}})
		if isLobbyHost and (not Engine.SessionModeIsMode(CoD.SESSIONMODE_SYSTEMLINK) or Engine.SessionModeIsMode(CoD.SESSIONMODE_OFFLINE)) then
			table.insert(options, {models = {displayText = "MENU_RESTART_LEVEL_CAPS", action = RestartGame}})
		end
		if isLobbyHost then
			insertLobbyPrivacy(options)
			table.insert(options, {models = {displayText = "MENU_END_GAME_CAPS", action = QuitGame_MP}})
		else
			table.insert(options, {models = {displayText = "MENU_QUIT_GAME_CAPS", action = QuitGame_MP}})
		end
	end
	table.insert(options, {models = {displayText = "QUIT TO DESKTOP", action = OpenPCQuit}})
	return options
end, true)

-- AAE's zombies pause menu builds its own list instead of StartMenuGameOptions; slot the button in above END GAME
local listHelperPrepare = CoD.BoiiiListHelperPrepare or ListHelper_Prepare
CoD.BoiiiListHelperPrepare = listHelperPrepare
ListHelper_Prepare = function(list, controller, name, listFunc, ...)
	if name == "StartMenuGameOptionsELMG" and Dvar.cl_isLobbyHost:get() then
		local buildOptions = listFunc
		listFunc = function(...)
			local options = buildOptions(...)
			local endGameIndex = nil
			for index, option in ipairs(options) do
				if option.models and option.models.action == QuitGame_MP then
					endGameIndex = index
					break
				end
			end
			insertLobbyPrivacy(options, endGameIndex)
			return options
		end
	end
	return listHelperPrepare(list, controller, name, listFunc, ...)
end
