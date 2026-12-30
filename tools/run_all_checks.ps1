param(
    [ValidateSet('all', 'unit', 'bench')]
    [string]$Suite = 'all',
    [string]$GodotExe = '',
    [string]$ProjectPath = '',
    # Run only these scripts, by name: -Only verify_wild_maps,verify_save_v3
    [string[]]$Only = @(),
    [int]$LockWaitMinutes = 60
)

Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($ProjectPath)) {
    $ProjectPath = Split-Path -Parent $PSScriptRoot
}
$ProjectPath = [System.IO.Path]::GetFullPath($ProjectPath)

if (-not (Test-Path -LiteralPath (Join-Path $ProjectPath 'project.godot'))) {
    Write-Error "project.godot not found under $ProjectPath"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($GodotExe)) {
    $resolved = Get-Command 'Godot_v4.7.2-stable_win64_console.exe' -ErrorAction SilentlyContinue
    if ($null -eq $resolved) {
        $resolved = Get-Command 'Godot*console*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    }
    if ($null -eq $resolved) {
        $resolved = Get-Command 'godot' -ErrorAction SilentlyContinue
    }
    if ($null -eq $resolved) {
        Write-Error "Godot console executable not found in PATH"
        exit 1
    }
    $GodotExe = $resolved.Source
}

$unitScripts = @(
    'tools/verify_onboarding_assets.gd',
    'tools/verify_asset_integration.gd',
    'tools/verify_onboarding.gd',
    'tools/verify_bots.gd',
    'tools/verify_base_regression.gd',
    'tools/verify_core_config.gd',
    'tools/verify_save_v3.gd',
    'tools/verify_combat_math.gd',
    'tools/verify_input_bindings.gd',
    'tools/verify_f_key_interact.gd',
    'tools/verify_login_flow.gd',
    'tools/verify_stats_and_lv150.gd',
    'tools/verify_ux_and_six_jobs.gd',
    'tools/verify_jobs_four_tiers.gd',
    'tools/verify_equipment_7slots.gd',
    'tools/verify_weapon_hold.gd',
    'tools/verify_movement_smoothness.gd',
    'tools/verify_fist_overlay.gd',
    'tools/verify_armed_sets.gd',
    'tools/verify_engine_skills.gd',
    'tools/verify_druid_skills.gd',
    'tools/verify_skill_cooldowns.gd',
    'tools/verify_warrior_strikes.gd',
    'tools/verify_basic_attacks.gd',
    'tools/verify_ninja_skills.gd',
    'tools/verify_ninja_shuriken_art.gd',
    'tools/verify_ninja_double_strike.gd',
    'tools/verify_ninja_skills_polish.gd',
    'tools/verify_ninja_v78_acceptance.gd',
    'tools/verify_lancer_skills_polish.gd',
    'tools/verify_lancer_motion.gd',
    'tools/verify_warrior_whirlwind.gd',
    'tools/verify_warrior_actions_v2.gd',
    'tools/verify_warrior_skills_v2.gd',
    'tools/verify_warrior_f6.gd',
    'tools/verify_skill_vfx.gd',
    'tools/verify_loot_and_auto.gd',
    'tools/verify_auto_battle_walls.gd',
    'tools/verify_wild_monsters.gd',
    'tools/verify_skeleton_mage.gd',
    'tools/verify_world_map_and_hub.gd',
    'tools/verify_art_paths.gd',
    'tools/verify_evidence_paths.gd',
    'tools/verify_ui_font.gd',
    'tools/verify_scene_art.gd',
    'tools/verify_debug_tools.gd',
    'tools/verify_wild_maps.gd',
    'tools/verify_enhancement.gd',
    'tools/verify_appraisal.gd',
    'tools/verify_reforge_dismantle.gd',
    'tools/verify_bag_and_shop.gd',
    'tools/verify_forge_mid_cast.gd',
    'tools/verify_camera_portal_scale.gd',
    'tools/verify_pixel_sharp.gd',
    'tools/verify_hd_character.gd',
    'tools/verify_safe_zones.gd',
    'tools/verify_atlas_dungeons.gd',
    'tools/verify_sky_garden.gd',
    'tools/verify_sky_walk.gd',
    'tools/verify_sky_dual.gd',
    'tools/verify_sky_training.gd',
    'tools/verify_skill_motion.gd',
    'tools/verify_motion_grip.gd',
    'tools/verify_base_shield.gd',
    'tools/verify_sfx.gd',
    'tools/verify_leveling_rewards.gd',
    'tools/verify_boss_fight.gd'
)
$benchScripts = @(
    'tools/bench_baseline.gd'
)

$selected = New-Object System.Collections.Generic.List[string]
if ($Suite -eq 'all' -or $Suite -eq 'unit') {
    foreach ($s in $unitScripts) { $selected.Add($s) }
}
if ($Suite -eq 'all' -or $Suite -eq 'bench') {
    foreach ($s in $benchScripts) { $selected.Add($s) }
}

if ($Only.Count -gt 0) {
    $wanted = @($Only | ForEach-Object { ($_ -split ',') } | ForEach-Object { $_.Trim() -replace '\.gd$', '' } | Where-Object { $_ })
    $all = @($unitScripts + $benchScripts + 'tools/capture_monster_motion.gd' + 'tools/capture_ninja_skills_polish.gd' + 'tools/capture_sky_garden.gd' + 'tools/capture_base_shield.gd' + 'tools/capture_warrior_skills_v2.gd' + 'tools/bench_skill_balance.gd')
    $selected.Clear()
    foreach ($name in $wanted) {
        $match = @($all | Where-Object { [System.IO.Path]::GetFileNameWithoutExtension($_) -eq $name })
        if ($match.Count -eq 0) {
            Write-Error "Unknown check: $name"
            exit 1
        }
        $selected.Add($match[0])
    }
}

# Several worktrees (Orca, Claude Code) share this machine. Timing checks fail when two runs
# compete for the CPU, so only one run goes at a time, across every checkout.
$lock = New-Object System.Threading.Mutex($false, 'Global\NewfoundExile_run_all_checks')
$haveLock = $false
try {
    $haveLock = $lock.WaitOne(0)
}
catch [System.Threading.AbandonedMutexException] {
    $haveLock = $true
}
if (-not $haveLock) {
    Write-Host ("Another check run is going on; waiting up to {0} min ..." -f $LockWaitMinutes)
    try {
        $haveLock = $lock.WaitOne([TimeSpan]::FromMinutes($LockWaitMinutes))
    }
    catch [System.Threading.AbandonedMutexException] {
        $haveLock = $true
    }
    if (-not $haveLock) {
        Write-Error "Gave up waiting for the other check run"
        exit 1
    }
}

$prevAppData = $env:APPDATA
$tempAppData = Join-Path ([System.IO.Path]::GetTempPath()) ("NewfoundExile_checks_" + [System.Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempAppData -Force | Out-Null

$results = New-Object System.Collections.Generic.List[object]
$totalWatch = [System.Diagnostics.Stopwatch]::StartNew()
$failedCount = 0

try {
    $env:APPDATA = $tempAppData
    Write-Host ("Isolated APPDATA: {0}" -f $tempAppData)

    foreach ($rel in $selected) {
        $diskPath = Join-Path $ProjectPath ($rel -replace '/', '\')
        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        $keyLines = New-Object System.Collections.Generic.List[string]
        $exitCode = 0

        if (-not (Test-Path -LiteralPath $diskPath)) {
            $exitCode = 1
            $keyLines.Add("[FAIL] Missing script: $rel")
        }
        else {
            $prevPref = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            $displayArgs = @('--headless')
            if ($rel -in @('tools/verify_sky_garden.gd', 'tools/verify_sky_dual.gd', 'tools/verify_sky_training.gd') -and $env:SKY_DUAL_CAPTURE -eq '1') {
                $displayArgs = @('--resolution', '1440x1440', '--max-fps', '60')
            }
            if ($rel -in @('tools/capture_monster_motion.gd', 'tools/capture_ninja_skills_polish.gd', 'tools/capture_base_shield.gd', 'tools/capture_warrior_skills_v2.gd')) {
                $displayArgs = @('--resolution', '1280x720', '--max-fps', '60')
            }
            if ($rel -eq 'tools/bench_skill_balance.gd') {
                # Reference balance bench: fixed 60 fps so it runs as fast as the CPU allows.
                $displayArgs = @('--headless', '--fixed-fps', '60')
            }
            if ($rel -eq 'tools/capture_sky_garden.gd') {
                $displayArgs = @('--resolution', '1672x941', '--max-fps', '60')
            }
            $rawOutput = & $GodotExe @displayArgs --path $ProjectPath --script ("res://" + $rel) 2>&1
            $exitCode = $LASTEXITCODE
            $ErrorActionPreference = $prevPref

            foreach ($item in $rawOutput) {
                $line = "$item"
                if ($exitCode -ne 0 -or $line.TrimStart() -match '^(VERIFY_|CAPTURE_|BASE_CHECK|BENCH_BASELINE|BENCH_SKILL_BALANCE|\[FAIL\]|ERROR|SCRIPT ERROR)') {
                    $keyLines.Add($line)
                }
            }
        }

        $watch.Stop()
        $status = if ($exitCode -eq 0) { 'PASS' } else { 'FAIL' }
        if ($exitCode -ne 0) {
            $failedCount++
        }

        Write-Host ("[{0}] {1} ({2} ms, exit={3})" -f $status, $rel, $watch.ElapsedMilliseconds, $exitCode)
        foreach ($line in $keyLines) {
            Write-Host ("  {0}" -f $line)
        }

        $results.Add([pscustomobject]@{
            Script   = $rel
            Status   = $status
            ExitCode = $exitCode
            Ms       = $watch.ElapsedMilliseconds
        })
    }
}
finally {
    $totalWatch.Stop()
    $env:APPDATA = $prevAppData
    $lock.ReleaseMutex()
    $lock.Dispose()
    if (Test-Path -LiteralPath $tempAppData) {
        Remove-Item -LiteralPath $tempAppData -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ""
Write-Host ("=== Summary (suite={0}, total={1} ms, failed={2}) ===" -f $Suite, $totalWatch.ElapsedMilliseconds, $failedCount)
foreach ($r in $results) {
    Write-Host ("{0,-4} {1,-38} {2,7} ms  exit={3}" -f $r.Status, $r.Script, $r.Ms, $r.ExitCode)
}

if ($failedCount -gt 0) {
    exit 1
}
exit 0
