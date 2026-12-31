bridge_rule('forward', 'icmpv6 type nd-router-solicit jump out_only')
bridge_rule('output', 'icmpv6 type nd-router-solicit jump out_only')

bridge_rule('forward', 'icmpv6 type nd-router-advert jump in_only')
bridge_rule('input', 'icmpv6 type nd-router-advert jump in_only')
