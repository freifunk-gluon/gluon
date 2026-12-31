bridge_rule('input', 'iifname "bat0" icmpv6 type nd-router-solicit counter drop')
bridge_rule('output', 'oifname "bat0" icmpv6 type nd-router-advert counter drop')
