param(
    [string]$Expression,
    [int]$Port = 9222
)

$targets = Invoke-RestMethod "http://127.0.0.1:$Port/json"
$page = $targets | Where-Object { $_.type -eq "page" -and $_.url -like "http*" } | Select-Object -First 1
if (-not $page) { throw "Không có page http nào: $($targets | ConvertTo-Json -Depth 3)" }

$ws = New-Object System.Net.WebSockets.ClientWebSocket
$ct = [Threading.CancellationToken]::None
$ws.ConnectAsync([Uri]$page.webSocketDebuggerUrl, $ct).Wait()

$msg = @{ id = 1; method = "Runtime.evaluate"; params = @{ expression = $Expression; returnByValue = $true; awaitPromise = $true } } | ConvertTo-Json -Depth 5 -Compress
$bytes = [Text.Encoding]::UTF8.GetBytes($msg)
$ws.SendAsync([ArraySegment[byte]]::new($bytes), [Net.WebSockets.WebSocketMessageType]::Text, $true, $ct).Wait()

$buf = New-Object byte[] 1048576
$sb = New-Object Text.StringBuilder
do {
    $r = $ws.ReceiveAsync([ArraySegment[byte]]::new($buf), $ct).Result
    [void]$sb.Append([Text.Encoding]::UTF8.GetString($buf, 0, $r.Count))
} while (-not $r.EndOfMessage)
$ws.Dispose()

$res = $sb.ToString() | ConvertFrom-Json
Write-Output $page.url
Write-Output ($res.result.result.value)
