bridge_rule('multicast_out_icmpv6', 'icmpv6 type echo-request return')
bridge_rule('multicast_out_icmpv6', 'icmpv6 type 139 return comment "ICMP Node Information Query"')
bridge_rule('multicast_out_icmpv6', 'accept')
