-- "MANAGE PARTY": who can join and how many, opened from the main menus, the pause menus, the friends list and the lobby
if not partyprivacy.isenabled() then
	return
end

local POPUP_ID = "CBManagePartyPopup"
local POPUP_WIDTH = _1080p * 600
local REFRESH_MS = 500
local BUTTON = "button_select"

-- Same order as party_privacy::level, the index is one higher
local LEVELS = {
	{ name = "OPEN", text = "Anyone can join." },
	{ name = "FRIENDS ONLY", text = "Friends can join." },
	{ name = "INVITE ONLY", text = "Only players you invite can join." },
	{ name = "CLOSED", text = "Nobody new can join." },
}

local function level_index()
	local index = partyprivacy.getlevel() + 1
	return LEVELS[index] and index or nil
end

local function level_name()
	local index = level_index()
	return index and LEVELS[index].name or "..."
end

local function repeat_every(element, delay, action)
	local function again()
		local timer = element:Wait(delay)
		timer.onComplete = function()
			action()
			again()
		end
	end
	again()
end

local function fit_to_popup(element, height)
	element:SetAnchors(0, 1, 1, 0, 0)
	element:SetLeft(0, 0)
	element:SetRight(POPUP_WIDTH, 0)
	element:SetTop(0, 0)
	element:SetBottom(height, 0)
end

local function build_description()
	local container = LUI.UIElement.new()
	container.id = "Description"
	fit_to_popup(container, _1080p * 64)

	local label = LUI.UIText.new()
	label:SetFont(FONTS.GetFont(FONTS.MainCondensed.File))
	label:SetFontSize(22 * _1080p)
	label:SetAlignment(LUI.Alignment.Left)
	label:SetWordWrap(true)
	label:SetRGBFromTable(SWATCHES.Popups.bodyTxt, 0)
	label:SetAlpha(0.8, 0)
	label:SetAnchorsAndPosition(0, 1, 0, 1, _1080p * 12, POPUP_WIDTH - _1080p * 12, _1080p * 8, _1080p * 30)
	container:addElement(label)
	container.Label = label

	return container
end

local function build_option(id, title, controllerIndex)
	local option = MenuBuilder.BuildRegisteredType("GenericArrowButton", {
		controllerIndex = controllerIndex
	})
	option.id = id
	option.Title:setText(title, 0)
	fit_to_popup(option, _1080p * 35)
	return option
end

-- Members can't change anything, so they only get the leader's choice as text
local function show_only(option, text)
	option.Text:setText(text, 0)
	option:SetButtonDisabled(true)
end

local function limit_label(limit)
	return limit > 0 and tostring(limit) or "..."
end

MenuBuilder.m_types[POPUP_ID] = function(menu, props)
	local controllerIndex = props.controllerIndex or Engine.GetFirstActiveController()
	local can_edit = partyprivacy.canedit()

	local Privacy = build_option("PartyPrivacy", "PARTY PRIVACY", controllerIndex)
	local Limit = build_option("PlayerLimit", "PLAYER LIMIT", controllerIndex)
	local Description = build_description()

	local function describe(index)
		if not can_edit then
			Description.Label:setText("Only the party leader can change this.")
		else
			Description.Label:setText(index and LEVELS[index].text or "")
		end
	end

	if can_edit then
		local names = {}
		for index, level in ipairs(LEVELS) do
			names[index] = level.name
		end

		LUI.AddUIArrowTextButtonLogic(Privacy, controllerIndex, {
			labels = names,
			wrapAround = true,
			defaultValue = level_index() or #LEVELS,
			action = function(index)
				partyprivacy.setlevel(index - 1)
				describe(index)
			end
		})

		local lowest, highest = partyprivacy.getlowestlimit(), partyprivacy.gethighestlimit()
		local limits = {}
		for limit = lowest, highest do
			limits[#limits + 1] = tostring(limit)
		end

		LUI.AddUIArrowTextButtonLogic(Limit, controllerIndex, {
			labels = limits,
			wrapAround = true,
			defaultValue = LUI.clamp(partyprivacy.getlimit() - lowest + 1, 1, #limits),
			action = function(index)
				partyprivacy.setlimit(lowest + index - 1)
			end
		})
	else
		show_only(Privacy, level_name())
		show_only(Limit, limit_label(partyprivacy.getlimit()))
	end
	describe(level_index())

	local ButtonHelperBar = MenuBuilder.BuildRegisteredType("button_helper_text_main", {
		left_inset = 0,
		right_inset = -30,
		top_margin = 0,
		bottom_margin = 0,
		height = GenericFooterDims.Height,
		spacing = 5,
		background_alpha = 1,
		list_left_inset = 0,
		controllerIndex = controllerIndex
	})
	ButtonHelperBar.id = "ButtonHelperBar"
	fit_to_popup(ButtonHelperBar, 0)
	ButtonHelperBar:SetTop(_1080p * -50, 0)

	local popup = MenuBuilder.BuildRegisteredType("PopupList", {
		title = "MANAGE PARTY",
		width = POPUP_WIDTH,
		defaultFocusIndex = 1,
		cancelClosesPopup = true,
		controllerIndex = controllerIndex,
		listContent = { Privacy, Limit, Description, ButtonHelperBar }
	})
	popup.id = POPUP_ID
	popup:AddButtonHelperTextToElement(ButtonHelperBar, {
		helper_text = Engine.Localize("MENU_BACK"),
		button_ref = "button_secondary",
		side = "left",
		priority = 1,
		clickable = true
	})

	-- The player may become a member or a leader, and the leader may choose again, while this is open
	repeat_every(popup, REFRESH_MS, function()
		if partyprivacy.canedit() ~= can_edit then
			LUI.FlowManager.RequestLeaveMenu(popup, true)
		elseif not can_edit then
			show_only(Privacy, level_name())
			show_only(Limit, limit_label(partyprivacy.getlimit()))
		end
	end)

	return popup
end

-- The menu's hint shows the current privacy, for members too
local function add_to_menu(menu_type, get_hint_bar)
	local build = MenuBuilder.m_types[menu_type]
	if not build then
		print("ManageParty: no " .. menu_type)
		return
	end

	MenuBuilder.m_types[menu_type] = function(menu, controller)
		local self = build(menu, controller)

		local ok, err = pcall(function()
			local controllerIndex = (controller and controller.controllerIndex) or Engine.GetFirstActiveController()

			-- The stock pause menu closes on this key
			if self.bindButton then
				self.bindButton:registerEventHandler(BUTTON, nil)
			end

			local bind = LUI.UIBindButton.new()
			bind.id = "ManagePartyBindButton"
			bind:addEventHandler(BUTTON, function(element, event)
				LUI.FlowManager.RequestPopupMenu(element, POPUP_ID, true, event.controller or controllerIndex, false, {})
				return true
			end)
			self:addElement(bind)

			local shown = nil
			local function show_hint()
				local hint = "MANAGE PARTY: " .. level_name()
				if hint ~= shown then
					shown = hint
					self:AddButtonHelperTextToElement(get_hint_bar(self), {
						helper_text = hint,
						button_ref = BUTTON,
						side = "right",
						priority = -900,
						clickable = true
					})
				end
			end

			self:addEventHandler("menu_create", show_hint)
			repeat_every(self, REFRESH_MS, show_hint)
		end)
		if not ok then
			print("ManageParty: " .. tostring(err))
		end

		return self
	end
end

local function build_lobby_button(button_type, controllerIndex)
	local button = MenuBuilder.BuildRegisteredType(button_type, {
		controllerIndex = controllerIndex
	})
	button.id = "ManageParty"
	button.Text:setText("MANAGE PARTY", 0)
	button.buttonDescription = "Who can join your party and your match."
	button:addEventHandler("button_action", function(element, event)
		LUI.FlowManager.RequestPopupMenu(element, POPUP_ID, true, event.controller or controllerIndex, false, {})
	end)
	return button
end

local function extend(name, add)
	local build = MenuBuilder.m_types[name]
	if not build then
		return
	end

	MenuBuilder.m_types[name] = function(menu, controller)
		local self = build(menu, controller)

		local ok, err = pcall(add, self, (controller and controller.controllerIndex) or Engine.GetFirstActiveController())
		if not ok then
			print("ManageParty: " .. tostring(err))
		end

		return self
	end
end

local function add_to_lobby(self, controllerIndex)
	local button = build_lobby_button("GenericButton", controllerIndex)
	button:SetAnchorsAndPosition(0, 0, 0, 1, 0, 0, 0, _1080p * 30)
	button:addElementBefore(self.CreateASoldier)
end

local function add_to_zombies_lobby(self, controllerIndex)
	if isAliensSolo() then
		return
	end

	-- This list is absolutely positioned: slot in under Armory and push the rest down a row
	local step = _1080p * 40
	local _, top, _, bottom = self.Armory:getLocalRect()

	local button = build_lobby_button("MenuButton", controllerIndex)
	button:SetAnchorsAndPosition(0, 1, 0, 1, 0, _1080p * 340, top + step, bottom + step)
	button:addElementBefore(self.ForSpacing)

	for _, element in ipairs({ self.ForSpacing, self.ButtonDescription, self.ContractsButton }) do
		local _, elementTop, _, elementBottom = element:getLocalRect()
		element:SetTop(elementTop + step, 0)
		element:SetBottom(elementBottom + step, 0)
	end
end

local function get_menu(menu)
	return menu
end

local pause_menu = nil
local toggle_scoreboard = nil

-- The game sends this with the hint's key even while a menu is open, and the scoreboard would stay after the menu
local function keep_scoreboard_closed(menu)
	pause_menu = menu

	local layer = LUI.ScoreboardLayer:GetInstance()
	local toggle = layer.m_eventHandlers["togglescores"]
	if not toggle or toggle == toggle_scoreboard then
		return
	end

	toggle_scoreboard = function(element, event)
		if pause_menu and not pause_menu:IsClosed() then
			return
		end
		return toggle(element, event)
	end
	layer:registerEventHandler("togglescores", toggle_scoreboard)
end

-- Closed pauses the match of a host who plays alone, and a paused host doesn't hear anyone who wants to join
local function resume_when_opened(menu)
	-- True only for whoever hosts the match
	if not Engine.GetDvarBool("sv_running") then
		return
	end

	local was_closed = level_index() == #LEVELS
	repeat_every(menu, REFRESH_MS, function()
		local is_closed = level_index() == #LEVELS
		if was_closed and not is_closed then
			Engine.Unpause()
			if menu.PauseJoinWarning then
				menu.PauseJoinWarning:SetAlpha(0, 0)
			end
		end
		was_closed = is_closed
	end)
end

if Engine.InFrontend() then
	add_to_menu("MPMainMenu", get_menu)
	add_to_menu("CPMainMenu", get_menu)
	extend("PrivateMatchLobbyButtons", add_to_lobby)
	extend("CPPrivateMatchButtons", add_to_zombies_lobby)
else
	for _, name in ipairs({ "MPPauseMenu", "CPPauseMenu" }) do
		add_to_menu(name, get_menu)
		extend(name, resume_when_opened)
		extend(name, keep_scoreboard_closed)
	end
end
add_to_menu("FriendsList", function(menu) return menu.ButtonHelperBar end)
