# Supreme Court Decisions: Statistical Analysis

Statistical analysis of U.S. Supreme Court decisions using the **Supreme Court Database (SCDB)**,
release `2026_01` (modern data, terms 1946–2025) plus `Legacy_07` (terms 1791–1945).

`AGENTS.md` is a symlink to this file: edit `CLAUDE.md` only, never `AGENTS.md` directly.

`data/` is gitignored. Treat it as read-only source data: never modify the parquet files.
Write derived datasets, figures and results elsewhere (for example `output/`).

## Data files (`data/`)

| File | Unit of observation | Rows |
|---|---|---|
| `SCDB_2026_01_caseCentered_Citation.parquet` | one row per case (U.S. cite), 1946–2025 | 9,409 |
| `SCDB_2026_01_caseCentered_Docket.parquet` | one row per docket (consolidated dockets split out) | 10,932 |
| `SCDB_2026_01_caseCentered_LegalProvision.parquet` | one row per docket × issue/legal provision | 14,016 |
| `SCDB_2026_01_caseCentered_Vote.parquet` | one row per docket × issue × split vote | 14,090 |
| `SCDB_2026_01_justiceCentered_*.parquet` | the same four, × one row per sitting justice | 84k–126k |
| `SCDB_Legacy_07_caseCentered_Citation.parquet` | one row per case, 1791–1945 | 19,861 |
| `SCDB_Legacy_07_justiceCentered_Citation.parquet` | case × justice, 1791–1945 | 172,213 |

- All files share the same 53 columns (case-centered files leave the justice-level columns null).
  Legacy data exists **only** at the Citation level.
- To cover 1791 to the present, union Legacy and 2026_01 Citation files: the term ranges do not overlap.
- **Choosing a file:** use `caseCentered_Citation` by default (one row per decided case, lead docket only).
  Use Docket when consolidated cases have different parties or dispositions; use LegalProvision/Vote
  only for analyses of multiple issues per case or split votes. Using a finer-grained file for
  case-level counts double-counts cases.
- `data/SCDB_2026_01_codebook.pdf` is the authoritative variable reference (125 pp.; extract it with
  `pdftotext -layout`). Appendix A1–A31 holds the value labels for every coded variable.
- `data/scdb_101/` is a tutorial for the SCDB **website's** analysis tool. It does not matter for
  local analysis.

## Identifiers

IDs are strings that nest: `caseId` `2025-028` → `docketId` `2025-028-01` → `caseIssuesId` `...-01`
→ `voteId` `2025-028-01-01-01` (the parts are term, case, docket, issue, split vote and, in the
codebook's description, vote). Join on these columns, never on citations: `usCite` is null for
recent cases not yet in U.S. Reports, and several cases can share a page. To order cases in time,
sort by `dateDecision`, not by citation page.

## Key variables and codes

All categorical variables are stored as integer codes. Map them to labels from the codebook appendix.

- **Time:** `term` (the term of decision; reargued cases count in the later term), `dateDecision`,
  `naturalCourt` (a period with no change of personnel), `chief` (a string in the data: e.g. `Roberts`).
- **Subject:** `issue` (about 260 codes; the first digits give the area) and `issueArea`:
  1 Criminal Procedure, 2 Civil Rights, 3 First Amendment, 4 Due Process, 5 Privacy, 6 Attorneys,
  7 Unions, 8 Economic Activity, 9 Judicial Power, 10 Federalism, 11 Interstate Relations,
  12 Federal Taxation, 13 Miscellaneous, 14 Private Action.
  Legal basis: `lawType`, `lawSupp`, `lawMinor` (a string).
- **Ideology:** `decisionDirection` 1 = conservative, 2 = liberal, 3 = unspecifiable.
  Justice-level `direction` 1 = conservative, 2 = liberal (null if unspecifiable or the justice did
  not participate). Direction is defined *relative to the issue* (codebook §37), e.g. pro-government
  counts as liberal in economic cases and as conservative in criminal cases. Exclude code 3 before
  computing liberal shares.
- **Outcome:** `caseDisposition` (2 = affirmed, 3 = reversed, 4 = reversed and remanded,
  5 = vacated and remanded, 9 = dismissed, ...), `partyWinning` (1 = the petitioner won, 0 = lost,
  2 = unclear), `declarationUncon` (1 = none, 2 = federal, 3 = state, 4 = local),
  `precedentAlteration` (1 = overruled precedent).
- **Decision type** `decisionType`: 1 = signed opinion of the Court, 2 = per curiam without oral
  argument, 4 = decree, 5 = equally divided, 6 = per curiam after oral argument, 7 = judgment of the
  Court (plurality), 8 = seriatim. The usual sample of "orally argued / formally decided" cases is
  `decisionType IN (1, 6, 7)`.
- **Vote counts:** `majVotes`, `minVotes` (the vote on the disposition, not on any single issue),
  `splitVote`.
- **Justice level** (justiceCentered only): `justice` (an integer ID, stable since SCDB_2012_01),
  `justiceName` (e.g. `JGRoberts`), `vote` (1 = majority, 2 = dissent, 3 = regular concurrence,
  4 = special concurrence, 5 = judgment of the Court, 6 = dissent from a denial of cert,
  7 = jurisdictional dissent, 8 = equally divided; null = did not participate),
  `majority` (1 = dissent, 2 = majority), `opinion` (1 = none, 2 = wrote one, 3 = co-wrote one),
  `firstAgreement`/`secondAgreement` (the justice ID whose opinion was joined),
  `majOpinWriter`, `majOpinAssigner`.

## Analysis pitfalls

- Votes 6 and 7 count as **non-participation**, not as dissents. Use `majority` to classify
  majority/dissent and drop rows where `vote` is null.
- `majOpinAssigner` is inferred from the final vote: it is wrong in about 16% of cases.
- Legacy (pre-1946) data: only the **first** issue/legal provision is coded, the issue categories are
  stretched to fit 19th-century cases (e.g. private law, debtors' rights), many argument dates are
  missing, and before 1925 the Court had little control over its docket. Be careful when comparing
  across eras.
- Non-argued per curiams (type 2) are only partially included, and memorandum orders and cert
  denials are excluded. The data do not represent the Court's whole docket.
- Some codes have nulls (e.g. `decisionDirection` and `issueArea` are null for a few dozen cases).
  Report how missing values were handled.
- When citing the data, include the version: *Spaeth, Epstein, et al. 2026 Supreme Court Database,
  Version 2026 Release 01. http://supremecourtdatabase.org*.

## Project layout

The repository is a Julia package (`SupremeCourt`) so that shared code can be tested, but it is
an analysis project, not a library meant for registration.

- `src/SupremeCourt.jl`: shared code. `connect()` returns a DuckDB connection with views over
  every file (`cases`, `votes`, `legacy_cases`, `legacy_votes`, `all_cases`, `all_votes`,
  `{case,justice}_{docket,legalprovision,vote}`). `query(con, sql)` returns a `DataFrame`;
  `scdbfile(center, unit; legacy)` gives a file's path. Code that more than one analysis needs
  goes here, with tests.
- `scripts/`: one script per analysis, starting with `using SupremeCourt`. Scripts write to `output/`
  (gitignored) and must regenerate everything they produce.
- `test/`: `runtests.jl` runs Aqua, JET and unit tests. The data tests run only when `data/` is
  present, so CI (which has no data) skips them.
- `tools/format/`: the pinned JuliaFormatter (v2) environment. Style is in `.JuliaFormatter.toml`.
- The root, `test/` and `tools/format/` form a Pkg **workspace** sharing a single committed
  `Manifest.toml`. Julia 1.13 (`compat` and CI) is the version the manifest was resolved with:
  change the two together.

## Commands

```sh
julia --project=. scripts/<analysis>.jl                     # run an analysis
julia --project=. -e 'using Pkg; Pkg.test()'                # tests
julia --project=tools/format -e 'using JuliaFormatter; format(".")'   # format
julia --project=. -e 'using Pkg; Pkg.add("<Name>")'           # add a dependency to the package
julia --project=test -e 'using Pkg; Pkg.add("<Name>")'        # add a test-only dependency
duckdb -c "select term, count(*) from 'data/SCDB_2026_01_caseCentered_Citation.parquet' group by 1"
```

A Claude Code Stop hook (`.claude/settings.json`) formats changed `.jl` files with the pinned
formatter. CI (`.github/workflows/CI.yml`) runs the tests and a format check on every push
and pull request. Dependabot updates actions and the manifest weekly.

## Conventions

- Push filtering, joins and aggregation down into DuckDB SQL; pull only the result into a
  `DataFrame`:
  ```julia
  using SupremeCourt
  con = connect()
  df = query(con, "SELECT chief, count(*) AS n FROM cases WHERE decisionType IN (1, 6, 7) GROUP BY chief")
  ```
- Nullable columns come back as `Union{Missing, T}`: handle `missing` explicitly and report how.
- Add dependencies with `Pkg.add` in the right workspace project, never in the global
  environment, and give every new dependency a `[compat]` entry.
