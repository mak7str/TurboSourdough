local Wobble = {}

-- Explicit regulation variables.
Wobble.wobrate = 1.8  -- wobble amount/amplitude
Wobble.wobspeed = 2.5 -- wobble animation speed
Wobble.wobseed = 1.0  -- wobble seed/offset
Wobble.wobphase = 0   -- wobble phase (advance with dt * wobspeed)

function Wobble.update(dt)
	Wobble.wobphase = Wobble.wobphase + dt * Wobble.wobspeed
end

function Wobble.offset(t, seed)
	local s = seed or Wobble.wobseed
	return math.sin((t * 11.0 + s) * 3.7 + Wobble.wobphase) * Wobble.wobrate
end

return Wobble
