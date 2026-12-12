local script = 'package/gluon-client-bridge/luasrc/lib/gluon/upgrade/320-gluon-client-bridge-wireless'

local radios = {
	{['.name'] = 'radio0', band = '2g'},
	{['.name'] = 'radio1', band = '5g'},
	{['.name'] = 'radio2', band = '6g'},
}

local function run(test_case)
	local sections = {}
	local uci = {}

	function uci:get_bool(config, section, option)
		assert(config == 'gluon' and section == 'wireless' and option == 'owe_transition_mode',
			test_case.name .. ': unexpected UCI boolean lookup')

		local override = test_case.override
		if override == '1' or override == 'true' or override == 'yes' or override == 'on' then
			return true
		elseif override == '0' or override == 'false' or override == 'no' or override == 'off' then
			return false
		end
	end

	function uci:get(config, section, option)
		assert(config == 'wireless', test_case.name .. ': unexpected UCI config lookup')
		return sections[section] and sections[section][option]
	end

	function uci:section(_, _, name, values)
		sections[name] = values
	end

	function uci:set(_, section, option, value)
		sections[section][option] = value
	end

	function uci:save() end

	package.loaded['simple-uci'] = {cursor = function() return uci end}
	package.loaded['gluon.util'] = {contains = function() return true end}
	package.loaded['gluon.wireless'] = {
		foreach_radio = function(_, callback)
			for index, radio in ipairs(radios) do
				callback(radio, index - 1, {
					channel = function() return 1 end,
					ap = {
						ssid = function() return test_case.ssid end,
						owe_ssid = function() return test_case.owe_ssid end,
						owe_transition_mode = function() return test_case.defaults[index] end,
					},
				})
			end
		end,
		supports_channel = function() return true end,
		radio_roles = function() return {'client'} end,
		device_supports_mfp = function() return test_case.mfp end,
		get_wlan_mac = function() return test_case.mac and '02:00:00:00:00:01' end,
	}

	dofile(script)
	return sections
end

local function expect_equal(actual, expected, message)
	assert(actual == expected, message)
end

local function check_band(test_case, sections, index)
	local client = sections['client_radio' .. index]
	local owe = sections['owe_radio' .. index]
	local expected_client = test_case.client[index + 1]
	local expected_owe = test_case.owe[index + 1]
	local expected_transition = test_case.transition[index + 1]

	expect_equal(client ~= nil, expected_client, test_case.name .. ': client interface on radio ' .. index)
	expect_equal(owe ~= nil, expected_owe, test_case.name .. ': OWE interface on radio ' .. index)

	if client then
		expect_equal(client.owe_transition_ifname, expected_transition and 'owe' .. index or nil,
			test_case.name .. ': client transition link on radio ' .. index)
	end

	if owe then
		expect_equal(owe.owe_transition_ifname, expected_transition and 'client' .. index or nil,
			test_case.name .. ': OWE transition link on radio ' .. index)
		expect_equal(owe.hidden, expected_transition and '1' or nil,
			test_case.name .. ': OWE SSID visibility on radio ' .. index)
	end
end

local cases = {
	{
		name = 'site defaults',
		defaults = {true, false},
		mfp = true,
		ssid = 'open',
		owe_ssid = 'encrypted',
		mac = true,
		client = {true, true},
		owe = {true, true},
		transition = {true, false},
		owe_6g = true,
	},
	{
		name = 'node override enables both bands',
		override = '1',
		defaults = {false, false},
		mfp = true,
		ssid = 'open',
		owe_ssid = 'encrypted',
		mac = true,
		client = {true, true},
		owe = {true, true},
		transition = {true, true},
		owe_6g = true,
	},
	{
		name = 'node override disables both bands',
		override = '0',
		defaults = {true, true},
		mfp = true,
		ssid = 'open',
		owe_ssid = 'encrypted',
		mac = true,
		client = {true, true},
		owe = {true, true},
		transition = {false, false},
		owe_6g = true,
	},
	{
		name = 'invalid override falls back to site defaults',
		override = 'invalid',
		defaults = {true, false},
		mfp = true,
		ssid = 'open',
		owe_ssid = 'encrypted',
		mac = true,
		client = {true, true},
		owe = {true, true},
		transition = {true, false},
		owe_6g = true,
	},
	{
		name = 'MFP unsupported',
		override = '1',
		defaults = {false, false},
		mfp = false,
		ssid = 'open',
		owe_ssid = 'encrypted',
		mac = true,
		client = {true, true},
		owe = {false, false},
		transition = {false, false},
		owe_6g = false,
	},
	{
		name = 'OWE SSID missing',
		override = '1',
		defaults = {false, false},
		mfp = true,
		ssid = 'open',
		mac = true,
		client = {true, true},
		owe = {false, false},
		transition = {false, false},
		owe_6g = true,
	},
	{
		name = 'open SSID missing',
		override = '1',
		defaults = {false, false},
		mfp = true,
		owe_ssid = 'encrypted',
		mac = true,
		client = {false, false},
		owe = {true, true},
		transition = {false, false},
		owe_6g = false,
	},
	{
		name = 'wireless MAC missing',
		override = '1',
		defaults = {false, false},
		mfp = true,
		ssid = 'open',
		owe_ssid = 'encrypted',
		mac = false,
		client = {false, false},
		owe = {false, false},
		transition = {false, false},
		owe_6g = false,
	},
}

for _, test_case in ipairs(cases) do
	local sections = run(test_case)

	check_band(test_case, sections, 0)
	check_band(test_case, sections, 1)

	expect_equal(sections.client_radio2, nil, test_case.name .. ': no open client interface on 6 GHz')
	local owe_6g = sections.owe_radio2
	expect_equal(owe_6g ~= nil, test_case.owe_6g, test_case.name .. ': OWE-only interface on 6 GHz')
	if owe_6g then
		expect_equal(owe_6g.ssid, test_case.ssid, test_case.name .. ': 6 GHz SSID')
		expect_equal(owe_6g.hidden, nil, test_case.name .. ': 6 GHz SSID is not transition-hidden')
		expect_equal(owe_6g.owe_transition_ifname, nil, test_case.name .. ': no 6 GHz transition link')
	end
end

print('OWE transition configuration tests passed')
