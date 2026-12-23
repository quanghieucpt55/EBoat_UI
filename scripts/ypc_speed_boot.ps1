# Speed up YPC boot to EBoat: lock screen off, no password on wake, no Explorer startup delay.
# Requires Administrator.
$ErrorActionPreference = 'Stop'

# 1) Disable lock screen (policy)
$pers = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'
New-Item -Path $pers -Force | Out-Null
New-ItemProperty -Path $pers -Name 'NoLockScreen' -PropertyType DWord -Value 1 -Force | Out-Null

# 2) Do not require sign-in on wake (AC + DC)
powercfg /SETACVALUEINDEX SCHEME_CURRENT SUB_NONE CONSOLELOCK 0 | Out-Null
powercfg /SETDCVALUEINDEX SCHEME_CURRENT SUB_NONE CONSOLELOCK 0 | Out-Null
powercfg /SETACTIVE SCHEME_CURRENT | Out-Null

# 3) Remove Explorer delayed startup (~10s on some Windows 10)
$ser = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'
New-Item -Path $ser -Force | Out-Null
New-ItemProperty -Path $ser -Name 'StartupDelayInMSec' -PropertyType DWord -Value 0 -Force | Out-Null
# Also set for Admin profile via HKU if different (best-effort when run as Admin)
try {
    $sid = (New-Object System.Security.Principal.NTAccount('Admin')).Translate([System.Security.Principal.SecurityIdentifier]).Value
    $ser2 = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize"
    New-Item -Path $ser2 -Force | Out-Null
    New-ItemProperty -Path $ser2 -Name 'StartupDelayInMSec' -PropertyType DWord -Value 0 -Force | Out-Null
} catch {}

# 4) Force auto-logon flag (password may still be required separately)
$wl = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
New-ItemProperty -Path $wl -Name 'AutoAdminLogon' -PropertyType String -Value '1' -Force | Out-Null
New-ItemProperty -Path $wl -Name 'DefaultUserName' -PropertyType String -Value 'Admin' -Force | Out-Null
New-ItemProperty -Path $wl -Name 'ForceAutoLogon' -PropertyType String -Value '1' -Force | Out-Null

# 5) Ensure EBoat task has no delayed start
schtasks /Change /TN 'EBoatHMI' /DELAY 0000:00 2>$null

Write-Output 'DONE'
Write-Output 'NOTE: If Windows login screen still appears, AutoAdminLogon needs DefaultPassword set (account has a password).'
Write-Output 'Provide the Admin password so it can be written securely to Winlogon DefaultPassword.'
