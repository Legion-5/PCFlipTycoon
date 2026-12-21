--!strict
-- All tunable numbers live under Config. Game logic must read from here,
-- never hard-code a value that someone might want to tune.

local Config = {
	Economy = require(script.Economy),
	Save = require(script.Save),
	Plots = require(script.Plots),
	Net = require(script.Net),
	UI = require(script.UI),
	Input = require(script.Input),
	Progression = require(script.Progression),
	Audio = require(script.Audio),
	Movement = require(script.Movement),
	Catalog = require(script.Catalog),
	Valuation = require(script.Valuation),
	Build = require(script.Build),
	Testing = require(script.Testing),
	Inventory = require(script.Inventory),
	Market = require(script.Market),
	PC = require(script.PC),
	Delivery = require(script.Delivery),
	Offers = require(script.Offers),
	Buyers = require(script.Buyers),
	Tutorial = require(script.Tutorial),
	Jobs = require(script.Jobs),
	Effects = require(script.Effects),
	Monetisation = require(script.Monetisation),
}

return Config
