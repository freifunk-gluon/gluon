local prefix4 = require('gluon.site').prefix4()

if prefix4 then
	bridge_rule('local_forward', 'ether type ip udp dport 67 return')
	bridge_rule('local_forward', 'ip saddr ' .. prefix4 .. ' return')
end
