--!nocheck
--!native
--!optimize 2
-- Parts, models, attachments, camera and the workspace queries.
local api = require('./api')
local T = require('./types')
local S = require('./scheduler')
local Core = require('./instance')
require('./methods')
local roblox = require('@lune/roblox')

local Vector3, Vector2, CFrame = roblox.Vector3, roblox.Vector2, roblox.CFrame
local data, DATA = Core.data, Core.DATA

local World = {}

local function cframeOf(d)
	return d.props.CFrame or CFrame.identity
end
World.cframeOf = cframeOf

local function sizeOf(d)
	return d.props.Size or Core.read(d, 'Size')
end

local function signalsMoved(d)
	if d.propSignals then
		Core.changed(d, 'Position')
		Core.changed(d, 'Orientation')
	end
	for _, t in d.twins or {} do
		signalsMoved(t)
	end
end

-- a client owns the physics of its own character: what it writes there reaches the server
local function ownedSource(d)
	local s = d.source
	if not s then
		return nil
	end
	local model = s.parent
	while model do
		if model.ext.ownerId then
			return model.ext.ownerId == d.ctx.userId and s or nil
		end
		model = model.parent
	end
	return nil
end

local function write(d, cf)
	if d.props.CFrame == cf then
		return
	end
	local owned = not d.ctx.isServer and ownedSource(d)
	Core.set(d, 'CFrame', cf)
	signalsMoved(d)
	if owned then
		Core.set(owned, 'CFrame', cf)
		signalsMoved(owned)
	end
end
World.write = write

local function isRoot(d): boolean
	if d.name ~= 'HumanoidRootPart' or not d.parent then
		return false
	end
	for _, c in d.parent.children do
		if c.class == 'Humanoid' then
			return true
		end
	end
	return false
end

-- the parts of a character are one assembly: moving the root moves them all
local function setCFrame(d, cf)
	if isRoot(d) then
		local inv = cframeOf(d):Inverse()
		for _, c in d.parent.children do
			if c ~= d and api.isA(c.class, 'BasePart') then
				write(c, cf * (inv * cframeOf(c)))
			end
		end
	end
	write(d, cf)
end
World.setCFrame = setCFrame

local function orientation(d)
	local rx, ry, rz = cframeOf(d):ToOrientation()
	return Vector3.new(math.deg(rx), math.deg(ry), math.deg(rz))
end

local function setOrientation(d, v)
	setCFrame(d, CFrame.new(cframeOf(d).Position) * CFrame.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)))
end

local function pivot(d)
	if api.isA(d.class, 'BasePart') then
		return cframeOf(d) * (d.props.PivotOffset or CFrame.identity)
	end
	local pp = d.props.PrimaryPart
	if pp then
		return pivot(DATA[Core.translate(pp, d.ctx)] or DATA[pp])
	end
	if d.props.WorldPivot then
		return d.props.WorldPivot
	end
	local lo, hi
	Core.walk(d, function(x)
		if api.isA(x.class, 'BasePart') then
			local p, h = cframeOf(x).Position, sizeOf(x) / 2
			lo = lo and lo:Min(p - h) or p - h
			hi = hi and hi:Max(p + h) or p + h
		end
	end)
	return lo and CFrame.new((lo + hi) / 2) or CFrame.identity
end
World.pivot = pivot

local function pivotTo(self, target)
	local d = data(self)
	if typeof(target) ~= 'CFrame' then
		error('invalid argument #1 to \'PivotTo\' (CFrame expected)', 2)
	end
	local delta = target * pivot(d):Inverse()
	Core.walk(d, function(x)
		if api.isA(x.class, 'BasePart') then
			write(x, delta * cframeOf(x))
		elseif x.props.WorldPivot then
			Core.set(x, 'WorldPivot', delta * x.props.WorldPivot)
		end
	end)
	if api.isA(d.class, 'Model') and not d.props.PrimaryPart then
		Core.set(d, 'WorldPivot', target)
	end
end

-- world axis aligned box around every part
local function bounds(d)
	local lo, hi
	Core.walk(d, function(x)
		if api.isA(x.class, 'BasePart') then
			local cf, s = cframeOf(x), sizeOf(x)
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local h = (r:Abs() * s.X + u:Abs() * s.Y + l:Abs() * s.Z) / 2
			lo = lo and lo:Min(cf.Position - h) or cf.Position - h
			hi = hi and hi:Max(cf.Position + h) or cf.Position + h
		end
	end)
	if not lo then
		return CFrame.identity, Vector3.zero
	end
	return CFrame.new((lo + hi) / 2), hi - lo
end
World.bounds = bounds

local zero = function()
	return Vector3.zero
end

Core.def('PVInstance', {
	methods = {
		GetPivot = function(self)
			return pivot(data(self))
		end,
		PivotTo = pivotTo,
	},
})

Core.def('BasePart', {
	init = function(d)
		d.ext.basePart = true
	end,
	get = {
		CFrame = cframeOf,
		Position = function(d)
			return cframeOf(d).Position
		end,
		Orientation = orientation,
		Rotation = orientation,
		Mass = function(d)
			local s = sizeOf(d)
			return s.X * s.Y * s.Z * 0.7
		end,
		AssemblyMass = function(d)
			local s = sizeOf(d)
			return s.X * s.Y * s.Z * 0.7
		end,
		Velocity = function(d)
			return Core.read(d, 'AssemblyLinearVelocity')
		end,
		AssemblyLinearVelocity = function(d)
			return d.props.AssemblyLinearVelocity or Vector3.zero
		end,
		AssemblyAngularVelocity = function(d)
			return d.props.AssemblyAngularVelocity or Vector3.zero
		end,
	},
	set = {
		CFrame = setCFrame,
		Position = function(d, v)
			setCFrame(d, CFrame.new(v) * cframeOf(d).Rotation)
		end,
		Orientation = setOrientation,
		Rotation = setOrientation,
		Velocity = function(d, v)
			Core.set(d, 'AssemblyLinearVelocity', v)
		end,
		BrickColor = function(d, v)
			Core.set(d, 'BrickColor', v)
			Core.set(d, 'Color', v.Color)
		end,
	},
	methods = {
		GetMass = function(self)
			return Core.read(data(self), 'Mass')
		end,
		SetNetworkOwner = function(self)
			local d = data(self)
			if not d.ctx.isServer then
				error('Network Ownership API can only be called from the Server', 2)
			end
			if d.props.Anchored then
				error('Network Ownership API cannot be called on Anchored parts', 2)
			end
		end,
		ApplyImpulse = function(self, impulse)
			local d = data(self)
			Core.set(d, 'AssemblyLinearVelocity', Core.read(d, 'AssemblyLinearVelocity') + impulse / Core.read(d, 'Mass'))
		end,
		ApplyAngularImpulse = function() end,
	},
})

Core.def('Model', {
	get = {
		WorldPivot = function(d)
			return pivot(d)
		end,
	},
	methods = {
		GetBoundingBox = function(self)
			return bounds(data(self))
		end,
		GetExtentsSize = function(self)
			return (select(2, bounds(data(self))))
		end,
		SetPrimaryPartCFrame = function(self, cf)
			assert(data(self).props.PrimaryPart, 'Model:SetPrimaryPartCFrame() failed because no PrimaryPart has been set')
			pivotTo(self, cf)
		end,
		MoveTo = function(self, pos)
			pivotTo(self, CFrame.new(pos) * pivot(data(self)).Rotation)
		end,
		TranslateBy = function(self, v)
			pivotTo(self, pivot(data(self)) + v)
		end,
		GetScale = function(self)
			return data(self).ext.scale or 1
		end,
		ScaleTo = function(self, s)
			local d = data(self)
			assert(type(s) == 'number' and s > 0, 'ScaleTo: the scale must be a positive number')
			local f, at = s / (d.ext.scale or 1), pivot(d)
			Core.walk(d, function(x)
				if api.isA(x.class, 'BasePart') then
					local rel = at:ToObjectSpace(cframeOf(x))
					Core.set(x, 'Size', sizeOf(x) * f)
					write(x, at * (CFrame.new(rel.Position * f) * rel.Rotation))
				end
			end)
			d.ext.scale = s
		end,
	},
})

Core.def('Attachment', {
	get = {
		CFrame = cframeOf,
		Position = function(d)
			return cframeOf(d).Position
		end,
		WorldCFrame = function(d)
			local p = d.parent
			return (p and api.isA(p.class, 'BasePart')) and cframeOf(p) * cframeOf(d) or cframeOf(d)
		end,
		WorldPosition = function(d)
			return Core.read(d, 'WorldCFrame').Position
		end,
	},
	set = {
		CFrame = function(d, v)
			Core.set(d, 'CFrame', v)
		end,
		Position = function(d, v)
			Core.set(d, 'CFrame', CFrame.new(v) * cframeOf(d).Rotation)
		end,
		WorldPosition = function(d, v)
			local p = d.parent
			Core.set(d, 'CFrame', CFrame.new((p and api.isA(p.class, 'BasePart')) and cframeOf(p):PointToObjectSpace(v) or v))
		end,
	},
})

-- EFFECTS ----------------------------------------------------------------------------------------
Core.def('ParticleEmitter', {
	methods = {
		Emit = function(self, n)
			local d = data(self)
			d.ext.emitted = (d.ext.emitted or 0) + (n or 16)
		end,
		Clear = function() end,
	},
})
Core.def('Trail', { methods = { Clear = function() end } })

-- CAMERA -----------------------------------------------------------------------------------------
local function project(self, p)
	local d = data(self)
	local cf, vp = Core.read(d, 'CFrame'), Core.read(d, 'ViewportSize')
	local rel = cf:PointToObjectSpace(p)
	local depth = -rel.Z
	local f = vp.Y / 2 / math.tan(math.rad(Core.read(d, 'FieldOfView')) / 2)
	local safe = math.abs(depth) < 1e-3 and 1e-3 or depth
	local x, y = vp.X / 2 + rel.X / safe * f, vp.Y / 2 - rel.Y / safe * f
	return Vector3.new(x, y, depth), depth > 0 and x >= 0 and y >= 0 and x <= vp.X and y <= vp.Y
end

local function toRay(self, x, y, depth)
	local d = data(self)
	local cf, vp = Core.read(d, 'CFrame'), Core.read(d, 'ViewportSize')
	local f = vp.Y / 2 / math.tan(math.rad(Core.read(d, 'FieldOfView')) / 2)
	local dir = cf:VectorToWorldSpace(Vector3.new((x - vp.X / 2) / f, (vp.Y / 2 - y) / f, -1)).Unit
	return roblox.Ray.new(cf.Position + dir * (depth or 0), dir)
end

Core.def('Camera', {
	get = { CFrame = cframeOf },
	set = {
		CFrame = function(d, v)
			Core.set(d, 'CFrame', v)
		end,
	},
	methods = {
		WorldToViewportPoint = project,
		WorldToScreenPoint = project,
		ViewportPointToRay = toRay,
		ScreenPointToRay = toRay,
		GetRenderCFrame = function(self)
			return Core.read(data(self), 'CFrame')
		end,
	},
})

-- WORKSPACE --------------------------------------------------------------------------------------
local function passes(params, d): boolean
	if not params then
		return true
	end
	local listed = false
	for _, f in params.FilterDescendantsInstances do
		if d.proxy == f or d.proxy:IsDescendantOf(f) then
			listed = true
			break
		end
	end
	return listed == (params.FilterType == T.Enum.RaycastFilterType.Include)
end

local function queryParts(self, params, test)
	local out = {}
	Core.walk(data(self), function(x)
		if api.isA(x.class, 'BasePart') and x.class ~= 'Terrain' and x.props.CanQuery ~= false and test(x) and passes(params, x) then
			table.insert(out, x.proxy)
		end
	end)
	return out
end

local function halfExtent(d)
	local cf, s = cframeOf(d), sizeOf(d)
	return (cf.RightVector:Abs() * s.X + cf.UpVector:Abs() * s.Y + cf.LookVector:Abs() * s.Z) / 2
end

local function overlaps(center, half, x): boolean
	local delta, h = (cframeOf(x).Position - center):Abs(), halfExtent(x)
	return delta.X <= half.X + h.X and delta.Y <= half.Y + h.Y and delta.Z <= half.Z + h.Z
end

Core.def('Workspace', {
	get = {
		DistributedGameTime = function()
			return S.now
		end,
	},
	methods = {
		GetServerTimeNow = function()
			return S.EPOCH + S.now
		end,
		-- only the ground plane y = 0 is solid to rays
		Raycast = function(self, origin, direction, params)
			assert(T.typeof(origin) == 'Vector3' and T.typeof(direction) == 'Vector3', 'Raycast: Vector3 expected')
			local ground = Core.findChild(data(self), 'Terrain')
			if direction.Y >= 0 or origin.Y < 0 or (ground and not passes(params, ground)) then
				return nil
			end
			local t = origin.Y / -direction.Y
			if t > 1 then
				return nil
			end
			return T.raycastResult({
				Position = origin + direction * t, Normal = Vector3.yAxis, Distance = direction.Magnitude * t,
				Instance = ground.proxy, Material = T.Enum.Material.Grass,
			})
		end,
		BulkMoveTo = function(_, parts, cframes, _mode)
			if #parts ~= #cframes then
				error('BulkMoveTo: the two arrays must have the same length', 2)
			end
			for i, p in parts do
				local d = DATA[p]
				if not d or not d.ext.basePart then
					error('BulkMoveTo: BasePart expected at index ' .. i, 2)
				end
				-- nothing to tell anybody: a client-made part that nobody listens to
				if not (d.source or d.twins or d.propSignals or d.signals.Changed or d.name == 'HumanoidRootPart') then
					d.props.CFrame = cframes[i]
				else
					setCFrame(d, cframes[i])
				end
			end
		end,
		GetPartBoundsInBox = function(self, cf, size, params)
			return queryParts(self, params, function(x)
				return overlaps(cf.Position, size / 2, x)
			end)
		end,
		GetPartBoundsInRadius = function(self, p, r, params)
			return queryParts(self, params, function(x)
				local delta = (cframeOf(x).Position - p):Abs()
				return (delta - halfExtent(x)):Max(Vector3.zero).Magnitude <= r
			end)
		end,
		GetPartsInPart = function(self, part, params)
			local d = data(part)
			local half, c = halfExtent(d), cframeOf(d).Position
			return queryParts(self, params, function(x)
				return x ~= d and overlaps(c, half, x)
			end)
		end,
	},
})

return World
