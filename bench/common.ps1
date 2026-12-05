# Shared helpers: memory sampling for a process (working set, private bytes, GPU dedicated+shared via perf counters).
function Start-MemSampler {
    param([int]$ProcId)
    $sync = [hashtable]::Synchronized(@{ stop = $false; peak_ws = 0.0; peak_private = 0.0; peak_gpu_ded = 0.0; peak_gpu_shared = 0.0; peak_gpu_total = 0.0; n = 0 })
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open(); $rs.SessionStateProxy.SetVariable('sync', $sync); $rs.SessionStateProxy.SetVariable('ProcId', $ProcId)
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
        while (-not $sync.stop) {
            try {
                $p = Get-Process -Id $ProcId -ErrorAction Stop
                if ($p.WorkingSet64 / 1GB -gt $sync.peak_ws) { $sync.peak_ws = $p.WorkingSet64 / 1GB }
                if ($p.PrivateMemorySize64 / 1GB -gt $sync.peak_private) { $sync.peak_private = $p.PrivateMemorySize64 / 1GB }
                $ded = 0.0; $sh = 0.0
                foreach ($s in (Get-Counter "\GPU Process Memory(pid_${ProcId}_*)\Dedicated Usage", "\GPU Process Memory(pid_${ProcId}_*)\Shared Usage" -ErrorAction Stop).CounterSamples) {
                    if ($s.Path -like '*dedicated usage') { $ded += $s.CookedValue } else { $sh += $s.CookedValue }
                }
                if ($ded / 1GB -gt $sync.peak_gpu_ded) { $sync.peak_gpu_ded = $ded / 1GB }
                if ($sh / 1GB -gt $sync.peak_gpu_shared) { $sync.peak_gpu_shared = $sh / 1GB }
                if (($ded + $sh) / 1GB -gt $sync.peak_gpu_total) { $sync.peak_gpu_total = ($ded + $sh) / 1GB }
                $sync.n++
            } catch { }
            Start-Sleep -Milliseconds 500
        }
    })
    $h = $ps.BeginInvoke()
    return @{ sync = $sync; ps = $ps; handle = $h; rs = $rs }
}
function Stop-MemSampler {
    param($S)
    $S.sync.stop = $true; Start-Sleep -Milliseconds 1200
    $S.ps.Stop(); $S.ps.Dispose(); $S.rs.Dispose()
    return [ordered]@{ peak_ws_gib = [math]::Round($S.sync.peak_ws, 2); peak_private_gib = [math]::Round($S.sync.peak_private, 2);
        peak_gpu_dedicated_gib = [math]::Round($S.sync.peak_gpu_ded, 2); peak_gpu_shared_gib = [math]::Round($S.sync.peak_gpu_shared, 2);
        peak_gpu_total_gib = [math]::Round($S.sync.peak_gpu_total, 2); samples = $S.sync.n }
}
