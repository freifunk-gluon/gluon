local sysconfig = require 'gluon.sysconfig'
local site = require 'gluon.site'
local util = require 'gluon.util'

local unistd = require 'posix.unistd'

local iwinfo = require 'iwinfo'

local M = {}

function M.find_phy(config)
	return iwinfo.nl80211.phyname(config['.name'])
end

local function get_addresses(radio)
	local phy = M.find_phy(radio)
	if not phy then
		return function() end
	end

	return io.lines('/sys/class/ieee80211/' .. phy .. '/addresses')
end

local function get_wlan_mac_from_driver(radio, vif)
	local primary = sysconfig.primary_mac:lower()

	local addresses = {}
	for address in get_addresses(radio) do
		if address:lower() ~= primary then
			table.insert(addresses, address)
		end
	end

	-- Make sure we have at least 4 addresses
	if #addresses < 4 then
		return nil
	end

	return addresses[vif+1]
end

-- Returns the UCI band name of a frequency in MHz
local function get_band(mhz)
	if mhz >= 2400 and mhz < 2500 then
		return '2g'
	elseif mhz >= 4900 and mhz < 5925 then
		return '5g'
	elseif mhz >= 5925 and mhz <= 7125 then
		return '6g'
	end
end

-- Returns the channel numbers the radio supports in its configured band
--
-- The freqlist contains the channels of all bands of the phy, and channel
-- numbers are only unique within a band
function M.supported_channels(radio)
	local phy = M.find_phy(radio)
	local channels = {}
	for _, chan in ipairs(iwinfo.nl80211.freqlist(phy)) do
		if get_band(chan.mhz) == radio.band then
			table.insert(channels, chan.channel)
		end
	end
	return channels
end

function M.supports_channel(radio, channel)
	return util.contains(M.supported_channels(radio), channel) ~= false
end

-- Returns true if the radio supports at least one channel of a space-separated
-- list of channels and channel ranges as in outdoor_chanlist, e.g.
-- '100-116 132-140'
local function supports_chanlist(radio, chanlist)
	local channels = M.supported_channels(radio)
	for first, last in chanlist:gmatch('(%d+)%-?(%d*)') do
		first = tonumber(first)
		last = tonumber(last) or first
		for _, channel in ipairs(channels) do
			if channel >= first and channel <= last then
				return true
			end
		end
	end
	return false
end

-- Returns true if a 5 GHz radio can be used in outdoor mode, i.e. if the site
-- does not restrict the outdoor channels or the radio supports one of them
function M.has_outdoor_channel(radio)
	local chanlist = site.wifi5.outdoor_chanlist()
	-- The site check accepts a blank list, which does not restrict the channels
	return not chanlist or not chanlist:match('%S') or supports_chanlist(radio, chanlist)
end

local radio_mac_offsets = {
	client = 0,
	mesh = 1,
	owe = 2,
	wan_radio = 3,
}

function M.get_wlan_mac(func, index, radio)
	local offset = radio_mac_offsets[func]
	if offset == nil then
		return nil
	end
	if radio then
		local addr = get_wlan_mac_from_driver(radio, offset)
		if addr then
			return addr
		end
	end

	return util.generate_mac(4*index + offset)
end

-- Iterate over all radios defined in UCI calling
-- f(radio, index, site.wifiX) for each radio found while passing
--  site.wifi24 for 2.4 GHz devices, site.wifi5 for 5 GHz ones
--  and site.wifi6 for 6 GHz devices
function M.foreach_radio(uci, f)
	local radios = {}

	uci:foreach('wireless', 'wifi-device', function(radio)
		table.insert(radios, radio)
	end)

	for index, radio in ipairs(radios) do
		local band = radio.band

		-- radio index is zero-based
		if band == '2g' then
			f(radio, index-1, site.wifi24)
		elseif band == '5g' then
			f(radio, index-1, site.wifi5)
		elseif band == '6g' then
			f(radio, index-1, site.wifi6)
		end
	end
end

function M.preserve_channels(uci)
	return uci:get_bool('gluon', 'wireless', 'preserve_channels')
end

function M.device_supports_wpa3()
	return unistd.access('/lib/gluon/features/wpa3')
end

function M.device_supports_mfp(uci)
	local supports_mfp = true

	if not M.device_supports_wpa3() then
		return false
	end

	uci:foreach('wireless', 'wifi-device', function(radio)
		local phy = M.find_phy(radio)
		local phypath = '/sys/kernel/debug/ieee80211/' .. phy .. '/'

		if not util.file_contains_line(phypath .. 'hwflags', 'MFP_CAPABLE') then
			supports_mfp = false
			return false
		end
	end)

	return supports_mfp
end

function M.device_uses_wlan(uci)
	local ret = false

	uci:foreach('wireless', 'wifi-device', function()
		ret = true
		return false
	end)

	return ret
end

function M.device_uses_band(uci, band)
	local ret = false

	uci:foreach('wireless', 'wifi-device', function(radio)
		if radio.band == band then
			ret = true
			return false
		end
	end)

	return ret
end

function M.radio_roles(uci, radio)
	return uci:get_list('gluon', 'band_' .. radio.band, 'role')
end

function M.is_radio_disabled(uci, radio)
	return uci:get_bool('wireless', radio['.name'], 'disabled')
end

function M.is_outdoor(uci)
	return uci:get_bool('gluon', 'wireless', 'outdoor')
end

return M
