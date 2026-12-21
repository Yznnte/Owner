--[=[
    @class blueprint UiDump
    @description: The ScreenGuis of a stub world as plain tables for render.js.
]=]

local roblox = require('@lune/roblox')
local GUI = require('./stub').GUI

local function rgb(c)
	return c and { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function udim2(u)
	return u and { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function enum(e)
	return e and e.Name
end

local function parts(view)
	local camera = view.CurrentCamera
	local cam = camera.CFrame
	local out = {}
	for _, model in view:GetChildren() do
		if model.ClassName == 'Model' then
			for _, p in model:GetChildren() do
				if p.Transparency < 1 and p.Size then
					local s = p.Size
					local corners = {}
					for i = 0, 7 do
						local v = cam:PointToObjectSpace(p.CFrame * roblox.Vector3.new(
							s.X * (if i % 2 == 0 then -0.5 else 0.5),
							s.Y * (if i // 2 % 2 == 0 then -0.5 else 0.5),
							s.Z * (if i // 4 == 0 then -0.5 else 0.5)
						))
						table.insert(corners, { v.X, v.Y, v.Z })
					end
					table.insert(out, { c = corners, color = rgb(p.Color) })
				end
			end
		end
	end
	return { parts = out, fov = camera.FieldOfView }
end

local function node(obj)
	local n = { class = obj.ClassName, name = obj.Name, children = {}, strokes = {}, scale = 1 }
	if GUI[obj.ClassName] then
		n.visible, n.size, n.pos = obj.Visible, udim2(obj.Size), udim2(obj.Position)
		n.anchor = obj.AnchorPoint and { obj.AnchorPoint.X, obj.AnchorPoint.Y }
		n.bg, n.bgT, n.order, n.z = rgb(obj.BackgroundColor3), obj.BackgroundTransparency, obj.LayoutOrder, obj.ZIndex
		if obj.ClassName == 'TextLabel' or (obj.ClassName == 'TextButton' and obj.Text ~= '') then
			n.text, n.color, n.font = obj.Text, rgb(obj.TextColor3), enum(obj.Font)
			n.alignX = enum(obj.TextXAlignment)
		end
		if obj.ClassName == 'ViewportFrame' then
			n.view = parts(obj)
		end
	end
	for _, c in obj:GetChildren() do
		local class = c.ClassName
		if class == 'UICorner' then
			n.corner = c.CornerRadius.Offset
		elseif class == 'UIStroke' then
			table.insert(n.strokes, {
				t = c.Thickness, color = rgb(c.Color),
				border = c.ApplyStrokeMode ~= nil and c.ApplyStrokeMode.Name == 'Border',
			})
		elseif class == 'UIScale' then
			n.scale = c.Scale
		elseif class == 'UITextSizeConstraint' then
			n.maxText = c.MaxTextSize
		elseif class == 'UIPadding' then
			n.padding = { c.PaddingLeft.Offset, c.PaddingTop.Offset }
		elseif class == 'UIListLayout' then
			n.list = {
				horizontal = enum(c.FillDirection) == 'Horizontal', gap = c.Padding.Offset,
				align = enum(c.HorizontalAlignment),
			}
		elseif class == 'UIGradient' then
			local keys = {}
			for _, k in c.Color.Keypoints do
				table.insert(keys, rgb(k.Value))
			end
			n.gradient = keys
		elseif GUI[class] then
			table.insert(n.children, node(c))
		end
	end
	return n
end

return function(world)
	local guis = {}
	for _, g in world.playerGui:GetChildren() do
		if g.Enabled then
			local n = node(g)
			n.order, n.full = g.DisplayOrder, g.ScreenInsets ~= nil and g.ScreenInsets.Name == 'None'
			table.insert(guis, n)
		end
	end
	table.sort(guis, function(a, b)
		return a.order < b.order
	end)
	return { guis = guis }
end
