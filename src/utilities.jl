# Utility functions that are used in the package

const _USGS_API_TOKEN_OVERRIDE = Ref{Union{Nothing,String}}(nothing)

"""
    set_token!(token::AbstractString)

Set a USGS WaterData API token for this Julia session. The token is attached
as the `X-Api-Key` header to HTTPS requests to `api.waterdata.usgs.gov` only,
and takes precedence over the `API_USGS_PAT` environment variable.
"""
function set_token!(token::AbstractString)
    token_str = strip(String(token))
    isempty(token_str) && throw(ArgumentError("token must not be empty"))
    _USGS_API_TOKEN_OVERRIDE[] = token_str
    return nothing
end

"""
    clear_token!()

Clear the session token set by `set_token!`. If `API_USGS_PAT` is
present in the environment, requests will continue to use that value.
"""
function clear_token!()
    _USGS_API_TOKEN_OVERRIDE[] = nothing
    return nothing
end

function _resolve_usgs_api_token()
    if _USGS_API_TOKEN_OVERRIDE[] !== nothing
        return _USGS_API_TOKEN_OVERRIDE[]
    end
    token = get(ENV, "API_USGS_PAT", "")
    token = strip(String(token))
    return isempty(token) ? nothing : token
end

# The API token is only sent to this host, over HTTPS on the default port.
const _USGS_API_TOKEN_HOST = "api.waterdata.usgs.gov"

function _is_token_host(url)
    uri = HTTP.URI(url)
    return uri.scheme == "https" && lowercase(uri.host) == _USGS_API_TOKEN_HOST &&
           uri.port in ("", "443")
end

# Identifies this package to every service, matching python-dataretrieval's
# "python-dataretrieval/<version>" so USGS can attribute traffic by client.
const _USER_AGENT = string("julia-dataretrieval/",
                           something(pkgversion(@__MODULE__), "version-unknown"))

function _default_headers(url)
    headers = ["User-Agent" => _USER_AGENT]
    _is_token_host(url) || return headers

    # Water Data requests also carry the headers python-dataretrieval sends.
    push!(headers, "Accept" => "application/json", "lang" => "en-US")
    token = _resolve_usgs_api_token()
    if token !== nothing
        push!(headers, "X-Api-Key" => token)
    end
    return headers
end

"""
    _request(method, url; body, headers, query, ssl_check, redirect_limit)

Send an HTTP request with the package default headers. Redirects are followed
here rather than by HTTP.jl so that the default headers, including the API
token, are rebuilt for each hop's URL and never forwarded to another host.
"""
function _request(method, url; body=UInt8[], headers=Pair{String,String}[],
                  query=nothing, ssl_check=true, redirect_limit=3)
    response = HTTP.request(method, url, vcat(_default_headers(url), headers), body;
                            query=query, connect_timeout=30, retries=5,
                            require_ssl_verification=ssl_check, redirect=false)

    location = HTTP.header(response, "Location")
    if response.status ∉ (301, 302, 303, 307, 308) || isempty(location) ||
       redirect_limit == 0
        return response
    end
    next_uri = HTTP.URIs.resolvereference(response.request_url, location)
    if next_uri.scheme ∉ ("http", "https") || isempty(next_uri.host)
        throw(ArgumentError("unsupported redirect target: $next_uri"))
    end
    # The resolved Location carries its own query string. 307/308 preserve the
    # method, body, and extra headers; other redirects become a bare GET.
    next_url = string(next_uri)
    keep = response.status in (307, 308)
    return _request(keep ? method : "GET", next_url;
                    body=keep ? body : UInt8[],
                    headers=keep ? headers : Pair{String,String}[],
                    ssl_check=ssl_check, redirect_limit=redirect_limit - 1)
end

_custom_get(url; query_params=nothing, ssl_check=true) =
    _request("GET", url; query=query_params, ssl_check=ssl_check)

function _query_value(v)
    v isa AbstractVector ? join(string.(v), ",") : string(v)
end