--!strict
--!optimize 2

-- Standalone Luau CLI test. Run from the repository root with luau tests/testi.luau.
local Squash = require("../src")

local function get(byte: number)
	if byte == 1 then
		return Squash.i8()
	elseif byte == 2 then
		return Squash.i16()
	elseif byte == 3 then
		return Squash.i24()
	elseif byte == 4 then
		return Squash.i32()
	elseif byte == 5 then
		return Squash.i40()
	elseif byte == 6 then
		return Squash.i48()
	elseif byte == 7 then
		return Squash.i56()
	else
		return Squash.i64()
	end
end

local RANGE = 10

for b = 1, 8 do
	local serdes = get(b)
	local c = Squash.cursor()

	local BOUNDARY = 2^(b * 8 - 1)
	local MAX = 2^(b * 8)

	-- Step the offset, since adding one to a 56- or 64-bit boundary can round back to itself.
	for _, center in { -BOUNDARY, BOUNDARY, 0 } do
		local step = math.max(1, math.abs(center) / 2^52)
		for offset = -RANGE, RANGE do
			local i = center + offset * step
			local expected = if i < -BOUNDARY then i + MAX elseif i >= BOUNDARY then i - MAX else i
			serdes.ser(c, i)
			local actual = serdes.des(c)
			assert(expected == actual, string.format("i%d: expected %.17g, got %.17g", b * 8, expected, actual))
		end
	end
end

print("Squash integer boundaries passed")
