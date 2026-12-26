bridge_rule('forward', 'ether type ip6 udp dport 547 jump out_only')
bridge_rule('output', 'ether type ip6 udp dport 547 jump out_only')

bridge_rule('forward', 'ether type ip6 udp dport 546 jump in_only')
bridge_rule('input', 'ether type ip6 udp dport 546 jump in_only')
