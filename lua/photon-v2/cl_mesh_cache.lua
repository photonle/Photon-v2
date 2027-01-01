Photon2.MeshCache = Photon2.MeshCache or {
	Cache = {}
}

local printf = Photon2.Debug.PrintF

function Photon2.MeshCache.ClearCache()
	Photon2.MeshCache.Cache = {}
	collectgarbage("collect")
	hook.Run( "Photon2.MeshCache:Purge" )
end

-- Returns the average of the triangles' centers, weighted by area.
---@param triangles table[] As in util.GetModelMeshes.
---@return Vector
local function getSurfaceCenter( triangles )
	local sum, total = Vector(), 0
	for i = 1, #triangles - 2, 3 do
		local a, b, c = triangles[i].pos, triangles[i + 1].pos, triangles[i + 2].pos
		local area = ( b - a ):Cross( c - a ):Length()
		sum = sum + ( a + b + c ) * area
		total = total + area
	end
	if ( total == 0 ) then return triangles[1].pos end
	return sum / ( total * 3 )
end

-- Returns the average of the triangles' normals, weighted by area.
---@param triangles table[] As in util.GetModelMeshes.
---@return Vector
local function getSurfaceFacing( triangles )
	local sum, total = Vector(), 0
	for i = 1, #triangles - 2, 3 do
		local a, b, c = triangles[i], triangles[i + 1], triangles[i + 2]
		if ( not ( a.normal and b.normal and c.normal ) ) then continue end
		local area = ( b.pos - a.pos ):Cross( c.pos - a.pos ):Length()
		sum = sum + ( a.normal + b.normal + c.normal ):GetNormalized() * area
		total = total + area
	end
	if ( total == 0 ) then return sum end
	return sum / total
end

---@param model string Model name
---@param material string Material name
---@param index? number
---@return { Mesh: IMesh, Center: Vector, Facing: Vector }
local function getEntry( model, material, index )
	local cache = Photon2.MeshCache.Cache

	index = index or 1
	local modelExists = true

	if ( not cache[model] ) then
		local meshes = util.GetModelMeshes( model )

		if ( not meshes ) then
			modelExists = false
			meshes = {}
		end

		cache[model] = {}
		
		for i=1, #meshes do
			local meshResult = meshes[i]
			local _material = meshResult.material
			cache[model][_material] = cache[model][_material] or {}
			-- Ignore meshes with no geometry
			if ( istable( meshResult.triangles ) and #meshResult.triangles > 0 ) then
				local mesh = Mesh()
				mesh:BuildFromTriangles( meshResult.triangles )
				cache[model][_material][#cache[model][_material] + 1] = {
					MasterIndex = i,
					Index = #cache[model][_material] + 1,
					Mesh = mesh,
					Center = getSurfaceCenter( meshResult.triangles ),
					Facing = getSurfaceFacing( meshResult.triangles )
				}
			end
		end
		
	end

	if ( modelExists ) then
		if ( not cache[model][material] ) then
			error("Material name '" .. tostring(material) .. "' was not found in model '" .. tostring(model) .. "'.")
		end
	
		if ( not cache[model][material][index] ) then
			error("Mesh material index '" .. tostring( index ) .. "' was not located in model mesh '" .. tostring(material) .."' in model '" .. tostring(model) .."'" )
		end
	else
		error( "Model " .. tostring( model ) .. " could not be found." )
	end

	return cache[model][material][index]
end

---@param model string Model name
---@param material string Material name
---@param index? number
---@return IMesh
function Photon2.MeshCache.GetMesh( model, material, index )
	return getEntry( model, material, index ).Mesh
end

-- Returns the middle of a mesh's surface, in the model's space.
---@param model string Model name
---@param material string Material name
---@param index? number
---@return Vector
function Photon2.MeshCache.GetCenter( model, material, index )
	return getEntry( model, material, index ).Center
end

-- Returns the direction a mesh's surface faces, in the model's space. Its length is 1 for a flat
-- mesh, and close to 0 for one that faces every way.
---@param model string Model name
---@param material string Material name
---@param index? number
---@return Vector
function Photon2.MeshCache.GetFacing( model, material, index )
	return getEntry( model, material, index ).Facing
end
