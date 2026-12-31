-- Packets not on br-client fall through and return unfiltered

bridge_rule('in_only', 'ibrname "br-client" iifname { "bat0", "local-port" } return')
bridge_rule('in_only', 'ibrname "br-client" counter drop')

bridge_rule('out_only', 'obrname "br-client" oifname { "bat0", "local-port" } return')
bridge_rule('out_only', 'obrname "br-client" counter drop')
