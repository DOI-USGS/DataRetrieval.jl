module DataRetrieval

import HTTP
import JSON
import DataFrames
import CSV
using Dates

# Include utility functions first so submodules can access them
include("utilities.jl")
export set_token!, clear_token!

# Shared by every function in the NWIS stub.
const _NWIS_REMOVED_MESSAGE =
    "USGS is retiring the legacy waterservices endpoints that DataRetrieval.NWIS " *
    "called, so the module has been removed. To keep using NWIS while the " *
    "endpoints remain online, pin the last " *
    "commit that includes it: " *
    "pkg> add https://github.com/DOI-USGS/DataRetrieval.jl.git" *
    "#ba80b09f313d607ee184f3f6fa4d48619446eb31"

# Include submodules
include("WaterData.jl")
include("NWIS.jl")
include("WQP.jl")
include("NLDI.jl")

export WaterData, NWIS, WQP, NLDI

end
