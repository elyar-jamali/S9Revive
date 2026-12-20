# Windows PowerShell 5.1 / PowerShell 7 interactive setup preview.
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
foreach ($tool in @('ssh.exe','ssh-keygen.exe','tar.exe')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { Write-Host "Missing host tool: $tool" -ForegroundColor Red; exit 1 }
}
function Paint($message, $color) { if ($env:NO_COLOR) { Write-Host $message } else { Write-Host $message -ForegroundColor $color } }
function Info($message) { Paint $message Cyan }
function Good($message) { Paint $message Green }
function Warn($message) { Paint $message Yellow }
function Bad($message) { Paint $message Red }
function Missing($message) {
    if ($env:NO_COLOR) { Write-Host $message; return }
    if ($Host.UI.SupportsVirtualTerminal) { $esc = [char]27; Write-Host "${esc}[38;5;208m${message}${esc}[0m" }
    else { Write-Host $message -ForegroundColor DarkYellow }
}
function Rule { Paint ('-' * 56) DarkGray }
function Confirm-Action($message) { return ((Read-Host "$message [y/N]") -match '^[yY]$') }
function Show-Line([string]$line) {
    switch -Regex ($line) {
        '^OK(?: |:)|^Platform compatibility check passed\.|^S9Revive v[0-9.]+ installed\.$|^S9Revive uninstalled\.' { Good $line; break }
        '^MISSING ' { Missing $line; break }
        '^WARNING |^WARNING:' { Warn $line; break }
        '^ERROR |^ERROR:|^Error:' { Bad $line; break }
        default { Write-Host $line }
    }
}
function ConvertTo-IPv4Number([string]$ip) {
    $b = [System.Net.IPAddress]::Parse($ip).GetAddressBytes()
    return ([long]$b[0]*16777216 + [long]$b[1]*65536 + [long]$b[2]*256 + [long]$b[3])
}
function ConvertFrom-IPv4Number([long]$n) {
    return ('{0}.{1}.{2}.{3}' -f (($n -shr 24) -band 255),(($n -shr 16) -band 255),(($n -shr 8) -band 255),($n -band 255))
}
function Pause-Menu {
    Rule
    Paint 'Press any key to continue...' Gray
    try { [void]$Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown') } catch { [void](Read-Host 'Press Enter to continue') }
}
function Manual-Device {
    $candidate = (Read-Host 'Board IPv4 address or hostname').Trim()
    if ($candidate -notmatch '^[a-zA-Z0-9][a-zA-Z0-9.-]*$') { Warn 'Invalid address.'; return }
    $value = Read-Host 'SSH port [22]'
    if (-not $value) { $value='22' }
    $n=0
    if (-not [int]::TryParse($value,[ref]$n) -or $n -lt 1 -or $n -gt 65535) { Warn 'Invalid SSH port.'; return }
    return [pscustomobject]@{Address=$candidate;Port=$n}
}
function Find-Devices {
    $active = @(Get-NetIPInterface -AddressFamily IPv4 | Where-Object ConnectionState -eq 'Connected' | Select-Object -ExpandProperty InterfaceIndex)
    $interfaces = @(Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceIndex -in $active -and $_.IPAddress -notmatch '^127\.' -and $_.AddressState -eq 'Preferred' -and $_.PrefixLength -lt 32 })
    $ownAddresses=@($interfaces | Select-Object -ExpandProperty IPAddress)
    $found=@{}; $scanned=@{}
    Info 'Scanning active local networks for TCP port 22...'
    foreach ($nic in $interfaces) {
        $own=ConvertTo-IPv4Number $nic.IPAddress
        $prefix=[Math]::Max(24,[int]$nic.PrefixLength)
        $size=[long][Math]::Pow(2,32-$prefix); $start=$own-($own%$size); $last=$start+$size-1
        $first=$start; $end=$last
        if ($nic.PrefixLength -le 30) { $first++; $end-- }
        $key="$($nic.InterfaceIndex):$first-$end"
        if ($scanned.ContainsKey($key)) { continue }; $scanned[$key]=$true
        for ($base=$first; $base -le $end; $base+=64) {
            $batch=@()
            for ($j=$base; $j -le [Math]::Min($end,$base+63); $j++) {
                $ip=ConvertFrom-IPv4Number $j
                if ($ip -in $ownAddresses -or $found.ContainsKey($ip)) { continue }
                $client=New-Object System.Net.Sockets.TcpClient
                try { $client.Client.Bind((New-Object System.Net.IPEndPoint -ArgumentList ([System.Net.IPAddress]::Parse($nic.IPAddress)),0)); $ar=$client.BeginConnect($ip,22,$null,$null); $batch+=@([pscustomobject]@{IP=$ip;Client=$client;Async=$ar}) } catch { $client.Close() }
            }
            if ($batch.Count) { Start-Sleep -Milliseconds 450 }
            foreach ($probe in $batch) {
                try { if ($probe.Async.IsCompleted) { $probe.Client.EndConnect($probe.Async); if ($probe.Client.Connected) { $found[$probe.IP]=$true } } } catch {} finally { $probe.Client.Close() }
            }
        }
    }
    return @($found.Keys | Sort-Object {ConvertTo-IPv4Number $_})
}
$device=$null
$devices=@()
$scan=$true
while (-not $device) {
    Clear-Host
    Info 'S9Revive Setup | Windows | Elyar Jamali'; Rule
    if ($scan) { try { $devices=@(Find-Devices) } catch { Warn ('Network scan failed: '+$_.Exception.Message); $devices=@() }; $scan=$false }
    Rule; Info 'AVAILABLE SSH DEVICES (TCP 22)'
    for ($i=0; $i -lt $devices.Count; $i++) { Write-Host ('  [{0}] {1}' -f ($i+1),$devices[$i]) }
    if (-not $devices.Count) {
        Warn '[WARNING] No SSH devices found.'
        Warn 'Make sure the board is powered on.'
        Warn 'Connect the computer and board to the same local network.'
        Warn 'Make sure SSH is enabled.'
        Warn 'Check AP / Client Isolation settings.'
        Warn 'If you know the IP address, enter it manually.'
    }
    Rule; Write-Host '  [R] Scan again'; Write-Host '  [M] Enter manually'; Write-Host '  [0] Exit'; Rule
    $pick=Read-Host 'Select device'; $n=0
    switch -Regex ($pick) {
        '^[rR]$' { $scan=$true; break }
        '^[mM]$' { $device=Manual-Device; if (-not $device) { Pause-Menu }; break }
        '^0$' { return }
        default { if ([int]::TryParse($pick,[ref]$n) -and $n -ge 1 -and $n -le $devices.Count) { $device=[pscustomobject]@{Address=$devices[$n-1];Port=22} } else { Warn 'Invalid selection.'; Pause-Menu } }
    }
}
$address=$device.Address
$sshPort=$device.Port
function ConvertTo-Octal([byte[]]$bytes) {
    $builder=New-Object System.Text.StringBuilder
    foreach ($b in $bytes) { [void]$builder.Append('\0'); [void]$builder.Append([Convert]::ToString([int]$b,8).PadLeft(3,'0')) }
    return $builder.ToString()
}
$target = "root@$address"
$previousPreference = $ErrorActionPreference
try {
    $ErrorActionPreference = 'Continue'
    $probe = (& ssh.exe -p $sshPort -T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=8 $target true 2>&1 | Out-String)
} finally { $ErrorActionPreference = $previousPreference }
if ($probe -match 'REMOTE HOST IDENTIFICATION HAS CHANGED') {
    Warn $probe
    Warn 'Verify the new fingerprint on the board serial console: dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key (or the matching host-key type).'
    Warn 'A changed key may indicate another device or an intercepted connection.'
    $verified = Read-Host 'Have you verified the new fingerprint? Remove the old key for this host/port only? [yes/no]'
    if (([string]$verified).Trim() -ne 'yes') { Info 'Setup cancelled. No stored SSH key changed.'; return }
    $keyHost = if ($sshPort -eq 22) { $address } else { "[${address}]:$sshPort" }
    & ssh-keygen.exe -R $keyHost
    if ($LASTEXITCODE -ne 0) { throw 'Could not remove the old host key.' }
}
$id = [guid]::NewGuid().ToString('N')
$marker = "S9REVIVE_$id"
$remote = "/tmp/s9revive-setup-$id"
$local = Join-Path ([System.IO.Path]::GetTempPath()) "s9revive-setup-$id"
$session = $null
function Wait-Session([string]$expected) {
    while ($true) {
        $line = $session.StandardOutput.ReadLine()
        if ($null -eq $line) { throw 'SSH session closed unexpectedly. Check connection and device state.' }
        if ($line -eq "$marker $expected") { return }
        Show-Line $line
    }
}
function Send-SessionLine([string]$line) {
    # ASCII protocol, explicit LF and no encoding preamble on any PowerShell version.
    $bytes = [System.Text.Encoding]::ASCII.GetBytes($line + "`n")
    try {
        $session.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
        $session.StandardInput.BaseStream.Flush()
    } catch { throw 'SSH connection closed before request completed. Check host-key, authentication and network errors above; do not retry an interrupted write blindly.' }
}
function Invoke-Device([string]$action) {
    $script:extplan = $null
    $script:extstate = $null
    Send-SessionLine $action
    while ($true) {
        $line = $session.StandardOutput.ReadLine()
        if ($null -eq $line) { throw 'SSH session lost. Inspect device state before retrying.' }
        if ($line -match "^$marker RESULT ([0-9]+)$") { return [int]$Matches[1] }
        if ($line -match '^EXTROOT_(ACTIVE|REQUIRED|NOT_REQUIRED)$') { $script:extstate = $line }
        if ($line -match '^EXTROOT_PLAN ([a-f0-9]{64})$') { $script:extplan = $Matches[1] }
        Show-Line $line
    }
}
function Check-Requirements { Rule; $rc = Invoke-Device 'check'; Rule; return ($rc -eq 0) }
function Close-Session {
    if ($null -ne $script:session) {
        try {
            if (-not $script:session.HasExited) {
                $script:session.StandardInput.BaseStream.Close()
                if (-not $script:session.WaitForExit(5000)) { $script:session.Kill(); Warn "SSH closed; inspect temporary staging if needed: $remote" }
            }
        } catch { Warn "SSH cleanup incomplete; inspect $remote" }
        $script:session.Dispose()
        $script:session = $null
    }
}
function Open-Session([string]$strict) {
    $script:id = [guid]::NewGuid().ToString('N')
    $script:marker = "S9REVIVE_$id"
    $script:remote = "/tmp/s9revive-setup-$id"
    # POSIX shell printf decodes the trusted bootstrap without extra device tools.
    $command = 'IFS= read -r boot || exit 1; exec sh -c "$(printf ''%b'' "$boot")" sh ' + $id
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Command ssh.exe).Source
    $psi.Arguments = '-p ' + $sshPort + ' -T -o StrictHostKeyChecking=' + $strict + ' -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o NumberOfPasswordPrompts=1 ' + $target + ' "' + $command.Replace('"','\"') + '"'
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.CreateNoWindow = $false
    Info 'Connecting to device. Enter the SSH password if requested.'
    $script:session = [System.Diagnostics.Process]::Start($psi)
    Send-SessionLine $bootstrap
    Wait-Session 'READY'
    Send-SessionLine $hash
    for ($i = 0; $i -lt $encoded.Length; $i += 2560) { Send-SessionLine ($encoded.Substring($i,[Math]::Min(2560,$encoded.Length-$i))) }
    Send-SessionLine 'END'
    Wait-Session 'STAGED'
    Good '[OK] Payload verified. SSH session ready.'
}
function Wait-Reboot {
    Info 'Waiting for the board to reboot and SSH to become available...'
    Start-Sleep -Seconds 5
    for ($n=0; $n -lt 60; $n++) {
        $client = New-Object System.Net.Sockets.TcpClient
        try {
            $ar = $client.BeginConnect($address,$sshPort,$null,$null)
            if ($ar.AsyncWaitHandle.WaitOne(1500)) {
                $client.EndConnect($ar)
                if ($client.Connected) { return $true }
            }
        } catch {} finally { $client.Close() }
        Start-Sleep -Seconds 2
    }
    return $false
}
function Prepare-SD {
    if ((Invoke-Device 'extroot-plan') -ne 0) { Warn 'Resolve the reported SD preparation error before retrying installation.'; return $false }
    $token = $script:extplan
    if (-not $token) { Info $script:extstate; return ($script:extstate -in @('EXTROOT_ACTIVE','EXTROOT_NOT_REQUIRED')) }
    if (-not (Confirm-Action 'Proceed with the displayed SD partition changes (listed extra partitions will be erased)?')) { return $false }
    if ((Invoke-Device "extroot-apply $token") -ne 0) { Bad 'Preparation failed. Inspect device state before retrying.'; return $false }
    if (-not (Confirm-Action 'Reboot and reconnect now to verify the new overlay?')) {
        Info 'Reboot manually, restart setup and select Install/update. No installation has taken place.'; return $false
    }
    if ((Invoke-Device 'extroot-reboot') -ne 0) { return $false }
    Close-Session
    if (-not (Wait-Reboot)) { throw 'Reconnect timed out. Restart setup manually after boot.' }
    # Reconnect only with the same trusted key; never replace it automatically.
    Open-Session 'yes'
    if ((Invoke-Device 'extroot-status') -eq 0 -and $script:extstate -eq 'EXTROOT_ACTIVE') { Good '[OK] Extroot active after reboot.'; return $true }
    Bad 'Extroot not active after reboot. Installation refused.'; return $false
}
try {
    [void](New-Item -ItemType Directory -Path $local)
    $payload = Join-Path $local 'payload.tar.gz'
    & tar.exe -czf $payload src scripts
    if ($LASTEXITCODE -ne 0) { throw 'Packaging failed.' }
    $hash = (Get-FileHash -LiteralPath $payload -Algorithm SHA256).Hash.ToLowerInvariant()
    $bootstrap = ConvertTo-Octal ([System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'scripts/setup-session.sh')))
    $encoded = ConvertTo-Octal ([System.IO.File]::ReadAllBytes($payload))
    Open-Session 'ask'
    Pause-Menu
    while ($true) {
        Clear-Host
        Rule
        Info 'S9Revive Setup - Main Menu'
        Paint "Device: ${address}:$sshPort (SSH)" Gray
        Rule
        Info 'INSTALLATION'
        Write-Host '  [1] Check requirements       - verify board and required packages'
        Write-Host '  [2] Install prerequisites   - install selected missing packages'
        Write-Host '  [3] Install / update        - prepare SD if needed and deploy S9Revive'
        Rule
        Info 'MANAGEMENT'
        Write-Host '  [4] Installed version       - view device information'
        Write-Host '  [5] Web interface           - open LuCI'
        Rule
        Write-Host '  [0] Exit'
        Rule
        $option=Read-Host 'Select an option'
        if ($option -eq '0') { return }
        Clear-Host
        Info 'S9Revive Setup'; Paint "Device: ${address}:$sshPort (SSH)" Gray; Rule
        $heading=switch ($option) { '1' {'CHECK REQUIREMENTS'} '2' {'INSTALL PREREQUISITES'} '3' {'INSTALL / UPDATE'} '4' {'INSTALLED VERSION'} '5' {'WEB INTERFACE'} default {'SELECTION'} }
        Info $heading; Rule
        switch ($option) {
            '1' { if (-not (Check-Requirements)) { Warn 'Requirements not satisfied.' } }
            '2' {
                [void](Check-Requirements)
                Info 'Select prerequisite package:'
                Write-Host "  [1] luci`n  [2] cgi-io`n  [3] block-mount`n  [4] parted`n  [5] e2fsprogs`n  [6] dosfstools`n  [7] All prerequisites`n  [8] rsync (SD preparation only)`n  [0] Cancel"
                $selection = Read-Host 'Select'
                $packages = switch ($selection) { '1' {'luci'} '2' {'cgi-io'} '3' {'block-mount'} '4' {'parted'} '5' {'e2fsprogs'} '6' {'dosfstools'} '7' {'all'} '8' {'rsync'} default {''} }
                if ($packages -and (Confirm-Action "Install missing packages ($packages) using existing feeds?")) { $rc = Invoke-Device "packages $packages"; Rule; if ($rc -eq 0) { Good '[SUCCESS] Requirements satisfied.' } else { Warn 'Check package output and remaining requirements.' }; Rule }
            }
            '3' {
                if ((Check-Requirements) -and ((Invoke-Device 'extroot-status') -eq 0)) {
                    $ready = $false
                    if ($script:extstate -eq 'EXTROOT_REQUIRED') { Info 'First-time SD preparation required before installation.'; $ready = Prepare-SD }
                    elseif ($script:extstate -in @('EXTROOT_ACTIVE','EXTROOT_NOT_REQUIRED')) { $ready = $true }
                    else { Bad 'Unverified storage state; refusing install.' }
                    if ($ready -and (Confirm-Action 'Install/update S9Revive (preserves storage; resets hostname to S9Revive)?')) {
                        Rule; $rc = Invoke-Device 'install'; Rule
                        if ($rc -eq 0) { Good '[SUCCESS] Installation completed.'; Info "Web interface: http://$address" }
                        else { Bad '[ERROR] Installation failed; inspect output before retrying.' }; Rule
                    }
                } else { Warn 'Resolve requirements and storage checks before installing.' }
            }
            '4' { if ((Invoke-Device 'status') -ne 0) { Bad 'Status unavailable.' } }
            '5' { Start-Process "http://$address" }
            '0' { return }
            default { Warn 'Invalid selection.' }
        }
        Pause-Menu
    }
} catch { Bad $_.Exception.Message; exit 1 }
finally {
    Close-Session
    if (Test-Path -LiteralPath $local) { Remove-Item -LiteralPath $local -Recurse -Force }
}
