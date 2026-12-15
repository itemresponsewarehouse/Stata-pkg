*! _irw_dsref 0.2.0  15dec2026  Item Response Warehouse
*! How to name one Redivis dataset in a URL, honouring the session's IRW version
*! pin (see irw_use_version). Private helper: every URL the package builds goes
*! through here, so the pin has exactly one place to take effect.
*!
*! Unpinned: r(ref) is the dataset itself, which Redivis reads as its latest
*! release. Pinned: r(ref) is dataset:tag, with the tag written as Redivis wants
*! it in a reference (v95.0 -> v95_0). A dataset the pinned IRW version did not
*! contain is an error, or with nofail r(ok) = 0: reading today's release instead
*! would mix current data into a run meant to reproduce an old one.
program define _irw_dsref, rclass
	version 15.0
	syntax , Dataset(string) [ NOFail ]

	if "$IRW_PIN_VERSION" == "" {
		return local ref "`dataset'"
		return local tag ""
		return scalar ok = 1
		exit
	}

	local dsl "$IRW_PIN_DS"
	local tgl "$IRW_PIN_TAGS"
	local p : list posof "`dataset'" in dsl
	if `p' == 0 {
		return local ref ""
		return local tag ""
		return scalar ok = 0
		if "`nofail'" != "" exit
		di as err "datapages.`dataset' had no release at IRW version $IRW_PIN_VERSION," ///
			" which this session is pinned to"
		di as err "{p 4 4 2}Run {bf:irw_reset_version} to return to the current release.{p_end}"
		exit 601
	}

	local tag : word `p' of `tgl'
	local tag : subinstr local tag "." "_", all
	return local ref "`dataset':`tag'"
	return local tag "`tag'"
	return scalar ok = 1
end
