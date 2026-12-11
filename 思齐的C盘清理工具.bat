@echo off
chcp 936 >nul
setlocal DisableDelayedExpansion
title 思齐的C盘清理工具

:: ============================================================================
:: 思齐的C盘清理工具
:: 作者：思齐 (GitHub: benyia)
:: 联系我：
::   QQ：3069988193
::   微信：S15538861271
::   邮箱：syj_work1223@163.com
:: 项目地址：https://github.com/benyia/siqi-c-drive-cleaner
::
:: 设计原则：
::   1. 默认清理项安全可靠；提供独立的“禁用 Windows Update 与删恢复包”专区
::   2. 清理目录时仅清内部缓存，保留系统/临时目录本身与权限，不破坏系统完整性
::   3. Windows Update 与休眠开关均支持随时一键恢复；保留 Windows Search 服务
::   4. 空文件夹清理仅删确认无文件的安全残留目录；注册表清理前强制自动导出 .reg 备份
::   5. 每次清理前后自动统计并显示 C 盘实际释放空间
:: ============================================================================

:: 检查管理员权限，未提权时自动请求 UAC
"%SystemRoot%\System32\fltmc.exe" >nul 2>&1
if errorlevel 1 (
    echo.
    echo [提示] 需要管理员权限以安全清理系统缓存目录，正在请求管理员权限...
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

:: 设置较舒适的窗口尺寸（在 Windows Terminal 下会自动适配，忽略错误）
mode con cols=94 lines=44 >nul 2>&1

:MainMenu
call :GetDriveInfo
call :GetHiberInfo
call :GetWUStatus
call :GetWSearchStatus
cls
echo.
echo  ==========================================================================================
echo                                     思 齐 的 C 盘 清 理 工 具
echo  ==========================================================================================
echo   当前 C 盘状态 : 总容量 %C_TOTAL_GB% GB  ^|  可用 %C_FREE_GB% GB  ^|  已用 %C_USED_PCT%%%
echo   系统休眠状态  : %HIBER_STATUS%
echo   系统服务状态  : Windows 更新 [%WU_STATUS%]  ^|  Windows 搜索 [%WSEARCH_STATUS%]
echo  ------------------------------------------------------------------------------------------
echo.
echo   [1]  系统安全清理           （临时文件 / 更新下载缓存 / 崩溃日志 / 显卡着色器缓存）
echo.
echo   [2]  更新禁用与恢复包清理   （禁用 Windows Update / 删更新计划任务 / 删 *.ppkg / 可恢复）
echo.
echo   [3]  系统组件深度瘦身       （微软官方 DISM 清理 WinSxS 旧更新残留，安全且释放大）
echo.
echo   [4]  常用软件纯缓存清理     （浏览器 / 影音 / Office与WPS更新 / 创作缓存，不删聊天记录）
echo.
echo   [5]  空文件夹与无用注册表   （安全扫描卸载残留空目录与失效注册表，预览确认 + 自动备份）
echo.
echo   [6]  专项数据清理           （WPS本地备份 / 苹果固件备份 / 开发缓存 / 回收站，二次确认）
echo.
echo   [7]  休眠空间开关           （可关闭释放数 GB 空间，也可随时一键恢复）
echo.
echo   [8]  C 盘空间占用分析       （快速统计大系统文件与 Top 20 大文件）
echo.
echo   [9]  Windows 官方工具与修复 （磁盘清理 / 存储感知 / 虚拟内存 / 一键恢复搜索索引）
echo.
echo   [0]  关于作者与项目主页     （查看联系方式 / 一键打开 GitHub 仓库）   [X] 退出工具
echo.
echo  ------------------------------------------------------------------------------------------
echo   联系我   : QQ：3069988193  ^|  微信：S15538861271  ^|  邮箱：syj_work1223@163.com
echo   项目地址 : https://github.com/benyia/siqi-c-drive-cleaner
echo  ==========================================================================================
<nul set /p="  请直接按对应按键 [1-9 / 0 / X]: "
choice /c 1234567890X /n
if errorlevel 11 goto :ExitTool
if errorlevel 10 goto :AboutMenu
if errorlevel 9 goto :WinToolsMenu
if errorlevel 8 goto :AnalyzeSpace
if errorlevel 7 goto :HiberMenu
if errorlevel 6 goto :SpecialMenu
if errorlevel 5 goto :EmptyAndRegMenu
if errorlevel 4 goto :CleanAppCaches
if errorlevel 3 goto :CleanWinSxS
if errorlevel 2 goto :WUMenu
if errorlevel 1 goto :CleanSystemSafe
goto :MainMenu

:: ============================================================================
:: [1] 系统安全清理（不禁用任何系统服务，不修改注册表）
:: ============================================================================
:CleanSystemSafe
cls
echo.
echo  ========================= [1] 系统安全清理（无损系统） =========================
echo.
echo  将执行以下安全清理（正在占用的文件会自动跳过，不影响运行）：
echo    - 用户临时目录与系统临时目录内部文件（保留目录本身）
echo    - Windows 更新下载缓存（保留更新服务原状态，若已禁用不会重新开启）
echo    - Windows 传递优化缓存（官方命令安全清理）
echo    - 系统崩溃转储 (.dmp) 与错误报告 (WER)
echo    - DirectX / NVIDIA / AMD 显卡着色器缓存与驱动安装下载缓存
echo.
<nul set /p="  是否开始清理？(Y=确认 / N=返回): "
choice /c YN /n
if errorlevel 2 goto :MainMenu

echo.
call :GetFreeBytes BEFORE_BYTES

echo [步骤 1/5] 正在清理用户与系统临时文件...
call :CleanDirContent "%LOCALAPPDATA%\Temp"
call :CleanDirContent "%WINDIR%\Temp"

echo.
echo [步骤 2/5] 正在安全清理 Windows 更新下载缓存（保留更新历史与服务状态）...
set "WU_WAS_RUNNING=0"
set "BITS_WAS_RUNNING=0"
sc query wuauserv 2>nul | findstr /i "RUNNING" >nul && set "WU_WAS_RUNNING=1"
sc query bits 2>nul | findstr /i "RUNNING" >nul && set "BITS_WAS_RUNNING=1"
if "%WU_WAS_RUNNING%"=="1" (
    echo   [服务] 临时暂停 Windows Update 服务...
    net stop wuauserv /y >nul 2>&1
)
if "%BITS_WAS_RUNNING%"=="1" (
    echo   [服务] 临时暂停后台智能传输服务（BITS）...
    net stop bits /y >nul 2>&1
)
call :CleanDirContent "%WINDIR%\SoftwareDistribution\Download"
if "%BITS_WAS_RUNNING%"=="1" (
    echo   [服务] 恢复启动后台智能传输服务（BITS）...
    net start bits >nul 2>&1
)
if "%WU_WAS_RUNNING%"=="1" (
    echo   [服务] 恢复启动 Windows Update 服务...
    net start wuauserv >nul 2>&1
)
if exist "C:\ESD\Windows\" (
    call :CleanDirContent "C:\ESD\Windows"
)

echo.
echo [步骤 3/5] 正在清理 Windows 传递优化缓存...
powershell -NoProfile -Command "Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue" >nul 2>&1
echo   [完成] 传递优化缓存已清理

echo.
echo [步骤 4/5] 正在清理系统崩溃日志与错误报告...
call :CleanDirContent "%WINDIR%\Minidump"
call :CleanFilePattern "%WINDIR%\MEMORY.DMP"
call :CleanFilePattern "%WINDIR%\LiveKernelReports\*.dmp"
call :CleanDirContent "%LOCALAPPDATA%\CrashDumps"
call :CleanDirContent "%PROGRAMDATA%\Microsoft\Windows\WER\ReportArchive"
call :CleanDirContent "%PROGRAMDATA%\Microsoft\Windows\WER\ReportQueue"

echo.
echo [步骤 5/5] 正在清理显卡着色器缓存与驱动下载包...
call :CleanDirContent "%LOCALAPPDATA%\D3DSCache"
call :CleanDirContent "%LOCALAPPDATA%\NVIDIA\DXCache"
call :CleanDirContent "%LOCALAPPDATA%\NVIDIA\GLCache"
call :CleanDirContent "%USERPROFILE%\AppData\LocalLow\NVIDIA\DXCache"
call :CleanDirContent "%USERPROFILE%\AppData\LocalLow\NVIDIA\GLCache"
call :CleanDirContent "%USERPROFILE%\AppData\LocalLow\NVIDIA\PerDriverVersion\DXCache"
call :CleanDirContent "%PROGRAMDATA%\NVIDIA Corporation\NV_Cache"
call :CleanDirContent "%PROGRAMDATA%\NVIDIA Corporation\Downloader"
call :CleanDirContent "%LOCALAPPDATA%\AMD\DxCache"

call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回主菜单...
pause >nul
goto :MainMenu


:: ============================================================================
:: [2] Windows 更新彻底禁用、计划任务与恢复包 (*.ppkg) 管理
:: ============================================================================
:WUMenu
call :GetDriveInfo
call :GetWUStatus
call :GetPPKGInfo
cls
echo.
echo  =================== [2] Windows 更新禁用与系统恢复包管理 ===================
echo   当前 C 盘可用空间   : %C_FREE_GB% GB / %C_TOTAL_GB% GB
echo   Windows Update 状态 : %WU_STATUS%
echo   系统恢复包 (*.ppkg) : %PPKG_STATUS%
echo  ----------------------------------------------------------------------------
echo   说明：
echo    - 禁用更新：停止并禁用 wuauserv 服务、写入禁用自动更新策略注册表、
echo      删除 UpdateAssistant 系列更新计划任务、停用定时扫描并清理更新缓存。
echo    - 删除 *.ppkg：清理 C:\Recovery\Customizations\*.ppkg 预装配置恢复包
echo      （不影响系统日常使用，仅在“重置此电脑”时不再自动还原厂商预装包）。
echo    - 本项保留 Windows 搜索服务 (WSearch)，不影响正常文件搜索。
echo  ----------------------------------------------------------------------------
echo.
echo   [1]  一键全部执行 （禁用 Windows Update + 删更新计划任务 + 删 *.ppkg + 清更新缓存）
echo.
echo   [2]  仅禁用 Windows Update + 删除更新计划任务 + 清理更新缓存
echo.
echo   [3]  仅删除系统恢复包（C:\Recovery\Customizations\*.ppkg）
echo.
echo   [4]  恢复 Windows Update 默认状态（如需使用应用商店或安装补丁时可随时恢复）
echo.
echo   [X]  返回主菜单
echo.
echo  ============================================================================
<nul set /p="  请直接按对应按键 [1-4 / X]: "
choice /c 1234X /n
if errorlevel 5 goto :MainMenu
if errorlevel 4 goto :RestoreWU
if errorlevel 3 goto :OnlyDeletePPKG
if errorlevel 2 goto :OnlyDisableWU
if errorlevel 1 goto :DisableWUAndPPKG
goto :WUMenu

:DisableWUAndPPKG
echo.
echo  [确认] 将执行：禁用 Windows Update + 删除系统更新计划任务 + 清理更新缓存 + 删除 *.ppkg 恢复包。
<nul set /p="  确认立即执行？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :WUMenu
echo.
call :GetFreeBytes BEFORE_BYTES
call :DoDisableWU
call :DoDeletePPKG
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回更新管理菜单...
pause >nul
goto :WUMenu

:OnlyDisableWU
echo.
echo  [确认] 将停止并禁用 Windows Update，删除更新计划任务，写入禁用策略并清理更新缓存。
<nul set /p="  确认执行？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :WUMenu
echo.
call :GetFreeBytes BEFORE_BYTES
call :DoDisableWU
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回更新管理菜单...
pause >nul
goto :WUMenu

:OnlyDeletePPKG
echo.
echo  [确认] 将永久删除 C:\Recovery\Customizations\*.ppkg（删除后不可恢复，但不影响日常系统运行）。
<nul set /p="  确认删除系统恢复包 (*.ppkg)？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :WUMenu
echo.
call :GetFreeBytes BEFORE_BYTES
call :DoDeletePPKG
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回更新管理菜单...
pause >nul
goto :WUMenu

:RestoreWU
echo.
echo  [确认] 将恢复 Windows Update 服务为默认手动触发状态，并移除禁用自动更新策略。
<nul set /p="  确认恢复 Windows Update？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :WUMenu
echo.
echo   [恢复] 正在恢复 wuauserv 服务启动类型...
sc config wuauserv start= demand >nul 2>&1
echo   [恢复] 正在移除禁用自动更新策略注册表项...
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v "DoNotConnectToWindowsUpdateInternetLocations" /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v "NoAutoUpdate" /f >nul 2>&1
echo   [恢复] 正在重新启用更新定时扫描任务...
schtasks /change /TN "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan" /enable >nul 2>&1
schtasks /change /TN "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static Task" /enable >nul 2>&1
call :GetWUStatus
echo.
echo  [完成] Windows Update 已恢复默认状态！当前状态: %WU_STATUS%
echo  按任意键返回更新管理菜单...
pause >nul
goto :WUMenu

:DoDisableWU
echo [1/4] 正在停止并禁用 Windows Update 服务 (wuauserv)...
net stop wuauserv /y >nul 2>&1
sc config wuauserv start= disabled >nul 2>&1
echo   [完成] wuauserv 已设为禁用。

echo [2/4] 正在删除系统更新计划任务...
schtasks /delete /TN "\Microsoft\Windows\UpdateOrchestrator\UpdateAssistant" /f >nul 2>&1
schtasks /delete /TN "\Microsoft\Windows\UpdateOrchestrator\UpdateAssistantAllUsersRun" /f >nul 2>&1
schtasks /delete /TN "\Microsoft\Windows\UpdateOrchestrator\UpdateAssistantCalendarRun" /f >nul 2>&1
schtasks /delete /TN "\Microsoft\Windows\UpdateOrchestrator\UpdateAssistantWakeupRun" /f >nul 2>&1
schtasks /change /TN "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan" /disable >nul 2>&1
schtasks /change /TN "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static Task" /disable >nul 2>&1
echo   [完成] 更新计划任务已清理/停用。

echo [3/4] 正在写入禁用自动更新策略注册表...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v "DoNotConnectToWindowsUpdateInternetLocations" /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v "NoAutoUpdate" /t REG_DWORD /d 1 /f >nul 2>&1
echo   [完成] 自动更新禁用策略已写入。

echo [4/4] 正在清理 Windows 更新下载缓存与数据库...
call :CleanDirContent "%WINDIR%\SoftwareDistribution\Download"
call :CleanDirContent "%WINDIR%\SoftwareDistribution\DataStore"
if exist "C:\ESD\Windows\" call :CleanDirContent "C:\ESD\Windows"
goto :eof

:DoDeletePPKG
echo [恢复包] 正在检查并删除 C:\Recovery\Customizations\*.ppkg ...
if exist "C:\Recovery\Customizations\*.ppkg" (
    del /f /q /a "C:\Recovery\Customizations\*.ppkg" >nul 2>&1
    if exist "C:\Recovery\Customizations\*.ppkg" (
        echo   [权限] 检测到受权限保护，正在获取管理员所有权后删除...
        takeown /f "C:\Recovery\Customizations\*.ppkg" /a >nul 2>&1
        icacls "C:\Recovery\Customizations\*.ppkg" /grant *S-1-5-32-544:F >nul 2>&1
        del /f /q /a "C:\Recovery\Customizations\*.ppkg" >nul 2>&1
    )
    if exist "C:\Recovery\Customizations\*.ppkg" (
        echo   [警告] 仍有部分 *.ppkg 无法删除（可能正被系统占用或受更高权限保护）。
    ) else (
        echo   [完成] 系统恢复包（*.ppkg）已成功删除。
    )
) else (
    echo   [提示] 未在 C:\Recovery\Customizations 下发现 *.ppkg 文件。
)
goto :eof


:: ============================================================================
:: [3] Windows 官方组件存储瘦身 (WinSxS)
:: ============================================================================
:CleanWinSxS
cls
echo.
echo  ===================== [3] Windows 官方组件深度瘦身 (WinSxS) =====================
echo.
echo  原理：调用微软官方 DISM 工具清理已被新版取代的系统更新旧组件。
echo  说明：
echo    - 完全符合微软官方规范，绝不破坏系统文件完整性
echo    - 清理过程通常需要 1 ~ 5 分钟，请勿强行关闭窗口
echo    - 清理后已安装的系统更新仍可正常工作
echo.
<nul set /p="  是否现在运行官方组件瘦身？(Y=开始 / N=返回): "
choice /c YN /n
if errorlevel 2 goto :MainMenu

echo.
call :GetFreeBytes BEFORE_BYTES
echo  正在执行: Dism.exe /Online /Cleanup-Image /StartComponentCleanup
echo  请耐心等待进度完成...
echo.
Dism.exe /Online /Cleanup-Image /StartComponentCleanup
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回主菜单...
pause >nul
goto :MainMenu


:: ============================================================================
:: [4] 常用软件纯缓存清理（绝不删除聊天记录、书签、密码、个人文档）
:: ============================================================================
:CleanAppCaches
cls
echo.
echo  ========================= [4] 常用软件纯缓存清理 =========================
echo.
echo  提示：建议先关闭浏览器、音乐视频软件及办公软件，以便清理更彻底。
echo  本项仅清理可自动重建的缓存、日志和安装包残留：
echo    - Edge / Chrome / 360 浏览器的网页与 GPU 缓存（不动密码、Cookie、书签、登录态）
echo    - Office / WPS 的更新下载包与日志（不动文档、配置和本地备份）
echo    - QQ / 微信 / 钉钉 / 千牛的临时更新包与日志（绝不删除聊天记录！）
echo    - 网易云 / QQ音乐 / 酷狗 / 腾讯视频 / 爱奇艺 / 芒果TV / 喜马拉雅 / 百度网盘更新缓存
echo    - Adobe 媒体缓存 / 剪映缓存与素材下载缓存（不动工程草稿）
echo.
<nul set /p="  是否开始清理软件纯缓存？(Y=确认 / N=返回): "
choice /c YN /n
if errorlevel 2 goto :MainMenu

echo.
call :GetFreeBytes BEFORE_BYTES

echo [1/5] 正在清理浏览器纯缓存...
call :CleanChromiumProfile "%LOCALAPPDATA%\Microsoft\Edge\User Data\Default"
for /d %%P in ("%LOCALAPPDATA%\Microsoft\Edge\User Data\Profile *") do call :CleanChromiumProfile "%%~fP"
call :CleanChromiumProfile "%LOCALAPPDATA%\Google\Chrome\User Data\Default"
for /d %%P in ("%LOCALAPPDATA%\Google\Chrome\User Data\Profile *") do call :CleanChromiumProfile "%%~fP"
call :CleanDirContent "%APPDATA%\360se6\User Data\Default\Cache"

echo.
echo [2/5] 正在清理 Office / WPS 更新缓存与日志...
call :CleanDirContent "%APPDATA%\kingsoft\wps\download"
call :CleanDirContent "%APPDATA%\kingsoft\office6\update"
call :CleanDirContent "%APPDATA%\kingsoft\office6\OfficeSpace\log"
call :CleanDirContent "%APPDATA%\kingsoft\office6\pdf\temp"
call :CleanDirContent "C:\Program Files\Microsoft Office\Updates\Download"
call :CleanDirContent "C:\Program Files (x86)\Microsoft Office\Updates\Download"

echo.
echo [3/5] 正在清理社交与工作台纯临时缓存/更新包（保留聊天记录）...
call :CleanDirContent "%APPDATA%\Tencent\QQ\AuTemp"
call :CleanDirContent "%APPDATA%\Tencent\QQ\Temp"
call :CleanDirContent "%APPDATA%\Tencent\WeChat\All Users\Temp"
call :CleanDirContent "%APPDATA%\DingTalk\log"
call :CleanDirContent "%APPDATA%\dinglive\logs"
call :CleanDirContent "%APPDATA%\AliWorkbench\Update"
call :CleanDirContent "%APPDATA%\Ali1688Workbench\Update"
call :CleanDirContent "%APPDATA%\aliim\Update"
call :CleanDirContent "%LOCALAPPDATA%\AlibabaSupplier\log"

echo.
echo [4/5] 正在清理影音、网盘与输入法更新缓存...
call :CleanDirContent "%APPDATA%\baidu\BaiduNetdisk\AutoUpdate\Download"
call :CleanDirContent "%LOCALAPPDATA%\Netease\CloudMusic\Cache"
call :CleanDirContent "%APPDATA%\Tencent\QQMusic\QQMusicCache"
call :CleanDirContent "%APPDATA%\KuGou8\ImagesCache"
call :CleanDirContent "C:\Kugou\Temp"
call :CleanDirContent "%APPDATA%\Tencent\QQLive\CacheFile"
call :CleanDirContent "%APPDATA%\Tencent\QQLive\Image"
call :CleanDirContent "%APPDATA%\芒果TV\MGTVPCC\p2p\cache"
call :CleanDirContent "%APPDATA%\喜马拉雅\Cache"
call :CleanFilePattern "%APPDATA%\IQIYI Video\PluginConfig\falcon_qybrowser\*.log"
call :CleanDirContent "C:\Users\Public\QiYi\qycache"
call :CleanDirContent "C:\qycache"
call :CleanDirContent "%APPDATA%\huyapclive\HuyaUpdate"
call :CleanDirContent "C:\ProgramData\Tencent\QQPinyin\update"
call :CleanDirContent "C:\ProgramData\Thunder Network\XLLiveUD\Download"

echo.
echo [5/5] 正在清理创作与图形软件媒体缓存...
call :CleanDirContent "%APPDATA%\Adobe\Common\Media Cache Files"
call :CleanDirContent "%APPDATA%\Adobe\Common\Media Cache"
call :CleanDirContent "%LOCALAPPDATA%\Adobe\Lightroom\Caches\Video\Media Cache Files"
call :CleanDirContent "%LOCALAPPDATA%\Adobe\CameraRaw\Cache2"
call :CleanDirContent "%LOCALAPPDATA%\JianyingPro\User Data\Cache"
call :CleanDirContent "%LOCALAPPDATA%\JianyingPro\User Data\Download"
call :CleanDirContent "%LOCALAPPDATA%\Unity\cache"
call :CleanDirContent "C:\ProgramData\Battle.net\Setup\bna_2\Logs"

call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回主菜单...
pause >nul
goto :MainMenu


:: ============================================================================
:: [5] 安全清理空文件夹与无用注册表（先扫描预览，确认后清理，注册表自动备份）
:: ============================================================================
:EmptyAndRegMenu
cls
echo.
echo  ================ [5] 安全清理空文件夹与无用注册表残留 ================
echo.
echo   安全保障机制：
echo    - 空文件夹：绝不碰 Windows 系统目录、软件内部子目录、符号链接与 7 天内新建目录；
echo      仅扫描 Temp 空子目录，以及 AppData / Program Files 中整棵目录树 0 文件的卸载空壳。
echo    - 注册表  ：绝不盲删系统 CLSID / COM / MSI 组件；仅扫描目标 .exe 已确认不存在的
echo      MuiCache、兼容性助手记录、兼容层、App Paths 及失效卸载项，清理前强制自动导出 .reg 备份！
echo    - 两项均遵循“先扫描展示列表 -^> 您确认 Y 后才执行”原则。
echo  ----------------------------------------------------------------------
echo.
echo   [1]  安全扫描并清理空文件夹
echo.
echo   [2]  安全扫描并清理无用注册表残留（清理前自动备份 .reg 到“文档”目录）
echo.
echo   [X]  返回主菜单
echo.
echo  ======================================================================
<nul set /p="  请直接按对应按键 [1 / 2 / X]: "
choice /c 12X /n
if errorlevel 3 goto :MainMenu
if errorlevel 2 goto :RunSafeRegClean
if errorlevel 1 goto :RunSafeEmptyDirClean
goto :EmptyAndRegMenu

:RunSafeEmptyDirClean
cls
echo.
echo  =================== [5-1] 安全扫描并清理残留空文件夹 ===================
echo.
set "SELF_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:SELF_BAT,[Text.Encoding]::GetEncoding(936)); $m=[regex]::Match($t,'(?ms)^#===PS_EMPTY_START===\r?\n(.*?)^#===PS_EMPTY_END==='); if($m.Success){ [scriptblock]::Create($m.Groups[1].Value).Invoke() }"
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :EmptyAndRegMenu

:RunSafeRegClean
cls
echo.
echo  ============== [5-2] 安全扫描并清理无用注册表（自动备份） ==============
echo.
set "SELF_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:SELF_BAT,[Text.Encoding]::GetEncoding(936)); $m=[regex]::Match($t,'(?ms)^#===PS_REG_START===\r?\n(.*?)^#===PS_REG_END==='); if($m.Success){ [scriptblock]::Create($m.Groups[1].Value).Invoke() }"
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :EmptyAndRegMenu


:: ============================================================================
:: [6] 专项数据清理子菜单（逐项提示 + 二次确认）
:: ============================================================================
:SpecialMenu
call :GetDriveInfo
cls
echo.
echo  ========================= [6] 专项数据清理（按需选择） =========================
echo   当前 C 盘可用空间: %C_FREE_GB% GB / %C_TOTAL_GB% GB
echo  --------------------------------------------------------------------------------
echo.
echo   [1]  清理 WPS 本地自动备份与云文档本地缓存 （不影响云端和原文档）
echo.
echo   [2]  清理 iTunes / 爱思助手 刷机固件缓存   （不删手机备份）
echo.
echo   [3]  清理 iTunes 手机整机本地备份          （高危：删除后无法从本机恢复备份）
echo.
echo   [4]  清理常见开发工具下载缓存              （pip / uv / npm / Yarn / NuGet 缓存）
echo.
echo   [5]  清空 C 盘回收站                       （删除后不可恢复）
echo.
echo   [6]  打开微信 / QQ 默认本地数据目录        （建议在软件内“存储空间管理”按需清理）
echo.
echo   [X]  返回主菜单
echo.
echo  ================================================================================
<nul set /p="  请直接按对应按键 [1-6 / X]: "
choice /c 123456X /n
if errorlevel 7 goto :MainMenu
if errorlevel 6 goto :OpenChatFolders
if errorlevel 5 goto :CleanRecycleBinC
if errorlevel 4 goto :CleanDevCaches
if errorlevel 3 goto :CleanAppleBackup
if errorlevel 2 goto :CleanAppleFirmware
if errorlevel 1 goto :CleanWPSBackup
goto :SpecialMenu

:CleanWPSBackup
echo.
echo  [说明] 将清理 WPS 本地历史自动备份与云文档本地缓存（不影响已保存的原文件和云端文件）。
echo  建议先退出 WPS 后再清理。
<nul set /p="  确认清理 WPS 本地备份？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :SpecialMenu
echo.
call :GetFreeBytes BEFORE_BYTES
call :CleanDirContent "%APPDATA%\kingsoft\office6\backup"
call :CleanDirContent "%LOCALAPPDATA%\Kingsoft\WPS Cloud Files\userdata\qing\filecache"
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :SpecialMenu

:CleanAppleFirmware
echo.
echo  [说明] 将清理 iTunes 与爱思助手下载的 iOS 固件包和临时刷机缓存（保留手机备份）。
<nul set /p="  确认清理固件缓存？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :SpecialMenu
echo.
call :GetFreeBytes BEFORE_BYTES
call :CleanDirContent "%APPDATA%\Apple Computer\iTunes\iPhone Software Updates"
call :CleanDirContent "%APPDATA%\Apple Computer\iTunes\iPad Software Updates"
call :CleanDirContent "%LOCALAPPDATA%\Packages\AppleInc.iTunes_nzyj5cx40ttqa\LocalCache\Roaming\Apple Computer\iTunes\iPhone Software Updates"
call :CleanDirContent "C:\ProgramData\Apple Computer\iTunes\iPhone Temporary Files"
call :CleanDirContent "C:\i4Tools7\Firmware"
call :CleanDirContent "C:\i4Tools7\Firmcache"
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :SpecialMenu

:CleanAppleBackup
echo.
echo  [警告] 此操作将永久删除本机保存的所有 iPhone / iPad 的 iTunes 整机备份！
echo  不会影响手机里现有数据，但删除后本机备份不可找回。
<nul set /p="  确认永久删除 iTunes 手机本地备份？(Y=确认删除 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :SpecialMenu
echo.
call :GetFreeBytes BEFORE_BYTES
call :CleanDirContent "%APPDATA%\Apple Computer\MobileSync\Backup"
call :CleanDirContent "%USERPROFILE%\Apple\MobileSync\Backup"
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :SpecialMenu

:CleanDevCaches
echo.
echo  [说明] 仅清理 pip / uv / npm / Yarn / NuGet 的下载缓存目录。
echo  不影响已安装的 Python/Node 环境与项目代码，需要时会自动重新下载。
<nul set /p="  确认清理开发工具下载缓存？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :SpecialMenu
echo.
call :GetFreeBytes BEFORE_BYTES
call :CleanDirContent "%LOCALAPPDATA%\pip\cache"
call :CleanDirContent "%LOCALAPPDATA%\uv\cache"
call :CleanDirContent "%LOCALAPPDATA%\npm-cache"
call :CleanDirContent "%APPDATA%\npm-cache"
call :CleanDirContent "%LOCALAPPDATA%\Yarn\Cache"
call :CleanDirContent "%LOCALAPPDATA%\NuGet\v3-cache"
call :CleanDirContent "%LOCALAPPDATA%\NuGet\plugins-cache"
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :SpecialMenu

:CleanRecycleBinC
echo.
echo  [警告] 将永久清空 C 盘回收站中的所有文件，清空后无法还原！
<nul set /p="  确认清空 C 盘回收站？(Y=确认 / N=取消): "
choice /c YN /n
if errorlevel 2 goto :SpecialMenu
echo.
call :GetFreeBytes BEFORE_BYTES
powershell -NoProfile -Command "Clear-RecycleBin -DriveLetter C -Force -ErrorAction SilentlyContinue" >nul 2>&1
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :SpecialMenu

:OpenChatFolders
echo.
echo  [安全提示] 为防止误删重要聊天记录、图片与工作文件，本工具不直接强删聊天目录。
echo  推荐在微信/QQ 设置 -^> 存储空间管理 中勾选清理缓存，或迁移目录到非 C 盘。
echo.
set "FOUND_CHAT=0"
if exist "%USERPROFILE%\Documents\WeChat Files\" (
    echo   [已发现] %USERPROFILE%\Documents\WeChat Files
    start "" explorer.exe "%USERPROFILE%\Documents\WeChat Files"
    set "FOUND_CHAT=1"
)
if exist "%USERPROFILE%\Documents\xwechat_files\" (
    echo   [已发现] %USERPROFILE%\Documents\xwechat_files
    start "" explorer.exe "%USERPROFILE%\Documents\xwechat_files"
    set "FOUND_CHAT=1"
)
if exist "%USERPROFILE%\Documents\Tencent Files\" (
    echo   [已发现] %USERPROFILE%\Documents\Tencent Files
    start "" explorer.exe "%USERPROFILE%\Documents\Tencent Files"
    set "FOUND_CHAT=1"
)
if exist "%USERPROFILE%\Documents\WXWork\" (
    echo   [已发现] %USERPROFILE%\Documents\WXWork
    start "" explorer.exe "%USERPROFILE%\Documents\WXWork"
    set "FOUND_CHAT=1"
)
if "%FOUND_CHAT%"=="0" (
    echo   [提示] C 盘默认“文档”目录下未检测到微信/QQ 数据目录（可能已被您迁移到其他盘，很好！）。
)
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :SpecialMenu


:: ============================================================================
:: [7] 休眠空间开关（完全可逆）
:: ============================================================================
:HiberMenu
call :GetDriveInfo
call :GetHiberInfo
cls
echo.
echo  ========================= [7] 系统休眠空间管理（可逆） =========================
echo   当前 C 盘可用空间 : %C_FREE_GB% GB / %C_TOTAL_GB% GB
echo   当前系统休眠状态  : %HIBER_STATUS%
echo  --------------------------------------------------------------------------------
echo   说明：
echo    - Windows 开启休眠会在 C 盘根目录生成 hiberfil.sys，通常占用 6 GB ~ 16 GB 以上。
echo    - 关闭休眠可立即释放该空间，且不破坏系统；但会同时停用“休眠”和“快速启动”。
echo    - （不影响正常的“睡眠”功能，且随时可通过本菜单一键重新开启！）
echo  --------------------------------------------------------------------------------
echo.
echo   [1]  关闭休眠（立即删除 hiberfil.sys 释放空间）
echo.
echo   [2]  重新开启休眠（恢复休眠与快速启动功能）
echo.
echo   [X]  返回主菜单
echo.
echo  ================================================================================
<nul set /p="  请直接按对应按键 [1 / 2 / X]: "
choice /c 12X /n
if errorlevel 3 goto :MainMenu
if errorlevel 2 goto :EnableHiber
if errorlevel 1 goto :DisableHiber
goto :HiberMenu

:DisableHiber
echo.
call :GetFreeBytes BEFORE_BYTES
powercfg /hibernate off
call :GetFreeBytes AFTER_BYTES
call :ShowFreedSpace
echo.
echo  按任意键返回休眠管理菜单...
pause >nul
goto :HiberMenu

:EnableHiber
echo.
powercfg /hibernate on
call :GetHiberInfo
echo.
echo  [完成] 已重新开启休眠！当前状态: %HIBER_STATUS%
echo  按任意键返回休眠管理菜单...
pause >nul
goto :HiberMenu


:: ============================================================================
:: [8] C 盘空间占用分析（无需第三方 exe）
:: ============================================================================
:AnalyzeSpace
cls
echo.
echo  ========================= [8] C 盘空间占用快速分析 =========================
echo.
echo  正在扫描 C 盘关键系统文件及用户目录大文件，请稍候（通常需 5~15 秒）...
echo.
set "SELF_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:SELF_BAT,[Text.Encoding]::GetEncoding(936)); $m=[regex]::Match($t,'(?ms)^#===PS_ANALYZE_START===\r?\n(.*?)^#===PS_ANALYZE_END==='); if($m.Success){ [scriptblock]::Create($m.Groups[1].Value).Invoke() }"
echo.
echo  ============================================================================
echo  提示：如需更直观的图形化全盘树状分析，可配合 WizTree 或 SpaceSniffer 查看。
echo  按任意键返回主菜单...
pause >nul
goto :MainMenu


:: ============================================================================
:: [9] Windows 官方清理与设置工具
:: ============================================================================
:WinToolsMenu
call :GetWSearchStatus
cls
echo.
echo  ========================= [9] Windows 官方工具与修复 =========================
echo   当前 Windows 搜索 (WSearch) 状态: %WSEARCH_STATUS%
echo  ------------------------------------------------------------------------------
echo.
echo   [1]  打开 Windows 磁盘清理          （cleanmgr，可勾选“清理系统文件”）
echo.
echo   [2]  打开 Windows 存储感知设置      （官方管理临时文件、旧系统 Windows.old 等）
echo.
echo   [3]  打开系统属性 / 虚拟内存设置    （高级 -^> 性能设置 -^> 高级 -^> 虚拟内存）
echo.
echo   [4]  一键恢复 Windows 搜索索引      （将 WSearch 恢复为默认自动启动并立即启动）
echo.
echo   [X]  返回主菜单
echo.
echo  ==============================================================================
<nul set /p="  请直接按对应按键 [1-4 / X]: "
choice /c 1234X /n
if errorlevel 5 goto :MainMenu
if errorlevel 4 goto :RestoreWSearch
if errorlevel 3 (
    start "" sysdm.cpl
    goto :WinToolsMenu
)
if errorlevel 2 (
    start "" ms-settings:storagesense
    goto :WinToolsMenu
)
if errorlevel 1 (
    start "" cleanmgr.exe /d C:
    goto :WinToolsMenu
)
goto :WinToolsMenu

:RestoreWSearch
echo.
echo   [恢复] 正在将 Windows Search 服务设为默认“自动（延迟启动）”...
sc config WSearch start= delayed-auto >nul 2>&1
echo   [恢复] 正在启动 Windows Search 搜索索引服务...
net start WSearch >nul 2>&1
call :GetWSearchStatus
echo.
echo   [完成] 当前 Windows 搜索状态: %WSEARCH_STATUS%
echo   提示：若之前索引库被旧工具删除，系统会在后台自动重建索引，几分钟内恢复正常。
echo.
echo  按任意键返回上一级菜单...
pause >nul
goto :WinToolsMenu


:: ============================================================================
:: [0] 关于作者与联系方式
:: ============================================================================
:AboutMenu
cls
echo.
echo  ========================= [0] 关于“思齐的C盘清理工具” =========================
echo.
echo   工具名称 : 思齐的C盘清理工具
echo   作    者 : 思齐（GitHub: benyia）
echo.
echo   联系我   :
echo     - QQ   ：3069988193
echo     - 微信 ：S15538861271
echo     - 邮箱 ：syj_work1223@163.com
echo.
echo   项目地址 : https://github.com/benyia/siqi-c-drive-cleaner
echo.
echo  --------------------------------------------------------------------------------
echo   [G]  在浏览器中打开 GitHub 项目主页
echo   [X]  返回主菜单
echo  ================================================================================
<nul set /p="  请直接按对应按键 [G / X]: "
choice /c GX /n
if errorlevel 2 goto :MainMenu
if errorlevel 1 (
    start "" "https://github.com/benyia/siqi-c-drive-cleaner"
    goto :AboutMenu
)
goto :MainMenu


:: ============================================================================
:: 内部公共函数区
:: ============================================================================

:: 清理 Chromium 内核浏览器配置目录的纯缓存（保留书签/密码/Cookie/登录态）
:CleanChromiumProfile
if "%~1"=="" goto :eof
if not exist "%~1\" goto :eof
call :CleanDirContent "%~1\Cache"
call :CleanDirContent "%~1\Code Cache"
call :CleanDirContent "%~1\GPUCache"
goto :eof

:: 安全清理目录内部文件与子目录（保留目录本身，内置高危路径保护）
:CleanDirContent
set "TARGET_DIR=%~1"
if "%TARGET_DIR%"=="" goto :eof
if /i "%TARGET_DIR%"=="C:" goto :eof
if /i "%TARGET_DIR%"=="C:\" goto :eof
if /i "%TARGET_DIR%"=="%SystemDrive%" goto :eof
if /i "%TARGET_DIR%"=="%SystemDrive%\" goto :eof
if /i "%TARGET_DIR%"=="%WINDIR%" goto :eof
if /i "%TARGET_DIR%"=="C:\Users" goto :eof
if /i "%TARGET_DIR%"=="%USERPROFILE%" goto :eof
if not exist "%TARGET_DIR%\" goto :eof
echo   [清理] %TARGET_DIR%
del /f /q /a "%TARGET_DIR%\*" >nul 2>&1
for /d %%D in ("%TARGET_DIR%\*") do rmdir /s /q "%%~D" >nul 2>&1
goto :eof

:: 按通配符安全清理文件
:CleanFilePattern
set "TARGET_PAT=%~1"
if "%TARGET_PAT%"=="" goto :eof
if exist "%TARGET_PAT%" (
    echo   [清理] %TARGET_PAT%
    del /f /q "%TARGET_PAT%" >nul 2>&1
)
goto :eof

:: 获取 C 盘容量与可用空间信息
:GetDriveInfo
set "C_TOTAL_GB=未知"
set "C_FREE_GB=未知"
set "C_USED_PCT=未知"
set "C_FREE_BYTES=0"
for /f "tokens=1-4" %%A in ('powershell -NoProfile -Command "$d=[System.IO.DriveInfo]::new('C'); '{0:F1} {1:F2} {2:F1} {3}' -f ($d.TotalSize/1GB),($d.AvailableFreeSpace/1GB),(($d.TotalSize-$d.AvailableFreeSpace)/$d.TotalSize*100),$d.AvailableFreeSpace" 2^>nul') do (
    set "C_TOTAL_GB=%%A"
    set "C_FREE_GB=%%B"
    set "C_USED_PCT=%%C"
    set "C_FREE_BYTES=%%D"
)
goto :eof

:: 仅获取 C 盘剩余字节数并写入指定变量名
:GetFreeBytes
set "%~1=0"
for /f "delims=" %%B in ('powershell -NoProfile -Command "[System.IO.DriveInfo]::new('C').AvailableFreeSpace" 2^>nul') do set "%~1=%%B"
goto :eof

:: 计算并展示本次释放空间
:ShowFreedSpace
set "FREED_TEXT=NONE"
for /f "delims=" %%R in ('powershell -NoProfile -Command "$diff=[double]$env:AFTER_BYTES - [double]$env:BEFORE_BYTES; if($diff -le 0){'NONE'} elseif($diff -ge 1GB){'{0:F2} GB' -f ($diff/1GB)} elseif($diff -ge 1MB){'{0:F1} MB' -f ($diff/1MB)} else{'{0:F0} KB' -f ($diff/1KB)}" 2^>nul') do set "FREED_TEXT=%%R"
call :GetDriveInfo
echo.
echo  ============================================================================
if "%FREED_TEXT%"=="NONE" (
    echo    清理完成！本次净释放空间约: 0 MB（可能已较干净，或有程序正在写入）
) else (
    echo    清理完成！本次释放空间约: %FREED_TEXT%
)
echo    当前 C 盘可用空间: %C_FREE_GB% GB / %C_TOTAL_GB% GB （已用 %C_USED_PCT%%%）
echo  ============================================================================
goto :eof

:: 获取系统休眠文件状态
:GetHiberInfo
set "HIBER_STATUS=未知"
for /f "delims=" %%H in ('powershell -NoProfile -Command "$i=Get-Item -LiteralPath 'C:\hiberfil.sys' -Force -ErrorAction SilentlyContinue; if($i){'{0:F2} GB' -f ($i.Length/1GB)}else{'OFF'}" 2^>nul') do (
    if "%%H"=="OFF" (
        set "HIBER_STATUS=已关闭（不占用空间）"
    ) else (
        set "HIBER_STATUS=已开启（占用 %%H）"
    )
)
goto :eof

:: 获取 Windows Update 当前状态
:GetWUStatus
set "WU_STATUS=正常启用"
sc qc wuauserv 2>nul | findstr /i "DISABLED" >nul && set "WU_STATUS=已禁用"
goto :eof

:: 获取 Windows Search 当前状态
:GetWSearchStatus
set "WSEARCH_STATUS=已启用"
sc qc WSearch 2>nul | findstr /i "DISABLED" >nul && (
    set "WSEARCH_STATUS=已禁用"
    goto :eof
)
sc query WSearch 2>nul | findstr /i "RUNNING" >nul && set "WSEARCH_STATUS=运行中"
goto :eof

:: 检测 C:\Recovery\Customizations\*.ppkg 是否存在及大小
:GetPPKGInfo
set "PPKG_STATUS=未检测到（已清理或不存在）"
for /f "delims=" %%P in ('powershell -NoProfile -Command "$f=Get-ChildItem -LiteralPath 'C:\Recovery\Customizations' -Filter '*.ppkg' -Force -ErrorAction SilentlyContinue; if($f){$s=0; foreach($x in $f){$s+=$x.Length}; if($s -ge 1GB){'{0:F2} GB' -f ($s/1GB)}else{'{0:F1} MB' -f ($s/1MB)}}else{'NONE'}" 2^>nul') do (
    if "%%P"=="NONE" (
        set "PPKG_STATUS=未检测到（已清理或不存在）"
    ) else (
        set "PPKG_STATUS=存在（约占用 %%P）"
    )
)
goto :eof

:ExitTool
endlocal
exit /b 0


#===PS_ANALYZE_START===
Write-Host '--- 1. C 盘根目录大系统文件 ---' -ForegroundColor Cyan
$sysFound = $false
foreach ($fPath in @('C:\hiberfil.sys', 'C:\pagefile.sys', 'C:\swapfile.sys')) {
    $i = Get-Item -LiteralPath $fPath -Force -ErrorAction SilentlyContinue
    if ($i) {
        $sysFound = $true
        '{0,-22} {1,8:F2} GB' -f $i.Name, ($i.Length / 1GB)
    }
}
if (-not $sysFound) {
    Write-Host '  (C 盘根目录未检测到休眠/分页文件，可能已关闭或迁移至其他盘)'
}

Write-Host ''
Write-Host '--- 2. C:\Users 与 C:\ProgramData 中大于 100 MB 的前 20 个大文件 ---' -ForegroundColor Cyan
$files = New-Object System.Collections.Generic.List[object]
foreach ($root in @('C:\Users', 'C:\ProgramData')) {
    if (Test-Path -LiteralPath $root) {
        $stack = New-Object System.Collections.Generic.Stack[string]
        $stack.Push($root)
        while ($stack.Count -gt 0) {
            $cur = $stack.Pop()
            try {
                $di = [System.IO.DirectoryInfo]::new($cur)
                foreach ($f in $di.EnumerateFiles()) {
                    if ($f.Length -ge 104857600) {
                        $files.Add([PSCustomObject]@{
                            SizeMB = [math]::Round($f.Length / 1MB, 1)
                            Path   = $f.FullName
                        })
                    }
                }
                foreach ($sub in $di.EnumerateDirectories()) {
                    if (($sub.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0) {
                        $stack.Push($sub.FullName)
                    }
                }
            } catch {}
        }
    }
}
$top = $files | Sort-Object SizeMB -Descending | Select-Object -First 20
if ($top) {
    foreach ($item in $top) {
        '{0,9:F1} MB  {1}' -f $item.SizeMB, $item.Path
    }
} else {
    Write-Host '  未发现大于 100 MB 的文件。'
}
#===PS_ANALYZE_END===


#===PS_EMPTY_START===
Write-Host '正在安全扫描可清理的残留空文件夹，请稍候...' -ForegroundColor Cyan
Write-Host ''

$cutoff = (Get-Date).AddDays(-7)
$protectedPatterns = @(
    'Microsoft*', 'Windows*', 'Packages', 'Programs', 'Temp', 'Comms',
    'ConnectedDevicesPlatform', 'CrashDumps', 'D3DSCache', 'ElevatedDiagnostics',
    'PeerDistRepub', 'PlaceholderTileLogoFolder', 'Publishers', 'VirtualStore',
    'Common Files', 'Internet Explorer', 'ModifiableWindowsApps', 'MSBuild',
    'Reference Assemblies', 'Uninstall Information', 'PowerShell', 'dotnet',
    'Kaspersky*', 'NVIDIA*', 'Intel', 'AMD', 'Lenovo*', 'Adobe', 'Google',
    'Mozilla', 'Tencent', 'Kingsoft', 'Apple*', 'Steam', 'Valve', 'JetBrains',
    'Python', 'npm*', 'pip', 'uv', 'NuGet', 'Yarn', 'Git', 'Docker', 'VMware*',
    'MathWorks', 'Zotero', 'Sogou*', 'Identities', 'Media Player', 'Speech',
    'Diagnostics', 'DBG'
)

function Test-ProtectedName([string]$name) {
    foreach ($pat in $protectedPatterns) {
        if ($name -like $pat) { return $true }
    }
    return $false
}

function Get-EmptySubtreePostOrder([string]$dirPath) {
    $result = New-Object System.Collections.Generic.List[string]
    try {
        $di = [System.IO.DirectoryInfo]::new($dirPath)
        $badFlags = [System.IO.FileAttributes]::ReparsePoint -bor [System.IO.FileAttributes]::System
        if (($di.Attributes -band $badFlags) -ne 0) { return $null }
        foreach ($f in $di.EnumerateFiles()) { return $null }
        foreach ($sub in $di.EnumerateDirectories()) {
            $subList = Get-EmptySubtreePostOrder $sub.FullName
            if ($null -eq $subList) { return $null }
            foreach ($p in $subList) { $result.Add($p) }
        }
        $result.Add($di.FullName)
        return ,$result
    } catch {
        return $null
    }
}

$candidates = New-Object System.Collections.Generic.List[string]
$displayTop = New-Object System.Collections.Generic.List[string]

# 1. Temp 目录内部的空子文件夹（保留 Temp 本身）
foreach ($tempRoot in @($env:LOCALAPPDATA + '\Temp', $env:WINDIR + '\Temp')) {
    if (Test-Path -LiteralPath $tempRoot) {
        try {
            $tdi = [System.IO.DirectoryInfo]::new($tempRoot)
            foreach ($sub in $tdi.EnumerateDirectories()) {
                $subEmpty = Get-EmptySubtreePostOrder $sub.FullName
                if ($null -ne $subEmpty -and $subEmpty.Count -gt 0) {
                    foreach ($p in $subEmpty) { $candidates.Add($p) }
                    $displayTop.Add('[临时空目录] ' + $sub.FullName)
                }
            }
        } catch {}
    }
}

# 2. AppData 与 Program Files 下超过 7 天且整棵子树 0 文件的顶层卸载空壳
$safeRoots = @(
    $env:APPDATA,
    $env:LOCALAPPDATA,
    'C:\Program Files',
    'C:\Program Files (x86)'
)
foreach ($root in $safeRoots) {
    if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path -LiteralPath $root)) { continue }
    try {
        $rdi = [System.IO.DirectoryInfo]::new($root)
        foreach ($sub in $rdi.EnumerateDirectories()) {
            $skipAttr = [System.IO.FileAttributes]::ReparsePoint -bor [System.IO.FileAttributes]::Hidden -bor [System.IO.FileAttributes]::System
            if (($sub.Attributes -band $skipAttr) -ne 0) { continue }
            if (Test-ProtectedName $sub.Name) { continue }
            if ($sub.LastWriteTime -gt $cutoff) { continue }
            $subEmpty = Get-EmptySubtreePostOrder $sub.FullName
            if ($null -ne $subEmpty -and $subEmpty.Count -gt 0) {
                foreach ($p in $subEmpty) { $candidates.Add($p) }
                $displayTop.Add('[卸载残留空壳] ' + $sub.FullName)
            }
        }
    } catch {}
}

if ($displayTop.Count -eq 0) {
    Write-Host '  [结果] 未发现可安全删除的残留空文件夹，系统非常干净！' -ForegroundColor Green
    return
}

Write-Host ('  共扫描到 {0} 处安全空目录（含嵌套空子目录共 {1} 个）：' -f $displayTop.Count, $candidates.Count) -ForegroundColor Yellow
Write-Host ''
$shown = 0
foreach ($line in $displayTop) {
    if ($shown -lt 35) {
        Write-Host ('    ' + $line)
    }
    $shown++
}
if ($displayTop.Count -gt 35) {
    Write-Host ('    ... 另有 {0} 处未全部展开' -f ($displayTop.Count - 35))
}

Write-Host ''
$ans = Read-Host '  确认安全删除以上空文件夹？(输入 Y 确认，其他任意键取消)'
if ($ans -notin @('Y', 'y')) {
    Write-Host '  已取消操作，未删除任何目录。'
    return
}

$deleted = 0
$skipped = 0
foreach ($dir in $candidates) {
    try {
        # recursive=$false 确保系统内核强制校验目录为空，绝不会误删任何文件
        [System.IO.Directory]::Delete($dir, $false)
        $deleted++
    } catch {
        $skipped++
    }
}
Write-Host ''
Write-Host ('  [完成] 已安全删除 {0} 个空文件夹（跳过占用/受保护 {1} 个）。' -f $deleted, $skipped) -ForegroundColor Green
#===PS_EMPTY_END===


#===PS_REG_START===
Write-Host '正在安全扫描无用注册表残留（仅检测已确认删除程序的死链），请稍候...' -ForegroundColor Cyan
Write-Host ''

$fixedReadyDrives = @{}
foreach ($drv in [System.IO.DriveInfo]::GetDrives()) {
    if ($drv.DriveType -eq [System.IO.DriveType]::Fixed -and $drv.IsReady) {
        $fixedReadyDrives[$drv.Name.Substring(0, 2).ToUpperInvariant()] = $true
    }
}

function Test-SafeMissingFile([string]$rawPath) {
    if ([string]::IsNullOrWhiteSpace($rawPath)) { return $false }
    $p = [Environment]::ExpandEnvironmentVariables($rawPath.Trim().Trim('"'))
    if ($p -notmatch '^[A-Za-z]:\\.+') { return $false }
    if ($p -like 'C:\Windows\*') { return $false }
    $drv = $p.Substring(0, 2).ToUpperInvariant()
    if (-not $fixedReadyDrives.ContainsKey($drv)) { return $false }
    if ([System.IO.File]::Exists($p) -or [System.IO.Directory]::Exists($p)) { return $false }
    return $true
}

function Extract-ExePath([string]$cmd) {
    if ([string]::IsNullOrWhiteSpace($cmd)) { return $null }
    $c = [Environment]::ExpandEnvironmentVariables($cmd.Trim())
    if ($c -match '(?i)(msiexec|rundll32|cmd\.exe|powershell|wscript|cscript|mshta|http://|https://)') { return $null }
    if ($c -match '^"([A-Za-z]:\\[^"]+\.exe)"') { return $Matches[1] }
    if ($c -match '^([A-Za-z]:\\[^\s"]+\.exe)(?:\s|$)') { return $Matches[1] }
    if ($c -match '^([A-Za-z]:\\.+?\.exe)(?:\s+[-/]|$)') { return $Matches[1] }
    return $null
}

$findings = New-Object System.Collections.Generic.List[object]
$touchedExports = New-Object System.Collections.Generic.HashSet[string]

# 1. MuiCache 死链
$muiPath = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache'
if (Test-Path -LiteralPath $muiPath) {
    $k = Get-Item -LiteralPath $muiPath -ErrorAction SilentlyContinue
    if ($k) {
        foreach ($valName in $k.GetValueNames()) {
            if ($valName -match '^([A-Za-z]:\\.+?\.(?:exe|dll))\.(?:FriendlyAppName|ApplicationCompany)$') {
                $target = $Matches[1]
                if (Test-SafeMissingFile $target) {
                    $findings.Add([PSCustomObject]@{
                        Category = 'MuiCache 缓存死链'
                        Kind     = 'Value'
                        RegPath  = $muiPath
                        Name     = $valName
                        Display  = $target
                        ExportKey = 'HKCU\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache'
                        ExportFile = '01_MuiCache_HKCU.reg'
                    })
                }
            }
        }
    }
}

# 2. Compatibility Assistant\Store 死链
$storePath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Compatibility Assistant\Store'
if (Test-Path -LiteralPath $storePath) {
    $k = Get-Item -LiteralPath $storePath -ErrorAction SilentlyContinue
    if ($k) {
        foreach ($valName in $k.GetValueNames()) {
            if ($valName -match '^[A-Za-z]:\\.+?\.(?:exe|msi)$') {
                if (Test-SafeMissingFile $valName) {
                    $findings.Add([PSCustomObject]@{
                        Category = '兼容性助手历史死链'
                        Kind     = 'Value'
                        RegPath  = $storePath
                        Name     = $valName
                        Display  = $valName
                        ExportKey = 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Compatibility Assistant\Store'
                        ExportFile = '02_CompatStore_HKCU.reg'
                    })
                }
            }
        }
    }
}

# 3. AppCompatFlags\Layers 死链
$layerTargets = @(
    @{ PS = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'; Reg = 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'; File = '03_CompatLayers_HKCU.reg' },
    @{ PS = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'; Reg = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'; File = '03_CompatLayers_HKLM.reg' }
)
foreach ($lt in $layerTargets) {
    if (Test-Path -LiteralPath $lt.PS) {
        $k = Get-Item -LiteralPath $lt.PS -ErrorAction SilentlyContinue
        if ($k) {
            foreach ($valName in $k.GetValueNames()) {
                if ($valName -match '^[A-Za-z]:\\.+?\.exe$') {
                    if (Test-SafeMissingFile $valName) {
                        $findings.Add([PSCustomObject]@{
                            Category = '兼容模式配置死链'
                            Kind     = 'Value'
                            RegPath  = $lt.PS
                            Name     = $valName
                            Display  = $valName
                            ExportKey = $lt.Reg
                            ExportFile = $lt.File
                        })
                    }
                }
            }
        }
    }
}

# 4. App Paths 死链
$appPathTargets = @(
    @{ PS = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths'; Reg = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths'; File = '04_AppPaths_HKLM.reg' },
    @{ PS = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths'; Reg = 'HKCU\Software\Microsoft\Windows\CurrentVersion\App Paths'; File = '04_AppPaths_HKCU.reg' }
)
foreach ($ap in $appPathTargets) {
    if (Test-Path -LiteralPath $ap.PS) {
        foreach ($sub in (Get-ChildItem -LiteralPath $ap.PS -ErrorAction SilentlyContinue)) {
            $defVal = $sub.GetValue('')
            if ($defVal -is [string] -and $defVal.Trim().Trim('"') -match '^[A-Za-z]:\\.+?\.exe$') {
                if (Test-SafeMissingFile $defVal) {
                    $findings.Add([PSCustomObject]@{
                        Category = 'App Paths 死链'
                        Kind     = 'Key'
                        RegPath  = $sub.PSPath
                        Name     = $sub.PSChildName
                        Display  = $sub.PSChildName + ' -> ' + $defVal
                        ExportKey = $ap.Reg
                        ExportFile = $ap.File
                    })
                }
            }
        }
    }
}

# 5. Uninstall 失效卸载项（严格三重校验，绝不碰 MSI 与系统组件）
$uninstTargets = @(
    @{ PS = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; Reg = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; File = '05_Uninstall_HKLM64.reg' },
    @{ PS = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'; Reg = 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'; File = '05_Uninstall_HKLM32.reg' },
    @{ PS = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'; Reg = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall'; File = '05_Uninstall_HKCU.reg' }
)
foreach ($ut in $uninstTargets) {
    if (Test-Path -LiteralPath $ut.PS) {
        foreach ($sub in (Get-ChildItem -LiteralPath $ut.PS -ErrorAction SilentlyContinue)) {
            try {
                if ($sub.GetValue('SystemComponent') -eq 1) { continue }
                if ($sub.GetValue('WindowsInstaller') -eq 1) { continue }
                if ($null -ne $sub.GetValue('ParentKeyName')) { continue }
                if ($null -ne $sub.GetValue('ReleaseType')) { continue }
                $disp = $sub.GetValue('DisplayName')
                if ([string]::IsNullOrWhiteSpace($disp)) { continue }
                $uStr = $sub.GetValue('UninstallString')
                $uExe = Extract-ExePath $uStr
                if ([string]::IsNullOrWhiteSpace($uExe)) { continue }
                if (-not (Test-SafeMissingFile $uExe)) { continue }
                $loc = $sub.GetValue('InstallLocation')
                if (-not [string]::IsNullOrWhiteSpace($loc)) {
                    $locExp = [Environment]::ExpandEnvironmentVariables($loc.Trim().Trim('"'))
                    if (Test-Path -LiteralPath $locExp) { continue }
                }
                $icon = $sub.GetValue('DisplayIcon')
                if (-not [string]::IsNullOrWhiteSpace($icon)) {
                    $iconClean = ($icon -split ',')[0].Trim().Trim('"')
                    $iconExp = [Environment]::ExpandEnvironmentVariables($iconClean)
                    if ($iconExp -match '^[A-Za-z]:\\.+?\.exe$' -and (Test-Path -LiteralPath $iconExp)) { continue }
                }
                $findings.Add([PSCustomObject]@{
                    Category = '已卸载软件无效列表项'
                    Kind     = 'Key'
                    RegPath  = $sub.PSPath
                    Name     = $sub.PSChildName
                    Display  = $disp + ' (' + $uExe + ')'
                    ExportKey = $ut.Reg
                    ExportFile = $ut.File
                })
            } catch {}
        }
    }
}

if ($findings.Count -eq 0) {
    Write-Host '  [结果] 未发现需要清理的失效注册表残留，注册表非常干净！' -ForegroundColor Green
    return
}

Write-Host ('  共检测到 {0} 条可安全清理的失效注册表残留：' -f $findings.Count) -ForegroundColor Yellow
Write-Host ''
$findings | Group-Object Category | ForEach-Object {
    Write-Host ('    - {0,-22} : {1} 条' -f $_.Name, $_.Count)
}
Write-Host ''
Write-Host '  前 25 条明细预览：' -ForegroundColor Cyan
$idx = 0
foreach ($item in $findings) {
    if ($idx -lt 25) {
        Write-Host ('    [{0}] {1}' -f $item.Category, $item.Display)
    }
    $idx++
}
if ($findings.Count -gt 25) {
    Write-Host ('    ... 另有 {0} 条未展开显示' -f ($findings.Count - 25))
}

Write-Host ''
$ans = Read-Host '  确认先自动导出 .reg 备份，再清理以上失效注册表？(输入 Y 确认，其他任意键取消)'
if ($ans -notin @('Y', 'y')) {
    Write-Host '  已取消操作，未修改任何注册表项。'
    return
}

# 强制先自动备份涉及的注册表分支
$docsDir = [Environment]::GetFolderPath('MyDocuments')
if ([string]::IsNullOrWhiteSpace($docsDir)) { $docsDir = $env:USERPROFILE }
$backupDir = Join-Path $docsDir ('C盘安全清理_注册表备份\Backup_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

Write-Host ''
Write-Host ('  [备份] 正在导出注册表备份至: ' + $backupDir) -ForegroundColor Cyan
$exportMap = @{}
foreach ($item in $findings) {
    $exportMap[$item.ExportFile] = $item.ExportKey
}
foreach ($kv in $exportMap.GetEnumerator()) {
    $outReg = Join-Path $backupDir $kv.Key
    $p = Start-Process -FilePath 'reg.exe' -ArgumentList @('export', ('"' + $kv.Value + '"'), ('"' + $outReg + '"'), '/y') -NoNewWindow -Wait -PassThru
    if ($p.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $outReg)) {
        Write-Host ('  [中止] 备份注册表分支失败: ' + $kv.Value + '，为保证安全已停止清理！') -ForegroundColor Red
        return
    }
}
Write-Host '  [备份] 所有涉及分支均已备份完成（双击备份目录下的 .reg 即可随时还原）。' -ForegroundColor Green

# 执行清理
$cleaned = 0
$failed = 0
foreach ($item in $findings) {
    try {
        if ($item.Kind -eq 'Value') {
            Remove-ItemProperty -LiteralPath $item.RegPath -Name $item.Name -ErrorAction Stop
        } else {
            Remove-Item -LiteralPath $item.RegPath -Recurse -Force -ErrorAction Stop
        }
        $cleaned++
    } catch {
        $failed++
    }
}

Write-Host ''
Write-Host ('  [完成] 已安全清理 {0} 条失效注册表残留（跳过受保护 {1} 条）。' -f $cleaned, $failed) -ForegroundColor Green
Write-Host ('  [备份路径] ' + $backupDir)
#===PS_REG_END===
