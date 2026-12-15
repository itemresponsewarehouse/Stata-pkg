*! _irw_pin_select 0.2.0  15dec2026  Item Response Warehouse
*! Read a version manifest file, pick the rows for one IRW version, and set the
*! session pin. Private helper behind irw_use_version, split out so it can be
*! tested offline against a manifest on disk.
*!
*! The pin lives in four globals, cleared by irw_reset_version:
*!   IRW_PIN_VERSION   the IRW version number
*!   IRW_PIN_RELEASED  when that version was released (manifest timestamp)
*!   IRW_PIN_DS        the Redivis datasets it contains, space-separated
*!   IRW_PIN_TAGS      their version tags, as the manifest writes them (v95.0),
*!                     in the same order
*! A dataset absent from IRW_PIN_DS did not exist at that IRW version, and every
*! read of it is refused rather than allowed to fall through to today's release.
program define _irw_pin_select, rclass
	version 15.0
	syntax using/ [, VERsion(string) Date(string) ]

	local version = trim(`"`version'"')
	local date = trim(`"`date'"')
	if "`version'" != "" & `"`date'"' != "" {
		di as err "give an IRW version number or date(), not both"
		exit 198
	}
	if "`version'" != "" {
		capture confirm integer number `version'
		if _rc | real("`version'") < 1 {
			di as err `"an IRW version is a whole number, such as 829; got "`version'""'
			exit 198
		}
	}

	preserve
	quietly import delimited using `"`using'"', clear delimiters("\t") ///
		varnames(1) stringcols(_all) encoding(utf-8)

	* The manifest is written by the irw repository and read by an installed
	* package, so the two can drift. Guessing at renamed columns would give
	* plausible-looking wrong pins; refuse instead, as the R package does.
	local want "irw_version irw_released_at dataset redivis_tag redivis_released_at precision"
	unab have : _all
	local k = 0
	foreach w of local want {
		local ++k
		local h : word `k' of `have'
		if "`h'" != "`w'" {
			di as err "the IRW version manifest does not have the expected columns"
			di as err "{p 4 4 2}This package may be out of date; please report it at" ///
				" https://github.com/itemresponsewarehouse/Stata-pkg/issues{p_end}"
			exit 459
		}
	}

	tempvar v t
	quietly gen double `v' = real(irw_version)
	quietly summarize `v', meanonly
	if r(N) == 0 {
		di as err "the IRW version manifest is empty"
		exit 459
	}
	local vmin = r(min)
	local vmax = r(max)

	local asof = 0
	if "`version'" != "" {
		quietly count if `v' == `version'
		if r(N) == 0 {
			di as err "IRW has no version `version'. Released versions run from" ///
				" `vmin' to `vmax'."
			exit 198
		}
		local sel = `version'
	}
	else if `"`date'"' != "" {
		* Accept what someone would type: 2026-08-01, 2026-08-01 12:00,
		* 2026-08-01 12:00:00, or the manifest's own 2026-08-01T12:00:00Z.
		* A bare date means the start of that day, in UTC.
		local d = trim(subinstr(subinstr(`"`date'"', "T", " ", 1), "Z", "", 1))
		tempname when
		scalar `when' = clock(`"`d'"', "YMDhms")
		if missing(`when') scalar `when' = clock(`"`d'"', "YMDhm")
		if missing(`when') scalar `when' = clock(`"`d'"', "YMD")
		if missing(`when') scalar `when' = cofd(date(`"`d'"', "YMD"))
		if missing(`when') {
			di as err `"date() must be a date or time such as 2026-08-01 or"' ///
				`" 2026-08-01 12:00:00; got "`date'""'
			exit 198
		}
		quietly gen double `t' = clock(subinstr(subinstr(irw_released_at, ///
			"T", " ", 1), "Z", "", 1), "YMDhms")
		quietly summarize `v' if `t' <= `when', meanonly
		if r(N) == 0 {
			quietly summarize `t', meanonly
			di as err "IRW has no version from before " ///
				%tcCCYY-NN-DD r(min) "; the corpus did not exist yet."
			exit 198
		}
		local sel = r(max)
		local asof = 1
	}
	else {
		local sel = `vmax'
	}

	quietly keep if `v' == `sel'
	local released = irw_released_at[1]
	quietly count if precision == "bracketed"
	local nbracket = r(N)
	local nrows = _N

	local dsl ""
	local tgl ""
	local nbad = 0
	forvalues i = 1/`nrows' {
		local d = trim(dataset[`i'])
		local g = trim(redivis_tag[`i'])
		* A tag in a form we do not recognise must block reads of that dataset,
		* not fall through to the current release, so it is left out.
		if !regexm("`g'", "^v[0-9]+[._][0-9]+$") | "`d'" == "" {
			local ++nbad
			continue
		}
		local dsl "`dsl' `d'"
		local tgl "`tgl' `g'"
	}
	restore

	global IRW_PIN_VERSION  "`sel'"
	global IRW_PIN_RELEASED "`released'"
	global IRW_PIN_DS       = trim("`dsl'")
	global IRW_PIN_TAGS     = trim("`tgl'")

	return scalar version   = `sel'
	return scalar asof      = `asof'
	return scalar bracketed = `nbracket'
	return scalar ndatasets = `: word count `dsl''
	return scalar unreadable = `nbad'
	return local released "`released'"
	return local datasets = trim("`dsl'")
	return local tags = trim("`tgl'")
end
