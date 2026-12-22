bridge_rule('multicast_in_icmpv6',
	'icmpv6 type { 131, 132, 143 } return comment "MLDv1 Report, MLDv1 Done, MLDv2 Report"')
