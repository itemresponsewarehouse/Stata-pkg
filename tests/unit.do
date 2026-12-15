*! unit.do -- offline checks of the irw Stata package
*!
*! No network, no Redivis, no downloads, no account. Runs in seconds.
*!
*! This exists because the first two review passes over this package each found
*! a bug that was fatal on every table, and both would have been caught here in
*! one second. The endpoint tests in tests/test_endpoints.py check Redivis, not
*! this code; tests/smoke.do checks this code but needs the network. This file
*! is the cheap middle: run it first, and run it after any edit.
*!
*! To run:  do tests/unit.do        (from a checkout)
*!          do unit.do              (from inside tests/)
*!
*! Needs one companion file, tests/fixtures/backticks.json. net install does
*! not ship the tests, so if you fetched this do-file on its own, fetch that
*! one too and leave it beside this file or in a fixtures/ next to it:
*!   https://raw.githubusercontent.com/itemresponsewarehouse/Stata-pkg/main/tests/fixtures/backticks.json
*!
*! Note on the ck calls: the condition is wrapped in `=(...)' so that Stata
*! evaluates it to 0 or 1 BEFORE ck is called. Passing the bare expression does
*! not work -- args splits on spaces and parentheses do not protect it, which
*! aborts with r(132).

clear all
set more off
version 15.0

capture confirm file "_irw_json.ado"
if _rc == 0 adopath ++ "`c(pwd)'"
capture confirm file "../_irw_json.ado"
if _rc == 0 adopath ++ ".."

program define ck
	args ok label got
	if `ok' {
		di as txt "  ok    " "`label'"
	}
	else {
		di as err "  FAIL  " "`label'" cond("`got'" == "", "", "  (got: `got')")
		global UNIT_FAILS = ${UNIT_FAILS} + 1
	}
end
global UNIT_FAILS = 0

di as txt "{hline 66}"
di as txt "irw unit checks (offline) -- Stata " c(stata_version) " " c(flavor)
di as txt "maxvar = " c(maxvar) ", flavour ceiling " c(max_k_theory)
di as txt "{hline 66}"

*----------------------------------------------------------------------
* 1. _irw_json, against files shaped like Redivis's actual replies.
*    The live properties reply is one compact line with NO trailing
*    newline, so that is the first case.
*----------------------------------------------------------------------
di as txt _n "1. _irw_json"

tempfile j1 j2 j3 j4
tempname fh

file open `fh' using "`j1'", write text replace
file write `fh' `"{"kind":"table","name":"demo","numRows":19920,"numBytes":1111536,"variableCount":6,"hash":"0e417df0","qualifiedReference":"datapages.irw:v1_0.demo"}"'
file close `fh'

_irw_json using "`j1'", key(numRows)
ck `=(`"`r(value)'"' == "19920")' "numRows from an unterminated line" `"`r(value)'"'

_irw_json using "`j1'", key(numBytes)
ck `=(`"`r(value)'"' == "1111536")' "numBytes" `"`r(value)'"'

_irw_json using "`j1'", key(variableCount)
ck `=(`"`r(value)'"' == "6")' "variableCount" `"`r(value)'"'

_irw_json using "`j1'", key(hash) string
ck `=(`"`r(value)'"' == "0e417df0")' "hash, as a string" `"`r(value)'"'

_irw_json using "`j1'", key(qualifiedReference) string
ck `=(`"`r(value)'"' == "datapages.irw:v1_0.demo")' "qualifiedReference" `"`r(value)'"'

_irw_json using "`j1'", key(notAKeyAtAll)
ck `=(r(found) == 0)' "a missing key reports found = 0" "`r(found)'"

* with a trailing newline
file open `fh' using "`j2'", write text replace
file write `fh' `"{"numRows":42,"hash":"zz"}"' _n
file close `fh'
_irw_json using "`j2'", key(numRows)
ck `=(`"`r(value)'"' == "42")' "numRows with a trailing newline" `"`r(value)'"'

* pretty-printed, with a space after the colon, as a 404 body is
file open `fh' using "`j3'", write text replace
file write `fh' "{" _n `"  "status": 404,"' _n `"  "error": "not_found""' _n "}" _n
file close `fh'
_irw_json using "`j3'", key(status)
ck `=(`"`r(value)'"' == "404")' "a numeric key with a space after the colon" `"`r(value)'"'
_irw_json using "`j3'", key(error) string
ck `=(`"`r(value)'"' == "not_found")' "a string key with a space after the colon" `"`r(value)'"'

* Backticks and quotes in the file must not be expanded as macro references.
* irw_meta.tags really does carry a description that quotes column names in
* backticks, and it aborted every command that read that table with r(198).
*
* This fixture is a file in the repo rather than written from here, because
* Stata expands backticks in the line it is parsing: writing this JSON from a
* do-file aborts with r(198) at the write itself, before _irw_json ever reads
* the file. Reported by Mridul Joshi in Stata-pkg#1, against every Stata tried.
local fixdir ""
capture confirm file "tests/fixtures/backticks.json"
if _rc == 0 local fixdir "tests/fixtures"
if "`fixdir'" == "" {
	capture confirm file "fixtures/backticks.json"
	if _rc == 0 local fixdir "fixtures"
}
if "`fixdir'" == "" {
	capture confirm file "backticks.json"
	if _rc == 0 local fixdir "."
}
ck `=("`fixdir'" != "")' "the backticks fixture is on disk" "looked in tests/fixtures, fixtures and ."
if "`fixdir'" != "" {
	copy "`fixdir'/backticks.json" "`j4'", replace
	_irw_json using "`j4'", key(numRows)
	ck `=(`"`r(value)'"' == "6497")' "a description full of backticks does not abort the read" `"`r(value)'"'
	_irw_json using "`j4'", key(hash) string
	ck `=(`"`r(value)'"' == "ab12")' "and a key after it still parses" `"`r(value)'"'
}

*----------------------------------------------------------------------
* 2. _irw_cachedir
*----------------------------------------------------------------------
di as txt _n "2. _irw_cachedir"

_irw_cachedir, subdir(unittest)
local ud `"`r(dir)'"'
local sep "`r(sep)'"
ck `=(`"`ud'"' != "")' "returns a directory" `"`ud'"'

tempname probe
capture file open `probe' using `"`ud'`sep'write_probe.txt"', write text replace
local openrc = _rc
capture file close `probe'
capture erase `"`ud'`sep'write_probe.txt"'
ck `=(`openrc' == 0)' "the directory exists and is writable" "rc `openrc'"

*----------------------------------------------------------------------
* 3. irw_wide, on synthetic long data with item names Stata cannot use
*    as variable names
*----------------------------------------------------------------------
di as txt _n "3. irw_wide"

tempfile keyf
clear
quietly set obs 4
quietly gen str4 id = "p" + string(_n)
quietly expand 3
bysort id: gen byte k = _n
quietly gen str44 item = "an_item_name_far_longer_than_32_chars_" + string(k)
quietly gen byte resp = mod(_n, 2)
quietly gen byte cov_age = 30 + _n
quietly drop k

irw_wide, key("`keyf'") replace
ck `=(_N == 4)' "one row per respondent" "`=_N'"

* NOT describe + r(k): r(k) counts every variable in the dataset, id included.
capture unab rv : resp*
local nrv : word count `rv'
ck `=(`nrv' == 3)' "one variable per item" "`nrv'"

local l1 : variable label resp1
ck `=(`"`l1'"' != "")' "the item name survives as a variable label" `"`l1'"'
ck `=(strpos(`"`l1'"', "an_item_name_far_longer") == 1)' "and it is the full name" `"`l1'"'

capture confirm variable item
ck `=(_rc != 0)' "item is gone (reshape cannot carry it)" ""

capture confirm variable cov_age
ck `=(_rc != 0)' "the covariate was dropped, with a note" ""

preserve
	quietly use "`keyf'", clear
	ck `=(_N == 3)' "the key has one row per item" "`=_N'"
	capture confirm variable variable
	local a = _rc
	capture confirm variable item
	local b = _rc
	ck `=(`a' == 0 & `b' == 0)' "the key maps variable <-> item" ""
restore

*----------------------------------------------------------------------
* 4. irw_long round trip
*----------------------------------------------------------------------
di as txt _n "4. irw_long"

irw_long, key("`keyf'")
ck `=(_N == 12)' "every response comes back" "`=_N'"
capture confirm variable item
ck `=(_rc == 0)' "item names are restored from the key" ""
quietly levelsof item, local(its)
local nits : word count `its'
ck `=(`nits' == 3)' "three distinct items" "`nits'"

*----------------------------------------------------------------------
* 5. The refusals. These are supposed to fail, with a specific code.
*----------------------------------------------------------------------
di as txt _n "5. refusals"

clear
quietly set obs 4
quietly gen str4 id = "p1"
quietly gen str6 item = "i1"
quietly gen byte resp = 1
capture irw_wide
ck `=(_rc == 459)' "duplicate id-item pairs are refused, not collapsed" "rc `=_rc'"

clear
quietly set obs 3
quietly gen str4 id = "p" + string(_n)
quietly gen byte resp1 = 1
quietly gen byte resp2 = 0
quietly gen byte resp_total = 1
capture irw_long
ck `=(_rc == 198)' "a stray resp* variable stops irw_long" "rc `=_rc'"

clear
quietly set obs 2
quietly gen byte notid = 1
capture irw_wide
ck `=(_rc == 111)' "a missing id column is reported" "rc `=_rc'"

*----------------------------------------------------------------------
* 6. The variable-limit guard. This cannot be exercised against a real
*    warehouse table without one holding more items than maxvar, so it
*    is done here by lowering maxvar instead.
*----------------------------------------------------------------------
di as txt _n "6. the variable-limit guard"

local oldmax = c(maxvar)
clear
capture set maxvar 2048
if _rc {
	di as txt "  skip  maxvar is fixed on this flavour of Stata"
}
else {
	quietly set obs 2100
	quietly gen str4 id = "p1"
	quietly gen str12 item = "i" + string(_n)
	quietly gen byte resp = mod(_n, 2)
	capture irw_wide
	ck `=(_rc == 1000)' "more items than maxvar allows is refused before reshaping" "rc `=_rc'"
	clear
	capture set maxvar `oldmax'
}

*----------------------------------------------------------------------
* 7. Version pinning (irw_use_version). The manifest is written here
*    rather than shipped, since it holds no backticks; the selection and
*    the URL references are checked without touching the network.
*----------------------------------------------------------------------
di as txt _n "7. version pinning"

irw_reset_version
tempfile mf
file open `fh' using "`mf'", write text replace
file write `fh' "irw_version" _tab "irw_released_at" _tab "dataset" _tab "redivis_tag" _tab "redivis_released_at" _tab "precision" _tab "redivis_released_before" _n
file write `fh' "1" _tab "2024-01-01T00:00:00Z" _tab "item_response_warehouse" _tab "v1.0" _tab "2024-01-01T00:00:00Z" _tab "bracketed" _tab "2024-01-20T00:00:00Z" _n
file write `fh' "1" _tab "2024-01-01T00:00:00Z" _tab "irw_meta" _tab "v1.0" _tab "2024-01-01T00:00:00Z" _tab "bracketed" _tab "2024-01-20T00:00:00Z" _n
file write `fh' "2" _tab "2024-02-01T00:00:00Z" _tab "item_response_warehouse" _tab "v1.1" _tab "2024-02-01T00:00:00Z" _tab "exact" _tab "" _n
file write `fh' "2" _tab "2024-02-01T00:00:00Z" _tab "item_response_warehouse_2" _tab "v1.0" _tab "2024-02-01T00:00:00Z" _tab "exact" _tab "" _n
file write `fh' "2" _tab "2024-02-01T00:00:00Z" _tab "irw_meta" _tab "v2.0" _tab "2024-02-01T00:00:00Z" _tab "exact" _tab "" _n
file write `fh' "2" _tab "2024-02-01T00:00:00Z" _tab "irw_conjoint" _tab "v3.4" _tab "2024-02-01T00:00:00Z" _tab "exact" _tab "" _n
file write `fh' "3" _tab "2024-03-01T12:00:00Z" _tab "item_response_warehouse" _tab "v1.1" _tab "2024-02-01T00:00:00Z" _tab "exact" _tab "" _n
file write `fh' "3" _tab "2024-03-01T12:00:00Z" _tab "item_response_warehouse_2" _tab "v1.1" _tab "2024-03-01T12:00:00Z" _tab "exact" _tab "" _n
file write `fh' "3" _tab "2024-03-01T12:00:00Z" _tab "item_response_warehouse_10" _tab "v1.0" _tab "2024-03-01T12:00:00Z" _tab "exact" _tab "" _n
file write `fh' "3" _tab "2024-03-01T12:00:00Z" _tab "irw_meta" _tab "v2.1" _tab "2024-03-01T12:00:00Z" _tab "exact" _tab "" _n
file write `fh' "3" _tab "2024-03-01T12:00:00Z" _tab "irw_conjoint" _tab "v3.4" _tab "2024-02-01T00:00:00Z" _tab "exact" _tab "" _n
file write `fh' "3" _tab "2024-03-01T12:00:00Z" _tab "irw_conjoint_2" _tab "v1.0" _tab "2024-03-01T12:00:00Z" _tab "exact" _tab "" _n
file write `fh' "3" _tab "2024-03-01T12:00:00Z" _tab "irw_text" _tab "latest" _tab "2024-03-01T12:00:00Z" _tab "exact" _tab "" _n
file close `fh'

_irw_dsref, dataset(irw_meta)
ck `=("`r(ref)'" == "irw_meta")' "unpinned, a dataset is named bare (its latest release)" "`r(ref)'"

* Data in memory must survive selection, which works inside preserve.
clear
quietly set obs 3
quietly gen byte keepme = 1

_irw_pin_select using "`mf'", version(2)
ck `=(r(version) == 2)' "version(2) selects IRW version 2" "`r(version)'"
ck `=(r(ndatasets) == 4)' "version 2 pins its 4 datasets" "`r(ndatasets)'"
ck `=(r(bracketed) == 0)' "version 2 has no approximate dates" "`r(bracketed)'"
ck `=(r(asof) == 0)' "a version number is not an as-of selection" "`r(asof)'"
ck `=("$IRW_PIN_VERSION" == "2")' "the pin is held in IRW_PIN_VERSION" "$IRW_PIN_VERSION"
ck `=(_N == 3 & c(k) == 1)' "the data in memory is untouched" "N `=_N', k `=c(k)'"

_irw_dsref, dataset(irw_meta)
ck `=("`r(ref)'" == "irw_meta:v2_0")' "a pinned reference is dataset:tag with an underscore" "`r(ref)'"
ck `=("`r(tag)'" == "v2_0")' "r(tag) is the Redivis form of the tag" "`r(tag)'"

_irw_dsref, dataset(irw_conjoint)
ck `=("`r(ref)'" == "irw_conjoint:v3_4")' "each dataset gets its own tag" "`r(ref)'"

capture _irw_dsref, dataset(irw_conjoint_2)
ck `=(_rc == 601)' "a dataset the version did not contain is refused" "rc `=_rc'"
_irw_dsref, dataset(irw_conjoint_2) nofail
ck `=(r(ok) == 0)' "nofail reports it as ok = 0 instead" "`r(ok)'"

_irw_shards
ck `=("`r(shards)'" == "item_response_warehouse_2 item_response_warehouse")' ///
	"pinned shards come from the pin, newest first" "`r(shards)'"

_irw_pin_select using "`mf'", version(3)
_irw_shards
ck `=("`r(shards)'" == "item_response_warehouse_10 item_response_warehouse_2 item_response_warehouse")' ///
	"shard 10 sorts before shard 2" "`r(shards)'"
_irw_shards, maxshards(5)
ck `=(strpos("`r(shards)'", "item_response_warehouse_10") == 1)' ///
	"a pinned shard above maxshards() is kept" "`r(shards)'"

_irw_pin_select using "`mf'", version(1)
ck `=(r(bracketed) == 2)' "approximate dates are counted" "`r(bracketed)'"

_irw_pin_select using "`mf'"
ck `=(r(version) == 3)' "no version means the newest" "`r(version)'"
ck `=(r(unreadable) == 1)' "a tag in an unknown form is counted" "`r(unreadable)'"
_irw_dsref, dataset(irw_text) nofail
ck `=(r(ok) == 0)' "and that dataset is blocked, not read at its latest release" "`r(ok)'"

_irw_pin_select using "`mf'", date(2024-02-15)
ck `=(r(version) == 2 & r(asof) == 1)' "date() picks the version live then" "`r(version)'"
_irw_pin_select using "`mf'", date(2024-03-01)
ck `=(r(version) == 2)' "a bare date is the start of that day (UTC)" "`r(version)'"
_irw_pin_select using "`mf'", date(2024-03-01 12:00:00)
ck `=(r(version) == 3)' "a time on that day reaches the noon release" "`r(version)'"
_irw_pin_select using "`mf'", date(2024-03-01T12:00:00Z)
ck `=(r(version) == 3)' "the manifest's own timestamp form is accepted" "`r(version)'"

capture _irw_pin_select using "`mf'", date(2023-12-01)
ck `=(_rc == 198)' "a date before the first version is refused" "rc `=_rc'"
capture _irw_pin_select using "`mf'", date(soon)
ck `=(_rc == 198)' "an unreadable date is refused" "rc `=_rc'"
capture _irw_pin_select using "`mf'", version(99)
ck `=(_rc == 198)' "a version that does not exist is refused" "rc `=_rc'"
capture _irw_pin_select using "`mf'", version(2.5)
ck `=(_rc == 198)' "a version must be a whole number" "rc `=_rc'"
capture _irw_pin_select using "`mf'", version(2) date(2024-02-15)
ck `=(_rc == 198)' "a version and a date together are refused" "rc `=_rc'"

tempfile badmf
file open `fh' using "`badmf'", write text replace
file write `fh' "version" _tab "released" _tab "dataset" _tab "tag" _n
file write `fh' "1" _tab "2024-01-01T00:00:00Z" _tab "irw_meta" _tab "v1.0" _n
file close `fh'
capture _irw_pin_select using "`badmf'", version(1)
ck `=(_rc == 459)' "a manifest with other columns is refused, not guessed at" "rc `=_rc'"

irw_reset_version
ck `=("$IRW_PIN_VERSION$IRW_PIN_DS$IRW_PIN_TAGS" == "")' "irw_reset_version clears the pin" "$IRW_PIN_VERSION"
_irw_dsref, dataset(irw_meta)
ck `=("`r(ref)'" == "irw_meta")' "and references are bare again" "`r(ref)'"
clear

*----------------------------------------------------------------------
di as txt _n "{hline 66}"
if ${UNIT_FAILS} == 0 di as result "UNIT CHECKS PASSED"
else di as err "UNIT CHECKS: ${UNIT_FAILS} failure(s)"
di as txt "{hline 66}"
