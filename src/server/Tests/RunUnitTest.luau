--!strict
-- Unit test runner (Studio). Discovers case modules in Tests/Cases and runs them.
-- Each case module returns function(t) using t.test(name, fn) and t.expect.
-- Lives in ServerScriptService (via Rojo) so tests never reach clients.
--
-- Run during Play, from the Studio MCP or the Server command bar:
--   require(game.ServerScriptService.Server.Tests.RunUnitTest)(filter?, timeout?)
-- Results print to Output; the call also returns the totals.

export type Expect = {
	equal: (actual: any, expected: any) -> (),
	truthy: (value: any) -> (),
	falsy: (value: any) -> (),
	near: (actual: any, expected: number, tolerance: number?) -> (),
	throws: (fn: () -> ()) -> string,
	deepEqual: (actual: any, expected: any) -> (),
	contains: (text: any, fragment: string) -> (),
}

export type Context = {
	test: (name: string, fn: () -> ()) -> (),
	expect: Expect,
}

export type Totals = { run: number, passed: number, failed: number }

local function fmt(v: any): string
	if type(v) == "string" then
		return string.format("%q", v)
	end
	return tostring(v)
end

local expect: Expect = {
	equal = function(actual: any, expected: any)
		if actual ~= expected then
			error(string.format("expected %s, got %s", fmt(expected), fmt(actual)), 2)
		end
	end,
	truthy = function(value: any)
		if not value then
			error(string.format("expected truthy, got %s", fmt(value)), 2)
		end
	end,
	falsy = function(value: any)
		if value then
			error(string.format("expected falsy, got %s", fmt(value)), 2)
		end
	end,
	near = function(actual: any, expected: number, tolerance: number?)
		local tol = tolerance or 1e-6
		if type(actual) ~= "number" or math.abs(actual - expected) > tol then
			error(string.format("expected %s within %s of %s", fmt(actual), fmt(tol), fmt(expected)), 2)
		end
	end,
	throws = function(fn: () -> ()): string
		local ok, err = pcall(fn)
		if ok then
			error("expected the function to throw, but it returned normally", 2)
		end
		return tostring(err)
	end,
	deepEqual = function(actual: any, expected: any)
		local function eq(a: any, b: any): boolean
			if a == b then
				return true
			end
			if type(a) ~= "table" or type(b) ~= "table" then
				return false
			end
			for k, v in a do
				if not eq(v, b[k]) then
					return false
				end
			end
			for k in b do
				if a[k] == nil then
					return false
				end
			end
			return true
		end
		if not eq(actual, expected) then
			error("tables are not deeply equal", 2)
		end
	end,
	-- Text contains a fragment (plain find). For reason messages.
	contains = function(text: any, fragment: string)
		if type(text) ~= "string" or not string.find(text, fragment, 1, true) then
			error(string.format("expected %s to contain %s", fmt(text), fmt(fragment)), 2)
		end
	end,
}

-- Runs one case with a yield-based timeout. A case that never yields can't be
-- pre-empted; the timeout only bounds cases that wait.
local function runOne(fn: () -> (), timeout: number): (string, number, string?)
	local done, ok, err = false, false, nil :: any
	local start = os.clock()
	task.spawn(function()
		ok, err = pcall(fn)
		done = true
	end)
	local waited = 0
	while not done and waited < timeout do
		waited += task.wait()
	end
	local elapsed = if waited > 0 then waited else os.clock() - start
	if not done then
		return "timeout", elapsed, string.format("exceeded %.1fs", timeout)
	elseif ok then
		return "pass", elapsed, nil
	end
	return "fail", elapsed, tostring(err)
end

return function(filter: string?, timeout: number?): Totals
	local limit = timeout or 5
	local totals: Totals = { run = 0, passed = 0, failed = 0 }
	local sessionStart = os.clock()

	for _, module in script.Parent.Cases:GetDescendants() do
		if module:IsA("ModuleScript") and (filter == nil or string.find(module.Name, filter, 1, true)) then
			local okRequire, caseFn = pcall(require, module)
			if not okRequire or type(caseFn) ~= "function" then
				totals.run += 1
				totals.failed += 1
				warn(string.format("[FAIL] %s | case did not return a function: %s", module.Name, tostring(caseFn)))
				continue
			end
			local context: Context = {
				expect = expect,
				test = function(name: string, fn: () -> ())
					totals.run += 1
					local status, elapsed, message = runOne(fn, limit)
					if status == "pass" then
						totals.passed += 1
						print(string.format("[PASS] %s > %s (%.3fs)", module.Name, name, elapsed))
					else
						totals.failed += 1
						warn(string.format("[%s] %s > %s (%.3fs) | %s", string.upper(status), module.Name, name, elapsed, message or ""))
					end
				end,
			}
			local okRun, runErr = pcall(caseFn, context)
			if not okRun then
				totals.run += 1
				totals.failed += 1
				warn(string.format("[FAIL] %s | error while building cases: %s", module.Name, tostring(runErr)))
			end
		end
	end

	print(string.format("[SUMMARY] %d run, %d passed, %d failed, %.3fs", totals.run, totals.passed, totals.failed, os.clock() - sessionStart))
	return totals
end
