--!strict
--!optimize 2

-- Loads Squash with Lune's Roblox datatypes, and fakes for the ones that Lune doesn't have.

local H = require("./harness")
local roblox = H.reflect()
local Enum = roblox.Enum

for _, name in
	{
		"BrickColor",
		"CFrame",
		"Color3",
		"ColorSequence",
		"ColorSequenceKeypoint",
		"Faces",
		"Font",
		"NumberRange",
		"NumberSequence",
		"NumberSequenceKeypoint",
		"Ray",
		"Rect",
		"Region3",
		"Region3int16",
		"UDim",
		"UDim2",
		"Vector2",
		"Vector2int16",
		"Vector3",
		"Vector3int16",
	}
do
	H.globals[name] = roblox[name]
end
H.globals.Enum = Enum

-- Roblox ignores the false values
H.globals.Axes = {
	new = function(...)
		local args = {}
		for i = 1, select("#", ...) do
			local value = select(i, ...)
			if value then
				table.insert(args, value)
			end
		end
		return roblox.Axes.new(table.unpack(args))
	end,
}
H.globals.Faces = { new = function(...)
	local args = {}
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		if value then
			table.insert(args, value)
		end
	end
	return roblox.Faces.new(table.unpack(args))
end }
H.globals.PhysicalProperties = {
	new = function(density, friction, elasticity, frictionWeight, elasticityWeight, acoustic)
		return {
			Density = density,
			Friction = friction,
			Elasticity = elasticity,
			FrictionWeight = frictionWeight,
			ElasticityWeight = elasticityWeight,
			AcousticAbsorption = acoustic or 1,
		}
	end,
}
H.globals.DateTime = {
	fromUnixTimestampMillis = function(ms)
		assert(ms >= -17987443200000 and ms <= 253402300799999, "Fields out of range")
		return { UnixTimestampMillis = ms }
	end,
}
H.globals.TweenInfo = {
	new = function(time, style, direction, count, reverses, delay)
		return {
			Time = time,
			EasingStyle = style,
			EasingDirection = direction,
			RepeatCount = count,
			Reverses = reverses,
			DelayTime = delay,
		}
	end,
}
H.globals.FloatCurveKey = {
	new = function(time, value, interpolation)
		return { Time = time, Value = value, Interpolation = interpolation }
	end,
}
H.globals.RotationCurveKey = {
	new = function(time, value, interpolation)
		return { Time = time, Value = value, Interpolation = interpolation }
	end,
}
H.globals.PathWaypoint = {
	new = function(position, action, label)
		return { Position = position, Action = action, Label = label }
	end,
}
H.globals.OverlapParams = {
	new = function()
		return {
			MaxParts = 0,
			Tolerance = 0,
			CollisionGroup = "Default",
			BruteForceAllSlow = false,
			RespectCanCollide = false,
			FilterType = Enum.RaycastFilterType.Exclude,
		}
	end,
}
H.globals.RaycastParams = {
	new = function()
		return {
			CollisionGroup = "Default",
			BruteForceAllSlow = false,
			RespectCanCollide = false,
			IgnoreWater = false,
			FilterType = Enum.RaycastFilterType.Exclude,
		}
	end,
}
H.globals.CatalogSearchParams = {
	new = function()
		return {
			IncludeOffSale = false,
			Limit = 30,
			MinPrice = 0,
			MaxPrice = 2147483647,
			CreatorName = "",
			SearchKeyword = "",
			SortType = Enum.CatalogSortType.Relevance,
			SortAggregation = Enum.CatalogSortAggregation.AllTime,
			CategoryFilter = Enum.CatalogCategoryFilter.None,
			SalesTypeFilter = Enum.SalesTypeFilter.All,
			AssetTypes = {},
			BundleTypes = {},
			CreatorType = Enum.CreatorTypeFilter.All,
			CreatorId = 0,
		}
	end,
}

return function(path)
	local loaded = H.load(`{path}/init.luau`)
	local count = 0
	return function()
		count += 1
		return H.require(H.build(loaded, `Squash{count}`, H.services.ReplicatedStorage))
	end
end
