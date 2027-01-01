extends RefCounted
## AES-GCM with a 256-bit key, a 12-byte nonce and a 16-byte tag: the same sealing the browser game does with WebCrypto,
## so both can read each other's messages. Godot brings AES itself; the checking sum (GHASH) is done here.

var _aes := AESContext.new()
var _key: PackedByteArray
var _th := PackedInt64Array()      # for every place of a byte in a block and every value of it: that byte times H, upper half
var _tl := PackedInt64Array()      # .. lower half
const M63 := 0x7FFFFFFFFFFFFFFF

func _init(key: PackedByteArray) -> void:
	_key = key
	var z := PackedByteArray(); z.resize(16)
	var hb := _ecb(z); var h := _be(hb, 0); var l := _be(hb, 8)
	_th.resize(4096); _tl.resize(4096)
	var R: int = 0xE1 << 56
	for i in 16:
		for j in 8:
			var b := 0x80 >> j; _th[i * 256 + b] = h; _tl[i * 256 + b] = l
			var carry := l & 1
			l = ((l >> 1) & M63) | ((h & 1) << 63); h = (h >> 1) & M63
			if carry: h ^= R
		for b in range(1, 256):
			var low := b & -b
			if low != b: _th[i * 256 + b] = _th[i * 256 + (b ^ low)] ^ _th[i * 256 + low]; _tl[i * 256 + b] = _tl[i * 256 + (b ^ low)] ^ _tl[i * 256 + low]

static func _be(b: PackedByteArray, o: int) -> int:
	return (b[o] << 56) | (b[o + 1] << 48) | (b[o + 2] << 40) | (b[o + 3] << 32) | (b[o + 4] << 24) | (b[o + 5] << 16) | (b[o + 6] << 8) | b[o + 7]

func _ecb(blocks: PackedByteArray) -> PackedByteArray:
	_aes.start(AESContext.MODE_ECB_ENCRYPT, _key); var out := _aes.update(blocks); _aes.finish(); return out

## the checking sum over the sealed text (no extra data), already mixed with the first key block
func _tag(c: PackedByteArray, n: int, j0: PackedByteArray) -> PackedByteArray:
	var h := 0; var l := 0; var full := n >> 4
	for k in full + 2:
		var o := k * 16; var xh := 0; var xl := 0
		if k < full: xh = h ^ _be(c, o); xl = l ^ _be(c, o + 8)
		elif k == full:
			if n & 15 == 0: continue
			var last := PackedByteArray(); last.resize(16)
			for i in n & 15: last[i] = c[o + i]
			xh = h ^ _be(last, 0); xl = l ^ _be(last, 8)
		else: xh = h; xl = l ^ (n * 8)
		h = 0; l = 0
		for i in 8:
			var a := i * 256 + ((xh >> (56 - 8 * i)) & 255); h ^= _th[a]; l ^= _tl[a]
			a = (8 + i) * 256 + ((xl >> (56 - 8 * i)) & 255); h ^= _th[a]; l ^= _tl[a]
	var e := _ecb(j0); var out := PackedByteArray(); out.resize(16)
	for i in 8: out[i] = ((h >> (56 - 8 * i)) & 255) ^ e[i]; out[8 + i] = ((l >> (56 - 8 * i)) & 255) ^ e[8 + i]
	return out

func _stream(iv: PackedByteArray, n: int) -> PackedByteArray:
	var blocks := (n + 15) >> 4; var ctr := PackedByteArray(); ctr.resize(blocks * 16)
	for k in blocks:
		var o := k * 16; var c := k + 2
		for i in 12: ctr[o + i] = iv[i]
		ctr[o + 12] = (c >> 24) & 255; ctr[o + 13] = (c >> 16) & 255; ctr[o + 14] = (c >> 8) & 255; ctr[o + 15] = c & 255
	return _ecb(ctr) if blocks else PackedByteArray()

static func _j0(iv: PackedByteArray) -> PackedByteArray:
	var j := PackedByteArray(); j.resize(16)
	for i in 12: j[i] = iv[i]
	j[15] = 1; return j

## nonce (12 bytes) + sealed text + tag (16 bytes), as the browser game sends it
func seal(plain: PackedByteArray) -> PackedByteArray:
	var iv := Crypto.new().generate_random_bytes(12); var n := plain.size(); var ks := _stream(iv, n)
	var c := PackedByteArray(); c.resize(n)
	for i in n: c[i] = plain[i] ^ ks[i]
	var out := PackedByteArray(); out.append_array(iv); out.append_array(c); out.append_array(_tag(c, n, _j0(iv))); return out

## the text again, or an empty array when the message was not made with this key or was changed on the way
func open(b: PackedByteArray) -> PackedByteArray:
	var n := b.size() - 28
	if n < 0: return PackedByteArray()
	var iv := b.slice(0, 12); var c := b.slice(12, 12 + n); var t := _tag(c, n, _j0(iv)); var bad := 0
	for i in 16: bad |= t[i] ^ b[12 + n + i]
	if bad: return PackedByteArray()
	var ks := _stream(iv, n); var p := PackedByteArray(); p.resize(n)
	for i in n: p[i] = c[i] ^ ks[i]
	return p
