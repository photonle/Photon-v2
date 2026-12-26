--[[
	Vehicle thumbnails

	Renders a vehicle profile, with its default equipment, into a spawn icon:
	data/photon_v2/thumbnails/<profile>.png

	The vehicle is made of client-side models that are never drawn in the world. It is built
	the way the controller does it (photon_controller/shared.lua), but without a controller
	entity. It is then drawn off screen with its own lights and cubemap, so that an icon
	doesn't depend on the map, the time of day or where the player is.

	Every icon has the same scale and ground line. A vehicle that wouldn't fit is drawn
	smaller.

	Commands (singleplayer only):

		ph2_thumbnail_studio		Opens a window to adjust the settings and generate icons.
		ph2_thumbnail <profile>		Generates one icon.
		ph2_thumbnail_all			Generates every icon.

	DEFAULTS is the shipped look. Settings saved in the window are loaded over it, from
	data/photon_v2/user/thumbnail_settings.json.
--]]

Photon2.Thumbnail = Photon2.Thumbnail or {}

local Thumbnail = Photon2.Thumbnail

-- Reloading this file stops what the old copy was doing and removes its scene.
if ( Thumbnail.Shutdown ) then Thumbnail.Shutdown() end

local info, warn, warnOnce = Photon2.Debug.Declare( "Thumbnail" )

-- The shipped look, as written by Copy as Lua in the window.
local DEFAULTS = {
	-- Camera and Framing
	Scale = 1.31,
	GroundLine = 169,
	Margin = 8,
	CameraYaw = 0,
	CameraPitch = 0,
	FieldOfView = 0,

	-- Quality
	Supersample = 8,
	Filter = "Gamma",
	IconSize = 256,
	Sharpen = 1,

	-- Wheels
	WheelHeightFront = 0.6,
	WheelHeightRear = 0.6,

	-- Ambient Light
	AmbientColor = Color( 255, 255, 255 ),
	AmbientLeft = 0.35,
	AmbientRight = 0.1,
	AmbientFront = 0.25,
	AmbientRear = 0.2,
	AmbientTop = 0.8,
	AmbientBottom = 0.06,

	-- Light 1
	Light1Enabled = true,
	Light1Type = "Directional",
	Light1Color = Color( 255, 255, 255 ),
	Light1Intensity = 0.4,
	Light1Yaw = 25,
	Light1Pitch = 60,
	Light1Distance = 400,

	-- Light 2
	Light2Enabled = true,
	Light2Type = "Directional",
	Light2Color = Color( 255, 255, 255 ),
	Light2Intensity = 0.2,
	Light2Yaw = -60,
	Light2Pitch = 15,
	Light2Distance = 400,

	-- Light 3
	Light3Enabled = false,
	Light3Type = "Directional",
	Light3Color = Color( 255, 255, 255 ),
	Light3Intensity = 1,
	Light3Yaw = 0,
	Light3Pitch = 60,
	Light3Distance = 400,

	-- Light 4
	Light4Enabled = false,
	Light4Type = "Directional",
	Light4Color = Color( 255, 255, 255 ),
	Light4Intensity = 1,
	Light4Yaw = 180,
	Light4Pitch = 30,
	Light4Distance = 400,

	-- Backdrop
	BackdropColor = Color( 255, 255, 255 ),
	Logo = true,
	VignetteStrength = 0,
	VignetteWidth = 0.28,
	VignetteExponent = 2,

	-- Shadow
	ShadowOpacity = 0.26,
	ShadowLength = 0.95,
	ShadowHeight = 4,
	ShadowSoftness = 0.5,
	ShadowOffset = 0,

	-- Overlay
	OverlayImage = "",
	OverlayX = 128,
	OverlayY = 52,
	OverlayWidth = 200,

	-- Reflections
	ReflectionCubemap = "environment maps/cs_office2",
	ReflectionStrength = 1,
}

local OUTPUT_SIZE = 256
-- The size of the large preview. The overlay is drawn at this size.
local PREVIEW_SIZE = 512
-- The silhouette render that frames a vehicle.
local MEASURE_SIZE = 1024
local OUTPUT_FOLDER = "photon_v2/thumbnails"
local SETTINGS_PATH = "photon_v2/user/thumbnail_settings.json"
-- Backups of settings that were changed and not saved.
local BACKUP_FOLDER = "photon_v2/user/thumbnail_backups"
local BACKUP_LIMIT = 30
-- The Photon 2 logo and a vignette, drawn under the vehicle.
local LOGO_IMAGE = "photon/ui/thumb_logo_overlay.png"
-- Icon sizes that can be written. Everything is laid out for 256.
local ICON_SIZES = { [256] = true, [128] = true }
-- The scene is never drawn in the world, so its position doesn't matter.
local SCENE_ORIGIN = Vector( 0, 0, 0 )
-- Seconds to wait for a scene's dynamic materials (liveries) before rendering without them.
local MATERIAL_TIMEOUT = 5
-- Frames between two vehicles in Generate All.
local FRAMES_BETWEEN = 3
-- How far away a directional light is placed, as a point light.
local DIRECTIONAL_DISTANCE = 20000
local HOOK_ID = "Photon2.Thumbnail"

-- A model's opaque meshes, then its translucent ones.
local DRAW_OPAQUE = bit.bor( STUDIO_RENDER or 1, STUDIO_TWOPASS or 8 )
local DRAW_TRANSLUCENT = bit.bor( DRAW_OPAQUE, STUDIO_TRANSPARENCY or 0x80000000 )

local WHEEL_HEIGHTS_FRONT = { "vehicle_wheel_fl_height", "vehicle_wheel_fr_height" }
local WHEEL_HEIGHTS_REAR = { "vehicle_wheel_rl_height", "vehicle_wheel_rr_height" }
local WHEEL_SPINS = { "vehicle_wheel_fl_spin", "vehicle_wheel_fr_spin", "vehicle_wheel_rl_spin", "vehicle_wheel_rr_spin" }

--[[
	Every setting, in the order they are shown and copied.

	Kind: Number (Min, Max and Decimals are the slider's), Bool, Color, String or Choice
	(Choices = { { label, value } }).
--]]
local SCHEMA = {
	{
		Group = "Camera and Framing",
		Help = "Every icon uses the same scale and ground line, and the vehicle is centred on its silhouette. A vehicle that does not fit inside the side margins at this scale is drawn smaller. Yaw 0 is the left side with the front to the left; positive turns toward the front. Field of View 0 is orthographic.",
		Settings = {
			{ Key = "Scale", Label = "Units per Pixel", Kind = "Number", Min = 0.5, Max = 3, Decimals = 3 },
			{ Key = "GroundLine", Label = "Ground Line", Kind = "Number", Min = 128, Max = 255, Decimals = 0 },
			{ Key = "Margin", Label = "Side Margin", Kind = "Number", Min = 0, Max = 64, Decimals = 0 },
			{ Key = "CameraYaw", Label = "Camera Yaw", Kind = "Number", Min = -180, Max = 180, Decimals = 0 },
			{ Key = "CameraPitch", Label = "Camera Pitch", Kind = "Number", Min = -45, Max = 45, Decimals = 1 },
			{ Key = "FieldOfView", Label = "Field of View", Kind = "Number", Min = 0, Max = 90, Decimals = 1 },
		}
	},
	{
		Group = "Quality",
		Help = "The scene is drawn at Supersample times the icon's size and halved down to it. Gamma averages pixels as image editors do; Linear averages the light, which thins dark edges against a light backdrop. Icon Size 128 halves the 256 pixel icon once more; every setting in pixels stays in pixels of the 256 icon. The spawn menu shows icons at 120 x 120: 256 at Supersample 8 looks sharpest there, and 128 looks soft. Sharpen adds back that much of the icon's difference from a slightly blurred copy (an unsharp mask of about 0.7 pixel), to make up for the softening of the downscale. 1 matches the hand-made icons the addon first shipped with; more overshoots edges, a lighter fringe beside a dark edge and a darker one beside a light edge.",
		Settings = {
			{ Key = "Supersample", Label = "Supersample", Kind = "Choice", Choices = { { "2x", 2 }, { "4x", 4 }, { "8x", 8 } } },
			{ Key = "Filter", Label = "Downscale", Kind = "Choice", Choices = { { "Gamma (as image editors)", "Gamma" }, { "Linear light", "Linear" } } },
			{ Key = "IconSize", Label = "Icon Size", Kind = "Choice", Choices = { { "256 x 256", 256 }, { "128 x 128", 128 } } },
			{ Key = "Sharpen", Label = "Sharpen", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
		}
	},
	{
		Group = "Wheels",
		Help = "Suspension height of the wheels, 0 to 1. A vehicle at rest sits between about 0.5 and 0.65.",
		Settings = {
			{ Key = "WheelHeightFront", Label = "Front Height", Kind = "Number", Min = 0, Max = 1, Decimals = 3 },
			{ Key = "WheelHeightRear", Label = "Rear Height", Kind = "Number", Min = 0, Max = 1, Decimals = 3 },
		}
	},
	{
		Group = "Ambient Light",
		Help = "Light from each direction around the vehicle. Left is the side the camera sees at yaw 0.",
		Settings = {
			{ Key = "AmbientColor", Label = "Color", Kind = "Color" },
			{ Key = "AmbientLeft", Label = "Left", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
			{ Key = "AmbientRight", Label = "Right", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
			{ Key = "AmbientFront", Label = "Front", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
			{ Key = "AmbientRear", Label = "Rear", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
			{ Key = "AmbientTop", Label = "Top", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
			{ Key = "AmbientBottom", Label = "Bottom", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
		}
	},
}

for index = 1, 4 do
	local prefix = "Light" .. index
	SCHEMA[#SCHEMA + 1] = {
		Group = "Light " .. index,
		Help = ( index == 1 ) and "Up to four lights. Yaw and pitch are the direction the light comes from, around the vehicle: yaw 0 is the left side, positive toward the front, and pitch is above the horizon. A directional light is like the sun; a point light sits Distance units from the vehicle's centre, with no falloff." or nil,
		Settings = {
			{ Key = prefix .. "Enabled", Label = "Enabled", Kind = "Bool" },
			{ Key = prefix .. "Type", Label = "Type", Kind = "Choice", Choices = { { "Directional", "Directional" }, { "Point", "Point" } } },
			{ Key = prefix .. "Color", Label = "Color", Kind = "Color" },
			{ Key = prefix .. "Intensity", Label = "Intensity", Kind = "Number", Min = 0, Max = 4, Decimals = 2 },
			{ Key = prefix .. "Yaw", Label = "Yaw", Kind = "Number", Min = -180, Max = 180, Decimals = 0 },
			{ Key = prefix .. "Pitch", Label = "Pitch", Kind = "Number", Min = -90, Max = 90, Decimals = 0 },
			{ Key = prefix .. "Distance", Label = "Distance", Kind = "Number", Min = 50, Max = 1000, Decimals = 0 },
		}
	}
end

SCHEMA[#SCHEMA + 1] = {
	Group = "Backdrop",
	Help = "A flat color, the Photon 2 logo over it, and a darkening toward the edges. The logo is the image of the original spawn icons (materials/photon/ui/thumb_logo_overlay.png), with their vignette; it is under the vehicle. Vignette Width is how far in from each edge the darkening reaches, as a share of the icon; Strength is how dark the very edge gets.",
	Settings = {
		{ Key = "BackdropColor", Label = "Color", Kind = "Color" },
		{ Key = "Logo", Label = "Photon 2 Logo", Kind = "Bool" },
		{ Key = "VignetteStrength", Label = "Vignette Strength", Kind = "Number", Min = 0, Max = 1, Decimals = 3 },
		{ Key = "VignetteWidth", Label = "Vignette Width", Kind = "Number", Min = 0, Max = 0.5, Decimals = 3 },
		{ Key = "VignetteExponent", Label = "Vignette Curve", Kind = "Number", Min = 0.5, Max = 4, Decimals = 2 },
	}
}

SCHEMA[#SCHEMA + 1] = {
	Group = "Shadow",
	Help = "A soft ellipse on the ground line, under the vehicle. Length is a share of the vehicle's length; height and offset are in pixels of the icon.",
	Settings = {
		{ Key = "ShadowOpacity", Label = "Opacity", Kind = "Number", Min = 0, Max = 1, Decimals = 2 },
		{ Key = "ShadowLength", Label = "Length", Kind = "Number", Min = 0.2, Max = 1.5, Decimals = 2 },
		{ Key = "ShadowHeight", Label = "Height", Kind = "Number", Min = 0, Max = 32, Decimals = 1 },
		{ Key = "ShadowSoftness", Label = "Softness", Kind = "Number", Min = 0, Max = 1, Decimals = 2 },
		{ Key = "ShadowOffset", Label = "Offset", Kind = "Number", Min = -16, Max = 16, Decimals = 1 },
	}
}

SCHEMA[#SCHEMA + 1] = {
	Group = "Overlay",
	Help = "An image drawn over everything, for a logo: a path under materials/ (a .png or a material). Empty draws nothing. X and Y are its centre and Width its width, in pixels of the icon.",
	Settings = {
		{ Key = "OverlayImage", Label = "Image", Kind = "String" },
		{ Key = "OverlayX", Label = "X", Kind = "Number", Min = 0, Max = 256, Decimals = 1 },
		{ Key = "OverlayY", Label = "Y", Kind = "Number", Min = 0, Max = 256, Decimals = 1 },
		{ Key = "OverlayWidth", Label = "Width", Kind = "Number", Min = 0, Max = 256, Decimals = 1 },
	}
}

SCHEMA[#SCHEMA + 1] = {
	Group = "Reflections",
	Help = "Paint and glass that reflect the map's cubemap reflect this one instead, so the icon is the same on every map. Strength scales each material's own reflection tint. Most paint reflects only at glancing angles, so the reflection shows on dark paint and glass more than on white. Every choice is a real cubemap without an HDR version.",
	Settings = {
		{ Key = "ReflectionCubemap", Label = "Cubemap", Kind = "Choice", Choices = {
			{ "Office", "environment maps/cs_office2" },
			{ "Office (warm)", "environment maps/cs_office" },
			{ "Borealis", "environment maps/borealis_003" },
			{ "Gallery", "environment maps/gallery002" },
			{ "Train Station", "environment maps/d1_trainstation_05" },
			{ "Wasteland Water", "environment maps/water_wasteland05" },
		} },
		{ Key = "ReflectionStrength", Label = "Strength", Kind = "Number", Min = 0, Max = 2, Decimals = 2 },
	}
}

local SETTINGS_BY_KEY = {}
for _, group in ipairs( SCHEMA ) do
	for _, setting in ipairs( group.Settings ) do
		setting.Group = group.Group
		SETTINGS_BY_KEY[setting.Key] = setting
	end
end

Thumbnail.Schema = SCHEMA
Thumbnail.OutputSize = OUTPUT_SIZE
Thumbnail.PreviewSize = PREVIEW_SIZE
Thumbnail.OutputFolder = OUTPUT_FOLDER
Thumbnail.BackupFolder = BACKUP_FOLDER
Thumbnail.LogoImage = LOGO_IMAGE

-- Writes to the Photon log and the console.
local function report( text, ... )
	text = string.format( text, ... )
	info( text )
	MsgN( "[Photon 2 Thumbnail] " .. text )
end

--
-- Settings
--

local function copyValue( value )
	if ( IsColor( value ) ) then return Color( value.r, value.g, value.b, value.a ) end
	return value
end

-- Converts a value to its setting's type, or returns the default if that isn't possible.
local function coerce( setting, value, default )
	local kind = setting.Kind
	if ( value == nil ) then return copyValue( default ) end
	if ( kind == "Number" ) then
		value = tonumber( value )
		if ( ( not value ) or ( value ~= value ) or ( value == math.huge ) or ( value == -math.huge ) ) then return default end
		return value
	elseif ( kind == "Bool" ) then
		return tobool( value )
	elseif ( kind == "Color" ) then
		if ( isstring( value ) ) then
			local parts = string.Explode( ",", value )
			value = { r = parts[1], g = parts[2], b = parts[3], a = parts[4] }
		end
		if ( not istable( value ) ) then return copyValue( default ) end
		local r, g, b, a = tonumber( value.r ), tonumber( value.g ), tonumber( value.b ), tonumber( value.a )
		if ( not ( r and g and b ) ) then return copyValue( default ) end
		return Color( math.Clamp( r, 0, 255 ), math.Clamp( g, 0, 255 ), math.Clamp( b, 0, 255 ), math.Clamp( a or 255, 0, 255 ) )
	elseif ( kind == "Choice" ) then
		if ( isnumber( default ) ) then return tonumber( value ) or default end
		return tostring( value )
	end
	return tostring( value )
end

---@return table
function Thumbnail.GetDefaults()
	local result = {}
	for key, value in pairs( DEFAULTS ) do
		result[key] = copyValue( value )
	end
	return result
end

-- Returns a full settings table from any table of values. Unknown keys are dropped.
---@param values? table
---@return table
function Thumbnail.Normalize( values )
	values = istable( values ) and values or {}
	local result = {}
	for key, default in pairs( DEFAULTS ) do
		local setting = SETTINGS_BY_KEY[key]
		if ( setting ) then
			result[key] = coerce( setting, values[key], default )
		else
			result[key] = copyValue( values[key] == nil and default or values[key] )
		end
	end
	return result
end

-- Returns the settings saved in the window, or DEFAULTS if there are none.
function Thumbnail.LoadSettings()
	local text = file.Read( SETTINGS_PATH, "DATA" )
	local values = text and util.JSONToTable( text )
	if ( text and ( not values ) ) then
		warn( "Could not read %s, so the defaults are used.", SETTINGS_PATH )
	end
	return Thumbnail.Normalize( values )
end

function Thumbnail.SaveSettings()
	file.CreateDir( "photon_v2/user" )
	file.Write( SETTINGS_PATH, util.TableToJSON( Thumbnail.Settings, true ) )
	report( "Saved settings to data/%s.", SETTINGS_PATH )
end

function Thumbnail.HasSavedSettings()
	return file.Exists( SETTINGS_PATH, "DATA" )
end

-- Returns when the settings were last saved (as os.time), or nil.
---@return number?
function Thumbnail.GetSavedTime()
	if ( not file.Exists( SETTINGS_PATH, "DATA" ) ) then return nil end
	return file.Time( SETTINGS_PATH, "DATA" )
end

-- Returns the size of the icon for these settings: 256 or 128.
---@param settings? table
---@return integer
function Thumbnail.GetIconSize( settings )
	local size = tonumber( ( settings or Thumbnail.Settings ).IconSize )
	return ICON_SIZES[size] and size or OUTPUT_SIZE
end

--
-- Backups: copies of settings that were changed and not saved. Only the newest BACKUP_LIMIT
-- are kept.
--

-- Newest first. Time is when it was written (as os.time).
---@return { Path: string, Name: string, Time: number }[]
function Thumbnail.GetBackups()
	local list = {}
	for _, name in ipairs( file.Find( BACKUP_FOLDER .. "/*.json", "DATA" ) or {} ) do
		local path = BACKUP_FOLDER .. "/" .. name
		list[#list + 1] = { Path = path, Name = name, Time = file.Time( path, "DATA" ) }
	end
	-- Names are yyyymmdd-hhmmss-nnn, so they sort by time.
	table.sort( list, function( a, b ) return a.Name > b.Name end )
	return list
end

-- Writes the settings as the newest backup and removes the oldest. Returns its path.
---@param settings? table
---@return string path
function Thumbnail.WriteBackup( settings )
	file.CreateDir( BACKUP_FOLDER )
	local stamp = os.date( "%Y%m%d-%H%M%S" )
	local number, path = 0, nil
	repeat
		number = number + 1
		path = string.format( "%s/%s-%03d.json", BACKUP_FOLDER, stamp, number )
	until ( not file.Exists( path, "DATA" ) )
	file.Write( path, util.TableToJSON( Thumbnail.Normalize( settings or Thumbnail.Settings ), true ) )
	local backups = Thumbnail.GetBackups()
	for index = BACKUP_LIMIT + 1, #backups do
		file.Delete( backups[index].Path )
	end
	return path
end

---@param path string
---@return table?
function Thumbnail.ReadBackup( path )
	local text = file.Read( path, "DATA" )
	local values = text and util.JSONToTable( text )
	if ( not values ) then return nil end
	return Thumbnail.Normalize( values )
end

local function sameValue( a, b )
	if ( IsColor( a ) and IsColor( b ) ) then
		return ( a.r == b.r ) and ( a.g == b.g ) and ( a.b == b.b ) and ( a.a == b.a )
	end
	return a == b
end

-- Sets one setting and updates the preview.
---@param key string
---@param value any
function Thumbnail.SetSetting( key, value )
	local setting = SETTINGS_BY_KEY[key]
	if ( not setting ) then
		warn( "There is no thumbnail setting [%s].", tostring( key ) )
		return
	end
	value = coerce( setting, value, DEFAULTS[key] )
	if ( sameValue( Thumbnail.Settings[key], value ) ) then return end
	Thumbnail.Settings[key] = value
	Thumbnail.OnSettingsChanged()
end

-- Replaces every setting (with the defaults if values is nil) and updates the preview.
---@param values? table
function Thumbnail.SetSettings( values )
	Thumbnail.Settings = Thumbnail.Normalize( values or DEFAULTS )
	Thumbnail.OnSettingsChanged()
end

local function formatNumber( value, decimals )
	if ( decimals ) then value = math.Round( value, decimals ) end
	local text = string.format( "%.6g", value )
	if ( text == "-0" ) then text = "0" end
	return text
end

local function formatValue( setting, value )
	local kind = setting and setting.Kind
	if ( IsColor( value ) ) then
		if ( value.a == 255 ) then
			return string.format( "Color( %d, %d, %d )", value.r, value.g, value.b )
		end
		return string.format( "Color( %d, %d, %d, %d )", value.r, value.g, value.b, value.a )
	elseif ( isnumber( value ) ) then
		return formatNumber( value, kind == "Number" and setting.Decimals or nil )
	elseif ( isbool( value ) ) then
		return tostring( value )
	end
	return string.format( "%q", tostring( value ) )
end

-- Returns the settings as the DEFAULTS table at the top of this file.
---@param settings? table
---@return string
function Thumbnail.SettingsAsLua( settings )
	settings = settings or Thumbnail.Settings
	local lines = { "local DEFAULTS = {" }
	for index, group in ipairs( SCHEMA ) do
		if ( index > 1 ) then lines[#lines + 1] = "" end
		lines[#lines + 1] = "\t-- " .. group.Group
		for _, setting in ipairs( group.Settings ) do
			lines[#lines + 1] = string.format( "\t%s = %s,", setting.Key, formatValue( setting, settings[setting.Key] ) )
		end
	end
	lines[#lines + 1] = "}"
	return table.concat( lines, "\n" )
end

--
-- Scene
--

---@class Photon2ThumbnailScene
---@field Name string Profile name.
---@field Profile PhotonVehicle
---@field Model string
---@field EntityClass? string Class of the vehicle's Vehicles list entry.
---@field Vehicle Entity
---@field Entities Entity[] Everything drawn, the vehicle first.
---@field Attachments Entity[] Models the vehicle addon attaches (SGM).
---@field Virtual table[] Virtual components (acting on the vehicle).
---@field PhotonEntities Entity[] Component and prop entities.
---@field Named table<string, Entity> Equipment entries with a Name.
---@field PendingParents table<Entity, string> Entities waiting for a named parent.
---@field EquipmentSubMaterials table[] The vehicle's equipment sub-materials, in order.
---@field SubMaterials table<Entity, table<integer, string|false>> Every sub-material the scene set, by entity and index (false: the model's own).
---@field Extents table<string, table> Silhouette extents by camera.
---@field Removed? boolean
---@field Stale? boolean The profile or a component was reloaded since the scene was built.

---@param scene Photon2ThumbnailScene
local function sceneValid( scene )
	return ( scene ~= nil ) and ( not scene.Removed ) and IsValid( scene.Vehicle ) and ( not scene.Vehicle:IsMarkedForDeletion() )
end

-- util.IsValidModel is false on the client for every model that hasn't been loaded yet.
local function modelInstalled( model )
	if ( ( not isstring( model ) ) or ( model == "" ) ) then return false end
	local lower = string.lower( model )
	if ( lower == "models/error.mdl" ) then return false end
	return file.Exists( model, "GAME" ) or file.Exists( lower, "GAME" )
end

-- A model that isn't installed would be drawn as the red ERROR model. It stays in the scene for
-- what is parented to it, but it isn't drawn.
local function addEntity( scene, ent )
	ent:SetNoDraw( true )
	ent:SetLOD( 0 )
	scene.Entities[#scene.Entities + 1] = ent
	local model = ent:GetModel()
	if ( isstring( model ) and ( model ~= "" ) and ( not modelInstalled( model ) ) ) then
		ent.Photon2ThumbnailMissing = true
		warn( "[%s] is rendered without %s, which is not installed.", scene.Name, model )
	end
end

local function drawn( ent )
	return IsValid( ent ) and ( not ent.Photon2ThumbnailMissing )
end

-- Client-side models don't return the sub-materials that were set, so they are recorded.
local function setSubMaterial( scene, ent, index, material )
	if ( index == "SKIN" ) then index = Photon2.Util.FindSkinSubMaterial( ent ) end
	index = tonumber( index )
	if ( ( not index ) or ( index < 0 ) ) then return end
	if ( material == "" ) then material = nil end
	scene.SubMaterials[ent] = scene.SubMaterials[ent] or {}
	scene.SubMaterials[ent][index] = material or false
	ent:SetSubMaterial( index, material )
end

-- Records the sub-materials that a component's Sub elements set on their parent.
local function recordSubElements( scene, ent, component )
	for _, element in pairs( component.Elements or {} ) do
		if ( istable( element ) and ( element.Class == "Sub" ) and element.CurrentStateId and element.States ) then
			local state = element.States[element.CurrentStateId]
			if ( istable( state ) ) then
				for _, index in pairs( element.Indexes or {} ) do
					setSubMaterial( scene, ent, index, state.Material )
				end
			end
		end
	end
end

-- The same as Photon2.Util.FindBodyGroupOptionByName.
local function findBodyGroupOption( ent, bodyGroup, name )
	if ( #name > 0 ) then name = name .. ".smd" end
	local group = ent:GetBodyGroups()[bodyGroup + 1]
	for index, subModel in pairs( group and group.submodels or {} ) do
		if ( subModel == name ) then return index end
	end
	return nil
end

-- Some vehicle packs attach models in a PlayerSpawnedVehicle hook of their own, which only runs on
-- the server. The models are read from the text of those files, once per session.
local ornaments

local function readOrnaments( text, result )
	local position = 1
	while ( true ) do
		local start, finish = string.find( text, 'ents%.Create%(%s*"prop_dynamic_ornament"%s*%)', position )
		if ( not start ) then return end
		local vehicleModel
		for found in string.gmatch( string.sub( text, 1, start ), 'GetModel%(%s*%)%s*==%s*"([^"]+)"' ) do
			vehicleModel = found
		end
		local stop = math.min( string.find( text, "ents%.Create", finish ) or #text, string.find( text, "hook%.Add", finish ) or #text )
		local body = string.sub( text, finish, stop )
		local model = string.match( body, 'SetModel%(%s*"([^"]+)"%s*%)' )
		if ( vehicleModel and model ) then
			local number = "%s*([%-%d%.]+)%s*"
			local x, y, z = string.match( body, "LocalToWorld%(%s*Vector%(" .. number .. "," .. number .. "," .. number .. "%)" )
			local pitch, yaw, roll = string.match( body, "LocalToWorldAngles%(%s*Angle%(" .. number .. "," .. number .. "," .. number .. "%)" )
			vehicleModel = string.lower( vehicleModel )
			result[vehicleModel] = result[vehicleModel] or {}
			table.insert( result[vehicleModel], {
				Model = model,
				Pos = x and Vector( tonumber( x ) or 0, tonumber( y ) or 0, tonumber( z ) or 0 ) or nil,
				Ang = pitch and Angle( tonumber( pitch ) or 0, tonumber( yaw ) or 0, tonumber( roll ) or 0 ) or nil,
				BoneMerge = ( string.find( body, "EF_BONEMERGE", 1, true ) ~= nil ),
				Sync = true,
			} )
		end
		position = finish + 1
	end
end

local function ornamentEntries( model )
	if ( not ornaments ) then
		ornaments = {}
		for _, name in ipairs( file.Find( "autorun/*.lua", "LUA" ) ) do
			local text = file.Read( "autorun/" .. name, "LUA" )
			if ( text and string.find( text, "prop_dynamic_ornament", 1, true ) ) then
				readOrnaments( text, ornaments )
			end
		end
	end
	return ornaments[string.lower( model )]
end

-- Returns the models that are attached to a vehicle when it spawns, by SGM's attaching framework
-- or by a pack's own hook.
local function attachmentEntries( profile, model )
	local entries = {}
	local ornamentList = ornamentEntries( model )
	if ( ornamentList ) then table.Add( entries, ornamentList ) end
	if ( not istable( SGM ) ) then return entries end
	local byModel = istable( SGM.AttachModels ) and ( SGM.AttachModels[model] or SGM.AttachModels[string.lower( model )] )
	if ( istable( byModel ) ) then table.Add( entries, byModel ) end
	local byClass = istable( SGM.AttachModelsByClass ) and ( SGM.AttachModelsByClass["photon2:" .. profile.Name] or SGM.AttachModelsByClass[profile.Target] )
	if ( istable( byClass ) ) then table.Add( entries, byClass ) end
	return entries
end

-- Creates the attached models, as SGM's sgm_attach_models_redist.lua does on the server.
local function attachModels( scene )
	local vehicle = scene.Vehicle
	for _, data in ipairs( attachmentEntries( scene.Profile, scene.Model ) ) do
		-- isBoolean entries are switches, not models.
		if ( istable( data ) and ( not data.isBoolean ) ) then
			local child = ClientsideModel( data.Model or "models/Gibs/HGIBS.mdl", RENDERGROUP_OPAQUE )
			if ( IsValid( child ) ) then
				addEntity( scene, child )
				scene.Attachments[#scene.Attachments + 1] = child
				child.Photon2ThumbnailAttachment = data
				child:SetPos( vehicle:LocalToWorld( data.Pos or vector_origin ) )
				child:SetAngles( vehicle:LocalToWorldAngles( data.Ang or angle_zero ) )
				child:SetColor( data.Color or color_white )
				child:SetParent( vehicle )
				if ( data.RenderMode ) then child:SetRenderMode( data.RenderMode ) end
				if ( istable( data.SubMaterials ) ) then
					for index, material in pairs( data.SubMaterials ) do
						setSubMaterial( scene, child, index, material )
					end
				end
				if ( istable( data.BodyGroups ) ) then
					for _, pair in pairs( data.BodyGroups ) do
						if ( istable( pair ) and isnumber( pair[1] ) and isnumber( pair[2] ) ) then child:SetBodygroup( pair[1], pair[2] ) end
					end
				end
				if ( isvector( data.Scale ) ) then
					child:ManipulateBoneScale( 0, data.Scale )
				elseif ( isnumber( data.Scale ) ) then
					child:SetModelScale( data.Scale, 0 )
				end
				-- A bone-merged model follows the vehicle's bones by name, so it needs no parent attachment.
				if ( data.BoneMerge ) then child:AddEffects( EF_BONEMERGE ) end
				if ( isstring( data.BoneParent ) and ( data.BoneParent ~= "" ) ) then
					local bone = vehicle:LookupBone( data.BoneParent )
					if ( bone ) then child:FollowBone( vehicle, bone ) end
				end
			end
		end
	end
end

-- Copies the vehicle's material, color, skin, body groups and sub-materials to its attached
-- models, as SGM's framework does.
local function syncAttachments( scene )
	local vehicle = scene.Vehicle
	local vehicleMaterials = vehicle:GetMaterials()
	local vehicleSubMaterials = scene.SubMaterials[vehicle] or {}
	for _, child in ipairs( scene.Attachments ) do
		local data = child.Photon2ThumbnailAttachment
		if ( data.Sync ) then
			child:SetMaterial( vehicle:GetMaterial() )
			child:SetColor( vehicle:GetColor() )
			child:SetSkin( vehicle:GetSkin() )
			child:SetBodygroup( 0, 0 )
			for group = 1, math.min( child:GetNumBodyGroups(), vehicle:GetNumBodyGroups() ) - 1 do
				child:SetBodygroup( group, vehicle:GetBodygroup( group ) )
			end
		end
		-- SyncSubMaterials and SyncFunction only work together with Sync.
		if ( data.Sync and data.SyncSubMaterials ) then
			local childIndexes = {}
			for index, name in ipairs( child:GetMaterials() ) do
				childIndexes[name] = childIndexes[name] or {}
				table.insert( childIndexes[name], index - 1 )
			end
			for index, material in pairs( vehicleSubMaterials ) do
				for _, childIndex in ipairs( childIndexes[vehicleMaterials[index + 1] or ""] or {} ) do
					setSubMaterial( scene, child, childIndex, material or nil )
				end
			end
		end
		if ( data.Sync and isfunction( data.SyncFunction ) ) then
			local ok, err = pcall( data.SyncFunction, vehicle, child )
			if ( not ok ) then warn( "An attached model's SyncFunction failed on [%s]: %s", scene.Name, tostring( err ) ) end
		end
	end
end

-- Creates a component without a controller. A siren's number is looked up in the controller's
-- profile, so it is replaced with the siren's name for the length of the call. If the component
-- can't be created, what is left of it is removed.
local function createWithoutController( scene, component, create )
	local saved = {
		UseControllerModes = rawget( component, "UseControllerModes" ),
		Siren = rawget( component, "Siren" ),
	}
	if ( isnumber( component.Siren ) ) then
		local sirens = scene.Profile.Siren
		rawset( component, "Siren", istable( sirens ) and sirens[component.Siren] or "" )
	end
	local existing = {}
	for _, ent in ipairs( ents.FindByClass( "photon_entity" ) ) do existing[ent] = true end

	local ok, result = pcall( create )

	for key, value in pairs( saved ) do rawset( component, key, value ) end
	if ( not ok ) then
		for _, ent in ipairs( ents.FindByClass( "photon_entity" ) ) do
			if ( not existing[ent] ) then ent:Remove() end
		end
		error( result, 0 )
	end
	return result
end

-- Equivalent of the controller's SetupComponent.
local function setupComponent( scene, equipment, id )
	local data = equipment.Components[id]
	if ( not data ) then
		warn( "Unable to locate equipment component ID [%s] in [%s].", tostring( id ), scene.Name )
		return
	end
	local component = Photon2.GetComponent( data.Component )
	if ( not component ) then
		warn( "Component [%s] of [%s] could not be found.", tostring( data.Component ), scene.Name )
		return
	end

	local ent
	if ( component.IsVirtual ) then
		ent = createWithoutController( scene, component, function() return component:CreateOn( scene.Vehicle, nil ) end )
		scene.Virtual[#scene.Virtual + 1] = ent
	else
		-- The controller makes these only on the server.
		if ( data.OnServer ) then return end
		ent = createWithoutController( scene, component, function() return component:CreateForUI() end )
		addEntity( scene, ent.Entity )
		scene.PhotonEntities[#scene.PhotonEntities + 1] = ent
		ent.Entity:SetMoveType( MOVETYPE_NONE )
		ent.Entity:SetParent( scene.Vehicle )
		ent.EquipmentData = data
		-- Copied before the equipment's sub-materials replace the table.
		ent.Photon2ThumbnailSubMaterials = table.Copy( ent.SubMaterials or {} )
		if ( data.Name ) then
			ent.EquipmentName = data.Name
			scene.Named[data.Name] = ent
		end
		if ( data.Parent ) then
			ent.IsParentPending = true
			scene.PendingParents[ent] = data.Parent
		else
			ent:SetPropertiesFromEquipment()
		end
	end
	if ( not ent.IsParentPending ) then ent:ApplyModeUpdate() end
end

-- Equivalent of the controller's SetupProp.
local function setupProp( scene, equipment, id )
	local data = equipment.Props[id]
	if ( not data ) then
		warn( "Unable to locate prop ID [%s] in [%s].", tostring( id ), scene.Name )
		return
	end
	if ( data.OnServer ) then return end
	setmetatable( data, { __index = PhotonBaseEntity } )
	local ent = data:CreateForUI()
	addEntity( scene, ent )
	scene.PhotonEntities[#scene.PhotonEntities + 1] = ent
	ent:SetMoveType( MOVETYPE_NONE )
	ent:SetParent( scene.Vehicle )
	ent.EquipmentData = data
	ent.Photon2ThumbnailSubMaterials = table.Copy( ent.SubMaterials or {} )
	if ( data.Name ) then
		ent.EquipmentName = data.Name
		scene.Named[data.Name] = ent
	end
	if ( data.Parent ) then
		ent.IsParentPending = true
		scene.PendingParents[ent] = data.Parent
	else
		ent:SetPropertiesFromEquipment( data )
	end
end

-- Equivalent of the controller's SetupBodyGroup.
local function setupBodyGroup( scene, equipment, id )
	local data = equipment.BodyGroups[id]
	if ( not istable( data ) ) then
		warn( "Failed to set up equipment body group [%s] of [%s].", tostring( id ), scene.Name )
		return
	end
	local vehicle = scene.Vehicle
	local bodyGroup = data.BodyGroup
	if ( isstring( bodyGroup ) ) then bodyGroup = vehicle:FindBodygroupByName( bodyGroup ) end
	if ( ( not isnumber( bodyGroup ) ) or ( bodyGroup < 0 ) ) then
		warn( "Body group [%s] could not be found on [%s] (%s).", tostring( data.BodyGroup ), scene.Model, scene.Name )
		return
	end
	local value = data.Value
	if ( isstring( value ) ) then value = findBodyGroupOption( vehicle, bodyGroup, value ) end
	if ( not isnumber( value ) ) then
		warn( "Body group option [%s] could not be found in body group [%s] of [%s] (%s).", tostring( data.Value ), tostring( data.BodyGroup ), scene.Model, scene.Name )
		return
	end
	vehicle:SetBodygroup( bodyGroup, value )
end

-- Equivalent of the controller's SetupEquipmentProperties.
local function setupProperties( scene, equipment, id )
	local data = equipment.Properties[id]
	if ( not istable( data ) ) then return end
	if ( data.Skin ) then scene.Vehicle:SetSkin( data.Skin ) end
	if ( data.Color ) then scene.Vehicle:SetColor( data.Color ) end
end

-- Equivalent of the controller's SetupBone.
local function setupBone( scene, equipment, id )
	local data = equipment.Bones[id]
	if ( not istable( data ) ) then return end
	local vehicle = scene.Vehicle
	local bone = data.Bone
	if ( isstring( bone ) ) then bone = vehicle:LookupBone( bone ) end
	if ( not isnumber( bone ) ) then
		warn( "Bone [%s] could not be found on [%s] (%s).", tostring( data.Bone ), scene.Model, scene.Name )
		return
	end
	local scale = data.Scale or 1
	if ( isnumber( scale ) ) then scale = Vector( scale, scale, scale ) end
	vehicle:ManipulateBoneScale( bone, scale )
	vehicle:ManipulateBoneAngles( bone, data.Angles or angle_zero )
	vehicle:ManipulateBonePosition( bone, data.Position or vector_origin )
end

-- Equivalent of the controller's UpdateComponentPendingParents and UpdatePropPendingParents.
local function resolvePendingParents( scene )
	for ent, parentName in pairs( scene.PendingParents ) do
		local parent = scene.Named[parentName]
		if ( parent and IsValid( ent ) ) then
			ent:SetParent( parent )
			ent.IsParentPending = nil
			ent:SetPropertiesFromEquipment()
			if ( ent.ApplyModeUpdate ) then ent:ApplyModeUpdate() end
			scene.PendingParents[ent] = nil
		end
	end
end

-- Equivalent of the controller's AddEquipment, for one option.
local function addEquipment( scene, option )
	local equipment = scene.Profile.Equipment
	for _, id in ipairs( option.Components or {} ) do setupComponent( scene, equipment, id ) end
	for _, id in ipairs( option.Props or {} ) do setupProp( scene, equipment, id ) end
	for _, id in ipairs( option.BodyGroups or {} ) do setupBodyGroup( scene, equipment, id ) end
	for _, id in ipairs( option.SubMaterials or {} ) do
		local data = equipment.SubMaterials[id]
		if ( data ) then scene.EquipmentSubMaterials[#scene.EquipmentSubMaterials + 1] = data end
	end
	for _, id in ipairs( option.Properties or {} ) do setupProperties( scene, equipment, id ) end
	for _, id in ipairs( option.Bones or {} ) do setupBone( scene, equipment, id ) end
	resolvePendingParents( scene )
end

-- Sets the sub-materials in the same order as on a spawned vehicle.
local function finishScene( scene )
	local vehicle = scene.Vehicle

	-- The profile's, then the equipment's, then those of the virtual components' Sub elements.
	for index, material in pairs( scene.Profile.SubMaterials or {} ) do
		setSubMaterial( scene, vehicle, index, material )
	end
	for _, data in ipairs( scene.EquipmentSubMaterials ) do
		setSubMaterial( scene, vehicle, data.Id, data.Material )
	end
	for _, component in ipairs( scene.Virtual ) do
		recordSubElements( scene, vehicle, component )
	end

	-- The entity's own, then the equipment's, then those of its Sub elements.
	for _, ent in ipairs( scene.PhotonEntities ) do
		if ( IsValid( ent ) ) then
			for _, map in ipairs( { ent.Photon2ThumbnailSubMaterials or {}, ent.SubMaterials or {} } ) do
				for index, material in pairs( map ) do
					if ( isstring( index ) ) then index = ent:FindSubMaterialByName( index ) end
					setSubMaterial( scene, ent, index, material )
				end
			end
			recordSubElements( scene, ent, ent )
		end
	end

	for ent, parentName in pairs( scene.PendingParents ) do
		warn( "Equipment of [%s] waits for a parent named [%s] that is not in the default equipment.", scene.Name, tostring( parentName ) )
	end

	syncAttachments( scene )
end

-- Returns the reason a profile can't be rendered, or nil if it can.
---@param name string
---@return string? reason
---@return PhotonVehicle? profile
---@return string? model
---@return string? entityClass
function Thumbnail.CheckProfile( name )
	local profile = Photon2.GetVehicle( name )
	if ( not profile ) then return "no compiled profile by that name" end
	if ( profile.InvalidVehicle ) then
		return string.format( "its vehicle [%s] is not installed", tostring( profile.Target ) )
	end
	if ( scripted_ents.GetList()[profile.Target] ) then
		return string.format( "its target [%s] is a scripted entity (Glide, LVS), whose wheels are separate server-side entities", tostring( profile.Target ) )
	end
	local entry = list.GetForEdit( "Vehicles" )[profile.Target]
	if ( not istable( entry ) ) then
		return string.format( "there is no Vehicles list entry [%s]", tostring( profile.Target ) )
	end
	-- A Vehicles list entry may also spawn a scripted entity.
	if ( isstring( entry.Class ) and scripted_ents.GetList()[entry.Class] ) then
		return string.format( "its target [%s] spawns a scripted entity [%s] (Glide, LVS), whose wheels are separate server-side entities", tostring( profile.Target ), entry.Class )
	end
	local model = entry.Model
	if ( not modelInstalled( model ) ) then
		return string.format( "its model [%s] is missing", tostring( model ) )
	end
	return nil, profile, model, entry.Class
end

-- Builds the scene of a profile. Returns nil and the reason if that isn't possible.
---@param name string
---@return Photon2ThumbnailScene?
---@return string? reason
local function buildScene( name )
	local reason, profile, model, entityClass = Thumbnail.CheckProfile( name )
	if ( reason ) then return nil, reason end
	---@cast profile PhotonVehicle
	---@cast model string

	---@type Photon2ThumbnailScene
	local scene = {
		Name = name,
		Profile = profile,
		Model = model,
		EntityClass = entityClass,
		Entities = {},
		Attachments = {},
		Virtual = {},
		PhotonEntities = {},
		Named = {},
		PendingParents = {},
		EquipmentSubMaterials = {},
		SubMaterials = {},
		Extents = {},
	}

	local ok, err = pcall( function()
		local vehicle = ClientsideModel( model, RENDERGROUP_OPAQUE )
		if ( not IsValid( vehicle ) ) then error( "the vehicle model could not be created" ) end
		scene.Vehicle = vehicle
		addEntity( scene, vehicle )
		vehicle:SetPos( SCENE_ORIGIN )
		vehicle:SetAngles( angle_zero )
		vehicle:SetIK( false )

		-- The engine sets body group 3 to 1 when a prop_vehicle_jeep spawns, if it has more than one
		-- option.
		if ( ( scene.EntityClass == "prop_vehicle_jeep" ) and ( vehicle:GetBodygroupCount( 3 ) > 1 ) ) then
			vehicle:SetBodygroup( 3, 1 )
		end

		attachModels( scene )

		-- The first option of every category
		local selections = profile.EquipmentSelections
		if ( istable( selections ) ) then
			for categoryIndex = 1, table.maxn( selections ) do
				local category = selections[categoryIndex]
				local option = istable( category ) and istable( category.Map ) and category.Map[1]
				if ( istable( option ) ) then addEquipment( scene, option ) end
			end
		end

		finishScene( scene )
	end )

	if ( not ok ) then
		Thumbnail.RemoveScene( scene )
		return nil, "building the scene failed: " .. tostring( err )
	end

	return scene
end

-- Removes a scene's entities (the current scene if none is given).
---@param scene? Photon2ThumbnailScene
function Thumbnail.RemoveScene( scene )
	if ( ( scene == nil ) or ( scene == Thumbnail.Scene ) ) then
		scene = Thumbnail.Scene
		Thumbnail.Scene = nil
	end
	if ( not scene ) then return end
	scene.Removed = true
	for _, component in ipairs( scene.Virtual ) do
		pcall( component.RemoveVirtual, component )
	end
	-- Children are removed first. A removed entity stays valid until the next tick, and one with
	-- MergedBones would still try to follow its parent.
	for index = #scene.Entities, 1, -1 do
		local ent = scene.Entities[index]
		if ( IsValid( ent ) ) then
			ent.MergedBones = nil
			ent:Remove()
		end
	end
end

-- Returns the dynamic materials (!name) used by the scene that don't exist yet.
local function missingMaterials( scene )
	local missing = {}
	for _, map in pairs( scene.SubMaterials ) do
		for _, material in pairs( map ) do
			if ( material and ( string.sub( material, 1, 1 ) == "!" ) and Material( material ):IsError() ) then
				missing[#missing + 1] = material
			end
		end
	end
	return missing
end

--
-- Reflections
--

-- In lower case, so that a patch's keys match the ones they change.
local function lowerKeys( values )
	local result = {}
	for key, value in pairs( values ) do result[string.lower( key )] = value end
	return result
end

-- Reads a .vmt as a table, with a patch material's include, insert and replace applied.
local function readMaterialFile( path, depth )
	depth = depth or 0
	if ( depth > 8 ) then return nil end
	local text = file.Read( path, "GAME" )
	if ( not text ) then return nil end
	local values = util.KeyValuesToTable( text, false, true )
	if ( not istable( values ) ) then return nil end
	values = lowerKeys( values )
	if ( not isstring( values.include ) ) then return values end
	local base = readMaterialFile( values.include, depth + 1 )
	if ( not base ) then return nil end
	for _, section in ipairs( { values.insert, values.replace } ) do
		if ( istable( section ) ) then
			for key, value in pairs( section ) do base[string.lower( key )] = value end
		end
	end
	return base
end

local function asParameters( values )
	local result = {}
	for key, value in pairs( values ) do
		result[key] = istable( value ) and asParameters( value ) or tostring( value )
	end
	return result
end

local function isPng( value )
	if ( istable( value ) ) then value = value[1] end
	return isstring( value ) and string.EndsWith( string.lower( value ), ".png" )
end

-- The same as PhotonMaterial:GenerateCreationParameters, except that a .png texture is taken from
-- the material.
local function definitionParameters( source, parameters )
	local result = {}
	for key, value in pairs( parameters ) do
		if ( isPng( value ) ) then
			local texture = source:GetTexture( key )
			if ( texture ) then result[key] = texture:GetName() end
		elseif ( isvector( value ) ) then
			result[key] = "[" .. tostring( value ) .. "]"
		elseif ( isnumber( value ) ) then
			result[key] = value
		elseif ( istable( value ) ) then
			result[key] = definitionParameters( source, value )
		else
			result[key] = tostring( value )
		end
	end
	return result
end

-- Returns the parameters a material was made with, from its .vmt or its Photon definition.
-- GetKeyValues also returns the shader's defaults, and a copy made from those looks different.
local function sourceParameters( source )
	local name = source:GetName()
	local definitions = Photon2.Materials and Photon2.Materials.Index
	if ( istable( definitions ) ) then
		for _, definition in pairs( definitions ) do
			if ( ( definition.MaterialName == ( "!" .. name ) ) and istable( definition.Parameters ) ) then
				return definitionParameters( source, definition.Parameters )
			end
		end
	end
	local values = readMaterialFile( "materials/" .. name .. ".vmt" )
	return values and asParameters( values )
end

-- Returns the same text for tables with the same contents.
local function stableText( values )
	local keys = table.GetKeys( values )
	table.sort( keys, function( a, b ) return tostring( a ) < tostring( b ) end )
	local parts = {}
	for _, key in ipairs( keys ) do
		local value = values[key]
		parts[#parts + 1] = tostring( key ) .. "=" .. ( istable( value ) and ( "{" .. stableText( value ) .. "}" ) or tostring( value ) )
	end
	return table.concat( parts, ";" )
end

-- Checks the flags in the .vtf header, as a flat texture used as $envmap reflects nothing.
local TEXTUREFLAGS_ENVMAP = 0x4000
local cubemapChecks = {}
local function isCubemap( path )
	local result = cubemapChecks[path]
	if ( result == nil ) then
		result = false
		local handle = file.Open( "materials/" .. path .. ".vtf", "rb", "GAME" )
		if ( handle ) then
			if ( handle:Read( 3 ) == "VTF" ) then
				handle:Seek( 20 )
				result = bit.band( handle:ReadULong() or 0, TEXTUREFLAGS_ENVMAP ) ~= 0
			end
			handle:Close()
		end
		cubemapChecks[path] = result
	end
	return result
end

-- The setting's cubemap, or the engine's default if it is empty.
local function reflectionCubemap( settings )
	local cubemap = settings.ReflectionCubemap
	if ( ( not isstring( cubemap ) ) or ( cubemap == "" ) ) then return "engine/defaultcubemap" end
	if ( not isCubemap( cubemap ) ) then
		warnOnce( "The reflection cubemap [%s] is missing or not a cubemap: nothing reflects it.", cubemap )
	end
	return cubemap
end

local function isEnvironmentMapped( material )
	local envmap = material:GetString( "$envmap" )
	return isstring( envmap ) and ( string.lower( envmap ) == "env_cubemap" )
end

-- By name. A material made by CreateMaterial lasts until the game is closed.
Thumbnail.EnvironmentCopies = Thumbnail.EnvironmentCopies or {}

-- Returns a copy of a material that reflects a fixed cubemap instead of the map's, or nil if its
-- parameters are unknown. The name has a checksum of the parameters, so a material that changed gets
-- a new copy.
local function environmentCopy( source, cubemap )
	local params = sourceParameters( source )
	if ( not params ) then return nil end
	for key in pairs( params ) do
		if ( string.lower( key ) == "$envmap" ) then params[key] = nil end
	end
	local name = "ph2_thumbnail_env_" .. util.CRC( source:GetName() .. "\n" .. source:GetShader() .. "\n" .. stableText( params ) )

	local entry = Thumbnail.EnvironmentCopies[name]
	if ( entry ) then return entry, name end

	params["$envmap"] = cubemap
	local copy = CreateMaterial( name, source:GetShader(), params )
	entry = {
		Material = copy,
		Source = source:GetName(),
		Tint = copy:GetVector( "$envmaptint" ) or Vector( 1, 1, 1 ),
		Cubemap = cubemap,
		Strength = 1,
	}
	Thumbnail.EnvironmentCopies[name] = entry
	return entry, name
end

-- Sets the scene's materials, with copies in place of the ones that use env_cubemap.
local function applyMaterials( scene, settings )
	scene.Copies = {}
	for _, ent in ipairs( scene.Entities ) do
		if ( IsValid( ent ) ) then
			local map = scene.SubMaterials[ent] or {}
			local originals = ent:GetMaterials()
			for index = 0, #originals - 1 do
				local assigned = map[index]
				local material = Material( assigned or originals[index + 1] )
				local applied = assigned or nil
				if ( ( not material:IsError() ) and isEnvironmentMapped( material ) ) then
					local entry, name = environmentCopy( material, reflectionCubemap( settings ) )
					if ( entry ) then
						scene.Copies[entry] = true
						applied = "!" .. name
					else
						warnOnce( "No definition of %s found to copy: it reflects the map's cubemap.", material:GetName() )
					end
				end
				if ( applied or ( assigned == false ) ) then
					ent:SetSubMaterial( index, applied )
				end
			end
		end
	end
	scene.MaterialsApplied = true
end

-- Applies the reflection settings to the scene's copies.
local function updateReflections( scene, settings )
	local cubemap = reflectionCubemap( settings )
	local strength = tonumber( settings.ReflectionStrength ) or 1
	for entry in pairs( scene.Copies or {} ) do
		if ( ( entry.Cubemap ~= cubemap ) or ( entry.Strength ~= strength ) ) then
			entry.Material:SetTexture( "$envmap", cubemap )
			entry.Material:SetVector( "$envmaptint", entry.Tint * strength )
			entry.Cubemap = cubemap
			entry.Strength = strength
		end
	end
end

--
-- Rendering
--

local function getTarget( name, size, depth )
	return GetRenderTargetEx( "ph2_thumbnail_" .. name .. "_" .. size, size, size,
		RT_SIZE_LITERAL,
		depth and MATERIAL_RT_DEPTH_SEPARATE or MATERIAL_RT_DEPTH_NONE,
		-- Clamped, no mipmaps, no LOD. Bilinear, so that halving averages each 2x2 block.
		bit.bor( 4, 8, 256, 512 ), 0, IMAGE_FORMAT_RGBA8888 )
end

--[[
	The GPU reads textures as sRGB and blends them in linear light, but image editors blend
	the stored values. Materials with $gammacolorread and $linearwrite do the same.
--]]
local GAMMA_PARAMETERS = { ["$gammacolorread"] = 1, ["$linearwrite"] = 1 }

local function createMaterial( name, parameters, gamma )
	parameters["$ignorez"] = 1
	parameters["$vertexcolor"] = 1
	if ( gamma ) then table.Merge( parameters, GAMMA_PARAMETERS ) end
	return CreateMaterial( name, "UnlitGeneric", parameters )
end

-- Opaque materials that draw a render target
local targetMaterials = {}
---@param target ITexture
---@param linear? boolean Filter in linear light rather than on the stored values.
local function targetMaterial( target, linear )
	local name = target:GetName()
	local key = ( linear and "linear_" or "gamma_" ) .. name
	local material = targetMaterials[key]
	if ( not material ) then
		material = createMaterial( "ph2_thumbnail_" .. key, { ["$basetexture"] = name }, not linear )
		targetMaterials[key] = material
	end
	material:SetTexture( "$basetexture", target )
	return material
end

-- White, for flat shapes that blend on the stored values
local flatMaterial
local function getFlatMaterial()
	if ( not flatMaterial ) then
		flatMaterial = createMaterial( "ph2_thumbnail_flat", { ["$basetexture"] = "vgui/white", ["$translucent"] = 1, ["$vertexalpha"] = 1 }, true )
	end
	return flatMaterial
end

-- Returns a material that draws an image from materials/ in 2D, or nil if it doesn't exist. It has to
-- be made with the name of the image's texture as $basetexture: with another one and SetTexture(), it
-- samples a single alpha for the whole image.
local imageMaterials = {}
---@param path string
---@return IMaterial?
local function imageMaterial( path )
	local material = imageMaterials[path]
	if ( material == nil ) then
		local lower = string.lower( path )
		if ( string.EndsWith( lower, ".png" ) or string.EndsWith( lower, ".jpg" ) ) then
			local source = Material( path, "smooth mips" )
			local texture = ( not source:IsError() ) and source:GetTexture( "$basetexture" )
			if ( ( not texture ) or texture:IsError() ) then
				material = false
			else
				material = createMaterial( "ph2_thumbnail_layer_" .. util.CRC( lower ), { ["$basetexture"] = texture:GetName(), ["$translucent"] = 1, ["$vertexalpha"] = 1 }, true )
			end
		else
			local source = Material( path )
			material = ( not source:IsError() ) and source or false
		end
		imageMaterials[path] = material
	end
	return material or nil
end

-- Returns the material that draws a render target of the preview.
---@param which "Large" | "Icon"
---@param size? integer
function Thumbnail.GetPreviewMaterial( which, size )
	if ( which == "Large" ) then
		return targetMaterial( getTarget( "preview", PREVIEW_SIZE, false ) )
	end
	return targetMaterial( getTarget( "preview", ICON_SIZES[size] and size or OUTPUT_SIZE, false ) )
end

-- What a render has opened, to close it again if the render fails.
local pushedTargets = 0
local openCameras = {}

local function pushTarget( target )
	render.PushRenderTarget( target )
	pushedTargets = pushedTargets + 1
end

local function popTarget()
	render.PopRenderTarget()
	pushedTargets = pushedTargets - 1
end

local function startCamera( data )
	cam.Start( data )
	openCameras[#openCameras + 1] = data.type
end

local function endCamera()
	local kind = table.remove( openCameras )
	if ( kind == "2D" ) then cam.End2D() else cam.End3D() end
end

-- Refract materials sample the engine's copy of the screen. It is replaced with a copy of the scene
-- during a render, and restored afterwards.
local refractSaved = false

local function refractBackup()
	local refract = render.GetPowerOfTwoTexture()
	local width, height = refract:Width(), refract:Height()
	return GetRenderTargetEx( "ph2_thumbnail_refract_" .. width .. "x" .. height, width, height,
		RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_NONE, bit.bor( 4, 8, 256, 512 ), 0, IMAGE_FORMAT_RGBA8888 )
end

local function refractFromTarget()
	if ( not refractSaved ) then
		render.CopyTexture( render.GetPowerOfTwoTexture(), refractBackup() )
		refractSaved = true
	end
	render.UpdateRefractTexture()
end

local function restoreRefract()
	if ( not refractSaved ) then return end
	render.CopyTexture( refractBackup(), render.GetPowerOfTwoTexture() )
	refractSaved = false
end

-- Runs a function with fog off and tone mapping at 1, and restores every render state, even if the
-- function fails.
local function withRenderState( fn )
	local fogMode = render.GetFogMode()
	local red, green, blue = render.GetColorModulation()
	local blend = render.GetBlend()
	local toneMapping = render.GetToneMappingScaleLinear()
	render.FogMode( MATERIAL_FOG_NONE )
	render.SetToneMappingScaleLinear( Vector( 1, 1, 1 ) )
	render.SetColorModulation( 1, 1, 1 )
	render.SetBlend( 1 )
	pushedTargets = 0
	openCameras = {}

	local ok, result = pcall( fn )

	while ( #openCameras > 0 ) do endCamera() end
	while ( pushedTargets > 0 ) do popTarget() end
	restoreRefract()
	render.SetLocalModelLights( {} )
	render.SuppressEngineLighting( false )
	render.OverrideBlend( false )
	render.SetToneMappingScaleLinear( toneMapping )
	render.SetColorModulation( red, green, blue )
	render.SetBlend( blend )
	render.FogMode( fogMode )

	if ( not ok ) then error( result, 0 ) end
	return result
end

-- Returns a direction as seen from the vehicle: yaw 0 is its left side (-X; the vehicle faces +Y),
-- and positive is towards the front.
local function directionAround( yaw, pitch )
	yaw, pitch = math.rad( yaw ), math.rad( pitch )
	return Vector( -math.cos( yaw ) * math.cos( pitch ), math.sin( yaw ) * math.cos( pitch ), math.sin( pitch ) )
end

local function cameraAngles( settings )
	return ( -directionAround( settings.CameraYaw, settings.CameraPitch ) ):Angle()
end

local function applyLighting( scene, settings )
	render.SuppressEngineLighting( true )
	local tint = settings.AmbientColor
	local red, green, blue = tint.r / 255, tint.g / 255, tint.b / 255
	-- The ambient cube is in world directions; the vehicle stands at Angle( 0, 0, 0 ).
	local cube = {
		[0] = settings.AmbientRight,
		[1] = settings.AmbientLeft,
		[2] = settings.AmbientFront,
		[3] = settings.AmbientRear,
		[4] = settings.AmbientTop,
		[5] = settings.AmbientBottom,
	}
	render.ResetModelLighting( 0, 0, 0 )
	for direction = 0, 5 do
		local value = cube[direction]
		render.SetModelLighting( direction, value * red, value * green, value * blue )
	end

	local lights = {}
	for index = 1, 4 do
		local prefix = "Light" .. index
		if ( settings[prefix .. "Enabled"] ) then
			local color = settings[prefix .. "Color"]
			local from = directionAround( settings[prefix .. "Yaw"], settings[prefix .. "Pitch"] )
			-- Every light is a point light. Directional ones are placed far away, as the shading of a
			-- real directional light depends on where the player is.
			local distance = ( settings[prefix .. "Type"] == "Point" ) and settings[prefix .. "Distance"] or DIRECTIONAL_DISTANCE
			lights[#lights + 1] = {
				type = MATERIAL_LIGHT_POINT,
				color = Vector( color.r, color.g, color.b ) * ( settings[prefix .. "Intensity"] / 255 ),
				pos = scene.Center + from * distance,
				constantFalloff = 1,
				linearFalloff = 0,
				quadraticFalloff = 0,
				range = 0,
			}
		end
	end
	render.SetLocalModelLights( lights )
end

-- Bones and poses ease towards their targets, so they are moved there at once. A bone that rotates
-- or sweeps keeps moving.
local function settleElements( scene )
	local components = {}
	for _, ent in ipairs( scene.PhotonEntities ) do
		if ( IsValid( ent ) ) then components[#components + 1] = ent end
	end
	table.Add( components, scene.Virtual )
	for _, component in ipairs( components ) do
		for _, element in pairs( component.Elements or {} ) do
			if ( istable( element ) and IsValid( element.Parent ) ) then
				if ( element.Class == "Bone" ) then
					if ( element.IsActivated and ( element.Activity == "Fixed" ) and element.InTransit ) then
						element.Value = element.Target
						element.InTransit = false
						element:DoPreRender()
					end
				elseif ( element.Class == "Pose" ) then
					if ( isnumber( element.Target ) and ( element.Value ~= element.Target ) ) then
						element.Value = element.Target
						element:DoPreRender()
					end
				end
			end
		end
	end
end

local function applyPose( scene, settings )
	local vehicle = scene.Vehicle
	for _, name in ipairs( WHEEL_HEIGHTS_FRONT ) do vehicle:SetPoseParameter( name, settings.WheelHeightFront ) end
	for _, name in ipairs( WHEEL_HEIGHTS_REAR ) do vehicle:SetPoseParameter( name, settings.WheelHeightRear ) end
	for _, name in ipairs( WHEEL_SPINS ) do vehicle:SetPoseParameter( name, 0 ) end
	vehicle:SetPoseParameter( "vehicle_steer", 0 )
	vehicle:InvalidateBoneCache()
	vehicle:SetupBones()
	-- Parts with MergedBones normally follow their parent from a Think hook, so they would be drawn
	-- where it was on the last Think. Parents come before their children in the list.
	for _, ent in ipairs( scene.Entities ) do
		if ( IsValid( ent ) and ( ent ~= vehicle ) ) then
			if ( ent.MergedBones and isfunction( ent.UpdateMergedBones ) ) then pcall( ent.UpdateMergedBones, ent ) end
			ent:InvalidateBoneCache()
			ent:SetupBones()
		end
	end
end

-- Returns an entity's render bounds in the world.
local function entityBox( ent )
	local mins, maxs = ent:GetRenderBounds()
	local low, high
	for corner = 0, 7 do
		local point = ent:LocalToWorld( Vector(
			( bit.band( corner, 1 ) > 0 ) and maxs.x or mins.x,
			( bit.band( corner, 2 ) > 0 ) and maxs.y or mins.y,
			( bit.band( corner, 4 ) > 0 ) and maxs.z or mins.z ) )
		if ( not low ) then
			low, high = Vector( point ), Vector( point )
		else
			low.x, low.y, low.z = math.min( low.x, point.x ), math.min( low.y, point.y ), math.min( low.z, point.z )
			high.x, high.y, high.z = math.max( high.x, point.x ), math.max( high.y, point.y ), math.max( high.z, point.z )
		end
	end
	return low, high
end

-- Returns the center and radius of the scene. Entities that reach far outside of the vehicle's
-- bounds are ignored, as some models hide a part by moving its bones far away.
local function sceneBounds( scene )
	local low, high = entityBox( scene.Vehicle )
	local vehicleCenter = ( low + high ) / 2
	local limit = ( high - low ):Length() / 2 * 3
	for _, ent in ipairs( scene.Entities ) do
		if ( drawn( ent ) and ( ent ~= scene.Vehicle ) ) then
			local entLow, entHigh = entityBox( ent )
			if ( ( entLow:Distance( vehicleCenter ) <= limit ) and ( entHigh:Distance( vehicleCenter ) <= limit ) ) then
				low.x, low.y, low.z = math.min( low.x, entLow.x ), math.min( low.y, entLow.y ), math.min( low.z, entLow.z )
				high.x, high.y, high.z = math.max( high.x, entHigh.x ), math.max( high.y, entHigh.y ), math.max( high.z, entHigh.z )
			end
		end
	end
	return ( low + high ) / 2, ( high - low ):Length() / 2
end

-- Draws every opaque mesh, then the translucent ones from back to front.
---@param view { Origin: Vector, Angles: Angle, Size: number, Half: number, Fov: number, ZNear: number, ZFar: number }
local function drawScene( scene, settings, view )
	local data = {
		type = "3D",
		x = 0, y = 0, w = view.Size, h = view.Size,
		origin = view.Origin,
		angles = view.Angles,
		znear = view.ZNear,
		zfar = view.ZFar,
		aspect = 1,
	}
	if ( view.Fov > 0 ) then
		data.fov = view.Fov
	else
		-- Top is negative, or the image would be upside down.
		data.ortho = { left = -view.Half, right = view.Half, top = -view.Half, bottom = view.Half }
	end
	startCamera( data )
	applyLighting( scene, settings )
	scene.Vehicle:SetupBones()

	local entities = scene.Entities
	for index = 1, #entities do
		local ent = entities[index]
		if ( drawn( ent ) ) then ent:DrawModel( DRAW_OPAQUE ) end
	end

	local forward = view.Angles:Forward()
	local order = {}
	for index = 1, #entities do
		local ent = entities[index]
		if ( drawn( ent ) ) then
			order[#order + 1] = { Entity = ent, Depth = ( ent:WorldSpaceCenter() - view.Origin ):Dot( forward ) }
		end
	end
	table.sort( order, function( a, b ) return a.Depth > b.Depth end )
	refractFromTarget()
	for index = 1, #order do
		order[index].Entity:DrawModel( DRAW_TRANSLUCENT )
	end

	render.SetLocalModelLights( {} )
	render.SuppressEngineLighting( false )
	endCamera()
end

-- Returns the first and last column and row that aren't the clear color, or nil if there are none.
local function scanSilhouette( size, key )
	render.CapturePixels()
	local readPixel = render.ReadPixel
	local function covered( x, y )
		local r, g, b = readPixel( x, y )
		return ( r ~= key ) or ( g ~= key ) or ( b ~= key )
	end

	local top
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			if ( covered( x, y ) ) then top = y break end
		end
		if ( top ) then break end
	end
	if ( not top ) then return nil end

	local bottom
	for y = size - 1, top, -1 do
		for x = 0, size - 1 do
			if ( covered( x, y ) ) then bottom = y break end
		end
		if ( bottom ) then break end
	end

	local left
	for x = 0, size - 1 do
		for y = top, bottom do
			if ( covered( x, y ) ) then left = x break end
		end
		if ( left ) then break end
	end

	local right
	for x = size - 1, left, -1 do
		for y = top, bottom do
			if ( covered( x, y ) ) then right = x break end
		end
		if ( right ) then break end
	end

	return left, right, top, bottom
end

-- Measures the scene's silhouette, in world units from its center. The scene is drawn over black and
-- over white, and a pixel is only background if it is the clear color in both.
local function measureExtents( scene, settings, angles )
	local target = getTarget( "measure", MEASURE_SIZE, true )
	local half = scene.Radius * 1.1
	for _ = 1, 4 do
		local view = {
			Origin = scene.Center - angles:Forward() * ( half * 4 ),
			Angles = angles,
			Size = MEASURE_SIZE,
			Half = half,
			Fov = 0,
			ZNear = 1,
			ZFar = half * 8,
		}
		local left, right, top, bottom
		for _, key in ipairs( { 0, 255 } ) do
			pushTarget( target )
			render.Clear( key, key, key, 255, true, true )
			drawScene( scene, settings, view )
			local x0, x1, y0, y1 = scanSilhouette( MEASURE_SIZE, key )
			popTarget()
			if ( x0 ) then
				left, right = math.min( left or x0, x0 ), math.max( right or x1, x1 )
				top, bottom = math.min( top or y0, y0 ), math.max( bottom or y1, y1 )
			end
		end
		if ( not left ) then return nil end
		local edge = MEASURE_SIZE - 1
		if ( ( left > 0 ) and ( top > 0 ) and ( right < edge ) and ( bottom < edge ) ) then
			local pixel = half * 2 / MEASURE_SIZE
			return {
				Left = -half + left * pixel,
				Right = -half + ( right + 1 ) * pixel,
				Top = half - top * pixel,
				Bottom = half - ( bottom + 1 ) * pixel,
			}
		end
		-- Something reaches the edge: look again with more room.
		half = half * 1.5
	end
	return nil
end

-- Returns where the camera goes for the icon, further away if the vehicle wouldn't fit.
local function computeFrame( scene, settings, angles, extents )
	local scale = math.max( tonumber( settings.Scale ) or DEFAULTS.Scale, 0.01 )
	local margin = math.Clamp( settings.Margin, 0, OUTPUT_SIZE / 2 - 1 )
	-- The ground is the bottom edge of the ground line's row.
	local ground = math.Clamp( settings.GroundLine, 1, OUTPUT_SIZE - 1 ) + 1
	local width = extents.Right - extents.Left
	local height = extents.Top - extents.Bottom
	local fit = math.max( scale, width / ( OUTPUT_SIZE - 2 * margin ), height / math.max( ground - margin, 1 ) )
	local half = OUTPUT_SIZE / 2 * fit
	local across = ( extents.Left + extents.Right ) / 2
	local up = extents.Bottom + ground * fit - half
	return {
		Angles = angles,
		Scale = fit,
		Shrunk = fit > scale * 1.0001,
		Half = half,
		Center = scene.Center + angles:Right() * across + angles:Up() * up,
		Ground = ground,
		WidthPixels = width / fit,
		HeightPixels = height / fit,
	}
end

-- Returns the camera for a target of the given size. A perspective camera is moved back far enough to
-- frame the same area.
local function frameView( scene, settings, frame, size )
	local fov = math.Clamp( tonumber( settings.FieldOfView ) or 0, 0, 170 )
	local distance
	if ( fov > 0 ) then
		distance = frame.Half / math.tan( math.rad( fov ) / 2 )
	else
		distance = scene.Radius * 4
	end
	return {
		Origin = frame.Center - frame.Angles:Forward() * distance,
		Angles = frame.Angles,
		Size = size,
		Half = frame.Half,
		Fov = fov,
		ZNear = math.max( 1, distance - scene.Radius * 2 ),
		ZFar = distance + scene.Radius * 2,
	}
end

-- Draws the backdrop color, the logo and the vignette.
local function drawBackdrop( settings, size )
	local color = settings.BackdropColor
	surface.SetMaterial( getFlatMaterial() )
	surface.SetDrawColor( color.r, color.g, color.b, 255 )
	surface.DrawTexturedRect( 0, 0, size, size )

	if ( settings.Logo ) then
		local logo = imageMaterial( LOGO_IMAGE )
		if ( logo ) then
			surface.SetMaterial( logo )
			surface.SetDrawColor( 255, 255, 255, 255 )
			surface.DrawTexturedRect( 0, 0, size, size )
		else
			warnOnce( "The logo image materials/%s is missing.", LOGO_IMAGE )
		end
	end

	local strength = math.Clamp( settings.VignetteStrength, 0, 1 )
	local width = math.Clamp( settings.VignetteWidth, 0, 0.5 )
	local band = math.floor( width * size )
	if ( ( strength <= 0 ) or ( band < 1 ) ) then return end
	local curve = math.max( settings.VignetteExponent, 0.01 )

	-- Multiply: the destination times the drawn color.
	surface.SetMaterial( getFlatMaterial() )
	render.OverrideBlend( true, BLEND_DST_COLOR, BLEND_ZERO, BLENDFUNC_ADD )
	for index = 0, band - 1 do
		local distance = ( index + 0.5 ) / size
		local factor = 1 - strength * ( 1 - distance / width ) ^ curve
		local value = math.Round( math.Clamp( factor, 0, 1 ) * 255 )
		surface.SetDrawColor( value, value, value, 255 )
		surface.DrawTexturedRect( index, 0, 1, size )
		surface.DrawTexturedRect( size - 1 - index, 0, 1, size )
		surface.DrawTexturedRect( 0, index, size, 1 )
		surface.DrawTexturedRect( 0, size - 1 - index, size, 1 )
	end
	render.OverrideBlend( false )
end

local SHADOW_RINGS = 16
local SHADOW_SEGMENTS = 48

local function drawEllipse( x, y, radiusX, radiusY )
	local points = {}
	for index = 0, SHADOW_SEGMENTS - 1 do
		-- Clockwise on screen, as DrawPoly wants.
		local angle = index / SHADOW_SEGMENTS * math.pi * 2
		points[#points + 1] = { x = x + math.cos( angle ) * radiusX, y = y + math.sin( angle ) * radiusY }
	end
	surface.DrawPoly( points )
end

-- Draws a soft ellipse on the ground line, as rings that each darken it a little.
local function drawShadow( settings, frame, factor )
	local opacity = math.Clamp( settings.ShadowOpacity, 0, 1 )
	local height = math.max( settings.ShadowHeight, 0 )
	if ( ( opacity <= 0 ) or ( height <= 0 ) ) then return end
	local softness = math.Clamp( settings.ShadowSoftness, 0, 1 )
	local radiusX = frame.WidthPixels * math.max( settings.ShadowLength, 0 ) / 2 * factor
	local radiusY = height / 2 * factor
	local x = OUTPUT_SIZE / 2 * factor
	local y = ( frame.Ground + settings.ShadowOffset ) * factor
	local alpha = 1 - ( 1 - opacity ) ^ ( 1 / SHADOW_RINGS )
	surface.SetMaterial( getFlatMaterial() )
	surface.SetDrawColor( 0, 0, 0, math.max( 1, math.Round( alpha * 255 ) ) )
	for ring = 0, SHADOW_RINGS - 1 do
		local size = 1 - softness * ring / SHADOW_RINGS
		drawEllipse( x, y, radiusX * size, radiusY * size )
	end
end

local function drawOverlay( settings, size )
	local path = settings.OverlayImage
	if ( ( not isstring( path ) ) or ( path == "" ) ) then return end
	local material = imageMaterial( path )
	if ( not material ) then return end
	local factor = size / OUTPUT_SIZE
	local width = settings.OverlayWidth * factor
	local height = width * material:Height() / math.max( material:Width(), 1 )
	surface.SetMaterial( material )
	surface.SetDrawColor( 255, 255, 255, 255 )
	surface.DrawTexturedRect( settings.OverlayX * factor - width / 2, settings.OverlayY * factor - height / 2, width, height )
end

-- Draws a target into another of the same size, or of half its size.
local function downsample( source, target, linear )
	pushTarget( target )
	render.SetMaterial( targetMaterial( source, linear ) )
	render.DrawScreenQuad()
	popTarget()
end

--[[
	Sharpening is an unsharp mask: icon + amount * ( icon - blur ). A target can't hold
	negative values, so the difference is split in two parts, which are added and subtracted.

	A $color of up to 1 is read as sRGB, and one above 1 as linear. An amount over 1 is split
	into passes of at most 1.
--]]
local passMaterials = {}
local function passMaterial( source )
	local name = source:GetName()
	local material = passMaterials[name]
	if ( not material ) then
		material = createMaterial( "ph2_thumbnail_pass_" .. name, { ["$basetexture"] = name }, true )
		passMaterials[name] = material
	end
	material:SetTexture( "$basetexture", source )
	return material
end

local function linearToSrgb( value )
	if ( value <= 0.0031308 ) then return value * 12.92 end
	return 1.055 * value ^ ( 1 / 2.4 ) - 0.055
end

-- Draws a target over another of the same size. Shift is in texels, and factor is at most 1.
local function drawPass( source, target, shift, factor, blendFunc )
	local material = passMaterial( source )
	local transform = Matrix()
	if ( shift ) then
		transform:SetTranslation( Vector( shift / source:Width(), shift / source:Height(), 0 ) )
	end
	material:SetMatrix( "$basetexturetransform", transform )
	local scale = linearToSrgb( math.Clamp( factor or 1, 0, 1 ) )
	material:SetVector( "$color", Vector( scale, scale, scale ) )
	pushTarget( target )
	if ( blendFunc ) then
		-- The target's alpha is kept.
		render.OverrideBlend( true, BLEND_ONE, BLEND_ONE, blendFunc, BLEND_ZERO, BLEND_ONE, BLENDFUNC_ADD )
	end
	render.SetMaterial( material )
	render.DrawScreenQuad()
	if ( blendFunc ) then render.OverrideBlend( false ) end
	popTarget()
end

local function sharpen( target, amount )
	amount = math.Clamp( tonumber( amount ) or 0, 0, 2 )
	if ( amount <= 0 ) then return end
	local size = target:Width()
	local shifted, blur, negative = getTarget( "sharpen_a", size, false ), getTarget( "sharpen_b", size, false ), getTarget( "sharpen_c", size, false )
	drawPass( target, shifted, 0.5 )
	drawPass( shifted, blur, -0.5 )
	-- shifted becomes max( icon - blur, 0 ), negative max( blur - icon, 0 ).
	drawPass( target, shifted )
	drawPass( blur, shifted, nil, 1, BLENDFUNC_REVERSE_SUBTRACT )
	drawPass( blur, negative )
	drawPass( target, negative, nil, 1, BLENDFUNC_REVERSE_SUBTRACT )
	local passes = math.ceil( amount )
	for _ = 1, passes do
		drawPass( shifted, target, nil, amount / passes, BLENDFUNC_ADD )
		drawPass( negative, target, nil, amount / passes, BLENDFUNC_REVERSE_SUBTRACT )
	end
end

local function supersample( settings )
	local factor = tonumber( settings.Supersample )
	if ( ( factor == 2 ) or ( factor == 4 ) or ( factor == 8 ) ) then return factor end
	return 4
end

-- Returns the scene's camera and framing, which are cached for each camera and wheel pose.
local function sceneFrame( scene, settings )
	if ( not scene.Center ) then
		scene.Center, scene.Radius = sceneBounds( scene )
	end
	local angles = cameraAngles( settings )
	local key = string.format( "%g|%g|%g|%g", settings.CameraYaw, settings.CameraPitch, settings.WheelHeightFront, settings.WheelHeightRear )
	local extents = scene.Extents[key]
	if ( not extents ) then
		extents = measureExtents( scene, settings, angles )
		if ( not extents ) then error( "nothing of the vehicle is visible", 0 ) end
		scene.Extents[key] = extents
	end
	return computeFrame( scene, settings, angles, extents )
end

-- Renders the scene into the preview and icon targets. Call in a render hook.
---@return table frame
local function renderScene( scene, settings, previewTarget, iconTarget, smallTarget )
	return withRenderState( function()
		if ( not scene.MaterialsApplied ) then applyMaterials( scene, settings ) end
		updateReflections( scene, settings )
		settleElements( scene )
		applyPose( scene, settings )
		local frame = sceneFrame( scene, settings )

		local factor = supersample( settings )
		local size = OUTPUT_SIZE * factor
		local target = getTarget( "scene", size, true )
		pushTarget( target )
		render.Clear( 255, 255, 255, 255, true, true )
		startCamera( { type = "2D", x = 0, y = 0, w = size, h = size } )
		drawBackdrop( settings, size )
		drawShadow( settings, frame, factor )
		endCamera()
		render.ClearDepth()
		drawScene( scene, settings, frameView( scene, settings, frame, size ) )
		popTarget()

		-- Halved down to the preview size, where the overlay is added, and then to the icon.
		local linear = ( settings.Filter == "Linear" )
		local source, sourceSize = target, size
		while ( sourceSize > PREVIEW_SIZE * 2 ) do
			sourceSize = sourceSize / 2
			local half = getTarget( "half", sourceSize, false )
			downsample( source, half, linear )
			source = half
		end
		downsample( source, previewTarget, linear )

		pushTarget( previewTarget )
		startCamera( { type = "2D", x = 0, y = 0, w = PREVIEW_SIZE, h = PREVIEW_SIZE } )
		drawOverlay( settings, PREVIEW_SIZE )
		endCamera()
		popTarget()

		downsample( previewTarget, iconTarget, linear )
		if ( smallTarget ) then downsample( iconTarget, smallTarget, linear ) end
		-- Sharpened at the size that is written.
		sharpen( smallTarget or iconTarget, settings.Sharpen )
		return frame
	end )
end

-- Writes a square target as a PNG under data/. Call in a render hook.
local function writePng( target, size, path )
	withRenderState( function()
		pushTarget( target )
		local data = render.Capture( { format = "png", x = 0, y = 0, w = size, h = size, alpha = false } )
		popTarget()
		if ( not data ) then error( "the render could not be captured", 0 ) end
		file.Write( path, data )
	end )
end

--
-- Jobs run as coroutines, one at a time, as rendering takes several frames. They are resumed
-- from Think to create entities, which isn't possible in a render hook, and from PostRender to
-- render.
--

local queue = {}
local active

local function waitFrames( count )
	for _ = 1, count or 1 do coroutine.yield( "frame" ) end
end

local function waitRender()
	coroutine.yield( "render" )
end

local function checkScene( scene )
	if ( not sceneValid( scene ) ) then error( "the scene was removed", 0 ) end
end

-- Returns the scene of a profile once its dynamic materials are ready, or nil and the reason it
-- can't be built.
local function prepareScene( name )
	local scene = Thumbnail.Scene
	if ( scene and ( scene.Name == name ) and ( not scene.Stale ) and sceneValid( scene ) and scene.Ready ) then
		return scene
	end
	Thumbnail.RemoveScene()
	local reason
	scene, reason = buildScene( name )
	if ( not scene ) then return nil, reason end
	Thumbnail.Scene = scene

	-- Static bones and bone following are set up on the next tick.
	waitFrames( 2 )
	checkScene( scene )

	-- Liveries are dynamic materials, which are made asynchronously.
	local started = SysTime()
	while ( true ) do
		local missing = missingMaterials( scene )
		if ( #missing == 0 ) then break end
		if ( SysTime() - started > MATERIAL_TIMEOUT ) then
			warn( "[%s] is rendered without materials that do not exist after %d seconds: %s", name, MATERIAL_TIMEOUT, table.concat( missing, ", " ) )
			break
		end
		waitFrames( 1 )
		checkScene( scene )
	end

	settleElements( scene )
	scene.Ready = true
	return scene
end

-- Returns the render targets of a set ("preview" or "output").
local function renderTargets( set, iconSize )
	local small = ( iconSize == 128 ) and getTarget( set, 128, false ) or nil
	return getTarget( set, PREVIEW_SIZE, false ), getTarget( set, OUTPUT_SIZE, false ), small
end

local function describeFrame( name, frame, settings )
	if ( frame.Shrunk ) then
		return string.format( "[%s] is too big for the margins at %g units per pixel, so it is drawn at %.3f.", name, settings.Scale, frame.Scale )
	end
end

-- Renders a profile and writes its icon. Returns true and the path, or false and the reason.
---@param settings? table
---@param path? string
local function generateOne( name, settings, path )
	settings = settings or Thumbnail.Settings
	local scene, reason = prepareScene( name )
	if ( not scene ) then return false, reason end
	waitRender()
	checkScene( scene )
	local iconSize = Thumbnail.GetIconSize( settings )
	local previewTarget, iconTarget, smallTarget = renderTargets( "output", iconSize )
	path = path or ( OUTPUT_FOLDER .. "/" .. name .. ".png" )
	file.CreateDir( string.GetPathFromFilename( path ) )
	local ok, result = pcall( function()
		local frame = renderScene( scene, settings, previewTarget, iconTarget, smallTarget )
		writePng( smallTarget or iconTarget, iconSize, path )
		return frame
	end )
	if ( not ok ) then return false, tostring( result ) end
	local note = describeFrame( name, result, settings )
	if ( note ) then report( "%s", note ) end
	return true, path, result
end

local function previewJob()
	local name = Thumbnail.PreviewName
	if ( not name ) then return end
	local scene, reason = prepareScene( name )
	if ( not scene ) then
		Thumbnail.PreviewResult = { Name = name, Error = reason }
		Thumbnail.PreviewVersion = ( Thumbnail.PreviewVersion or 0 ) + 1
		return
	end
	waitRender()
	checkScene( scene )
	local settings = Thumbnail.Settings
	local iconSize = Thumbnail.GetIconSize( settings )
	local previewTarget, iconTarget, smallTarget = renderTargets( "preview", iconSize )
	local ok, frame = pcall( renderScene, scene, settings, previewTarget, iconTarget, smallTarget )
	Thumbnail.PreviewResult = ok and { Name = name, Frame = frame, IconSize = iconSize, Note = describeFrame( name, frame, settings ) } or { Name = name, Error = tostring( frame ) }
	Thumbnail.PreviewVersion = ( Thumbnail.PreviewVersion or 0 ) + 1
end

local function finishJob( job, ... )
	if ( job.Callback ) then
		local ok, err = pcall( job.Callback, ... )
		if ( not ok ) then warn( "A thumbnail callback failed: %s", tostring( err ) ) end
	end
end

local function generateJob( job )
	Thumbnail.Status = "Generating " .. job.Name
	local ok, result = generateOne( job.Name, job.Settings, job.Path )
	if ( ok ) then
		report( "Wrote data/%s", result )
	else
		report( "Skipped [%s]: %s", job.Name, result )
	end
	if ( Thumbnail.PreviewActive and ( Thumbnail.PreviewName ~= job.Name ) ) then Thumbnail.PreviewPending = true end
	finishJob( job, ok, result )
end

local function generateAllJob( job )
	local names = Thumbnail.GetProfileNames()
	local written, skipped = {}, {}
	report( "Generating %d profiles into data/%s/", #names, OUTPUT_FOLDER )
	for index, name in ipairs( names ) do
		Thumbnail.Status = string.format( "Generating %d of %d: %s", index, #names, name )
		local ok, result = generateOne( name )
		if ( ok ) then
			written[#written + 1] = name
			report( "Wrote data/%s", result )
		else
			skipped[#skipped + 1] = { Name = name, Reason = result }
			report( "Skipped [%s]: %s", name, result )
		end
		waitFrames( FRAMES_BETWEEN )
	end
	report( "Generate All: wrote %d, skipped %d.", #written, #skipped )
	Thumbnail.LastRun = { Written = written, Skipped = skipped, Time = os.time() }
	-- The window's vehicle was replaced, so show it again.
	if ( Thumbnail.PreviewActive ) then Thumbnail.PreviewPending = true end
	finishJob( job, written, skipped )
end

-- Removes the hooks when there is nothing left to do.
local function removeHooks()
	hook.Remove( "Think", HOOK_ID )
	hook.Remove( "PostRender", HOOK_ID )
end

local function startNext()
	local job = table.remove( queue, 1 )
	if ( not job ) then
		if ( not Thumbnail.PreviewPending ) then return false end
		Thumbnail.PreviewPending = false
		if ( not Thumbnail.PreviewName ) then return false end
		job = { Kind = "Preview" }
	end
	local run
	if ( job.Kind == "Generate" ) then
		run = function() generateJob( job ) end
	elseif ( job.Kind == "GenerateAll" ) then
		run = function() generateAllJob( job ) end
	else
		run = previewJob
	end
	active = { Job = job, Thread = coroutine.create( run ), Wait = "frame" }
	return true
end

local function stepJob( phase )
	if ( not active ) then
		-- Entities can't be created or removed while rendering.
		if ( phase ~= "frame" ) then return end
		if ( not startNext() ) then
			if ( ( #queue == 0 ) and ( not Thumbnail.PreviewPending ) ) then
				removeHooks()
				-- The scene isn't needed until the window asks for it again.
				if ( not Thumbnail.PreviewActive ) then Thumbnail.RemoveScene() end
			end
			return
		end
	end
	if ( active.Wait ~= phase ) then return end

	local ok, wait = coroutine.resume( active.Thread )
	if ( not ok ) then
		local job, thread = active.Job, active.Thread
		active = nil
		warn( "Thumbnail job [%s] failed: %s", tostring( job.Kind ), debug.traceback( thread, tostring( wait ) ) )
		MsgN( "[Photon 2 Thumbnail] Failed: " .. tostring( wait ) )
		if ( job.Kind == "Preview" ) then
			Thumbnail.PreviewResult = { Name = Thumbnail.PreviewName, Error = tostring( wait ) }
			Thumbnail.PreviewVersion = ( Thumbnail.PreviewVersion or 0 ) + 1
		end
		Thumbnail.Status = nil
		return
	end
	if ( coroutine.status( active.Thread ) == "dead" ) then
		active = nil
		Thumbnail.Status = nil
	else
		active.Wait = wait or "frame"
	end
end

local function ensureHooks()
	hook.Add( "Think", HOOK_ID, function() stepJob( "frame" ) end )
	hook.Add( "PostRender", HOOK_ID, function() stepJob( "render" ) end )
end

--
-- Public
--

-- Returns every vehicle profile in the library, sorted.
---@return string[]
function Thumbnail.GetProfileNames()
	local names = {}
	for name in pairs( Photon2.Library.Vehicles.Repository or {} ) do
		names[#names + 1] = name
	end
	table.sort( names )
	return names
end

-- Renders a profile and writes data/photon_v2/thumbnails/<profile>.png. The callback gets true and the
-- path, or false and the reason it was skipped. options.Settings are used instead of the current
-- settings, and options.Path (under data/) instead of the usual path.
---@param name string
---@param callback? fun( ok: boolean, result: string )
---@param options? { Settings: table?, Path: string? }
function Thumbnail.Generate( name, callback, options )
	options = options or {}
	queue[#queue + 1] = {
		Kind = "Generate",
		Name = name,
		Callback = callback,
		Settings = options.Settings and Thumbnail.Normalize( options.Settings ) or nil,
		Path = options.Path,
	}
	ensureHooks()
end

Thumbnail.Render = Thumbnail.Generate

-- Renders every profile. The callback gets the names written, and the skipped ones with reasons.
---@param callback? fun( written: string[], skipped: { Name: string, Reason: string }[] )
function Thumbnail.GenerateAll( callback )
	queue[#queue + 1] = { Kind = "GenerateAll", Callback = callback }
	ensureHooks()
end

-- Returns whether anything is generating, and what.
---@return boolean busy
---@return string? status
function Thumbnail.IsBusy()
	local busy = ( #queue > 0 ) or ( ( active ~= nil ) and ( active.Job.Kind ~= "Preview" ) )
	return busy, Thumbnail.Status
end

-- Renders a profile for the window whenever it or a setting changes. PreviewVersion counts finished
-- previews, and PreviewResult has the frame or the error.
---@param name? string
function Thumbnail.RequestPreview( name )
	if ( name ) then Thumbnail.PreviewName = name end
	Thumbnail.PreviewActive = true
	Thumbnail.PreviewPending = true
	ensureHooks()
end

-- Stops previewing, and removes the scene unless something is generating.
function Thumbnail.StopPreview()
	Thumbnail.PreviewActive = false
	Thumbnail.PreviewPending = false
	if ( ( not active ) and ( #queue == 0 ) ) then
		Thumbnail.RemoveScene()
	end
end

function Thumbnail.OnSettingsChanged()
	if ( Thumbnail.PreviewActive ) then Thumbnail.RequestPreview() end
end

-- Stops every job, and removes the scene and the hooks.
function Thumbnail.Shutdown()
	if ( active ) then
		info( "Stopping thumbnail job [%s].", tostring( active.Job.Kind ) )
	end
	active = nil
	queue = {}
	removeHooks()
	Thumbnail.RemoveScene()
	Thumbnail.Status = nil
end

-- A profile or component that is compiled again makes the scene out of date.
local function onLibraryChanged()
	local scene = Thumbnail.Scene
	if ( not scene ) then return end
	scene.Stale = true
	if ( Thumbnail.PreviewActive ) then Thumbnail.RequestPreview() end
end

hook.Add( "Photon2.VehicleCompiled", HOOK_ID, function( name )
	local scene = Thumbnail.Scene
	if ( scene and ( scene.Name == name ) ) then onLibraryChanged() end
end )

hook.Add( "Photon2:ComponentReloaded", HOOK_ID, onLibraryChanged )

file.CreateDir( OUTPUT_FOLDER )

-- Unsaved settings are kept when this file is reloaded.
Thumbnail.Settings = Thumbnail.Settings and Thumbnail.Normalize( Thumbnail.Settings ) or Thumbnail.LoadSettings()

if ( PHOTON2_STUDIO_ENABLED ) then
	local function completeProfile( command, arguments )
		local typed = string.lower( string.Trim( arguments or "" ) )
		local result = {}
		for _, name in ipairs( Thumbnail.GetProfileNames() ) do
			if ( string.StartsWith( name, typed ) ) then
				result[#result + 1] = command .. " " .. name
			end
		end
		return result
	end

	concommand.Add( "ph2_thumbnail", function( ply, command, arguments )
		local name = arguments[1]
		if ( not name ) then
			MsgN( "Usage: ph2_thumbnail <vehicle profile>. Writes data/" .. OUTPUT_FOLDER .. "/<profile>.png." )
			return
		end
		Thumbnail.Generate( name )
	end, completeProfile, "Renders a vehicle profile's spawn icon into data/" .. OUTPUT_FOLDER .. "/<profile>.png." )

	concommand.Add( "ph2_thumbnail_all", function()
		Thumbnail.GenerateAll()
	end, nil, "Renders the spawn icon of every vehicle profile into data/" .. OUTPUT_FOLDER .. "/." )
end

-- An open window renders its preview again with this file's code.
if ( Photon2.UI and IsValid( Photon2.UI.ThumbnailStudioWindow ) and Photon2.UI.ThumbnailStudioWindow.OnThumbnailReloaded ) then
	Photon2.UI.ThumbnailStudioWindow:OnThumbnailReloaded()
end
