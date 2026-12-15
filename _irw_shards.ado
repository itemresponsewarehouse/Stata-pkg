*! _irw_shards 0.2.0  15dec2026  Item Response Warehouse
*! The core shard list, discovered rather than hard-coded: Redivis caps a dataset
*! at 1000 tables, so the warehouse grows a new shard every so often and a baked-in
*! list silently stops seeing the newest tables. Probe upwards until a shard 404s.
*! Newest first, which is the resolution order the R and Python clients use.
*! Under irw_use_version the list is the shards that IRW version contained, read
*! from the pin rather than probed, so a shard opened later is not a candidate.
program define _irw_shards, rclass
	version 15.0
	syntax [, Force MAXShards(integer 30) ]

	if "$IRW_PIN_VERSION" != "" {
		* Every core shard in the pin, however high its number, newest first.
		local dsl "$IRW_PIN_DS"
		local top = 1
		foreach d of local dsl {
			if regexm("`d'", "^item_response_warehouse_([0-9]+)$") {
				local top = max(`top', real(regexs(1)))
			}
		}
		local list ""
		forvalues k = `top'(-1)2 {
			local p : list posof "item_response_warehouse_`k'" in dsl
			if `p' > 0 local list "`list' item_response_warehouse_`k'"
		}
		local p : list posof "item_response_warehouse" in dsl
		if `p' > 0 local list "`list' item_response_warehouse"
		local list = trim("`list'")
		return local shards "`list'"
		exit
	}

	if "$IRW_SHARDS" != "" & "`force'" == "" {
		return local shards "$IRW_SHARDS"
		exit
	}

	local list "item_response_warehouse"
	forvalues k = 2/`maxshards' {
		tempfile p
		local gone = 1
		forvalues try = 1/2 {
			capture quietly copy ///
				"https://redivis.com/api/v1/datasets/datapages.item_response_warehouse_`k'" ///
				`"`p'"', replace
			if _rc == 0 {
				local gone = 0
				continue, break
			}
		}
		if `gone' continue, break
		local list "item_response_warehouse_`k' `list'"
	}

	global IRW_SHARDS "`list'"
	return local shards "`list'"
end
