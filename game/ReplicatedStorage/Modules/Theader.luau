--!native
--!strict


-- -- Dependencies

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local SharedTableRegistry = game:GetService("SharedTableRegistry")

local Recycler = require(script.Parent.Recycler)


-- -- State

local Global: SharedTable = SharedTable.new()
SharedTableRegistry:SetSharedTable("Global", Global)

local Module = {
	Global = Global
}

local Actors: {Actor} = {} --: SharedTable = SharedTable.new()
--SharedTableRegistry:SetSharedTable("Actors", Actors)

local BaseActor = ReplicatedFirst.Actor
local Workloads: {number} = {}


-- -- Access


-- -- Functions

--[[
	Choses an actor automatically.
	Will be the actor with the lowest amount of active requests.
	Does not chose based on a complex heuristic.
]]
local function fitActor(): number
	local chosenActorId: number
	local minimumWorkload = math.huge
	for actorId: number, actor: Actor in Actors do
		local workload = Workloads[actorId]
		if workload < minimumWorkload then
			minimumWorkload = workload
			chosenActorId = actorId
		end
	end
	
	return chosenActorId
end Module.fitActor = fitActor

--[[
	Asynchronous call to all actors. Returns a table of results.
	The function will not yield until all actors have responded.
]]
function Module.callAll(scope: string, ...: any): {any}
	local thread = coroutine.running()
	local active: number = #Actors --Actors.size()
	local results = table.create(active)
	for actorId: number, actor: Actor in Actors do
		Workloads[actorId] += 1
		local connection: RBXScriptConnection
		connection = actor:BindToMessageParallel(scope, function(...: any)
			connection:Disconnect()
			Workloads[actorId] -= 1
			results[actorId] = {...}
			active -= 1
			if active == 0 then
				task.spawn(thread, results)
			end
		end)
		actor:SendMessage(scope, ...)
	end
	return coroutine.yield()
end

--[[
	Asynchronous call to an automatically chosen actor.
	
	Returns: a stack of results.
]]
function Module.call(scope: string, ...: any): ...any
	local thread = coroutine.running()
	local chosenActorId = fitActor()
	local chosenActor: Actor = Actors[chosenActorId]
	Workloads[chosenActorId] += 1
	local connection: RBXScriptConnection
	connection = chosenActor:BindToMessageParallel(scope, function(...: any)
		connection:Disconnect()
		Workloads[chosenActorId] -= 1
		task.spawn(thread, ...)
	end)
	chosenActor:SendMessage(scope, ...)
	return coroutine.yield()
end

--[[
	Synchronous listener to an automatically chosen actor.  Stops listening when explicitly disconnected.
	
	Returns: a disconnect function.
]]
function Module.connectParallel(scope: string, callback: (connection: RBXScriptConnection, ...any) -> ...any): () -> ()
	local chosenActorId = fitActor()
	local chosenActor: Actor = Actors[chosenActorId]
	Workloads[chosenActorId] += 1
	local connection: RBXScriptConnection
	connection = chosenActor:BindToMessageParallel(scope, function(...: any)
		task.spawn(callback, connection, ...)
	end)
	return function()
		connection:Disconnect()
		Workloads[chosenActorId] -= 1
	end
end

--[[
	Synchronous call to an automatically chosen actor.
]]
function Module.invoke(scope: string, ...: any)
	local chosenActorId = fitActor()
	local chosenActor: Actor = Actors[chosenActorId]
	Workloads[chosenActorId] += 1
	local connection: RBXScriptConnection
	connection = chosenActor:BindToMessageParallel(scope, function(...: any)
		connection:Disconnect()
		Workloads[chosenActorId] -= 1
	end)
	chosenActor:SendMessage(scope, ...)
end

--[[
	Synchronous call to all actors.
]]
function Module.invokeAll(scope: string, ...: any)
	for actorId: number, actor: Actor in Actors do
		Workloads[actorId] += 1
		local connection: RBXScriptConnection
		connection = actor:BindToMessageParallel(scope, function(...: any)
			connection:Disconnect()
			Workloads[actorId] -= 1
		end)
		actor:SendMessage(scope, ...)
	end
end

--[[
	Synchronous listener to an automatically chosen actor.  Stops listening after a message is received or when explicitly disconnected.
	
	Returns: a disconnect function.
]]
function Module.onceParallel(scope: string, callback: (...any) -> ...any): () -> ()
	local chosenActorId = fitActor()
	local chosenActor: Actor = Actors[chosenActorId]
	Workloads[chosenActorId] += 1
	local connection: RBXScriptConnection
	connection = chosenActor:BindToMessageParallel(scope, function(...: any)
		connection:Disconnect()
		Workloads[chosenActorId] -= 1
		task.spawn(callback, ...)
	end)
	return function()
		if not connection.Connected then
			return
		end
		connection:Disconnect()
		Workloads[chosenActorId] -= 1
	end
end

--[[
	Reserves a number of actors.  It is advisable to reserve between 16 and 64.  This is not necessary, but it is recommended.
]]
function Module.reserveActors(count: number)
	for index = #Actors, count do
		local actor = BaseActor:Clone()
		actor.Parent = ReplicatedFirst
		Actors[index] = actor
		Workloads[index] = 0
	end
end


-- -- End

return Module
