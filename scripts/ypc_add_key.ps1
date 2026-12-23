# Dua khoa SSH cua may dev len YPC de dang nhap khong can mat khau.
# Chay 1 lan trong terminal: powershell -ExecutionPolicy Bypass -File scripts\ypc_add_key.ps1
# Se hoi mat khau tai khoan admin tren YPC dung 1 lan.
param(
    [string]$HostAlias = "ypc",
    [string]$PubKey = "$env:USERPROFILE\.ssh\id_ed25519_ypc.pub"
)

$key = (Get-Content $PubKey -Raw).Trim()

# Windows OpenSSH: tai khoan Administrators doc khoa o ProgramData, khong phai ~/.ssh
$remote = @"
`$key = '$key'
`$p = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
`$isAdmin = `$p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (`$isAdmin) {
    `$f = Join-Path `$env:ProgramData 'ssh\administrators_authorized_keys'
} else {
    `$d = Join-Path `$env:USERPROFILE '.ssh'
    New-Item -ItemType Directory -Force `$d | Out-Null
    `$f = Join-Path `$d 'authorized_keys'
}
`$have = (Test-Path `$f) -and ((Get-Content `$f -Raw) -match [regex]::Escape(`$key))
if (-not `$have) { Add-Content -Path `$f -Value `$key -Encoding ascii }
if (`$isAdmin) { icacls `$f /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null }
"OK: `$f"
"@

$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($remote))
ssh -o PreferredAuthentications=password,keyboard-interactive $HostAlias "powershell -NoProfile -NonInteractive -EncodedCommand $encoded"
if ($LASTEXITCODE -eq 0) {
    Write-Host "Kiem tra dang nhap bang khoa..."
    ssh -o BatchMode=yes $HostAlias "hostname"
}
