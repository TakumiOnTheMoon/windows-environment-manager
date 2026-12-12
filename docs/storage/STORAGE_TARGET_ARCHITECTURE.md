# 存储目标架构（Phase 2）

- 制定日期：2026-12-12
- 依据：`STORAGE_AUDIT_REPORT.md`（Phase 1 + 1b 提权补充审计）
- 状态：**待用户确认**（确认前不实施任何迁移）
- 前提变更：Windows Sandbox 已获批准禁用（重启后 C 盘回收 ~40 GB）

---

## 1. 目标磁盘分工

| 盘 | 硬件 | 目标定位 | 空间预算 | 预警阈值 |
|---|---|---|---|---|
| **C:**（WD Blue NVMe 500G） | 最可靠、最快 | OS + 核心应用 + 开发工具 + pagefile；用户文档走 OneDrive KFM | Sandbox 禁用后可用 ~350 GB；新增大型应用原则不进 C | < 15% 告警 |
| **D:**（Lexar NVMe 500G，卷标改为 "Games"） | NVMe，可靠性档案弱于 WD | **高性能游戏库**（高频游戏、常玩游戏）+ 启动器下载暂存 | 保持 ≥ 100 GB 可用 | < 20% 告警（大作更新需临时空间） |
| **E:**（WD 7200rpm HDD 500G） | 机械，31,013h 老化 | 低频游戏下沉区 + BACKUP 一级副本 | — | < 10% 告警 |
| **G:**（Seagate 5400rpm 1TB，通电 1,753h） | 机械、最慢、最年轻 | **ARCHIVE 媒体归档 + BACKUP 终点**（系统镜像、配置备份、冷数据） | 893 GB 空闲 | < 10% 告警 |

分工理由：性能层（C/D NVMe）承载需要随机读写的内容；容量层（E/G HDD）承载顺序读取与冷数据。游戏 = 可重建数据 → 可与可靠性稍弱的 Lexar 匹配；E 盘老化 → 只放可再下载的游戏与副本，不放唯一重要数据。

## 2. 完整目录树与用途

```
C:\                          系统 + 核心应用（结构不动）
  ├─ Users\Haoxiang\
  │    ├─ Desktop|文档|图片   → OneDrive KFM（现状保留）
  │    ├─ Videos\            用户媒体（14 GB，Phase 4 决定是否下沉 G:\Media）
  │    └─ Downloads\         下载暂存（阈值：>20 GB 时清理/归档）
  └─ ProgramData\            系统应用数据（Sandbox 镜像移除后 ~10 GB）

D:\  （卷标 Games）
  ├─ Games\                  游戏库根（启动器管理目录保持原生结构）
  │    ├─ TencentGame\       WeGame 系游戏（英雄联盟等，高频 → 留 D）
  │    ├─ Epic Games\        Epic 游戏 + Rockstar
  │    └─ Ubisoft\           Anno 1800 等
  ├─ SteamLibrary\           Steam 官方库（保留现名，由 Steam 存储管理器管理）
  └─ （今后新增游戏一律安装到 D:\Games\<启动器>\ 或 Steam 库）

E:\  （HDD）
  ├─ Games\                  低频游戏下沉区（QQ炫舞等，现状保留）
  └─ Backup\                 BACKUP 一级副本（近期备份、待验证恢复镜像）

G:\  （HDD，1TB）
  ├─ Media\                  媒体资产（现有 42 GB）
  ├─ Archive\                低频归档（旧项目、旧安装包、长期保存）
  └─ Backup\                 系统镜像 / 配置备份 / 冷数据终点（与 E:\Backup 分层）
```

规则：**用户可见文档不与软件安装目录混合；游戏库与应用分离；每块盘只有一个根级职责。**

## 3. 软件分级与安装策略

| 级别 | 示例 | 安装位置策略 |
|---|---|---|
| 系统级/运行时 | .NET、VC++、驱动、Office、Adobe | C（默认安装器行为，不迁移） |
| 核心工具 | Git、VS Code、浏览器、WinRAR、qBittorrent | C（体积小，保持官方默认） |
| 国产通信 | 微信、QQ | C 程序本体；数据/缓存治理见 §5 |
| 启动器 | Steam、WeGame、Epic、Ubisoft、Paradox、Rockstar | C 程序本体（现状保留），**游戏内容按 §2 落盘** |
| 大型游戏 | — | 高频 → D；低频 → E；以启动器官方"移动/更改安装位置"机制迁移 |
| 便携软件 | — | D:\Tools 或 G:\Archive（按使用频率） |
| 开发环境 | Python/Node/SDK（未来） | C:\Users\...\（官方默认）+ 仓库统一放 `D:\Dev`（待建立，见 §6） |

不强制统一安装路径；一切迁移以各软件官方机制优先。

## 4. 游戏管理策略

- 高频/性能敏感（PUBG、英雄联盟）→ D 盘 NVMe，不动。
- 低频大容量（QQ炫舞 52G、Hogwarts Legacy 等）→ 逐个确认游玩频率后，用启动器官方迁移功能下沉 E 盘。
- 迁移顺序原则：先 Steam 库（官方存储管理器最可靠）→ WeGame（官方下载路径）→ Epic（官方支持有限，最后处理）。
- 每个游戏迁移前记录：当前大小、目标路径、迁移方式、回滚方法。

## 5. 应用数据与缓存治理（重点对象）

| 应用 | 数据位置 | 策略 |
|---|---|---|
| 微信/QQ | Roaming\Tencent（3.0 GB，增长源） | 聊天记录保留；附件/缓存定期清理（Phase 5 出白名单规则，先 Dry Run） |
| WeGame | Local\WeGame + 下载缓存 | 确认下载缓存路径，限制/清理 |
| qBittorrent | 下载落盘位置待确认 | 下载目录指到非 C 盘；做种完成后清理规则 |
| WER 转储 | ProgramData\Microsoft\Windows\WER（1.42 GB） | 可安全清理（Phase 5 批准后执行） |
| NVIDIA Installer2 | Program Files\NVIDIA\...\Installer2 | 保留最近版本，旧安装包可清理 |
| Windows\Installer | 3.33 GB | **不清理**（MSI 缓存，卸载/修复依赖） |
| Ubisoft ProgramData | 5.05 GB | 查明构成后决定（Phase 5） |
| 禁止项 | 聊天记录、文档、凭证、数据库、源码 | 永不自动删除 |

## 6. 开发环境策略

- 现状极轻量（d:\Developers 0.2 MB），预留规则即可：仓库统一放 `D:\Dev\`（NVMe，随 D 盘游戏库共存，容量预警同 D）；构建产物/依赖缓存放各仓库内并由 .gitignore 管理；未来若用 WSL/Docker → 放 C（官方默认位置），纳入预警。

## 7. 空间预算与预警阈值

- C < 15%、D < 20%、E/G < 10% 触发告警（Phase 6 自动化脚本实现，输出到维护日志）。
- D 盘更新前自检：安装 >30 GB 大作前确认 D 可用 ≥ 1.5× 游戏体积。

## 8-10. 迁移优先级 / 风险 / 回滚（摘要，细化见 Phase 3 的 MIGRATION_PLAN）

| 优先级 | 动作 | 风险 | 回滚 |
|---|---|---|---|
| P0 | 禁用 Windows Sandbox（已批准） | 极低（官方功能开关） | 重新启用功能 |
| P1 | D 卷标改 "Games" | 极低（不影响数据） | 改回 |
| P2 | WER 清理（1.4 GB） | 低（系统自动重建） | 无需 |
| P3 | 低频游戏下沉 E（逐个、官方机制） | 中（启动器差异） | 用同一官方机制移回 |
| P4 | Videos 下沉 G、备份体系建立 | 低-中 | 复制回退 |

## 11-13. 自动维护与治理（Phase 6-7 规划）

- `audit-storage.ps1`：周期审计（本报告脚本化）+ 空间预警。
- `cleanup-cache.ps1`：白名单式缓存清理，**默认 Dry Run**，明示文件/空间收益/风险。
- 维护日志与迁移记录：`reports/`（不入 Git）；配置备份到 `G:\Backup\config\`。

## 14. 未来扩容与演进

- Lexar SSD（D 盘）磨损指标未上报 → 列为未来更换/扩容候选；更换前以 G:\Backup 承接全量备份。
- 若游戏库继续增长：优先下沉 E；E 满 → G 承接低频游戏（接受加载变慢）。
- 架构演进原则：只增不改根级职责；任何调整走审计 → 方案 → 批准 → 实施 → 记录流程。

## 15. 待用户确认事项（沿用审计报告 §6）

1. 休眠是否使用（hiberfil 6.5 GB）？
2. 低频游戏清单（QQ炫舞 / Hogwarts Legacy / Anno 1800）？
3. iLoader 来源与用途？
4. 微信/QQ 聊天记录保留与备份要求？
5. `D:\Dev` 目录是否按 §6 建立？
