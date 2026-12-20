-- Corner notice styled after the stock PC toasts. It never takes input, and a new one replaces the last.
-- Called from C++ through ui_scripting::show_toast.

CBToast = CBToast or {}

local SLIDE_MS = 594
local HOLD_MS = 8000
local HIDDEN_TOP = -70
local SHOWN_TOP = 40

local current = nil

local function slide( panel, top )
	panel:setAnchorsAndPosition( 1, 0, 0, 1, _1080p * -500, _1080p * -100, _1080p * top, _1080p * ( top + 60 ),
		SLIDE_MS, LUI.EASING.linear )
end

local function add_text( panel )
	local text = LUI.UIText.new()
	panel:addElement( text )
	text:setAnchors( 0, 1, 0.5, 0.5, 0 )
	text:setLeft( _1080p * 20, 0 )
	text:setRight( _1080p * 310, 0 )
	text:setFont( FONTS.BodyFont.Font )
	text:setFontSize( 21, 0 )
	text:setHorizontalAlignment( LUI.HorizontalAlignment.Center )
	text:setVerticalAlignment( LUI.VerticalAlignment.Middle )
	text:setupAutoScaleText()
	return text
end

local function set_text( toast, title, body )
	local two_lines = body ~= ""
	toast.title:setTop( _1080p * ( two_lines and -20 or -10 ), 0 )
	toast.title:setBottom( _1080p * ( two_lines and 0 or 10 ), 0 )
	toast.title:setText( title, 0 )
	toast.body:setText( body, 0 )
end

local function start_timer( toast, duration, event )
	if toast.timer then
		toast.timer:close()
	end

	toast.timer = LUI.UITimer.new( duration, event, nil, true, toast.container )
	toast.container:addElement( toast.timer )
end

local function build( root )
	local toast = {}

	toast.container = LUI.UIElement.new( CoD.CreateState( 0, 0, 0, 0, CoD.AnchorTypes.All ) )
	toast.container.id = "cb_toast"
	toast.container:setPriority( 2000 )
	root:addElement( toast.container )
	toast.container:setupLetterboxElement()

	toast.panel = LUI.UIElement.new()
	toast.panel.id = "cb_toast_panel"
	toast.container:addElement( toast.panel )
	toast.panel:setAnchorsAndPosition( 1, 0, 0, 1, _1080p * -500, _1080p * -100, _1080p * HIDDEN_TOP,
		_1080p * ( HIDDEN_TOP + 60 ), 0 )

	local background = LUI.UIImage.new()
	toast.panel:addElement( background )
	background:setAnchors( 0, 0, 0, 0, 0 )
	background:setLeft( 0, 0 )
	background:setRight( 0, 0 )
	background:setTop( 0, 0 )
	background:setBottom( 0, 0 )
	background:setRGBFromInt( SWATCHES.Button.backgroundUnfocused, 0 )
	background:setAlpha( 0.9, 0 )

	local icon = LUI.UIImage.new()
	toast.panel:addElement( icon )
	icon:setAnchors( 1, 0, 0.5, 0.5, 0 )
	icon:setLeft( _1080p * -70, 0 )
	icon:setRight( _1080p * -20, 0 )
	icon:setTop( _1080p * -25, 0 )
	icon:setBottom( _1080p * 25, 0 )
	icon:setImage( RegisterMaterial( "pc_ui_notification" ), 0 )

	toast.title = add_text( toast.panel )
	toast.body = add_text( toast.panel )
	toast.body:setTop( 0, 0 )
	toast.body:setBottom( _1080p * 20, 0 )

	toast.container:registerEventHandler( "cb_toast_hide", function ()
		toast.hiding = true
		slide( toast.panel, HIDDEN_TOP )
		start_timer( toast, SLIDE_MS, "cb_toast_close" )
	end )

	toast.container:registerEventHandler( "cb_toast_close", function ()
		if current == toast then
			current = nil
		end

		toast.container:closeTree()
	end )

	return toast
end

local function show( title, body )
	local root = Engine.GetLuiRoot()
	if not root then
		return
	end

	if current and ( current.hiding or current.container:isClosed() ) then
		current.container:closeTree()
		current = nil
	end

	if not current then
		current = build( root )
		slide( current.panel, SHOWN_TOP )
	end

	set_text( current, title, body )
	start_timer( current, HOLD_MS, "cb_toast_hide" )
end

function CBToast.show( title, body )
	if type( title ) ~= "string" or title == "" then
		return
	end

	-- Raised by remote events, so a failure must not escape into the caller.
	local ok, err = pcall( show, title, type( body ) == "string" and body or "" )
	if not ok then
		current = nil
		print( "CBToast.show failed: " .. tostring( err ) )
	end
end
