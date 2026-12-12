# Windows 商店版更新

## 先区分三个版本

用 check_app_update（若可用）检查运行应用的更新通道。只有 up_to_date 表示此通道当前无需更新。available 即使没有目标版本仍是有更新。另用 Windows PowerShell 5.1 运行 `Get-AppxPackage OpenAI.Codex | Format-List PackageFamilyName,Version,Status,Architecture,InstallLocation,Publisher`，用 `Get-Process -Name ChatGPT,Codex -ErrorAction SilentlyContinue | Select-Object Path,StartTime` 核对运行目录。应用内部版本号与商店包版本号格式不同。codex --version 仅代表命令行程序。没有目标商店包时先确定安装渠道，停止本流程。

## 商店和证书

- 此流程适用已安装的 OpenAI.Codex_2p2nqsd0c76g0。核对 `winget list --id 9PLM9XGG6VKS --exact --source msstore` 与本机包相符。商品名可能为 ChatGPT。遵守用户对商店协议的选择。
- 出现 0x8a15005e 时，查看 DesktopAppInstaller 的 LocalState\DiagOutputDir 近期日志中 certificate、pinning、proxy 相关行，区分旧版固定证书与实际拦截。检查 winget --version 和系统时间。需要修复且在授权范围内时，从 [微软 WinGet 稳定版发布页](https://github.com/microsoft/winget-cli/releases/latest) 取官方 DesktopAppInstaller MSIXBundle 和同一发布的 Dependencies.zip。核对签名有效、发布者 Microsoft Corporation，按系统架构仅补缺失的依赖，逐个验签，再用 Windows PowerShell 5.1 的 Add-AppxPackage 更新安装器。复查版本和商店查询。不要禁用证书固定或导入未知根证书。
- 用户已请求更新时先尝试 `winget upgrade --id 9PLM9XGG6VKS --exact --source msstore`。当源版本为 Unknown，找不到升级不能推翻应用的 available。核实目标且已提醒可能关闭应用后，必要时用一次 `winget install --id 9PLM9XGG6VKS --exact --source msstore --force` 触发实际商店任务。只需确认版本时不要运行安装命令。

## 仅在下载卡住时使用直接下载

1. 比较触发前后的 Get-DeliveryOptimizationStatus。至少取两次文件大小、已传输字节、FileId 和状态。Downloading 且持续 0 字节只表示任务已创建。若有实际传输，优先等待正常完成。避免重复启动安装。
2. 仅选择与本次商店任务对应的唯一条目，将 SourceURL 留在本机变量中，不能打印或保存带签名的 URL。确认 URI 为微软交付主机（本次为 tlu.dl.delivery.mp.microsoft.com），无用户信息，使用原始协议与默认端口。只向该主机用 curl.exe --noproxy '*' 发 HEAD，核对 Content-Disposition 指向同一包族、目标架构、较新版本的 .msix，Content-Length 与任务大小相符。不能确认时停止。不要复制过期链接，不用第三方下载站或跳过 TLS 校验。
3. 在用户可访问的新建独立目录下载，先保存为 Codex.partial。对刚验证过的直连地址用 `curl.exe --fail --noproxy '*' --output $partial $uri.AbsoluteUri`，不自动跟随重定向。微软原始任务有时使用 HTTP，因此务必验证内容。检查退出码、长度，若 FileId 为 40 位 SHA-1 则与 Get-FileHash 比对；不匹配时停止。摘要只用于识别文件。将文件改名为 Codex.msix 后必须再验商店签名和清单。若原任务仍有进展，先核实安装状态，避免竞争。不要清空系统下载队列。

## 从 Codex 外完成安装

1. 先从技能目录用下列只读模式验证。脚本限制为相同商店签名发布者、包名和 CPU 架构，拒绝降级或重复安装。核对 Target 与商店下发的目标相符。
   
   ```powershell
   powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File ".\scripts\Install-Codex.ps1" -PackagePath $msix
   ```
2. 若确有新版本，将技能里的 scripts/Install-Codex.ps1 和 scripts/Install-Codex-Update.cmd 复制到与已验证的 Codex.msix 相同的独立目录，交付该目录中启动器的绝对路径链接。不要覆盖已有同名文件。不要把安装包放进技能目录。
3. 提醒用户先保存工作，从资源管理器双击该英文 CMD，在看到正确的 Current 和 Target 后输入 UPDATE 并回车。该外部进程会重新验签，通过 Windows 只关闭目标包并注册，确认版本后尝试重新打开应用。不要从当前 Codex 内执行交互安装或按进程名批量结束进程。若执行策略阻止脚本，改用系统 App Installer 打开已验签的 MSIX，遵守系统策略。
4. 若窗口显示失败，记录错误码与相关部署事件。若只有暂存文件、延迟注册事件 658 或旧进程仍在运行，不能宣称更新完成。重新打开后再核实注册版本、Status 和运行目录。需要处理重连时回到 [连接排查](network.md)。
