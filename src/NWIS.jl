"""
    module NWIS

Removed. USGS is decommissioning the legacy waterservices endpoints that this
module called (<https://waterdata.usgs.gov/blog/api-waterservices-decom/>).
Use [`DataRetrieval.WaterData`](@ref) instead:

| Removed            | Replacement                                   |
|:-------------------|:----------------------------------------------|
| `NWIS.dv`          | `WaterData.daily`                             |
| `NWIS.iv`, `uv`, `unit` | `WaterData.continuous`                   |
| `NWIS.site`        | `WaterData.monitoring_locations`              |
| `NWIS.pcode`       | `WaterData.reference_table("parameter-codes")` |
| `NWIS.qwdata`, `qw`, `qw_data` | `WaterData.samples`               |
| `NWIS.url`         | none                                          |

The module is kept only so that each former function throws an error naming
its replacement, rather than an `UndefVarError`.
"""
module NWIS

import .._NWIS_REMOVED_MESSAGE

const _REPLACEMENTS = (
    dv = "WaterData.daily",
    iv = "WaterData.continuous",
    uv = "WaterData.continuous",
    unit = "WaterData.continuous",
    site = "WaterData.monitoring_locations",
    pcode = "WaterData.reference_table(\"parameter-codes\")",
    qwdata = "WaterData.samples",
    qw = "WaterData.samples",
    qw_data = "WaterData.samples",
    url = nothing,
)

for (name, replacement) in pairs(_REPLACEMENTS)
    hint = replacement === nothing ? "has no replacement" : "use $replacement instead"
    msg = "NWIS.$name has been removed; $hint. $_NWIS_REMOVED_MESSAGE"
    @eval $name(args...; kwargs...) = error($msg)
end

end
