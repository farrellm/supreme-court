using Aqua
using DataFrames
using JET
using SupremeCourt
using Test

# The SCDB data are gitignored, so CI has none: tests that read them run only
# when the files are present.
const HAVE_DATA = isfile(scdbfile(:case, :citation))

@testset "SupremeCourt.jl" begin
    @testset "Aqua" begin
        Aqua.test_all(SupremeCourt)
    end

    @testset "JET" begin
        JET.test_package(SupremeCourt; target_modules = (SupremeCourt,))
    end

    @testset "scdbfile" begin
        @test basename(scdbfile(:case, :citation)) ==
              "SCDB_2026_01_caseCentered_Citation.parquet"
        @test basename(scdbfile(:justice, :legalprovision)) ==
              "SCDB_2026_01_justiceCentered_LegalProvision.parquet"
        @test basename(scdbfile(:justice, :citation; legacy = true)) ==
              "SCDB_Legacy_07_justiceCentered_Citation.parquet"
        @test_throws ArgumentError scdbfile(:court, :citation)
        @test_throws ArgumentError scdbfile(:case, :issue)
        @test_throws ArgumentError scdbfile(:case, :docket; legacy = true)
    end

    if HAVE_DATA
        @testset "data" begin
            con = connect()
            # Every view reads its file.
            for view in ("cases", "votes", "legacy_cases", "legacy_votes", "all_votes",
                "case_vote", "justice_docket", "justice_legalprovision", "justice_vote")
                @test only(query(con, "SELECT count(*) AS n FROM $view").n) > 0
            end
            # caseId is unique in the case-centered Citation files.
            for view in ("cases", "legacy_cases")
                df = query(con,
                    "SELECT count(*) AS n, count(DISTINCT caseId) AS k FROM $view")
                @test only(df.n) == only(df.k)
            end
            # The legacy and modern releases cover disjoint terms.
            t = query(con,
                "SELECT (SELECT max(term) FROM legacy_cases) AS lmax,
                        (SELECT min(term) FROM cases) AS mmin")
            @test only(t.lmax) < only(t.mmin)
            n = query(
                con,
                "SELECT (SELECT count(*) FROM all_cases) AS a,
                (SELECT count(*) FROM cases) + (SELECT count(*) FROM legacy_cases) AS b",
            )
            @test only(n.a) == only(n.b)
            # The finer-grained views nest: each has at least as many rows.
            counts = [
                only(query(con, "SELECT count(*) AS n FROM $v").n)
                for v in ("cases", "case_docket", "case_legalprovision")
            ]
            @test issorted(counts)
        end
    else
        @info "SCDB data not found in $(SupremeCourt.DATADIR); skipping data tests"
    end
end
