if (game:issingleplayer() or not Engine.InFrontend()) then
	return
end

-- Asks whether the launcher may restart the game in the party's mode, raised from party_relaunch.cpp
local POPUP_ID = "cb_party_relaunch_popup"

local question = nil

local function build_popup()
	local id = question.id

	return {
		type = "generic_yesno_popup",
		id = POPUP_ID .. "_id",
		properties = {
			popup_title = "JOIN PARTY",
			message_text = question.text,
			yes_action = function()
				game:answerpartyrelaunch(id, true)
			end,
			no_action = function()
				game:answerpartyrelaunch(id, false)
			end
		}
	}
end

local function show_question(root, event)
	question = { id = event.id, text = event.text }
	LUI.FlowManager.RequestPopupMenu(root, POPUP_ID, true, Engine.GetFirstActiveController(), false, {})
end

local root = Engine.GetLuiRoot()
if root then
	LUI.MenuBuilder.registerDef(POPUP_ID, build_popup)
	root:registerEventHandler("cb_party_relaunch", function(element, event)
		local ok, err = pcall(show_question, root, event)
		if not ok then
			print("[cb_lui] party_relaunch: " .. tostring(err))
		end
	end)
else
	print("[cb_lui] party_relaunch: no LUI root")
end
