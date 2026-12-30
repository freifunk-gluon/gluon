-- Unit tests for the 5 GHz channel selection in gluon.wireless.channels
--
-- Run from the repository root: lua5.1 tests/wireless-channels.lua

package.path = 'package/gluon-core/luasrc/usr/lib/lua/?.lua;' .. package.path

local channels = require 'gluon.wireless.channels'

-- Returns the 20 MHz channels of the given ranges, e.g. radio(36, 64, 100, 144)
local function radio(...)
	local ranges = { ... }
	local ret = {}
	for i = 1, #ranges, 2 do
		for channel = ranges[i], ranges[i + 1], 4 do
			table.insert(ret, channel)
		end
	end
	return ret
end

local FULL = radio(36, 64, 100, 144, 149, 165)
local LOW = radio(36, 64)
local HIGH = radio(100, 144, 149, 165)
local MID = radio(100, 144)
local SRD = radio(149, 165)

local DUALBAND = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 }
for _, channel in ipairs(FULL) do
	table.insert(DUALBAND, channel)
end

local REVERSED = {}
for _, channel in ipairs(FULL) do
	table.insert(REVERSED, 1, channel)
end

-- Expected results are written as '<channels> @ <width>'. The channels are '*'
-- if the radio is not restricted. A radio without a usable channel gives 'nil'.
-- The result is compared as a string. On Lua 5.3 and newer, a float width or
-- channel therefore fails the comparison. Lua 5.1 cannot tell them apart.
local function format_result(result)
	if result == nil then
		return 'nil'
	end
	local list = result.channels and table.concat(result.channels, ' ') or '*'
	return list .. ' @ ' .. result.width
end

local ALL_DFS = '100 104 108 112 116 120 124 128 132 136 140'
local TWO_80 = '100 104 108 112 116 120 124 128'
local RANK_DFS_20 = '100 104 108 112 116 132 136 140'
local RANK_DFS_40 = '100 104 108 112 132 136'

-- Each case: name, regdom, outdoor, chanlist, supported channels, width, expected
local cases = {
	-- ETSI, outdoor, with chanlist
	{ 'site list is not ranked at 20 MHz', 'DE', true, '100-140', HIGH, 20, ALL_DFS .. ' @ 20' },
	{ 'site list keeps complete 40 MHz channels only', 'DE', true, '100-140', HIGH, 40,
		TWO_80 .. ' 132 136 @ 40' },
	{ 'site list keeps both 80 MHz channels', 'DE', true, '100-140', HIGH, 80, TWO_80 .. ' @ 80' },
	{ 'site list allows 160 MHz', 'DE', true, '100-140', HIGH, 160, TWO_80 .. ' @ 160' },
	{ 'gap in the site list removes the incomplete 80 MHz channel', 'DE', true, '100-116 132-140', HIGH, 80,
		'100 104 108 112 @ 80' },
	{ 'width narrows from 160 to 80 MHz', 'DE', true, '100-116 132-140', HIGH, 160, '100 104 108 112 @ 80' },
	{ 'gap in the site list removes incomplete 40 MHz channels', 'DE', true, '100-116 132-140', HIGH, 40,
		'100 104 108 112 132 136 @ 40' },
	{ 'single channels narrow 40 MHz to 20 MHz', 'DE', true, '100 108 132', HIGH, 40, '100 108 132 @ 20' },
	{ 'single channels narrow 80 MHz to 20 MHz', 'DE', true, '100 108 132', HIGH, 80, '100 108 132 @ 20' },
	{ 'no fallback outside the site list for a 36-64 radio', 'DE', true, '100-140', LOW, 80, 'nil' },
	{ 'no fallback outside the site list for a 149-165 radio', 'DE', true, '100-140', SRD, 80, 'nil' },
	{ 'listed indoor-only channels are removed outdoors at 20 MHz', 'DE', true, '36-48 100-112', FULL, 20,
		'100 104 108 112 @ 20' },
	{ 'listed indoor-only channels are removed outdoors at 80 MHz', 'DE', true, '36-48 100-112', FULL, 80,
		'100 104 108 112 @ 80' },
	{ 'site list with indoor-only channels leaves nothing outdoors', 'DE', true, '36-64', FULL, 80, 'nil' },
	{ 'listed channel 144 is removed and narrows the width', 'DE', true, '132-144', HIGH, 80, '132 136 @ 40' },
	{ 'site list with channel 144 alone leaves nothing', 'DE', true, '144', HIGH, 20, 'nil' },
	{ 'listed SRD channels are used next to DFS channels', 'DE', true, '100-112 149-161', HIGH, 80,
		'100 104 108 112 149 153 157 161 @ 80' },
	{ 'site list with weather radar channels only is used', 'DE', true, '120-128', HIGH, 40, '124 128 @ 40' },

	-- ETSI, outdoor, without chanlist
	{ 'outdoor ranking at 20 MHz', 'DE', true, nil, HIGH, 20, RANK_DFS_20 .. ' @ 20' },
	{ 'outdoor ranking at 80 MHz', 'DE', true, nil, HIGH, 80, '100 104 108 112 @ 80' },
	{ 'outdoor ranking skips indoor-only channels', 'DE', true, nil, FULL, 80, '100 104 108 112 @ 80' },
	{ 'outdoor ranking leaves nothing for a 36-64 radio', 'DE', true, nil, LOW, 80, 'nil' },
	{ 'outdoor ranking uses SRD channels as last choice', 'DE', true, nil, SRD, 80, '149 153 157 161 @ 80' },

	-- ETSI, indoor, without chanlist
	{ 'indoor ranking prefers 36-48 at 20 MHz', 'DE', false, nil, FULL, 20, '36 40 44 48 @ 20' },
	{ 'indoor ranking prefers 36-48 at 80 MHz', 'DE', false, nil, FULL, 80, '36 40 44 48 @ 80' },
	{ 'indoor ranking narrows 160 MHz to stay on 36-48', 'DE', false, nil, LOW, 160, '36 40 44 48 @ 80' },
	{ 'indoor ranking uses 52-64 without 36-48', 'DE', false, nil, radio(52, 64, 100, 144), 80, '52 56 60 64 @ 80' },
	{ 'indoor ranking of a 100-165 radio at 20 MHz', 'DE', false, nil, HIGH, 20, RANK_DFS_20 .. ' @ 20' },
	{ 'indoor ranking of a 100-165 radio at 40 MHz', 'DE', false, nil, HIGH, 40, RANK_DFS_40 .. ' @ 40' },
	{ 'indoor ranking of a 100-165 radio at 80 MHz', 'DE', false, nil, HIGH, 80, '100 104 108 112 @ 80' },
	{ 'indoor ranking of a 100-165 radio at 160 MHz', 'DE', false, nil, HIGH, 160, '100 104 108 112 @ 80' },
	{ 'ranking narrows the width to avoid the weather radar channels', 'DE', false, nil, radio(116, 128), 80,
		'116 @ 20' },
	{ 'ranking uses the weather radar channels without a better one', 'DE', false, nil, radio(120, 128), 80,
		'124 128 @ 40' },
	{ 'indoor ranking of a 149-165 radio at 20 MHz', 'DE', false, nil, SRD, 20, '149 153 157 161 165 @ 20' },
	{ 'indoor ranking of a 149-165 radio at 80 MHz', 'DE', false, nil, SRD, 80, '149 153 157 161 @ 80' },
	{ 'weather radar channels are ranked above SRD channels', 'DE', false, nil, radio(120, 128, 149, 165), 20,
		'120 124 128 @ 20' },
	{ 'SRD channels extend to 173', 'DE', false, nil, radio(149, 173), 20, '149 153 157 161 165 169 173 @ 20' },
	{ 'channel 144 alone is not usable in the EU', 'DE', false, nil, { 144 }, 20, 'nil' },
	{ 'radio without channels has no usable channel', 'DE', false, nil, {}, 20, 'nil' },
	{ 'width between two channel widths is rounded down', 'DE', false, nil, FULL, 100, '36 40 44 48 @ 80' },
	{ 'width below 20 MHz gives 20 MHz channels', 'DE', false, nil, FULL, 10, '36 40 44 48 @ 20' },

	-- ETSI, indoor, with chanlist
	{ 'indoor site list is not ranked', 'DE', false, '36-64 100-112', FULL, 80,
		'36 40 44 48 52 56 60 64 100 104 108 112 @ 80' },

	-- Other ETSI regulatory domains
	{ 'AT uses the ETSI ranking', 'AT', false, nil, FULL, 80, '36 40 44 48 @ 80' },
	{ 'CH removes listed indoor-only channels outdoors', 'CH', true, '36-48 100-112', FULL, 80,
		'100 104 108 112 @ 80' },

	-- Other regulatory domains
	{ 'non-ETSI site list does not bond unsupported channels', 'US', true, '100-140', radio(100, 116), 80,
		'100 104 108 112 @ 80' },
	{ 'non-ETSI 80 MHz channel is incomplete without listed 144', 'US', true, '100-140', MID, 80, TWO_80 .. ' @ 80' },
	{ 'non-ETSI site list may contain 144', 'US', true, '100-144', MID, 80, ALL_DFS .. ' 144 @ 80' },
	{ 'non-ETSI site list is strict indoors as well', 'US', false, '100-140', MID, 80, TWO_80 .. ' @ 80' },
	{ 'non-ETSI site list may contain 36-48 outdoors', 'US', true, '36-48', FULL, 80, '36 40 44 48 @ 80' },
	{ 'non-ETSI site list narrows the width', 'US', true, '149-153 165', FULL, 80, '149 153 @ 40' },
	{ 'non-ETSI radio without a listed channel is disabled', 'US', true, '36-48', HIGH, 80, 'nil' },
	{ 'non-ETSI radio is not restricted without a list outdoors', 'US', true, nil, FULL, 80, '* @ 80' },
	{ 'non-ETSI radio is not restricted without a list indoors', 'US', false, nil, HIGH, 160, '* @ 160' },
	{ 'GB does not use the ETSI table', 'GB', false, nil, HIGH, 20, '* @ 20' },

	-- Site list format
	{ 'empty site list allows no channel', 'DE', true, '', FULL, 20, 'nil' },
	{ 'blank site list allows no channel', 'US', true, '  ', FULL, 20, 'nil' },
	{ 'additional whitespace in the site list is ignored', 'DE', true, '  100-104   132 ', HIGH, 20,
		'100 104 132 @ 20' },
	{ 'invalid groups of the site list are ignored', 'DE', true, 'foo 100- -104 108', HIGH, 20, '108 @ 20' },
	{ 'descending range of the site list is empty', 'DE', true, '112-100', HIGH, 20, 'nil' },
	{ 'overlapping ranges of the site list give each channel once', 'DE', true, '100-108 104-112 100', HIGH, 80,
		'100 104 108 112 @ 80' },
	{ 'order of the site list does not matter', 'DE', true, '132 100', HIGH, 20, '100 132 @ 20' },
	{ 'adjacent channels of different 40 MHz channels are not bonded', 'DE', true, '104-108', HIGH, 40,
		'104 108 @ 20' },

	-- Supported channels
	{ 'order of the supported channels does not matter', 'DE', true, '100-140', REVERSED, 80, TWO_80 .. ' @ 80' },
}

local count, failed = 0, 0

local function check(name, expected, actual)
	count = count + 1
	-- An error is a failure even if both values come from the module
	if actual ~= expected or actual:match('^error: ') then
		failed = failed + 1
		print('FAIL: ' .. name)
		print('  expected: ' .. expected)
		print('  actual:   ' .. actual)
	end
end

-- Calls channels.select() and returns the result as text, using the given
-- format function. An error is returned as text as well, so that check()
-- reports it with the name of the case and the remaining cases still run.
local function select_formatted(format, supported, opts)
	local ok, ret = pcall(function()
		return format(channels.select(supported, opts))
	end)
	return ok and ret or 'error: ' .. tostring(ret)
end

local function select_channels(supported, regdom, outdoor, chanlist, width)
	return select_formatted(format_result, supported, {
		regdom = regdom,
		width = width,
		outdoor = outdoor,
		chanlist = chanlist,
	})
end

for _, case in ipairs(cases) do
	-- The chanlist may be nil, so the fields are accessed by index
	local name, regdom, outdoor, chanlist = case[1], case[2], case[3], case[4]
	local supported, width, expected = case[5], case[6], case[7]

	check(name, expected, select_channels(supported, regdom, outdoor, chanlist, width))
end

-- 2.4 GHz channels in the supported list do not change any result
for _, regdom in ipairs({ 'DE', 'US' }) do
	for _, outdoor in ipairs({ true, false }) do
		for _, width in ipairs({ 20, 40, 80, 160 }) do
			for _, chanlist in ipairs({ false, '100-140', '36-48 100-112' }) do
				local list = chanlist or nil
				local name = string.format('2.4 GHz channels are ignored (%s, %s, list %s, %d MHz)',
					regdom, outdoor and 'outdoor' or 'indoor', list or 'none', width)
				check(name,
					select_channels(FULL, regdom, outdoor, list, width),
					select_channels(DUALBAND, regdom, outdoor, list, width))
			end
		end
	end
end

-- The width is appended to the hwmode to build the htmode
local function format_htmode(result)
	return result and 'HE' .. result.width or 'nil'
end

for _, width in ipairs({ 20, 40, 80, 160 }) do
	local expected = 'HE' .. string.format('%d', width)
	for _, regdom in ipairs({ 'DE', 'US' }) do
		check('width is an integer with a list (' .. regdom .. ', ' .. expected .. ')', expected,
			select_formatted(format_htmode, FULL, {
				regdom = regdom, width = width, outdoor = true, chanlist = '100-140',
			}))
	end
	check('width is an integer without a list (US, ' .. expected .. ')', expected,
		select_formatted(format_htmode, FULL, { regdom = 'US', width = width }))
end

print(string.format('%d checks, %d failed', count, failed))
if failed > 0 then
	os.exit(1)
end
