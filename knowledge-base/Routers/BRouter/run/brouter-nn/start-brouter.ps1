param([switch]$RouteOnly)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Set-Location $PSScriptRoot

function Invoke-Docker {
    & docker @args
    if ($LASTEXITCODE -ne 0) { throw "Docker failed (exit $LASTEXITCODE): $args" }
}

if (-not $RouteOnly) {
    Invoke-Docker version
    Invoke-Docker build --file Dockerfile.local --tag brouter-local:1.7.10 .
    Invoke-Docker compose --profile tools run --rm prepare
    if (@(Get-ChildItem -LiteralPath segments4 -Filter *.rd5).Count -eq 0) {
        throw 'No RD5 files found.'
    }
    Invoke-Docker compose up -d brouter
}

$url = 'http://127.0.0.1:17777/brouter?lonlats=44.0059,56.3269%7C43.9940,56.3139&profile=trekking&alternativeidx=0&format=geojson'

for ($attempt = 1; $attempt -le 15; $attempt++) {
    try {
        $response = Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 60
        break
    } catch [System.Net.WebException], [System.Net.Http.HttpRequestException] {
        if ($_.Exception.Response -or $attempt -eq 15) { throw }
        Start-Sleep -Seconds 2
    }
}

# Windows PowerShell 5.1 exposes application/vnd.geo+json as bytes.
$body = [Text.Encoding]::UTF8.GetString($response.RawContentStream.ToArray())
$route = $body | ConvertFrom-Json
$track = $route.features | Where-Object { $_.geometry.type -eq 'LineString' } | Select-Object -First 1
if ($route.type -ne 'FeatureCollection' -or @($track.geometry.coordinates).Count -lt 2) {
    throw 'The server response did not contain a route LineString.'
}

[void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'results'))
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'results\route.geojson'), $body)
Write-Host "Test route saved: results\route.geojson ($($track.properties.'track-length') m)"
