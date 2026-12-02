"""
    SupremeCourt

Shared code for analyzing the Supreme Court Database (SCDB). Analyses live in
`scripts/`; anything they share belongs here, with tests in `test/`.
"""
module SupremeCourt

using DataFrames
using DuckDB

export DATADIR, RELEASE, LEGACY_RELEASE, scdbfile, connect, query

"""Directory holding the SCDB parquet files (gitignored)."""
const DATADIR = normpath(joinpath(@__DIR__, "..", "data"))

"""The modern SCDB release (terms 1946 to the present)."""
const RELEASE = "2026_01"

"""The legacy SCDB release (terms 1791 to 1945)."""
const LEGACY_RELEASE = "Legacy_07"

const CENTERS = (:case, :justice)
const UNITS = (:citation, :docket, :legalprovision, :vote)
const UNIT_NAMES =
    Dict(:citation => "Citation", :docket => "Docket", :legalprovision => "LegalProvision",
        :vote => "Vote")

"""
    scdbfile(center, unit; legacy = false) -> String

Path of an SCDB parquet file. `center` is `:case` or `:justice`; `unit` is
`:citation`, `:docket`, `:legalprovision` or `:vote`. The legacy release has
only the `:citation` unit.
"""
function scdbfile(center::Symbol, unit::Symbol; legacy::Bool = false)
    center in CENTERS || throw(ArgumentError("center must be one of $CENTERS"))
    unit in UNITS || throw(ArgumentError("unit must be one of $UNITS"))
    legacy && unit != :citation &&
        throw(ArgumentError("the legacy release has only the :citation unit"))
    release = legacy ? LEGACY_RELEASE : RELEASE
    return joinpath(
        DATADIR,
        "SCDB_$(release)_$(center)Centered_$(UNIT_NAMES[unit]).parquet",
    )
end

"""
    connect() -> DuckDB.DB

An in-memory DuckDB connection with a view over each SCDB file:

| View | File |
|---|---|
| `cases`, `votes` | case- and justice-centered Citation files, 1946–present |
| `legacy_cases`, `legacy_votes` | the legacy Citation files, 1791–1945 |
| `all_cases`, `all_votes` | legacy and modern together, 1791–present |
| `{case,justice}_{docket,legalprovision,vote}` | the finer-grained modern files |
"""
function connect()
    con = DBInterface.connect(DuckDB.DB)
    view(name, path) = DBInterface.execute(con,
        "CREATE VIEW $name AS SELECT * FROM read_parquet('$(escape_sql(path))')")
    view("cases", scdbfile(:case, :citation))
    view("votes", scdbfile(:justice, :citation))
    view("legacy_cases", scdbfile(:case, :citation; legacy = true))
    view("legacy_votes", scdbfile(:justice, :citation; legacy = true))
    for center in CENTERS, unit in UNITS[2:end]
        view("$(center)_$(unit)", scdbfile(center, unit))
    end
    for t in ("cases", "votes")
        DBInterface.execute(con,
            "CREATE VIEW all_$t AS SELECT * FROM legacy_$t UNION ALL BY NAME SELECT * FROM $t",
        )
    end
    return con
end

escape_sql(s) = replace(s, "'" => "''")

"""
    query(con, sql) -> DataFrame

Run `sql` on `con` and return the result as a `DataFrame`.
"""
query(con, sql::AbstractString) = DataFrame(DBInterface.execute(con, sql))

end # module
