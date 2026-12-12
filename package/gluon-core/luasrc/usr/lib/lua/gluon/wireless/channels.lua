-- Channel selection for 5 GHz radios that cannot use the site channel
--
-- The regulatory data reported by the kernel is not suitable for this. Some
-- drivers apply a regulatory domain of their own (e.g. ath10k may use the one
-- from its EEPROM), the CAC time of the weather radar channels depends on the
-- driver, and the regulatory domain active during an upgrade may differ from
-- site.regdom. The rules below are therefore taken from wireless-regdb and
-- ETSI EN 301 893 directly.

local M = {}

-- Regulatory domains whose 5 GHz rules in wireless-regdb 2026.09.03 match the
-- harmonised EU/CEPT rules:
--   5150 - 5250 MHz: 200 mW, NO-OUTDOOR
--   5250 - 5350 MHz: 100 mW, NO-OUTDOOR, DFS
--   5470 - 5725 MHz: 500 mW, DFS
--   5725 - 5875 MHz: 25 mW (short range devices, ETSI EN 300 440)
local etsi_regdoms = {}
for _, regdom in ipairs({
	'AD', 'AL', 'AT', 'BA', 'BE', 'BG', 'CH', 'CY', 'CZ', 'DE', 'DK', 'EE', 'ES',
	'FI', 'FR', 'GR', 'HU', 'IE', 'IS', 'IT', 'LI', 'LT', 'LU', 'LV', 'MC', 'MD',
	'ME', 'MK', 'MT', 'NL', 'NO', 'PL', 'PT', 'RO', 'SE', 'SI', 'SK',
}) do
	etsi_regdoms[regdom] = true
end

-- Usability tiers of the 20 MHz channels in the ETSI regulatory domains,
-- from best to worst
local TIER_INDOOR = 1     -- no DFS, indoor only
local TIER_INDOOR_DFS = 2 -- DFS with 1 min CAC, indoor only
local TIER_DFS = 3        -- DFS with 1 min CAC
local TIER_WEATHER = 4    -- DFS with 10 min CAC (weather radars, 5600 - 5650 MHz)
local TIER_SRD = 5        -- 25 mW

local channel_tiers = {}

local function set_tier(first, last, tier)
	for channel = first, last, 4 do
		channel_tiers[channel] = tier
	end
end

set_tier(36, 48, TIER_INDOOR)
set_tier(52, 64, TIER_INDOOR_DFS)
set_tier(100, 116, TIER_DFS)
set_tier(120, 128, TIER_WEATHER)
set_tier(132, 140, TIER_DFS)
set_tier(149, 173, TIER_SRD)

local function is_indoor_tier(tier)
	return tier == TIER_INDOOR or tier == TIER_INDOOR_DFS
end

function M.is_etsi(regdom)
	return etsi_regdoms[regdom] == true
end

-- Returns a predicate that tells if a channel is part of a chanlist given in
-- the hostapd format, e.g. '100-116 132-140'
local function parse_chanlist(chanlist)
	local ranges = {}

	for group in chanlist:gmatch('%S+') do
		local from, to = group:match('^(%d+)-(%d+)$')
		if not from then
			from = group:match('^(%d+)$')
			to = from
		end
		if from then
			table.insert(ranges, { tonumber(from), tonumber(to) })
		end
	end

	return function(channel)
		for _, range in ipairs(ranges) do
			if channel >= range[1] and channel <= range[2] then
				return true
			end
		end
		return false
	end
end

-- Returns the 20 MHz channels of the bonded channel of the given width that
-- contains the channel. The bonded channels are aligned the same way as in
-- hostapd: 40 MHz channels start at 36, 44, ..., 80 MHz channels at 36, 52,
-- 100, 116, 132, 149, 165 and 160 MHz channels at 36, 100 and 149.
local function segment(channel, width)
	local base = 36
	if channel >= 149 then
		base = 149
	elseif channel >= 100 then
		base = 100
	end

	local count = width / 20
	local first = base + math.floor((channel - base) / (4 * count)) * 4 * count

	local channels = {}
	for i = 0, count - 1 do
		table.insert(channels, first + 4 * i)
	end
	return channels
end

-- Returns the sorted channels of all bonded channels of the given width
-- which consist of usable channels only
local function usable_segments(candidates, width, usable)
	local found = {}

	for _, candidate in ipairs(candidates) do
		local channels = segment(candidate, width)
		local complete = true
		for _, channel in ipairs(channels) do
			if not usable(channel) then
				complete = false
				break
			end
		end
		if complete then
			for _, channel in ipairs(channels) do
				found[channel] = true
			end
		end
	end

	local ret = {}
	for channel in pairs(found) do
		table.insert(ret, channel)
	end
	table.sort(ret)
	return ret
end

-- Returns the channels of the widest bonded channels up to the given width
-- which consist of usable channels only, together with that width
local function widest_usable_segments(candidates, max_width, usable)
	local width = 160
	while width > 20 and width > max_width do
		width = width / 2
	end

	while width >= 20 do
		local channels = usable_segments(candidates, width, usable)
		if #channels > 0 then
			return channels, width
		end
		width = width / 2
	end
end

-- Selects the channels a 5 GHz radio may pick from when it cannot use the
-- site channel.
--
-- supported: channels supported by the radio
-- opts.regdom: the regulatory domain
-- opts.width: the maximum channel width in MHz
-- opts.outdoor: true if the radio must use outdoor channels only
-- opts.chanlist: channels preferred by the site, in the hostapd format
--
-- Returns the list of channels and the channel width to use, or nil if no
-- channel is usable. The channels of the site chanlist are preferred over all
-- others. In the ETSI regulatory domains, the channels of the best usability
-- tier are selected, even if this needs a smaller width.
function M.select(supported, opts)
	local etsi = M.is_etsi(opts.regdom)

	local is_supported = {}
	for _, channel in ipairs(supported) do
		is_supported[channel] = true
	end

	local function usable(channel)
		if not is_supported[channel] then
			return false
		end
		if not etsi then
			return true
		end

		local tier = channel_tiers[channel]
		return tier ~= nil and not (opts.outdoor and is_indoor_tier(tier))
	end

	local function select_best(candidate)
		if not etsi then
			return widest_usable_segments(supported, opts.width, candidate)
		end

		for tier = TIER_INDOOR, TIER_SRD do
			local channels, width = widest_usable_segments(supported, opts.width, function(channel)
				return candidate(channel) and channel_tiers[channel] <= tier
			end)
			if channels then
				return channels, width
			end
		end
	end

	if opts.chanlist then
		local listed = parse_chanlist(opts.chanlist)
		local channels, width = select_best(function(channel)
			return usable(channel) and listed(channel)
		end)
		if channels then
			return channels, width
		end
	end

	if not etsi then
		return nil
	end

	return select_best(usable)
end

return M
