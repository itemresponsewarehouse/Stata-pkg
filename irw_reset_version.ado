*! irw_reset_version 0.2.0  15dec2026  Item Response Warehouse
*! Lift the pin set by irw_use_version: back to the current release.
program define irw_reset_version
	version 15.0
	syntax

	local was "$IRW_PIN_VERSION"
	global IRW_PIN_VERSION  ""
	global IRW_PIN_RELEASED ""
	global IRW_PIN_DS       ""
	global IRW_PIN_TAGS     ""
	global IRW_SHARDS       ""

	if "`was'" == "" di as txt "no IRW version was pinned; reading the current release"
	else di as txt "unpinned IRW version `was'; reading the current release"
end
