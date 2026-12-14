param(
    [int]$Port = 8765
)

$url = "http://127.0.0.1:$Port/studio"
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
$chrome = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"

if (Test-Path $edge) {
    Start-Process $edge -ArgumentList "--app=$url"
} elseif (Test-Path $chrome) {
    Start-Process $chrome -ArgumentList "--app=$url"
} else {
    Start-Process $url
}
