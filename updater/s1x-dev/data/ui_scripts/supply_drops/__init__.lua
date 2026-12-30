if (game:issingleplayer() or not Engine.InFrontend()) then
	return
end

game:addlocalizedstring("LUA_MENU_OPEN_ANOTHER_CAPS", "OPEN ANOTHER")
game:addlocalizedstring("LUA_MENU_ARMORY_CATEGORY_REDEEMABLE_DESC",
	"Redeemable Loot holds items that can be redeemed for XP. Every advanced supply drop you open adds 3 slots.")

-- There is no store to buy slots from
LUI.mp_menus.s1MPArmoryCategory.AddArmorySlotsPurchaseButton = LUI.mp_menus.s1MPArmoryCategory.RemoveArmorySlotsPurchaseButton

local function open_another(list)
	if (list:IsRevealingItem()) then
		return
	end

	for index, item in ipairs(list.NewItems) do
		if (item == LUI.MPNewItemsList.CSD_Packages) then
			HorizSlideListUpdateData(list.cardSlider, list.NewItems, false, index)
			LUI.MPNewItemsList.OpenSupplyDrop(list.cardSlider.loopedElems[index])
			return
		end
	end
end

local new_items_menu = LUI.MenuBuilder.m_types_build["MPNewItemsMenu"]
LUI.MenuBuilder.m_types_build["MPNewItemsMenu"] = function(...)
	local menu = new_items_menu(...)

	if (Engine.GetDvarBool("cg_endlessSupplyDrops")) then
		LUI.ButtonHelperText.AddHelperTextObject(menu.help, {
			name = "add_button_helper_text",
			button_ref = "button_start",
			helper_text = Engine.Localize("@LUA_MENU_OPEN_ANOTHER_CAPS"),
			side = "right",
			clickable = true,
			priority = -1000
		}, function()
			open_another(menu.newItems)
		end)
	end

	return menu
end
