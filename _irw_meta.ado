*! _irw_meta 0.2.0  15dec2026  Item Response Warehouse
*! Make sure a cached copy of one irw_meta table exists and is fresh, and return
*! its path. Downloads only when the cache is missing or older than maxage() days.
*!
*! Under irw_use_version the copy is irw_meta at the pinned tag, cached under its
*! own name (metadata__v95_0.dta) so it never stands in for, or is replaced by,
*! another version. A released version does not change, so it is never stale.
*!
*! NOTE: when it does download, it replaces the data in memory. Callers that must
*! not disturb the user's data wrap the call in preserve/restore.
program define _irw_meta, rclass
	version 15.0
	syntax , Table(string) [ Force MAXAGE(integer 7) ]

	_irw_cachedir, subdir(meta)
	local dir `"`r(dir)'"'
	local sep "`r(sep)'"
	_irw_dsref, dataset(irw_meta)
	local ptag "`r(tag)'"
	local stem "`table'"
	if "`ptag'" != "" local stem "`table'__`ptag'"
	local dta   `"`dir'`sep'`stem'.dta"'
	local stamp `"`dir'`sep'`stem'.stamp"'

	local stale = 1
	capture confirm file `"`dta'"'
	if _rc == 0 & "`force'" == "" & "`ptag'" != "" {
		local stale = 0
	}
	else if _rc == 0 & "`force'" == "" {
		capture confirm file `"`stamp'"'
		if _rc == 0 {
			tempname sh
			local fetched ""
			capture {
				file open `sh' using `"`stamp'"', read text
				file read `sh' fetched
				file close `sh'
			}
			capture file close `sh'
			if "`fetched'" != "" {
				local age = date("`c(current_date)'", "DMY") - date("`fetched'", "DMY")
				if `age' < . & `age' >= 0 & `age' <= `maxage' local stale = 0
			}
		}
	}

	if `stale' {
		tempfile csv
		capture _irw_get, dataset(irw_meta) table(`table') file(`"`csv'"')
		if _rc {
			capture confirm file `"`dta'"'
			if _rc == 0 {
				if "`ptag'" != "" {
					di as txt "note: could not re-download the `table' catalogue;" ///
						" using the cached copy of irw_meta `ptag'"
				}
				else {
					di as txt "note: could not refresh the `table' catalogue; using the" ///
						" cached copy from `fetched'"
				}
				return scalar stale = 0
				return local path `"`dta'"'
				exit
			}
			if "`ptag'" != "" {
				di as err "could not download the `table' catalogue at irw_meta `ptag'" ///
					" (IRW version $IRW_PIN_VERSION)"
				di as err "{p 4 4 2}It may not have existed yet at that version.{p_end}"
			}
			else di as err "could not download the `table' catalogue, and no cached copy exists"
			exit 601
		}
		* biblio carries BibTeX with embedded newlines inside quoted fields.
		* maxquotedrows() is Stata 16 and later; under 15 bindquote(strict) already
		* spans newlines, with no row cap to raise.
		local qrows ""
		if c(stata_version) >= 16 local qrows "maxquotedrows(200000)"
		quietly import delimited using `"`csv'"', clear varnames(1) ///
			bindquote(strict) `qrows' encoding(utf-8)
		char _dta[irw_table] "`table'"
		char _dta[irw_meta_version] "`ptag'"
		char _dta[irw_fetched] "`c(current_date)'"
		quietly save `"`dta'"', replace

		tempname wh
		file open `wh' using `"`stamp'"', write text replace
		file write `wh' "`c(current_date)'" _n
		file close `wh'
	}

	return scalar stale = `stale'
	return local path `"`dta'"'
end
