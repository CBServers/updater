if (game:issingleplayer() or not Engine.InFrontend() or not partyprivacy.isenabled()) then
	return
end

-- Asks the party's leader what to do when a server has no room for everyone, raised from party_follow.cpp
local POPUP_ID = "cb_party_room_popup"

local question = nil

local CHOICES = {
	{ text = "Join, whoever fits follows", answer = 1 },
	{ text = "Join alone", answer = 2 },
	{ text = "Don't join", answer = 0 },
}

local function add_spacer(list, height)
	list:addElement(LUI.UIElement.new({ topAnchor = true, leftAnchor = true, top = 0, height = height, left = 0, width = 1 }))
end

local function build_popup()
	local popup = LUI.MenuBuilder.BuildRegisteredType("generic_selectionList_popup", {
		popup_title = "NOT ENOUGH ROOM",
		popup_width = 500
	})
	local list = popup:getFirstDescendentById("generic_selectionList_content_id")

	add_spacer(list, 5)

	local message = LUI.UIText.new({
		topAnchor = true,
		leftAnchor = true,
		rightAnchor = true,
		top = 0,
		height = 16,
		left = 10,
		right = -10,
		font = RegisterFont("fonts/bodyFont", 16),
		alignment = LUI.Alignment.Left,
		alpha = 0.8
	})
	message.id = "cb_party_room_message"
	message:setText(question or "")
	list:addElement(message)

	add_spacer(list, 10)

	for index, choice in ipairs(CHOICES) do
		LUI.MenuBuilder.BuildAddChild(list, {
			type = "UIGenericButton",
			id = "cb_party_room_" .. index,
			properties = {
				button_text = choice.text,
				button_action_func = function(element)
					LUI.FlowManager.RequestLeaveMenu(element)
					Engine.Exec("party_room " .. choice.answer)
				end
			}
		})
	end

	return popup
end

local function show_question(root, event)
	question = event.text
	LUI.FlowManager.RequestPopupMenu(root, POPUP_ID, true, Engine.GetFirstActiveController(), false, {})
end

local root = Engine.GetLuiRoot()
if root then
	LUI.MenuBuilder.registerPopupType(POPUP_ID, build_popup)
	root:registerEventHandler("cb_party_room", function(element, event)
		local ok, err = pcall(show_question, root, event)
		if not ok then
			print("[cb_lui] party_room: " .. tostring(err))
		end
	end)
else
	print("[cb_lui] party_room: no LUI root")
end
