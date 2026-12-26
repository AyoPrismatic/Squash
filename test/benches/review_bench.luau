--!strict
--!optimize 2

-- A/B bench, medians: BASE=<directory with another init.luau> vs src. From the repo root:
-- `BASE=<dir> lune run test/benches/review_bench [case filter]` (NATIVE=1: native code). The datatypes are Lune's.

local process = require("@lune/process")
local H = require("../harness")
H.options.codegenEnabled = process.env.NATIVE ~= nil
local setup = require("../setup")
local base, now = setup(process.env.BASE or "src")(), setup("src")()
local g = H.globals

local function case(name: string, n: number, make: (any) -> any, value: any): H.BenchCase
	return {
		name = `{name} x{n}`,
		setup = function(S)
			local codec = make(S)
			local data = if type(value) == "function" then (value :: (any) -> any)(S) else value
			return { codec = codec, value = data, cursor = S.cursor(1024) }
		end,
		run = function(_, state)
			local ser, des, cursor, data = state.codec.ser, state.codec.des, state.cursor, state.value
			for _ = 1, n do
				ser(cursor, data)
				des(cursor)
			end
		end,
	}
end
local function list<T>(n: number, fn: (number) -> T): { T }
	local xs = {}
	for i = 1, n do
		xs[i] = fn(i)
	end
	return xs
end

H.bench(base, now, {
	case("u8", 100000, function(S)
		return S.u8()
	end, 200),
	case("signed i24", 100000, function(S)
		return S.i24()
	end, -123456),
	case("signed i56", 100000, function(S)
		return S.i56()
	end, -2 ^ 52 + 3),
	case("signed i64", 100000, function(S)
		return S.i64()
	end, -2 ^ 52 + 3),
	case("f64", 100000, function(S)
		return S.f64()
	end, 0.5),
	case("vlq small", 100000, function(S)
		return S.vlq()
	end, 90),
	case("vlq large", 50000, function(S)
		return S.vlq()
	end, 2 ^ 40 + 5),
	case("string of 12", 50000, function(S)
		return S.string()
	end, "Hello World!"),
	case("buffer of 12", 50000, function(S)
		return S.buffer()
	end, buffer.fromstring("Hello World!")),
	case("buffer of 128", 50000, function(S)
		return S.buffer()
	end, buffer.create(128)),
	case("vector3 f32", 50000, function(S)
		return S.vector3(S.f32())
	end, vector.create(1, 2, 3)),
	case("vector3 i24", 50000, function(S)
		return S.vector3(S.i24())
	end, vector.create(1, 2, 3)),
	case("vector3 u48", 30000, function(S)
		return S.vector3(S.u48())
	end, vector.create(1, 2, 3)),
	case("CFrame f32", 10000, function(S)
		return S.CFrame(S.f32())
	end, g.CFrame.new(1, 2, 3) * g.CFrame.Angles(0.3, 0.2, 0.1)),
	case("array of 1000 u16", 100, function(S)
		return S.array(S.u16())
	end, list(1000, function(i)
		return i
	end)),
	case("array of 1000 u40", 100, function(S)
		return S.array(S.u40())
	end, list(1000, function(i)
		return i
	end)),
	case("array of 1000 strings", 50, function(S)
		return S.array(S.string())
	end, list(1000, function(i)
		return `s{i}`
	end)),
	case("array of 60 booleans", 3000, function(S)
		return S.array(S.boolean())
	end, list(60, function(i)
		return i % 3 == 0
	end)),
	case("array of 1000 booleans or nil", 100, function(S)
		return S.array(S.opt(S.boolean()))
	end, list(1000, function(i)
		return if i % 2 == 0 then i % 4 == 0 else nil
	end)),
	case("array of 1000 u16 or nil", 100, function(S)
		return S.array(S.opt(S.u16()))
	end, list(1000, function(i)
		return if i % 2 == 0 then i else nil
	end)),
	case("record of 5 numbers", 20000, function(S)
		return S.record({ a = S.u8(), b = S.u16(), c = S.f32(), d = S.u8(), e = S.u32() })
	end, { a = 1, b = 2, c = 3, d = 4, e = 5 }),
	case("record with flags and optional fields", 10000, function(S)
		return S.record({
			a = S.u8(),
			b = S.boolean(),
			c = S.boolean(),
			d = S.opt(S.boolean()),
			e = S.opt(S.u8()),
			f = S.opt(S.string()),
		})
	end, { a = 1, b = true, c = false, e = 5 }),
	case("tuple of 3", 30000, function(S)
		local tuple = S.tuple(S.u8(), S.u8(), S.u8())
		return {
			ser = function(cursor)
				tuple.ser(cursor, 1, 2, 3)
			end,
			des = tuple.des,
		}
	end, 1),
	{
		name = "convert 512 decimal digits to base 256",
		setup = function()
			return string.rep("8675309", 73)
		end,
		run = function(S, text)
			S.string.convert(text, S.string.decimal, S.string.utf8)
		end,
	},
}, 9)
