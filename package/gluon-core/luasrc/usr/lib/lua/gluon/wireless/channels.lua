-- Channel selection for 5 GHz radios that run with channel 'auto', either in
-- outdoor mode or because the radio does not support the site channel
--
-- hostapd compares its chanlist with the primary channel only, both in ACS and
-- after a radar detection. It may therefore use a bonded channel that covers
-- 20 MHz channels outside the chanlist. To avoid this, the lists returned by
-- this module consist of complete bonded channels.
--
-- The regulatory data reported by the kernel is not suitable for the channel
-- selection. Some drivers apply a regulatory domain of their own (e.g. ath10k
-- may use the one from its EEPROM), the CAC time of the weather radar channels
-- depends on the driver, and the regulatory domain active during an upgrade
-- may differ from site.regdom. The rules below are therefore taken from
-- wireless-regdb and ETSI EN 301 893 directly.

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

-- Channel 144 (5710 - 5730 MHz) has no tier. It crosses the band edge at
-- 5725 MHz. EN 301 893 V2.1.1 does not define it, its last channel is 140. The
-- kernel combines the rules on both sides of the edge and allows the channel
-- with DFS and 25 mW. This is worse than any other channel, and a bonded
-- channel such as 132-144 would contain 20 MHz channels with different limits.

local function is_indoor_tier(tier)
	return tier == TIER_INDOOR or tier == TIER_INDOOR_DFS
end

-- Channel widths in MHz, from widest to narrowest
local WIDTHS = { 160, 80, 40, 20 }

-- Range of channel numbers covered by a channel of the given width. Adjacent
-- channel numbers are 5 MHz apart. The table avoids a division, which would
-- yield a float on Lua 5.3 and newer.
local CHANNEL_SPAN = { [160] = 32, [80] = 16, [40] = 8, [20] = 4 }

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

	local span = CHANNEL_SPAN[width]
	local first = channel - (channel - base) % span

	local channels = {}
	for member = first, first + span - 1, 4 do
		table.insert(channels, member)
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

-- Returns a table with the channels of all complete bonded channels at the
-- widest width up to max_width that has at least one, together with that
-- width, or nil if there is no usable channel. 20 MHz is always tried.
local function widest_usable_segments(candidates, max_width, usable)
	for _, width in ipairs(WIDTHS) do
		if width <= max_width or width == 20 then
			local channels = usable_segments(candidates, width, usable)
			if #channels > 0 then
				return { channels = channels, width = width }
			end
		end
	end

	return nil
end

-- Selects the channels a 5 GHz radio with channel 'auto' may pick from
--
-- supported: channels supported by the radio
-- opts.regdom: the regulatory domain
-- opts.width: the maximum channel width in MHz
-- opts.outdoor: true if the radio must not use indoor-only channels
-- opts.chanlist: the channels allowed by the site in the hostapd format, or
--   nil if the site does not limit the channels
--
-- Returns nil if the radio has no usable channel. Otherwise, returns a table
-- with the fields channels (sorted list of 20 MHz channels, or nil if the radio
-- may pick any channel it supports) and width (the channel width in MHz).
--
-- In the ETSI regulatory domains, channels without a tier are never usable, and
-- indoor-only channels are not usable outdoors.
--
-- A chanlist is a strict limit in all regulatory domains. The tiers do not
-- rank its channels, so the site decides which channels are in the pool.
--
-- Without a chanlist, the channels of the best tier are selected in the ETSI
-- regulatory domains, even if this needs a smaller width. Other regulatory
-- domains have no tiers, so the radio is not restricted.
function M.select(supported, opts)
	local etsi = etsi_regdoms[opts.regdom]

	if not opts.chanlist and not etsi then
		return { width = opts.width }
	end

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

	if opts.chanlist then
		local listed = parse_chanlist(opts.chanlist)
		return widest_usable_segments(supported, opts.width, function(channel)
			return usable(channel) and listed(channel)
		end)
	end

	for tier = TIER_INDOOR, TIER_SRD do
		local selection = widest_usable_segments(supported, opts.width, function(channel)
			return usable(channel) and channel_tiers[channel] <= tier
		end)
		if selection then
			return selection
		end
	end

	return nil
end

return M
