bridge_chain('radv_filter')

bridge_rule('forward', 'iifname "bat0" icmpv6 type nd-router-advert jump radv_filter')

-- Accept everything until the daemon has chosen a router; the daemon
-- replaces the chain content with 'ether saddr != <router> counter drop'
bridge_rule('radv_filter', 'accept')
