-- Lune has no base64 of its own.
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local digit = {}
for i = 1, 64 do
	digit[ALPHABET:byte(i)] = i - 1
end
return function(text: string): buffer
	local body = text:gsub("=", "")
	local out = buffer.create(#body * 3 // 4)
	local bits, held, at = 0, 0, 0
	for i = 1, #body do
		held = bit32.bor(bit32.lshift(held, 6), digit[body:byte(i)])
		bits += 6
		if bits >= 8 then
			bits -= 8
			buffer.writeu8(out, at, bit32.extract(held, bits, 8))
			held = if bits > 0 then bit32.extract(held, 0, bits) else 0
			at += 1
		end
	end
	return out
end
