# 异常边界矩阵与自动化验证体系

本文档记录 `fvtt-world-importer` 的 18 项异常与边界处理规范，以及本仓库 `tests/` 下全部自动化测试套件与工具链校验命令。

## 1. 异常与边界处理矩阵

| # | 异常 / 边界场景 | 检测位置 | 处理策略与期望结果 |
| :--- | :--- | :--- | :--- |
| 1 | 损坏、ZIP64、分卷或膨胀比超限（`> 1032x`）的 `.zip` | `fvtt_source.open()` | 安全关闭句柄，返回明确错误码并由 `entry.gd` 映射为可读中文 `reason` |
| 2 | 选中非 `world.json`/`module.json` 的 `.json`（如 `gateway.json`） | `fvtt_source.open()` | 立即拒绝并提示选择 `world.json` 或 `module.json` |
| 3 | 缺失、深度 `> 1`、多候选或结构非法的清单 JSON | `fvtt_source.open()` | 剥离 BOM，按 `depth0_world > depth1_world > depth0_module > depth1_module` 唯一匹配，拒绝歧义与缺关键键文档 |
| 4 | 无 `data/` 的 Adventure 模组或显式 `packs: []` | `entry.gd:_read_all_collections()` | 自动从 `packs/` 提取 `type == "Adventure"` 的 `!adventures!*` 并按 `_id` 去重；显式 `packs: []` 直接返回 `missing_required_collections` |
| 5 | 空文件或损坏的 `.db` / `.ldb` / `.log` | `fvtt_nedb` / `fvtt_leveldb` | 必需集合不可读时返回 `err_failed`；NeDB 单坏行跳过告警；WAL 尾部截断安全终止；SSTable 魔数/Footer/Snappy 硬错误立即上报 |
| 6 | 悬空 `token.actorId` | `fvtt_normalizer.normalize()` | 保留棋子放置并回退 token 自身字段，标记 `actor_missing = true` 记告警；D&D 下不生成无效怪物图鉴面板 |
| 7 | `< 3` 顶点墙、虚灵墙与 PF2e 距离受限墙 | `fuvtt_mapper.map_to_world()` | 跳过纯虚灵墙与 `< 0.5 px` 退化线段；PF2e 距离受限墙映射为 `add_wall` 并挤出 4 顶点闭环矩形 |
| 8 | `> 64` 场景 / `> 512` 楼层 / `> 10000` 实体超限 | `fuvtt_mapper.map_to_world()` | 第 `65..512` 场景归入入口场景附加楼层并告警；超过 `512` 楼层或 `10000` 实体安全截断并告警 |
| 9 | D&D `ac.calcs` 残余 `ac.flat` / token `delta` 与 PF2e 无甲 AC | `fvtt_normalizer.normalize()` | `ac.value` 覆写严格门控 `system_id == "pf2e"`；PF2e 无甲归 `0`（`show_ac = false`）；D&D 保持 5 步精确 AC 算法 |
| 10 | `.gif`、`PSAI` WebP 与含 `NUL`/XXE 的 `<svg` | `fuvtt_assets.gd` | WebP 放行 `PSAI`/`ICCP`/`EXIF`/`XMP `；SVG 校验 `NUL`/UTF-8 并拦截 `<!ENTITY`/`<!DOCTYPE`；`.bmp`/`.svg` 转 `.png`；`.gif` 在 `skip_missing_assets=true` 时降级跳过且不计入 `counts.unsupported` |
| 11 | `modules/<id>/` 本地路径 vs 外部/系统/离线远端引用 | `fvtt_source` + `fuvtt_assets` | Adventure 模式剥离自身 `modules/<id>/` 前缀；外部缺失与离线 URL 按 `skip_missing_assets` 降级告警或中止 |
| 12 | 用户中途取消（`session.is_cancelled()`） | `entry.gd` 与各阶段循环 | 立即释放句柄、调用 `cleanup_published()` 与 `rollback_entity_library()` 并返回 `err_cancelled` |
| 13 | D&D 角色卡 64 卡上限与 35 KiB 单卡预算 | `fvtt_dnd_sheet_builder.gd` | 优先保留已放置 PC；单卡超 35 KiB 依次裁剪详情/物品/法术文本；整模块超预算二分裁剪或告警省略 |
| 14 | `world.modules` `16 / 24 / 30 MiB` 体积上限 | `fuvtt_mapper.map_to_world()` | `fvtt_world_importer` 档案按 `trim_level 0 -> 1 -> 2` 渐进裁剪，仍超限时省略该可选模块并告警 |
| 15 | 超过 `int64` 的数字字符串与异常类型选项 | `entry.gd` / `fvtt_normalizer` | `_parse_int64_str` 守卫 64 位整数边界；`_sanitize_options` 防御 `null`/`NaN`/非预期类型；HP 严格钳位 |
| 16 | PF2e PC/`familiar` 无 `hp.max`、过量 HP、`loot` 与 0-HP 危害 | `fvtt_normalizer` + `fuvtt_mapper` | PC/`familiar` 缺 `hp.max` 时推导/回退；保留过量 `hp_cur`（如 `205/185`）；`loot` 映射非单位物件；0-HP 危害跳过气泡；零 D&D 卡片写入 |
| 17 | 目录导入触发宿主活动名覆写 | `entry.gd` / `fuvtt_mapper.gd` | `source_kind == "dir"` 发出提示告警，同时在楼层名与 `world.modules` 保留真实 `world.title` |
| 18 | `entity-library` 隔离与 `.revision` 冲突 | `fuvtt_mapper.gd` | 四重门控隔离测试环境；跳过 `loot`；`ReadLibraryRecords` 链式传递 `.revision` 并支持并发安全回滚 |

## 2. 目录落位与环境配置

- **测试目录**：本插件全部测试脚本与测试夹具位于本仓库 `tests/` 目录（`fuvtt-forge` 的 `validator.py` / `packager.py` 自动排除顶层 `docs/` 与 `tests/`，不会打进发布 `.zip` / `.fup`）。
- **工具链依赖**：默认检出于 `<fuvtt-forge>/mods/fvtt-world-importer/` 时，`tests/_test_env.py` 自动定位 `fuvtt-forge/shared/tools/fuvtt_devtools` 与 `shared/sdk/fu_sdk/`；若独立检出于其他目录，设置环境变量 `FUVTT_FORGE_ROOT=<fuvtt-forge-path>` 即可。
- **临时产物与缓存**：统一收敛于 `<fuvtt-forge>/build/fvtt-world-importer/` 与 `<fuvtt-forge>/.cache/test_tmp/`。
- **可选真实世界包环境变量**（配置于 `<fuvtt-forge>/.env.local` 或当前终端）：
  - `GODOT_BIN=<GODOT_BIN>`（Godot 4.8-beta1 Mono 无头控制台）
  - `FUS_REPO_DIR=<FUS_REPO_DIR>`（只读 `FUS` `main` 快照）与 `FUS_DEV_DIR=<FUS_DEV_DIR>`（可写开发仓）
  - `FUVTT_BGDIA_ZIP=<FVTT_WORLD_ZIP>`（D&D 5e v9 世界包）与可选 `FUVTT_BGDIA_DIR=<FVTT_WORLD_DIR>`（v14 解压目录）
  - `FUVTT_PF2E_7Z=<FUVTT_PF2E_7Z>`（PF2e AP204 合集包）
  - 严格 E2E 开关：`FUVTT_E2E_REQUIRE_GODOT=1`、`FUVTT_E2E_REQUIRE_FIXTURES=1`

## 3. 校验、构建与测试执行命令

以下命令默认在 `<fuvtt-forge>` 工作区根目录执行（在插件根目录执行时将路径前缀 `mods/fvtt-world-importer/` 去掉即可）：

### 3.1 静态门禁、打包与无头宿主验证

```powershell
# 静态契约门禁校验
python shared/tools/fuvtt_cli.py validate fvtt-world-importer

# 确定性构建（产出 .zip、逐字节一致的 .fup 与 build-manifest.json）
python shared/tools/fuvtt_cli.py build fvtt-world-importer

# Godot 无头编译与宿主导入回合验收
python shared/tools/fuvtt_cli.py verify-host fvtt-world-importer --fus-repo auto
python shared/tools/fuvtt_cli.py verify-host fvtt-world-importer --fus-repo auto --sample <FVTT_WORLD_ZIP>
```

### 3.2 插件全量单元测试与集成测试（`mods/fvtt-world-importer/tests/`）

```powershell
# 一次性发现并运行全部插件测试
python -m unittest discover -s mods/fvtt-world-importer/tests -v

# 按专题单独执行
python mods/fvtt-world-importer/tests/test_fvtt_parser.py -v             # 解析器、LevelDB/Snappy/NeDB 与规范化
python mods/fvtt-world-importer/tests/test_fuvtt_mapper.py -v            # 两阶段映射、资产管线与宿主验证
python mods/fvtt-world-importer/tests/test_fvtt_r1_sync.py -v            # D&D 角色卡、怪物图鉴、气泡与双代际探针
python mods/fvtt-world-importer/tests/test_fvtt_pf2e.py -v               # PF2e Adventure、HP 回退与 D&D 隔离
python mods/fvtt-world-importer/tests/test_fvtt_tier5_adversarial.py -v  # Tier 5 对抗性边界与畸形输入
```

### 3.3 黑盒 4 层 E2E 回归测试

```powershell
# D&D 基础与边界 4 层 E2E（105 用例；支持 --smoke / --tier 1 2 3 4）
python mods/fvtt-world-importer/tests/test_e2e_fvtt_world_importer.py -v

# R1/R2/R3 综合 4 层 E2E（103 用例，覆盖 AP204 .7z 与 bgdia.zip 真实负载）
python mods/fvtt-world-importer/tests/test_e2e_fvtt_r1_r2.py -v
```
