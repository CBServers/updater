if (game:issingleplayer() or not partyprivacy.isenabled()) then
	return
end

-- "MANAGE PARTY": who can join and how many, from the footer of the main menu and the pause menu, and from the private match lobby
local MAIN_MENU = "menu_xboxlive"
local LOBBY_MENU = "menu_xboxlive_privatelobby"
local GAME_SETUP_ID = LOBBY_MENU .. "_button_1"
local PAUSE_MENU = "mp_pause_menu"
local POPUP_ID = "cb_manage_party_popup"
local PRIVACY_ID = "cb_manage_party_privacy"
local LIMIT_ID = "cb_manage_party_limit"
local DESCRIPTION_ID = "cb_manage_party_description"
local REFRESH_EVENT = "cb_manage_party_refresh"
local REFRESH_MS = 500
local BUTTON = "button_select"
local CLOSED = 3

-- Same order as party_privacy::level, the index is one higher
local LEVELS = {
	{ name = "OPEN", text = "Anyone can join your party." },
	{ name = "FRIENDS ONLY", text = "Friends can join your party." },
	{ name = "INVITE ONLY", text = "Only players you invite can join your party." },
	{ name = "CLOSED", text = "Nobody new can join your party." },
}

-- The pause menu is not registered yet when a match starts
if not Engine.InFrontend() then
	pcall(require, "LUI.mp_hud.OptionsMenu")
end

local builders = LUI.MenuBuilder.m_types_build

local function log(message)
	print("[cb_lui] manage_party: " .. tostring(message))
end

local function add_spacer(list, height)
	list:addElement(LUI.UIElement.new({ topAnchor = true, leftAnchor = true, top = 0, height = height, left = 0, width = 1 }))
end

local function add_option(list, id, title, get_text, step)
	LUI.MenuBuilder.BuildAddChild(list, {
		type = "UIGenericButton",
		id = id,
		properties = {
			variant = GenericButtonSettings.Variants.Select,
			button_text = title,
			button_display_func = get_text,
			button_left_func = function()
				step(-1)
			end,
			button_right_func = function()
				step(1)
			end,
			buttonActionIsRightAction = true,
			maxLabelWidth = 200
		}
	})
end

local function build_popup()
	local popup = LUI.MenuBuilder.BuildRegisteredType("generic_selectionList_popup", {
		popup_title = "MANAGE PARTY",
		popup_width = 500
	})
	local list = popup:getFirstDescendentById("generic_selectionList_content_id")

	-- The game applies a choice a moment later, so show our own until then
	local can_edit = partyprivacy.canedit()
	local level = partyprivacy.getlevel()
	local limit = partyprivacy.getlimit()

	local function level_name()
		return LEVELS[level + 1] and LEVELS[level + 1].name or "..."
	end

	local function describe()
		if not can_edit then
			return "Only the party leader can change this."
		end
		return LEVELS[level + 1] and LEVELS[level + 1].text or ""
	end

	add_spacer(list, 5)

	local description = LUI.UIText.new({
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
	description.id = DESCRIPTION_ID
	description:setText(describe())
	list:addElement(description)

	add_spacer(list, 10)

	add_option(list, PRIVACY_ID, "PARTY PRIVACY", level_name, function(direction)
		if can_edit then
			level = (level + direction) % #LEVELS
			partyprivacy.setlevel(level)
			description:setText(describe())
		end
	end)

	add_option(list, LIMIT_ID, "PLAYER LIMIT", function()
		return limit > 0 and tostring(limit) or "..."
	end, function(direction)
		if can_edit then
			local lowest, highest = partyprivacy.getlowestlimit(), partyprivacy.gethighestlimit()
			limit = limit + direction
			if limit > highest then
				limit = lowest
			elseif limit < lowest then
				limit = highest
			end
			partyprivacy.setlimit(limit)
		end
	end)

	LUI.MenuBuilder.BuildAddChild(list, {
		type = "UIGenericButton",
		id = "cb_manage_party_back",
		properties = {
			button_text = "BACK",
			button_action_func = function(element)
				LUI.FlowManager.RequestLeaveMenu(element)
			end
		}
	})

	if not can_edit then
		for _, id in ipairs({ PRIVACY_ID, LIMIT_ID }) do
			local option = popup:getFirstDescendentById(id)
			if option then
				option:processEvent({ name = "disable" })
			end
		end
	end

	-- The player may become a member or a leader, and the leader may choose again, while this is open
	local closing = false
	popup:registerEventHandler(REFRESH_EVENT, function(element)
		if closing then
			return
		end

		if partyprivacy.canedit() ~= can_edit then
			closing = true
			LUI.FlowManager.RequestLeaveMenu(element)
		elseif not can_edit then
			level = partyprivacy.getlevel()
			limit = partyprivacy.getlimit()
			element:processEvent({ name = "content_refresh", dispatchChildren = true })
		end
	end)
	popup:addElement(LUI.UITimer.new(REFRESH_MS, REFRESH_EVENT))

	return popup
end

LUI.MenuBuilder.registerPopupType(POPUP_ID, function()
	local ok, popup = pcall(build_popup)
	if ok then
		return popup
	end

	log(popup)
	return LUI.UIElement.new()
end)

local function open_popup(element, event)
	local controller = (event and event.controller) or Engine.GetFirstActiveController()
	LUI.FlowManager.RequestPopupMenu(element, POPUP_ID, true, controller, false, {})
end

-- The footer shows the current privacy, for members too
local function add_to_footer(menu)
	local shown = nil
	local function show_hint()
		local level = LEVELS[partyprivacy.getlevel() + 1]
		local hint = "MANAGE PARTY: " .. (level and level.name or "...")
		if hint ~= shown then
			shown = hint
			menu:AddHelp({
				name = "add_button_helper_text",
				button_ref = BUTTON,
				helper_text = hint,
				side = "right",
				clickable = true,
				priority = -900
			}, function()
				open_popup(menu)
			end)
		end
	end

	show_hint()
	menu:registerEventHandler(REFRESH_EVENT, show_hint)
	menu:addElement(LUI.UITimer.new(REFRESH_MS, REFRESH_EVENT))
	return show_hint
end

local function add_to_pause_menu(menu)
	local show_hint = add_to_footer(menu)
	if not Engine.GetDvarBool("sv_running") then
		return
	end

	local was_closed = false
	menu:registerEventHandler(REFRESH_EVENT, function()
		show_hint()

		-- Exo Zombies pauses for a host who plays alone and then hears no one who wants to join. Resuming closes the menus.
		if partyprivacy.getlevel() == CLOSED then
			was_closed = true
		elseif was_closed and not LUI.FlowManager.IsInStack(Engine.GetLuiRoot().flowManager, POPUP_ID) then
			was_closed = false
			Game.HandleLeavePauseMenu()
		end
	end)
end

-- After Game Setup, which only the host has, or else after the last button above the map picture
local function find_lobby_position(list)
	local position = 1
	local index = 1
	local child = list:getFirstChild()
	while child do
		local id = tostring(child.id)
		if string.sub(id, 1, #LOBBY_MENU) == LOBBY_MENU then
			position = index + 1
			if id == GAME_SETUP_ID then
				break
			end
		end
		index = index + 1
		child = child:getNextSibling()
	end
	return position
end

local function add_to_lobby(menu)
	local position = find_lobby_position(menu.list)
	local button = menu:AddButton("Manage Party", open_popup, nil, nil, nil, { desc_text = "Choose who can join your party." })

	-- Unlike addElementAfter, insertElement also puts it in order for keys and controller
	menu.list:removeElement(button)
	menu.list:insertElement(button, position)
end

local function extend(menu_type, add)
	local build = builders[menu_type]
	if type(build) ~= "function" then
		log("no " .. menu_type)
		return
	end

	builders[menu_type] = function(...)
		local menu = build(...)
		if menu and not menu.cb_manage_party_added then
			menu.cb_manage_party_added = true
			local ok, err = pcall(add, menu)
			if not ok then
				log(err)
			end
		end
		return menu
	end
end

if Engine.InFrontend() then
	extend(MAIN_MENU, add_to_footer)
	extend(LOBBY_MENU, add_to_lobby)
else
	extend(PAUSE_MENU, add_to_pause_menu)
end
