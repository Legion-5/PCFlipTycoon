--!strict
-- Diagnostics (GDD 5.5, 8: screen 17): what each symptom of a faulty PC means
-- and which parts to suspect, with the result of the last bench test marked.
-- It only shows what the player has already seen on the test monitor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Net = require(Shared.Net)
local PartCatalog = require(Shared.PartCatalog)
local PostTest = require(Shared.PostTest)

local Components = require(script.Parent.Parent.Components)
local Retro = require(script.Parent.Parent.Retro)
local AppTypes = require(script.Parent.AppTypes)

local R = Theme.Retro
local make = Components.make

local HEADER_H = 62
local ROW_H = 138
local TILE = 46

local function row(symptom: PostTest.Symptom, order: number): Frame
	local frame: Frame = make("Frame", {
		Name = symptom.outcome,
		BackgroundColor3 = if order % 2 == 0 then R.WindowHighlight else R.Field,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, ROW_H),
		LayoutOrder = order,
	})
	Retro.label({ name = "Title", text = symptom.title, size = UDim2.new(1, -24, 0, 26), position = UDim2.fromOffset(12, 6), bold = true }).Parent = frame
	Retro.label({ text = symptom.seen, size = UDim2.new(1, -24, 0, 40), position = UDim2.fromOffset(12, 32), textSize = Retro.SmallText, color = R.TextDim, wrap = true, alignY = Enum.TextYAlignment.Top }).Parent = frame
	Retro.label({ text = "Suspect:", size = UDim2.fromOffset(80, TILE), position = UDim2.fromOffset(12, 80), textSize = Retro.SmallText }).Parent = frame
	for i, category in symptom.suspects do
		local tile = Retro.categoryTile(category, TILE)
		tile.Position = UDim2.fromOffset(92 + (i - 1) * (TILE + 8), 80)
		tile.Parent = frame
	end
	local tipX = 92 + #symptom.suspects * (TILE + 8) + 8
	Retro.label({ text = symptom.tip, size = UDim2.new(1, -(tipX + 12), 0, TILE), position = UDim2.fromOffset(tipX, 80), textSize = Retro.SmallText, wrap = true }).Parent = frame
	return frame
end

local def: AppTypes.AppDef = {
	id = "Diagnostics",
	title = "Diagnostics",
	iconLabel = "Diagnostics",
	iconCode = "TEST",
	size = Vector2.new(620, 540),
	create = function(ctx: AppTypes.AppContext): AppTypes.App
		local root: Frame = make("Frame", { Name = "Diagnostics", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = ctx.content })
		local header = Retro.field({ Size = UDim2.new(1, 0, 0, HEADER_H), Parent = root })
		Retro.label({ text = "Last bench test", size = UDim2.new(1, -28, 0, 22), position = UDim2.fromOffset(14, 6), color = R.TextDim, textSize = Retro.SmallText }).Parent = header
		local last = Retro.label({ name = "Last", text = "Checking ...", size = UDim2.new(1, -28, 0, 28), position = UDim2.fromOffset(14, 28), bold = true })
		last.Parent = header

		local field = Retro.field({ Name = "Symptoms", Size = UDim2.new(1, 0, 1, -(HEADER_H + 8)), Position = UDim2.fromOffset(0, HEADER_H + 8), Parent = root })
		local list = Retro.scrollList(0)
		list.Size = UDim2.new(1, -8, 1, -8)
		list.Position = UDim2.fromOffset(4, 4)
		list.Parent = field
		local rows: { [string]: Frame } = {}
		for i, symptom in PostTest.Symptoms do
			local frame = row(symptom, i)
			frame.Parent = list
			rows[symptom.outcome] = frame
		end

		local alive = true
		task.spawn(function()
			local ok, build = pcall(function(): any
				return Net.func("GetBuild"):InvokeServer()
			end)
			if not alive then
				return
			end
			if not ok or type(build) ~= "table" then
				last.Text = "Couldn't read the bench. Try again."
				return
			end
			local outcome = build.lastTestOutcome
			local symptom = if type(outcome) == "string" then PostTest.symptom(outcome :: any) else nil
			if outcome == "Pass" then
				last.Text = `Passed. Score {build.lastTestScore}.`
				last.TextColor3 = R.Good
			elseif symptom then
				local def = if type(build.faultPartId) == "string" then PartCatalog.get(build.faultPartId) else nil
				last.Text = if def then `{symptom.title}: {def.name} is faulty` else symptom.title
				last.TextColor3 = R.Bad
				local match = rows[symptom.outcome]
				match.LayoutOrder = 0 -- the matching symptom goes first
				make("Frame", { Name = "Mark", BackgroundColor3 = R.Bad, BorderSizePixel = 0, Size = UDim2.new(0, 5, 1, 0), ZIndex = 3, Parent = match })
			else
				last.Text = "Nothing tested yet. Close up a PC and press Power on."
			end
		end)

		return {
			destroy = function()
				alive = false
				root:Destroy()
			end,
		}
	end,
}

return def
