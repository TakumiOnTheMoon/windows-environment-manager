# 存储现状审计报告（Phase 1）

- 审计日期：2026-12-12
- 审计方式：只读（Get-PhysicalDisk / Get-Disk / Get-Partition / Get-Volume / FSO 尺寸统计 / 注册表卸载项）
- 主机：MSI MS-7C82（桌面主板），物理内存 16 GB
- 状态：**只读调查，未做任何变更**

---

## 1. 磁盘资产清单

| 磁盘 | 型号 | 类型 | 接口 | 容量 | 分区/卷 | 已用 | 可用 | 健康 |
|---|---|---|---|---|---|---|---|---|
| 0 | Seagate ST1000LM024 | HDD（2.5"，5400rpm） | SATA | 931.5 GB | G: "Media" | ~38.3 GB | 893.2 GB | Healthy |
| 1 | WDC WD5000AAKX | HDD（3.5"，7200rpm） | SATA | 465.8 GB | E: "HDD" | ~198.9 GB | 266.9 GB | Healthy |
| 2 | Lexar 500GB SSD | SSD | NVMe | 465.8 GB | D: "Apps" | ~357.8 GB | 107.9 GB | Healthy |
| 3 | WDC WDS500G2B0C（Blue NVMe） | SSD | NVMe | 465.8 GB | C: "Windows" + EFI/Recovery | ~154.5 GB | 310.1 GB | Healthy |

补充：C 盘含 pagefile.sys 7.4 GB + hiberfil.sys 6.5 GB（对应 16 GB 内存）。

**Unknown / 测量受限（非管理员会话）：**
- SMART 温度/磨损/通电时长需管理员权限（Get-StorageReliabilityCounter 返回为空）；仅确认四块盘 HealthStatus=Healthy。
- `C:\Windows`、`C:\Users`、`C:\ProgramData` 总尺寸被 ACL 拒绝；按顶层可测项估算 C 盘系统+用户约 150 GB（其中 Program Files (x86) 10.7 GB、Office 4.9 GB、Adobe 2.3 GB、Tencent 2.0 GB）。
- Hyper-V 是否有虚拟机 Unknown（目录存在但无权限枚举 vhdx）；已确认**未安装 WSL、无 Docker**；存在 Windows Sandbox 功能。
- 存在一个 `Temp:` 逻辑映射（WinGet 缓存 357 MB），非物理分区。

### 性能分层结论

1. **C（WD Blue NVMe）**：最可靠 NVMe、余量最大（310 GB）→ 系统盘定位正确。
2. **D（Lexar NVMe）**：性能好，但为无序列号记录的 Lexar 盘，可靠性档案弱于 WD → 适合可重建数据（游戏库），**不适合唯一重要数据**。
3. **E（WD 7200rpm HDD）**：机械，随机性能差 → 低频游戏、大文件顺序读取。
4. **G（Seagate 5400rpm 2.5"）**：最慢，但 **893 GB 空闲、几乎闲置** → 最大的未利用资源，适合归档/备份/冷数据下沉。

---

## 2. 目录空间分布

### 各盘顶层（≥300 MB）

| 盘 | 主要占用 |
|---|---|
| C: (~155 GB) | pagefile 7.4G、hiberfil 6.5G、Program Files (x86) 10.8G、Office 4.9G、Adobe 2.3G、Tencent 2.0G、AppData（Local\Packages 10.3G、Local\Programs 1.8G、Roaming\Tencent 3.0G）、Videos 14.1G、OneDrive ~1.1G |
| D: "Apps" (358 GB) | **Games 310.3 GB**（TencentGame 62G、Epic Games 140.5G、Ubisoft/Anno 1800 等）、**SteamLibrary 47.9 GB** |
| E: "HDD" (199 GB) | **Games 196.6 GB**（含 QQ炫舞 52G 等）、App Cache 1.8 GB |
| G: "Media" (38.3 GB) | Media 42.1 GB，其余 893 GB 空闲 |

### 关键观察

- **D 盘卷标 "Apps" 与实际用途不符**：已用 358 GB 中 96% 是游戏，实际是游戏盘。
- **游戏库三分天下**：D:\Games（内混 TencentGame/Epic/Ubisoft 三套子结构）+ D:\SteamLibrary + E:\Games，无统一治理结构。
- **ProgramData 中的游戏数据**：Ubisoft 5.2 GB、Hogwarts Legacy 1.2 GB（配置/存档类，迁移需谨慎，暂不动）。
- **OneDrive 已启用 Known Folder Move**：Desktop/文档/图片已重定向（文档 1.0 GB）→ 用户文档已有云备份基础，应延续。
- **Videos 14.1 GB 在本地 C 盘**，未纳入数据体系；Downloads 仅 0.2 GB，无堆积。
- AppData 整体健康（Local\Temp 仅 0.45 GB）；腾讯系（Roaming\Tencent 3.0 GB）是最大本地增长点。
- Steam 本体在 C、库在 D → 结构合理，无需迁移。

---

## 3. 应用资产清单（注册表卸载项 × 目录 × 开始菜单交叉核对）

> SizeMB 来自注册表 EstimatedSize。完整清单约 40 项，以下为重要条目。

| 应用 | 版本 | 位置 | 类别 | 空间/数据 | 治理建议 |
|---|---|---|---|---|---|
| Microsoft 365 | 16.0.20625 | C:\Program Files\Microsoft Office | 办公核心 | 4.9 GB | 保留原位（Click-to-Run 不可迁移） |
| Adobe Acrobat DC | 26.001 | C:\Program Files\Adobe | 专业软件 | 2.6 GB | 保留原位 |
| 微信 Weixin | 4.2.1 | C:\Program Files\Tencent\Weixin | 国产通信 | 程序 0.96G + Roaming 数据 | **重点治理**：聊天附件/缓存增长源 |
| QQ NT | 9.9.27 | C:\Program Files\Tencent\QQNT | 国产通信 | ~1 GB | 同上 |
| WeGame | — | C:\Program Files (x86)\WeGame | 游戏启动器 | 1.85G + Local 缓存 | 保留；关注下载缓存 |
| Steam | 2.10.91 | C:\Program Files (x86)\Steam | 游戏启动器 | 0.77G，库在 D | 保留 |
| Epic Launcher | 0.131 | %LOCALAPPDATA%\Epic Games | 游戏启动器 | 0.87G；游戏在 D (140.5G) | 保留 |
| Ubisoft Connect | 168.1 | C:\Program Files (x86)\Ubisoft | 游戏启动器 | ProgramData 5.2 GB | 保留；查明 ProgramData 占用来源 |
| Git | 2.56.1 | C:\Program Files\Git | 开发工具 | 0.45 GB | 保留原位 |
| VS Code (User) | 1.149.1 | %LOCALAPPDATA%\Programs | 开发工具 | 1.05 GB | 保留（官方 user setup 位置） |
| Chrome | 158.0 | C:\Program Files\Google | 浏览器 | 0.52 GB | 保留 |
| qBittorrent | 5.3.1 | C:\Program Files\qBittorrent | 下载器 | 0.31 GB | 下载落盘位置待确认 |
| PotPlayer | 26.10 | C:\Program Files\DAUM | 媒体 | 小 | 保留 |
| PUBG | — | D:\SteamLibrary | 大型游戏 | SteamLibrary 内 | 高频性能敏感 → 留 D |
| QQ炫舞 | — | E:\Games\Tencent Games | 大型游戏 | 52 GB | 低频+机械盘，位置已合理 |
| 英雄联盟(WeGame版) | — | D:\Games\TencentGame | 大型游戏 | 62 GB 内 | 高频 → 留 D |
| Anno 1800 | — | D:/Games/Ubisoft | 大型游戏 | — | 视频率留 D 或下沉 E |
| Hogwarts Legacy | — | 库内 + ProgramData 1.2G | 大型游戏 | — | 若低频可下沉 |
| Paradox Launcher v2 | 2.4 | %LOCALAPPDATA%\Programs | 游戏启动器 | 0.12 GB | 保留 |
| Rockstar Launcher | 1.0.105 | D:\Games\Epic Games\Rockstar | 游戏启动器 | 0.24 GB | 位置非标准，低风险可接受 |
| NVIDIA 驱动 610.88 | — | Program Files + Local\NVIDIA 0.55G | 系统级 | — | 保留；Installer2 可清理 |
| iLoader | 2.4.2 | C:\Program Files\Tools\iloader | 第三方工具 | 0.02 GB | **来源/用途需用户确认** |
| WinRAR/Notepad++/Edge/.NET8/VC++ 等 | — | — | 基础工具 | 小 | 保留 |

**未发现**：WSL、Docker、第三方虚拟机、独立 Python/Node SDK（开发环境极轻量，d:\Developers 仅 0.2 MB）。

---

## 4. 现有架构问题（按严重度排序）

1. **P1 - D 盘空间预算风险**：Lexar NVMe 仅剩 107.9 GB（23%），且是唯一高性能游戏盘；大作单次更新 30-80 GB 随时可能触底。卷标 "Apps" 误导。
2. **P1 - G 盘严重闲置**：1 TB 中 893 GB 空闲，没有承担归档/备份职能；E/D 冷数据无下沉通道。
3. **P2 - 游戏库无治理结构**：三处分散、子结构混杂、无统一清单与迁移标准。
4. **P2 - 用户数据体系断层**：Desktop/文档/图片走 OneDrive，但 Videos（14 GB）、下载暂存、G:\Media（42 GB）无统一规则。
5. **P3 - 增长型应用数据未治理**：微信/QQ 附件缓存、WeGame 下载缓存、qBittorrent 落盘位置。
6. **P3 - C 盘系统杂项**：hiberfil 6.5 GB（若不用休眠可回收）、NVIDIA Installer2 历史安装包。
7. **P4 - iLoader 来源未确认**。

---

## 5. 初步目标架构方向（待确认，非最终方案）

| 盘 | 定位 | 理由 |
|---|---|---|
| C (WD NVMe) | OS + 核心应用 + 开发工具 + pagefile；文档继续走 OneDrive | 最可靠最快、余量最大；保持现状微调 |
| D (Lexar NVMe) | **高性能游戏库**：统一 `D:\Games` 结构（SteamLibrary/Epic/Tencent/Ubisoft 各归其位）；预警阈值 20% | NVMe 匹配高频游戏；游戏=可重建数据 |
| E (WD 7200rpm) | 低频游戏下沉区 + 大文件顺序数据 + BACKUP 一级副本 | 机械盘顺序读尚可、随机差 |
| G (Seagate 5400rpm) | ARCHIVE（媒体归档）+ BACKUP（系统镜像/配置备份）+ 冷数据最终下沉 | 893 GB 空闲，最慢但最适合冷数据 |

预警阈值建议：C < 15%、D < 20%（游戏更新需大块临时空间）、E/G < 10% 告警。

---

## 6. 需要用户确认的信息

1. D 盘是否正式定位为"高性能游戏库"（卷标可改 Games，不再安装常规应用）？
2. 休眠功能是否使用（决定 hiberfil.sys 6.5 GB 是否回收）？
3. QQ炫舞 / Hogwarts Legacy / Anno 1800 等的游玩频率（决定是否下沉 E 盘）？
4. iLoader 的来源与用途？
5. G 盘接受作为归档 + 备份盘（含未来系统镜像/配置备份落地）？
6. 微信/QQ 聊天记录是否长期保留并纳入备份范围（影响缓存治理激进度）？

> 以上确认后进入 Phase 2（STORAGE_TARGET_ARCHITECTURE.md）。本阶段未执行任何写操作。

---

## 7. 提权补充审计结果（Phase 1b，2026-12-12）

来源：`reports\admin-audit-20261212.txt`、`admin-audit2-20261212.txt`、`admin-audit3-20261212.txt`（管理员只读测量）。

### 7.1 SMART / 可靠性

| 磁盘 | 温度 | 磨损度 | 通电时长 | 读取错误 |
|---|---|---|---|---|
| Seagate 1TB (G:) | 28°C | 0% | **1,753 h**（很年轻） | 0 |
| WD5000AAKX (E:) | 36°C | —（HDD 不适用） | **31,013 h**（使用较久） | 0 |
| Lexar SSD (D:) | 32°C | 未上报（Unknown） | 未上报 | — |
| WD Blue NVMe (C:) | 30°C | 未上报（Unknown） | 未上报 | — |

结论：全盘温度健康；两块 SSD 的磨损指标固件未上报（已记 Unknown）；E 盘通电 3.5 年+，作为重要数据唯一存放点不理想（应配合 G 盘备份）。

### 7.2 C 盘精确尺寸（逻辑尺寸，含 WinSxS 硬链接重复计数，实际物理占用更低）

| 目录 | 大小 |
|---|---|
| C:\Windows | 56.92 GB（其中 Installer 3.33、SoftwareDistribution 0.61） |
| C:\Users | 39.32 GB（Haoxiang 39.27） |
| C:\ProgramData | **50.43 GB** ⚠️ |
| C:\Program Files | 21.11 GB |
| C:\Program Files (x86) | 10.50 GB |
| pagefile.sys + hiberfil.sys | 13.93 GB |

### 7.3 重大发现：ProgramData\Microsoft\Windows\Containers = 40.34 GB

- 该目录是 **Windows Sandbox（Windows 沙盒）** 的基础镜像与层文件。
- ProgramData 明细：Containers 40.34G、WER（错误报告转储）1.42G、Windows Defender 1.18G、Ubisoft 5.05G、Hogwarts Legacy 1.22G、其余 <0.3G。
- **治理选项**（需用户决策）：
  - A. 若不使用沙盒 → 禁用 Windows Sandbox 功能，可回收 ~40 GB（可随时重新启用恢复，回滚容易）；
  - B. 偶尔使用 → 保留，但接受 C 盘常态占用；
  - C. 高频使用 → 考虑将沙盒数据位置自定义到其他盘（官方支持程度有限，需单独验证）。
- WER 1.42 GB 属可安全清理项（系统自动管理，磁盘清理工具可处理）。

### 7.4 Hyper-V / VM

- Hyper-V 模块存在但 **无任何已定义虚拟机**；未发现任何 vhdx。→ 虚拟化占用仅 Sandbox 一项。

### 7.5 对架构结论的影响

1. C 盘"已用 154.5 GB"中 **~40 GB（26%）是 Sandbox 镜像**——处置后 C 盘余量将升至 ~350 GB，"C 盘空间不足"的假设性压力基本解除。
2. WER 1.4 GB、Windows\Installer 3.3 GB（MSI 缓存，谨慎清理）列入 Phase 5 应用治理清单。
3. E 盘 HDD 老化证据（31,013 h）强化了"G 盘承接备份、重要数据不单点存放"的架构必要性。

