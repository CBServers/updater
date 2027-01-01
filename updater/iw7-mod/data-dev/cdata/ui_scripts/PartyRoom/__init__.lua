-- Asks the party's leader what to do when a server has no room for everyone, raised by party_follow.cpp
if not Engine.InFrontend() then
	return
end

local function answer(choice)
	return function()
		Engine.Exec("party_room " .. choice)
	end
end

MenuBuilder.m_types["PartyRoomPopup"] = function(_, options)
	local popup = MenuBuilder.BuildRegisteredType("PopupMessageAndButtons", {
		title = "NOT ENOUGH ROOM",
		message = options.message,
		defaultFocusIndex = 1,
		cancelClosesPopup = true,
		cancelAction = answer(0),
		buttonsClosePopup = true,
		buttons = {
			{ label = "Join, whoever fits follows", action = answer(1) },
			{ label = "Join alone", action = answer(2) },
			{ label = "Don't join", action = answer(0) },
		},
	})
	popup.id = "PartyRoomPopup"
	return popup
end

scheduler.once(function()
	Engine.GetLuiRoot():registerEventHandler("party_room", function(_, event)
		LUI.FlowManager.RequestPopupMenu(nil, "PartyRoomPopup", true, Engine.GetFirstActiveController(), false, {
			message = event.message,
		})
	end)
end)
