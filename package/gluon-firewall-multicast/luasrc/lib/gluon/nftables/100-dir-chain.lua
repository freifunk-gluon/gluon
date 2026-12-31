bridge_chain('in_only')
bridge_chain('out_only')

-- multicast_in is jumped to from the prerouting chain, which runs at
-- dstnat priority (like the ebtables nat table), so IGMP/MLD can be
-- dropped before the bridge multicast snooping processes it
bridge_chain('multicast_in')
bridge_chain('multicast_in_icmpv6')

bridge_chain('multicast_out')
bridge_chain('multicast_out_icmpv6')
