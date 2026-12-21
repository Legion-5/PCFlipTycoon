--!strict
-- Player plots. The plot models themselves are built in Studio under Workspace.Plots.

return table.freeze({
	FolderName = "Plots", -- Workspace.<FolderName>
	ModelPrefix = "Plot", -- Plot1 .. PlotN
	MaxPlots = 6,
	SpawnHeightOffset = 3, -- studs above the SpawnPoint part
	FreeOwnerText = "Available",
	-- ReplicatedStorage.Assets.Templates.<BedroomTemplate> is cloned onto every plot at server start.
	BedroomTemplate = "Bedroom",
	BedroomName = "Bedroom", -- name of the clone inside each plot
})
