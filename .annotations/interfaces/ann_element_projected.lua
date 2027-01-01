---@meta

---@class PhotonElementProjectedStateProperties : PhotonElementProperties, PhotonElementPropertiesIntensityTransitions
---@field Color? PhotonElementColor
---@field Brightness? number

---@class PhotonElementProjectedProperties : PhotonElementPositionalProperties, PhotonElementProjectedStateProperties
---@field Rotation? Angle
---@field NearZ? number
---@field FarZ? number
---@field FOV? number
---@field HorizontalFOV? number
---@field VerticalFOV? number
---@field Intensity? number
---@field EnableShadows? boolean Enable or disable shadows cast from the projected texture.
---@field IntensityFOVFloor? number The minimum FOV multiplier to use when the light intensity is zero.
---@field IntensityDistanceFactor? number Multiplied by light's intensity to modify its distance. Used to smooth intensity transition effects.
---@field Texture? string
---@field States? table<string, PhotonElementProjectedStateProperties>

---@class PhotonElementProjectedEntry : PhotonElementProjectedProperties
---@field [1] string Element template name.
---@field [2] Vector Local position.
---@field [3] Angle Local angles.

---@class PhotonElementProjected : PhotonElement, PhotonElementProjectedProperties
---@field ProjectedTexture? ProjectedTexture
---@field LocalPosition? Vector
---@field LocalAngles? Angle
---@field TranslatedLocalAngles Angle
---@field Matrix? VMatrix
---@field TargetIntensity number
---@field Material? string (Optional) Material that texture will be used from.
---@field Policy? PhotonProjectedPolicy (Client) The projected light settings that apply to this light's controller. Shared with the controller's other lights.
---@field WantsTexture boolean If the light has been lit since it was activated, so it should have a projected texture when its policy allows one.

-- The projected light settings resolved for one controller (cl_render_light_projected.lua).
-- Created once per controller and only ever mutated: lights hold a direct reference to it.
---@class PhotonProjectedPolicy
---@field Scale number Brightness multiplier. 0 = draw nothing.
---@field AllowEffects boolean If false, effect inputs are filtered out.
---@field Own boolean If the controller is the local player's own vehicle (multiplayer).
---@field InRange boolean If the viewer is within the "optimized" distance (hysteresis state).
---@field Elements table<PhotonElementProjected, true> Weak-keyed. The lights that use this policy.
