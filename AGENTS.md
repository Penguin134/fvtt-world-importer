# `fvtt-world-importer` 开发协作路由（AGENTS）

本仓库为 Fu vtt（`Practice` 主线，`fus.session-plugin.v1`，`host_api = 1`）的 Foundry VTT 世界与冒险模组导入插件（清单 ID `fvtt_world_importer`，当前版本 `0.4.0`）。本文件仅提供目录索引、红线不变量与常用命令；详细规格请按需阅读 `docs/`。

## 1. 目录结构与打包边界

- `plugin.json`：插件清单（7 项 `import_extensions`、6 项 `settings`、4 语种 `localization`）。
- `entry.gd` + `src/*.gd`：9 个运行时纯 GDScript 脚本（`extends RefCounted`）。
- `assets/`：运行时静态资源目录。
- `docs/`：面向开发者与智能体的技术文档及演进规划（**不打进发布包**）。
- `tests/`：本插件专属单元测试、对抗测试与 4 层 E2E 测试套件（**不打进发布包**）。
- `README.md`：面向跑团玩家与主持人的安装使用说明（**不打进发布包**）。

> `fuvtt-forge` 的 `validator.py` / `packager.py` 自动排除顶层 `docs/`、`tests/`、隐藏路径及 `AGENTS.md` / `README.md` / `.gitkeep`，确保发布 `.zip` / `.fup` 仅含运行时文件与自动内嵌的 `lib/fu_sdk/`。

## 2. 核心不变量

- **编码与路径**：全部源码、配置与文档必须为 UTF-8 无 BOM + LF（`\n`）换行；禁止写入本机绝对路径（统一使用 `<FUS_REPO_DIR>`、`<FUS_DEV_DIR>`、`<FUVTT_INSTALL_DIR>`、`<GODOT_BIN>` 占位符）。
- **脚本隔离**：`entry.gd` 与 `src/*.gd` 禁止全局 `class_name`、禁止 `preload()`、禁止直接调用不安全裸 `JSON.parse_string()`；`src/*.gd` 之间无顶层 `load()`，由 `entry.gd` 按运行目录相对加载并注入依赖。
- **SDK 边界**：通过 `lib/fu_sdk/v1.gd`（开发态自动回退 `../../shared/sdk/fu_sdk/v1.gd`）构建世界与组件；遵守两阶段导入（先几何 + `finish_geometry_preview()`，再资产与实体）和 `16 / 24 / 30 MiB` 体积预算；不在 `sprite_path` 写入 `user://`。
- **双代际兼容与规则隔离**：对 D&D 5e 通过 3 项运行时探针同时兼容 Pre-L1、L1 双写与 L1-only 宿主；对 PF2e 保持严格 D&D 隔离（仅写通用棋子、装饰物件与 `auto_bridge = false` 属性气泡）。

## 3. 常用校验、构建与测试命令

在 `<fuvtt-forge>` 工作区根目录执行（依赖 `<fuvtt-forge>/.env.local` 配置；独立检出时可通过 `FUVTT_FORGE_ROOT` 指定工具链根目录）：

```powershell
# 静态校验、确定性打包（.zip / .fup）与无头宿主验证
python shared/tools/fuvtt_cli.py validate fvtt-world-importer
python shared/tools/fuvtt_cli.py build fvtt-world-importer
python shared/tools/fuvtt_cli.py verify-host fvtt-world-importer --fus-repo auto

# 运行本插件全部单元测试与 4 层 E2E 套件
python -m unittest discover -s mods/fvtt-world-importer/tests -v

# 单向同步至 FUS 开发仓（含 --precheck 预检）
python shared/tools/fuvtt_cli.py sync-upstream --help
```

## 4. 按需读取文档索引

开发或审查时仅打开与当前任务相关的文档，避免全量加载无关上下文：

| 文档路径 | 内容范围 |
| :--- | :--- |
| `docs/architecture.md` | 运行时边界、宿主双代际三探针、9 脚本职责与公共签名、`inspect_import` 契约 |
| `docs/fvtt-parsing.md` | ZIP/目录双源解析、LevelDB/Snappy/NeDB、Adventure `packs/` 提取与规范化模型 |
| `docs/mapping-and-assets.md` | 两阶段导入不变量、场景/墙门光映射、角色/怪物/气泡/实体库与图片管线 |
| `docs/testing-and-errors.md` | 18 项异常边界矩阵、环境变量配置与 7 套测试执行指南 |
| `docs/plans/pf2e-multi-ruleset-blueprint.md` | PF2e 与多规则集 Pull 水合源数据契约（Phase 1 规格与 Phase 2 宿主 TODO，未开工） |
| `../../shared/sdk/README.md` | 防腐层 `fu_sdk` 接口说明（35 脚本锁） |
| `../../shared/docs/plugin-lifecycle.md` | Fu vtt 会话导入插件生命周期与清单规范 |
| `../../shared/docs/desktop-and-scene-api.md` | 场景、迷雾、高度与权限接口参考 |
| `../../shared/docs/macro-and-rules.md` | 障碍物烘焙与规则数据适配说明 |
| `../../shared/docs/playtest-notes.md` | Steam Playtest 版本变动与兼容性记录 |
