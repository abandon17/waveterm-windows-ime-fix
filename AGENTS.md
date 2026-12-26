# 给 Codex 的处理步骤

1. 阅读 README.md，区分首次候选框错位、跨行显示残影和同一行实际重复上屏。仅有实际重复上屏时先复现和定位输入源，不安装此补丁来消重。
2. 确认使用的是目标 Wave.exe 的安装目录。用 `.\WaveFix.ps1 -Action Check` 检查。在非默认目录时每次传相同的 `-InstallDir`。已安装组合修复就跳过替换，转到冷启动验收。
3. 属于匹配的原版时，先执行 `.\WaveFix.ps1 -Action Verify`。用户要求修复且环境允许时，从独立于 Wave 的会话执行 `.\WaveFix.ps1 -Action Install`。需要等待用户保存退出时可加 `-WaitSeconds 180`。不要强杀 Wave、wavesrv 或当前 Codex 会话，不要删除用户数据或更改公司执行策略。
4. 再跑 `Check`，报告实际哈希、备份位置和 `Restore` 命令。区分文件校验和人工体验验收。请用户按 README.md 在真实输入法环境冷启动试打。
5. 未知版本、仅含早期候选框补丁的包、损坏备份或校验异常时停止替换。不要改哈希白名单或向新构建套用旧偏移。用以下命令复查 PR 和正式版，再对照目标版本源码中的 `relaunchBrowserWindows`、`TermWrap.initTerminal`、`loadInitialTerminalData` 与 `handleResize`，查看是否已有等效修复。对新版本先在独立副本验证。

```powershell
gh pr view 3658 -R wavetermdev/waveterm --json state,mergedAt,reviewDecision,url
gh release view -R wavetermdev/waveterm --json tagName,publishedAt,url
```

本仓库只用于对照和本地修复，无需上传公司电脑上的文件、日志、截图、配置或终端历史。
