{smcl}
{* *! version 0.2.0  15dec2026}{...}
{vieweralsosee "irw" "help irw"}{...}
{vieweralsosee "irw_cite" "help irw_cite"}{...}
{viewerjumpto "Syntax" "irw_use_version##syntax"}{...}
{viewerjumpto "Description" "irw_use_version##description"}{...}
{viewerjumpto "Remarks" "irw_use_version##remarks"}{...}
{viewerjumpto "Examples" "irw_use_version##examples"}{...}
{viewerjumpto "Stored results" "irw_use_version##results"}{...}

{title:Title}

{phang}
{bf:irw_use_version} {hline 2} Read the whole warehouse as one IRW version held it

{phang}
{bf:irw_reset_version} {hline 2} Return to the current release


{marker syntax}{...}
{title:Syntax}

{p 8 17 2}
{cmd:irw_use_version} [{it:#}] [{cmd:,} {opt d:ate(datetime)} {opt q:uietly}]

{p 8 17 2}
{cmd:irw_reset_version}


{marker description}{...}
{title:Description}

{pstd}
{cmd:irw_use_version} {it:#} pins every IRW dataset, for the rest of the Stata
session, to what IRW version {it:#} held. After it, {helpb irw_fetch},
{helpb irw_describe}, {helpb irw_search}, {helpb irw_metadata}, {helpb irw_itemtext},
{helpb irw_cite} and {helpb irw_tags} all read that version, so a script that starts
with it returns the same data whenever it is re-run, even after the warehouse has
been corrected or extended. This is the reproducibility switch: put one call at the
top of a do-file and cite the number.

{pstd}
With no number it pins the newest version and reports which one that is: run it at
the start of a project and record the number it prints. {opt date()} pins the version
that was live at a given time instead.

{pstd}
{cmd:irw_reset_version} lifts the pin.

{pstd}
It is the same as {cmd:irw_use_version()} in the R package and
{cmd:irw.use_version()} in Python, and reads the same manifest, so an IRW version
number means the same data in all three.


{marker options}{...}
{title:Options}

{phang}
{opt date(datetime)} pins the newest IRW version released at or before
{it:datetime}, in UTC: {cmd:2026-08-01}, {cmd:2026-08-01 12:00} or
{cmd:2026-08-01 12:00:00}. A bare date means the start of that day. Cite the number
it reports, not the date.

{phang}
{opt quietly} leaves out the list of datasets and their versions.


{marker remarks}{...}
{title:Remarks}

{pstd}
{bf:Why a number.} The warehouse is some two dozen Redivis datasets {c -} the core
shards, item text, the catalogue, and the conjoint, rankings, competitions, nominal
and simulated families {c -} each released on its own schedule. The IRW version
number increments whenever any of them is released, and names one exact combination.
{cmd:irw_use_version} downloads the record of those combinations
({browse "https://github.com/ben-domingue/irw/blob/main/metadata/version_manifest.tsv":version_manifest.tsv}),
pins each dataset to its own release, and prints the list.

{pstd}
{bf:What changes while pinned.} Every download names the pinned release, and only
the datasets that version contained are searched: a table published later is
reported as not found rather than fetched from today's release. Catalogues and
tables are cached under names that include the release, so a pinned copy is never
mistaken for the current one; and since a released version does not change, a
pinned catalogue is never refreshed. {helpb irw_fetch} records the IRW version in the
dataset's characteristics, and {helpb irw_cite} reports it.

{pstd}
{bf:Approximate dates.} For some early releases Redivis overwrote the release
date, so the manifest knows them only within a window. The pins themselves are
exact, and {cmd:irw_use_version} {it:#} says so. With {opt date()} such a pin may
be one release out, and you are warned.

{pstd}
{bf:The earliest versions have no catalogue.} The catalogue dataset (irw_meta) was
first released some way into the warehouse's history. Pinned to a version before
that, {helpb irw_search}, {helpb irw_metadata}, {helpb irw_tags}, {helpb irw_cite} and
{helpb irw_info} stop with an error saying so; {helpb irw_fetch} still works.

{pstd}
The pin lasts until {cmd:irw_reset_version} or the end of the session; it is held
in global macros named {cmd:IRW_PIN_*}. The manifest is downloaded each time, from
GitHub, because it grows with every release.


{marker examples}{...}
{title:Examples}

{phang2}{cmd:. irw_use_version 829}{p_end}
{phang2}{cmd:. irw_fetch joo_2026_descriptive_rep, source(conj) clear}{p_end}
{phang2}{cmd:. irw_cite}{p_end}

{phang2}{cmd:. irw_use_version}{space 25}(pin the newest; record the number){p_end}
{phang2}{cmd:. irw_use_version, date(2026-08-01)}{p_end}
{phang2}{cmd:. irw_reset_version}{p_end}


{marker results}{...}
{title:Stored results}

{pstd}{cmd:irw_use_version} stores the following in {cmd:r()}:

{synoptset 18 tabbed}{...}
{p2col 5 18 22 2: Scalars}{p_end}
{synopt:{cmd:r(version)}}the IRW version pinned{p_end}
{synopt:{cmd:r(ndatasets)}}how many datasets it contained{p_end}
{synopt:{cmd:r(bracketed)}}how many of their release dates are approximate{p_end}
{p2col 5 18 22 2: Macros}{p_end}
{synopt:{cmd:r(released)}}when that IRW version was released (UTC){p_end}
{synopt:{cmd:r(datasets)}}the Redivis datasets pinned{p_end}
{synopt:{cmd:r(tags)}}their release tags, in the same order{p_end}


{title:Also see}

{psee}
Help: {helpb irw}, {helpb irw_fetch}, {helpb irw_cite}, {helpb irw_cache}
{p_end}
