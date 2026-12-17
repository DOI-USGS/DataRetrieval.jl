# Testing utilities functions
isdefined(Main, :_try_live) || include("test_utils.jl")

@testset "Utilities Testing" begin

    # test the custom get function (wrapper around HTTP.request)

    # no query params - use a local mock server to avoid network dependency
    let
        mock_server = HTTP.serve!("127.0.0.1", 49152; listenany=true, verbose=-1) do req
            HTTP.Response(200, "mock")
        end
        mock_port = HTTP.port(mock_server)
        try
            url = "http://127.0.0.1:$mock_port/"
            response = DataRetrieval._custom_get(url)
            @test response.status == 200
            @test isa(response, HTTP.Response)
            @test any(h -> lowercase(h[1]) == "user-agent", response.request.headers)
        finally
            close(mock_server)
        end
    end

    # with query params
    url = WQP.url("ActivityMetric");
    query_params = Dict("statecode"=>"US:38",
                        "startDateLo"=>"07-01-2006",
                        "startDateHi"=>"07-01-2007");
    response_qp, _ = _try_live(service_name="WQP") do
        (DataRetrieval._custom_get(url, query_params=query_params), nothing)
    end
    if response_qp !== nothing
        @test response_qp.status == 200
        @test isa(response_qp, HTTP.Response)
        @test any(h -> lowercase(h[1]) == "user-agent", response_qp.request.headers)
    end

    # API token wiring: ENV fallback and runtime override.
    previous_env = get(ENV, "API_USGS_PAT", nothing)
    token_url = "https://api.waterdata.usgs.gov/ogcapi/v0/collections/daily/items"
    api_key(url) = get(Dict(DataRetrieval._default_headers(url)), "X-Api-Key", nothing)
    try
        # --- Case 1: no token at all ---
        pop!(ENV, "API_USGS_PAT", nothing)
        clear_token!()
        @test api_key(token_url) === nothing
        headers = Dict(DataRetrieval._default_headers(token_url))
        @test startswith(headers["User-Agent"], "julia-dataretrieval/")
        @test !endswith(headers["User-Agent"], "version-unknown")
        @test headers["Accept"] == "application/json"
        @test headers["lang"] == "en-US"
        # Other hosts get only the User-Agent.
        @test Dict(DataRetrieval._default_headers(
            "https://www.waterqualitydata.us/data/Result/search?")) ==
            Dict("User-Agent" => headers["User-Agent"])

        # --- Case 2: ENV token ---
        ENV["API_USGS_PAT"] = "env-token"
        @test api_key(token_url) == "env-token"

        # --- Case 3: runtime override takes priority ---
        set_token!("runtime-token")
        @test api_key(token_url) == "runtime-token"

        # --- Case 4: clear runtime, fall back to ENV ---
        clear_token!()
        @test api_key(token_url) == "env-token"

        # --- Case 5: token is scoped to HTTPS api.waterdata.usgs.gov ---
        @test api_key("https://API.WaterData.USGS.gov/samples-data") == "env-token"
        for url in ("http://api.waterdata.usgs.gov/ogcapi/v0",
                    "https://waterservices.usgs.gov/nwis/iv/",
                    "https://www.waterqualitydata.us/data/Result/search?",
                    "https://api.waterdata.usgs.gov.evil.example/ogcapi/v0",
                    "https://api.waterdata.usgs.gov:8443/ogcapi/v0",
                    "https://evil.example/?u=https://api.waterdata.usgs.gov")
            @test api_key(url) === nothing
        end

        # --- Case 6: redirects are followed with headers rebuilt per hop ---
        mock_server = HTTP.serve!("127.0.0.1", 49152; listenany=true, verbose=-1) do req
            if req.target == "/start"
                return HTTP.Response(302, ["Location" => "/end"])
            elseif req.target == "/post" && req.method == "POST"
                return HTTP.Response(307, ["Location" => "/echo"])
            elseif req.target == "/echo"
                return HTTP.Response(200, String(req.body))
            elseif req.target == "/ftp"
                return HTTP.Response(302, ["Location" => "ftp://example.com/x"])
            end
            return HTTP.Response(200, "redirected")
        end
        try
            base = "http://127.0.0.1:$(HTTP.port(mock_server))"
            response = DataRetrieval._request("GET", "$base/start";
                                              headers=["X-Hop" => "first"])
            @test response.status == 200
            @test String(response.body) == "redirected"
            # Headers are rebuilt for the new hop, not forwarded by HTTP.jl.
            @test !any(h -> h[1] == "X-Hop", response.request.headers)

            response = DataRetrieval._request("POST", "$base/post"; body="payload")
            @test String(response.body) == "payload"

            @test_throws ArgumentError DataRetrieval._custom_get("$base/ftp")
        finally
            close(mock_server)
        end
    finally
        clear_token!()
        if previous_env === nothing
            pop!(ENV, "API_USGS_PAT", nothing)
        else
            ENV["API_USGS_PAT"] = previous_env
        end
    end

end