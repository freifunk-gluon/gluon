local uci = require('simple-uci').cursor()

local gw_mode = uci:get('network', 'gluon_bat0', 'gw_mode')

if gw_mode ~= 'server' then
	bridge_rule('forward', 'ether type ip udp dport 67 jump out_only')
	bridge_rule('output', 'ether type ip udp dport 67 jump out_only')

	bridge_rule('forward', 'ether type ip udp dport 68 jump in_only')
	bridge_rule('input', 'ether type ip udp dport 68 jump in_only')
end
