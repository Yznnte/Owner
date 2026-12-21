--!nocheck
--!native
--!optimize 2
-- Class, member and enum tables parsed from apidata.luau.
local data = require('./apidata')

local api = { classes = {}, enums = {} }

for entry in string.gmatch(data.classes, '[^|\n]+') do
	local fields = string.split(entry, ';')
	local name, super, flags = fields[1], fields[2], fields[3]
	local own = {}
	for i = 4, #fields do
		local f = fields[i]
		local kind = string.sub(f, 1, 1)
		local bits = string.split(string.sub(f, 2), ':')
		if kind == 'P' then
			own[bits[1]] = { kind = 'P', mode = bits[2], type = bits[3] }
		else
			own[bits[1]] = { kind = kind, locked = bits[2] == 'x' }
		end
	end
	api.classes[name] = {
		name = name, super = super ~= '' and super or nil, own = own,
		service = string.find(flags, 'S') ~= nil, notCreatable = string.find(flags, 'N') ~= nil,
	}
end

for entry in string.gmatch(data.enums, '[^|\n]+') do
	local fields = string.split(entry, ';')
	local items = {}
	for i = 2, #fields do
		local k, v = string.match(fields[i], '^(.-)=(%-?%d+)$')
		table.insert(items, { k, tonumber(v) })
	end
	api.enums[fields[1]] = items
end

-- member lookup through the superclass chain, cached
local cache = {}
function api.member(class: string, key: string)
	local c = cache[class]
	if not c then
		c = {}
		cache[class] = c
	end
	local m = c[key]
	if m == nil then
		local at = api.classes[class]
		while at do
			local found = at.own[key]
			if found then
				m = found
				break
			end
			at = at.super and api.classes[at.super]
		end
		m = m or false
		c[key] = m
	end
	return m or nil
end

local chains = {}
function api.isA(class: string, base: string): boolean
	local chain = chains[class]
	if not chain then
		chain = {}
		local at = api.classes[class]
		while at do
			chain[at.name] = true
			at = at.super and api.classes[at.super]
		end
		chains[class] = chain
	end
	return chain[base] == true
end

return api
