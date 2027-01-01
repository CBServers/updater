if (game:issingleplayer() or not partyprivacy or not partyprivacy.isenabled()) then
	return
end

-- "MANAGE PARTY": who can join, opened from the online menu, the friends list, the private match lobby and the pause menu
local POPUP_ID = "cb_manage_party_popup"
local POPUP_WIDTH = 500
local POPUP_HEIGHT = 165
local REFRESH_MS = 500
local BUTTON = "button_select"

-- Same order as party_privacy::level, the index is one higher
local LEVELS = {
	{ name = "OPEN", text = "Anyone can join your party." },
	{ name = "FRIENDS ONLY", text = "Friends can join your party." },
	{ name = "INVITE ONLY", text = "Only players you invite can join your party." },
	{ name = "CLOSED", text = "Nobody new can join your party." }
}

local function get_level()
	return LEVELS[partyprivacy.getlevel() + 1]
end

local function level_name()
	local level = get_level()
	return level and level.name or "..."
end

local function level_text()
	if not partyprivacy.canedit() then
		return "Only the party leader can change this."
	end

	local level = get_level()
	return level and level.text or ""
end

local function step_level(step)
	return function()
		if partyprivacy.canedit() then
			partyprivacy.setlevel((partyprivacy.getlevel() + step) % #LEVELS)
		end
	end
end

local function is_locked()
	return not partyprivacy.canedit()
end

local function refresh_button(element)
	local locked = is_locked()
	if locked and not element.disabled then
		element:processEvent({ name = "disable" })
	elseif not locked and element.disabled then
		element:processEvent({ name = "enable" })
	end

	element:processEvent({ name = "content_refresh" })
end

local function refresh_timer(id, event)
	return {
		type = "UITimer",
		id = id,
		properties = {
			event = event,
			interval = REFRESH_MS,
			disposable = false,
			broadcastToRoot = true
		}
	}
end

local function popup_items()
	return {
		{
			type = "UIGenericButton",
			id = "cb_manage_party_privacy",
			disabledFunc = is_locked,
			properties = {
				style = GenericButtonSettings.Styles.GlassButton,
				substyle = GenericButtonSettings.Styles.GlassButton.SubStyles.SubMenu,
				variant = GenericButtonSettings.Variants.Select,
				content_width = 200,
				side = "left",
				disabledFunc = is_locked,
				button_text = "PARTY PRIVACY",
				button_display_func = level_name,
				button_left_func = step_level(-1),
				button_right_func = step_level(1),
				additional_handlers = {
					cb_manage_party_refresh = refresh_button
				}
			}
		},
		{
			type = "UIGenericButton",
			id = "cb_manage_party_back",
			properties = {
				style = GenericButtonSettings.Styles.GlassButton,
				substyle = GenericButtonSettings.Styles.GlassButton.SubStyles.SubMenu,
				button_text = Engine.Localize("@LUA_MENU_BACK"),
				button_action_func = MBh.LeaveMenu()
			}
		}
	}
end

local function set_description(element)
	element:setText(level_text())
end

local function popup_page()
	return {
		type = "UIElement",
		id = "cb_manage_party_page",
		states = {
			default = {
				topAnchor = true,
				bottomAnchor = true,
				leftAnchor = true,
				rightAnchor = true,
				top = GenericTitleBarDims.TitleBarHeight + 1,
				bottom = -1,
				left = 1,
				right = -1
			}
		},
		children = {
			{
				type = "UIText",
				id = "cb_manage_party_description",
				properties = {
					text = level_text()
				},
				states = {
					default = {
						topAnchor = true,
						bottomAnchor = false,
						leftAnchor = true,
						rightAnchor = true,
						top = 10,
						height = 18,
						left = 20,
						right = -20,
						alignment = LUI.Alignment.Left,
						font = CoD.TextSettings.SmallFont.Font,
						red = Colors.white.r,
						green = Colors.white.g,
						blue = Colors.white.b,
						alpha = 0.8
					}
				},
				handlers = {
					cb_manage_party_refresh = set_description
				}
			},
			{
				type = "UIVerticalList",
				id = "cb_manage_party_list",
				states = {
					default = {
						topAnchor = false,
						bottomAnchor = true,
						leftAnchor = true,
						rightAnchor = true,
						top = -90,
						bottom = -8,
						left = 2,
						right = -2,
						spacing = 5
					}
				},
				childrenFeeder = popup_items
			},
			refresh_timer("cb_manage_party_timer", "cb_manage_party_refresh")
		}
	}
end

local function popup()
	return {
		type = "UIElement",
		id = "cb_manage_party_popup_container",
		states = {
			default = {
				topAnchor = true,
				bottomAnchor = true,
				leftAnchor = true,
				rightAnchor = true,
				top = 0,
				bottom = 0,
				left = 0,
				right = 0
			}
		},
		children = {
			{
				type = "UIImage",
				id = "cb_manage_party_darken",
				states = {
					default = CoD.ColorizeState(Swatches.Overlay.Color, {
						topAnchor = true,
						bottomAnchor = true,
						leftAnchor = true,
						rightAnchor = true,
						top = 0,
						bottom = 0,
						left = 0,
						right = 0,
						material = RegisterMaterial("white"),
						alpha = Swatches.Overlay.AlphaMore
					})
				}
			},
			{
				type = "UIElement",
				id = "cb_manage_party_window",
				states = {
					default = {
						topAnchor = false,
						bottomAnchor = false,
						leftAnchor = false,
						rightAnchor = false,
						top = -POPUP_HEIGHT / 2,
						width = POPUP_WIDTH,
						height = POPUP_HEIGHT
					}
				},
				children = {
					{
						type = "generic_drop_shadow",
						properties = {
							offset_shadow = 0
						}
					},
					{
						type = "generic_menu_titlebar",
						id = "cb_manage_party_title",
						properties = {
							title_bar_text = "MANAGE PARTY",
							fill_alpha = 1
						}
					},
					{
						type = "generic_menu_background",
						id = "cb_manage_party_background",
						properties = {
							fill_alpha = 1
						}
					},
					{
						type = "cb_manage_party_page"
					},
					{
						type = "UIBindButton",
						id = "cb_manage_party_back_bind",
						handlers = {
							button_secondary = MBh.LeaveMenu()
						}
					}
				}
			}
		}
	}
end

LUI.MenuBuilder.m_definitions["cb_manage_party_page"] = popup_page
LUI.MenuBuilder.m_definitions[POPUP_ID] = popup

-- The hint shows the current privacy, for members too
local function update_hint(element)
	local menu = element:getParent()
	if menu then
		menu:processEvent({
			name = "add_button_helper_text",
			button_ref = BUTTON,
			helper_text = "MANAGE PARTY: " .. level_name(),
			side = "right",
			clickable = true,
			priority = -900
		})
	end
end

local function open_popup(element, event)
	LUI.FlowManager.RequestPopupMenu(element, POPUP_ID, true, event.controller, false, {})
	return true
end

local function popup_button(id, label, locked, properties)
	local function refresh(element)
		if locked() and not element.disabled then
			element:processEvent({ name = "disable" })
		elseif not locked() and element.disabled then
			element:processEvent({ name = "enable" })
		end
	end

	properties.disabledFunc = locked
	properties.button_text = label
	properties.button_action_func = function(element, event)
		if not locked() then
			open_popup(element, event)
		end
	end
	properties.additional_handlers = {
		menu_create = refresh,
		cb_manage_party_button_refresh = refresh
	}

	return {
		type = "UIGenericButton",
		id = id,
		disabledFunc = locked,
		properties = properties,
		children = {
			refresh_timer(id .. "_timer", "cb_manage_party_button_refresh")
		}
	}
end

local function add_to_lobby()
	local private_lobby = package.loaded["LUI.mp_menus.MPLivePrivateLobby"]
	if not private_lobby then
		print("manage_party: no private match lobby")
		return
	end

	local function is_not_host()
		return is_locked() or not luiglobals.Lobby.IsGameHost()
	end

	local options_feeder = private_lobby.LivePrivateLobbyOptionsFeeder
	private_lobby.LivePrivateLobbyOptionsFeeder = function(props)
		local items = options_feeder(props)
		if props.aliensSoloMode == true then
			return items
		end

		-- Right after GAME SETUP, or after START MATCH when GAME SETUP is hidden
		local index = 2
		for i, item in ipairs(items) do
			if item.id == "setup_match_button_id" then
				index = i + 1
				break
			end
		end

		table.insert(items, math.min(index, #items + 1), popup_button("cb_manage_party_button", "MANAGE PARTY", is_not_host, {
			desc_text = "Choose who can join your party and your match.",
			button_over_func = MBh.EmitEventToRoot({
				name = "lobby_slide_enable",
				dispatchChildren = true,
				immediate = true
			})
		}))

		return items
	end
end

local function hint(children)
	children[#children + 1] = refresh_timer("cb_manage_party_hint_timer", "cb_manage_party_hint_refresh")
	return {
		type = "UIElement",
		id = "cb_manage_party_hint",
		handlers = {
			menu_create = update_hint,
			cb_manage_party_hint_refresh = update_hint
		},
		children = children
	}
end

local function add_to_menu(name)
	local build = LUI.MenuBuilder.m_definitions[name]
	if not build then
		print("manage_party: no " .. name)
		return
	end

	LUI.MenuBuilder.m_definitions[name] = function(...)
		local menu = build(...)
		menu.children[#menu.children + 1] = hint({
			{
				type = "UIBindButton",
				id = "cb_manage_party_bind",
				handlers = {
					[BUTTON] = open_popup
				}
			}
		})
		return menu
	end
end

-- Tab also reaches the scoreboard behind the pause menu, in Extinction the upgrades
local function guard_scoreboard()
	local root = Engine.GetLuiRoot()
	if not root or root.cb_scoreboard_guard then
		return
	end

	root.cb_scoreboard_guard = true
	local dispatch = root.m_eventHandlers["keybind"]
	root:registerEventHandler("keybind", function(element, event)
		local scores = event.command == "togglescores" or event.command == "+scores"
		if scores and LUI.FlowManager.IsInStack(root.flowManager, "mp_pause_menu") then
			return
		end

		return dispatch(element, event)
	end)
end

local function add_to_pause_menu()
	local types = LUI.MenuBuilder.m_types
	local build = types["mp_pause_menu"]
	if not build then
		print("manage_party: no pause menu")
		return
	end

	types["mp_pause_menu"] = function(...)
		local menu = build(...)
		-- Stock closes the pause menu with this key
		menu:getChildById("pmBackToGameStartButton"):registerEventHandler(BUTTON, open_popup)
		LUI.MenuBuilder.BuildAddChild(menu, hint({}))
		guard_scoreboard()
		return menu
	end
end

if Engine.InFrontend() then
	add_to_menu("menu_xboxlive")
	add_to_lobby()
else
	add_to_pause_menu()
end
add_to_menu("popup_friends")
