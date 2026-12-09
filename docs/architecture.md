# 架构、宿主契约与模块拆分（`v0.4.0`）

本文档说明 `fvtt-world-importer` 的运行时边界、宿主双代际兼容探测、9 个 GDScript 脚本的职责拆分以及 `inspect_import()` / `prepare_import()` 的入口契约。

## 1. 插件标识与验证基线

- **目录与 ID**：目录 `mods/fvtt-world-importer/`；清单 ID `fvtt_world_importer`；版本 `0.4.0`；入口 `entry.gd`。
- **宿主协议**：`fus.session-plugin.v1`（`host_api = 1`，`scope = "session"`），运行于 Godot 4.8-beta1 Mono（`.NET 10 CoreCLR`）后台导入线程的瞬态 `RefCounted` 实例。不混用早期已废弃的 `FUS-F2`（`f2.feature_plugin.v1`）接口。
- **清单声明**：
  - `import_extensions`：7 项（`zip`、`rar`、`7z`、`tar`、`gz`、`json`、`db`）。
  - `settings`：6 项 UI 配置（见 §4）。
  - `localization`：内置 4 语种（`zh_CN`、`en`、`es`、`zh_TW`）。
- **依赖基线**：
  - 防腐层 SDK：`shared/sdk/fu_sdk/`（`v1.3.0`，严格维持 35 个 `.gd` 脚本锁；`plugins/module_registry.gd` 对齐 `desktop_feature_catalog.gd` 的 46 个目录模块 + 别名，共 48 条记录）。
  - 宿主只读参考：`<FUS_REPO_DIR>`（`origin/main`）与可写开发库 `<FUS_DEV_DIR>`（`ansur-dev`）。
  - 实证测试包：D&D 5e `bgdia`（v9 NeDB `.zip` / v14 LevelDB 目录，31 场景 / 229 演员 / 618 棋子）与 PF2e `pf2e-ap204-stage-fright`（v13 Adventure `.7z`，31 场景 / 459 本地资产 / 75 张 `PSAI` WebP / 165 个含 HP 放置棋子）。

## 2. 宿主能力边界与双代际运行时探测

### 2.1 三项独立运行时探针（`src/fuvtt_mapper.gd`）

同一份 `v0.4.0` 归档包在 `map_to_world()` 运行时通过 `ResourceLoader.exists(...)` 独立探测宿主代际，零修改兼容三类宿主形态：

| 探针目标 | 检测路径 | 生效行为 |
| :--- | :--- | :--- |
| **L1 内核宿主** | `res://services/l1/GodotBridge/FusL1KernelHost.cs` | 命中且为非 PF2e（D&D）世界时，构建并写入 `world.modules.entries["fus.l1_kernel"]`（`schema_version = 2`）。 |
| **怪物图鉴组件** | 先查 `res://modules/legacy_monster_compendium/comp_legacy_monster_statblock.gd`，回退 `res://modules/monster_compendium/comp_monster_statblock.gd` | 仅对 D&D 含 HP 非 PC 单位挂载命中的组件脚本；若两路径均不存在（未来 L1-only 宿主），自动跳过旧组件写入。 |
| **角色卡模块** | 先查 `res://modules/legacy_dnd_character_sheet/feature_legacy_dnd_character_sheet.tscn`，回退 `res://modules/dnd_character_sheet/feature_dnd_character_sheet.tscn` | 仅对 D&D PC 写入命中的模块 ID（`legacy_dnd_character_sheet` 或 `dnd_character_sheet`）；若均不存在则跳过旧角色卡写入。 |

- **L1-only 形态告警守卫**：仅当实际写入了 `legacy_dnd_character_sheet` 或 `legacy_monster_statblock` 过渡数据时才发出 `[Obsolete]` 提示；在纯 L1 宿主（无旧模块）下不会误报 `[Obsolete]`。
- **PF2e 严格隔离**：当 `world_meta.system == "pf2e"` 时，跳过 `fus.l1_kernel`、角色卡模块与怪物图鉴组件，只输出通用棋子、装饰物件（`loot`）与 `auto_bridge = false` 的属性气泡（`comp_stat_bubble.gd`）。

### 2.2 宿主接口硬边界速查

| 宿主子系统 | 关键限制 | 本插件处理策略 |
| :--- | :--- | :--- |
| `ImportBridge` | `archive_image` 仅接受 `http://`/`https://`；`inspect()` 会对 `result.assets` 所有键执行远端大小探测并覆盖 `unique_images`；从目录选择 `world.json`/`module.json` 时活动名会被文件名覆盖。 | 本地/归档图片走 `SharedAssetStore.Publish`；`inspect_import()` 仅在 `download_remote_assets == true` 时把远端 URL 放入 `assets`；目录模式发出提示并在楼层/档案中保留真实标题。 |
| `WorldSnapshot` / `ObstacleShapes` | `z_index == 0`；`components[0..1]` 必须为 `[comp_visual, comp_permission]`；`entity_size >= 4x4`；`footprint_radius ∈ [0.5, 4096]`；`FobrWallKernel` 要求障碍物环 `>= 3` 顶点且 `\|Area\| >= 1e-12`；单模块 `<= 16 MiB`、模块总计 `<= 24 MiB`、`.world` 上限 `32 MiB`。 | 2 点 FVTT 墙体统一挤出为 4 顶点矩形；阶段 A 必须先提交几何再调用 `finish_geometry_preview()`；`world.modules` 写入前按 `16 / 24 / 30 MiB` 预算检测与分级裁剪。 |
| `EntityStateCodec` | 停放的可选模块组件需满足 `parked: true` 且不带 `"manual"` 标记；`comp_unit` 不用于 `entity_type == "map"`。 | 通过 `fu_sdk` 统一挂载 `comp_stat_bubble` / `comp_monster_statblock` 等组件；`loot` 映射为 `add_object_sprite`。 |
| `ImageHeader` / `SharedAssetStore` | 支持 `png` / `jpg` / `webp` / `bmp`（单边 `<= 32768`，总像素 `<= 134217728`）；不支持 `.gif` 与 `.svg`。 | 魔数预检 + `WorkerThreadPool` 并行校验；WebP 放行 `PSAI` 块；`.bmp`/`.svg` 转 `.png`；`.gif` 按 `skip_missing_assets` 降级跳过或报错中止。 |

## 3. 模块拆分与加载隔离约束

### 3.1 脚本隔离不变量

- 全部 **9** 个运行时脚本（`entry.gd` + 8 个 `src/*.gd`）均以 `extends RefCounted` 开头，不声明全局 `class_name`，不调用 `preload()`，不直接调用不安全裸 `JSON.parse_string()`。
- `src/*.gd` 之间不含顶层跨文件 `load()`；由 `entry.gd` 通过 `(get_script() as Script).resource_path.split("::")[0].get_base_dir()` 动态加载 `lib/fu_sdk/v1.gd`（开发态回退 `../../shared/sdk/fu_sdk/v1.gd`）及全部 `src/*.gd`，通过方法入参或 setter 注入依赖。
- 每次导入使用瞬态无状态实例，取消或失败时及时释放文件句柄并清理已发布临时资产。

### 3.2 模块职责与公共方法

| 文件路径 | 核心职责 | 主要公共方法 |
| :--- | :--- | :--- |
| `entry.gd` | 生命周期编排、8 键选项净化、取消检查、可读中文错误映射、Adventure `packs/` 探查、`FuSdk` 调度 | `inspect_import(path, options, host) -> Dictionary`<br>`prepare_import(path, options, host) -> Dictionary` |
| `src/fvtt_source.gd` | 纯 GDScript ZIP/DEFLATE 与多格式归档/目录统一抽象、depth 0/1 清单探测、垃圾条目过滤、`modules/<id>/` 剥离与 URL 解码 | `open(path)`、`extract_manifest_meta(world_json, manifest_kind)`、`has_file(rel)`、`read_bytes(rel)`、`read_text(rel)`、`list_files(prefix)`、`list_subdirs(prefix)`、`resolve_asset_ref(ref, world_id)`、`close()` |
| `src/fvtt_nedb.gd` | FVTT v9–v10 NeDB `.db` JSONL 读取、`$$deleted` 墓碑压缩与坏行容错 | `read_collection(source, collection_name, session)`、`parse_jsonl(raw_bytes)` |
| `src/snappy.gd` | 纯 GDScript Snappy 块解压（含逐字节重叠 RLE 拷贝与输出上限守卫） | `decompress(compressed, max_output_bytes)` |
| `src/fvtt_leveldb.gd` | FVTT v11–v14 LevelDB 读取（`CURRENT`、`MANIFEST-*`、`.ldb` SSTable、32 KiB `.log` WAL、`!sublevel!` 拆分） | `has_collection(source, collection_name)`、`read_collection(source, collection_name, snappy_impl, session)`、`parse_ldb_bytes(...)`、`parse_wal_bytes(...)` |
| `src/fvtt_normalizer.gd` | 系统感知规范化（`dnd5e` / `pf2e` / 通用）：场景、墙门光瓦片、棋子与 `delta`/`actorData` 覆写、演员与内嵌物品、目录与 `inspect_counts` | `normalize(world_json, collections, source, options, session)` |
| `src/fvtt_dnd_sheet_builder.gd` | 生成 D&D 角色卡（`card_schema` v2，35 KiB 预算裁剪）、怪物面板（精确 37 键）与属性气泡（精确 10 键） | `build_character_sheet_module_state(...)`、`build_monster_statblock(...)`、`build_stat_bubble_state(...)` |
| `src/fuvtt_assets.gd` | 魔数预检、WebP `PSAI` 放行、SVG 安全校验、`WorkerThreadPool` 并行预检、格式转码与 `SharedAssetStore.Publish` 双通道发布 | `prevalidate_local_refs(...)`、`resolve_sprite_ref(...)`、`publish_local_bytes(...)`、`cleanup_published()` |
| `src/fuvtt_mapper.gd` | 两阶段 `WorldBuilder` 映射、双代际探针、障碍物挤出、组件与模块写入、16/24/30 MiB 预算保护与四门控实体库注册 | `set_sheet_builder(sheet_builder)`、`map_to_world(...)`、`rollback_entity_library()` |

## 4. 选项净化与 `inspect_import()` 返回契约

### 4.1 选项键（`entry.gd:_sanitize_options()`）

- **UI 暴露的 6 项设置（`plugin.json`）**：`proxy`（string，默认 `""`）、`import_scenes`、`import_characters`、`import_monsters`、`include_hidden`、`skip_missing_assets`（均为 bool，默认 `true`）。
- **程序化高级选项（省略时默认 `true`）**：`register_entity_library`（控制是否写入全局 `entity-library`）、`download_remote_assets`（设为 `false` 时跳过远端图片探测与下载）。
- 所有布尔项均通过 `_coerce_bool()` 严格转换（拒绝 `NaN`/`null` 误判），`proxy` 通过 `_coerce_string()` 净化。

### 4.2 `inspect_import()` 返回结构

返回字典包含 `ok`、`name`、`sha256`、`source_bytes`、`decoded_bytes`、`unique_images`、`counts` 与 `assets`：

- `counts` 固定含 12 键：`records`、`images`、`selected_images`、`maps`、`characters`、`objects`、`text`、`drawings`、`walls`、`doors`、`hidden`、`unsupported`。
  - 当 `skip_missing_assets == true` 时，`.gif` 等不支持图片格式以警告降级跳过，**不计入** `counts.unsupported`，避免宿主导入确认弹窗锁死确认按钮；仅当 `skip_missing_assets == false` 时计入 `counts.unsupported`。
- `assets` 仅在 `download_remote_assets == true` 时收录 `http://` / `https://` 远端 URL；绝不写入本地相对路径或缺失系统引用，防止 `ProbeAssets` 误判为未知远端图。
