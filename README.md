# Wave Terminal 中文输入与 PowerShell 首行重影修复

适用于 **Windows x64 的 Wave 0.14.5 指定构建**。这是 [PR #3658](https://github.com/wavetermdev/waveterm/pull/3658) 的非官方本地补丁。脚本只用 PowerShell 5.1 或 7，在本机根据已安装的原包生成修复包。仓库不含 Wave 安装程序、用户配置和终端记录。

## 获取补丁

这是公开仓库，无需登录 GitHub。在 Wave 外打开 PowerShell，运行以下命令，或[下载 ZIP](https://github.com/abandon17/waveterm-windows-ime-fix/archive/refs/heads/main.zip) 并解压到本地。

```powershell
git clone https://github.com/abandon17/waveterm-windows-ime-fix.git
Set-Location waveterm-windows-ime-fix
```

### 交给 Codex 处理

如果还没有下载仓库，可以在 Wave 外打开 Codex，直接发送以下内容。

> 用 `git clone https://github.com/abandon17/waveterm-windows-ime-fix.git` 获取仓库，读 AGENTS.md 和 README.md。检查这台 Windows 电脑上的 Wave，修复首次中文候选框错位和 PowerShell 首行重影。先检查版本、哈希及进程，再做 Verify。匹配且确认是这两种症状时，在我正常退出 Wave 后备份安装，复核哈希，告诉我如何验证和恢复。不要强关进程。版本不同就停止覆盖，对照 3658.patch 检查上游并说明差异。如果同一行实际输入了两次，单独排查。

## 先辨认现象

| 现象 | 修复内容 |
| --- | --- |
| 冷启动后，微软拼音候选框跳到桌面边角，切换窗口再回来就正常 | 主窗口显示后，将已经聚焦的标签视图重新挂接一次，让 Windows 文本服务取得正确的输入焦点。 |
| 恢复的 PowerShell 中，输入命令、预测补全或退格时，上一行残留一份文字，新建终端通常正常 | 等待终端历史回放结束再启动首次同步，避免丢失换行后在错误的行重绘。 |

**如果同一行里真的出现两份词组**，先在空白 PowerShell 提示符下输入一次 `你好`，不要回车。全选当前输入行并复制到记事本核对，按 `Ctrl+C` 取消输入。与新建终端、Wave 外的 PowerShell 和记事本对照。若复制也出现两份，记录输入法、是否仅在 Codex CLI 中出现及复现步骤，另查重复提交。这里的补丁不对输入内容去重。

## 操作与回退

先确认公司允许本地修改该程序。在仓库目录的 PowerShell 中执行。默认安装目录为 `%LOCALAPPDATA%\Programs\waveterm`。其他安装位置在每条命令后追加 `-InstallDir 'D:\Apps\waveterm'`，指向含 `Wave.exe` 的目录。

```powershell
.\WaveFix.ps1 -Action Check
.\WaveFix.ps1 -Action Verify
```

`Check` 只读。原包执行 `Verify` 会在临时目录生成修复包、核对完整 SHA256 后删除。若已是组合修复包，两个操作都会核对现有哈希，无需再装。出现任何校验错误就停止。

保存工作，正常退出全部 Wave 窗口，等后台服务结束。从独立 PowerShell 执行安装，完成前不要重开 Wave。

```powershell
.\WaveFix.ps1 -Action Install
.\WaveFix.ps1 -Action Check
```

安装只替换 `resources\app.asar`，原包保存在同目录 `app.asar.0.14.5-3658.original`。写入前后都会校验。默认检测到 Wave 运行就停止，也可在独立终端追加 `-WaitSeconds 180`，最多等待三分钟。重复安装或恢复到当前状态不会写入。保留原快捷方式、工作区和输入法设置。

**恢复原版**时也要完全退出 Wave，再执行以下命令。恢复只接受本脚本备份位置中哈希正确的原包。若备份丢失，使用受信任的官方安装程序修复。升级后不要用旧包覆盖新版本。

```powershell
.\WaveFix.ps1 -Action Restore
.\WaveFix.ps1 -Action Check
```

## 重启验收

1. 从原快捷方式冷启动，恢复此前的 PowerShell 标签。首次测试前不要切换窗口或截图。用微软拼音输入 `nihao`，先不选词，确认候选框跟随光标。按 Esc 取消。
2. 在恢复的 PowerShell 提示符输入一段会触发历史预测的文字，如 `codex`，退格后重新输入，不执行命令。确认上一行没有残留副本，按 Ctrl+C 清空。再完全退出重开复测。
3. 若通常恢复多个窗口，逐一验证。既有手测覆盖单窗口，启动重影通过隔离回放验证，仍需在目标电脑实际试打。

## 校验与源码对照

| 文件 | 预期 SHA256 |
| --- | --- |
| Wave.exe | `2DEE45241E3F656F56B79B7CF641FE6E6737C787A4D21E45B0F2030596BE6DCD` |
| 原始 app.asar | `6FE263178C65F709B06351CC4D6F49066F834939775E74E2552F4052545D9D29` |
| 组合修复 app.asar | `629851C9BC34E1A0EC7DA63D2F57155959E843790313929CF95E0136FB20855F` |

- [安装差异](wave-0.14.5-x64.json) 包含原包的字节位置、修改前后文本。前 55 项更新 ASAR 头部的长度、偏移和校验值，后 7 项修改前端和主进程 JS。更新或重新打包会改变位置，禁止跨包复用。
- [源码补丁](3658.patch) 包含主窗口、终端回放和回归测试，对应 [661bc03](https://github.com/abandon17/waveterm/commit/661bc03b3a88205102f25fe8dfee6961bb24ec63) 与 [7d26c36](https://github.com/abandon17/waveterm/commit/7d26c3673603244010855eae602918a54e0733a3)。基线是 [2c128dd](https://github.com/wavetermdev/waveterm/commit/2c128dd47baf4cf2a38153da4d2504c3720832bd)，对应开发版 `v0.14.6-beta.5`。在该基线的干净工作树可用 `git apply --check <补丁路径>`。正式版安装只用上面的 PowerShell 脚本。
- [独立测试](Test-WaveFix.ps1) 需要原始包与匹配的 Wave.exe。运行 `.\Test-WaveFix.ps1 -StockArchive '原始文件路径'`，可追加 `-WaveExe '完整路径'`。它在临时目录复制文件，验证生成、安装、重复运行、回退和拒绝异常文件，不启动 Wave。
- 2026-12-26 核对时，[上游问题 #3657](https://github.com/wavetermdev/waveterm/issues/3657) 和 PR 都开放，尚未合并。[GitHub 正式版](https://github.com/wavetermdev/waveterm/releases/latest)、Windows [稳定渠道](https://dl.waveterm.dev/releases-w2/latest.yml) 和 [测试渠道](https://dl.waveterm.dev/releases-w2/beta.yml) 都指向 0.14.5。使用前可重新核对。

源码差异及程序片段来自 [Wave Terminal](https://github.com/wavetermdev/waveterm)，保留原项目 [LICENSE](LICENSE) 和 [NOTICE](NOTICE)。
