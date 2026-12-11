@echo off
chcp 936 >nul
setlocal DisableDelayedExpansion
title 其他盘安全清理工具（增强版）

:: ============================================================================
:: 其他盘安全清理工具（增强版，D / E / F 等非系统盘专用）
:: 设计原则：
::   1. 只处理非系统盘；盘符只能从检测到的列表中按键选择，杜绝误选 C 盘
::   2. 所有清理项均“先扫描预览 -> 按编号或 A 选择 -> 确认后执行”
::   3. 安装包 / 重复文件一律移入回收站，可随时还原；垃圾文件才会直接删除
::   4. 自动保护游戏库与软件安装目录（Steam / WeGame / Epic / 米哈游 / Program Files
::      及任何含 .dll 的程序目录），避免删除游戏或软件运行所需文件
::   5. 支持自定义排除目录；所有删除 / 移动操作写入操作日志，可追溯
:: ============================================================================

"%SystemRoot%\System32\fltmc.exe" >nul 2>&1
if errorlevel 1 (
    echo.
    echo [提示] 正在请求管理员权限以完整扫描磁盘与清理回收站...
    set "SELF_PATH=%~f0"
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:SELF_PATH -Verb RunAs" >nul 2>&1
    if errorlevel 1 (
        echo.
        echo [提示] 未获得管理员权限，请右键本脚本选择“以管理员身份运行”。
        echo.
        pause
    )
    exit /b
)

set "SELF_BAT=%~f0"
mode con cols=100 lines=40 >nul 2>&1
set "TARGET_DRIVE="

:SelectDrive
cls
echo.
echo  ================================================================================================
echo                              其他盘安全清理工具（增强版）- 选择目标磁盘
echo  ================================================================================================
call :RunPS LIST_DRIVES
echo  ------------------------------------------------------------------------------------------------
set "DRV_LETTERS=NONE"
for /f "delims=" %%L in ('powershell -NoProfile -Command "$s=$env:SystemDrive.Substring(0,1).ToUpper(); $l=''; foreach($d in [IO.DriveInfo]::GetDrives()){ if($d.IsReady -and ($d.DriveType -eq 'Fixed' -or $d.DriveType -eq 'Removable')){ $c=$d.Name.Substring(0,1).ToUpper(); if($c -ne 'C' -and $c -ne $s -and $c -ne 'X'){ $l+=$c } } }; if($l){$l}else{'NONE'}" 2^>nul') do set "DRV_LETTERS=%%L"
if "%DRV_LETTERS%"=="NONE" (
    echo   未检测到可清理的非系统盘，按任意键退出...
    pause >nul
    goto :ExitTool
)
echo   直接按下目标盘符字母即可选择 [可选: %DRV_LETTERS%]，按 X 退出。
echo.
<nul set /p="  请选择目标磁盘: "
choice /c %DRV_LETTERS%X /n
set /a "PICK_IDX=%errorlevel%-1"
call set "PICK=%%DRV_LETTERS:~%PICK_IDX%,1%%"
if "%PICK%"=="" goto :ExitTool
set "TARGET_DRIVE=%PICK%"

:MainMenu
call :GetDriveInfo
cls
echo.
echo  ================================================================================================
echo                              其他盘安全清理工具（当前目标: %TARGET_DRIVE% 盘）
echo  ================================================================================================
echo   目标磁盘 : %TARGET_DRIVE%:\ [%DRV_LABEL%]   总容量 %DRV_TOTAL_GB% GB  ^|  可用 %DRV_FREE_GB% GB  ^|  已用 %DRV_USED_PCT%%%
echo   回收站   : %TARGET_DRIVE% 盘回收站当前占用 %RB_SIZE%
echo  ------------------------------------------------------------------------------------------------
echo   安全说明：自动保护游戏库与软件安装目录；安装包 / 重复文件移入回收站可还原；操作全程记录日志。
echo  ------------------------------------------------------------------------------------------------
echo.
echo   [1]  垃圾与下载残留清理   （.tmp / .dmp / Office锁文件 / Thumbs.db / 30天前未完成下载）
echo   [2]  软件与游戏纯缓存清理 （ShaderCache / GPUCache / CrashDumps 等，可按编号选择）
echo   [3]  大安装包与镜像清理   （^>30MB 安装包 / ISO，跳过软件目录，按编号移入回收站）
echo   [4]  安全清理空文件夹     （跳过游戏库 / 程序目录 / 代码仓库 / 7天内目录）
echo   [5]  空间占用与大文件分析 （一级目录排行 + 文件类型占比 + Top 30 大文件）
echo   [6]  重复文件精确查重     （仅视频/压缩包/镜像/文档/图片等，快速预校验 + SHA256）
echo   [7]  清空 %TARGET_DRIVE% 盘回收站       （真正释放空间，二次确认）
echo.
echo   [8]  编辑自定义排除目录   （写入不希望被扫描的目录，每行一个）
echo   [9]  打开操作日志目录     （查看历次删除 / 移入回收站的文件清单）
echo   [0]  切换其他盘符
echo   [X]  退出工具
echo.
echo  ================================================================================================
<nul set /p="  请直接按对应按键 [1-9 / 0 / X]: "
choice /c 1234567890X /n
if errorlevel 11 goto :ExitTool
if errorlevel 10 goto :SelectDrive
if errorlevel 9 goto :OpenLogDir
if errorlevel 8 goto :EditExcludes
if errorlevel 7 goto :CleanDriveRecycleBin
if errorlevel 6 goto :FindDuplicates
if errorlevel 5 goto :AnalyzeDriveSpace
if errorlevel 4 goto :CleanEmptyDirs
if errorlevel 3 goto :CleanInstallers
if errorlevel 2 goto :CleanAppGameCaches
if errorlevel 1 goto :CleanSafeJunk
goto :MainMenu


:CleanSafeJunk
cls
echo.
echo  ================= [1] %TARGET_DRIVE% 盘垃圾与下载残留清理 =================
echo.
call :GetFreeBytes BEFORE_BYTES
call :RunPS JUNK
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
goto :BackToMain

:CleanAppGameCaches
cls
echo.
echo  ================= [2] %TARGET_DRIVE% 盘软件与游戏纯缓存清理 =================
echo.
call :GetFreeBytes BEFORE_BYTES
call :RunPS CACHE
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
goto :BackToMain

:CleanInstallers
cls
echo.
echo  ============= [3] %TARGET_DRIVE% 盘大安装包与镜像清理（移入回收站） =============
echo.
call :RunPS INSTALLER
goto :BackToMain

:CleanEmptyDirs
cls
echo.
echo  ================= [4] %TARGET_DRIVE% 盘安全空文件夹清理 =================
echo.
call :RunPS EMPTY
goto :BackToMain

:AnalyzeDriveSpace
cls
echo.
echo  ================= [5] %TARGET_DRIVE% 盘空间占用与大文件分析 =================
echo.
call :RunPS ANALYZE
goto :BackToMain

:FindDuplicates
cls
echo.
echo  ============= [6] %TARGET_DRIVE% 盘重复文件精确查重（移入回收站） =============
echo.
call :RunPS DUP
goto :BackToMain

:CleanDriveRecycleBin
echo.
echo.
echo  [警告] 将永久清空 %TARGET_DRIVE% 盘回收站（当前占用 %RB_SIZE%），清空后无法还原！
<nul set /p="  确认清空 %TARGET_DRIVE% 盘回收站？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :MainMenu
echo.
call :GetFreeBytes BEFORE_BYTES
powershell -NoProfile -Command "Clear-RecycleBin -DriveLetter $env:TARGET_DRIVE -Force -ErrorAction SilentlyContinue" >nul 2>&1
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
goto :BackToMain

:EditExcludes
call :RunPS EXCLUDE_EDIT
goto :MainMenu

:OpenLogDir
call :RunPS OPEN_LOG
goto :MainMenu

:BackToMain
echo.
echo  按任意键返回主菜单...
pause >nul
goto :MainMenu


:: ============================================================================
:: 内部公共函数区
:: ============================================================================

:RunPS
set "PS_BLOCK=%~1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:SELF_BAT,[Text.Encoding]::GetEncoding(936)); $c=[regex]::Match($t,'(?ms)^#===PS_COMMON_START===\r?\n(.*?)^#===PS_COMMON_END===').Groups[1].Value; $m=[regex]::Match($t,'(?ms)^#===PS_'+$env:PS_BLOCK+'_START===\r?\n(.*?)^#===PS_'+$env:PS_BLOCK+'_END==='); if($m.Success){ & ([scriptblock]::Create($c + [Environment]::NewLine + $m.Groups[1].Value)) }"
goto :eof

:GetDriveInfo
set "DRV_TOTAL_GB=未知"
set "DRV_FREE_GB=未知"
set "DRV_USED_PCT=未知"
set "DRV_LABEL=本地磁盘"
set "RB_SIZE=0 MB"
for /f "tokens=1-4" %%A in ('powershell -NoProfile -Command "$d=[System.IO.DriveInfo]::new($env:TARGET_DRIVE); '{0:F1} {1:F2} {2:F1} {3}' -f ($d.TotalSize/1GB),($d.AvailableFreeSpace/1GB),(($d.TotalSize-$d.AvailableFreeSpace)/$d.TotalSize*100),($(if([string]::IsNullOrWhiteSpace($d.VolumeLabel)){'本地磁盘'}else{$d.VolumeLabel -replace '\s+','_'}))" 2^>nul') do (
    set "DRV_TOTAL_GB=%%A"
    set "DRV_FREE_GB=%%B"
    set "DRV_USED_PCT=%%C"
    set "DRV_LABEL=%%D"
)
for /f "delims=" %%R in ('powershell -NoProfile -Command "$s=[int64]0; $p=$env:TARGET_DRIVE+':\$RECYCLE.BIN'; if(Test-Path -LiteralPath $p){ Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | ForEach-Object { $s+=$_.Length } }; if($s -ge 1GB){'{0:F2} GB' -f ($s/1GB)}else{'{0:F1} MB' -f ($s/1MB)}" 2^>nul') do set "RB_SIZE=%%R"
goto :eof

:GetFreeBytes
set "%~1=0"
for /f "delims=" %%B in ('powershell -NoProfile -Command "[System.IO.DriveInfo]::new($env:TARGET_DRIVE).AvailableFreeSpace" 2^>nul') do set "%~1=%%B"
goto :eof

:ShowFreedSpace
set "FREED_TEXT=NONE"
for /f "delims=" %%R in ('powershell -NoProfile -Command "$diff=[double]$env:AFTER_BYTES - [double]$env:BEFORE_BYTES; if($diff -le 0){'NONE'} elseif($diff -ge 1GB){'{0:F2} GB' -f ($diff/1GB)} elseif($diff -ge 1MB){'{0:F1} MB' -f ($diff/1MB)} else{'{0:F0} KB' -f ($diff/1KB)}" 2^>nul') do set "FREED_TEXT=%%R"
call :GetDriveInfo
echo.
echo  ============================================================================
if "%FREED_TEXT%"=="NONE" (
    echo    操作结束！本次净释放空间约: 0 MB
) else (
    echo    清理完成！本次释放空间约: %FREED_TEXT%
)
echo    当前 %TARGET_DRIVE% 盘可用空间: %DRV_FREE_GB% GB / %DRV_TOTAL_GB% GB （已用 %DRV_USED_PCT%%%）
echo  ============================================================================
goto :eof

:ExitTool
endlocal
exit /b 0


#===PS_COMMON_START===
$ErrorActionPreference = 'SilentlyContinue'
$Drive = $env:TARGET_DRIVE
$Root = $Drive + ':\'
$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if ([string]::IsNullOrWhiteSpace($DocsDir)) { $DocsDir = $env:USERPROFILE }
$ExcludeFile = Join-Path $DocsDir '其他盘清理_排除目录.txt'
$LogDir = Join-Path $DocsDir '其他盘清理_操作日志'

# 任何层级遇到这些目录名都不进入
$SkipDirNames = @{}
foreach ($n in @('$RECYCLE.BIN', 'System Volume Information', 'Recovery', 'Config.Msi', 'MSOCache',
                 'WindowsApps', 'WpSystem', 'ModifiableWindowsApps', 'WUDownloadCache',
                 '.git', '.svn', '.hg', 'node_modules', '.venv', 'venv', '__pycache__', '.idea', '.vscode')) {
    $SkipDirNames[$n.ToLowerInvariant()] = $true
}

# 游戏库 / 软件安装根目录：查重、安装包、空文件夹、垃圾扫描均不进入
$ProtectedSet = @{}
foreach ($n in @('Program Files', 'Program Files (x86)', 'ProgramData',
                 'Steam', 'SteamLibrary', 'steamapps', 'WeGame', 'WeGameApps', 'Epic Games', 'EpicGames',
                 'Riot Games', 'miHoYo', 'HoYoPlay', 'miHoYo Launcher', 'Genshin Impact', 'Star Rail', 'ZenlessZoneZero',
                 'Battle.net', 'Blizzard', 'Ubisoft', 'Ubisoft Game Launcher', 'EA Games', 'EA App', 'Origin Games',
                 'XboxGames', 'GOG Games', 'GOG Galaxy', 'Rockstar Games', 'Tencent Games', 'NetEase', 'Netease Games')) {
    $ProtectedSet[$n.ToLowerInvariant()] = $true
}

# 自定义排除目录
$Excludes = New-Object System.Collections.Generic.List[string]
if (Test-Path -LiteralPath $ExcludeFile) {
    foreach ($line in (Get-Content -LiteralPath $ExcludeFile -Encoding UTF8)) {
        $l = $line.Trim().Trim('"')
        if ($l -eq '' -or $l.StartsWith('#')) { continue }
        if (-not $l.EndsWith('\')) { $l = $l + '\' }
        $Excludes.Add($l)
    }
}

function Test-Excluded([string]$path) {
    if ($Excludes.Count -eq 0) { return $false }
    $p = $path
    if (-not $p.EndsWith('\')) { $p = $p + '\' }
    foreach ($ex in $Excludes) {
        if ($p.StartsWith($ex, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Format-Size([double]$bytes) {
    if ($bytes -ge 1GB) { return ('{0:F2} GB' -f ($bytes / 1GB)) }
    if ($bytes -ge 1MB) { return ('{0:F1} MB' -f ($bytes / 1MB)) }
    return ('{0:F0} KB' -f ($bytes / 1KB))
}

function Write-OpLog([string]$action, [string]$path, [double]$size) {
    try {
        if (-not (Test-Path -LiteralPath $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }
        $logFile = Join-Path $LogDir ((Get-Date -Format 'yyyyMMdd') + '.log')
        $line = '[{0}] [{1}] {2}  {3}' -f (Get-Date -Format 'HH:mm:ss'), $action, (Format-Size $size), $path
        [System.IO.File]::AppendAllText($logFile, $line + [Environment]::NewLine, (New-Object System.Text.UTF8Encoding($true)))
    } catch {}
}

Add-Type -AssemblyName Microsoft.VisualBasic
function Move-ToRecycle([string]$path, [double]$size) {
    try {
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($path,
            [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
            [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin)
        Write-OpLog '移入回收站' $path $size
        return $true
    } catch { return $false }
}

function Remove-FilePermanent([string]$path, [double]$size) {
    try {
        $fi = [System.IO.FileInfo]::new($path)
        if ($fi.IsReadOnly) { $fi.IsReadOnly = $false }
        $fi.Delete()
        Write-OpLog '删除' $path $size
        return $true
    } catch { return $false }
}

# 读取编号选择：支持 1,3,5 / 2-6 / A(全部)，回车取消
function Read-Selection([string]$prompt, [int]$max) {
    $sel = Read-Host $prompt
    if ([string]::IsNullOrWhiteSpace($sel)) { return @() }
    if ($sel.Trim() -in @('A', 'a')) { return @(1..$max) }
    $out = New-Object System.Collections.Generic.List[int]
    foreach ($tok in ($sel -split '[,，\s]+')) {
        if ($tok -match '^(\d+)-(\d+)$') {
            for ($i = [int]$Matches[1]; $i -le [int]$Matches[2]; $i++) {
                if ($i -ge 1 -and $i -le $max -and -not $out.Contains($i)) { $out.Add($i) }
            }
        } elseif ($tok -match '^\d+$') {
            $i = [int]$tok
            if ($i -ge 1 -and $i -le $max -and -not $out.Contains($i)) { $out.Add($i) }
        }
    }
    return @($out.ToArray())
}

# 通用文件遍历器（带进度、排除、保护目录跳过）
function Get-DriveFiles {
    param(
        [int64]$MinSize = 0,
        [hashtable]$Exts = $null,
        [hashtable]$Names = $null,
        [string[]]$Prefixes = $null,
        [switch]$SkipProtected
    )
    $result = New-Object System.Collections.Generic.List[object]
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($Root)
    $dirCount = 0
    while ($stack.Count -gt 0) {
        $cur = $stack.Pop()
        $dirCount++
        if (($dirCount % 2000) -eq 0) { Write-Host -NoNewline ("`r  正在扫描... 已遍历 {0} 个目录" -f $dirCount) }
        try {
            $di = [System.IO.DirectoryInfo]::new($cur)
            $files = $di.GetFiles()
        } catch { continue }
        $hasDll = $false
        foreach ($f in $files) { if ($f.Extension -ieq '.dll') { $hasDll = $true; break } }
        foreach ($f in $files) {
            if ($f.Length -lt $MinSize) { continue }
            $lname = $f.Name.ToLowerInvariant()
            $match = $false
            if ($Names -and $Names.ContainsKey($lname)) { $match = $true }
            elseif ($Exts -and $Exts.ContainsKey($f.Extension.ToLowerInvariant())) { $match = $true }
            elseif ($Prefixes) { foreach ($px in $Prefixes) { if ($lname.StartsWith($px)) { $match = $true; break } } }
            if ($match) { $result.Add([PSCustomObject]@{ File = $f; InSoftwareDir = $hasDll }) }
        }
        try { $subs = $di.GetDirectories() } catch { continue }
        foreach ($s in $subs) {
            if (($s.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
            $ln = $s.Name.ToLowerInvariant()
            if ($ln.StartsWith('.') -or $SkipDirNames.ContainsKey($ln)) { continue }
            if ($SkipProtected -and $ProtectedSet.ContainsKey($ln)) { continue }
            if (Test-Excluded $s.FullName) { continue }
            $stack.Push($s.FullName)
        }
    }
    Write-Host ("`r  扫描完成，共遍历 {0} 个目录。                    " -f $dirCount)
    Write-Host ''
    return ,$result
}

if (-not (Test-Path -LiteralPath $Root)) {
    Write-Host ('  [错误] 磁盘 {0} 当前不可用（可能已拔出），请返回切换盘符。' -f $Root) -ForegroundColor Red
    return
}
#===PS_COMMON_END===


#===PS_LIST_DRIVES_START===
$sys = $env:SystemDrive.Substring(0, 1).ToUpper()
$drives = [System.IO.DriveInfo]::GetDrives() | Where-Object {
    $_.IsReady -and $_.Name.Substring(0, 1).ToUpper() -notin @('C', $sys, 'X') -and ($_.DriveType -eq 'Fixed' -or $_.DriveType -eq 'Removable')
}
if (-not $drives) {
    Write-Host '   未检测到可用的非系统盘。' -ForegroundColor Yellow
} else {
    foreach ($d in $drives) {
        $lbl = if ([string]::IsNullOrWhiteSpace($d.VolumeLabel)) { '本地磁盘' } else { $d.VolumeLabel }
        $pct = (($d.TotalSize - $d.AvailableFreeSpace) / $d.TotalSize) * 100
        $typeStr = if ($d.DriveType -eq 'Removable') { '可移动盘' } else { '本地磁盘' }
        $bar = ('#' * [math]::Round($pct / 5)).PadRight(20, '.')
        Write-Host ('   [{0}] {1,-10} {2}  总 {3,7:F1} GB  可用 {4,7:F2} GB  [{5}] {6,4:F1}%' -f $d.Name.Substring(0, 1), $lbl, $typeStr, ($d.TotalSize / 1GB), ($d.AvailableFreeSpace / 1GB), $bar, $pct)
    }
}
#===PS_LIST_DRIVES_END===


#===PS_JUNK_START===
Write-Host ('正在扫描 {0} 盘的垃圾文件与过期下载残留（已自动跳过游戏库与软件目录）...' -f $Drive) -ForegroundColor Cyan
$tmpExts = @{ '.tmp' = 1; '.temp' = 1; '.dmp' = 1; '.mdmp' = 1; '.hdmp' = 1; '.chk' = 1 }
$dlExts  = @{ '.crdownload' = 1; '.part' = 1; '.partial' = 1; '.download' = 1; '.!ut' = 1; '.td' = 1; '.bc!' = 1; '.xltd' = 1; '.opdownload' = 1; '.aria2' = 1 }
$allExts = @{}
foreach ($k in $tmpExts.Keys) { $allExts[$k] = 1 }
foreach ($k in $dlExts.Keys) { $allExts[$k] = 1 }
$names = @{ 'thumbs.db' = 1; 'ehthumbs.db' = 1; '.ds_store' = 1 }

$raw = Get-DriveFiles -Exts $allExts -Names $names -Prefixes @('~$') -SkipProtected
$now = Get-Date
$found = New-Object System.Collections.Generic.List[object]
foreach ($r in $raw) {
    $f = $r.File
    $ext = $f.Extension.ToLowerInvariant()
    $lname = $f.Name.ToLowerInvariant()
    $age = ($now - $f.LastWriteTime).TotalDays
    $cat = $null
    if ($names.ContainsKey($lname)) { $cat = '缩略图缓存' }
    elseif ($lname.StartsWith('~$')) { if ($f.Length -le 8192 -and $age -ge 3) { $cat = 'Office 残留锁文件' } }
    elseif ($tmpExts.ContainsKey($ext)) { if ($age -ge 3) { $cat = '临时/转储文件 (3天前)' } }
    elseif ($dlExts.ContainsKey($ext)) { if ($age -ge 30) { $cat = '未完成下载 (30天前)' } }
    if ($cat) { $found.Add([PSCustomObject]@{ Cat = $cat; Size = $f.Length; Path = $f.FullName }) }
}

if ($found.Count -eq 0) {
    Write-Host '  [结果] 未发现可安全清理的垃圾文件，磁盘很干净！' -ForegroundColor Green
    return
}

$cats = @($found | Group-Object Cat | Sort-Object Name)
$total = 0; foreach ($x in $found) { $total += $x.Size }
Write-Host ('  共发现 {0} 个垃圾文件，合计 {1}，分类如下：' -f $found.Count, (Format-Size $total)) -ForegroundColor Yellow
Write-Host ''
for ($i = 0; $i -lt $cats.Count; $i++) {
    $s = 0; foreach ($x in $cats[$i].Group) { $s += $x.Size }
    Write-Host ('   [{0}] {1,-22} {2,6} 个   {3,10}' -f ($i + 1), $cats[$i].Name, $cats[$i].Count, (Format-Size $s))
}
Write-Host ''
Write-Host '  体积最大的前 15 个：' -ForegroundColor Cyan
$found | Sort-Object Size -Descending | Select-Object -First 15 | ForEach-Object {
    Write-Host ('    {0,10}  [{1}] {2}' -f (Format-Size $_.Size), $_.Cat, $_.Path)
}
Write-Host ''
$picked = Read-Selection '  输入要清理的分类编号（如 1,3 或 A=全部，回车取消）' $cats.Count
if (-not $picked -or $picked.Count -eq 0) { Write-Host '  已取消操作，未删除任何文件。'; return }

$ok = 0; $skip = 0
foreach ($idx in $picked) {
    foreach ($x in $cats[$idx - 1].Group) {
        if (Remove-FilePermanent $x.Path $x.Size) { $ok++ } else { $skip++ }
    }
}
Write-Host ('  [完成] 已删除 {0} 个文件（占用/受保护跳过 {1} 个），记录已写入操作日志。' -f $ok, $skip) -ForegroundColor Green
#===PS_JUNK_END===


#===PS_CACHE_START===
Write-Host ('正在扫描 {0} 盘中软件与游戏的纯缓存 / 崩溃转储目录...' -f $Drive) -ForegroundColor Cyan
Write-Host ''
$cacheNames = @{}
foreach ($n in @('GPUCache', 'Code Cache', 'ShaderCache', 'DXCache', 'GLCache', 'D3DSCache', 'CrashDumps', 'CrashReports', 'httpcache', 'npm-cache', 'GrShaderCache', 'DawnCache', 'DawnGraphiteCache', 'DawnWebGPUCache')) {
    $cacheNames[$n.ToLowerInvariant()] = $true
}

function Get-FolderSizeBytes([string]$path) {
    $sum = [int64]0
    $st = New-Object System.Collections.Generic.Stack[string]
    $st.Push($path)
    while ($st.Count -gt 0) {
        $c = $st.Pop()
        try {
            $d = [System.IO.DirectoryInfo]::new($c)
            foreach ($f in $d.GetFiles()) { $sum += $f.Length }
            foreach ($s in $d.GetDirectories()) {
                if (($s.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0) { $st.Push($s.FullName) }
            }
        } catch {}
    }
    return $sum
}

$hits = New-Object System.Collections.Generic.List[object]
$stack = New-Object System.Collections.Generic.Stack[object]
$stack.Push(@{ Path = $Root; Depth = 0 })
$dirCount = 0
while ($stack.Count -gt 0) {
    $node = $stack.Pop()
    if ($node.Depth -gt 8) { continue }
    $dirCount++
    if (($dirCount % 2000) -eq 0) { Write-Host -NoNewline ("`r  正在扫描... 已遍历 {0} 个目录" -f $dirCount) }
    try {
        $di = [System.IO.DirectoryInfo]::new($node.Path)
        foreach ($sub in $di.GetDirectories()) {
            if (($sub.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
            $ln = $sub.Name.ToLowerInvariant()
            if ($SkipDirNames.ContainsKey($ln)) { continue }
            if (Test-Excluded $sub.FullName) { continue }
            $parent = $di.Name.ToLowerInvariant()
            $isCache = $cacheNames.ContainsKey($ln) -or
                       ($ln -eq 'cache_data' -and $parent -eq 'cache') -or
                       ($ln -eq 'dumps' -and $parent -eq 'steam') -or
                       ($ln -eq 'logs' -and ($parent -eq 'steam' -or $parent -eq 'wegame'))
            if ($isCache) {
                $sz = Get-FolderSizeBytes $sub.FullName
                if ($sz -ge 1MB) { $hits.Add([PSCustomObject]@{ Size = $sz; Path = $sub.FullName }) }
            } else {
                $stack.Push(@{ Path = $sub.FullName; Depth = ($node.Depth + 1) })
            }
        }
    } catch {}
}
Write-Host ("`r  扫描完成，共遍历 {0} 个目录。                    " -f $dirCount)
Write-Host ''

if ($hits.Count -eq 0) {
    Write-Host '  [结果] 未发现大于 1 MB 的纯缓存目录。' -ForegroundColor Green
    return
}

$list = @($hits | Sort-Object Size -Descending | Select-Object -First 40)
$total = 0; foreach ($h in $list) { $total += $h.Size }
Write-Host ('  发现以下纯缓存目录（前 {0} 个，合计 {1}）：' -f $list.Count, (Format-Size $total)) -ForegroundColor Yellow
for ($i = 0; $i -lt $list.Count; $i++) {
    Write-Host ('   [{0,2}] {1,10}  {2}' -f ($i + 1), (Format-Size $list[$i].Size), $list[$i].Path)
}
Write-Host ''
Write-Host '  说明：仅清空目录内部文件、保留目录本身，不影响配置与存档；游戏首次启动可能重新编译着色器。'
$picked = Read-Selection '  输入要清理的编号（如 1,3,5 / 2-6 / A=全部，回车取消）' $list.Count
if (-not $picked -or $picked.Count -eq 0) { Write-Host '  已取消操作。'; return }

$done = 0
foreach ($idx in $picked) {
    $h = $list[$idx - 1]
    try {
        $d = [System.IO.DirectoryInfo]::new($h.Path)
        foreach ($f in $d.GetFiles()) { try { $f.Delete() } catch {} }
        foreach ($s in $d.GetDirectories()) { try { $s.Delete($true) } catch {} }
        Write-OpLog '清空缓存目录' $h.Path $h.Size
        $done++
    } catch {}
}
Write-Host ('  [完成] 已清理 {0} 个缓存目录（正在使用的文件已自动跳过）。' -f $done) -ForegroundColor Green
#===PS_CACHE_END===


#===PS_INSTALLER_START===
Write-Host ('正在扫描 {0} 盘大于 30 MB 的安装包与镜像（已跳过游戏库与软件安装目录）...' -f $Drive) -ForegroundColor Cyan
$exts = @{ '.msi' = 1; '.iso' = 1; '.img' = 1; '.msix' = 1; '.msixbundle' = 1; '.appx' = 1; '.exe' = 1 }
$raw = Get-DriveFiles -MinSize 31457280 -Exts $exts -SkipProtected
$hits = New-Object System.Collections.Generic.List[object]
foreach ($r in $raw) {
    if ($r.InSoftwareDir) { continue }
    $f = $r.File
    $ext = $f.Extension.ToLowerInvariant()
    if ($ext -eq '.exe' -and $f.Name -notmatch '(?i)(setup|install|installer|安装)') { continue }
    $hits.Add([PSCustomObject]@{ Size = $f.Length; Time = $f.LastWriteTime; Path = $f.FullName })
}

if ($hits.Count -eq 0) {
    Write-Host '  [结果] 未发现大于 30 MB 的安装包或镜像文件。' -ForegroundColor Green
    return
}

$list = @($hits | Sort-Object Size -Descending | Select-Object -First 40)
$total = 0; foreach ($h in $list) { $total += $h.Size }
Write-Host ('  找到以下安装包/镜像（前 {0} 个，合计 {1}）：' -f $list.Count, (Format-Size $total)) -ForegroundColor Yellow
for ($i = 0; $i -lt $list.Count; $i++) {
    Write-Host ('   [{0,2}] {1,10}  {2:yyyy-MM-dd}  {3}' -f ($i + 1), (Format-Size $list[$i].Size), $list[$i].Time, $list[$i].Path)
}
Write-Host ''
Write-Host '  安全模式：选中的文件将移入回收站，可随时还原（清空回收站后才真正释放空间）。' -ForegroundColor Cyan
$picked = Read-Selection '  输入要移入回收站的编号（如 1,3,5 / 2-6 / A=全部，回车取消）' $list.Count
if (-not $picked -or $picked.Count -eq 0) { Write-Host '  已取消操作。'; return }

$moved = 0; $movedBytes = 0
foreach ($idx in $picked) {
    $h = $list[$idx - 1]
    if (Move-ToRecycle $h.Path $h.Size) {
        Write-Host ('  [已移入回收站] ' + $h.Path) -ForegroundColor Green
        $moved++; $movedBytes += $h.Size
    } else {
        Write-Host ('  [跳过] 无法移动: ' + $h.Path) -ForegroundColor Yellow
    }
}
Write-Host ('  [完成] 共移入回收站 {0} 个文件（{1}）。确认无误后可在主菜单按 7 清空回收站释放空间。' -f $moved, (Format-Size $movedBytes))
#===PS_INSTALLER_END===


#===PS_EMPTY_START===
Write-Host ('正在扫描 {0} 盘的残留空文件夹（跳过游戏库、程序目录、代码仓库与 7 天内目录）...' -f $Drive) -ForegroundColor Cyan
$cutoff = (Get-Date).AddDays(-7)
$badAttr = [System.IO.FileAttributes]::ReparsePoint -bor [System.IO.FileAttributes]::Hidden -bor [System.IO.FileAttributes]::System
$desktopPath = [Environment]::GetFolderPath('Desktop')

function Test-HasBinary([System.IO.DirectoryInfo]$d) {
    try {
        foreach ($f in $d.GetFiles()) {
            $e = $f.Extension.ToLowerInvariant()
            if ($e -eq '.exe' -or $e -eq '.dll') { return $true }
        }
    } catch {}
    return $false
}

function Get-EmptySubtree([string]$dirPath) {
    $res = New-Object System.Collections.Generic.List[string]
    try {
        $di = [System.IO.DirectoryInfo]::new($dirPath)
        if (($di.Attributes -band $badAttr) -ne 0) { return $null }
        $ln = $di.Name.ToLowerInvariant()
        if ($ln.StartsWith('.') -or $SkipDirNames.ContainsKey($ln) -or $ProtectedSet.ContainsKey($ln)) { return $null }
        if ($desktopPath -and $di.FullName.Equals($desktopPath, [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
        if (Test-Excluded $di.FullName) { return $null }
        if ($di.GetFiles().Count -gt 0) { return $null }
        foreach ($s in $di.GetDirectories()) {
            $subList = Get-EmptySubtree $s.FullName
            if ($null -eq $subList) { return $null }
            foreach ($p in $subList) { $res.Add($p) }
        }
        if ($di.LastWriteTime -gt $cutoff) { return $null }
        $res.Add($di.FullName)
        return ,$res
    } catch { return $null }
}

$candidates = New-Object System.Collections.Generic.List[string]
$tops = New-Object System.Collections.Generic.List[string]
$stack = New-Object System.Collections.Generic.Stack[string]
$stack.Push($Root)
$dirCount = 0
while ($stack.Count -gt 0) {
    $cur = $stack.Pop()
    $dirCount++
    if (($dirCount % 2000) -eq 0) { Write-Host -NoNewline ("`r  正在扫描... 已遍历 {0} 个目录" -f $dirCount) }
    try {
        $di = [System.IO.DirectoryInfo]::new($cur)
        # 程序目录（含 exe/dll）内部的空文件夹可能是软件运行所需，整体跳过
        if ($cur -ne $Root -and (Test-HasBinary $di)) { continue }
        foreach ($sub in $di.GetDirectories()) {
            if (($sub.Attributes -band $badAttr) -ne 0) { continue }
            $ln = $sub.Name.ToLowerInvariant()
            if ($ln.StartsWith('.') -or $SkipDirNames.ContainsKey($ln) -or $ProtectedSet.ContainsKey($ln)) { continue }
            if (Test-Excluded $sub.FullName) { continue }
            $tree = Get-EmptySubtree $sub.FullName
            if ($null -ne $tree -and $tree.Count -gt 0) {
                $tops.Add([PSCustomObject]@{ Top = $sub.FullName; Dirs = $tree })
            } else {
                $stack.Push($sub.FullName)
            }
        }
    } catch {}
}
Write-Host ("`r  扫描完成，共遍历 {0} 个目录。                    " -f $dirCount)
Write-Host ''

if ($tops.Count -eq 0) {
    Write-Host '  [结果] 未发现可安全清理的残留空文件夹，磁盘很干净！' -ForegroundColor Green
    return
}

$list = @($tops | Select-Object -First 40)
$totalNested = 0; foreach ($t in $tops) { $totalNested += $t.Dirs.Count }
Write-Host ('  共发现 {0} 处空目录（含嵌套空子目录共 {1} 个，下列为前 {2} 处）：' -f $tops.Count, $totalNested, $list.Count) -ForegroundColor Yellow
for ($i = 0; $i -lt $list.Count; $i++) {
    Write-Host ('   [{0,2}] {1}' -f ($i + 1), $list[$i].Top)
}
if ($tops.Count -gt 40) { Write-Host ('    ... 另有 {0} 处可先清理本批后再扫描' -f ($tops.Count - 40)) }
Write-Host ''
$picked = Read-Selection '  输入要删除的编号（如 1,3,5 / 2-6 / A=本页全部，回车取消）' $list.Count
if (-not $picked -or $picked.Count -eq 0) { Write-Host '  已取消操作，未删除任何目录。'; return }

$deleted = 0; $skipped = 0
foreach ($idx in $picked) {
    foreach ($dir in $list[$idx - 1].Dirs) {
        try {
            # 非递归删除：系统强制校验目录为空，绝不会误删文件
            [System.IO.Directory]::Delete($dir, $false)
            Write-OpLog '删除空文件夹' $dir 0
            $deleted++
        } catch { $skipped++ }
    }
}
Write-Host ('  [完成] 已删除 {0} 个空文件夹（跳过 {1} 个）。' -f $deleted, $skipped) -ForegroundColor Green
#===PS_EMPTY_END===


#===PS_ANALYZE_START===
Write-Host ('正在分析 {0} 盘空间占用，请稍候...' -f $Drive) -ForegroundColor Cyan
$typeMap = @{}
foreach ($e in @('.mp4', '.mkv', '.avi', '.mov', '.wmv', '.flv', '.ts', '.m4v', '.rmvb', '.webm', '.m2ts')) { $typeMap[$e] = '视频' }
foreach ($e in @('.mp3', '.flac', '.wav', '.ape', '.m4a', '.aac', '.ogg', '.wma')) { $typeMap[$e] = '音频' }
foreach ($e in @('.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp', '.heic', '.raw', '.cr2', '.cr3', '.nef', '.arw', '.dng', '.tif', '.tiff', '.psd')) { $typeMap[$e] = '图片/设计' }
foreach ($e in @('.zip', '.rar', '.7z', '.tar', '.gz', '.xz', '.bz2', '.zst')) { $typeMap[$e] = '压缩包' }
foreach ($e in @('.iso', '.img', '.vhd', '.vhdx', '.vmdk', '.wim', '.esd')) { $typeMap[$e] = '镜像/虚拟磁盘' }
foreach ($e in @('.exe', '.msi', '.dll', '.sys')) { $typeMap[$e] = '程序/安装包' }
foreach ($e in @('.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.txt', '.md', '.epub', '.caj')) { $typeMap[$e] = '文档' }
foreach ($e in @('.pak', '.bin', '.dat', '.assets', '.bundle', '.blk', '.vpk', '.ucas', '.utoc', '.unity3d', '.cache')) { $typeMap[$e] = '游戏/软件数据' }

$typeStats = @{}
$topDirs = New-Object System.Collections.Generic.List[object]
$big = New-Object System.Collections.Generic.List[object]
$counter = @{ n = [int64]0 }

function Add-FileStat($f) {
    $counter.n++
    $t = $typeMap[$f.Extension.ToLowerInvariant()]
    if (-not $t) { $t = '其他' }
    if (-not $typeStats.ContainsKey($t)) { $typeStats[$t] = [int64]0 }
    $typeStats[$t] += $f.Length
    if ($f.Length -ge 104857600) { $big.Add([PSCustomObject]@{ Size = $f.Length; Path = $f.FullName }) }
}

try {
    $rootDi = [System.IO.DirectoryInfo]::new($Root)
    $rootSize = [int64]0
    foreach ($rf in $rootDi.GetFiles()) { $rootSize += $rf.Length; Add-FileStat $rf }
    if ($rootSize -gt 0) { $topDirs.Add([PSCustomObject]@{ Size = $rootSize; Name = '(根目录散落文件)' }) }
    foreach ($top in $rootDi.GetDirectories()) {
        if (($top.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
        if ($top.Name -in @('$RECYCLE.BIN', 'System Volume Information')) { continue }
        Write-Host -NoNewline ("`r  正在统计: {0}                              " -f $top.Name)
        $size = [int64]0
        $st = New-Object System.Collections.Generic.Stack[string]
        $st.Push($top.FullName)
        while ($st.Count -gt 0) {
            $c = $st.Pop()
            try {
                $d = [System.IO.DirectoryInfo]::new($c)
                foreach ($f in $d.GetFiles()) { $size += $f.Length; Add-FileStat $f }
                foreach ($s in $d.GetDirectories()) {
                    if (($s.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0) { $st.Push($s.FullName) }
                }
            } catch {}
        }
        $topDirs.Add([PSCustomObject]@{ Size = $size; Name = $top.FullName })
    }
} catch {}
Write-Host ("`r  统计完成，共 {0} 个文件。                                        " -f $counter.n)
Write-Host ''

$usedTotal = 0; foreach ($v in $typeStats.Values) { $usedTotal += $v }
if ($usedTotal -le 0) { $usedTotal = 1 }

Write-Host ('--- 1. 一级目录占用排行（前 20）---') -ForegroundColor Cyan
$topDirs | Sort-Object Size -Descending | Select-Object -First 20 | ForEach-Object {
    $pct = $_.Size / $usedTotal * 100
    $bar = ('#' * [math]::Round($pct / 4)).PadRight(25, '.')
    Write-Host ('  {0,10}  [{1}] {2,5:F1}%  {3}' -f (Format-Size $_.Size), $bar, $pct, $_.Name)
}
Write-Host ''
Write-Host ('--- 2. 文件类型占比 ---') -ForegroundColor Cyan
$typeStats.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object {
    $pct = $_.Value / $usedTotal * 100
    $bar = ('#' * [math]::Round($pct / 4)).PadRight(25, '.')
    Write-Host ('  {0,-14} {1,10}  [{2}] {3,5:F1}%' -f $_.Key, (Format-Size $_.Value), $bar, $pct)
}
Write-Host ''
Write-Host ('--- 3. 大于 100 MB 的前 30 个大文件 ---') -ForegroundColor Cyan
$topBig = $big | Sort-Object Size -Descending | Select-Object -First 30
if ($topBig) {
    foreach ($b in $topBig) { Write-Host ('  {0,10}  {1}' -f (Format-Size $b.Size), $b.Path) }
} else {
    Write-Host '  未发现大于 100 MB 的文件。'
}
#===PS_ANALYZE_END===


#===PS_DUP_START===
Write-Host ('正在查找 {0} 盘的重复文件（仅视频/音频/图片/压缩包/镜像/文档/安装包，且已跳过游戏与软件目录）...' -f $Drive) -ForegroundColor Cyan
$userExts = @{}
foreach ($e in @('.mp4', '.mkv', '.avi', '.mov', '.wmv', '.flv', '.ts', '.m4v', '.rmvb', '.webm', '.m2ts',
                 '.mp3', '.flac', '.wav', '.ape', '.m4a',
                 '.jpg', '.jpeg', '.png', '.heic', '.raw', '.cr2', '.cr3', '.nef', '.arw', '.dng', '.tif', '.tiff', '.psd',
                 '.zip', '.rar', '.7z', '.tar', '.gz', '.xz',
                 '.iso', '.img', '.msi', '.exe',
                 '.pdf', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.epub', '.caj')) { $userExts[$e] = 1 }

$minSize = 10485760
$raw = Get-DriveFiles -MinSize $minSize -Exts $userExts -SkipProtected
$bySize = @{}
foreach ($r in $raw) {
    if ($r.InSoftwareDir) { continue }
    $f = $r.File
    if (-not $bySize.ContainsKey($f.Length)) { $bySize[$f.Length] = New-Object System.Collections.Generic.List[object] }
    $bySize[$f.Length].Add($f)
}

function Get-QuickHash([string]$path, [int64]$len) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = $null
    try {
        $fs = [System.IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
        $buf = New-Object byte[] 1048576
        $n = $fs.Read($buf, 0, $buf.Length)
        [void]$sha.TransformBlock($buf, 0, $n, $null, 0)
        $n2 = 0
        if ($len -gt 2097152) {
            [void]$fs.Seek(-1048576, [System.IO.SeekOrigin]::End)
            $n2 = $fs.Read($buf, 0, $buf.Length)
        }
        [void]$sha.TransformFinalBlock($buf, 0, $n2)
        return [BitConverter]::ToString($sha.Hash)
    } catch { return $null }
    finally { if ($fs) { $fs.Dispose() }; $sha.Dispose() }
}

$sameSize = @($bySize.GetEnumerator() | Where-Object { $_.Value.Count -ge 2 })
Write-Host ('  大小相同的候选组: {0} 组，正在快速预校验（首尾 1MB）...' -f $sameSize.Count)
$fullGroups = New-Object System.Collections.Generic.List[object]
$gi = 0
foreach ($kv in $sameSize) {
    $gi++
    if (($gi % 20) -eq 0) { Write-Host -NoNewline ("`r  预校验进度: {0}/{1}" -f $gi, $sameSize.Count) }
    $qmap = @{}
    foreach ($f in $kv.Value) {
        $q = Get-QuickHash $f.FullName $f.Length
        if (-not $q) { continue }
        if (-not $qmap.ContainsKey($q)) { $qmap[$q] = New-Object System.Collections.Generic.List[object] }
        $qmap[$q].Add($f)
    }
    foreach ($qv in $qmap.Values) { if ($qv.Count -ge 2) { $fullGroups.Add($qv) } }
}
Write-Host ''
Write-Host ('  预校验通过 {0} 组，正在进行完整 SHA256 精确比对...' -f $fullGroups.Count)

$dupGroups = New-Object System.Collections.Generic.List[object]
$gi = 0
foreach ($grp in $fullGroups) {
    $gi++
    Write-Host -NoNewline ("`r  完整校验进度: {0}/{1}" -f $gi, $fullGroups.Count)
    $hmap = @{}
    foreach ($f in $grp) {
        try {
            $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
            if (-not $hmap.ContainsKey($h)) { $hmap[$h] = New-Object System.Collections.Generic.List[object] }
            $hmap[$h].Add($f)
        } catch {}
    }
    foreach ($hv in $hmap.Values) {
        if ($hv.Count -ge 2) {
            $ordered = @($hv | Sort-Object CreationTime)
            $dupGroups.Add([PSCustomObject]@{
                Size  = $ordered[0].Length
                Waste = [int64]$ordered[0].Length * ($ordered.Count - 1)
                Keep  = $ordered[0]
                Dups  = @($ordered | Select-Object -Skip 1)
            })
        }
    }
}
Write-Host ''
Write-Host ''

if ($dupGroups.Count -eq 0) {
    Write-Host '  [结果] 未发现大于 10 MB 的完全重复文件！' -ForegroundColor Green
    return
}

$list = @($dupGroups | Sort-Object Waste -Descending | Select-Object -First 30)
$waste = 0; foreach ($g in $dupGroups) { $waste += $g.Waste }
Write-Host ('  共发现 {0} 组完全相同的文件，可释放约 {1}（下列为前 {2} 组）：' -f $dupGroups.Count, (Format-Size $waste), $list.Count) -ForegroundColor Yellow
Write-Host ''
for ($i = 0; $i -lt $list.Count; $i++) {
    $g = $list[$i]
    Write-Host ('  [组 {0}] 单个 {1}，可释放 {2}' -f ($i + 1), (Format-Size $g.Size), (Format-Size $g.Waste)) -ForegroundColor Cyan
    Write-Host ('     [保留] ' + $g.Keep.FullName)
    foreach ($d in $g.Dups) { Write-Host ('     [重复] ' + $d.FullName) -ForegroundColor Yellow }
}
Write-Host ''
Write-Host '  安全模式：每组保留创建最早的 [保留] 文件，仅把 [重复] 副本移入回收站，可随时还原。'
$picked = Read-Selection '  输入要处理的组号（如 1,3 / 2-6 / A=全部，回车取消）' $list.Count
if (-not $picked -or $picked.Count -eq 0) { Write-Host '  已取消操作。'; return }

$moved = 0; $movedBytes = 0
foreach ($idx in $picked) {
    foreach ($d in $list[$idx - 1].Dups) {
        if (Move-ToRecycle $d.FullName $d.Length) { $moved++; $movedBytes += $d.Length }
    }
}
Write-Host ('  [完成] 已将 {0} 个重复副本（{1}）移入回收站。确认无误后可在主菜单按 7 清空回收站释放空间。' -f $moved, (Format-Size $movedBytes)) -ForegroundColor Green
#===PS_DUP_END===


#===PS_EXCLUDE_EDIT_START===
if (-not (Test-Path -LiteralPath $ExcludeFile)) {
    $tpl = @(
        '# 其他盘安全清理工具 - 自定义排除目录',
        '# 每行写一个完整目录路径，该目录及其所有子目录在扫描时都会被跳过。',
        '# 以 # 开头的行为注释。示例：',
        '# D:\重要资料',
        '# E:\我的游戏存档',
        ''
    )
    [System.IO.File]::WriteAllLines($ExcludeFile, $tpl, (New-Object System.Text.UTF8Encoding($true)))
}
Write-Host ('  正在用记事本打开排除列表: ' + $ExcludeFile)
Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $ExcludeFile + '"')
#===PS_EXCLUDE_EDIT_END===


#===PS_OPEN_LOG_START===
if (-not (Test-Path -LiteralPath $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }
Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $LogDir + '"')
#===PS_OPEN_LOG_END===
