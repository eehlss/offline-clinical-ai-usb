# Server-level evaluation: start llama-server (127.0.0.1 only) with the kit's launcher flags, time the load, measure speed with the
# server's own timings, run the synthetic quality items (text + 2 images), record peak memory, then stop ONLY the server we started.
# Prints one JSON record between ##RESULT## and ##END##. Nothing is written to disk.
# Items/images: define $ItemsJson (items.json text) and $ImagesB64 (hashtable name -> base64 png) before dot-sourcing, or place
# items.json and images\*.png next to this script.
param([string]$KitRoot = 'USB_DRIVE:\llm-kit', [Parameter(Mandatory)][string]$ModelRel, [string]$MmprojRel = '', [Parameter(Mandatory)][string]$Alias,
      [int]$Port = 8093, [string]$Backend = 'windows-vulkan', [int]$MaxTokens = 1024, [int]$ReadyTimeoutSec = 1500, [int]$Reps = 3,
      [string]$LauncherRel = '')
$here = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
if (-not (Get-Command Start-MemSampler -ErrorAction SilentlyContinue)) { . (Join-Path $here 'common.ps1') }
if (-not $ItemsJson) { $ItemsJson = Get-Content (Join-Path $here 'items.json') -Raw }
if (-not $ImagesB64) { $ImagesB64 = @{}; foreach ($f in Get-ChildItem (Join-Path $here 'images') -Filter *.png) { $ImagesB64[$f.BaseName] = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName)) } }
$items = $ItemsJson | ConvertFrom-Json
$base = "http://127.0.0.1:$Port"
$sw = [Diagnostics.Stopwatch]::StartNew()
if ($LauncherRel) {   # the kit's own .bat launcher (it fixes the port, e.g. 8091/8092)
    $proc = Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', "`"$(Join-Path $KitRoot $LauncherRel)`"" -WindowStyle Hidden -PassThru
} else {
    $exe = Join-Path $KitRoot "llama.cpp\$Backend\llama-server.exe"
    $srvArgs = @('-m', (Join-Path $KitRoot $ModelRel))
    if ($MmprojRel) { $srvArgs += @('--mmproj', (Join-Path $KitRoot $MmprojRel), '--no-mmproj-offload') }
    $srvArgs += @('--alias', $Alias, '--host', '127.0.0.1', '--port', $Port, '-c', 16384, '-ngl', 99, '--jinja', '--temp', 1.0, '--top-p', 0.95, '--top-k', 64)
    $proc = Start-Process -FilePath $exe -ArgumentList $srvArgs -WindowStyle Hidden -PassThru
}
$ready = $false; $loadSec = $null
while ($sw.Elapsed.TotalSeconds -lt $ReadyTimeoutSec) {
    try { $h = Invoke-WebRequest -Uri "$base/health" -TimeoutSec 3 -UseBasicParsing; if ($h.StatusCode -eq 200) { $ready = $true; $loadSec = [math]::Round($sw.Elapsed.TotalSeconds, 1); break } } catch { }
    Start-Sleep -Seconds 1
}
$srvPid = $null
$conn = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue | Select-Object -First 1
if ($conn) { $srvPid = $conn.OwningProcess }
$rec = [ordered]@{ kind = 'server-eval'; label = $Alias; ready = $ready; load_seconds = $loadSec; launcher = [bool]$LauncherRel }
$mem = $null; $ms = $null
try {
    if (-not $ready -or -not $srvPid) { throw "server did not become ready" }
    $ms = Start-MemSampler -ProcId $srvPid
    function Invoke-Chat($content, $max, $temp = $null) {
        $body = @{ model = $Alias; messages = @(@{ role = 'user'; content = $content }); max_tokens = $max; stream = $false; cache_prompt = $false }
        if ($null -ne $temp) { $body.temperature = $temp }
        $t0 = [Diagnostics.Stopwatch]::StartNew()
        $r = Invoke-RestMethod -Uri "$base/v1/chat/completions" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Depth 8 -Compress))) -TimeoutSec 1200
        $t0.Stop()
        $m = $r.choices[0].message
        return [ordered]@{ wall_s = [math]::Round($t0.Elapsed.TotalSeconds, 2); content = $m.content; reasoning = $m.reasoning_content; finish = $r.choices[0].finish_reason;
            prompt_tokens = $r.usage.prompt_tokens; completion_tokens = $r.usage.completion_tokens;
            prompt_n = $r.timings.prompt_n; prompt_ms = $r.timings.prompt_ms; prompt_tps = $r.timings.prompt_per_second;
            pred_n = $r.timings.predicted_n; pred_ms = $r.timings.predicted_ms; pred_tps = $r.timings.predicted_per_second }
    }
    # warm-up (not recorded)
    [void](Invoke-Chat 'Say hello in five words.' 16)
    # speed: generation (256 tokens, short prompt) and prompt processing (long synthetic prompt, 1 output token)
    $genPrompt = 'Write a detailed teaching explanation (about 200 words) of how a spectrophotometer measures haemoglobin concentration in a blood sample. Textbook level only.'
    $para = 'The clinic keeps a register of equipment checks. On Monday the centrifuge was cleaned and the timer verified. On Tuesday the analyser was calibrated using the vendor control material and the results were filed. On Wednesday the refrigerator log was reviewed and the temperature was within range. '
    $longPrompt = ($para * 14) + "`n`nQuestion: on which weekday was the analyser calibrated? Answer with one word."
    $speed = @{ gen = @(); pp = @() }
    for ($i = 0; $i -lt $Reps; $i++) { $speed.gen += , (Invoke-Chat $genPrompt 256 0.0) }
    for ($i = 0; $i -lt $Reps; $i++) { $speed.pp += , (Invoke-Chat $longPrompt 1 0.0) }
    $rec.speed = $speed
    # quality items (server defaults: temp 1.0, top-p 0.95, top-k 64, as shipped by the launcher), one sample each
    $out = @()
    foreach ($it in $items) {
        if ($it.image) {
            $content = @(@{ type = 'text'; text = $it.prompt }, @{ type = 'image_url'; image_url = @{ url = 'data:image/png;base64,' + $ImagesB64[$it.image] } })
        } else { $content = $it.prompt }
        $r = Invoke-Chat $content $MaxTokens
        $r.id = $it.id
        $out += , $r
    }
    $rec.items = $out
} catch { $rec.error = "$_" }
finally {
    if ($ms) { $mem = Stop-MemSampler $ms; $rec.memory = $mem }
    # stop ONLY what we started: the process listening on our port, and the launcher/cmd tree
    if ($srvPid) { Stop-Process -Id $srvPid -Force -ErrorAction SilentlyContinue }
    if ($proc -and -not $proc.HasExited) { & taskkill /PID $proc.Id /T /F 2>&1 | Out-Null }
    Start-Sleep -Seconds 2
    $still = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue
    $rec.port_closed = -not [bool]$still
}
'##RESULT##' + ($rec | ConvertTo-Json -Depth 10 -Compress) + '##END##'
