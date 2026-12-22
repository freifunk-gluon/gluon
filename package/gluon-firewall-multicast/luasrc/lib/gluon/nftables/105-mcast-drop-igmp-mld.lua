local site = require 'gluon.site'

bridge_rule('multicast_in', 'igmp type membership-query counter drop')
bridge_rule('multicast_out', 'igmp type membership-query counter drop')

bridge_rule('multicast_in_icmpv6', 'icmpv6 type 130 counter drop comment "MLD Query"')
bridge_rule('multicast_out_icmpv6', 'icmpv6 type 130 counter drop comment "MLD Query"')

if site.mesh.filter_membership_reports(true) then
	bridge_rule('multicast_in', 'ip protocol igmp counter drop')
	bridge_rule('multicast_out', 'ip protocol igmp counter drop')

	bridge_rule('multicast_in_icmpv6',
		'icmpv6 type { 131, 132, 143 } counter drop comment "MLDv1 Report, MLDv1 Done, MLDv2 Report"')
	bridge_rule('multicast_out_icmpv6',
		'icmpv6 type { 131, 132, 143 } counter drop comment "MLDv1 Report, MLDv1 Done, MLDv2 Report"')
end
