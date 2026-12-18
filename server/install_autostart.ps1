# Registers the "Looplane Server" task: starts the server (without a console window)
# whenever this user logs in to Windows. Run again after moving the project folder.
# If Windows refuses the task (e.g. another account on this PC already owns one with
# this name, or this account may not create tasks), a shortcut in this user's Startup
# folder is used instead.
#   powershell -ExecutionPolicy Bypass -File server\install_autostart.ps1
#   powershell -ExecutionPolicy Bypass -File server\install_autostart.ps1 -StartNow
#   powershell -ExecutionPolicy Bypass -File server\install_autostart.ps1 -Remove
param([switch]$Remove, [switch]$StartNow)

$ErrorActionPreference = "Stop"
$taskName = "Looplane Server"
$user = "$env:USERDOMAIN\$env:USERNAME"
$shortcut = Join-Path ([Environment]::GetFolderPath("Startup")) "Looplane Server.lnk"

# Only a task that runs as this user is ours: never touch another account's task.
function Get-OwnTask {
    $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($task -and ($task.Principal.UserId -eq $env:USERNAME -or $task.Principal.UserId -eq $user)) { return $task }
    return $null
}

if ($Remove) {
    if (Get-OwnTask) { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue }
    Remove-Item $shortcut -ErrorAction SilentlyContinue
    Write-Host "Usunieto autostart '$taskName'."
    exit 0
}

$serverDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$pythonw = Join-Path $serverDir "venv\Scripts\pythonw.exe"
if (-not (Test-Path $pythonw)) { throw "Brak $pythonw. Najpierw utworz venv (zob. README)." }

$useTask = $true
try {
    $action = New-ScheduledTaskAction -Execute $pythonw -Argument "main.py" -WorkingDirectory $serverDir
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
        -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings `
        -Principal $principal -Description "Looplane: serwer muzyczny (Desktop\music)" -Force | Out-Null
    Remove-Item $shortcut -ErrorAction SilentlyContinue
    Write-Host "Zarejestrowano zadanie '$taskName' (start po zalogowaniu)."
} catch {
    $useTask = $false
    $wsh = New-Object -ComObject WScript.Shell
    $lnk = $wsh.CreateShortcut($shortcut)
    $lnk.TargetPath = $pythonw
    $lnk.Arguments = "main.py"
    $lnk.WorkingDirectory = $serverDir
    $lnk.Description = "Looplane: serwer muzyczny"
    $lnk.Save()
    Write-Host "Zadanie niedostepne, dodano skrot do Autostartu: $shortcut"
}

if ($StartNow) {
    if ($useTask) { Start-ScheduledTask -TaskName $taskName }
    else { Start-Process -FilePath $pythonw -ArgumentList "main.py" -WorkingDirectory $serverDir -WindowStyle Hidden }
}
