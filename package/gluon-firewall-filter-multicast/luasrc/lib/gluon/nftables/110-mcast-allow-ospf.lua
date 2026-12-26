bridge_rule('multicast_out', 'ip protocol 89 return comment "OSPF"')
bridge_rule('multicast_out', 'ether type ip6 meta l4proto 89 return comment "OSPF"')
