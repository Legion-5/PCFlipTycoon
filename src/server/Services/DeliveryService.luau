--!strict
-- Parcels (GDD 5.3). A KerbSide purchase is saved as an Order; when its timer
-- runs out a cardboard box appears inside the bedroom door. The owner picks it
-- up (carried in front, 70 % walk speed, one at a time), puts it on the
-- workbench and opens it: the parts go into the inventory with their true
-- condition shown. The empty box can be trashed for a small refund.
--
-- Everything runs on the server through ProximityPrompts on the box (the
-- server gets the triggering player and checks they own the plot), so there
-- are no client -> server remotes. Clients get "Delivery" events for sounds,
-- toasts and the opening animation.
--
-- Saved: orders (Pending / Delivered / Opened). Where a box sits isn't saved:
-- on rejoin every delivered box is back at the door, and opened boxes are gone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local Signal = require(Shared.Util.Signal)
local PartCatalog = require(Shared.PartCatalog)

local ServerRoot = script.Parent.Parent
local NetServer = require(ServerRoot.Util.NetServer)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local InventoryService = require(script.Parent.InventoryService)
local WalletService = require(script.Parent.WalletService)
local BuildService = require(script.Parent.BuildService)
local MarketService = require(script.Parent.MarketService)
local AwayService = require(script.Parent.AwayService)

type Order = Types.Order
type BoxState = Types.BoxState

local D = Config.Delivery

local DeliveryService = {}

-- (player, order) when a parcel is opened
DeliveryService.Opened = Signal.new() :: Signal.Signal<Player, Types.Order>

type PlayerState = {
	boxes: { [string]: Model }, -- orderId -> box
	carrying: Model?,
	benchBox: Model?,
	restored: boolean,
}

local states: { [Player]: PlayerState } = {}

local PROMPT_PREFIX = "Box"

-- Helpers ----------------------------------------------------------------------

local function stateOf(player: Player): PlayerState
	local s = states[player]
	if not s then
		s = { boxes = {}, carrying = nil, benchBox = nil, restored = false }
		states[player] = s
	end
	return s
end

local function event(player: Player, kind: Types.DeliveryEventKind, box: Model?, info: { [string]: any }?)
	NetServer.fire("Delivery", player, kind, box, info)
end

-- Part ids still in transit or in unopened boxes, for the objective tracker.
local function publishOrders(player: Player)
	local data = DataService.getData(player)
	local ids = {}
	for _, order in if data then data.orders else {} do
		if order.status ~= "Opened" then
			for _, item in order.items do
				table.insert(ids, item.partId)
			end
		end
	end
	player:SetAttribute("OnTheWay", table.concat(ids, ","))
end

local function findOrder(data: Types.ProfileData, orderId: string): (Order?, number?)
	for i, order in data.orders do
		if order.id == orderId then
			return order, i
		end
	end
	return nil, nil
end

local function bodyOf(box: Model): BasePart
	return box.PrimaryPart :: BasePart
end

local function boxesFolder(plot: Model): Folder
	local folder = plot:FindFirstChild(D.BoxFolderName)
	if folder and folder:IsA("Folder") then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = D.BoxFolderName
	created.Parent = plot
	return created
end

local function boxHeight(box: Model): number
	return bodyOf(box).Size.Y
end

-- The bedroom's rotation, so boxes line up with the room.
local function roomRotation(player: Player): CFrame
	local bedroom = PlotService.getBedroom(player)
	return if bedroom then bedroom:GetPivot().Rotation else CFrame.identity
end

-- The bench's "Put box down" anchor. Its "Busy" attribute tells clients to
-- hide that prompt while a box sits at the bench, so E reaches the box's own
-- Open / Trash prompt instead of a put-down that would be refused.
local function dropAnchor(player: Player): BasePart?
	local bedroom = PlotService.getBedroom(player)
	local bench = bedroom and bedroom:FindFirstChild("Bench")
	local anchor = bench and bench:FindFirstChild("BoxDropAnchor")
	return if anchor and anchor:IsA("BasePart") then anchor else nil
end

local function setBenchBox(player: Player, box: Model?)
	stateOf(player).benchBox = box
	local anchor = dropAnchor(player)
	if anchor then
		anchor:SetAttribute("Busy", box ~= nil)
	end
end

local function setState(box: Model, state: BoxState)
	box:SetAttribute("State", state)
end

local function getState(box: Model): BoxState?
	return box:GetAttribute("State") :: BoxState?
end

-- Prompts ------------------------------------------------------------------------

local onPickUp: (Player, Model) -> ()
local onOpen: (Player, Model) -> ()
local onTrash: (Player, Model) -> ()

local function addPrompt(box: Model, name: string, action: string, key: Enum.KeyCode, pad: Enum.KeyCode, handler: (Player, Model) -> ())
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_PREFIX .. name
	prompt.ActionText = action
	prompt.ObjectText = (box:GetAttribute("Title") :: string?) or "Parcel"
	prompt.KeyboardKeyCode = key
	prompt.GamepadKeyCode = pad
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = D.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OwnerOnly", true) -- clients hide it on other people's plots
	prompt.Triggered:Connect(function(player: Player)
		if box.Parent and PlotService.isOwner(player, box) then
			handler(player, box)
		end
	end)
	prompt.Parent = bodyOf(box)
end

local function refreshPrompts(box: Model)
	for _, child in bodyOf(box):GetChildren() do
		if child:IsA("ProximityPrompt") then
			child:Destroy()
		end
	end
	local state = getState(box)
	if state == "Door" then
		addPrompt(box, "PickUp", "Pick up", Enum.KeyCode.E, Enum.KeyCode.ButtonX, onPickUp)
	elseif state == "Bench" then
		addPrompt(box, "Open", "Open box", Enum.KeyCode.E, Enum.KeyCode.ButtonX, onOpen)
		addPrompt(box, "PickUp", "Pick up", Enum.KeyCode.F, Enum.KeyCode.ButtonY, onPickUp)
	elseif state == "Empty" then
		addPrompt(box, "Trash", `Trash (+${D.TrashRefund})`, Enum.KeyCode.E, Enum.KeyCode.ButtonX, onTrash)
	end
end

-- Physical state ------------------------------------------------------------------

-- Anchored with everything welded to the body (resting) or unanchored (carried).
local function setAnchored(box: Model, anchored: boolean)
	local body = bodyOf(box)
	body.Anchored = anchored
	for _, part in box:GetDescendants() do
		if part:IsA("BasePart") and part ~= body then
			part.Anchored = false
		end
	end
	for _, part in box:GetDescendants() do
		if part:IsA("BasePart") then
			part.Massless = not anchored and part ~= body
			part.CanCollide = anchored and part == body
		end
	end
end

local function clearCarryWeld(box: Model)
	local weld = bodyOf(box):FindFirstChild("CarryWeld")
	if weld then
		weld:Destroy()
	end
end

-- Next free door spot (stacking once they're all taken).
local function doorCFrame(player: Player, box: Model): CFrame?
	local bedroom = PlotService.getBedroom(player)
	local door = bedroom and bedroom:FindFirstChild("Door")
	local point = door and door:FindFirstChild("DeliveryPoint")
	if not point or not point:IsA("BasePart") then
		return nil
	end
	local used: { [number]: boolean } = {}
	for _, other in stateOf(player).boxes do
		if other ~= box and getState(other) == "Door" then
			local slot = other:GetAttribute("Slot")
			if type(slot) == "number" then
				used[slot] = true
			end
		end
	end
	local slot = 1
	while used[slot] do
		slot += 1
	end
	box:SetAttribute("Slot", slot)
	local count = #D.DoorSlots
	local spot = D.DoorSlots[(slot - 1) % count + 1]
	local layer = (slot - 1) // count
	local floorY = -point.Size.Y / 2
	return point.CFrame * CFrame.new(spot.X, floorY + layer * D.StackHeight, spot.Y)
end

local function putAtDoor(player: Player, box: Model)
	clearCarryWeld(box)
	setAnchored(box, true)
	local target = doorCFrame(player, box)
	if target then
		box:PivotTo(target)
	end
	setState(box, "Door")
	refreshPrompts(box)
end

local function setCarrying(player: Player, box: Model?)
	stateOf(player).carrying = box
	player:SetAttribute("Carrying", box ~= nil)
	player:SetAttribute(Config.Movement.ServerBlockAttribute, box ~= nil)
end

-- Creates the box for a delivered order and puts it at the door.
local function spawnBox(player: Player, order: Order): Model?
	local plot = PlotService.getPlot(player)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local boxes = assets and assets:FindFirstChild("Boxes")
	local template = boxes and boxes:FindFirstChild(order.boxType)
	if not plot or not template or not template:IsA("Model") then
		warn(`[DeliveryService] can't spawn a {order.boxType} box for {player.Name}`)
		return nil
	end
	local box = template:Clone()
	box.Name = "Box_" .. order.id
	box:SetAttribute("OrderId", order.id)
	box:SetAttribute("OwnerUserId", player.UserId)
	box:SetAttribute("Title", order.title)
	box:SetAttribute("BoxType", order.boxType)
	-- Weld everything to the body once; anchoring the body holds the rest.
	local body = bodyOf(box)
	for _, part in box:GetDescendants() do
		if part:IsA("BasePart") and part ~= body then
			local weld = Instance.new("WeldConstraint")
			weld.Name = "BoxWeld"
			weld.Part0 = body
			weld.Part1 = part
			weld.Parent = part
		end
	end
	stateOf(player).boxes[order.id] = box
	box.Parent = boxesFolder(plot)
	putAtDoor(player, box)
	return box
end

-- Actions ---------------------------------------------------------------------

onPickUp = function(player: Player, box: Model)
	local s = stateOf(player)
	local state = getState(box)
	if state ~= "Door" and state ~= "Bench" then
		return
	end
	if s.carrying then
		event(player, "Refused", box, { message = "Your hands are full. Put that box down first." })
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	if s.benchBox == box then
		setBenchBox(player, nil)
	end
	setState(box, "Carried")
	refreshPrompts(box)
	setAnchored(box, false)
	box:PivotTo(root.CFrame * D.CarryOffset * CFrame.new(0, -boxHeight(box) / 2, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Name = "CarryWeld"
	weld.Part0 = root
	weld.Part1 = bodyOf(box)
	weld.Parent = bodyOf(box)
	setCarrying(player, box)
	event(player, "PickedUp", box)
end

-- "Put box down" prompt at the workbench.
local function onPlaceAtBench(player: Player, prompt: ProximityPrompt)
	local s = stateOf(player)
	local box = s.carrying
	if not box or not PlotService.isOwner(player, prompt) then
		return
	end
	local bench = prompt.Parent and prompt.Parent.Parent
	if not bench then
		return
	end
	local busy = s.benchBox
	if busy and busy.Parent then
		event(player, "Refused", box, { message = "The bench is busy. Open or trash that box first." })
		return
	end
	local anchor = prompt.Parent :: BasePart
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or (root.Position - anchor.Position).Magnitude > D.PlaceRange then
		return
	end
	-- Small and medium boxes go on the bench; large ones on the floor beside it.
	local spot: Attachment? = nil
	if box:GetAttribute("BoxType") ~= "Large" then
		local top = bench:FindFirstChild("Top")
		spot = top and top:FindFirstChild("BoxSpot") :: Attachment?
	else
		local bedroom = PlotService.getBedroom(player)
		local structure = bedroom and bedroom:FindFirstChild("Structure")
		local floor = structure and structure:FindFirstChild("Floor")
		spot = floor and floor:FindFirstChild("BoxFloorSpot") :: Attachment?
	end
	if not spot then
		return
	end
	clearCarryWeld(box)
	setAnchored(box, true)
	box:PivotTo(CFrame.new(spot.WorldPosition) * roomRotation(player))
	setState(box, "Bench")
	refreshPrompts(box)
	setBenchBox(player, box)
	setCarrying(player, nil)
	event(player, "PutDown", box)
end

onOpen = function(player: Player, box: Model)
	if getState(box) ~= "Bench" then
		return
	end
	local data = DataService.getData(player)
	local orderId = box:GetAttribute("OrderId")
	if not data or type(orderId) ~= "string" then
		return
	end
	local order = findOrder(data, orderId)
	if not order or order.status ~= "Delivered" then
		return
	end
	if InventoryService.count(player) + #order.items > Config.Inventory.MaxItems then
		event(player, "Refused", box, { message = "No room for more parts." })
		return
	end

	local opened = {}
	local uids: { string } = {}
	for _, item in order.items do
		local part = InventoryService.add(player, item.partId, item.condition, {
			trueCondition = item.trueCondition,
			faults = item.faults,
			revealed = true, -- opening the box shows the real condition (faults stay hidden)
			sourceListingId = order.listingId,
		})
		if part then
			table.insert(opened, { partId = item.partId, listed = item.condition, condition = item.trueCondition })
			if not item.loose then
				table.insert(uids, part.uid)
			end
		end
	end
	order.status = "Opened"
	DataService.requestSave(player)

	-- The flaps are animated by clients; free them from the body weld.
	for _, name in { "FlapL", "FlapR", "Tape" } do
		local part = box:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local weld = part:FindFirstChild("BoxWeld")
			if weld then
				weld:Destroy()
			end
			part.Anchored = true
		end
	end
	-- A junk PC (large box) goes straight onto an empty bench as a build, so
	-- the player only has to add the missing part (GDD 5.10 tutorial).
	local onBench = 0
	if order.boxType == "Large" and BuildService.isBenchEmpty(player) then
		onBench = BuildService.autoInstall(player, uids, true)
	end

	setState(box, "Empty")
	refreshPrompts(box)
	event(player, "Opened", box, { title = order.title, parts = opened, onBench = onBench })
	publishOrders(player)
	DeliveryService.Opened:Fire(player, order)
end

onTrash = function(player: Player, box: Model)
	if getState(box) ~= "Empty" then
		return
	end
	local s = stateOf(player)
	local data = DataService.getData(player)
	local orderId = box:GetAttribute("OrderId")
	if not data or type(orderId) ~= "string" then
		return
	end
	local _, index = findOrder(data, orderId)
	if index then
		table.remove(data.orders, index)
	end
	s.boxes[orderId] = nil
	if s.benchBox == box then
		setBenchBox(player, nil)
	end
	box:Destroy()
	WalletService.add(player, D.TrashRefund, "Recycle", "Recycled a box")
	event(player, "Trashed", nil)
end

-- Arrivals ----------------------------------------------------------------------

local function deliver(player: Player, order: Order, quiet: boolean)
	order.status = "Delivered"
	local box = spawnBox(player, order)
	DataService.requestSave(player)
	if box and not quiet then
		event(player, "Arrived", box, { title = order.title })
	end
end

-- After a (re)join: rebuild boxes for delivered orders, drop opened ones,
-- deliver anything that arrived while the player was away.
local function restore(player: Player)
	local s = stateOf(player)
	local data = DataService.getData(player)
	if s.restored or not data or not PlotService.getPlot(player) then
		return
	end
	s.restored = true
	local now = os.time()
	local awayArrivals = 0
	for i = #data.orders, 1, -1 do
		local order = data.orders[i]
		if order.status == "Opened" or type(order.items) ~= "table" then
			table.remove(data.orders, i) -- an opened box was left untrashed, or an unreadable order
		end
	end
	for _, order in data.orders do
		local valid = true
		for _, item in order.items do
			if not PartCatalog.get(item.partId) then
				valid = false
			end
		end
		if not valid then
			warn(`[DeliveryService] {player.Name}: order {order.id} has unknown parts; it stays undelivered`)
		elseif order.status == "Delivered" then
			spawnBox(player, order)
		elseif order.status == "Pending" and order.arriveAt <= now then
			deliver(player, order, true)
			awayArrivals += 1
		end
	end
	if awayArrivals > 0 then
		AwayService.addParcels(player, awayArrivals)
	end
	publishOrders(player)
end

local function tick()
	local now = os.time()
	for player, s in states do
		local data = s.restored and DataService.getData(player)
		if data then
			for _, order in data.orders do
				if order.status == "Pending" and order.arriveAt <= now then
					deliver(player, order, false)
				end
			end
		end
	end
end

-- If the player dies or respawns while carrying, the box goes back to the door.
local function dropCarried(player: Player)
	local s = states[player]
	local box = s and s.carrying
	if box then
		setCarrying(player, nil)
		if box.Parent then
			putAtDoor(player, box)
		end
	end
end

local function watchPlaceBoxPrompts(plot: Model)
	for _, descendant in plot:GetDescendants() do
		if descendant:IsA("ProximityPrompt") and descendant.Name == "PlaceBox" then
			descendant:SetAttribute("OwnerOnly", true)
			descendant.Triggered:Connect(function(player: Player)
				onPlaceAtBench(player, descendant)
			end)
		end
	end
end

-- Lifecycle -----------------------------------------------------------------------

function DeliveryService.init()
	MarketService.OrderPlaced:Connect(publishOrders)
	DataService.ProfileLoaded:Connect(function(player: Player)
		restore(player)
	end)
	PlotService.PlotClaimed:Connect(function(player: Player)
		task.defer(restore, player)
	end)
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			-- A respawn while carrying: put the box back at the door.
			dropCarried(player)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.Died:Connect(function()
					dropCarried(player)
				end)
			end
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		setBenchBox(player, nil) -- the plot goes to the next player with a free bench
		local s = states[player]
		states[player] = nil
		if s then
			for _, box in s.boxes do
				box:Destroy()
			end
		end
	end)
end

function DeliveryService.start()
	local plots = workspace:FindFirstChild(Config.Plots.FolderName)
	if plots then
		for _, plot in plots:GetChildren() do
			if plot:IsA("Model") then
				watchPlaceBoxPrompts(plot)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		task.spawn(restore, player)
	end
	task.spawn(function()
		while true do
			task.wait(D.TickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn("[DeliveryService] tick failed: " .. tostring(err))
			end
		end
	end)
end

-- Debug / tests ---------------------------------------------------------------------

-- Makes every pending order arrive now.
function DeliveryService.debugArriveAll(player: Player): number
	local data = DataService.getData(player)
	local n = 0
	if data then
		for _, order in data.orders do
			if order.status == "Pending" then
				order.arriveAt = os.time()
				n += 1
			end
		end
	end
	return n
end

-- Runs a box action as if the player had used its prompt (skips the prompt's own distance check).
function DeliveryService.debugAction(player: Player, action: string, orderId: string): string?
	local s = stateOf(player)
	local box = s.boxes[orderId]
	if not box then
		return nil
	end
	if action == "pickUp" then
		onPickUp(player, box)
	elseif action == "open" then
		onOpen(player, box)
	elseif action == "trash" then
		onTrash(player, box)
	elseif action == "place" then
		local bedroom = PlotService.getBedroom(player)
		local bench = bedroom and bedroom:FindFirstChild("Bench")
		local anchor = bench and bench:FindFirstChild("BoxDropAnchor")
		local prompt = anchor and anchor:FindFirstChild("PlaceBox")
		if prompt and prompt:IsA("ProximityPrompt") then
			onPlaceAtBench(player, prompt)
		end
	end
	return getState(box)
end

function DeliveryService.debugState(player: Player): { [string]: any }
	local s = stateOf(player)
	local boxes = {}
	for id, box in s.boxes do
		boxes[id] = getState(box)
	end
	return { boxes = boxes, carrying = s.carrying and s.carrying:GetAttribute("OrderId"), bench = s.benchBox and s.benchBox:GetAttribute("OrderId") }
end

return DeliveryService
