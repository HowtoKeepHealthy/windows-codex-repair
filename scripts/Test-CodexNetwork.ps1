[CmdletBinding()]
param(
    [switch]$CompareOpenAI,
    [string]$ThreadId = $env:CODEX_THREAD_ID,
    [ValidateRange(1,1440)][int]$Minutes = 15
)
$ErrorActionPreference = 'Stop'
$root = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $env:USERPROFILE '.codex' }
$cfg = Get-Item -LiteralPath (Join-Path $root 'config.toml') -ErrorAction SilentlyContinue
$servers = @(Get-CimInstance Win32_Process -Filter "Name='codex.exe'" | Where-Object {
    $_.CommandLine -match '\sapp-server(\s|$)' -and $_.ExecutablePath -and
    (Get-Process -Id $_.ParentProcessId -ErrorAction SilentlyContinue).Path -match '\\WindowsApps\\OpenAI\.Codex_[^\\]+\\app\\(ChatGPT|Codex)\.exe$'
})
if ($servers.Count -gt 1) { throw 'Multiple desktop app servers. Identify the active instance first.' }
$exe = if ($servers.Count) { $servers[0].ExecutablePath } else { (Get-Command codex.exe).Source }
$settings = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
[pscustomobject]@{
    Binary=$exe; DesktopStart=$servers[0].CreationDate; ConfigWrite=$cfg.LastWriteTime
    WindowsProxyEnabled=($settings.ProxyEnable -eq 1)
    ProxyVariableNames=(@(foreach ($scope in 'Process','User','Machine') {
        foreach ($name in 'HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','NO_PROXY') {
            if ([Environment]::GetEnvironmentVariable($name,$scope)) { "$scope/$name" }
        }
    }) -join ',')
} | Format-List
if ($ThreadId -match '^[0-9a-fA-F-]{36}$' -and (Get-Command sqlite3.exe -ErrorAction SilentlyContinue)) {
    $state = Join-Path $root 'state_5.sqlite'
    $logs = Join-Path $root 'logs_2.sqlite'
    if (Test-Path -LiteralPath $state) {
        & sqlite3.exe -readonly $state "SELECT 'Thread provider',model_provider FROM threads WHERE id='$ThreadId';"
    }
    if (Test-Path -LiteralPath $logs) {
        $query = @"
SELECT datetime(ts,'unixepoch','localtime'),substr(process_uuid,1,9),
 CASE WHEN instr(feedback_log_body,'startup websocket prewarm setup failed') THEN 'prewarm failed'
      WHEN instr(feedback_log_body,'retrying response stream') THEN 'stream retry'
      WHEN instr(feedback_log_body,'falling back to HTTP') THEN 'HTTP fallback'
      WHEN instr(feedback_log_body,'connecting to Responses WebSocket') THEN 'WS attempt'
      WHEN instr(feedback_log_body,'Compressed request body') THEN 'HTTP request'
 END AS event_type,
 CASE WHEN instr(feedback_log_body,'request_timeout') OR instr(feedback_log_body,'timed out') THEN 'timeout'
      WHEN instr(feedback_log_body,'10061') THEN '10061' ELSE '' END
FROM logs WHERE thread_id='$ThreadId' AND ts>=strftime('%s','now')-$Minutes*60
 AND target IN ('codex_core::session::startup_prewarm','codex_core::responses_retry','codex_core::client',
 'codex_api::endpoint::responses_websocket','codex_http_client::request')
 AND event_type IS NOT NULL ORDER BY ts DESC,ts_nanos DESC LIMIT 30;
"@
        & sqlite3.exe -readonly $logs $query
    }
}
function Invoke-CodexProbe([string]$Label,[string[]]$Options) {
    $raw = & $exe doctor --network-only --json @Options
    if (-not $raw) { throw 'Network doctor unavailable. Inspect codex doctor --help.' }
    $report = ($raw -join [Environment]::NewLine) | ConvertFrom-Json
    $ws = $report.checks.'network.websocket_reachability'
    [pscustomobject]@{
        Test=$Label; Version=$report.codexVersion; Provider=$report.checks.'config.load'.details.'model provider'
        RespectSystemProxy=$report.checks.'network.env'.details.'respect system proxy'
        HTTP=$report.checks.'network.provider_reachability'.status
        WebSocket=$ws.summary; Handshake=$ws.details.'handshake result'; ProbeMs=$ws.durationMs
    } | Format-List
}
Invoke-CodexProbe 'Saved config' @()
if ($CompareOpenAI) {
    if (-not (& $exe features list | Select-String '^respect_system_proxy\s+(experimental|stable)\s+')) {
        throw 'This build does not expose the required proxy feature.'
    }
    foreach ($mode in '--disable','--enable') {
        Invoke-CodexProbe "Built-in OpenAI $mode" @('-c','model_provider=openai',$mode,'respect_system_proxy')
    }
}
