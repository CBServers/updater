-- Members follow their leader, so they can't pick a server themselves
if not Engine.InFrontend() then
	return
end

local function is_member()
	return Lobby.IsInPrivateParty() and not Lobby.IsPrivatePartyHost()
end

local function lock_for_members(button, controllerIndex)
	local function update()
		button:SetButtonDisabled(is_member())
	end

	button:SubscribeToModel(LUI.DataSourceInGlobalModel.new("frontEnd.lobby.areWeGameHost"):GetModel(controllerIndex), update)
	button:SubscribeToModel(DataSources.frontEnd.lobby.memberCount:GetModel(controllerIndex), update)
	update()
end

local build_missions = MenuBuilder.m_types["MissionsButtons"]
MenuBuilder.m_types["MissionsButtons"] = function(menu, controller)
	local self = build_missions(menu, controller)

	local button = self.MissionsVerticalLayout and self.MissionsVerticalLayout.ServerBrowserButton
	if button then
		lock_for_members(button, (controller and controller.controllerIndex) or Engine.GetFirstActiveController())
	end

	return self
end

-- Whoever becomes a member while the browser is open
local REFRESH_MS = 500
local build_browser = MenuBuilder.m_types["SystemLinkMenu"]
MenuBuilder.m_types["SystemLinkMenu"] = function(menu, controller)
	local self = build_browser(menu, controller)

	local function check()
		if is_member() then
			LUI.FlowManager.RequestLeaveMenu(self, true)
			return
		end

		local timer = self:Wait(REFRESH_MS)
		timer.onComplete = check
	end
	self:addEventHandler("menu_create", check)

	return self
end
