--!strict
--!optimize 2

-- Squash spec. Run from the repo root: `lune run test/spec` (optional arg: id filter). test/golden.json holds the bytes
-- of 5.0.0 for the samples below, the fork has to write the same ones and read them (GOLDEN=<src dir of 5.0.0>
-- records it again). Set NATIVE=1 for codegen. Results: test/tests.json.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local H = require("./harness")
local roblox = H.reflect()
local test, eq, deepEq, throws = H.test, H.eq, H.deepEq, H.throws
H.options.codegenEnabled = process.env.NATIVE ~= nil
local fresh = require("./setup")(process.env.GOLDEN or process.env.SRC or "src")
local S = fresh()
local g, Enum = H.globals, roblox.Enum

local function encode(codec, value, capacity)
	local cursor = S.cursor(capacity)
	codec.ser(cursor, value)
	return cursor
end
local function transfer(codec, value, capacity)
	return codec.des(S.frombuffer(S.tobuffer(encode(codec, value, capacity))))
end
local function hex(cursor)
	return (string.gsub(buffer.tostring(S.tobuffer(cursor)), ".", function(c)
		return string.format("%02x", string.byte(c))
	end))
end

-- Same bytes as 5.0.0 ---------------------------------------------------------------------------------

local samples: { { name: string, codec: any, value: any } } = {}
local function sample(name: string, codec: any, value: any)
	table.insert(samples, { name = name, codec = codec, value = value })
end
do
	local u8, f32, boolean, str = S.u8(), S.f32(), S.boolean(), S.string()
	for size = 8, 64, 8 do
		local max = 2 ^ math.min(size, 53) - 1
		for i, value in { 0, 1, 127, 128, 200 % (max + 1), max // 3, max } do
			sample(`u{size}/{i}`, S[`u{size}`](), value)
		end
		local half = 2 ^ math.min(size - 1, 53)
		for i, value in { 0, -1, 5, -half, half - 1, -(half // 3) } do
			sample(`i{size}/{i}`, S[`i{size}`](), value)
		end
	end
	sample("f32", f32, 3.14159)
	sample("f64", S.f64(), -2.718281828459045)
	for i = 0, 52 do
		sample(`vlq/{i}`, S.vlq(), 2 ^ i)
		sample(`vlq/{i}-1`, S.vlq(), 2 ^ i - 1)
	end
	sample("range/1", S.range(-100, 100), -37)
	sample("range/2", S.range(1000, 70000), 69999)
	sample("range/3", S.range(-2 ^ 31, 2 ^ 31), 12345)
	sample("range/4", S.range(0, 2 ^ 50), 2 ^ 49 + 1)
	sample("string/empty", str, "")
	sample("string/short", str, "Hello, World!")
	sample("string/long", str, string.rep("squash\0", 50))
	sample("string/fixed", S.string(5), "fixed")
	sample("buffer", S.buffer(), buffer.fromstring("some\0bytes"))
	sample("buffer/fixed", S.buffer(4), buffer.fromstring("four"))
	sample("opt/nil", S.opt(u8), nil)
	sample("opt/value", S.opt(u8), 7)
	for _, n in { 0, 1, 7, 8, 9, 17, 60 } do
		local bools, opts, numbers, sparse, words = {}, {}, {}, {}, {}
		for i = 1, n do
			bools[i] = i % 3 == 0
			numbers[i] = i * 31 % 256
			words[i] = string.rep("x", i % 5)
			if i % 2 == 0 or i == n then
				opts[i] = i % 4 == 0
				sparse[i] = i
			end
		end
		sample(`array/boolean/{n}`, S.array(boolean), bools)
		if n > 0 then -- 5.0.0 mixes these up
			sample(`array/boolean/fixed/{n}`, S.array(boolean, n), bools)
		end
		sample(`array/boolean/u16/{n}`, S.array(boolean, S.u16()), bools)
		sample(`array/opt-boolean/{n}`, S.array(S.opt(boolean)), opts)
		sample(`array/opt-u16/{n}`, S.array(S.opt(S.u16())), sparse)
		if n > 0 then -- 5.0.0 mixes these up
			sample(`array/opt-u16/fixed/{n}`, S.array(S.opt(S.u16()), n), sparse)
		end
		sample(`array/u8/{n}`, S.array(u8), numbers)
		sample(`array/i24/{n}`, S.array(S.i24()), numbers)
		if n > 0 then -- 5.0.0 mixes these up
			sample(`array/f64/fixed/{n}`, S.array(S.f64(), n), numbers)
		end
		sample(`array/u32/u8/{n}`, S.array(S.u32(), u8), numbers)
		sample(`array/string/{n}`, S.array(str), words)
		sample(`array/array/{n}`, S.array(S.array(u8)), { numbers, {}, numbers })
	end
	sample("map", S.map(str, u8), { only = 1 })
	sample("map/fixed", S.map(u8, str, 1), { [3] = "three" })
	sample("literal", S.literal("a", false, 3), false)
	sample("table", S.table({ string = str }), { key = "value" })
	local record = S.record({
		a = u8,
		b = str,
		flag = boolean,
		other = boolean,
		maybe = S.opt(boolean),
		maybe2 = S.opt(boolean),
		number = S.opt(S.u16()),
		text = S.opt(str),
		nested = S.record({ x = f32, y = f32 }),
		list = S.array(u8),
	})
	sample("record/full", record, {
		a = 1,
		b = "bee",
		flag = true,
		other = false,
		maybe = false,
		maybe2 = true,
		number = 700,
		text = "t",
		nested = { x = 1, y = 2 },
		list = { 1, 2, 3 },
	})
	sample("record/sparse", record, { a = 1, b = "", flag = false, other = true, maybe2 = false, nested = { x = 0, y = -1 }, list = {} })
	sample("record/flags", S.record({ a = boolean, b = boolean, c = S.opt(boolean) }), { a = true, b = false })
	sample("record/numbers", S.record({ a = u8, b = S.i16(), c = S.f64() }), { a = 5, b = -5, c = 0.5 })

	sample("vector3", S.vector3(f32), vector.create(1, -2, 3.5))
	sample("Vector3", S.Vector3(S.i16()), g.Vector3.new(1, -2, 300))
	sample("Vector3/vlq", S.Vector3(S.vlq()), g.Vector3.new(1, 200, 3000))
	sample("Vector2", S.Vector2(f32), g.Vector2.new(0.5, -2))
	sample("Vector2int16", S.Vector2int16(), g.Vector2int16.new(-5, 600))
	sample("Vector3int16", S.Vector3int16(), g.Vector3int16.new(-5, 600, 1))
	sample("UDim", S.UDim(f32), g.UDim.new(0.5, 20))
	sample("UDim2", S.UDim2(f32), g.UDim2.new(0.5, 20, 1, -4))
	sample("Rect", S.Rect(f32), g.Rect.new(1, 2, 3, 4))
	sample("Color3", S.Color3(), g.Color3.fromRGB(12, 250, 100))
	sample("ColorSequence", S.ColorSequence(), g.ColorSequence.new({
		g.ColorSequenceKeypoint.new(0, g.Color3.fromRGB(1, 2, 3)),
		g.ColorSequenceKeypoint.new(0.4, g.Color3.fromRGB(100, 2, 3)),
		g.ColorSequenceKeypoint.new(1, g.Color3.fromRGB(200, 250, 3)),
	}))
	sample("NumberRange", S.NumberRange(f32), g.NumberRange.new(1, 5))
	sample("NumberSequence", S.NumberSequence(f32), g.NumberSequence.new({
		g.NumberSequenceKeypoint.new(0, 1, 0.5),
		g.NumberSequenceKeypoint.new(1, 0, 0),
	}))
	sample("BrickColor", S.BrickColor(), g.BrickColor.new("Bright red"))
	sample("EnumItem", S.EnumItem(Enum.Material), Enum.Material.Grass)
	sample("Axes", S.Axes(), g.Axes.new(Enum.Axis.X, Enum.Axis.Z))
	sample("Faces", S.Faces(), g.Faces.new(Enum.NormalId.Front, Enum.NormalId.Top))
	sample("Font", S.Font(), g.Font.new("rbxasset://fonts/families/Arial.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic))
	sample("Ray", S.Ray(f32), g.Ray.new(g.Vector3.new(1, 2, 3), g.Vector3.new(0, 0, 1)))
	sample("Region3", S.Region3(f32), g.Region3.new(g.Vector3.new(0, 0, 0), g.Vector3.new(4, 8, 2)))
	sample("Region3int16", S.Region3int16(), g.Region3int16.new(g.Vector3int16.new(0, 1, 2), g.Vector3int16.new(4, 8, 9)))
	sample("DateTime", S.DateTime(), g.DateTime.fromUnixTimestampMillis(1764720000000))
	sample("DateTime/far", S.DateTime(), g.DateTime.fromUnixTimestampMillis(253402300799999))
	sample("TweenInfo", S.TweenInfo(), g.TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 3, true, 0.5))
	sample("FloatCurveKey", S.FloatCurveKey(), g.FloatCurveKey.new(1, 0.5, Enum.KeyInterpolationMode.Cubic))
	sample("PhysicalProperties", S.PhysicalProperties(), g.PhysicalProperties.new(1, 0.5, 0.25, 2, 3))
	sample("PathWaypoint", S.PathWaypoint(f32), g.PathWaypoint.new(g.Vector3.new(1, 2, 3), Enum.PathWaypointAction.Jump, "Label"))
	local overlap = g.OverlapParams.new()
	overlap.MaxParts = 65535
	overlap.RespectCanCollide = true
	sample("OverlapParams", S.OverlapParams(), overlap)
	local ray = g.RaycastParams.new()
	ray.IgnoreWater, ray.CollisionGroup = true, "Players"
	sample("RaycastParams", S.RaycastParams(), ray)
	local catalog = g.CatalogSearchParams.new()
	catalog.SearchKeyword, catalog.CreatorName, catalog.MinPrice = "hat", "Someone", 5
	sample("CatalogSearchParams", S.CatalogSearchParams(), catalog)
	for i, cframe in
		{
			g.CFrame.new(1, 2, 3),
			g.CFrame.new(1, 2, 3) * g.CFrame.Angles(math.rad(90), 0, 0),
			g.CFrame.new(-4, 5, 6) * g.CFrame.Angles(0.3, -0.2, 1.1),
			g.CFrame.Angles(2, 1, -2),
		}
	do
		sample(`CFrame/{i}`, S.CFrame(f32), cframe)
		sample(`CFrame/vlq/{i}`, S.CFrame(S.i32()), cframe)
		sample(`rotation/{i}`, S.rotation(), cframe - cframe.Position)
		sample(`RotationCurveKey/{i}`, S.RotationCurveKey(f32), g.RotationCurveKey.new(1, cframe, Enum.KeyInterpolationMode.Linear))
	end
end

if process.env.GOLDEN then
	local golden = {}
	for _, s in samples do
		golden[s.name] = hex(encode(s.codec, s.value, 4096))
	end
	fs.writeFile("test/golden.json", serde.encode("json", golden, true))
	print("recorded", #samples)
	process.exit(0)
end
local golden = serde.decode("json", fs.readFile("test/golden.json"))

test("golden/same-bytes", function()
	for _, s in samples do
		eq(hex(encode(s.codec, s.value, 4096)), golden[s.name], s.name)
	end
end)

-- Every sample has to survive in a cursor with other data around it, and in one that is exactly large enough.
test("golden/round-trips", function()
	for _, s in samples do
		local size = #golden[s.name] // 2
		local cursor = S.cursor(0)
		S.u16().ser(cursor, 4242)
		s.codec.ser(cursor, s.value)
		S.u16().ser(cursor, 777)
		eq(S.u16().des(cursor), 777, s.name)
		local first = s.codec.des(cursor)
		eq(S.u16().des(cursor), 4242, s.name)
		-- what comes out writes the same bytes again
		eq(hex(encode(s.codec, first, size)), golden[s.name], `{s.name} again`)
	end
end)

-- Bugs --------------------------------------------------------------------------------------------------

test("bug/long-boolean-arrays", function()
	for _, n in { 64, 65, 1000 } do
		for _, length in { "none", n, S.u16() } do
			local codec = S.array(S.boolean(), if length == "none" then nil else length)
			local list = table.create(n, true)
			deepEq(transfer(codec, list), list)
		end
	end
end)

test("bug/array-of-length-0-and-without-length", function()
	local squash = fresh()
	local fixed, dynamic = squash.array(squash.u8(), 0), squash.array(squash.u8())
	local cursor = squash.cursor()
	dynamic.ser(cursor, { 1, 2 })
	deepEq(dynamic.des(cursor), { 1, 2 })
	fixed.ser(cursor, {})
	eq(squash.getpos(squash.getbuf(cursor)), 4)
end)

test("bug/tuples-with-nil", function()
	local u8 = S.u8()
	local tuple = S.tuple(u8, S.opt(u8), u8, S.opt(u8))
	local cursor = S.cursor()
	u8.ser(cursor, 99)
	tuple.ser(cursor, 1, nil, 2, nil)
	local result = table.pack(tuple.des(cursor))
	deepEq({ result.n, result[1], result[2] == nil, result[3] }, { 4, 1, true, 2 })
	eq(u8.des(cursor), 99)
end)

test("bug/large-u64", function()
	for _, value in { 2 ^ 63, 2 ^ 63 + 2 ^ 20, 2 ^ 64 - 2048 } do
		eq(transfer(S.u64(), value), value)
	end
end)

test("numbers/signed-high-word", function()
	-- The sign belongs to the stored high word, before the sum rounds to a Luau number.
	for _, width in { 3, 5, 6, 7, 8 } do
		local signed = S[`i{width * 8}`]()
		local grouped = S.array(signed, 1)
		for _, high in { 0, 127, 128, 255 } do
			for _, low in { 0, 1, 127, 255 } do
				local bytes = buffer.fromstring(string.rep(string.char(low), width - 1) .. string.char(high))
				local decoded = signed.des(S.frombuffer(bytes))
				eq(decoded, grouped.des(S.frombuffer(bytes))[1])
				if high == 127 and low == 255 then
					eq(decoded, 2 ^ (width * 8 - 1) - 1)
				end
			end
		end
	end
end)

test("numbers/signed-wrap", function()
	local signed = S.i64()
	eq(transfer(signed, -1.5), -1)
	eq(transfer(signed, 1.5), 1)
	for _, value in { -2 ^ 63 - 2048, -2 ^ 63, 2 ^ 63 - 1024, 2 ^ 63 + 2048 } do
		local scalar = encode(signed, value)
		local grouped = encode(S.array(signed, 1), { value })
		eq(hex(scalar), hex(grouped))
		eq(signed.des(scalar), if value < -2 ^ 63 then value + 2 ^ 64 elseif value >= 2 ^ 63 then value - 2 ^ 64 else value)
	end
end)

test("bug/wide-ranges", function()
	for _, case in { { -2 ^ 53, 2 ^ 53 }, { -2 ^ 54, 2 ^ 53 }, { -2 ^ 62, 2 ^ 62 }, { 1, 2 ^ 55 } } do
		local range = S.range(case[1], case[2])
		for _, value in { case[1], case[2], 1, 2, 5, 1000000007, if case[1] < 0 then -1 else 3 } do
			eq(transfer(range, value), value, `{case[1]} {case[2]}`)
		end
	end
end)

test("bug/dates-before-1970", function()
	for _, ms in { -1, -17987443200000, 0, 2 ^ 47 + 5, 253402300799999 } do
		eq(transfer(S.DateTime(), g.DateTime.fromUnixTimestampMillis(ms)).UnixTimestampMillis, ms)
	end
end)

test("bug/endless-tweens", function()
	for _, case in { { -1, true }, { -1, false }, { 0, false }, { 127, true }, { 100000, false } } do
		local info = transfer(S.TweenInfo(), g.TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, case[1], case[2], 0))
		eq(info.RepeatCount, case[1])
		eq(info.Reverses, case[2])
	end
end)

test("bug/empty-cursors", function()
	for _, name in { "u8", "u16", "i24", "u32", "f32", "f64", "u64", "boolean", "vlq", "string", "buffer", "Color3" } do
		local cursor = S.cursor()
		throws(function()
			S[name]().des(cursor)
		end, "cursor")
		eq(S.getpos(S.getbuf(cursor)), 4, name)
	end
	local cursor = S.cursor()
	S.u8().ser(cursor, 1)
	throws(function()
		S.u16().des(cursor)
	end, "cursor")
	eq(S.u8().des(cursor), 1)
end)

test("vlq/wire-and-cursor", function()
	local codec = S.vlq()
	for _, case in {
		{ -1.5, "7e", 126 }, { 127.75, "7f", 127 }, { 128.5, "0081", 128 },
		{ 2 ^ 40 + 5, "0580808080a0", 2 ^ 40 + 5 },
		{ 2 ^ 56, "0080808080808080", 0 },
	} do
		local cursor = encode(codec, case[1], 1)
		eq(hex(cursor), case[2])
		eq(codec.des(cursor), case[3])
		eq(S.getpos(S.getbuf(cursor)), 4)
	end
	local short = S.frombuffer(buffer.fromstring(string.rep("\128", 7)))
	throws(function()
		codec.des(short)
	end, "cursor")
	eq(S.getpos(S.getbuf(short)), 11)
	local capped = S.frombuffer(buffer.fromstring("A" .. string.rep("\129", 8)))
	eq(codec.des(capped), (2 ^ 56 - 1) // 127)
	eq(S.u8().des(capped), 65)
end)

test("bug/lengths-from-bad-data", function()
	for _, codec in { S.string(), S.buffer(), S.array(S.u8()), S.array(S.boolean()), S.array(S.opt(S.boolean())), S.array(S.string()) } do
		local cursor = S.cursor()
		S.vlq().ser(cursor, 2 ^ 50)
		local before = os.clock()
		throws(function()
			codec.des(cursor)
		end, "cursor")
		eq(os.clock() - before < 0.1, true)
	end
end)

test("bug/fixed-strings", function()
	local codec, cursor = S.string(4), S.cursor()
	codec.ser(cursor, "ABCD")
	codec.des(cursor)
	codec.ser(cursor, "Q")
	eq(codec.des(cursor), "Q\0\0\0")
	eq(transfer(S.string(2), "ABCD", 2), "AB")
end)

test("bug/more-than-256-literals", function()
	local list = {}
	for i = 1, 257 do
		list[i] = i
	end
	local codec = S.literal(table.unpack(list))
	eq(transfer(codec, 256), 256)
	throws(function()
		transfer(codec, 257)
	end)
end)

test("bug/fixed-maps-with-another-size", function()
	throws(function()
		transfer(S.map(S.u8(), S.u8(), 1), { [1] = 1, [2] = 2 })
	end, "length")
	throws(function()
		transfer(S.table({ string = S.string() }, 2), { a = "a" })
	end, "length")
end)

test("print/large-cursor", function()
	local printed = ""
	g.print = function(text)
		printed = text
	end
	local squash = fresh()
	g.print = nil
	local cursor = squash.cursor(4)
	squash.u16().ser(cursor, 4000)
	squash.print(cursor)
	eq(printed, "Pos: 2 / 4\nBuf: { 160 15 0 0 }\n              ^")
	squash.print(squash.cursor(65536))
	eq(string.sub(printed, 1, 14), "Pos: 0 / 65536")
end)

test("bug/fonts-from-the-catalog", function()
	local font = g.Font.new("rbxassetid://12187370747", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
	local copy = transfer(S.Font(), font)
	eq(copy.Family, font.Family)
	eq(copy.Weight, font.Weight)
	eq(#transfer(S.array(S.Font()), { font, font }), 2)
	-- exactly large enough for the name
	eq(transfer(S.Font(), g.Font.new("rbxasset://fonts/families/Arial.json"), 6).Family, "rbxasset://fonts/families/Arial.json")
end)

test("bug/catalog-filters", function()
	local params = g.CatalogSearchParams.new()
	params.AssetTypes = { Enum.AvatarAssetType.Hat, Enum.AvatarAssetType.Shirt }
	params.BundleTypes = { Enum.BundleType.BodyParts }
	params.CreatorId, params.CreatorType = 10000000123, Enum.CreatorTypeFilter.Group
	local copy = transfer(S.CatalogSearchParams(), params)
	deepEq({ copy.AssetTypes[2], #copy.BundleTypes, copy.CreatorId }, { params.AssetTypes[2], 1, 10000000123 })
	eq(copy.BundleTypes[1], Enum.BundleType.BodyParts)
	eq(copy.CreatorType, Enum.CreatorTypeFilter.Group)
end)

test("bug/lost-fields", function()
	local overlap = g.OverlapParams.new()
	overlap.MaxParts, overlap.Tolerance, overlap.BruteForceAllSlow = 65536, 0.0625, true
	local copy = transfer(S.OverlapParams(), overlap)
	deepEq({ copy.MaxParts, copy.Tolerance, copy.BruteForceAllSlow, copy.RespectCanCollide }, { 65536, 0.0625, true, false })
	local key = g.FloatCurveKey.new(1, 2, Enum.KeyInterpolationMode.Cubic)
	key.LeftTangent = 3
	local keys = transfer(S.array(S.FloatCurveKey()), { key, g.FloatCurveKey.new(2, 2, Enum.KeyInterpolationMode.Linear), key })
	deepEq({ keys[1].LeftTangent, keys[1].RightTangent == nil, keys[2].LeftTangent == nil, keys[3].LeftTangent }, { 3, true, true, 3 })
	eq(keys[1].Interpolation, Enum.KeyInterpolationMode.Cubic)
	local physical = transfer(S.PhysicalProperties(), g.PhysicalProperties.new(1, 2, 0.5, 4, 5, 0.25))
	deepEq({ physical.Density, physical.ElasticityWeight, physical.AcousticAbsorption }, { 1, 5, 0.25 })
end)

test("bug/half-turns", function()
	local squash = fresh() -- as Roblox: ToAxisAngle returns an axis of the coordinate system close to a half turn
	local real = g.CFrame.fromAxisAngle(g.Vector3.new(5, 13, 5).Unit, math.pi)
	local fake = setmetatable({ Position = real.Position }, {
		__index = function(_, name)
			return function()
				if name == "ToAxisAngle" then
					return g.Vector3.new(0, -1, 0), math.pi
				end
				return real[name](real)
			end
		end,
	})
	local cursor = squash.cursor()
	squash.rotation().ser(cursor, fake)
	local copy = squash.rotation().des(cursor)
	local _, angle = (copy:Inverse() * real):ToAxisAngle()
	eq(angle < 0.02, true, tostring(angle))
end)

test("bug/codecs-are-freed", function()
	local squash = fresh()
	local weak = setmetatable({} :: { [any]: boolean }, { __mode = "k" })
	for i = 1, 50 do
		local custom = { ser = function() end, des = function() end }
		for _, codec in
			{
				squash.range(i, i + 10),
				squash.string(i + 1000),
				squash.buffer(i + 1000),
				squash.opt(custom),
				squash.array(custom, i),
				squash.array(squash.opt(custom)),
				squash.Vector3(custom),
				squash.CFrame(custom),
				squash.NumberRange(custom),
			}
		do
			weak[codec] = true
		end
	end
	local live = squash.opt(squash.u8())
	H.collect()
	local n = 0
	for _ in weak do
		n += 1
	end
	eq(n < 20, true, `{n} alive`)
	eq(squash.opt(squash.u8()), live)
	eq(squash.Vector3(squash.f32()) == squash.Vector3(squash.f32()), true)
	local cursor = squash.cursor()
	squash.array(live).ser(cursor, { 1, nil, 3 })
	deepEq(squash.array(live).des(cursor)[3], 3)
end)

-- Strings -------------------------------------------------------------------------------------------------

-- arrays and vectors write numbers without the cursor functions, the bytes have to be the same
test("numbers/grouped-like-alone", function()
	for _, name in { "u8", "u16", "u24", "u32", "u40", "u48", "u56", "u64", "i8", "i16", "i24", "i32", "i40", "i48", "i56", "i64", "f32", "f64" } do
		local codec, size = S[name](), assert(tonumber(string.sub(name, 2)))
		local kind = string.sub(name, 1, 1)
		local list = { 0, 1, 2, 100, 127 }
		if kind ~= "f" then
			for power = 7, math.min(size - (if kind == "i" then 1 else 0), 53) do
				table.insert(list, 2 ^ power - 1)
				if kind == "i" then
					table.insert(list, -2 ^ power)
					table.insert(list, 1 - 2 ^ power)
				end
			end
		end
		local one, grouped = S.cursor(), S.cursor()
		for _, x in list do
			codec.ser(one, x)
		end
		S.array(codec, #list).ser(grouped, list)
		eq(hex(one), hex(grouped), name)
		deepEq(S.array(codec, #list).des(grouped), list, name)
		for i = 1, #list - 2 do
			local value = { X = list[i], Y = list[i + 1], Z = list[i + 2] }
			one, grouped = S.cursor(), S.cursor()
			codec.ser(one, value.Z)
			codec.ser(one, value.Y)
			codec.ser(one, value.X)
			S.Vector3(codec).ser(grouped, value)
			eq(hex(one), hex(grouped), name)
		end
	end
end)

-- One-byte lengths have their own path, the bytes are the same on both sides of every prefix size
test("strings/length-prefix", function()
	local str, u8 = S.string(), S.u8()
	for n, prefix in { [0] = "\0", [1] = "\1", [127] = "\127", [128] = "\0\129", [16383] = "\127\255", [16384] = "\0\128\129" } do
		local text = string.rep("s", n)
		-- behind another byte: no room, room for the text only, exactly enough, more than enough
		for _, size in { 0, n + 1, n + 1 + #prefix, n + 64 } do
			local cursor = S.cursor(size)
			u8.ser(cursor, 42)
			str.ser(cursor, text)
			eq(buffer.tostring(S.tobuffer(cursor)), "*" .. text .. prefix, `{n} in {size}`)
			eq(str.des(cursor), text, `{n} in {size}`)
			eq(u8.des(cursor), 42, `{n} in {size}`)
		end
	end
end)

test("buffers/length-prefix", function()
	local codec, u8 = S.buffer(), S.u8()
	for n, prefix in { [0] = "\0", [1] = "\1", [127] = "\127", [128] = "\0\129", [16383] = "\127\255", [16384] = "\0\128\129" } do
		local text = string.rep("\255", n)
		local payload = buffer.fromstring(text)
		for _, size in { 0, n + 1, n + 1 + #prefix, n + 64 } do
			local cursor = S.cursor(size)
			u8.ser(cursor, 42)
			codec.ser(cursor, payload)
			local expectedCapacity = size + 4
			while expectedCapacity < 5 + n + #prefix do
				expectedCapacity *= 2
			end
			eq(buffer.len(cursor[1]), expectedCapacity)
			eq(buffer.tostring(S.tobuffer(cursor)), "*" .. text .. prefix)
			eq(buffer.tostring(codec.des(cursor)), text)
			eq(u8.des(cursor), 42)
			eq(S.getpos(cursor[1]), 4)
		end
	end
end)

test("buffers/fixed-and-truncated", function()
	local cursor = S.cursor(1)
	local fixed = S.buffer(2)
	fixed.ser(cursor, buffer.fromstring("abc"))
	eq(buffer.tostring(S.tobuffer(cursor)), "ab")
	eq(buffer.tostring(fixed.des(cursor)), "ab")
	throws(function()
		fixed.ser(cursor, buffer.fromstring("a"))
	end)
	eq(S.getpos(cursor[1]), 4)
	local short = S.frombuffer(buffer.fromstring("ab\3"))
	throws(function()
		S.buffer().des(short)
	end, "cursor")
	eq(S.getpos(short[1]), 6)
end)

test("strings/truncated", function()
	local cursor = S.frombuffer(buffer.fromstring("ab\3"))
	throws(function()
		S.string().des(cursor)
	end, "cursor")
	eq(S.getpos(S.getbuf(cursor)), 6) -- the length is consumed, the text is not
end)

test("strings/convert", function()
	local s = S.string
	eq(s.convert("255", s.decimal, s.binary), "11111111")
	eq(s.convert("0", s.decimal, s.binary), "0")
	eq(s.convert("000", s.decimal, s.hexadecimal), "0")
	eq(s.convert("", s.decimal, s.hexadecimal), "")
	eq(s.convert("", s.decimal, ""), "")
	eq(s.convert("?", s.decimal, "x"), "")
	throws(function()
		s.convert("1", s.decimal, "x")
	end, "outAlphabet")
	eq(s.convert("007", s.decimal, s.decimal), "7")
	eq(s.convert("1?2", s.decimal, s.hexadecimal), "C", "characters outside of the alphabet are skipped")
	eq(s.convert("340282366920938463463374607431768211456", s.decimal, s.hexadecimal), "100000000000000000000000000000000")
	math.randomseed(5)
	for _ = 1, 50 do
		local text = {}
		for i = 1, math.random(1, 80) do
			local at = math.random(if i == 1 then 2 else 1, #s.datastore)
			text[i] = string.sub(s.datastore, at, at)
		end
		local source = table.concat(text)
		eq(s.convert(s.convert(source, s.datastore, s.utf8), s.utf8, s.datastore), source)
	end
	eq(s.alphabet("hello"), "ehlo")
end)

-- Random nested codecs in small and in reused cursors
test("fuzz/nested-codecs", function()
	local reused = S.cursor(1)
	for seed = 1, 300 do
		math.randomseed(seed)
		local rnd = math.random
		local function make(depth: number): (any, any)
			local kind = rnd(1, if depth > 2 then 5 else 10)
			if kind == 1 then
				return S.u8(), rnd(0, 255)
			elseif kind == 2 then
				return S.i40(), rnd(-1000000, 1000000) * 1000
			elseif kind == 3 then
				return S.boolean(), rnd(1, 2) == 1
			elseif kind == 4 then
				return S.string(), string.rep(string.char(rnd(0, 255)), rnd(0, 30))
			elseif kind == 5 then
				return S.f64(), rnd()
			elseif kind <= 7 then
				local codec, value = make(depth + 1)
				local list, n = {}, rnd(0, 20)
				for i = 1, n do
					list[i] = value
				end
				return S.array(codec, ({ false, n, S.u16() })[rnd(1, 3)] or nil), list
			elseif kind == 8 then
				local codec, value = make(depth + 1)
				return S.opt(codec), if rnd(1, 2) == 1 then value else nil
			elseif kind == 9 then
				local codec, value = make(depth + 1)
				local list, n = {}, rnd(1, 20)
				for i = 1, n do
					list[i] = if rnd(1, 2) == 1 or i == n then value else nil
				end
				return S.array(S.opt(codec)), list
			end
			local schema, values = {}, {}
			for i = 1, rnd(1, 12) do
				schema[`f{i}`], values[`f{i}`] = make(depth + 1)
			end
			return S.record(schema), values
		end
		local codec, value = make(0)
		for _, cursor in { S.cursor(0), reused } do
			S.u8().ser(cursor, 42)
			codec.ser(cursor, value)
			local copy = codec.des(cursor)
			eq(S.u8().des(cursor), 42, `seed {seed}`)
			if type(value) == "table" then
				deepEq(copy, value, `seed {seed}`)
			else
				eq(copy, value, `seed {seed}`)
			end
		end
	end
end)

H.finish("test/tests.json")
