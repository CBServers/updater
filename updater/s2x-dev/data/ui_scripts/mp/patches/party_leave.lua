-- The stock menu ends the player's party whenever they leave a match. Here a member who leaves their leader behind
-- is told so first, and a leader who leaves a server can take the party along.

local function is_in_party_with_others()
	return Engine.GetOnlineGame() and Lobby.IsInPrivateParty() and not Lobby.IsAloneInPrivateParty()
end

local function is_on_server()
	return Lobby.GetDedicatedPartyMaxPlayers and Lobby.GetDedicatedPartyMaxPlayers() > 0 and
		not Engine.GetDvarBool( "1080" )
end

-- The same commands as the stock menu. The game takes the members along when a leader leaves and keeps the party.
local function leave_match( element, keep_party )
	Engine.SetDvarString( "1504", Engine.GetPartyMapName() )
	Engine.SetDvarString( "3356", GetGameModeName() )
	Engine.SetDvarString( "ui_lastgame_gamemode", GameX.GetGameMode() )

	local root = Engine.GetLuiRoot()
	if root and root.hudManager then
		root.hudManager:handleHubModeStart()
	end

	Engine.Exec( "onPlayerQuit" )
	if not keep_party then
		Engine.ExecFirstClient( "xstopprivateparty" )
	end

	Engine.ExecFirstClient( "disconnect" )
	Engine.ExecFirstClient( "setgameprivatematch 0" )
	Engine.ExecFirstClient( "set 2291 1" )
	if not keep_party then
		Engine.ExecFirstClient( "xstartprivateparty" )
	end

	Engine.SetGameIsRankedMatch( false )
	LUI.FlowManager.RequestCloseAllMenus( element )
end

local function ask( element, event, text, on_yes )
	LUI.FlowManager.RequestAddMenu( element, "yesno_popmenu", false, event.controller, nil, {
		titleText = Engine.Localize( "LUA_MENU_LEAVE_BUTTON" ),
		descText = text,
		accept_func = on_yes
	} )
end

local function leave_with_party( popup )
	leave_match( popup, true )
end

local function leave_without_party( popup )
	leave_match( popup, false )
end

-- Yes and No are buttons here, so that Esc only closes the question.
local function ask_leader( element, event )
	ModalUtils.OpenNotification( element, event.controller, {
		{ text = Engine.Localize( "@MENU_YES" ), callbackFunc = leave_with_party, isDefault = true, useSmallBorder = true },
		{ text = Engine.Localize( "@MENU_NO" ), callbackFunc = leave_without_party, useSmallBorder = true }
	}, {
		titleText = Engine.Localize( "LUA_MENU_LEAVE_BUTTON" ),
		descText = "Do you want to take your party with you? No ends the party.",
		modalType = ModalUtils.NotificationModalType.GeneralNotificationWithOptions
	} )
end

local menu_builders = LUI.MenuBuilder.m_types_build or m_types_build
local stock_pause_menu_leave = menu_builders["pause_menu_leave"]

menu_builders["pause_menu_leave"] = function ( menu, properties )
	local leave_menu = stock_pause_menu_leave( menu, properties )
	local button = leave_menu.LeaveMatchButton
	if not button or not is_in_party_with_others() then
		return leave_menu
	end

	local leads = Lobby.IsPrivatePartyHost()
	if not is_on_server() and ( leads or not Lobby.IsWithParty() ) then
		return leave_menu
	end

	button:registerEventHandler( "button_action", function ( element, event )
		if not Lobby.IsWithParty() then
			ask( leave_menu, event, Engine.Localize( "MENU_LEAVE_GAME_CONFIRMATION" ), leave_with_party )
		elseif leads then
			ask_leader( leave_menu, event )
		else
			ask( leave_menu, event, "You will also leave the party.", leave_without_party )
		end
	end )

	return leave_menu
end
