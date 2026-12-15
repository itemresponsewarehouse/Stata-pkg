*! irw_use_version 0.2.0  15dec2026  Item Response Warehouse
*! Read the whole warehouse as one IRW version held it, for the rest of the
*! session. The Stata counterpart of irw_use_version() in R and
*! irw.use_version() in Python, reading the same manifest.
program define irw_use_version, rclass
	version 15.0
	syntax [anything(name=ver id="IRW version")] [, Date(string) Quietly ]

	local ver = trim(`"`ver'"')
	if "`ver'" != "" & `"`date'"' != "" {
		di as err "give an IRW version number or date(), not both"
		exit 198
	}

	* Fetched each time rather than shipped with the package: it is rewritten as
	* datasets are published, and a copy from install time would not know the
	* newest versions. Same URL the R and Python packages read.
	local url "https://raw.githubusercontent.com/ben-domingue/irw/main/metadata/version_manifest.tsv"
	tempfile mf
	capture quietly copy "`url'" `"`mf'"', replace
	if _rc {
		di as err "could not download the IRW version manifest"
		di as err `"{p 4 4 2}URL: `url'{p_end}"'
		di as err "{p 4 4 2}Check your internet connection and try again.{p_end}"
		exit 631
	}

	_irw_pin_select using `"`mf'"', version(`ver') date(`"`date'"')
	local sel       = r(version)
	local asof      = r(asof)
	local nbracket  = r(bracketed)
	local npinned   = r(ndatasets)
	local nbad      = r(unreadable)
	local released  "`r(released)'"
	local dsl       "`r(datasets)'"
	local tgl       "`r(tags)'"

	* Cached shard lists and catalogues belong to the current release; the
	* pinned ones are cached under their own names, so nothing is erased.
	global IRW_SHARDS ""

	di as txt ""
	di as txt "Reading IRW version " as res "`sel'" as txt " (released `released')" ///
		" for this session: " as res "`npinned'" as txt " dataset" ///
		cond(`npinned' == 1, "", "s") " pinned."
	if "`quietly'" == "" {
		local k = 0
		foreach d of local dsl {
			local ++k
			local g : word `k' of `tgl'
			di as txt "  `d'" _col(32) as res "`g'"
		}
	}
	if `nbad' > 0 {
		di as err "{p}warning: `nbad' row(s) of the manifest for this version carry a" ///
			" version tag this package does not recognise; those datasets cannot be read" ///
			" in this session. Update the package.{p_end}"
	}
	if `nbracket' > 0 {
		if `asof' {
			di as err "{p}warning: this is approximate. `nbracket' of `npinned' pins rest" ///
				" on a release date that Redivis overwrote, so for those the version tag may" ///
				" be wrong as well: a later release could already have been live. Cite an" ///
				" IRW version number rather than a date.{p_end}"
		}
		else {
			di as txt "{p}note: `nbracket' of `npinned' release dates are approximate" ///
				" (Redivis overwrote them). The pins are exact; only their dates are" ///
				" lower bounds.{p_end}"
		}
	}
	di as txt "{p}Cite {bf:IRW version `sel'}. {bf:irw_reset_version} returns to the current" ///
		" release.{p_end}"

	return scalar version   = `sel'
	return scalar ndatasets = `npinned'
	return scalar bracketed = `nbracket'
	return local released "`released'"
	return local datasets "`dsl'"
	return local tags "`tgl'"
end
