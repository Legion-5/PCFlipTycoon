--!strict
-- Small helpers around TweenService.

local TweenService = game:GetService("TweenService")

local TweenUtil = {}

function TweenUtil.play(instance: Instance, info: TweenInfo, goals: { [string]: any }): Tween
	local tween = TweenService:Create(instance, info, goals)
	tween:Play()
	return tween
end

-- Tweens a NumberValue-like number and calls onStep with each value. Returns a stop function.
function TweenUtil.number(from: number, to: number, info: TweenInfo, onStep: (number) -> ()): () -> ()
	local value = Instance.new("NumberValue")
	value.Value = from
	local connection = value.Changed:Connect(function(v: number)
		onStep(v)
	end)
	local tween = TweenService:Create(value, info, { Value = to })
	local finished = false
	local function stop()
		if finished then
			return
		end
		finished = true
		tween:Cancel()
		connection:Disconnect()
		value:Destroy()
	end
	tween.Completed:Connect(function()
		onStep(to)
		stop()
	end)
	tween:Play()
	return stop
end

return TweenUtil
