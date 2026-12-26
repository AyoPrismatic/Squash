--!strict
--!optimize 2

-- The word-at-a-time VLQ against the byte-at-a-time one it replaced, which is kept below as the
-- reference: the same bytes (and none past them), buffer sizes, positions, values and errors, for
-- every length, edge values and arbitrary bytes, interpreted and native. From the repo root:
-- `lune run test/vlq_perf_spec` (optional arg: id filter). Timing: `BASE=<dir> lune run test/benches/review_bench vlq`.

local process = require("@lune/process")
local H = require("./harness")
local test, eq = H.test, H.eq
local fresh = require("./setup")(process.env.SRC or "src")

-- Reference: Squash's VLQ before the word version, on a raw cursor ------------------------------

local OFFSET_SIZE = 4

local function reserve(cursor: { buffer }, bytes: number)
	local buf = cursor[1]
	local pos = buffer.readu32(buf, 0)
	if buffer.len(buf) < pos + bytes then
		local len = buffer.len(buf)
		repeat
			len *= 2
		until len >= pos + bytes
		local newbuf = buffer.create(len)
		buffer.copy(newbuf, 0, buf, 0, pos)
		cursor[1] = newbuf
		buf = newbuf
	end
	return buf, pos
end

local function refpush(cursor, x)
	if x < 128 then
		local buf, pos = reserve(cursor, 1)
		buffer.writeu8(buf, pos, x % 128)
		buffer.writeu32(buf, 0, pos + 1)
		return
	end
	local count = 2
	if x >= 2 ^ 49 then
		count = 8
	elseif x >= 2 ^ 42 then
		count = 7
	elseif x >= 2 ^ 35 then
		count = 6
	elseif x >= 2 ^ 28 then
		count = 5
	elseif x >= 2 ^ 21 then
		count = 4
	elseif x >= 2 ^ 14 then
		count = 3
	end
	local buf, pos = reserve(cursor, count)
	buffer.writeu8(buf, pos, x % 128)
	for i = pos + 1, pos + count - 1 do
		x //= 128
		buffer.writeu8(buf, i, x % 128 + 128)
	end
	buffer.writeu32(buf, 0, pos + count)
end

local function refpop(cursor)
	local buf = cursor[1]
	local pos = buffer.readu32(buf, 0) - 1
	if pos < OFFSET_SIZE then
		error("Squash: the cursor has less data than the serdes reads", 0)
	end
	local digit = buffer.readu8(buf, pos)
	local x = digit % 128
	local last = pos - 7
	while digit >= 128 and pos > last do
		pos -= 1
		if pos < OFFSET_SIZE then
			error("Squash: the cursor has less data than the serdes reads", 0)
		end
		digit = buffer.readu8(buf, pos)
		x = x * 128 + digit % 128
	end
	buffer.writeu32(buf, 0, pos)
	return x
end

-- Cases ----------------------------------------------------------------------------------------

local values = { 0, -0, 1, 90, 127, 127.75, -1, -1.5, -127, -128, -2 ^ 60, -math.huge, math.huge, 0 / 0 }
for k = 1, 9 do
	local edge = 2 ^ (7 * k)
	table.insert(values, edge - edge * 2 ^ -53) -- closest representable number below the boundary
	for _, value in { edge - 1, edge - 0.5, edge, edge + 0.25, edge + 1, edge * 1.5, edge * 127 / 128 } do
		table.insert(values, value)
	end
end
for _, value in { 2 ^ 40 + 5, 2 ^ 52 + 3, 2 ^ 53 - 1, 2 ^ 53, 2 ^ 53 + 2, 2 ^ 55 + 7 * 2 ^ 3, 2 ^ 56 - 8, 2 ^ 60 + 2 ^ 9, 2 ^ 63, 2 ^ 64, 1e300, 2 ^ 1023, 2 ^ 14 - 2 ^ -30 } do
	table.insert(values, value)
end
math.randomseed(7)
for count = 2, 8 do
	for _ = 1, 40 do
		local low, high = 2 ^ (7 * (count - 1)), 2 ^ math.min(7 * count, 53)
		local value = low + math.floor(math.random() * (high - low))
		table.insert(values, value)
		table.insert(values, value + math.random())
	end
end

local function same(a, b)
	return a == b or (a ~= a and b ~= b)
end

local function show(value)
	return string.format("%.17g", value)
end

local function hex(bytes)
	return (string.gsub(bytes, ".", function(c)
		return string.format("%02x", string.byte(c))
	end))
end

-- A cursor with `free` bytes left after one u8, the rest of the buffer set to 0xAA so stray writes show
local function filled(S, free)
	local cursor = S.cursor(1 + free)
	S.u8().ser(cursor, 42)
	local buf = cursor[1]
	buffer.fill(buf, 5, 0xAA, buffer.len(buf) - 5)
	return cursor
end

local function suite(label, S)
	local codec = S.vlq()

	test(`vlq-perf/{label}/same-bytes-and-cursor`, function()
		for _, value in values do
			for free = 0, 9 do
				local now, ref = filled(S, free), filled(S, free)
				codec.ser(now, value)
				refpush(ref, value)
				local where = `{show(value)} with {free} free`
				eq(buffer.len(now[1]), buffer.len(ref[1]), `buffer size for {where}`)
				eq(hex(buffer.tostring(now[1])), hex(buffer.tostring(ref[1])), `bytes for {where}`)
				-- and both read back the same (inf and NaN wrote zeros: those read as one digit)
				eq(codec.des(now), refpop(ref), `value for {where}`)
				eq(S.getpos(now[1]), S.getpos(ref[1]), `position for {where}`)
			end
		end
	end)

	test(`vlq-perf/{label}/round-trips`, function()
		for _, value in values do
			if value >= 0 and value < 2 ^ 53 then
				local cursor = S.cursor(0)
				S.u8().ser(cursor, 7)
				codec.ser(cursor, value)
				S.u8().ser(cursor, 9)
				eq(S.u8().des(cursor), 9)
				eq(codec.des(cursor), value // 1, show(value))
				eq(S.u8().des(cursor), 7)
			end
		end
	end)

	-- Any bytes: every place the number can end (high bits), short data, and what lies below it
	test(`vlq-perf/{label}/same-reads`, function()
		local function check(bytes: string, prefix: string)
			local now = S.frombuffer(buffer.fromstring(prefix .. bytes))
			local ref = S.frombuffer(buffer.fromstring(prefix .. bytes))
			local okNow, gotNow = pcall(codec.des, now)
			local okRef, gotRef = pcall(refpop, ref)
			local where = `{hex(bytes)} after {#prefix} bytes`
			eq(okNow, okRef, `error for {where}`)
			eq(if okNow then same(gotNow, gotRef) else gotNow == gotRef, true, `{tostring(gotNow)} for {where}`)
			eq(S.getpos(now[1]), S.getpos(ref[1]), `position for {where}`)
		end
		local digits = { 0, 1, 2, 63, 64, 126, 127 }
		for length = 0, 10 do
			for mask = 0, 2 ^ length - 1 do
				local bytes = {}
				for i = 1, length do
					local high = mask // 2 ^ (i - 1) % 2 == 1
					bytes[i] = string.char(digits[math.random(1, #digits)] + if high then 128 else 0)
				end
				local text = table.concat(bytes)
				check(text, "")
				check(text, "\200\1")
				check(text, string.rep("\128", 7))
			end
		end
		for _ = 1, 5000 do
			local bytes = {}
			for i = 1, math.random(0, 12) do
				bytes[i] = string.char(math.random(0, 255))
			end
			check(table.concat(bytes), string.rep("\255", math.random(0, 3)))
		end
	end)
end

suite("interpreted", fresh())
H.options.codegenEnabled = true
suite("native", fresh())
H.options.codegenEnabled = false

H.finish()
