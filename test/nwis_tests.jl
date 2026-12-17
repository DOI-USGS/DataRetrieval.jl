# The NWIS module is a stub: every former function throws an error that names
# its replacement and the last commit that still includes NWIS.

@testset "NWIS removed" begin
    replacements = Dict(
        :dv => "WaterData.daily",
        :iv => "WaterData.continuous",
        :uv => "WaterData.continuous",
        :unit => "WaterData.continuous",
        :site => "WaterData.monitoring_locations",
        :pcode => "WaterData.reference_table",
        :qwdata => "WaterData.samples",
        :qw => "WaterData.samples",
        :qw_data => "WaterData.samples",
    )
    for (name, replacement) in replacements
        err = try
            getfield(NWIS, name)("01646500", "00060"; start_date="2024-01-01")
            nothing
        catch e
            e
        end
        @test err isa ErrorException
        @test occursin("NWIS.$name has been removed", err.msg)
        @test occursin(replacement, err.msg)
        @test occursin("ba80b09f313d607ee184f3f6fa4d48619446eb31", err.msg)
    end

    err = try NWIS.url("01646500"); nothing catch e; e end
    @test err isa ErrorException
    @test occursin("NWIS.url has been removed; has no replacement", err.msg)
end
