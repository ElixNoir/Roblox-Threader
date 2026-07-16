--!native


-- -- Dependencies

local Modules = script.Parent

local SharedTableRegistry = game:GetService("SharedTableRegistry")


-- -- State

local Global: SharedTable = SharedTable.new()
SharedTableRegistry:GetSharedTable("Global")

local Scopes = {}

local Module = {
	Global = Global,
	Scopes = Scopes
}

for _, scope: ModuleScript in script:GetChildren() do
	Scopes[scope.Name] = require(scope)
end


-- -- End

return Module
