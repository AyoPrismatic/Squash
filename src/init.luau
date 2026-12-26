--!strict
--!optimize 2
--!native

export type Cursor = { buffer }

local OFFSET_SIZE = 4

local function getbuf(cursor: Cursor): buffer
	return cursor[1]
end

local function setbuf(cursor: Cursor, to: buffer): ()
	cursor[1] = to
end

local function getpos(buf: buffer): number
	return buffer.readu32(buf, 0)
end

local function setpos(buf: buffer, to: number): ()
	buffer.writeu32(buf, 0, to)
end

local function newcursor(size: number?, pos: number?): Cursor
	local buf = buffer.create((size or 8) + OFFSET_SIZE)
	buffer.writeu32(buf, 0, (pos or 0) + OFFSET_SIZE)
	return { buf }
end

local function frombuffer(buf: buffer, pos: number?): Cursor
	local newlen = buffer.len(buf)
	local newbuf = buffer.create(newlen + OFFSET_SIZE)
	local pos = (pos or newlen) + OFFSET_SIZE
	buffer.writeu32(newbuf, 0, pos)
	buffer.copy(newbuf, OFFSET_SIZE, buf, 0, newlen)
	return { newbuf }
end

local function tobuffer(cursor: Cursor): buffer
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	local newbuf = buffer.create(pos - OFFSET_SIZE)
	buffer.copy(newbuf, 0, buf, OFFSET_SIZE, pos - OFFSET_SIZE)
	return newbuf
end

local function grow(cursor: Cursor, buf: buffer, pos: number, targetlen: number): buffer
	local len = buffer.len(buf)
	repeat
		len *= 2
	until len >= targetlen
	local newbuf = buffer.create(len)
	buffer.copy(newbuf, 0, buf, 0, pos)
	setbuf(cursor, newbuf)
	return newbuf
end

local function tryrealloc(cursor: Cursor, bytes: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	if buffer.len(buf) < pos + bytes then
		grow(cursor, buf, pos, pos + bytes)
	end
end

-- tryrealloc, and returns where to write. setpos() afterwards
local function reserve(cursor: Cursor, bytes: number): (buffer, number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	if buffer.len(buf) < pos + bytes then
		buf = grow(cursor, buf, pos, pos + bytes)
	end
	return buf, pos
end

-- Reading below this would return the position itself
local function underflow(): never
	error('Squash: the cursor has less data than the serdes reads', 0)
end

local function pushu1(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 1)
	buffer.writeu8(buf, pos, x)
end

local function popu1(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 1
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readu8(buf, pos)
end

local function pushu2(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 2)
	buffer.writeu16(buf, pos, x)
end

local function popu2(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 2
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readu16(buf, pos)
end

local function pushu3(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 3)
	buffer.writeu8(buf, pos, x)
	buffer.writeu16(buf, pos + 1, x // 256)
end

local function popu3(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 3
	if pos < OFFSET_SIZE then
		underflow()
	end
	local x1 = buffer.readu8(buf, pos)
	local x2 = buffer.readu16(buf, pos + 1)
	setpos(buf, pos)
	return x1 + x2 * 256
end

local function pushu4(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 4)
	buffer.writeu32(buf, pos, x)
end

local function popu4(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 4
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readu32(buf, pos)
end

local function pushu5(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 5)
	buffer.writeu8(buf, pos, x)
	buffer.writeu32(buf, pos + 1, x // 256)
end

local function popu5(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 5
	if pos < OFFSET_SIZE then
		underflow()
	end
	local x1 = buffer.readu8(buf, pos)
	local x2 = buffer.readu32(buf, pos + 1)
	setpos(buf, pos)
	return x1 + x2 * 256
end

local function pushu6(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 6)
	buffer.writeu16(buf, pos, x)
	buffer.writeu32(buf, pos + 2, x // (256 ^ 2))
end

local function popu6(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 6
	if pos < OFFSET_SIZE then
		underflow()
	end
	local x1 = buffer.readu16(buf, pos)
	local x2 = buffer.readu32(buf, pos + 2)
	setpos(buf, pos)
	return x1 + x2 * (256 ^ 2)
end

local function pushu7(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 7)
	buffer.writeu8(buf, pos, x)
	buffer.writeu16(buf, pos + 1, x // 256)
	buffer.writeu32(buf, pos + 3, x // (256 ^ 3))
end

local function popu7(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 7
	if pos < OFFSET_SIZE then
		underflow()
	end
	local x1 = buffer.readu8(buf, pos)
	local x2 = buffer.readu16(buf, pos + 1)
	local x3 = buffer.readu32(buf, pos + 3)
	setpos(buf, pos)
	return x1 + x2 * 256 + x3 * (256 ^ 3)
end

local function pushu8(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 8)
	buffer.writeu32(buf, pos, x % (256 ^ 4)) -- doesn't fit into a signed 64-bit integer from 2 ^ 63 on
	buffer.writeu32(buf, pos + 4, x // (256 ^ 4))
end

local function popu8(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 8
	if pos < OFFSET_SIZE then
		underflow()
	end
	local x1 = buffer.readu32(buf, pos)
	local x2 = buffer.readu32(buf, pos + 4)
	setpos(buf, pos)
	return x1 + x2 * (256 ^ 4)
end

local function pushi1(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 1)
	buffer.writei8(buf, pos, x)
end

local function popi1(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 1
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readi8(buf, pos)
end

local function pushi2(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 2)
	buffer.writei16(buf, pos, x)
end

local function popi2(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 2
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readi16(buf, pos)
end

local function pushi3(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 3)
	buffer.writeu8(buf, pos, x % 256)
	buffer.writeu16(buf, pos + 1, x // 256)
end

local function popi3(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 3
	if pos < OFFSET_SIZE then
		underflow()
	end
	local x1 = buffer.readu8(buf, pos)
	local x2 = buffer.readi16(buf, pos + 1)
	setpos(buf, pos)
	return x1 + x2 * 256
end

local function pushi4(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 4)
	buffer.writei32(buf, pos, x)
end

local function popi4(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 4
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readi32(buf, pos)
end

local function pushi5(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 5)
	buffer.writeu8(buf, pos, x)
	buffer.writeu32(buf, pos + 1, x // 256)
end

local function popi5(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 5
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readu8(buf, pos) + buffer.readi32(buf, pos + 1) * 256
end

local function pushi6(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 6)
	buffer.writeu16(buf, pos, x)
	buffer.writeu32(buf, pos + 2, x // (256 ^ 2))
end

local function popi6(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 6
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readu16(buf, pos) + buffer.readi32(buf, pos + 2) * 256 ^ 2
end

local function pushi7(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 7)
	buffer.writeu8(buf, pos, x)
	buffer.writeu16(buf, pos + 1, x // 256)
	buffer.writeu32(buf, pos + 3, x // (256 ^ 3))
end

local function popi7(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 7
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	-- Read the signed high word before rounding the sum, as in the array codecs.
	return buffer.readu8(buf, pos) + buffer.readu16(buf, pos + 1) * 256 + buffer.readi32(buf, pos + 3) * 256 ^ 3
end

local function pushi8(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 8)
	-- Wrap before the signed conversion. Keep a negative remainder for negative
	-- inputs so writeu32 truncates fractions toward zero as it did before.
	buffer.writeu32(buf, pos, if x < 0 then x % -(2 ^ 32) else x % 2 ^ 32)
	buffer.writeu32(buf, pos + 4, x // (256 ^ 4))
end

local function popi8(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 8
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readu32(buf, pos) + buffer.readi32(buf, pos + 4) * 256 ^ 4
end

local function pushf4(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 4)
	buffer.writef32(buf, pos, x)
end

local function popf4(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 4
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readf32(buf, pos)
end

local function pushf8(cursor: Cursor, x: number)
	local buf = getbuf(cursor)
	local pos = getpos(buf)
	setpos(buf, pos + 8)
	buffer.writef64(buf, pos, x)
end

local function popf8(cursor: Cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 8
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readf64(buf, pos)
end

local function pushbool(
	cursor: Cursor,
	a: boolean,
	b: boolean?,
	c: boolean?,
	d: boolean?,
	e: boolean?,
	f: boolean?,
	g: boolean?,
	h: boolean?
)
	local y = if a then 1 else 0
	if b then
		y += 2
	end
	if c then
		y += 4
	end
	if d then
		y += 8
	end
	if e then
		y += 16
	end
	if f then
		y += 32
	end
	if g then
		y += 64
	end
	if h then
		y += 128
	end
	pushu1(cursor, y)
end

local function popbool(cursor: Cursor): (boolean, boolean, boolean, boolean, boolean, boolean, boolean, boolean)
	local x = popu1(cursor)
	return x % 2 >= 1, x % 4 >= 2, x % 8 >= 4, x % 16 >= 8, x % 32 >= 16, x % 64 >= 32, x % 128 >= 64, x % 256 >= 128
end

-- VLQ digits go in whole words: a buffer call costs several arithmetic ops in the interpreter.
-- spread puts the base-128 digits of r (2: r < 2^14, 4: r < 2^28) one in each byte of a little-endian
-- word. pack undoes it.
local function spread2(r: number): number
	return r + r // 2 ^ 7 * 2 ^ 7
end

local function spread4(r: number): number
	return r + r // 2 ^ 7 * 2 ^ 7 + r // 2 ^ 14 * 2 ^ 15 + r // 2 ^ 21 * 2 ^ 23
end

local function packVLQ2(w: number): number
	return w - w // 2 ^ 8 * 2 ^ 7
end

local function packVLQ4(w: number): number
	return w - w // 2 ^ 8 * 2 ^ 7 - w // 2 ^ 16 * 2 ^ 14 - w // 2 ^ 24 * 2 ^ 21
end

-- the lowest digit first, all others have the high bit; 8 digits at most
local function pushvlqrealloc(cursor: Cursor, x: number)
	if x < 128 then
		local buf, pos = reserve(cursor, 1)
		buffer.writeu8(buf, pos, if x < 0 then x % 128 else x)
		setpos(buf, pos + 1)
		return
	elseif x ~= x or x == math.huge then -- preserve writeu8 conversion for NaN and infinity
		local count = if x == x then 8 else 2
		local buf, pos = reserve(cursor, count)
		buffer.writeu8(buf, pos, x % 128)
		for i = pos + 1, pos + count - 1 do
			x //= 128
			buffer.writeu8(buf, i, x % 128 + 128)
		end
		setpos(buf, pos + count)
		return
	end

	-- Truncate before adding high bits, or a fraction just below an integer can round up.
	x = math.floor(x)
	if x < 2 ^ 14 then
		local buf, pos = reserve(cursor, 2)
		buffer.writeu16(buf, pos, spread2(x) + 0x8000)
		setpos(buf, pos + 2)
		return
	elseif x < 2 ^ 21 then
		local buf, pos = reserve(cursor, 3)
		buffer.writeu16(buf, pos, spread2(x % 2 ^ 14) + 0x8000)
		buffer.writeu8(buf, pos + 2, x // 2 ^ 14 % 128 + 128)
		setpos(buf, pos + 3)
		return
	end

	local low = spread4(x % 2 ^ 28) + 0x80808000
	if x < 2 ^ 28 then
		local buf, pos = reserve(cursor, 4)
		buffer.writeu32(buf, pos, low)
		setpos(buf, pos + 4)
	elseif x < 2 ^ 35 then
		local buf, pos = reserve(cursor, 5)
		buffer.writeu32(buf, pos, low)
		buffer.writeu8(buf, pos + 4, x // 2 ^ 28 % 128 + 128)
		setpos(buf, pos + 5)
	elseif x < 2 ^ 42 then
		local buf, pos = reserve(cursor, 6)
		buffer.writeu32(buf, pos, low)
		buffer.writeu16(buf, pos + 4, spread2(x // 2 ^ 28 % 2 ^ 14) + 0x8080)
		setpos(buf, pos + 6)
	elseif x < 2 ^ 49 then
		local buf, pos = reserve(cursor, 7)
		buffer.writeu32(buf, pos, low)
		buffer.writeu16(buf, pos + 4, spread2(x // 2 ^ 28 % 2 ^ 14) + 0x8080)
		buffer.writeu8(buf, pos + 6, x // 2 ^ 42 % 128 + 128)
		setpos(buf, pos + 7)
	else
		local buf, pos = reserve(cursor, 8)
		buffer.writeu32(buf, pos, low)
		buffer.writeu32(buf, pos + 4, spread4(x // 2 ^ 28 % 2 ^ 28) + 0x80808080)
		setpos(buf, pos + 8)
	end
end

local function popvlq(cursor: Cursor): number
	local buf = getbuf(cursor)
	local pos = getpos(buf) - 1
	if pos < OFFSET_SIZE then
		underflow()
	end

	local digit = buffer.readu8(buf, pos)
	if digit < 128 then
		setpos(buf, pos)
		return digit
	end
	-- The 4 bytes that end at pos, the top digit last. pos - 3 >= 1, and bytes below OFFSET_SIZE only
	-- decide where the number ends, which then underflows.
	local word = buffer.readu32(buf, pos - 3)
	local x
	if word % 2 ^ 24 < 2 ^ 23 then
		pos -= 1
		x = packVLQ2(word // 2 ^ 16 - 0x8000)
	elseif word % 2 ^ 16 < 2 ^ 15 then
		pos -= 2
		x = packVLQ4(word // 2 ^ 8 - 0x808000)
	elseif word % 2 ^ 8 < 2 ^ 7 then
		pos -= 3
		x = packVLQ4(word - 0x80808000)
	else
		pos -= 4
		if pos < OFFSET_SIZE then
			underflow()
		end
		-- 28 bits each, so the sum rounds once past 2^53, as digit by digit did
		x = packVLQ4(word - 0x80808080)
		word = buffer.readu32(buf, pos - 3)
		if word < 2 ^ 31 then
			x = x * 2 ^ 7 + word // 2 ^ 24
		elseif word % 2 ^ 24 < 2 ^ 23 then
			pos -= 1
			x = x * 2 ^ 14 + packVLQ2(word // 2 ^ 16 - 0x8000)
		elseif word % 2 ^ 16 < 2 ^ 15 then
			pos -= 2
			x = x * 2 ^ 21 + packVLQ4(word // 2 ^ 8 - 0x808000)
		else
			-- the 8th digit ends the number, with or without its high bit
			pos -= 3
			x = x * 2 ^ 28 + packVLQ4(word - 0x80808000 - word % 256 + word % 128)
		end
	end
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return x
end

local function pushstr(cursor: Cursor, x: string, length: number?)
	local len = length or #x
	local buf, pos = reserve(cursor, len)
	if not length then
		buffer.writestring(buf, pos, x, len)
		local tail = pos + len
		-- Preserve two-step growth when only the payload fits.
		if len < 128 and tail < buffer.len(buf) then
			buffer.writeu8(buf, tail, len)
			setpos(buf, tail + 1)
		else
			setpos(buf, tail)
			pushvlqrealloc(cursor, len)
		end
		return
	end
	local count = math.min(#x, len)
	buffer.writestring(buf, pos, x, count)
	if count < len then
		buffer.fill(buf, pos + count, 0, len - count)
	end
	setpos(buf, pos + len)
end

local function popstr(cursor: Cursor, length: number?)
	local len = length or popvlq(cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - len
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)
	return buffer.readstring(buf, pos, len)
end

local function pushbuf(cursor: Cursor, x: buffer, length: number?)
	local len = length or buffer.len(x)
	local buf, pos = reserve(cursor, len)
	buffer.copy(buf, pos, x, 0, len)
	-- As in pushstr, use a spare byte for short lengths without changing cursor growth.
	local tail = pos + len
	if not length and len < 128 and tail < buffer.len(buf) then
		buffer.writeu8(buf, tail, len)
		setpos(buf, tail + 1)
	else
		setpos(buf, tail)
		if not length then
			pushvlqrealloc(cursor, len)
		end
	end
end

local function popbuf(cursor: Cursor, length: number?)
	local len = length or popvlq(cursor)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - len
	if pos < OFFSET_SIZE then
		underflow()
	end
	setpos(buf, pos)

	local new = buffer.create(len)
	buffer.copy(new, 0, buf, pos, len)
	return new
end

local function printcursor(cursor: Cursor): ()
	local buf = getbuf(cursor)
	local pos = getpos(buf) - OFFSET_SIZE

	local bytes = table.create(buffer.len(buf) - OFFSET_SIZE) :: { number }
	for i = OFFSET_SIZE, buffer.len(buf) - 1 do
		bytes[i - OFFSET_SIZE + 1] = buffer.readu8(buf, i)
	end
	local offset = 7
	for i = 1, pos do
		local byte = bytes[i]
		local digits = if byte == 0 then 1 else math.ceil(math.log10(1 + byte))
		offset += digits + 1
	end

	local lastByte = bytes[pos + 1]
	if lastByte then
		local lastDigits = if lastByte == 0 then 1 else math.ceil(math.log10(1 + lastByte))
		offset += lastDigits // 2
	end

	if #bytes == 0 or pos == buffer.len(buf) - OFFSET_SIZE then
		table.insert(bytes, ' ' :: any)
	end

	print(`Pos: {pos} / {buffer.len(buf) - OFFSET_SIZE}\nBuf: \{ {table.concat(bytes, ' ')} \}\n{string.rep(' ', offset)}^`)
end

local Squash = {}

Squash.print = printcursor
Squash.cursor = newcursor
Squash.frombuffer = frombuffer
Squash.tobuffer = tobuffer
Squash.tryrealloc = tryrealloc
Squash.setpos = setpos
Squash.getpos = getpos
Squash.setbuf = setbuf
Squash.getbuf = getbuf

-- A codec that nobody holds anymore is made again
local function newcache(): { [any]: any }
	return setmetatable({}, { __mode = 'v' }) :: any
end

export type SerDes<T...> = {
	ser: (cursor: Cursor, T...) -> (),
	des: (cursor: Cursor) -> T...,
}

function Squash.T<T>(x: SerDes<T>): T
	return x :: any
end

local booleanCache = {
	ser = function(cursor: Cursor, a, b, c, d, e, f, g, h)
		tryrealloc(cursor, 1)
		pushbool(cursor, a, b, c, d, e, f, g, h)
	end,
	des = popbool,
}
function Squash.boolean()
	return booleanCache
end

do
	local u8 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 1)
			pushu1(cursor, x)
		end,
		des = popu1,
	}
	function Squash.u8()
		return u8
	end

	local u16 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 2)
			pushu2(cursor, x)
		end,
		des = popu2,
	}
	function Squash.u16()
		return u16
	end

	local u24 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 3)
			pushu3(cursor, x)
		end,
		des = popu3,
	}
	function Squash.u24()
		return u24
	end

	local u32 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 4)
			pushu4(cursor, x)
		end,
		des = popu4,
	}
	function Squash.u32()
		return u32
	end

	local u40 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 5)
			pushu5(cursor, x)
		end,
		des = popu5,
	}
	function Squash.u40()
		return u40
	end

	local u48 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 6)
			pushu6(cursor, x)
		end,
		des = popu6,
	}
	function Squash.u48()
		return u48
	end

	local u56 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 7)
			pushu7(cursor, x)
		end,
		des = popu7,
	}
	function Squash.u56()
		return u56
	end

	local u64 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 8)
			pushu8(cursor, x)
		end,
		des = popu8,
	}
	function Squash.u64()
		return u64
	end
end

do
	local i8 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 1)
			pushi1(cursor, x)
		end,
		des = popi1,
	}
	function Squash.i8()
		return i8
	end

	local i16 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 2)
			pushi2(cursor, x)
		end,
		des = popi2,
	}
	function Squash.i16()
		return i16
	end

	local i24 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 3)
			pushi3(cursor, x)
		end,
		des = popi3,
	}
	function Squash.i24()
		return i24
	end

	local i32 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 4)
			pushi4(cursor, x)
		end,
		des = popi4,
	}
	function Squash.i32()
		return i32
	end

	local i40 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 5)
			pushi5(cursor, x)
		end,
		des = popi5,
	}
	function Squash.i40()
		return i40
	end

	local i48 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 6)
			pushi6(cursor, x)
		end,
		des = popi6,
	}
	function Squash.i48()
		return i48
	end

	local i56 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 7)
			pushi7(cursor, x)
		end,
		des = popi7,
	}
	function Squash.i56()
		return i56
	end

	local i64 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 8)
			pushi8(cursor, x)
		end,
		des = popi8,
	}
	function Squash.i64()
		return i64
	end
end

do
	local f32 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 4)
			pushf4(cursor, x)
		end,
		des = popf4,
	}
	function Squash.f32()
		return f32
	end

	local f64 = {
		ser = function(cursor, x)
			tryrealloc(cursor, 8)
			pushf8(cursor, x)
		end,
		des = popf8,
	}
	function Squash.f64()
		return f64
	end
end

type Write = (buf: buffer, pos: number, x: number) -> ()
type Read = (buf: buffer, pos: number) -> number
-- how to read and write the numbers of Squash without a cursor
local numbers: { [SerDes<number>]: { size: number, write: Write, read: Read } } = {}
do
	local function add(serdes: SerDes<number>, size: number, write: Write, read: Read)
		numbers[serdes] = { size = size, write = write, read = read }
	end

	add(Squash.u8(), 1, function(buf, pos, x)
		buffer.writeu8(buf, pos, x)
	end, function(buf, pos)
		return buffer.readu8(buf, pos)
	end)
	add(Squash.u16(), 2, function(buf, pos, x)
		buffer.writeu16(buf, pos, x)
	end, function(buf, pos)
		return buffer.readu16(buf, pos)
	end)
	add(Squash.u24(), 3, function(buf, pos, x)
		buffer.writeu8(buf, pos, x)
		buffer.writeu16(buf, pos + 1, x // 256)
	end, function(buf, pos)
		return buffer.readu8(buf, pos) + buffer.readu16(buf, pos + 1) * 256
	end)
	add(Squash.u32(), 4, function(buf, pos, x)
		buffer.writeu32(buf, pos, x)
	end, function(buf, pos)
		return buffer.readu32(buf, pos)
	end)
	add(Squash.i8(), 1, function(buf, pos, x)
		buffer.writei8(buf, pos, x)
	end, function(buf, pos)
		return buffer.readi8(buf, pos)
	end)
	add(Squash.i16(), 2, function(buf, pos, x)
		buffer.writei16(buf, pos, x)
	end, function(buf, pos)
		return buffer.readi16(buf, pos)
	end)
	add(Squash.i24(), 3, function(buf, pos, x)
		buffer.writeu8(buf, pos, x % 256)
		buffer.writeu16(buf, pos + 1, x // 256)
	end, function(buf, pos)
		return buffer.readu8(buf, pos) + buffer.readi16(buf, pos + 1) * 256
	end)
	add(Squash.i32(), 4, function(buf, pos, x)
		buffer.writei32(buf, pos, x)
	end, function(buf, pos)
		return buffer.readi32(buf, pos)
	end)
	add(Squash.f32(), 4, function(buf, pos, x)
		buffer.writef32(buf, pos, x)
	end, function(buf, pos)
		return buffer.readf32(buf, pos)
	end)
	add(Squash.f64(), 8, function(buf, pos, x)
		buffer.writef64(buf, pos, x)
	end, function(buf, pos)
		return buffer.readf64(buf, pos)
	end)

	local function writeu5(buf: buffer, pos: number, x: number)
		buffer.writeu8(buf, pos, x % 256)
		buffer.writeu32(buf, pos + 1, x // 256)
	end
	add(Squash.u40(), 5, writeu5, function(buf, pos)
		return buffer.readu8(buf, pos) + buffer.readu32(buf, pos + 1) * 256
	end)
	add(Squash.i40(), 5, writeu5, function(buf, pos)
		return buffer.readu8(buf, pos) + buffer.readi32(buf, pos + 1) * 256
	end)

	local function writeu6(buf: buffer, pos: number, x: number)
		buffer.writeu16(buf, pos, x % 256 ^ 2)
		buffer.writeu32(buf, pos + 2, x // 256 ^ 2)
	end
	add(Squash.u48(), 6, writeu6, function(buf, pos)
		return buffer.readu16(buf, pos) + buffer.readu32(buf, pos + 2) * 256 ^ 2
	end)
	add(Squash.i48(), 6, writeu6, function(buf, pos)
		return buffer.readu16(buf, pos) + buffer.readi32(buf, pos + 2) * 256 ^ 2
	end)

	local function writeu7(buf: buffer, pos: number, x: number)
		buffer.writeu8(buf, pos, x % 256)
		buffer.writeu16(buf, pos + 1, x // 256 % 256 ^ 2)
		buffer.writeu32(buf, pos + 3, x // 256 ^ 3)
	end
	add(Squash.u56(), 7, writeu7, function(buf, pos)
		return buffer.readu8(buf, pos) + buffer.readu16(buf, pos + 1) * 256 + buffer.readu32(buf, pos + 3) * 256 ^ 3
	end)
	add(Squash.i56(), 7, writeu7, function(buf, pos)
		return buffer.readu8(buf, pos) + buffer.readu16(buf, pos + 1) * 256 + buffer.readi32(buf, pos + 3) * 256 ^ 3
	end)

	local function writeu8(buf: buffer, pos: number, x: number)
		buffer.writeu32(buf, pos, x % 256 ^ 4)
		buffer.writeu32(buf, pos + 4, x // 256 ^ 4)
	end
	add(Squash.u64(), 8, writeu8, function(buf, pos)
		return buffer.readu32(buf, pos) + buffer.readu32(buf, pos + 4) * 256 ^ 4
	end)
	add(Squash.i64(), 8, writeu8, function(buf, pos)
		return buffer.readu32(buf, pos) + buffer.readi32(buf, pos + 4) * 256 ^ 4
	end)
end

-- Two or three numbers, written in reverse. Returns nil if it isn't a number of Squash
local function pack2(serdes: SerDes<number>): (((cursor: Cursor, a: number, b: number) -> ())?, ((cursor: Cursor) -> (number, number))?)
	local number = numbers[serdes]
	if not number then
		return nil, nil
	end

	local size, write, read = number.size, number.write, number.read
	return function(cursor, a, b)
		local buf, pos = reserve(cursor, size * 2)
		write(buf, pos, b)
		write(buf, pos + size, a)
		setpos(buf, pos + size * 2)
	end, function(cursor)
		local buf = getbuf(cursor)
		local pos = getpos(buf) - size * 2
		if pos < OFFSET_SIZE then
			underflow()
		end
		setpos(buf, pos)
		return read(buf, pos + size), read(buf, pos)
	end
end

local function pack3(serdes: SerDes<number>): (((cursor: Cursor, a: number, b: number, c: number) -> ())?, ((cursor: Cursor) -> (number, number, number))?)
	local number = numbers[serdes]
	if not number then
		return nil, nil
	end

	if serdes == Squash.f32() then -- the most common one, without calls
		return function(cursor, a, b, c)
			local buf, pos = reserve(cursor, 12)
			buffer.writef32(buf, pos, c)
			buffer.writef32(buf, pos + 4, b)
			buffer.writef32(buf, pos + 8, a)
			setpos(buf, pos + 12)
		end, function(cursor)
			local buf = getbuf(cursor)
			local pos = getpos(buf) - 12
			if pos < OFFSET_SIZE then
				underflow()
			end
			setpos(buf, pos)
			return buffer.readf32(buf, pos + 8), buffer.readf32(buf, pos + 4), buffer.readf32(buf, pos)
		end
	end

	local size, write, read = number.size, number.write, number.read
	return function(cursor, a, b, c)
		local buf, pos = reserve(cursor, size * 3)
		write(buf, pos, c)
		write(buf, pos + size, b)
		write(buf, pos + size * 2, a)
		setpos(buf, pos + size * 3)
	end, function(cursor)
		local buf = getbuf(cursor)
		local pos = getpos(buf) - size * 3
		if pos < OFFSET_SIZE then
			underflow()
		end
		setpos(buf, pos)
		return read(buf, pos + size * 2), read(buf, pos + size), read(buf, pos)
	end
end

do
	local vector2Cache = newcache()
	function Squash.vector2(serdes: SerDes<number>): SerDes<vector>
		if vector2Cache[serdes] then
			return vector2Cache[serdes]
		end

		local push, pop = serdes.ser, serdes.des
		local packed, unpacked = pack2(serdes)
		local vec: SerDes<vector> = {} :: any
		if packed and unpacked then
			function vec.ser(cursor, vector2)
				packed(cursor, vector2.x, vector2.y)
			end

			function vec.des(cursor)
				return vector.create(unpacked(cursor))
			end
		else
			function vec.ser(cursor, vector2)
				push(cursor, vector2.y)
				push(cursor, vector2.x)
			end

			function vec.des(cursor)
				return vector.create(pop(cursor), pop(cursor))
			end
		end

		vector2Cache[serdes] = vec
		return vec
	end
end

do
	local vector3Cache = newcache()
	function Squash.vector3(serdes: SerDes<number>): SerDes<vector>
		if vector3Cache[serdes] then
			return vector3Cache[serdes]
		end

		local push, pop = serdes.ser, serdes.des
		local packed, unpacked = pack3(serdes)
		local vec: SerDes<vector> = {} :: any
		if packed and unpacked then
			function vec.ser(cursor, vector3)
				packed(cursor, vector3.x, vector3.y, vector3.z)
			end

			function vec.des(cursor)
				return vector.create(unpacked(cursor))
			end
		else
			function vec.ser(cursor, vector3)
				push(cursor, vector3.z)
				push(cursor, vector3.y)
				push(cursor, vector3.x)
			end

			function vec.des(cursor)
				return vector.create(pop(cursor), pop(cursor), pop(cursor))
			end
		end

		vector3Cache[serdes] = vec
		return vec
	end
end

do
	-- The default vector type has three components. Some Luau builds expose a fourth.
	type Vector4 = vector & { w: number }
	local create4 = vector.create :: typeof(vector.create) & ((number, number, number, number) -> vector)
	local vector4Cache = newcache()
	function Squash.vector4(serdes: SerDes<number>): SerDes<vector>
		if vector4Cache[serdes] then
			return vector4Cache[serdes]
		end

		local push, pop = serdes.ser, serdes.des
		local vec: SerDes<vector> = {} :: any
		function vec.ser(cursor, vector4)
			push(cursor, (vector4 :: Vector4).w)
			push(cursor, vector4.z)
			push(cursor, vector4.y)
			push(cursor, vector4.x)
		end

		function vec.des(cursor)
			return create4(pop(cursor), pop(cursor), pop(cursor), pop(cursor))
		end

		vector4Cache[serdes] = vec
		return vec
	end

	local is4wide = pcall(function()
		return (vector.zero :: Vector4).w
	end)
	Squash.vector = if is4wide then Squash.vector4 else Squash.vector3
end

do
	local rangeCache = newcache()
	-- Encodes an integer in the interval [min, max] using uints with as few bytes as possible
	function Squash.range(min: number, max: number): SerDes<number>
		local hash = `{min}_{max}`
		local cached = rangeCache[hash]
		if cached then
			return cached
		end
		assert(min == min // 1 and max == max // 1 and min < max, 'min and max must be integers, and min < max')

		local push: (Cursor, number) -> (), pop: (Cursor) -> number, bytes: number
		local difference = max - min
		if difference < 256 ^ 1 then
			push, pop, bytes = pushu1, popu1, 1
		elseif difference < 256 ^ 2 then
			push, pop, bytes = pushu2, popu2, 2
		elseif difference < 256 ^ 3 then
			push, pop, bytes = pushu3, popu3, 3
		elseif difference < 256 ^ 4 then
			push, pop, bytes = pushu4, popu4, 4
		elseif difference < 256 ^ 5 then
			push, pop, bytes = pushu5, popu5, 5
		elseif difference < 256 ^ 6 then
			push, pop, bytes = pushu6, popu6, 6
		elseif difference < 256 ^ 7 then
			push, pop, bytes = pushu7, popu7, 7
		else
			push, pop, bytes = pushu8, popu8, 8
		end

		local range: SerDes<number> = {
			ser = function(cursor, x)
				tryrealloc(cursor, bytes)
				push(cursor, x - min)
			end,
			des = function(cursor)
				return pop(cursor) + min
			end,
		}
		if difference >= 2 ^ 53 then
			-- x - min can't be exact, the halves are. the same bytes
			local minhi, minlo = min // 2 ^ 32, min % 2 ^ 32
			range.ser = function(cursor: Cursor, x: number)
				local hi, lo = x // 2 ^ 32 - minhi, x % 2 ^ 32 - minlo
				if lo < 0 then
					hi -= 1
					lo += 2 ^ 32
				end
				tryrealloc(cursor, bytes)
				pushu4(cursor, lo)
				if bytes == 7 then
					pushu3(cursor, hi)
				else
					pushu4(cursor, hi)
				end
			end
			range.des = function(cursor)
				local hi = if bytes == 7 then popu3(cursor) else popu4(cursor)
				local lo = popu4(cursor) + minlo
				hi += minhi
				if lo >= 2 ^ 32 then
					hi += 1
					lo -= 2 ^ 32
				end
				return hi * 2 ^ 32 + lo
			end
		end
		rangeCache[hash] = range

		return range
	end
end

do
	local stringSerDes: SerDes<string> = {
		ser = function(cursor, x)
			pushstr(cursor, x)
		end,
		des = function(cursor)
			return popstr(cursor)
		end,
	}
	local stringCache = newcache()
	local stringMeta = {
		__call = function(_, length: number?): SerDes<string>
			if not length then
				return stringSerDes
			end

			if stringCache[length] then
				return stringCache[length]
			end

			local serdes: SerDes<string> = {
				ser = function(cursor, string)
					pushstr(cursor, string, length)
				end,

				des = function(cursor)
					return popstr(cursor, length)
				end,
			}
			stringCache[length] = serdes
			return serdes
		end,
	}
	local str = {}
	function str.convert(str: string, inAlphabet: string, outAlphabet: string): string
		local sourceDigits = {}
		for i = 1, #inAlphabet do
			sourceDigits[string.byte(inAlphabet, i)] = i - 1
		end

		local targetDigits = {}
		for i = 1, #outAlphabet do
			targetDigits[i - 1] = string.byte(outAlphabet, i)
		end

		local inputDigits: { number } = {}
		for i = 1, #str do
			table.insert(inputDigits, sourceDigits[string.byte(str, i)])
		end

		if #inputDigits == 0 then
			return ''
		end

		local output = {}
		local sourceBase = #inAlphabet
		local targetBase = #outAlphabet
		assert(targetBase > 1, 'outAlphabet needs at least two characters')

		-- long division, the lowest digit comes first. whole groups of digits at once, as far as numbers are exact
		local group, groupBase = 1, targetBase
		while groupBase * targetBase * sourceBase < 2 ^ 53 and groupBase * targetBase <= 2 ^ 31 do
			groupBase *= targetBase
			group += 1
		end

		local first, count = 1, #inputDigits
		while first <= count and inputDigits[first] == 0 do
			first += 1
		end
		if count > 0 and first > count then
			return string.char(targetDigits[0])
		end

		while first <= count do
			local carry = 0
			for i = first, count do
				local value = inputDigits[i] + carry * sourceBase
				local quotient = value // groupBase
				inputDigits[i] = quotient
				carry = value - quotient * groupBase
			end

			while first <= count and inputDigits[first] == 0 do
				first += 1
			end

			-- the highest group has no zeros in front
			for _ = 1, group do
				if first > count and carry == 0 then
					break
				end
				table.insert(output, string.char(targetDigits[carry % targetBase]))
				carry //= targetBase
			end
		end

		return string.reverse(table.concat(output))
	end
	function str.alphabet(source: string): string
		local lookup = {}
		local alphabet = {}
		for i = 1, #source do
			local byte = string.byte(source, i)
			if not lookup[byte] then
				lookup[byte] = true
				table.insert(alphabet, string.char(byte))
			end
		end
		table.sort(alphabet)
		return table.concat(alphabet)
	end
	str.binary = '01'
	str.octal = '01234567'
	str.decimal = '0123456789'
	str.duodecimal = '0123456789AB'
	str.hexadecimal = '0123456789ABCDEF'
	local utf8Characters = table.create(256)
	for i = 0, 255 do
		utf8Characters[i + 1] = string.char(i)
	end
	str.utf8 = table.concat(utf8Characters)
	str.lower = 'abcdefghijklmnopqrstuvwxyz'
	str.upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
	str.letters = str.lower .. str.upper
	str.punctuation = ' .,?!:;\'"-_'
	str.english = str.letters .. str.punctuation
	str.filepath = str.letters .. ':/'
	str.datastore = ' !#$%&\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~'

	local str = setmetatable(str, stringMeta)
	Squash.string = str
end

local optMap
do
	optMap = setmetatable({}, { __mode = 'k' }) :: any
	local optCache = newcache()
	function Squash.opt<T>(serdes: SerDes<T>): SerDes<T?>
		if optCache[serdes] then
			return optCache[serdes]
		end

		local optSerDes: SerDes<T?> = {
			ser = function(cursor, x)
				if x == nil then
					tryrealloc(cursor, 1)
					pushu1(cursor, 0)
				else
					serdes.ser(cursor, x)
					tryrealloc(cursor, 1)
					pushu1(cursor, 1)
				end
			end,

			des = function(cursor)
				if popu1(cursor) == 1 then
					return serdes.des(cursor)
				else
					return nil
				end
			end,
		}
		optCache[serdes] = optSerDes
		optMap[optSerDes] = serdes
		return optSerDes
	end
end

do
	local bufSerDes: SerDes<buffer> = {
		ser = function(cursor, x)
			pushbuf(cursor, x)
		end,
		des = function(cursor)
			return popbuf(cursor)
		end,
	}
	local bufCache = newcache()
	function Squash.buffer(length: number?): SerDes<buffer>
		if not length then
			return bufSerDes
		end

		if bufCache[length] then
			return bufCache[length]
		end

		local serdes: SerDes<buffer> = {
			ser = function(cursor, buf)
				pushbuf(cursor, buf, length)
			end,

			des = function(cursor)
				return popbuf(cursor, length)
			end,
		}
		bufCache[length] = serdes
		return serdes
	end
end

do
	local vlqCache: SerDes<number> = {
		ser = pushvlqrealloc,
		des = popvlq,
	}
	function Squash.vlq(): SerDes<number>
		return vlqCache
	end
end

export type Length = number | SerDes<number>

local function serbitarr(cursor: Cursor, bits: { boolean }, bitCount: number)
	if bitCount == 0 then
		return
	end

	local bytes = (bitCount + 7) // 8
	local buf, pos = reserve(cursor, bytes)

	for byte = 0, bitCount // 8 - 1 do
		local i = byte * 8
		buffer.writeu8(
			buf,
			pos + byte,
			(if bits[i + 1] then 1 else 0)
				+ (if bits[i + 2] then 2 else 0)
				+ (if bits[i + 3] then 4 else 0)
				+ (if bits[i + 4] then 8 else 0)
				+ (if bits[i + 5] then 16 else 0)
				+ (if bits[i + 6] then 32 else 0)
				+ (if bits[i + 7] then 64 else 0)
				+ (if bits[i + 8] then 128 else 0)
		)
	end

	if bitCount % 8 > 0 then
		local x, value = 0, 1
		for i = bitCount - bitCount % 8 + 1, bitCount do
			if bits[i] then
				x += value
			end
			value *= 2
		end
		buffer.writeu8(buf, pos + bytes - 1, x)
	end

	setpos(buf, pos + bytes)
end

-- Removes the bytes of this many bits from the cursor, and returns where they are
local function popbits(cursor: Cursor, bitcount: number): (buffer, number)
	local buf = getbuf(cursor)
	local pos = getpos(buf) - (bitcount + 7) // 8
	if not (pos >= OFFSET_SIZE) then
		underflow()
	end
	setpos(buf, pos)
	return buf, pos
end

local function desbitarr(cursor: Cursor, bitcount: number): { boolean }
	if bitcount == 0 then
		return {}
	end

	local buf, pos = popbits(cursor, bitcount)
	local arr = table.create(bitcount, false)
	for byte = 0, bitcount // 8 - 1 do
		local x = buffer.readu8(buf, pos + byte)
		local i = byte * 8
		arr[i + 1] = x % 2 >= 1
		arr[i + 2] = x % 4 >= 2
		arr[i + 3] = x % 8 >= 4
		arr[i + 4] = x % 16 >= 8
		arr[i + 5] = x % 32 >= 16
		arr[i + 6] = x % 64 >= 32
		arr[i + 7] = x % 128 >= 64
		arr[i + 8] = x >= 128
	end

	local over = bitcount % 8
	if over > 0 then
		local x = buffer.readu8(buf, pos + bitcount // 8)
		for i = bitcount - over + 1, bitcount do
			arr[i] = x % 2 == 1
			x //= 2
		end
	end

	return arr
end

local POPCOUNTS = buffer.create(256)
for i = 0, 255 do
	local x, count = i, 0
	while x > 0 do
		count += x % 2
		x //= 2
	end
	buffer.writeu8(POPCOUNTS, i, count)
end

-- Loops for the numbers which are used most, on arrays
local numberLoops: {
	[SerDes<number>]: {
		ser: (buf: buffer, pos: number, xs: { number }, n: number) -> (),
		des: (buf: buffer, pos: number, xs: { number }, n: number) -> (),
	},
} = {
	[Squash.u8()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writeu8(buf, pos + i - 1, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readu8(buf, pos + i - 1)
			end
		end,
	},
	[Squash.u16()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writeu16(buf, pos + (i - 1) * 2, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readu16(buf, pos + (i - 1) * 2)
			end
		end,
	},
	[Squash.u32()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writeu32(buf, pos + (i - 1) * 4, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readu32(buf, pos + (i - 1) * 4)
			end
		end,
	},
	[Squash.i8()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writei8(buf, pos + i - 1, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readi8(buf, pos + i - 1)
			end
		end,
	},
	[Squash.i16()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writei16(buf, pos + (i - 1) * 2, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readi16(buf, pos + (i - 1) * 2)
			end
		end,
	},
	[Squash.i32()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writei32(buf, pos + (i - 1) * 4, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readi32(buf, pos + (i - 1) * 4)
			end
		end,
	},
	[Squash.f32()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writef32(buf, pos + (i - 1) * 4, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readf32(buf, pos + (i - 1) * 4)
			end
		end,
	},
	[Squash.f64()] = {
		ser = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				buffer.writef64(buf, pos + (i - 1) * 8, xs[i])
			end
		end,
		des = function(buf: buffer, pos: number, xs: { number }, n: number)
			for i = 1, n do
				xs[i] = buffer.readf64(buf, pos + (i - 1) * 8)
			end
		end,
	},
}
do
	-- by element codec, then by length
	local arrayCache: { [any]: { [any]: any } } = setmetatable({}, { __mode = 'k' }) :: any
	local NO_LENGTH = {}

	function Squash.array<T>(serdes: SerDes<T>, length: Length?): SerDes<{ T }>
		local cached = arrayCache[serdes]
		local key: any = length or NO_LENGTH
		if cached then
			if cached[key] then
				return cached[key]
			end
		else
			cached = newcache()
			arrayCache[serdes] = cached
		end

		local function pushlength(cursor: Cursor, n: number)
			if not length then
				pushvlqrealloc(cursor, n)
			elseif type(length) ~= 'number' then
				length.ser(cursor, n)
			end
		end

		local function poplength(cursor: Cursor): number
			return if not length then popvlq(cursor) elseif type(length) == 'number' then length else length.des(cursor)
		end

		local underlyingSerDes = optMap[serdes :: any]
		local number = numbers[serdes :: any]
		local arr: SerDes<{ any }>

		if serdes == booleanCache then
			arr = {
				ser = function(cursor, xs)
					local n = if type(length) == 'number' then length else #xs
					serbitarr(cursor, xs, n)
					pushlength(cursor, n)
				end,
				des = function(cursor)
					return desbitarr(cursor, poplength(cursor))
				end,
			}
		elseif underlyingSerDes == booleanCache then
			arr = {
				ser = function(cursor, xs: { boolean? })
					local n = if type(length) == 'number' then length else table.maxn(xs)

					-- the values of those that aren't nil
					local buf, pos = reserve(cursor, 2 * ((n + 7) // 8))
					local x, value = 0, 1
					for i = 1, n do
						local bool = xs[i]
						if bool ~= nil then
							if bool then
								x += value
							end
							value *= 2
							if value == 256 then
								buffer.writeu8(buf, pos, x)
								pos += 1
								x, value = 0, 1
							end
						end
					end
					if value > 1 then
						buffer.writeu8(buf, pos, x)
						pos += 1
					end

					-- and which ones these are
					x, value = 0, 1
					for i = 1, n do
						if xs[i] ~= nil then
							x += value
						end
						value *= 2
						if value == 256 then
							buffer.writeu8(buf, pos, x)
							pos += 1
							x, value = 0, 1
						end
					end
					if value > 1 then
						buffer.writeu8(buf, pos, x)
						pos += 1
					end
					setpos(buf, pos)

					pushlength(cursor, n)
				end,
				des = function(cursor)
					local n = poplength(cursor)
					local buf, flags = popbits(cursor, n)
					local count = 0
					for byte = flags, flags + (n + 7) // 8 - 1 do
						count += buffer.readu8(POPCOUNTS, buffer.readu8(buf, byte))
					end
					local _, values = popbits(cursor, count)

					local xs = table.create(n)
					local flag, x, left = 0, 0, 0
					for i = 0, n - 1 do
						if i % 8 == 0 then
							flag = buffer.readu8(buf, flags + i // 8)
						end
						if flag % 2 == 1 then
							if left == 0 then
								x = buffer.readu8(buf, values)
								values += 1
								left = 8
							end
							xs[i + 1] = x % 2 == 1
							x //= 2
							left -= 1
						end
						flag //= 2
					end
					return xs
				end,
			}
		elseif underlyingSerDes then
			arr = {
				ser = function(cursor, xs: { any })
					local push = underlyingSerDes.ser

					local n = if type(length) == 'number' then length else table.maxn(xs)
					local flagBytes = (n + 7) // 8
					local flags = buffer.create(flagBytes)
					local flag, value = 0, 1
					for i = 1, n do
						local x = xs[i]
						if x ~= nil then
							push(cursor, x)
							flag += value
						end
						value *= 2
						if value == 256 then
							buffer.writeu8(flags, i // 8 - 1, flag)
							flag, value = 0, 1
						end
					end
					if value > 1 then
						buffer.writeu8(flags, flagBytes - 1, flag)
					end

					local buf, pos = reserve(cursor, flagBytes)
					buffer.copy(buf, pos, flags)
					setpos(buf, pos + flagBytes)
					pushlength(cursor, n)
				end,
				des = function(cursor)
					local pop = underlyingSerDes.des

					local n = poplength(cursor)
					local buf, pos = popbits(cursor, n)
					local flagBytes = (n + 7) // 8
					local flags = buffer.create(flagBytes)
					buffer.copy(flags, 0, buf, pos, flagBytes)

					local xs = table.create(n)
					local flag, value = 0, 0
					for i = n, 1, -1 do
						if value < 1 then
							flag = buffer.readu8(flags, (i - 1) // 8)
							value = 2 ^ ((i - 1) % 8)
						end
						if flag % (value * 2) >= value then
							xs[i] = pop(cursor)
						end
						value /= 2
					end
					return xs
				end,
			}
		elseif number then
			local size, write, read = number.size, number.write, number.read
			local loops = numberLoops[serdes :: any]
			local serloop = if loops
				then loops.ser
				else function(buf: buffer, pos: number, xs: { number }, n: number)
					for i = 1, n do
						write(buf, pos + (i - 1) * size, xs[i])
					end
				end
			local desloop = if loops
				then loops.des
				else function(buf: buffer, pos: number, xs: { number }, n: number)
					for i = 1, n do
						xs[i] = read(buf, pos + (i - 1) * size)
					end
				end

			arr = {
				ser = function(cursor, xs)
					local n = if type(length) == 'number' then length else #xs
					local buf, pos = reserve(cursor, n * size)
					serloop(buf, pos, xs, n)
					setpos(buf, pos + n * size)
					pushlength(cursor, n)
				end,
				des = function(cursor)
					local n = poplength(cursor)
					local buf = getbuf(cursor)
					local pos = getpos(buf) - n * size
					if not (pos >= OFFSET_SIZE) then
						underflow()
					end
					setpos(buf, pos)

					local xs = table.create(n) :: { number }
					desloop(buf, pos, xs, n)
					return xs
				end,
			}
		else
			arr = {
				ser = function(cursor, xs)
					local push = serdes.ser

					local n = if type(length) == 'number' then length else #xs
					for i = 1, n do
						push(cursor, xs[i])
					end
					pushlength(cursor, n)
				end,
				des = function(cursor)
					local pop = serdes.des

					local n = poplength(cursor)
					-- most elements have at least a byte, don't trust a length that can't be
					local xs = table.create(math.min(n, getpos(getbuf(cursor))))
					for i = n, 1, -1 do
						xs[i] = pop(cursor)
					end
					return xs
				end,
			}
		end

		cached[key] = arr
		return arr :: any
	end
end

do
	function Squash.tuple<T...>(...: T...): SerDes<T...>
		local serdesargs: { any } = { ... }
		local count = #serdesargs
		if count == 1 then
			return serdesargs[1]
		end

		local tuple: SerDes<T...> = {
			ser = function(cursor, ...)
				assert(select('#', ...) <= count, 'more values than the tuple has')
				local xs: { any } = { ... }
				for i = 1, count do
					serdesargs[i].ser(cursor, xs[i])
				end
			end,

			des = function(cursor)
				local xs: { any } = table.create(count)
				for i = count, 1, -1 do
					xs[i] = serdesargs[i].des(cursor)
				end
				return table.unpack(xs, 1, count)
			end,
		}

		return tuple
	end
end

do
	function Squash.record<T>(schema: T & {}): SerDes<T>
		local properties = {}
		local optProperties = {}
		local boolProperties = {}
		local optboolProperties = {}
		for prop, val in schema :: any do
			if type(prop) == 'string' then
				local optVal = optMap[val]
				if optVal == booleanCache then
					table.insert(optboolProperties, prop)
				elseif optVal then
					table.insert(optProperties, prop)
				elseif val == booleanCache then
					table.insert(boolProperties, prop)
				else
					table.insert(properties, prop)
				end
			end
		end

		local propCount = #properties
		table.sort(properties)

		local boolCount = #boolProperties
		if boolCount > 0 then
			table.sort(boolProperties)
		end

		local optCount = #optProperties
		local optSerDes = {}
		if optCount > 0 then
			table.sort(optProperties)
			for i, prop in optProperties do
				optSerDes[i] = optMap[(schema :: any)[prop]]
			end
		end

		local optboolCount = #optboolProperties
		if optboolCount > 0 then
			table.sort(optboolProperties)
		end

		local propSerDes = table.create(propCount) :: { SerDes<any> }
		for i, prop in properties do
			propSerDes[i] = (schema :: any)[prop]
		end

		-- More bits than a number holds need tables
		local flagCount = optboolCount + optCount
		if boolCount + optboolCount > 52 or flagCount > 52 then
			return {
				ser = function(cursor, record)
					for _, prop in properties do
						local val = (record :: any)[prop]
						local serdes = (schema :: any)[prop]
						serdes.ser(cursor, val)
					end

					local bools = table.create(boolCount + optboolCount) :: { boolean } -- oversizing
					for i, prop in boolProperties do
						local val = (record :: any)[prop]
						bools[i] = val
					end

					local actualBoolCount = boolCount
					local flags = table.create(optboolCount + optCount) :: { boolean }
					for i, prop in optboolProperties do
						local val = (record :: any)[prop]
						if val == nil then
							flags[i] = false
						else
							actualBoolCount += 1
							bools[actualBoolCount] = val
							flags[i] = true
						end
					end

					for i, prop in optProperties do
						local f = i + optboolCount
						local val = (record :: any)[prop]
						if val == nil then
							flags[f] = false
						else
							optSerDes[i].ser(cursor, val)
							flags[f] = true
						end
					end

					tryrealloc(cursor, actualBoolCount + optboolCount + optCount)
					serbitarr(cursor, bools, actualBoolCount)
					serbitarr(cursor, flags, flagCount)
				end,

				des = function(cursor)
					local new: any = {}

					local flags = desbitarr(cursor, optboolCount + optCount)

					local actualBoolCount = boolCount
					for i = 1, optboolCount do
						actualBoolCount += if flags[i] then 1 else 0
					end

					local bools = desbitarr(cursor, actualBoolCount)

					for i, prop in boolProperties do
						new[prop] = bools[i]
					end

					local b = actualBoolCount
					for i = optboolCount, 1, -1 do
						local flag = flags[i]
						if flag then
							local prop = optboolProperties[i]
							new[prop] = bools[b]
							b -= 1
						end
					end

					for i = optCount, 1, -1 do
						local flag = flags[i + optboolCount]
						if flag then
							local prop = optProperties[i]
							new[prop] = optSerDes[i].des(cursor)
						end
					end

					for i = propCount, 1, -1 do
						local prop = properties[i]
						local serdes = (schema :: any)[prop]
						new[prop] = serdes.des(cursor)
					end

					return new
				end,
			}
		end

		local flagBytes = (flagCount + 7) // 8

		return {
			ser = function(cursor, record: any)
				for i, prop in properties do
					propSerDes[i].ser(cursor, record[prop])
				end

				-- one bit for each boolean, then one for each optional value
				local bools, value = 0, 1
				for _, prop in boolProperties do
					if record[prop] then
						bools += value
					end
					value *= 2
				end

				local actualBoolCount = boolCount
				local flags, flag = 0, 1
				for _, prop in optboolProperties do
					local val = record[prop]
					if val ~= nil then
						actualBoolCount += 1
						if val then
							bools += value
						end
						value *= 2
						flags += flag
					end
					flag *= 2
				end

				for i, prop in optProperties do
					local val = record[prop]
					if val ~= nil then
						optSerDes[i].ser(cursor, val)
						flags += flag
					end
					flag *= 2
				end

				local boolBytes = (actualBoolCount + 7) // 8
				if boolBytes + flagBytes == 0 then
					return
				end

				local buf, pos = reserve(cursor, boolBytes + flagBytes)
				for byte = pos, pos + boolBytes - 1 do
					buffer.writeu8(buf, byte, bools % 256)
					bools //= 256
				end
				pos += boolBytes
				for byte = pos, pos + flagBytes - 1 do
					buffer.writeu8(buf, byte, flags % 256)
					flags //= 256
				end
				setpos(buf, pos + flagBytes)
			end,

			des = function(cursor)
				local new: any = {}

				local flags = 0
				if flagBytes > 0 then
					local buf, pos = popbits(cursor, flagCount)
					for byte = pos + flagBytes - 1, pos, -1 do
						flags = flags * 256 + buffer.readu8(buf, byte)
					end
				end

				local actualBoolCount = boolCount
				for i = 0, optboolCount - 1 do
					actualBoolCount += flags // 2 ^ i % 2
				end

				local bools = 0
				if actualBoolCount > 0 then
					local buf, pos = popbits(cursor, actualBoolCount)
					for byte = pos + (actualBoolCount + 7) // 8 - 1, pos, -1 do
						bools = bools * 256 + buffer.readu8(buf, byte)
					end
				end

				for i, prop in boolProperties do
					new[prop] = bools // 2 ^ (i - 1) % 2 == 1
				end

				local b = actualBoolCount
				for i = optboolCount, 1, -1 do
					if flags // 2 ^ (i - 1) % 2 == 1 then
						b -= 1
						new[optboolProperties[i]] = bools // 2 ^ b % 2 == 1
					end
				end

				for i = optCount, 1, -1 do
					if flags // 2 ^ (i + optboolCount - 1) % 2 == 1 then
						new[optProperties[i]] = optSerDes[i].des(cursor)
					end
				end

				for i = propCount, 1, -1 do
					new[properties[i]] = propSerDes[i].des(cursor)
				end

				return new
			end,
		}
	end
end

do
	function Squash.map<K, V>(keySerDes: SerDes<K>, valueSerDes: SerDes<V>, length: Length?): SerDes<{ [K]: V }>
		return {
			ser = function(cursor, map)
				local size = 0
				for k, v in map :: any do
					(valueSerDes :: any).ser(cursor, v);
					(keySerDes :: any).ser(cursor, k)
					size += 1
				end
				if not length then
					pushvlqrealloc(cursor, size)
				elseif type(length) ~= 'number' then
					length.ser(cursor, size)
				elseif size ~= length then
					error(`Squash: the map has {size} entries, its length is {length}`)
				end
			end,

			des = function(cursor)
				local map = {}

				local size = if not length then popvlq(cursor) elseif type(length) == 'number' then length else length.des(cursor)

				for _ = 1, size do
					local key = (keySerDes :: any).des(cursor)
					local value = (valueSerDes :: any).des(cursor)
					map[key] = value
				end

				return map :: any
			end,
		}
	end
end

do
	function Squash.literal(...: any): SerDes<any>
		local literals = { ... }
		local lookup = {}

		for i, literal in literals do
			if i <= 256 then -- one byte
				lookup[literal] = i - 1
			end
		end

		return {
			ser = function(cursor, literal)
				local id = lookup[literal] or error(`Squash: {literal} is not one of the first 256 literals`)
				tryrealloc(cursor, 1)
				pushu1(cursor, id)
			end,

			des = function(cursor)
				return literals[popu1(cursor) + 1]
			end,
		}
	end
end

do
	function Squash.table(schema: { [string]: SerDes<any> }, length: Length?): SerDes<any>
		local typemap = {}
		local maptype = {}

		for key in schema do
			local i = #typemap + 1
			typemap[i] = key
			maptype[key] = i
		end

		return {
			ser = function(cursor, tab)
				local size = 0
				for k, v in tab :: any do
					local vtype = typeof(v)
					local vserdes = schema[vtype]
					if not vserdes then
						continue
					end

					local ktype = typeof(k)
					local kserdes = schema[ktype]
					if not kserdes then
						continue
					end

					vserdes.ser(cursor, v)
					local vid = maptype[vtype] or error(``)
					tryrealloc(cursor, 1)
					pushu1(cursor, vid - 1)

					kserdes.ser(cursor, k)
					local kid = maptype[ktype] or error(``)
					tryrealloc(cursor, 1)
					pushu1(cursor, kid - 1)

					size += 1
				end

				if not length then
					pushvlqrealloc(cursor, size)
				elseif type(length) ~= 'number' then
					length.ser(cursor, size)
				elseif size ~= length then
					error(`Squash: the table has {size} entries that can be serialized, its length is {length}`)
				end
			end,

			des = function(cursor)
				local tab = {}
				local size = if not length then popvlq(cursor) elseif type(length) == 'number' then length else length.des(cursor)
				for _ = 1, size do
					local kid = popu1(cursor) + 1
					local ktype = typemap[kid]
					local kserdes = schema[ktype]
					local k = kserdes.des(cursor)

					local vid = popu1(cursor) + 1
					local vtype = typemap[vid]
					local vserdes = schema[vtype]
					local v = vserdes.des(cursor)

					tab[k] = v
				end
				return tab
			end,
		}
	end
end

if Axes ~= nil then
	local axesCache: SerDes<Axes> = {
		ser = function(cursor, axes)
			tryrealloc(cursor, 2)
			pushbool(cursor, axes.Back, axes.Bottom, axes.Front, axes.Left, axes.Right, axes.Top)
			pushbool(cursor, axes.X, axes.Y, axes.Z)
		end,

		des = function(cursor)
			local x, y, z = popbool(cursor)
			local back, bottom, front, left, right, top = popbool(cursor)
			return Axes.new(
				x and Enum.Axis.X :: any,
				y and Enum.Axis.Y :: any,
				z and Enum.Axis.Z :: any,
				back and Enum.NormalId.Back :: any,
				bottom and Enum.NormalId.Bottom :: any,
				front and Enum.NormalId.Front :: any,
				left and Enum.NormalId.Left :: any,
				right and Enum.NormalId.Right :: any,
				top and Enum.NormalId.Top :: any
			)
		end,
	}
	function Squash.Axes(): SerDes<Axes>
		return axesCache
	end
end

if BrickColor ~= nil then
	local brickcolorCache: SerDes<BrickColor> = {
		ser = function(cursor, brickcolor)
			tryrealloc(cursor, 2)
			pushu2(cursor, brickcolor.Number)
		end,

		des = function(cursor)
			local number = popu2(cursor)
			return BrickColor.new(number)
		end,
	}
	function Squash.BrickColor(): SerDes<BrickColor>
		return brickcolorCache
	end
end

local enumitem: (Enum) -> SerDes<EnumItem>
if Enum ~= nil then
	local enumItemCache = {}
	function Squash.EnumItem(enum: Enum): SerDes<EnumItem>
		if enumItemCache[enum] then
			return enumItemCache[enum]
		end

		local sortedItems: { EnumItem } = enum:GetEnumItems()
		table.sort(sortedItems, function(a: EnumItem, b: EnumItem)
			return a.Value < b.Value
		end)

		local itemsToIds = {}
		for i, item in sortedItems do
			itemsToIds[item] = i
		end

		local item: SerDes<EnumItem> = {
			ser = function(cursor, item)
				pushvlqrealloc(cursor, itemsToIds[item])
			end,

			des = function(cursor)
				local itemId = popvlq(cursor)
				return sortedItems[itemId]
			end,
		}

		enumItemCache[enum] = item
		return item
	end
	enumitem = Squash.EnumItem
end

if CatalogSearchParams ~= nil then
	local catalogSearchParamsCache: SerDes<CatalogSearchParams> = {
		ser = function(cursor, params)
			-- 5.0.0 has no place for these, their bytes come first and a flag tells that they are there
			local bundleTypes = params.BundleTypes
			local extended = #bundleTypes > 0 or params.CreatorId ~= 0 or params.CreatorType ~= Enum.CreatorTypeFilter.All
			if extended then
				for _, bundleType in bundleTypes do
					enumitem(Enum.BundleType).ser(cursor, bundleType)
				end
				pushvlqrealloc(cursor, #bundleTypes)
				enumitem(Enum.CreatorTypeFilter).ser(cursor, params.CreatorType)
				tryrealloc(cursor, 8)
				pushf8(cursor, params.CreatorId)
			end

			tryrealloc(cursor, 1 + 1 + 4 + 4)
			pushbool(cursor, params.IncludeOffSale, extended)
			pushu1(cursor, params.Limit)
			pushu4(cursor, params.MinPrice)
			pushu4(cursor, params.MaxPrice)
			pushstr(cursor, params.CreatorName)
			pushstr(cursor, params.SearchKeyword)
			enumitem(Enum.CatalogSortType).ser(cursor, params.SortType)
			enumitem(Enum.CatalogSortAggregation).ser(cursor, params.SortAggregation)
			enumitem(Enum.CatalogCategoryFilter).ser(cursor, params.CategoryFilter)
			enumitem(Enum.SalesTypeFilter).ser(cursor, params.SalesTypeFilter)
			local assetTypes = params.AssetTypes
			for _, assetType in assetTypes do
				enumitem(Enum.AvatarAssetType).ser(cursor, assetType)
			end
			pushvlqrealloc(cursor, #assetTypes)
		end,

		des = function(cursor)
			local params = CatalogSearchParams.new()
			local assetTypes = {}
			for i = popvlq(cursor), 1, -1 do
				assetTypes[i] = enumitem(Enum.AvatarAssetType).des(cursor) :: Enum.AvatarAssetType
			end
			params.AssetTypes = assetTypes

			params.SalesTypeFilter = enumitem(Enum.SalesTypeFilter).des(cursor) :: Enum.SalesTypeFilter
			params.CategoryFilter = enumitem(Enum.CatalogCategoryFilter).des(cursor) :: Enum.CatalogCategoryFilter
			params.SortAggregation = enumitem(Enum.CatalogSortAggregation).des(cursor) :: Enum.CatalogSortAggregation
			params.SortType = enumitem(Enum.CatalogSortType).des(cursor) :: Enum.CatalogSortType
			params.SearchKeyword = popstr(cursor)
			params.CreatorName = popstr(cursor)
			params.MaxPrice = popu4(cursor)
			params.MinPrice = popu4(cursor)
			params.Limit = popu1(cursor)

			local includeOffSale, extended = popbool(cursor)
			params.IncludeOffSale = includeOffSale
			if extended then
				params.CreatorId = popf8(cursor)
				params.CreatorType = enumitem(Enum.CreatorTypeFilter).des(cursor) :: Enum.CreatorTypeFilter
				local bundleTypes = {}
				for i = popvlq(cursor), 1, -1 do
					bundleTypes[i] = enumitem(Enum.BundleType).des(cursor) :: Enum.BundleType
				end
				params.BundleTypes = bundleTypes
			end
			return params
		end,
	}
	function Squash.CatalogSearchParams(): SerDes<CatalogSearchParams>
		return catalogSearchParamsCache
	end
end

local rotser, rotdes
if CFrame ~= nil then
	local idToRotation = {
		CFrame.Angles(0, 0, 0),
		CFrame.Angles(math.rad(90), 0, 0),
		CFrame.Angles(0, math.rad(180), math.rad(180)),
		CFrame.Angles(math.rad(-90), 0, 0),
		CFrame.Angles(0, math.rad(180), math.rad(90)),
		CFrame.Angles(0, math.rad(90), math.rad(90)),
		CFrame.Angles(0, 0, math.rad(90)),
		CFrame.Angles(0, math.rad(-90), math.rad(90)),
		CFrame.Angles(math.rad(-90), math.rad(-90), 0),
		CFrame.Angles(0, math.rad(-90), 0),
		CFrame.Angles(math.rad(90), math.rad(-90), 0),
		CFrame.Angles(0, math.rad(90), math.rad(180)),
		CFrame.Angles(0, math.rad(-90), math.rad(180)),
		CFrame.Angles(0, math.rad(180), math.rad(0)),
		CFrame.Angles(math.rad(-90), math.rad(-180), math.rad(0)),
		CFrame.Angles(0, math.rad(0), math.rad(180)),
		CFrame.Angles(math.rad(90), math.rad(180), math.rad(0)),
		CFrame.Angles(0, math.rad(0), math.rad(-90)),
		CFrame.Angles(0, math.rad(-90), math.rad(-90)),
		CFrame.Angles(0, math.rad(-180), math.rad(-90)),
		CFrame.Angles(0, math.rad(90), math.rad(-90)),
		CFrame.Angles(math.rad(90), math.rad(90), 0),
		CFrame.Angles(0, math.rad(90), 0),
		CFrame.Angles(math.rad(-90), math.rad(90), 0),
	}

	local rotationToId = {}
	for i, v in idToRotation do
		rotationToId[vector.create(v:ToOrientation())] = i
	end

	-- The x, y and z of the quaternion with a positive w
	local function quaternion(cframe: CFrame): (number, number, number)
		local axis, theta = cframe:ToAxisAngle()
		if theta < 3 then
			axis *= math.sin(theta / 2)
			return axis.X, axis.Y, axis.Z
		end

		-- close to a half turn, ToAxisAngle() can return an axis which is off by up to 57 degrees
		local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cframe:GetComponents()
		local x, y, z, w
		if r00 > r11 and r00 > r22 then
			local scale = 2 * math.sqrt(1 + r00 - r11 - r22)
			x, y, z, w = scale / 4, (r01 + r10) / scale, (r02 + r20) / scale, (r21 - r12) / scale
		elseif r11 > r22 then
			local scale = 2 * math.sqrt(1 + r11 - r00 - r22)
			x, y, z, w = (r01 + r10) / scale, scale / 4, (r12 + r21) / scale, (r02 - r20) / scale
		else
			local scale = 2 * math.sqrt(1 + r22 - r00 - r11)
			x, y, z, w = (r02 + r20) / scale, (r12 + r21) / scale, scale / 4, (r10 - r01) / scale
		end

		if w < 0 then
			return -x, -y, -z
		end
		return x, y, z
	end

	function rotser(cursor, cframe: CFrame)
		local specialId = rotationToId[vector.create(cframe:ToOrientation())]
		if specialId then
			tryrealloc(cursor, 1)
			pushu1(cursor, specialId)
		else
			local x, y, z = quaternion(cframe)
			local buf, pos = reserve(cursor, 7)
			buffer.writeu16(buf, pos, math.round((z + 1) * 2 ^ 15 - 1))
			buffer.writeu16(buf, pos + 2, math.round((y + 1) * 2 ^ 15 - 1))
			buffer.writeu16(buf, pos + 4, math.round((x + 1) * 2 ^ 15 - 1))
			buffer.writeu8(buf, pos + 6, 0)
			setpos(buf, pos + 7)
		end
	end

	function rotdes(cursor)
		local specialId = popu1(cursor)
		if specialId ~= 0 then
			return idToRotation[specialId]
		end

		local qx = (popu2(cursor) + 1) * 2 ^ -15 - 1
		local qy = (popu2(cursor) + 1) * 2 ^ -15 - 1
		local qz = (popu2(cursor) + 1) * 2 ^ -15 - 1
		local qw = math.sqrt(1 - math.clamp(qx * qx + qy * qy + qz * qz, 0, 1))
		return CFrame.new(0, 0, 0, qx, qy, qz, qw)
	end

	local rotationCache: SerDes<CFrame> = {
		ser = rotser,
		des = rotdes,
	}
	function Squash.rotation()
		return rotationCache
	end
end

local cframe: (SerDes<number>) -> SerDes<CFrame>
if CFrame ~= nil then
	local cframeCache = newcache()
	function Squash.CFrame(positionSerDes: SerDes<number>): SerDes<CFrame>
		if cframeCache[positionSerDes] then
			return cframeCache[positionSerDes]
		end

		local push, pop = positionSerDes.ser, positionSerDes.des
		local packed, unpacked = pack3(positionSerDes)
		local cframeserdes: SerDes<CFrame> = {} :: any
		function cframeserdes.ser(cursor, cframe)
			rotser(cursor, cframe)

			local pos = cframe.Position
			if packed then
				packed(cursor, pos.X, pos.Y, pos.Z)
			else
				push(cursor, pos.Z)
				push(cursor, pos.Y)
				push(cursor, pos.X)
			end
		end

		function cframeserdes.des(cursor)
			local x, y, z
			if unpacked then
				x, y, z = unpacked(cursor)
			else
				x, y, z = pop(cursor), pop(cursor), pop(cursor)
			end
			local rotation = rotdes(cursor) :: CFrame
			return rotation + Vector3.new(x, y, z)
		end

		cframeCache[positionSerDes] = cframeserdes
		return cframeserdes
	end
	cframe = Squash.CFrame
end

local pushcolor3, popcolor3
if Color3 ~= nil then
	function pushcolor3(cursor: Cursor, color3: Color3)
		pushu1(cursor, color3.B * 255)
		pushu1(cursor, color3.G * 255)
		pushu1(cursor, color3.R * 255)
	end

	function popcolor3(cursor)
		return Color3.fromRGB(popu1(cursor), popu1(cursor), popu1(cursor))
	end

	local color3Cache: SerDes<Color3> = {
		ser = function(cursor, x)
			tryrealloc(cursor, 3)
			pushcolor3(cursor, x)
		end,
		des = popcolor3,
	}
	function Squash.Color3(): SerDes<Color3>
		return color3Cache
	end
end

local pushcolorsequencekeypoint, popcolorsequencekeypoint
if ColorSequenceKeypoint ~= nil then
	function pushcolorsequencekeypoint(cursor: Cursor, keypoint: ColorSequenceKeypoint)
		pushcolor3(cursor, keypoint.Value)
		pushu1(cursor, keypoint.Time * 255)
	end

	function popcolorsequencekeypoint(cursor)
		return ColorSequenceKeypoint.new(popu1(cursor) / 255, popcolor3(cursor))
	end

	local colorSequenceKeypointCache: SerDes<ColorSequenceKeypoint> = {
		ser = function(cursor, x)
			tryrealloc(cursor, 4)
			pushcolorsequencekeypoint(cursor, x)
		end,
		des = popcolorsequencekeypoint,
	}
	function Squash.ColorSequenceKeypoint(): SerDes<ColorSequenceKeypoint>
		return colorSequenceKeypointCache
	end
end

if ColorSequence ~= nil then
	local colorSequenceCache: SerDes<ColorSequence> = {
		ser = function(cursor, sequence)
			local keypoints = sequence.Keypoints
			tryrealloc(cursor, 4 * #keypoints)
			for _, keypoint in keypoints do
				pushcolorsequencekeypoint(cursor, keypoint)
			end
			pushvlqrealloc(cursor, #keypoints)
		end,

		des = function(cursor)
			local keypointCount = popvlq(cursor)
			local keypoints = {}
			for i = keypointCount, 1, -1 do
				keypoints[i] = popcolorsequencekeypoint(cursor)
			end
			return ColorSequence.new(keypoints)
		end,
	}
	function Squash.ColorSequence(): SerDes<ColorSequence>
		return colorSequenceCache
	end
end

if DateTime ~= nil then
	local dateTimeCache: SerDes<DateTime> = {
		ser = function(cursor, date)
			tryrealloc(cursor, 6)
			pushu6(cursor, date.UnixTimestampMillis)
		end,
		des = function(cursor)
			local millis = popu6(cursor)
			-- above the last date that Roblox knows: a negative number
			return DateTime.fromUnixTimestampMillis(if millis > 253402300799999 then millis - 2 ^ 48 else millis)
		end,
	}
	function Squash.DateTime(): SerDes<DateTime>
		return dateTimeCache
	end
end

if Faces ~= nil then
	local facesCache: SerDes<Faces> = {
		ser = function(cursor, face)
			tryrealloc(cursor, 1)
			pushbool(cursor, face.Back, face.Bottom, face.Front, face.Left, face.Right, face.Top)
		end,

		des = function(cursor)
			local back, bottom, front, left, right, top = popbool(cursor)
			return Faces.new(
				back and Enum.NormalId.Back :: any,
				bottom and Enum.NormalId.Bottom :: any,
				front and Enum.NormalId.Front :: any,
				left and Enum.NormalId.Left :: any,
				right and Enum.NormalId.Right :: any,
				top and Enum.NormalId.Top :: any
			)
		end,
	}
	function Squash.Faces(): SerDes<Faces>
		return facesCache
	end
end

if FloatCurveKey ~= nil then
	local floatCurveKeyCache: SerDes<FloatCurveKey> = {
		ser = function(cursor, key)
			local left, right = key.LeftTangent, key.RightTangent
			if left or right then
				-- 5.0.0 has no place for tangents, 0 is no interpolation mode
				tryrealloc(cursor, 10)
				pushf4(cursor, right or 0)
				pushf4(cursor, left or 0)
				pushbool(cursor, left ~= nil, right ~= nil)
				enumitem(Enum.KeyInterpolationMode).ser(cursor, key.Interpolation)
				pushvlqrealloc(cursor, 0)
			else
				enumitem(Enum.KeyInterpolationMode).ser(cursor, key.Interpolation)
			end
			tryrealloc(cursor, 8)
			pushf4(cursor, key.Value)
			pushf4(cursor, key.Time)
		end,

		des = function(cursor)
			local keyTime, value = popf4(cursor), popf4(cursor)
			local modes = enumitem(Enum.KeyInterpolationMode)
			local mode = modes.des(cursor)
			if mode then
				return FloatCurveKey.new(keyTime, value, mode :: any)
			end

			local key = FloatCurveKey.new(keyTime, value, modes.des(cursor) :: any)
			local hasLeft, hasRight = popbool(cursor)
			local left, right = popf4(cursor), popf4(cursor)
			if hasLeft then
				key.LeftTangent = left
			end
			if hasRight then
				key.RightTangent = right
			end
			return key
		end,
	}
	function Squash.FloatCurveKey(): SerDes<FloatCurveKey>
		return floatCurveKeyCache
	end
end

if Font ~= nil then
	local fontCache: SerDes<Font> = {
		ser = function(cursor, font)
			-- fonts from the catalog keep their whole address
			pushstr(cursor, string.match(font.Family, '^rbxasset://fonts/families/(.+)%.json$') or font.Family)
			tryrealloc(cursor, 1)
			pushbool(cursor, font.Bold)
			enumitem(Enum.FontWeight).ser(cursor, font.Weight)
			enumitem(Enum.FontStyle).ser(cursor, font.Style)
		end,

		des = function(cursor)
			local style = enumitem(Enum.FontStyle).des(cursor) :: Enum.FontStyle
			local weight = enumitem(Enum.FontWeight).des(cursor) :: Enum.FontWeight
			popu1(cursor) -- Bold, which follows from the weight
			local family = popstr(cursor)
			return Font.new(
				if string.find(family, '://', 1, true) then family else `rbxasset://fonts/families/{family}.json`,
				weight,
				style
			)
		end,
	}
	function Squash.Font(): SerDes<Font>
		return fontCache
	end
end

if NumberRange ~= nil then
	local numberRangeCache = newcache()
	function Squash.NumberRange(serdes: SerDes<number>): SerDes<NumberRange>
		if numberRangeCache[serdes] then
			return numberRangeCache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local numrange: SerDes<NumberRange> = {
			ser = function(cursor, range)
				pushrealloc(cursor, range.Max)
				pushrealloc(cursor, range.Min)
			end,

			des = function(cursor)
				return NumberRange.new(pop(cursor), pop(cursor))
			end,
		}
		numberRangeCache[serdes] = numrange
		return numrange
	end
end

local numbersequencekeypoint: (SerDes<number>) -> SerDes<NumberSequenceKeypoint>
if NumberSequenceKeypoint ~= nil then
	local numberSequenceKeypointCache = newcache()
	function Squash.NumberSequenceKeypoint(serdes: SerDes<number>): SerDes<NumberSequenceKeypoint>
		if numberSequenceKeypointCache[serdes] then
			return numberSequenceKeypointCache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local sequencekeypoint: SerDes<NumberSequenceKeypoint> = {
			ser = function(cursor, keypoint)
				pushrealloc(cursor, keypoint.Value)
				pushrealloc(cursor, keypoint.Envelope)
				tryrealloc(cursor, 4)
				pushf4(cursor, keypoint.Time)
			end,

			des = function(cursor)
				local keypointTime = popf4(cursor)
				local envelope = pop(cursor)
				local value = pop(cursor)
				return NumberSequenceKeypoint.new(keypointTime, value, envelope)
			end,
		}
		numberSequenceKeypointCache[serdes] = sequencekeypoint
		return sequencekeypoint
	end
	numbersequencekeypoint = Squash.NumberSequenceKeypoint
end

if NumberSequence ~= nil then
	local numberSequenceCache = newcache()
	function Squash.NumberSequence(serdes: SerDes<number>): SerDes<NumberSequence>
		if numberSequenceCache[serdes] then
			return numberSequenceCache[serdes]
		end

		local codec = numbersequencekeypoint(serdes)
		local pushrealloc, pop = codec.ser, codec.des

		local numsequence: SerDes<NumberSequence> = {
			ser = function(cursor, sequence)
				local pushrealloc = pushrealloc
				local keypoints = sequence.Keypoints
				for _, keypoint in keypoints do
					pushrealloc(cursor, keypoint)
				end
				pushvlqrealloc(cursor, #keypoints)
			end,

			des = function(cursor)
				local count = popvlq(cursor)
				local keypoints = {}
				for i = count, 1, -1 do
					keypoints[i] = pop(cursor)
				end
				return NumberSequence.new(keypoints)
			end,
		}

		numberSequenceCache[serdes] = numsequence
		return numsequence
	end
end

if OverlapParams ~= nil then
	--- Does not encode instance data at all.
	local overlapParamsCache: SerDes<OverlapParams> = {
		ser = function(cursor, params)
			-- 5.0.0 has no place for these, their bytes come first and a flag tells that they are there
			local extended = params.MaxParts > 65535 or params.Tolerance ~= 0
			if extended then
				tryrealloc(cursor, 8)
				pushf4(cursor, params.Tolerance)
				pushu4(cursor, params.MaxParts)
			end
			tryrealloc(cursor, 1 + 2)
			pushbool(cursor, params.BruteForceAllSlow, params.RespectCanCollide, extended)
			pushu2(cursor, math.min(params.MaxParts, 65535))
			pushstr(cursor, params.CollisionGroup)
			enumitem(Enum.RaycastFilterType).ser(cursor, params.FilterType)
		end,

		des = function(cursor)
			local params = OverlapParams.new()
			params.FilterType = enumitem(Enum.RaycastFilterType).des(cursor) :: Enum.RaycastFilterType
			params.CollisionGroup = popstr(cursor)
			params.MaxParts = popu2(cursor)
			local extended
			params.BruteForceAllSlow, params.RespectCanCollide, extended = popbool(cursor)
			if extended then
				params.MaxParts = popu4(cursor)
				params.Tolerance = popf4(cursor)
			end
			return params
		end,
	}
	function Squash.OverlapParams(): SerDes<OverlapParams>
		return overlapParamsCache
	end
end

if RaycastParams ~= nil then
	--- Does not encode instance data at all.
	local raycastParamsCache: SerDes<RaycastParams> = {
		ser = function(cursor, params)
			tryrealloc(cursor, 1)
			pushbool(cursor, params.BruteForceAllSlow, params.RespectCanCollide, params.IgnoreWater)
			pushstr(cursor, params.CollisionGroup)
			enumitem(Enum.RaycastFilterType).ser(cursor, params.FilterType)
		end,

		des = function(cursor)
			local params = RaycastParams.new()
			params.FilterType = enumitem(Enum.RaycastFilterType).des(cursor) :: Enum.RaycastFilterType
			params.CollisionGroup = popstr(cursor)
			params.BruteForceAllSlow, params.RespectCanCollide, params.IgnoreWater = popbool(cursor)
			return params
		end,
	}
	function Squash.RaycastParams(): SerDes<RaycastParams>
		return raycastParamsCache
	end
end

if Vector2 ~= nil then
	local vector2Cache = newcache()
	function Squash.Vector2(serdes: SerDes<number>): SerDes<Vector2>
		if vector2Cache[serdes] then
			return vector2Cache[serdes]
		end

		local push, pop = serdes.ser, serdes.des
		local packed, unpacked = pack2(serdes)
		local vec: SerDes<Vector2> = {} :: any
		if packed and unpacked then
			function vec.ser(cursor, vector2)
				packed(cursor, vector2.X, vector2.Y)
			end

			function vec.des(cursor)
				return Vector2.new(unpacked(cursor))
			end
		else
			function vec.ser(cursor, vector2)
				push(cursor, vector2.Y)
				push(cursor, vector2.X)
			end

			function vec.des(cursor)
				return Vector2.new(pop(cursor), pop(cursor))
			end
		end

		vector2Cache[serdes] = vec
		return vec
	end
end

if PathWaypoint ~= nil then
	local pathWaypointCache = newcache()
	function Squash.PathWaypoint(serdes: SerDes<number>): SerDes<PathWaypoint>
		if pathWaypointCache[serdes] then
			return pathWaypointCache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local path: SerDes<PathWaypoint> = {
			ser = function(cursor, waypoint)
				pushstr(cursor, waypoint.Label)
				enumitem(Enum.PathWaypointAction).ser(cursor, waypoint.Action)
				local position = waypoint.Position
				pushrealloc(cursor, position.Z)
				pushrealloc(cursor, position.Y)
				pushrealloc(cursor, position.X)
			end,

			des = function(cursor)
				return PathWaypoint.new(
					Vector3.new(pop(cursor), pop(cursor), pop(cursor)),
					enumitem(Enum.PathWaypointAction).des(cursor) :: Enum.PathWaypointAction,
					popstr(cursor)
				)
			end,
		}
		pathWaypointCache[serdes] = path
		return path
	end
end

if PhysicalProperties ~= nil then
	local physicalPropertiesCache: SerDes<PhysicalProperties> = {
		ser = function(cursor, props)
			tryrealloc(cursor, 28)
			pushf4(cursor, props.ElasticityWeight)
			pushf4(cursor, props.FrictionWeight)
			pushf4(cursor, props.Elasticity)
			pushf4(cursor, props.Friction)
			pushf4(cursor, props.Density)
			if props.AcousticAbsorption ~= 1 then
				-- 5.0.0 has no place for this, a density is never nan
				pushf4(cursor, props.AcousticAbsorption)
				pushf4(cursor, 0 / 0)
			end
		end,

		des = function(cursor)
			local density, acousticAbsorption = popf4(cursor), 1
			if density ~= density then
				acousticAbsorption = popf4(cursor)
				density = popf4(cursor)
			end
			return PhysicalProperties.new(density, popf4(cursor), popf4(cursor), popf4(cursor), popf4(cursor), acousticAbsorption)
		end,
	}
	function Squash.PhysicalProperties(): SerDes<PhysicalProperties>
		return physicalPropertiesCache
	end
end

if Ray ~= nil then
	local rayCache = newcache()
	function Squash.Ray(serdes: SerDes<number>): SerDes<Ray>
		if rayCache[serdes] then
			return rayCache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local raycached: SerDes<Ray> = {
			ser = function(cursor, ray)
				local direction, origin = ray.Direction, ray.Origin
				pushrealloc(cursor, direction.Z)
				pushrealloc(cursor, direction.Y)
				pushrealloc(cursor, direction.X)
				pushrealloc(cursor, origin.Z)
				pushrealloc(cursor, origin.Y)
				pushrealloc(cursor, origin.X)
			end,

			des = function(cursor)
				return Ray.new(Vector3.new(pop(cursor), pop(cursor), pop(cursor)), Vector3.new(pop(cursor), pop(cursor), pop(cursor)))
			end,
		}
		rayCache[serdes] = raycached
		return raycached
	end
end

export type SquashRaycastResult = {
	Distance: number,
	Position: Vector3,
	Normal: Vector3,
	Material: Enum.Material,
}

if RaycastParams ~= nil then
	local raycastResultCache = newcache()
	function Squash.RaycastResult(serdes: SerDes<number>): { ser: (Cursor, RaycastResult) -> (), des: (Cursor) -> SquashRaycastResult }
		if raycastResultCache[serdes] then
			return raycastResultCache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local raycastresult = {
			ser = function(cursor, result: RaycastResult)
				tryrealloc(cursor, 4)
				pushf4(cursor, result.Distance)
				local position, normal = result.Position, result.Normal
				pushrealloc(cursor, position.Z)
				pushrealloc(cursor, position.Y)
				pushrealloc(cursor, position.X)
				pushrealloc(cursor, normal.Z)
				pushrealloc(cursor, normal.Y)
				pushrealloc(cursor, normal.X)
				enumitem(Enum.Material).ser(cursor, result.Material)
			end,

			des = function(cursor)
				return {
					Material = enumitem(Enum.Material).des(cursor) :: any,
					Normal = Vector3.new(pop(cursor), pop(cursor), pop(cursor)),
					Position = Vector3.new(pop(cursor), pop(cursor), pop(cursor)),
					Distance = popf4(cursor),
					Instance = nil,
				} :: SquashRaycastResult
			end,
		}

		raycastResultCache[serdes] = raycastresult
		return raycastresult
	end
end

if Vector3 ~= nil then
	local vector3Cache = newcache()
	function Squash.Vector3(serdes: SerDes<number>): SerDes<Vector3>
		if vector3Cache[serdes] then
			return vector3Cache[serdes]
		end

		local push, pop = serdes.ser, serdes.des
		local packed, unpacked = pack3(serdes)
		local vec: SerDes<Vector3> = {} :: any
		if packed and unpacked then
			function vec.ser(cursor, vector3)
				packed(cursor, vector3.X, vector3.Y, vector3.Z)
			end

			function vec.des(cursor)
				return Vector3.new(unpacked(cursor))
			end
		else
			function vec.ser(cursor, vector3)
				push(cursor, vector3.Z)
				push(cursor, vector3.Y)
				push(cursor, vector3.X)
			end

			function vec.des(cursor)
				return Vector3.new(pop(cursor), pop(cursor), pop(cursor))
			end
		end

		vector3Cache[serdes] = vec
		return vec
	end
end

if Rect ~= nil then
	local rectCache = newcache()
	function Squash.Rect(serdes: SerDes<number>): SerDes<Rect>
		if rectCache[serdes] then
			return rectCache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local rectserdes: SerDes<Rect> = {
			ser = function(cursor, rect)
				pushrealloc(cursor, rect.Max.Y)
				pushrealloc(cursor, rect.Max.X)
				pushrealloc(cursor, rect.Min.Y)
				pushrealloc(cursor, rect.Min.X)
			end,

			des = function(cursor)
				return Rect.new(pop(cursor), pop(cursor), pop(cursor), pop(cursor))
			end,
		}
		rectCache[serdes] = rectserdes
		return rectserdes
	end
end

if Region3 ~= nil then
	local region3Cache = newcache()
	function Squash.Region3(serdes: SerDes<number>): SerDes<Region3>
		if region3Cache[serdes] then
			return region3Cache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local reg: SerDes<Region3> = {
			ser = function(cursor, region)
				local size = region.Size
				pushrealloc(cursor, size.Z)
				pushrealloc(cursor, size.Y)
				pushrealloc(cursor, size.X)
				local pos = region.CFrame.Position
				pushrealloc(cursor, pos.Z)
				pushrealloc(cursor, pos.Y)
				pushrealloc(cursor, pos.X)
			end,

			des = function(cursor)
				local position = Vector3.new(pop(cursor), pop(cursor), pop(cursor))
				local size = 0.5 * Vector3.new(pop(cursor), pop(cursor), pop(cursor))
				return Region3.new(position - size, position + size)
			end,
		}
		region3Cache[serdes] = reg
		return reg
	end
end

if Region3int16 ~= nil then
	local region3int16Cache: SerDes<Region3int16> = {
		ser = function(cursor, region)
			tryrealloc(cursor, 12)
			local max = region.Max
			pushi2(cursor, max.Z)
			pushi2(cursor, max.Y)
			pushi2(cursor, max.X)
			local min = region.Min
			pushi2(cursor, min.Z)
			pushi2(cursor, min.Y)
			pushi2(cursor, min.X)
		end,

		des = function(cursor)
			local min = Vector3int16.new(popi2(cursor), popi2(cursor), popi2(cursor))
			local max = Vector3int16.new(popi2(cursor), popi2(cursor), popi2(cursor))
			return Region3int16.new(min, max)
		end,
	}
	function Squash.Region3int16()
		return region3int16Cache
	end
end

if RotationCurveKey ~= nil then
	local rotationCurveKeyCache = newcache()
	function Squash.RotationCurveKey(positionSerDes: SerDes<number>): SerDes<RotationCurveKey>
		if rotationCurveKeyCache[positionSerDes] then
			return rotationCurveKeyCache[positionSerDes]
		end

		local codec = cframe(positionSerDes)
		local pushrealloc, pop = codec.ser, codec.des

		local rot: SerDes<RotationCurveKey> = {
			ser = function(cursor, key)
				enumitem(Enum.KeyInterpolationMode).ser(cursor, key.Interpolation)
				pushrealloc(cursor, key.Value)
				tryrealloc(cursor, 4)
				pushf4(cursor, key.Time)
			end,

			des = function(cursor)
				return RotationCurveKey.new(
					popf4(cursor),
					pop(cursor),
					enumitem(Enum.KeyInterpolationMode).des(cursor) :: Enum.KeyInterpolationMode
				)
			end,
		}
		rotationCurveKeyCache[positionSerDes] = rot
		return rot
	end
end

if TweenInfo ~= nil then
	local tweenInfoCache: SerDes<TweenInfo> = {
		ser = function(cursor, info)
			tryrealloc(cursor, 9)
			pushf4(cursor, info.DelayTime)
			pushf4(cursor, info.Time)
			local repeats = info.RepeatCount
			pushbool(cursor, info.Reverses, repeats < 0)
			pushvlqrealloc(cursor, math.abs(repeats))
			enumitem(Enum.EasingDirection).ser(cursor, info.EasingDirection)
			enumitem(Enum.EasingStyle).ser(cursor, info.EasingStyle)
		end,

		des = function(cursor)
			local easing = enumitem(Enum.EasingStyle).des(cursor) :: Enum.EasingStyle
			local direction = enumitem(Enum.EasingDirection).des(cursor) :: Enum.EasingDirection
			local repeats = popvlq(cursor)
			local reverses, endless = popbool(cursor)
			if endless then
				repeats = -repeats
			end
			local duration = popf4(cursor)
			local delayTime = popf4(cursor)
			return TweenInfo.new(duration, easing, direction, repeats, reverses, delayTime)
		end,
	}
	function Squash.TweenInfo()
		return tweenInfoCache
	end
end

if UDim ~= nil then
	local udimCache = newcache()
	function Squash.UDim(serdes: SerDes<number>): SerDes<UDim>
		if udimCache[serdes] then
			return udimCache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local udim: SerDes<UDim> = {
			ser = function(cursor, u)
				pushrealloc(cursor, u.Offset)
				pushrealloc(cursor, u.Scale)
			end,

			des = function(cursor)
				return UDim.new(pop(cursor), pop(cursor))
			end,
		}

		udimCache[serdes] = udim
		return udim
	end
end

if UDim2 ~= nil then
	local udim2Cache = newcache()
	function Squash.UDim2(serdes: SerDes<number>): SerDes<UDim2>
		if udim2Cache[serdes] then
			return udim2Cache[serdes]
		end

		local pushrealloc, pop = serdes.ser, serdes.des

		local udim2: SerDes<UDim2> = {
			ser = function(cursor, u)
				local x, y = u.X, u.Y
				pushrealloc(cursor, y.Offset)
				pushrealloc(cursor, y.Scale)
				pushrealloc(cursor, x.Offset)
				pushrealloc(cursor, x.Scale)
			end,

			des = function(cursor)
				return UDim2.new(pop(cursor), pop(cursor), pop(cursor), pop(cursor))
			end,
		}

		udim2Cache[serdes] = udim2
		return udim2
	end
end

if Vector2int16 ~= nil then
	local vector2int16Cache: SerDes<Vector2int16> = {
		ser = function(cursor, v)
			tryrealloc(cursor, 4)
			pushi2(cursor, v.Y)
			pushi2(cursor, v.X)
		end,

		des = function(cursor)
			return Vector2int16.new(popi2(cursor), popi2(cursor))
		end,
	}
	function Squash.Vector2int16(): SerDes<Vector2int16>
		return vector2int16Cache
	end
end

if Vector3int16 ~= nil then
	local vector3int16Cache: SerDes<Vector3int16> = {
		ser = function(cursor, v)
			tryrealloc(cursor, 6)
			pushi2(cursor, v.Z)
			pushi2(cursor, v.Y)
			pushi2(cursor, v.X)
		end,

		des = function(cursor)
			return Vector3int16.new(popi2(cursor), popi2(cursor), popi2(cursor))
		end,
	}
	function Squash.Vector3int16(): SerDes<Vector3int16>
		return vector3int16Cache
	end
end

return Squash
