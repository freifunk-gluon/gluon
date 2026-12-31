local M = {}

local function to_keys(t)
	local ret = {}
	for _, v in ipairs(t) do
		ret[v] = true
	end
	return ret
end

local function collect_keys(t)
	local ret = {}
	for v in pairs(t) do
		table.insert(ret, v)
	end
	return ret
end

local function eval_files(files, funcs)
	for _, file in ipairs(files) do
		local f, err = loadfile(file)
		if not f then
			error('Failed to parse feature definition: ' .. err)
		end
		setfenv(f, funcs)
		f()
	end
end

local function check_deprecated(old, new)
	assert(
		type(old) == 'string' and type(new) == 'string',
		'Incorrect use of deprecated(): pass the old and the new feature name')
end

-- Returns the feature renames declared with deprecated(old, new) as a
-- table mapping old to new names. They are applied to the site's feature
-- list before negations are resolved, so 'old' and '-new' cancel out.
function M.get_renames(files)
	local renames = {}
	local funcs = {}

	function funcs._()
		return false
	end

	function funcs.feature() end
	function funcs.when() end

	function funcs.deprecated(old, new)
		check_deprecated(old, new)
		renames[old] = new
	end

	eval_files(files, funcs)

	return renames
end

-- Warn only once per name, not for every device
local warned_renames = {}

-- renames (from get_renames()) also applies to _() checks in feature
-- definition files, so feeds still using an old name keep working
function M.get_packages(files, features, renames)
	renames = renames or {}
	local enabled_features = to_keys(features)
	local handled_features = {}
	local packages = {}

	local funcs = {}

	local function add_pkgs(pkgs)
		for _, pkg in ipairs(pkgs or {}) do
			packages[pkg] = true
		end
	end

	function funcs._(feature)
		local new = renames[feature]
		if new then
			if not warned_renames[feature] then
				io.stderr:write(string.format(
					"WARNING: a feature definition file checks the renamed feature '%s'. "
					.. "Please change it to '%s'.\n",
					feature, new))
				warned_renames[feature] = true
			end
			feature = new
		end

		return enabled_features[feature] ~= nil
	end

	function funcs.feature(feature, pkgs)
		assert(
			type(feature) == 'string',
			'Incorrect use of feature(): pass a feature name without _ as first argument')

		if enabled_features[feature] then
			handled_features[feature] = true
			add_pkgs(pkgs)
		end

	end

	function funcs.when(cond, pkgs)
		assert(
			type(cond) == 'boolean',
			'Incorrect use of when(): pass a locical expression of _-prefixed strings as first argument')

		if cond then
			add_pkgs(pkgs)
		end
	end

	-- Renames are applied by the caller (see get_renames())
	funcs.deprecated = check_deprecated

	eval_files(files, funcs)

	-- Handle default packages
	for _, feature in ipairs(features) do
		if not handled_features[feature] then
			packages['gluon-' .. feature] = true
		end
	end

	return collect_keys(packages)
end

return M
