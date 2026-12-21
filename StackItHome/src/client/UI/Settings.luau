--!strict
--[=[
    @class blueprint Settings
    @description: Panel: one switch, whether towers can be bonked, and one for the music.
]=]

local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

local Settings = {}

local musicOn = true

local function build(body: ScrollingFrame, width: number)
	local view = State.View
	if not view then
		return
	end
	Kit.pad(body, 3)
	local row = Kit.card(body, { Size = UDim2.fromOffset(width - 6, 90), BackgroundColor3 = Kit.Soft })
	Kit.label(row, 'Bonk', 26, {
		Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -170, 0, 32), TextXAlignment = Enum.TextXAlignment.Left,
	})
	Kit.label(row, 'You can bonk towers, and others can bonk yours.', 16, {
		Position = UDim2.fromOffset(14, 44), Size = UDim2.new(1, -170, 0, 38), Font = Kit.Body,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local music = Kit.card(body, { Position = UDim2.fromOffset(0, 98), Size = UDim2.fromOffset(width - 6, 74), BackgroundColor3 = Kit.Soft })
	Kit.label(music, 'Music', 26, {
		Position = UDim2.fromOffset(14, 20), Size = UDim2.new(1, -170, 0, 32), TextXAlignment = Enum.TextXAlignment.Left,
	})
	Kit.textButton(music, if musicOn then Kit.Cash else Kit.Grey, if musicOn then 'ON' else 'OFF', 30, {
		Position = UDim2.new(1, -134, 0.5, -28), Size = UDim2.fromOffset(120, 56),
	}, function()
		musicOn = not musicOn
		Sound.play('Click')
		Sound.music(musicOn)
		Panels.refresh('Settings')
	end)
	local on = view.Bonk
	Kit.textButton(row, if on then Kit.Cash else Kit.Grey, if on then 'ON' else 'OFF', 30, {
		Position = UDim2.new(1, -134, 0.5, -28), Size = UDim2.fromOffset(120, 56),
	}, function()
		Sound.play('Click')
		view.Bonk = not on -- show it at once; the next Sync confirms
		State.send('BonkSetting', not on)
		Panels.refresh('Settings')
	end)
end

local function stamp(): string
	return tostring(State.View ~= nil and State.View.Bonk) .. tostring(musicOn)
end

Settings.def = { Name = 'Settings', Title = 'Settings', Color = Kit.Settings, Height = 270, Build = build, Stamp = stamp }

return Settings
