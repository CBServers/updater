if (game:issingleplayer() or not Engine.InFrontend()) then
	return
end

-- Asks the party's leader what to do when a server has no room for everyone, raised by party_follow.cpp
local POPUP_ID = "cb_party_room_popup"
local message = ""

local function answer(choice)
	return function(element)
		LUI.FlowManager.RequestLeaveMenu(element)
		Engine.Exec("party_room " .. choice)
	end
end

local function choice_button(id, text, choice)
	return {
		type = "UIGenericButton",
		id = id,
		properties = {
			style = GenericButtonSettings.Styles.GlassButton,
			substyle = GenericButtonSettings.Styles.GlassButton.SubStyles.Popup,
			button_text = text,
			button_action_func = answer(choice)
		}
	}
end

local function choices()
	return {
		{
			type = "UIText",
			id = "cb_party_room_message",
			properties = {
				text = message
			},
			states = {
				default = {
					topAnchor = true,
					bottomAnchor = false,
					leftAnchor = true,
					rightAnchor = true,
					top = 0,
					height = 18,
					left = 10,
					right = -10,
					alignment = LUI.Alignment.Center,
					font = CoD.TextSettings.SmallFont.Font
				}
			}
		},
		choice_button("cb_party_room_with", "Join, whoever fits follows", 1),
		choice_button("cb_party_room_alone", "Join alone", 2),
		choice_button("cb_party_room_none", "Don't join", 0)
	}
end

LUI.MenuBuilder.m_definitions[POPUP_ID] = function()
	return {
		type = "generic_selectionList_popup",
		id = "cb_party_room_popup_id",
		properties = {
			popup_title = "NOT ENOUGH ROOM",
			popup_width = 600,
			popup_list_spacing = 5,
			padding_bottom = 24, -- the window leaves out the spacing
			popup_childfeeder = choices
		}
	}
end

local root = Engine.GetLuiRoot()
if root then
	root:registerEventHandler("cb_party_room", function(element, event)
		message = event.message or ""
		LUI.FlowManager.RequestPopupMenu(element, POPUP_ID, true, Engine.GetFirstActiveController(), false, {})
	end)
end
