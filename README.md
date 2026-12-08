# `fvtt-world-importer` v0.4.0 — 详细实现方案与技术设计文档

> **目标运行时**：Fu VTT `fus.session-plugin.v1`（`host_api = 1`，`scope = "session"`，`Godot Engine v4.8.beta1.mono` + `.NET 10 CoreCLR`），通过运行时三探针双代适配同时兼容 Pre-L1（`v0.0.92`）、L1 双写（`ansur-dev`）及未来 L1-only 宿主。  
> **插件标识**：目录 `mods/fvtt-world-importer/`｜清单 ID `fvtt_world_importer`｜版本 `0.4.0`｜入口 `entry.gd`  
> **适用范围**：通用 Foundry VTT（FVTT v9–v14，NeDB 与 LevelDB）世界包（`world.json` + `data/`）与冒险模组（`module.json` + `packs/`）导入（支持 `.zip` / `.rar` / `.7z` / `.tar` / `.gz` / `.json` / `.db` 与已解压目录）：  
> - **`dnd5e`**：完整映射场景盒子与目录分类、墙体/门窗/光源、图钉传送与矢量标注、PC 角色卡（按宿主探测写入 `legacy_dnd_character_sheet` 或 `dnd_character_sheet`，以及 L1 宿主专属 `fus.l1_kernel`）、怪物图鉴面板（`comp_legacy_monster_statblock.gd` / `comp_monster_statblock.gd`）、Backpack 背包与实体库、`auto_bridge = true` 属性气泡（35 KiB 单卡预算压缩 + `dnd5e 4.x` `activities` / `delta`）。  
> - **`pf2e`**：完整映射场景盒子、墙体/门窗/光源（含距离墙转遮挡墙与暗门隐藏），并为所有含生命值的 `character` / `npc` / `familiar` / `hazard` 挂载独立属性气泡（`comp_stat_bubble.gd`，`auto_bridge = false`），`loot` 映射为非单位装饰物件（`add_object_sprite`），严禁写入 D&D 角色卡、怪物图鉴或 `fus.l1_kernel`。

---

## 1. 实证依据与 Fu VTT 现役能力边界矩阵

### 1.1 实证基线与只读来源索引

本文档全部 Fu VTT 宿主契约、存储约束与 SDK 行为均直接核实自以下基线（零臆造 API、零混用已废弃 `FUS-F2` 分支 `f2.feature_plugin.v1`）：

| 实证来源 | 版本 / 标识 | 核实内容 |
| :--- | :--- | :--- |
| 官方源码只读库 | `<FUS_REPO_DIR>`（`origin/codex/v065-unified-20261125`，`v0.0.65–v0.0.66`） | `SceneRepository`、`comp_scene_box.gd`、`ImportBridge`、`PluginPackageJob*.cs`、`SharedAssetStore.cs`、`EntityLibraryJob`/`EntityLibraryStore`、`WorldSnapshot`、`ObstacleShapes`、`FobrWallKernel`、`ImageHeader`、`CampaignImageFiles`、`grid_config.gd`、`simple_fog`、`dnd_character_sheet`/`card_schema.gd`（v2）、`monster_compendium`/`monster_schema.gd` + `comp_monster_statblock.gd`、`stat_bubbles`/`comp_stat_bubble.gd`、`desktop_feature_catalog.gd`（9+26）、`world_module_state.gd`、`entity_state_codec.gd` |
| Steam Playtest 客户端 | `<FUVTT_INSTALL_DIR>`（`v0.0.65–v0.0.66` 主线） | 内嵌 PCK 行为对齐、`fus.session-plugin.v1` 与三项可选角色/怪物/气泡模块一致性 |
| Monorepo 共享文档 | `shared/docs/{plugin-lifecycle,desktop-and-scene-api,macro-and-rules,playtest-notes}.md` | 生命周期校验、多场景常驻目录/ECS 组件图谱、障碍物烘焙、双线隔离约束 |
| Monorepo 防腐层 SDK | `shared/sdk/fu_sdk/v1.gd`（`SDK_VERSION = "1.3.0"`）、`adapters/host_v1_adapter.gd`、`plugins/module_registry.gd` | `ImportSession`、`WorldBuilder`、`Scene >> Floor >> Layer`、`attach_parked_component()`、`can_fit_module_state()`、35 个 `.gd` 脚本锁与 35 入录 / 38 总模块目录 |
| 本地工具链 | `shared/tools/fuvtt_devtools/{validator,packager,host_verifier}.py` | 静态门禁、ZIP 排除规则、`MockHostBridge` / `headless_probe.gd` 行为 |
| FVTT 实证样本 | `<FVTT_WORLD_DIR>`（v14.369 / `dnd5e 6.0.6` 迁移版）、`<FVTT_WORLD_ZIP>`（v9.269 / `dnd5e 1.6.3` 原版）与 `<FUVTT_PF2E_7Z>`（`pf2e-ap204-stage-fright` v13.344 Adventure） | `bgdia`：31 场景 / 229 演员 / 3857 墙体 / 131 光源 / 227 瓦片 / 618 棋子；`pf2e-ap204-stage-fright`：31 场景 / 459 本地资产全部解析 / 75 张 `PSAI` WebP / 165 个 HP 气泡 / 23 个 `loot` / 2 条去重后的 `curtain-call` 外部引用告警（`prepare_import`：ZIP 共 5 条告警 / 目录共 6 条告警） |

### 1.2 现役能力与硬边界对照矩阵

| 领域 | 现役支持能力（Verified Supported） | 明确边界 / 限制（Verified Boundaries） | 本插件应对策略 |
| :--- | :--- | :--- | :--- |
| **插件入口与运行时** | `fus.session-plugin.v1` 后台线程瞬态 `RefCounted`；`inspect_import(path, options, host)` 与 `prepare_import(path, options, host)` | 无 `FILE_MODE_OPEN_DIR` 目录选择器；无桌面运行时 UI、自定义宏、斜杠命令、第三方 `.pck` 或 `ISteamUGC` | 声明 `import_extensions: ["zip", "json"]`（用户选 `.zip` 或目录内 `world.json` / `module.json`）；纯离线生成 `.world` |
| **宿主会话桥接 (`ImportBridge`)** | `empty_world()`、`cancelled()`、`report()`、`warn()`、`begin_preview()`、`preview_entity()`、`finish_geometry_preview()`、`archive_image(url, proxy)`、`host.root`、`host.destination` | 1. `archive_image` 仅支持 `http://`/`https://`；<br>2. `ImportBridge.inspect()` / `run()` 无条件用文件名覆盖活动名（选择 `world.json` 或 `module.json` 时固定命名为 `"world"` 或 `"module"`）；<br>3. `ImportBridge.inspect()` 把 `result.assets` 全部键传给 `ProbeAssets` 并覆盖 `unique_images = result.assets.size()`；<br>4. `ImportBridge.run()` 硬编码 `metadata.module_choices = []` | 1. 本地/ZIP 图片直走 `SharedAssetStore.Publish`（或 `verify-host` 哈希回退）；<br>2. `inspect_import()` 在 `download_remote_assets == true` 时仅将 `http`/`https` 放进 `assets`（`false` 时 `assets = {}` 避免 `ProbeAssets` 卡顿），本地图只计入 `counts.images`；<br>3. `prepare_import()` 在目录模式发出非致命提醒并在 `world.modules` 与楼层名保留真实 `title`；<br>4. 发出精确定制提示，引导 GM 在战役设置开启实际写入的可选模块 |
| **防腐层 SDK (`FuSdk` / `WorldBuilder`)** | `create_session`、`create_world_builder`、`add_floor`、`set_active_floor`、`rename_floor`、`add_layer`、`begin_bounds_preview`、`finish_geometry_preview`、`add_map_tile`、`add_token`、`add_object_sprite`、`add_wall`/`door`/`window`/`glass_wall`/`air_cutout`、`add_text_note`/`pin`、`add_vector_drawing`、`attach_unit_marker`、`attach_simple_vision`/`light`、`attach_parked_component`、`can_fit_module_state`、`set_module_state`、`build_result` | 1. 原 `v1.1.0` 发现的 4 项缺口（`ALLOWED_ASSET_IMAGE_EXTENSIONS` 与 `ALLOWED_RES_IMAGE_EXTENSIONS` 分离、`build_inspect_ok` 补齐 `source_bytes`/`decoded_bytes`、`archive_remote_image` 对 `proxy` 做 `typeof(raw_proxy) == TYPE_STRING` 守卫、`WorldBuilder.rename_floor()`）**均已在 `fu_sdk v1.3.0` 中解决**（`host_v1_adapter.gd:67-68,441-442`、`v1.gd:460,995`）；<br>2. 新增 `WorldBuilder.attach_parked_component()`（`v1.gd:1722`）与 `can_fit_module_state()`（`v1.gd:2033`）；<br>3. `shared/sdk/fu_sdk/` 严格维持 **35 个 `.gd` 脚本锁**，`plugins/module_registry.gd` 已原地同步 **9 个核心 + 26 个可选 = 35 个正式目录模块**（含 `entity_box`、`avg`、`dnd_character_sheet`、`monster_compendium`、`stat_bubbles`）+ 3 个未入正式目录候选，合计 **38 条** | 依赖 `fu_sdk v1.3.0` 停放组件与预算检测原语；同时 `entry.gd` 仍保留防御性 `_sanitize_options()` 强转与结果字段补全双保险，并严守 35 脚本锁不新增 SDK 文件 |
| **图片校验与资产库 (`SharedAssetStore` / `ImageHeader`)** | `ImageHeader` 支持 `png`/`jpg`/`webp`/`bmp`（`MAX_SIDE = 32768`，`MAX_PIXELS = 134217728`）；`SharedAssetStore.Publish(dir, ref, bytes)` 返回 JSON 字符串，支持跨战役硬链接去重 | 1. 宿主与 Godot `Image` 均**不支持 `.gif`**；<br>2. `CampaignImageFiles` 与 `SharedAssetStore.Publish` 不接受 `.svg`；<br>3. 部分 Photoshop 导出的 WebP 含有 `PSAI` 元数据块（如 PF2e AP204 75 张图）；<br>4. `SharedAssetStore.Publish` 校验 `RootFor(dir)` 与 `SHA256(bytes)`；`MockHostBridge` 无 `destination`/`root` | 魔数 + `ImageHeader` 前置预检（杜绝 Godot `ERROR:` 日志）；`_inspect_webp_bytes()` 放行 `ICCP`/`EXIF`/`XMP `/`PSAI` 块；通过 `WorkerThreadPool` 执行 `prevalidate_local_refs()` 并行预校验；`.bmp`/`.svg` 转 `.png`；`.gif` 记警告降级（或 `skip_missing_assets=false` 中止） |
| **世界/图层/实体与几何烘焙** | `1..64` 独立场景、`1..512` 楼层、`1..256` 图层/层（`<= 4096` 总图层）、`MAX_ENTITIES = 10000`、`32 MiB` `.world` 上限、`world.modules`（`<= 128` 项、单项 `<= 16 MiB`、总计 `<= 24 MiB`）；`ObstacleShapes` 自动注入 `comp_obstacle.gd` 并用 `FobrWallKernel` 做布尔切割 | `z_index` 严格为 `0`；`components[0..1]` 严格为 `[comp_visual, comp_permission]`；`entity_size >= 4x4`；`footprint_radius ∈ [0.5, 4096]`；`comp_unit` / `comp_scene_box` 禁止用于 `entity_type == "map"`；`FobrWallKernel.AuthorReadPaths` 要求每环 `>= 3` 顶点且 `\|Area\| >= 1e-12` | 2 点 FVTT 墙体全部挤出为 4 顶点矩形（半宽 `half_w >= maxf(4.0, grid * 0.06)`），过滤 `< 0.5` px / `< 1e-3` 退化线段；先提交几何并 `finish_geometry_preview()`，再写底图、封面引用与棋子 |
| **角色卡、怪物面板与属性气泡能力边界** | 原生集成 `v0.0.65–v0.0.66` 三项玩法模块：<br>1. `dnd_character_sheet`（`world.modules.entries`，`card_schema` v2，上限 `64` 张，单卡同步预算 `<= 35 KiB`，32 位十六进制 `card_id` & `entity_uid`，仅 D&D）；<br>2. `monster_compendium`（`res://modules/monster_compendium/comp_monster_statblock.gd`，`parked: true` 且不设 `"manual"`，精确 37 键 `STATBLOCK_KEYS`，仅 D&D 且与 PC 角色卡绑定互斥）；<br>3. `stat_bubbles`（`res://modules/stat_bubbles/comp_stat_bubble.gd`，`parked: true` 且不设 `"manual"`，精确 10 键，`hp_cur` `0..99999`，`hp_max` `1..99999`，D&D `auto_bridge: true` / PF2e `auto_bridge: false`） | 1. 宿主 `EntityStateCodec` 要求若未在导入前开启可选模块，停放组件**必须**设 `parked: true` 且**不得**设 `"manual"`；<br>2. `comp_monster_statblock.gd` 排斥已绑定 PC 角色卡的单位（`Bridge.has_pc_sheet`）；<br>3. `dnd_character_sheet` 与 `comp_monster_statblock.gd` 均为 D&D 5e 专属数据结构，不可用于 `pf2e`；<br>4. `loot` 演员不是战斗单位，不应创建 `unit` 或气泡 | 按系统分支隔离：`dnd5e` 写入 `dnd_character_sheet` v2 + `comp_monster_statblock.gd` + `comp_stat_bubble.gd(auto_bridge=true)`；`pf2e` 仅对 `hp_max > 0` 的 `character`/`npc`/`hazard` 挂载 `comp_stat_bubble.gd(auto_bridge=false)`，零 D&D 泄漏；`loot` 映射为 `add_object_sprite`（`entity_type = "object"`）；同时保持 `fvtt_world_importer` 档案与四门控 `entity-library` 注册 |
| **可选内置模块启用约束** | `grid_alignment`、`simple_fog`、`dnd_character_sheet`、`monster_compendium`、`stat_bubbles` 均为现役内置可选模块 | `ImportBridge.run()` 硬编码 `metadata.module_choices = []`，导入后上述可选模块默认处于未勾选状态；`grid_alignment` 仍为全局单一方格网格 | 写入 `grid_alignment`、`simple_fog` 组件与角色卡/图鉴/气泡数据，并仅针对本次实际有数据的模块发出精确定制提示，提醒 GM 在战役设置中手动开启 |

---

## 2. 双输入源解析与 `plugin.json` 配置映射设计

### 2.1 `.zip` 归档与已解压目录（`world.json` / `module.json`）双输入解析规则

宿主 `plugin_import.gd:83` 仅校验扩展名是否在 `import_extensions: ["zip", "json"]` 内，因此在进入 `entry.gd` 时可能传入任意 `.zip` 或非清单 `.json` 文件（如 `gateway.json`）。`src/fvtt_source.gd` 统一抽象两类输入，且**不依赖 Godot `ZIPReader`**，而是使用纯 GDScript ZIP 中央目录与 DEFLATE 解码器（`_open_zip_archive`、`_inflate_raw_deflate`、`_crc32`）：

1. **输入源判定与快速拒绝**：
   - 若 `path.get_extension().to_lower() == "json"`：
     - 严格要求 `path.get_file().to_lower()` 为 `"world.json"` 或 `"module.json"`，否则 `fvtt_source.open()` 立即返回 `{ok: false, reason: "请选择 FVTT 清单文件 world.json 或 module.json（当前：%s）" % path.get_file()}`（由 `entry.gd` 包装为 `session.err_failed(...)`）。
     - 记录 `_manifest_kind`（`"world"` 或 `"module"`），并以 `path.get_base_dir()` 作为虚拟根路径（`source_kind = "dir"`）。
   - 若 `path.get_extension().to_lower() == "zip"`：
     - 通过纯 GDScript Central Directory 解析器打开压缩包，支持 Stored（`0`）与 raw DEFLATE（`8`），校验 CRC-32、ZIP64/分卷拒绝（`zip_zip64_unsupported` / `zip_multi_disk_unsupported`）、非 UTF-8 文件名回退解码（`_decode_zip_filename`）及膨胀比防护（`_MAX_DEFLATE_EXPANSION_RATIO = 1032`，防止 ZIP 炸弹）。
     - 过滤噪声条目：跳过目录条目（以 `/` 结尾）、路径任一段为 `__MACOSX`、basename 为 `.DS_Store` 或以 `._` 开头的 AppleDouble 元数据（`bgdia` 压缩包中含 2,805 条 `__MACOSX/` 与 `._*`）。
     - 建立两层索引表：`exact_entries`（规范化 `/` 路径映射）与 `lower_to_exact`（全小写路径 → 原始 ZIP 条目路径映射），处理大小写差异。
     - **清单根目录探测（优先级严格排序，仅允许深度 0 或深度 1）**：
       - 按 **`depth0_world > depth1_world > depth0_module > depth1_module`** 顺序探测；
       - 同一优先层级出现 `> 1` 个候选时立即拒绝并报歧义错误；均未命中时返回 `"归档内未在根目录或一级子目录找到 world.json 或 module.json"`。
2. **清单强校验与元信息提取（`extract_manifest_meta()` / `_parse_and_validate_manifest()`）**：
   - 读取清单字节并剥离 UTF-8 BOM（`0xEF 0xBB 0xBF`），调用 `JSON.parse_string()`；验证结果为 `Dictionary` 且至少具备 `id` 或 `name`（非空字符串）以及 FVTT 清单特征键之一。
   - **系统与版本字段提取**：依次读取 `relationships.systems`、`systems`（旧版数组）、`packs[].system` 与顶层 `system`；`core_version` 依次检查 `coreVersion` → `compatibility.verified` → `compatibility.minimum` → `compatibleCoreVersion`，**仅当 `manifest_kind != "module"` 时回退顶层 `"version"`**（防止把模组自身版本号如 `"13.0.0"` 误判为 FVTT 核心版本）。
3. **相对路径、模组前缀剥离与 URL 解码解析（`resolve_asset_ref()`）**：
   - 对非 `http://`/`https://` 引用先剥离可选前导 `/` 并执行 **percent-decode**（如 `Side%20View%20of%20the%20Scab.webp` → `Side View of the Scab.webp`）。
   - 优先尝试剥离 `worlds/<world_id>/` 与 `worlds/<root_name>/`；当 `_manifest_kind != "world"`（即 Adventure `module.json`）时，额外支持**不区分大小写剥离 `modules/<package_id>/` 与 `modules/<root_name>/`**（例如将 `modules/pf2e-ap204-stage-fright/assets/...` 精确解析为包内 `assets/...`，使 `pf2e-ap204-stage-fright` 全部 `459/459` 本地资产零警告命中）。
   - `http://` / `https://`：识别为远端图片引用（`kind = "remote"`）。
   - 若所有本地候选路径均未命中，且前缀属于 `assets/`、`systems/`、`icons/` 或未剥离的外部 `modules/`（如 `modules/pf2e-ap204-206-curtain-call/...`），标记为 `kind = "system"`（`exists = false`，缺失系统/外部模组引用）。

### 2.2 `plugin.json` 配置映射与变体安全强转

**`plugin.json` 暴露给宿主设置界面的 6 项 UI 设置**：

| 设置 `id` | 类型 | 默认值 | 语义与映射影响 |
| :--- | :--- | :--- | :--- |
| `proxy` | `"string"` | `""` | 仅用于 `session.archive_remote_image(url, _proxy)` |
| `import_scenes` | `"bool"` | `true` | 控制是否创建场景楼层、底图、瓦片、墙体门窗、光源与全局网格 |
| `import_characters` | `"bool"` | `true` | 控制是否导入 `type == "character"` 演员（含场景内对应棋子与 D&D 角色卡） |
| `import_monsters` | `"bool"` | `true` | 控制是否导入 `type == "npc"` / `hazard` 演员（排除 `loot`，含怪物图鉴面板、属性气泡与无主/游离棋子） |
| `include_hidden` | `"bool"` | `true` | 控制是否导入 FVTT `hidden: true` 的瓦片、棋子、隐藏墙体/秘密门（`door == 2`）；若为 `false`，跳过这些隐藏对象并在 `inspect` 计入 `hidden` |
| `skip_missing_assets` | `"bool"` | `true` | `true` 时缺失本地文件、外部/系统引用（`assets/srd5e/...`、`modules/pf2e-ap204-206-curtain-call/...`）、离线远端 URL、不支持格式（`.gif`）均记 `session.add_warning()` 并降级为 `sprite_path = ""`；`false` 时直接中止返回 `err_failed` |

**`entry.gd:_sanitize_options()` 实际解析的 8 个选项键（含 2 个高级程序化选项）**：

| 额外选项 `id` | 类型 | 省略时默认值 | 用途说明 |
| :--- | :--- | :--- | :--- |
| `register_entity_library` | `"bool"` | `true` | 当 `plugin.json` 未暴露该开关时默认视为 `true`；允许自动化测试或上游调用方传入 `false` 禁用全局 `entity-library` 注册 |
| `download_remote_assets` | `"bool"` | `true` | 当 `plugin.json` 未暴露该开关时默认视为 `true`；设为 `false` 时跳过远端 `http`/`https` 下载与 `inspect_import.assets` 探测 |

**安全强转约束**：`entry.gd` 在 `inspect_import()` 与 `prepare_import()` 入口处先调用 `_sanitize_options(options)` 构造净化后的 `clean_options`（`proxy` 经 `_coerce_string(val, "").strip_edges()`，其余 7 个布尔键经 `_coerce_bool(val, true)`——显式处理 `TYPE_BOOL`/`TYPE_INT`/`TYPE_FLOAT`/`TYPE_STRING` `"true"/"1"/"yes"/"on"` vs `"false"/"0"/"no"/"off"`，拒绝 `NaN`/`null` 误判），再传给 `sdk.create_session(host, clean_options)`。

### 2.3 `inspect_import(path, options, host)` 精确返回契约

对照 `import_bridge.gd:119-151` 与 `import_confirmation.gd:62`：

```gdscript
{
	"ok": true,
	"name": world_title_or_basename, # 实机 ImportBridge 会用 filename 覆盖；verify-host 可读到真实 world.title
	"sha256": FileAccess.get_sha256(path),
	"source_bytes": int,             # 源文件字节数（ZIP 或清单 JSON）
	"decoded_bytes": int,            # 逻辑世界数据总量估计（ZIP 为已扫描条目解压后字节和；目录为清单 + 集合 + 本地引用图片字节和）
	"unique_images": int,            # 唯一图片引用总去重数（等于 counts.images；实机 ImportBridge.inspect() 会再被 assets.size() 覆盖）
	"counts": {
		"records": int,              # 有效 FVTT 集合文档总数（scenes + actors + folders + 场景子文档）
		"images": int,               # 检测到的全部唯一图片引用数（本地 + 远端 + 缺失/不支持）
		"selected_images": int,      # 按当前 import_* / include_hidden 开关实际将被处理的可导入图片数
		"maps": int,                 # 导入场景数（filtered_scenes.size()，受 import_scenes 控制）
		"characters": int,           # 选中 character 演员数（selected_char_count，受 import_characters 控制）
		"objects": int,              # 选中 npc/hazard 演员 + 游离棋子 + 瓦片 + 光源总数（不含 loot；分别受 import_monsters / import_scenes 控制）
		"text": int,                 # 文本注释数（当前为 0 或文本图钉计数）
		"drawings": int,             # 矢量绘图数（当前为 0）
		"walls": int,                # 普通墙体（door == 0）数
		"doors": int,                # 门与秘密门（door in [1, 2]）数
		"hidden": int,               # 被标记 hidden / secret 的条目数
		"unsupported": int,          # 明确不支持的格式（如 .gif）或结构损坏计数
	},
	"assets": {
		# 铁律：仅当 download_remote_assets == true 时放入 http:// 或 https:// URL（值 = 估计字节或 1）；
		# 当 download_remote_assets == false 时必须返回空字典 {}，防止 ImportBridge.inspect() 调用 ProbeAssets 在离线 URL 上卡顿（counts.images 仍统计检测到的全部引用）。
		# 绝不放入本地路径或缺失 system 路径，否则 PluginPackageJob.ProbeAssets 会把本地图错误统计为 unknown_images。
	},
}
```

---

## 3. FVTT v9–v14 世界包与 Adventure 模组数据结构规范（含 `bgdia` 与 `pf2e-ap204` 实证）

### 3.1 数据库探测优先级、`packs/` Adventure 提取与混合版本兼容性

在 `<FVTT_WORLD_DIR>`（`v14.369` 升级版）中，`data/` **同时存在** 15 个 LevelDB 子目录与 15 个遗留 `.db` 文件，且 actors 内部 **206/229 已迁移至 `dnd5e 6.0.6`，仍有 23/229 保留 v9 子字段形态**；而在 `<FUVTT_PF2E_7Z>`（`module.json` Adventure 模组）中，**不存在 `data/` 目录**，全部场景、演员与目录数据都封装在 `packs/<pack>/` 下的 `!adventures!<aid>` LevelDB/NeDB 文档内。因此解析器遵循以下规则：

1. **常规世界集合读取（`data/<coll>`）**：
   - 若 `fvtt_leveldb.has_collection(source, coll)` 为 `true`（即 `data/<coll>/` 下存在 `CURRENT`、`MANIFEST-*` 或 `*.ldb` / `*.log`），优先使用 **LevelDB** 读取；仅当 `coreVersion < 11` 且 LevelDB 目录无有效数据或不存在时，回退读取 **NeDB** `data/<coll>.db`。
   - 传给 `fvtt_leveldb` / `fvtt_nedb` 的路径若包含 `"/"`（如 `packs/adventures`、`packs/stage-fright.db`），直接按该相对路径读取；否则解析至 `data/<coll>`。
2. **Adventure 模组 `packs/` 回退与合并提取（`entry.gd:_read_all_collections()`）**：
   - 当 `data/scenes` 与 `data/actors` 均不存在时：
     - 若清单显式声明了 `packs` 数组且为空（`packs: []`），**严格尊重清单声明不做隐式目录扫描**，直接返回 `missing_required_collections`；
     - 否则优先筛选 `packs` 中 `type`（不区分大小写）为 `"Adventure"` 的条目路径（若未声明 `packs` 键，则依次探测 `packs/adventures`、`packs/adventures.db` 及 `packs/*` 候选）；
     - 分别从 LevelDB（`sublevels["adventures"]` + 普通 `docs`）或 NeDB `.db` 读取 Adventure 文档，展开其嵌入数组 `scenes`、`actors`、`folders`（同时兼容多 Adventure 包的跨包合并与 `_id` 去重）。
   - 遇到损坏的压缩包、SSTable、Snappy 或目录 I/O 硬错误（`_is_hard_collection_error`）时立即向上传播 `err_failed`，不静默吞错。
3. **逐字段防御性规范化**：`fvtt_normalizer.gd` 不按 `coreVersion` 做硬分支，而是对每个文档、每个字段按「新版本结构 → 旧版本结构 → 安全默认值」顺序回退。

### 3.2 纯 GDScript LevelDB 解析规范（`src/fvtt_leveldb.gd`）

经对 `bgdia/data/{scenes,actors,folders,settings,...}/` 及 `pf2e-ap204-stage-fright/packs/adventures/` 全部 SSTable 与 Manifest 的逐字节解码核对：

1. **`CURRENT` 与 `MANIFEST-*` 活性文件解析**：
   - 读取 `<coll_prefix>/CURRENT`（去掉末尾 `\r\n`），得到活动清单文件名（如 `MANIFEST-000009`）。
   - `MANIFEST-*` 按 **32 KiB WAL 物理分块**重组记录，每条记录为 `VersionEdit`（Tag 为 LEB128 `varint32`：`1` `kComparator`、`2` `kLogNumber`、`3` `kNextFileNumber`、`4` `kLastSequence`、`5` `kCompactPointer`、`6` `kDeletedFile`、`7` `kNewFile`、`9` `kPrevLogNumber`）。
   - **降级策略**：若 `CURRENT` 或 `MANIFEST-*` 缺失/截断，回退按文件名排序扫描目录下所有 `*.ldb` 与 `*.log`。
2. **`.ldb` SSTable 二进制布局**：
   - **48 字节 Footer**（位于末尾 `buf[len - 48 : len]`）：`metaindex_handle`、`index_handle`、零填充至第 `40` 字节、末 8 字节小端 `uint64` Magic **`0xdb4775248b80fb57`**。
   - **Block 物理封装**（`index_handle` 与 Data Block 通用）：
     - `raw = buf[offset : offset + size]`；
     - `ctype = buf[offset + size]`：`0` = 未压缩，`1` = Snappy 压缩（`fvtt_leveldb.gd` 在运行时直接读取压缩类型并解压，跳过 CRC32C 校验以保证大表加载吞吐，同时保持越界与块格式严格校验）。
   - **Block 内部前缀压缩与 Restart Array**：读取末尾 `num_restarts`，重建 `key = prev_key.slice(0, shared) + key_delta`；Data Block 的 `InternalKey` 拆分 `user_key = key[:-8]`、`value_type = tag & 0xFF`（`0 = Deletion`、`1 = Value`）、`sequence = tag >> 8`。
3. **Snappy 块解压规范（`src/snappy.gd`）**：
   - 读取 `uncompressed_length: varint32`（默认上限 `64 MiB`），解析 Literal（`l6 < 60` 与 `60..63` 扩展字节）及 `1/2/4B` 偏移拷贝；
   - **强制逐字节循环重叠拷贝（RLE）**（`bgdia` 实测 645 处 `offset < length` 重叠自拷贝），校验 `out_pos == uncompressed_length`。
4. **`.log` WAL 32 KiB 分帧与 `WriteBatch`**：
   - 按 `32768` 字节对齐读取物理块（7 字节头 + `Full/First/Middle/Last` 分片重组），解析 `WriteBatch` 序列号与增删操作，尾部截断时安全终止并记录警告。
5. **去重、墓碑与 FVTT `classic-level` 键名空间**：
   - 按 `user_key` 聚合保留 `sequence` 最大者（`value_type == 0` 墓碑删除）；支持 `!scenes!<sid>`、`!scenes.levels!...`、`!scenes.walls!...`、`!scenes.lights!...`、`!scenes.tiles!...`、`!scenes.tokens!...`、`!scenes.tokens.delta!...`、`!actors!<aid>`、`!actors.items!...`、`!folders!<fid>` 与 `!adventures!<aid>`。

### 3.3 NeDB JSONL 解析规范（`src/fvtt_nedb.gd`）

- 读取 `data/<coll>.db` 或显式相对路径 `.db`（UTF-8，剥离首部 BOM），按 `\n` 逐行解析 JSON 对象。
- 处理 `{"$$deleted": true, "_id": "<id>"}` 墓碑行（兼容整数/浮点/布尔 `$$deleted` 变体）、同 `_id` 覆盖更新、`$indexCreated` 指令行及坏行容错计数（`parse_errors += 1` + 警告）。

### 3.4 `scenes`、`actors` 与 `tokens` 规范化细则（`src/fvtt_normalizer.gd`）

#### A. `scenes` 坐标与字段语义
- **背景与前景**：按序探测 `!scenes.levels!<sid>.<initialLevel>`（或首个 level）的 `background.src` / `foreground.src` → `scene.background.src` / `scene.foreground` → v9 `scene.img` / `scene.foreground`；全部路径做 percent-decode。
- **网格解析**：兼容 v12–v14 `scene.grid` 字典与 v9–v11 扁平字段。`grid_type`: `0 = Gridless`, `1 = Square`, `2..5 = Hex`。
- **Padding 与 `shiftX`/`shiftY`**：
  $$\text{pad}_w = \begin{cases} \lceil (W \cdot \text{padding}) / G \rceil \cdot G, & \text{padding} > 0 \land G > 0 \\ \text{round}(W \cdot \text{padding}), & \text{otherwise} \end{cases}$$
  $$\text{scene\_x} = \text{pad}_w + \text{shiftX}, \quad \text{scene\_y} = \text{pad}_h + \text{shiftY}$$
- **画布坐标系子元素**（严禁裁剪位于 padding 留白区的光源）：
  - `walls`：`c = [x0, y0, x1, y1]`、`door`（`0` 墙 / `1` 门 / `2` 秘密门）、`ds`（`0` 关 / `1` 开 / `2` 锁）、`move` / `sight` / `light` / `sense`（`0` 不阻挡、PF2e 距离受限如 `30`、常规 `20`）。
  - `lights`：优先读 `light.config.{bright, dim, angle}`，回退 v9 顶层字段；`angle <= 0 || angle >= 360` 归一为 `360.0°`；`radius_world = (maxf(bright, dim) / maxf(0.01, grid_distance)) * 64.0`。
  - `tiles`：`(x, y)` 左上角，尺寸 `(width, height)`，旋转 `rotation`（度 → 弧度），堆叠序 `sort` / `z`。
  - `tokens`：
    - 优先读取 v14 `token.sight` 视觉与 v9 `token.vision`；悬空 `actorId` 保留放置并标记 `actor_missing = true` 记警告；
    - **`_resolve_token_vitals()`**：对非链接棋子（`not tok_link`），按序合并内联 `token.delta`（仅非空时）、LevelDB `!scenes.tokens.delta!<sid>.<tid>` 与 v9 `token.actorData` 中的 HP/AC 覆写（覆盖 `hp_value`、`hp_max`、`hp_temp`、`ac`、`has_hp`）；若所属演员为 `"loot"` 则强制短路 `has_hp = false`；默认兜底 AC 在 `pf2e` 下为 `0`，其余系统为 `10`。

#### B. 系统感知的 `actors` 与内嵌物品规范化
- **演员类型分类（`actor_type`）**：显式归一为 `"character"`、`"npc"`、`"hazard"`、`"loot"`：
  - `"loot"` 强制清零 HP/AC 并设 `has_hp = false`（在 `inspect_counts["objects"]` 及 `import_monsters` 过滤统计中均排除 `"loot"`）；
  - `has_hp = (actor_type != "loot") and (hp_max > 0)`（负 HP 钳位至 `0`）。
- **完整内嵌物品与扩展字段保留（`_normalize_actor_items()`）**：
  - 不再在计算完 AC 后丢弃物品——每个规范化演员完整保留 `items`（含 `dnd5e 4.x` `activities` 与 `damage.base` 回退）、`skills`、`currency`、`traits`、`details_ext`、`spell_slots`（含 `pact`）、`hp_formula`、`hp_temp` 与 `has_hp`，供下游 `fvtt_dnd_sheet_builder.gd` 生成 D&D 角色卡与怪物图鉴面板。
- **系统分支 AC 计算（`_compute_actor_ac(sys, items, dex_mod, system_id)`）**：
  - **`system_id == "pf2e"`**：直接读取 `attributes.ac.override` / `attributes.ac.value`（无效或 `null` 时返回 `0`，避免假想 D&D 10 点基础 AC）；
  - **`dnd5e` 等其他系统**：完整保留原有 5 步精确 AC 算法（`ac.override` → `ac.calc`/`ac.calcs` 门控 `ac.flat` → 已装备 `equipment` 护甲 + `dex_cap` + 盾牌 → `custom` `formula`/`formulas` 纯整数表达式求值，100% 通过 `bgdia` 229 名演员校验）。
- **PF2e 专有字段解析**：
  - 属性：优先读 `abilities.<k>.value`，缺失时支持由 PF2e `abilities.<k>.mod` 反推 `10 + mod * 2`；
  - 等级：`details.level.value`；
  - 速度：`attributes.speed.value` 与 `otherSpeeds`；
  - 感官：`system.perception.{mod, senses}`（`darkvision`、`lowLightVision`、`scent` 等）。
- **其他特例**：支持 `cr` 分数字符串（`"1/2"`/`"1/4"`/`"1/8"`）、Infernal War Machines（`actor_type = "npc"`, `sub_type = "vehicle"`）、超过 64 位整数字符串守卫（`_parse_int64_str` 拒绝溢出 `int64` 的巨型字符串以免 GDScript `int()` 报错）。

---

## 4. 模块拆分与类/方法契约（`entry.gd` + 8 个 `src/*.gd`）

### 4.1 全局加载与隔离约束
- 全部 **9** 个插件脚本（`entry.gd` + 8 个 `src/*.gd`）均声明 `extends RefCounted`，**禁止 `class_name`**（防止 `host_verifier.py` 遍历 `res://pkg` 全部 `.gd` 时产生全局符号冲突），**禁止 `preload()`**。
- `src/*.gd` 之间**不持有顶层跨文件 `load()`**；统一由 `entry.gd` 通过 `(get_script() as Script).resource_path.split("::")[0].get_base_dir()` 运行时相对 `load("src/<name>.gd")` 并通过方法入参或 setter 依赖注入（如 `mapper.set_sheet_builder(sheet_builder)`）。
- 每次导入都是无状态瞬态实例，绝不跨导入保存可变成员状态。

### 4.2 模块职责与公共方法签名表

| 文件路径 | 核心职责 | 精确公共方法签名与返回契约 |
| :--- | :--- | :--- |
| `entry.gd` | 生命周期调度、8 键选项安全强转、取消点检查、目录模式告警、Adventure `packs/` 探查、`FuSdk` 协调、返回字段补全 | `inspect_import(path: String, options: Dictionary, host: RefCounted) -> Dictionary`（§2.3 契约）；<br>`prepare_import(path: String, options: Dictionary, host: RefCounted) -> Dictionary`（`{ok: true, world, counts: {entities, assets, source_records, merged_walls}}` 或 `{ok: false, reason}`） |
| `src/fvtt_source.gd` | 纯 GDScript ZIP Central Directory + raw DEFLATE 解析器与解压目录（`world.json` / `module.json`）统一抽象；深度 0/1 优先级探测；苹果垃圾文件过滤；`modules/<id>/` 前缀剥离与 URL 解码 | `open(path: String) -> Dictionary`（`{ok: true, source_kind: "zip"\|"dir", manifest_kind: "world"\|"module", root_name, world_json_bytes, world_json, source_bytes, decoded_bytes, file_count, warnings}` 或 `{ok: false, reason}`）；<br>`extract_manifest_meta(world_json: Dictionary, manifest_kind: String) -> Dictionary`；<br>`has_file(rel_path: String) -> bool`；`read_bytes(rel_path: String) -> PackedByteArray`；`read_text(rel_path: String) -> String`；<br>`list_files(prefix: String = "") -> PackedStringArray`；`list_subdirs(prefix: String = "") -> PackedStringArray`；<br>`resolve_asset_ref(ref: String, world_id: String = "") -> Dictionary`（`{kind: "local"\|"remote"\|"system"\|"empty", rel_path, url, exists, unsafe, ext}`）；<br>`get_source_kind() -> String`；`get_manifest_kind() -> String`；`close() -> void` |
| `src/fvtt_nedb.gd` | FVTT v9–v10 NeDB `.db`（含 `packs/*.db`）追加 JSONL 解析、`$$deleted` 墓碑压缩、BOM 剥离与坏行容错 | `read_collection(source: RefCounted, collection_name: String, session: RefCounted = null) -> Dictionary`（`{ok: true, docs: Array[Dictionary], raw_lines: int, deleted_count: int, parse_errors: int, warnings: Array[String]}`）；<br>`parse_jsonl(raw_bytes: PackedByteArray) -> Dictionary` |
| `src/snappy.gd` | 纯 GDScript Snappy 块解压（`varint32`、`l6=0..63`、`1/2/4B` 偏移、强制逐字节重叠拷贝 RLE） | `decompress(compressed: PackedByteArray, max_output_bytes: int = 67108864) -> Dictionary`（`{ok: true, data: PackedByteArray}` 或 `{ok: false, reason: String}`） |
| `src/fvtt_leveldb.gd` | FVTT v11–v14 LevelDB（`data/<coll>/` 与 `packs/<pack>/`）解析（`CURRENT`、`MANIFEST-*`、`.ldb` 48B Footer/Block/重启点/前缀压缩、`.log` 32KiB WAL/`WriteBatch`、`!sublevel!` 拆分与 `seq`/`vt` 合并） | `has_collection(source: RefCounted, collection_name: String) -> bool`；<br>`read_collection(source: RefCounted, collection_name: String, snappy_impl: RefCounted, session: RefCounted = null) -> Dictionary`（`{ok: true, docs: Array[Dictionary], sublevels: Dictionary, parse_errors: int, warnings: Array[String]}`）；<br>`parse_ldb_bytes(bytes: PackedByteArray, snappy_impl: RefCounted) -> Dictionary`；`parse_wal_bytes(bytes: PackedByteArray) -> Dictionary` |
| `src/fvtt_normalizer.gd` | 系统感知规范化（`dnd5e` / `pf2e` / 通用）：Scenes、Walls/Lights/Tiles、Tokens + `delta`/`actorData` 覆写、Actors（`character`/`npc`/`hazard`/`loot` + 完整 `items`）、Folders 与 `inspect_counts` | `normalize(world_json: Dictionary, collections: Dictionary, source: RefCounted, options: Dictionary, session: RefCounted = null) -> Dictionary`（`{ok: true, model: {world_meta, scenes, actors, assets, warnings, inspect_counts, remote_assets, source_records}}` 或 `{ok: false, reason}`；详见 §4.3） |
| `src/fvtt_dnd_sheet_builder.gd` | 构建 FUS `v0.0.65–v0.0.66` 原生数据结构：`dnd_character_sheet`（`card_schema` v2，35 KiB 分级裁剪）、`comp_monster_statblock.gd`（37 键）、`comp_stat_bubble.gd`（10 键） | 实例方法：`build_character_sheet_module_state(actors: Array, actor_keys: Array[String], actor_token_uid_map: Dictionary, actor_sprite_map: Dictionary, world_id: String, session: RefCounted) -> Dictionary`；<br>`build_monster_statblock(actor: Dictionary, token: Dictionary = {}, _sprite_ref: String = "", _world_id: String = "") -> Dictionary`；<br>`build_stat_bubble_state(hp_cur: int, hp_max: int, hp_temp: int, ac: int, auto_bridge: bool, locked: bool, show_ac: bool = true) -> Dictionary` |
| `src/fuvtt_assets.gd` | 魔数 + `ImageHeader` 预检（零 Godot `ERROR:` 日志）；WebP `PSAI` 块放行；`WorkerThreadPool` `prevalidate_local_refs()` 并行预处理；`.bmp`/`.svg` → `.png`；`.gif` 跳过降级；`SharedAssetStore.Publish` 与回退清理 | `prevalidate_local_refs(logical_refs: Array, assets_map: Dictionary, source: RefCounted, session: RefCounted) -> void`；<br>`resolve_sprite_ref(logical_ref: String, asset_entry: Dictionary, source: RefCounted, host: RefCounted, session: RefCounted, options: Dictionary) -> Dictionary`（`{ok: true, sprite_path: String, status: "local_published"\|"remote_archived"\|"skipped"\|"unsupported"}` 或 `{ok: false, reason}`）；<br>`publish_local_bytes(bytes: PackedByteArray, ext_hint: String, host: RefCounted, session: RefCounted) -> Dictionary`；`cleanup_published() -> void` |
| `src/fuvtt_mapper.gd` | 两阶段 `WorldBuilder` 映射：多场景、障碍物挤出、`finish_geometry_preview()`、单位棋子与 `loot` 装饰物件、停放组件（`comp_monster_statblock` / `comp_stat_bubble`）、`world.modules`（`grid_alignment` / `dnd_character_sheet` / `fvtt_world_importer`，16/24/30 MiB 预算）、4 门控 `entity-library` 注册 | `set_sheet_builder(sheet_builder: RefCounted) -> void`；<br>`map_to_world(model: Dictionary, builder: RefCounted, assets_helper: RefCounted, source: RefCounted, host: RefCounted, session: RefCounted, options: Dictionary) -> Dictionary`（`{ok: true, source_records: int, merged_walls: int, registered_library_count: int}` 或 `{ok: false, reason}`） |

### 4.3 规范化中间模型契约（`fvtt_normalizer.gd` → `fuvtt_mapper.gd`）

- `world_meta`: `{id: String, title: String, core_version: String, system: String, system_version: String, source_kind: "zip" | "dir", manifest_kind: "world" | "module", background_ref: String}`
- `scenes`: `Array[Dictionary]`，每项包含 `{id, name, width, height, padding, shift_x, shift_y, scene_x, scene_y, grid_size, grid_type, grid_distance, grid_units, background_ref, foreground_ref, hidden, active, tiles, walls, lights, tokens}`
- `actors`: `Array[Dictionary]`，每项包含 `{id, name, actor_type ("character"|"npc"|"hazard"|"loot"), sub_type, folder_name, img_ref, token_img_ref, token_width, token_height, token_scale, disposition, actor_link, ac, hp_value, hp_max, hp_temp, hp_formula, has_hp, cr_or_level, abilities, skills, currency, traits, details_ext, spell_slots, items, speed, senses, biography, raw_summary}`
- `tokens`（嵌套于 `scenes[i].tokens`）：每项包含 `{id, name, actor_id, actor_type, actor_missing, img_ref, x, y, width, height, scale, rotation, hidden, disposition, actor_link, sight_enabled, sight_range, sight_angle, hp_value, hp_max, hp_temp, ac, has_hp}`
- `assets`: `Dictionary`，映射逻辑引用 `logical_ref -> {kind: "local"|"remote"|"system"|"empty", source_kind: "zip"|"dir"|"remote", resolved_path_or_url: String, external_or_missing: bool, ext: String, unsafe: bool, unsupported_ext: bool}`
- `warnings`: `Array[String]`

---

## 5. 完整 FVTT -> Fu VTT 映射规则与资产管线

### 5.1 两阶段导入执行顺序（强不变量）

为避免宿主导入界面卡顿并严格遵循 `ObstacleShapes.prepare_import()` 与 `ImportBridge` 预览协议，`entry.gd` 与 `fuvtt_mapper.gd` 按以下两阶段顺序执行：

1. **阶段 A（世界骨架 + 几何构建 + 预览闭合）**：
   - 计算全局/主场景 `world_source_units_per_cell`（首个方格场景 `grid_type == 1` 的 `grid_size`，无方格时默认 **`150.0`**，对应 `entry.gd:817` `sdk.create_world_builder(null, 150.0)`）；调用 `builder.setup(session, world_source_units_per_cell)`。
   - 调用 `builder.begin_bounds_preview(total_items, total_source_bounds)`。
   - **多场景（`Scene >> Floor >> Layer`）与 Floor 0（`"1F"`）复用铁律（`fu_sdk v1.3.0`）**：
     - 严禁业务层绕过 `fu_sdk` 直接篡改 `world.catalog.floors[0]` 或裸写 `entries["scene_box"]`；由 `fu_sdk` 统一维护 `SceneRepository` 持久化结构；
     - 若存在 `>= 1` 个待导入场景：Scene 0 通过 `builder.configure_entry_scene(sc0_name, fl0_name)` 复用 `floors[0]`；第 `1..63` 个场景调用 `builder.add_scene(...)`；第 `64..511` 个场景记警告后调用 `builder.add_floor_to_scene(...)` 归入入口场景；超过 `512` 截断；
     - 显式同步活动场景、活动楼层与封面引用（`set_active_floor` / `set_scene_cover_asset` / `set_entry_scene` / `set_active_scene`）；若无场景则保留单个 `"1F"` 楼层。
   - 仅写入本阶段几何障碍物（墙/门/窗），全部提交后立即调用 **`builder.finish_geometry_preview()`**。
2. **阶段 B（并行预校验 + 资产发布 + 实体/组件写入 + 模块预算 + 素材库同步）**：
   - 调用 `assets_helper.prevalidate_local_refs()` 通过 `WorkerThreadPool` 批量预检全部唯一本地图片引用；
   - 按场景循环写入 `map` 图层底图与瓦片、`entity` 图层 `loot` 装饰物件（`add_object_sprite`）、`unit` 棋子（`add_token` + `comp_unit` + 视野光照 + 停放的 `comp_monster_statblock` / `comp_stat_bubble`）及环境光源锚点；返回前重置活动楼层至 Floor 0；
   - 按预算顺序写入 `world.modules`（`grid_alignment`、`dnd_character_sheet`、`fvtt_world_importer`）；
   - 执行 4 门控 `entity-library` 注册（跳过 `loot`）；
   - `entry.gd` 最终调用 `builder.build_result(res.source_records, res.merged_walls)`。

### 5.2 场景（`scenes`）→ 楼层、图层、地图与障碍物映射

| FVTT 源要素 | Fu VTT 目标映射 | 精确转换与不变量约束 |
| :--- | :--- | :--- |
| **Scene** | 独立 Fu VTT Scene（`<= 64`，`world.modules.entries["scene_box"]`）+ Floor（`id = 0..511`）+ 默认 `map`/`entity`/`obstacle` 3 层 | 最多 `64` 个独立场景；第 `65..512` 个场景记告警后作为附加楼层归入入口场景；总楼层最多 `512` 层，总图层 `<= 4096`（每层 `<= 256`）。`name` 清洗为 `1..96` 字符。**多网格统一缩放因子**：`if scene.grid_type == 0 or scene_grid <= 0.0: scene_scale = 1.0`；`else: scene_scale = world_source_units_per_cell / scene_grid` |
| **Scene Background** | `builder.add_map_tile(...)`（`map` 图层，`entity_type = "object"`, `selectable = false`） | 无论原图实际像素，目标显示尺寸强制拉伸至 `Vector2(scene.width, scene.height) * scene_scale`，中心点 `Vector2(scene_x + width * 0.5, scene_y + height * 0.5) * scene_scale` |
| **Scene Tiles** | `builder.add_map_tile(...)`（按 `z`/`sort` 排序写入 `map` 图层） | 中心点 `Vector2(tile.x + tile.width * 0.5, tile.y + tile.height * 0.5) * scene_scale`，尺寸 `Vector2(tile.width, tile.height) * scene_scale`，`rotation_rad = deg_to_rad(tile.rotation)`，受 `include_hidden` 控制 |
| **Scene Walls** | `add_wall` / `add_door` / `add_window`（`obstacle` 图层） | 1. 过滤 `door == 0 && move <= 0 && sight <= 0 && light <= 0` 的纯虚灵墙体（记为跳过而非阻挡）；<br>2. 过滤 `< 0.5` px / `< 1e-3` 退化线段并记警告，其余按 `half_w = maxf(4.0, scene_grid * 0.06 * scene_scale)` 挤出 4 顶点闭环矩形；<br>3. 分类映射：`door == 1 \|\| door == 2` → `add_door(..., is_open = (ds == 1))`；`door == 0 && sight == 0 && move > 0` → `add_window`；其余阻挡墙（包括 PF2e 距离受限墙 `sight = 30, light = 30, door = 0`）→ `add_wall` |
| **Scene Lights** | `add_object_sprite`（透明锚点，`selectable = false`）+ `attach_simple_light` | 不裁剪 padding 区光源；锚点 `show_fallback = false`、`fallback_color = Color(1, 1, 1, 0)`；`radius_world = (maxf(bright, dim) / maxf(0.01, grid_distance)) * 64.0`；`view_angle = 360.0`（当 `angle <= 0 \|\| angle >= 360`）；`enabled = not light.hidden` |
| **Grid (`grid_alignment`)** | `world.modules.entries["grid_alignment"]`（`version = 1`） | 严格 8 键配置：`schema: "fus.grid_alignment.config"`, `version: 1`, `cell_size: clampf(64.0, 8.0, 4096.0)`, `offset: [0.0, 0.0]`, `color: [0.5, 0.55, 0.65, 0.7]`, `line_width: 1.0`, `snap_enabled: (grid_type == 1)`, `snap_strength: 0.1` |

### 5.3 角色卡、怪物图鉴、属性气泡与资产归档（`BoardToken` + `world.modules` + `entity-library`）

1. **场景放置棋子（`BoardToken`）与 `loot` 装饰物件**：
   - **`loot` 演员 / 棋子**：在场景中通过 `builder.add_object_sprite(...)` 放置为 `entity_type = "object"`（`selectable_in_select_mode = false`），**不挂载** `comp_unit.gd`、`comp_monster_statblock.gd` 或 `comp_stat_bubble.gd`，并在 `fvtt_world_importer` 档案、全局素材库及无场景孤立棋子放置中跳过。
   - **战斗单位（`character` / `npc` / `hazard`）**：使用 `builder.add_token(...)`（`entity_type = "unit"`、`z_index == 0`、`components[0..1] = [comp_visual.gd, comp_permission.gd]`）并调用 `builder.attach_unit_marker(eid)` 挂载 `comp_unit.gd`。
   - **视觉与足迹**：支持 `token.sight` / `token.vision` / `senses.darkvision` 换算 `radius_world = (range_units / maxf(0.01, grid_distance)) * 64.0`；`footprint_radius = clampf(minf(size_world.x, size_world.y) * 0.5, 0.5, 4096.0)`。
   - **权限映射**：`character`（或 `actor_link == true` / `disposition == 1`）设 `all_players_can_operate = true`；其余默认 `all_players_can_operate = false, gm_can_operate = true`。
   - **未放置演员与纯角色世界**：优先归档至 `world.modules` 与 `entity-library`；若 `scenes.is_empty()`（或 `import_scenes == false`），将符合条件的演员网格排布到 `"1F"` `entity` 图层（仍为 D&D 怪物与各系统有 HP 单位挂载对应停放组件）。
2. **`dnd_character_sheet`（`card_schema` v2，仅 D&D）**：
   - 仅当 `is_dnd`（`system in ["dnd5e", "dnd5e_legacy", "5e"]`）且 `import_characters == true` 时构建写入 `world.modules.entries["dnd_character_sheet"]`（外层 `version = 1`，内层 `schema_version = 1`，`cards` / `primary_by_owner = {}` / `shared_guesses = {}`）。
   - **容量与 ID 约束**：最多 **`64` 张**角色卡（优先保留已在场景放置的 PC）；`card_id` 与 `entity_uid`（绑定位居活动场景优先的 `BoardToken.id`，未放置为空串 `""`）均为 32 位小写十六进制；`owner = "host"`、`access = true`、`visibility = "owners"`；包含精确 18 项中文标准技能（`_STANDARD_SKILLS`）与纯字符串键（`Values.is_data()` 合规）。
   - **分级字节压缩与预算**：单卡强制执行 **`<= 35 KiB`（`35 * 1024`）多人同步预算**（依次裁剪特征/物品详情、精简条目与法术描述，兜底远小于 256 KiB 硬上限）；写入世界前再校验 `var_to_bytes(sheet_state) <= 6 MiB` 且 `builder.can_fit_module_state("dnd_character_sheet", 1, sheet_state, 30 MiB)`，超限时从尾部裁剪多余卡片或告警省略。
3. **`monster_compendium`（`comp_monster_statblock.gd`，仅 D&D）**：
   - 仅当 `is_dnd` 且单位非 `character`/非 `loot`、演员存在（`not actor_missing`）且 `hp_max > 0` 时，通过 `builder.attach_parked_component(tok_eid, "res://modules/monster_compendium/comp_monster_statblock.gd", sb_state, false)` 挂载（`parked: true`，**绝不设 `"manual"`**）。
   - **互斥约束**：绝不挂载于已绑定 `dnd_character_sheet` PC 卡的单位（`assert_pc_statblock_mutual_exclusion`），绝不在 `pf2e` 世界生成。
   - **精确 37 键契约（`STATBLOCK_KEYS`）**：`schema_version: 1`、`ac`/`hp_cur`/`hp_max`/`hp_temp`/6 项 `abilities` 严格为 `TYPE_INT`（`1 <= hp_max <= 99999`）、`cr_num` 为 `TYPE_FLOAT`、`hp_locked: true`、`statblock_locked: true`、`traits`/`actions`/`bonus_actions`/`reactions`/`legendary_actions` 各上限 `<= 32` 条。
4. **`stat_bubbles`（`comp_stat_bubble.gd`，D&D 与 PF2e 通用 HP 载体）**：
   - 对所有 `tok_has_hp`（即非 `loot` 且 `hp_max > 0`）的 `unit` 棋子，通过 `builder.attach_parked_component(tok_eid, "res://modules/stat_bubbles/comp_stat_bubble.gd", bb_state, false)` 挂载（`parked: true`，**绝不设 `"manual"`**）。
   - **精确 10 键状态**：`schema_version: 1`、`hp_cur`（`0..99999`，保留如 PF2e `Honor Guard` 临时过量生命 `205/185`）、`hp_max`（`1..99999`）、`shield`（`0..9999`，取自 `hp_temp`）、`ac`（`0..99`）、`show_shield: true`、`show_ac: (tok_ac > 0)`、`auto_bridge`（**D&D 为 `true`，PF2e 为 `false`**）、`anchor_pos: "top"`、`locked: true`。
   - **模块开启引导提示**：当导入了任意角色卡、怪物面板或属性气泡时，自动拼接实际写入的模块中文名（`「D&D 角色卡」`、`「怪物图鉴」`、`「属性气泡」`）发出单条提醒，指导用户在战役设置开启对应模块。
5. **结构化档案归档（`fvtt_world_importer`）与 `16 / 24 / 30 MiB` 体积守卫**：
   - 写入 `world.modules.entries["fvtt_world_importer"]`（`version = 1`），保留真实 `title`、`core_version`、`system`、`manifest_kind` 与非 `loot` 演员摘要（`biography` 剥离 HTML 截断 `<= 2048` 字符）。
   - 严格遵守 `world.modules` 体积预算：**单项 `<= 16 MiB`、总模块 `<= 24 MiB`、整份 `.world` 载荷目标 `<= 30 MiB`**（低于 32 MiB 硬上限 2 MiB 安全余量）；超限时按级裁剪 `biography` → `raw_summary` → 省略可选 `fvtt_world_importer` 档案并告警。
6. **全局素材库四重安全门控注册（`entity-library`）**：
   - 必须同时满足 `register_entity_library == true`、`ResourceLoader.exists("res://services/storage/SharedAssetStore.cs")`、`host.root`/`host.destination` 均为合法会话目录且未取消；
   - 按 `OpenLibrary` → `ReadLibraryRecords`（返回 `Dictionary`）→ 确定性 32 位 hex `folder_id` → `AdoptLibraryAsset`/`ShareLibraryAsset` → 以 `kind = "unit"` 写入（规避 `preset` 在可选模块关闭时的 `preset_component_unavailable`）并链式传递 `.revision`。

### 5.4 图片资产验证、格式转换与发布管线（`src/fuvtt_assets.gd`）

1. **前置无报错检验与多线程预校验**：
   - 先检查 `bytes.is_empty()` 与 `bytes.size() <= 512 * 1024 * 1024`。
   - **先检测二进制魔数**，再检测 `<svg` 文本：
     - PNG (`89 50 4E 47 0D 0A 1A 0A`)、JPG (`FF D8 FF`)、WEBP (`RIFF....WEBP`)、BMP (`42 4D`)、GIF (`47 49 46 38`)；
     - `_inspect_webp_bytes()` 除核心图像块外，明确放行 `ICCP`、`EXIF`、`XMP ` 与 **`PSAI`**（Adobe Photoshop 元数据块）；
     - `_inspect_svg_bytes()` 在体积 `<= 2 MiB` 且剥离 BOM 后，先验证**不含 `NUL`（`0x00`）字节且 `_is_valid_utf8(clean_bytes) == true`**，确认安全后才调用 **`clean_bytes.get_string_from_utf8()`** 解析 `<svg` 与 `XMLParser`（彻底杜绝 `Unicode parsing error`），同时拦截 `<!ENTITY`/`<!DOCTYPE`；
     - **显式拒绝 GIF（`47 49 46 38`）与未知字节**：绝不把未经检验的字节交给 `Image.load_*_from_buffer()`。
   - 有效图片校验尺寸 `1 <= w, h <= 32768` 且 `w * h <= 134217728`。
   - **并行预校验（`prevalidate_local_refs()`）**：阶段 B 开始前，收集全部去重后的本地图片引用，按字节降序排序并以最多 `512` 项 / `128 MiB` 分批，通过 `WorkerThreadPool.add_group_task(...)` 并行执行头部与格式预处理并缓存至 `_prep_cache`。
2. **格式规范化与双通道发布**：
   - `.png`/`.jpg`/`.jpeg`/`.webp` 保留原生编码；`.bmp` 与 `.svg` 统一栅格化并 `save_png_to_buffer()` 转为 **`.png`**；`.gif` 按 `skip_missing_assets` 降级跳过或报错中止。
   - 按内容 `sha256` 去重后，本地/ZIP 图片通过 `SharedAssetStore.Publish` 写入 `destination/assets/`（取消或失败时调用 `cleanup_published()` 主动清理）；`verify-host`/单元测试回退计算 `asset://<sha256>.<ext>`；远端 URL 在 `download_remote_assets == true` 时走 `session.archive_remote_image(url, _proxy)`。

---

## 6. 异常与边界处理矩阵及自动化验证体系

### 6.1 异常与边界处理矩阵（18 项全覆盖）

| # | 异常 / 边界场景 | 检测位置 | 处理策略与期望结果 |
| :--- | :--- | :--- | :--- |
| 1 | 损坏、ZIP64、分卷或膨胀比超限（`> 1032x`）的 `.zip` 文件 | `fvtt_source.open()` | 纯 GDScript Central Directory 与 DEFLATE 解析器安全关闭句柄，返回明确错误 `{ok: false, reason}`（含 ZIP64/分卷/CRC32/膨胀比错误码），由 `entry.gd` 包装为 `session.err_failed(...)` |
| 2 | 用户选中非 `world.json`/`module.json` 的 `.json`（如 `gateway.json`） | `fvtt_source.open()` | 立即返回 `{ok: false, reason: "请选择 FVTT 清单文件 world.json 或 module.json（当前：%s）" % path.get_file()}`，由 `entry.gd` 包装为 `session.err_failed(...)` |
| 3 | 缺失、深度 `> 1`、多候选或结构非法的 `world.json` / `module.json` | `fvtt_source.open()` | 剥离 UTF-8 BOM；按 `depth0_world > depth1_world > depth0_module > depth1_module` 唯一匹配，拒绝多候选与缺关键字段 JSON；`module.json` 不把 `"version"` 误读为 `core_version` |
| 4 | 无 `data/` 的 Adventure 模组或显式 `packs: []` | `entry.gd:_read_all_collections()` | 自动从 `packs/` 读取 `type == "Adventure"` 的 `!adventures!*`（LevelDB 或 NeDB）合并去重；显式 `packs: []` 拒绝回退扫描并返回 `missing_required_collections` |
| 5 | 空文件或损坏的 `.db` / `.ldb` / `.log` | `fvtt_nedb` / `fvtt_leveldb` | 必需集合均缺失/不可读 → `err_failed`；NeDB 单坏行跳过+警告；WAL 尾部截断安全终止+警告；SSTable 魔数/Footer/Snappy 越界与硬错误安全拒绝 |
| 6 | 悬空 `token.actorId`（如 `bgdia` 目录 5 枚、ZIP 2 枚） | `fvtt_normalizer.normalize()` | 保留棋子放置，回退至 token 自身字段与内联覆写，标记 `actor_missing = true` 并 `add_warning`；D&D 下不为其生成无效怪物图鉴面板 |
| 7 | `< 3` 顶点墙体、虚灵墙体与 PF2e 距离受限墙体 | `fuvtt_mapper.map_to_world()` | 纯虚灵墙（`door==0 && move<=0 && sight<=0 && light<=0`）跳过；`< 0.5` px 退化线段跳过并告警；PF2e `sight=30, light=30` 正常映射为 `add_wall` 并挤出为 4 顶点闭环矩形 |
| 8 | `> 64` 独立场景或 `> 512` 楼层 / `> 10000` 实体超限 | `fuvtt_mapper.map_to_world()` | 场景 `65..512` 记警告后作为附加楼层归入入口场景；楼层在 `512` 截断、实体在 `10000` 截断并发出告警 |
| 9 | `dnd5e` `ac.calcs` 残留 `ac.flat` 与 `pf2e` 无甲 AC | `fvtt_normalizer.normalize()` | `pf2e` 仅读取 `ac.override`/`ac.value`（缺失归 `0`，`show_ac = false`）；`dnd5e` 按 5 步精确算法计算，绝不破坏 `bgdia` 229 名演员 AC |
| 10 | 不支持格式（`.gif`）、`PSAI` WebP 与 `<svg` 二进制防护 | `fuvtt_assets.gd` | WebP 放行 `PSAI`/`ICCP`/`EXIF`/`XMP `；`<svg` 先做 `NUL` + `_is_valid_utf8()` 校验再解码 UTF-8；`.bmp`/`.svg` 转 `.png`；`.gif` 降级跳过或报错中止 |
| 11 | `modules/<id>/` 本地路径 vs 外部模组/系统/离线远端引用 | `fvtt_source` + `fuvtt_assets` | Adventure 模式剥离 `modules/<package_id>/` 与 `modules/<root_name>/` 使本地包资产 100% 命中；外部 `modules/`、`assets/srd5e/` 及离线 URL 按 `skip_missing_assets` 降级告警或中止 |
| 12 | 用户中途取消（`session.is_cancelled()`） | `entry.gd` 与各循环边界 | 在开包前、集合间、并行预校验、几何预览与资产发布循环检查；释放句柄、调用 `cleanup_published()` 清理自发布资产并返回 `session.err_cancelled()` |
| 13 | `dnd_character_sheet` 64 卡上限与 35 KiB 同步预算裁剪 | `fvtt_dnd_sheet_builder.gd` | 超过 64 名 PC 时优先保留已放置棋子；单卡超出 `35 * 1024` 字节时分级裁剪详情/物品/法术文本；总模块超出 `6 MiB` 或世界 `30 MiB` 预算时尾端裁剪或省略 |
| 14 | 世界与模块 `16 / 24 / 30 MiB` 体积上限 | `fuvtt_mapper.map_to_world()` | 归档截断 `biography <= 2048`；依次裁剪 `biography` → `raw_summary` → 省略可选 `fvtt_world_importer` 档案并告警 |
| 15 | 超过 `int64` 的数字字符串与异常类型输入 | `entry.gd` / `fvtt_normalizer` | `_parse_int64_str` 严格校验 64 位有符号整数边界；`_sanitize_options` 防御 `null`/`NaN`/非法类型；`hp_cur`/`hp_max` 分别钳位至 `0..99999` / `1..99999` |
| 16 | PF2e 临时过量生命（如 `Honor Guard` `205/185`）、`loot` 与 `0`-HP 危害 | `fvtt_normalizer` + `fuvtt_mapper` | `comp_stat_bubble` 保留 `hp_cur = 205, hp_max = 185`（宿主 `accepts_state()` 合法）；`loot` 转 `add_object_sprite` 无气泡；`0`-HP 危害（如 `Thunderclap Rune`）跳过气泡；严禁发出 D&D 角色卡或怪物图鉴 |
| 17 | 目录导入（`world.json` / `module.json`）触发宿主活动名覆写 | `entry.gd` / `fuvtt_mapper.gd` | `source_kind == "dir"` 时发出 `"已从解压目录 <manifest> 导入..."` 信息告警（`zip` 模式不发此告警），并在 `world.modules` 与楼层保留真实 `title` |
| 18 | `entity-library` 测试隔离与 `.revision` 并发冲突 | `fuvtt_mapper.gd` | 四重硬门控隔离测试环境；跳过 `loot`；`ReadLibraryRecords` 按 `Dictionary` 解析并传 `expected_bytes` 链式更新 `.revision` |

### 6.2 自动化验证体系与执行命令

> **目录落位铁律**：全部测试脚本与夹具放置于 `shared/tools/tests/`，临时验证产物与样本放置于 `build/fvtt-world-importer/` 或 `.cache/test_tmp/`（用完清理），**严禁**在 `mods/fvtt-world-importer/` 下创建测试文件或夹具。  
> **沙箱分流铁律**：`validate` / `build` 与纯 Python 单元测试在沙箱内执行；凡启动 `<GODOT_BIN>` 的无头单元测试、`verify-host` 与 E2E 运行器在 Windows 终端沙箱内**必须**设置 `BypassSandbox: true`。

1. **静态门禁、打包构建与无头宿主验证（`shared/tools/fuvtt_cli.py`）**：
   ```powershell
   python shared/tools/fuvtt_cli.py validate fvtt-world-importer
   python shared/tools/fuvtt_cli.py build fvtt-world-importer
   python shared/tools/fuvtt_cli.py verify-host fvtt-world-importer --fus-repo auto
   python shared/tools/fuvtt_cli.py verify-host fvtt-world-importer --fus-repo auto --sample <FVTT_WORLD_ZIP>
   ```
2. **核心单元与契约测试套件（`shared/tools/tests/`）**：
   - `python shared/tools/tests/test_devtools.py -v` — 工具链、包校验器、ZIP 打包与 `verify-host` 门禁测试；
   - `python shared/tools/tests/test_fu_sdk_logging_and_core.py -v` — `fu_sdk v1.3.0` 日志、35 脚本锁、`module_registry.gd`（9+26=35 目录 / 38 总量）及核心构建器测试；
   - `python shared/tools/tests/test_fvtt_parser.py -v` — Snappy、NeDB、LevelDB、纯 GDScript ZIP/DEFLATE、`world.json` 与 `fvtt_normalizer`（含 `bgdia` 229 演员 AC 一致性）测试；
   - `python shared/tools/tests/test_fuvtt_mapper.py -v` — 两阶段 `WorldBuilder` 映射、障碍物挤出、`PSAI`/SVG/BMP/GIF 资产管线与预算守卫测试；
   - `python shared/tools/tests/test_fvtt_r1_sync.py -v` — FUS `v0.0.65–v0.0.66` `dnd_character_sheet` v2（64 卡 / 35 KiB 预算 / `entity_uid` 绑定）、`comp_monster_statblock.gd`（37 键 + PC 互斥）与 `comp_stat_bubble.gd`（10 键 + `auto_bridge`）测试；
   - `python shared/tools/tests/test_fvtt_pf2e.py -v` — PF2e `module.json` + `packs/` Adventure 提取、`modules/<id>/` 前缀剥离、`character`/`npc`/`hazard`/`loot` 规范化、D&D 隔离与 AC 非回归测试。
3. **全量黑盒 4 层 E2E 回归套件（`shared/tools/tests/`）**：
   - **D&D 基础与边界 E2E（105 用例）**：
     ```powershell
     # 需配置 FUVTT_BGDIA_ZIP=<FVTT_WORLD_ZIP> 与 FUVTT_BGDIA_DIR=<FVTT_WORLD_DIR>
     python shared/tools/tests/test_e2e_fvtt_world_importer.py -v
     ```
   - **R1/R2/R3 严格模式全量 E2E（103 用例：Tier 0–4）**：
     ```powershell
     # 严格门禁：FUVTT_E2E_REQUIRE_GODOT=1、FUVTT_E2E_REQUIRE_FIXTURES=1
     # 可选指定 FUVTT_PF2E_7Z=<FUVTT_PF2E_7Z> 与 FUVTT_BGDIA_ZIP=<FVTT_WORLD_ZIP>
     python shared/tools/tests/test_e2e_fvtt_r1_r2.py -v
     ```
     覆盖合成 v9/v13/v14 境界值（`>64` PC 截断、`>35 KiB` 压缩、`token.delta` / `actorData` 覆写、`28/28` 两两特性组合），以及真实世界负载：**PF2e AP204（`<FUVTT_PF2E_7Z>` 解压 `module.json` 与重打包 `.zip` 一致性：31 场景、459/459 本地资产、`115` 放置引用的资产与 `>=136` 归档/实体合并贴图、165 个 `auto_bridge=false` 气泡、16 个 `Desert Giant` `4x205 + 12x185`、0 个 `loot`/`Thunderclap Rune` 气泡）** 与 **D&D `bgdia`（`<FVTT_WORLD_ZIP>`：31 楼层、>=618 单位、>=123 门、4 处稀疏 `actorData` HP 覆写与全量怪物图鉴面板回归）**。
