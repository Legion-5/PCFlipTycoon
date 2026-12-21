--!strict
-- Jobs (GDD 5.12, 8: screen 18): a neighbour describes what their PC does and
-- the player picks the broken part. Only on the desktop while it's needed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local Trove = require(Shared.Util.Trove)

local Components = require(script.Parent.Parent.Components)
local Retro = require(script.Parent.Parent.Retro)
local AppTypes = require(script.Parent.AppTypes)

local R = Theme.Retro
local make = Components.make
local player = Players.LocalPlayer

local NAMES: { [string]: string } = {
	Case = "Case",
	Motherboard = "Motherboard",
	CPU = "CPU",
	Cooler = "CPU cooler",
	RAM = "RAM",
	GPU = "Graphics card",
	Storage = "Drive",
	PSU = "Power supply",
}
local CHOICE_H = 62

local def: AppTypes.AppDef = {
	id = "Jobs",
	title = "Jobs - help a neighbour",
	iconLabel = "Jobs",
	iconCode = "JOB",
	size = Vector2.new(640, 440),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		local trove = Trove.new()
		local alive = true
		local busy = false
		local root: Frame = make("Frame", { Name = "Jobs", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = ctx.content })
		trove:Add(root)
		local render: (view: Types.JobView?) -> ()

		local function send(action: string, choice: string?)
			if busy then
				return
			end
			busy = true
			task.spawn(function()
				local ok, view = pcall(function(): any
					return Net.func("JobAction"):InvokeServer(action, choice)
				end)
				busy = false
				if not alive then
					return
				end
				if ok and type(view) == "table" then
					if view.right == true then
						ctx.playSound("UI", "Success")
					elseif view.right == false then
						ctx.playSound("UI", "Error")
					end
					render(view)
				else
					ctx.toast("Couldn't reach your neighbour. Try again.", "Warning")
				end
			end)
		end

		render = function(view: Types.JobView?)
			for _, child in root:GetChildren() do
				child:Destroy()
			end
			local field = Retro.field({ Name = "Field", Size = UDim2.new(1, 0, 1, -(CHOICE_H * 2 + 24)), Parent = root })
			local function line(text: string, y: number, height: number, bold: boolean?, color: Color3?)
				Retro.label({ text = text, size = UDim2.new(1, -36, 0, height), position = UDim2.fromOffset(18, y), bold = bold, color = color, wrap = true, alignY = Enum.TextYAlignment.Top, textSize = if bold then Retro.TitleText else Retro.TextSize }).Parent = field
			end
			if not view then
				line("Calling ...", 16, 30)
				return
			end
			if view.active then
				line(`{view.neighbour}'s PC`, 14, 30, true)
				line(`"{view.symptom}"`, 50, 54)
				line(`Which part would you swap? ({view.solved} of {view.total} fixed)`, 106, 26, false, R.TextDim)
				if view.message then
					line(view.message, 134, 28, false, if view.right then R.Good else R.Bad)
				end
				for i, category in view.choices do
					local button = Retro.button({
						name = category,
						text = NAMES[category] or category,
						size = UDim2.new(0.5, -6, 0, CHOICE_H),
						position = UDim2.new(if i % 2 == 1 then 0 else 0.5, if i % 2 == 1 then 0 else 6, 1, -((2 - math.ceil(i / 2)) * (CHOICE_H + 8))),
						anchor = Vector2.new(0, 1),
						onActivated = function()
							send("answer", category)
						end,
					})
					button.Parent = root
				end
				return
			end
			line(if view.message then "Neighbours" else "A neighbour needs help", 14, 30, true)
			line(view.message or `Their PC is broken. Work out which part it is, {view.total} times, and they'll pay you ${view.pay}. Diagnostics explains the symptoms.`, 50, 110)
			if view.available and view.waitSeconds <= 0 then
				Retro.button({ name = "Start", text = "Pick up the phone", style = "Primary", size = UDim2.new(1, 0, 0, CHOICE_H), position = UDim2.fromScale(0, 1), anchor = Vector2.new(0, 1), onActivated = function()
					send("start")
				end }).Parent = root
			elseif view.available then
				line(`The next call comes in about {view.waitSeconds} s.`, 164, 28, false, R.TextDim)
			end
		end

		render(nil)
		send("look")
		trove:Connect(player:GetAttributeChangedSignal("JobAvailable"), function()
			send("look")
		end)
		return {
			destroy = function()
				alive = false
				trove:Clean()
			end,
		}
	end,
}

return def
