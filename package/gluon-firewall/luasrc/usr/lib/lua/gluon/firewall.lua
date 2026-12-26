-- Rule fragments in /lib/gluon/nftables/*.lua describe both the bridge
-- table (bridge_* functions, loaded by /etc/init.d/gluon-firewall) and
-- firewall4 includes (include(), set up by /lib/gluon/upgrade/800-firewall).
-- Each of the two runs every fragment, providing only its own functions.

local glob = require 'posix.glob'

local M = {}

M.dir = '/lib/gluon/nftables'

local api = {
	'include',
	'bridge_chain',
	'bridge_rule',
	'bridge_table',
	'bridge_include_rule',
	'bridge_include_table',
}

function M.nft_path(name)
	return M.dir .. '/' .. name .. '.nft'
end

function M.read_nft(name)
	local f = assert(io.open(M.nft_path(name), 'rb'))
	local content = f:read('*a')
	f:close()
	return content
end

function M.load_fragments(funcs)
	local env = {}
	for _, name in ipairs(api) do
		env[name] = funcs[name] or function() end
	end
	setmetatable(env, { __index = _G })

	-- The numbered file name prefixes define the rule order, so sort
	-- explicitly instead of relying on the glob implementation
	local paths = glob.glob(M.dir .. '/*.lua', 0) or {}
	table.sort(paths)

	for _, path in ipairs(paths) do
		local f = assert(loadfile(path))
		setfenv(f, setmetatable({}, { __index = env }))
		f()
	end
end

return M
