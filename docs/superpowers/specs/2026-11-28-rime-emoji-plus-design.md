# rime-emoji-plus 设计文档

- 日期：2026-11-28
- 状态：待评审
- 项目名：rime-emoji-plus（中文名「小狼毫 emoji 增强包」）
- schema_id：`luna_pinyin_emoji`（写入用户配置，发布后不可更改）

## 1. 背景

本机已在小狼毫（Weasel 0.16.3 / librime 1.11.2）上跑通三件事：

1. **emoji 候选**：`simplifier@emoji_suggestion` 配合自写 `lua/emoji_rank.lua`，只给首选的多字词附 emoji（`kafei` → 咖啡 ☕️，`hun` → 无 emoji）。
2. **英文混输**：本地 `easy_en` 词库 + `table_translator@english` + 自写 `lua/en_rank.lua`，英文候选落在第一页末位，不抢中文首选（`he` → 和…he，`hello` → hello 首选）。
3. **符号短语**：`custom_phrase.txt` 提供 α/℃/≈ 等（`alpha` → α）。

两个 Lua 过滤器已改为惰性流式实现并实测（每键从 156–459 ms 降到 3–10 ms），候选行为与原版逐行一致（40 条输入快照 0 差异）。

目标：把上述能力打包成 Windows 小狼毫用户可直接安装的项目，发布到 GitHub。**不包含任何专业词库**（`luna_pinyin.999`、`bio_med` 属于个人数据）。

## 2. 非目标

- macOS（鼠须管）/Linux（fcitx5-rime）支持
- 東風破（plum）集成
- 图形安装界面、自动更新、遥测
- 分发或修改用户已有的 `weasel.custom.yaml`、`user.yaml`、个人词库与个人 `custom_phrase.txt`

## 3. 决策记录

| 决策 | 结论 | 理由 |
|---|---|---|
| 交付形态 | 一键安装脚本 + GitHub Release zip | 对不懂 Rime 的用户友好 |
| 功能范围 | 全部模块，安装时勾选 | 用户选择 |
| 平台 | 仅 Windows 小狼毫 | 安装器依赖 PowerShell 与注册表 |
| 与现有配置的关系 | 独立新方案 `luna_pinyin_emoji` | 不碰用户现有配置，卸载干净 |
| 安装器交互 | 文本菜单（PowerShell） | 零依赖、代码量小 |
| 整体方案 | 单方案 + 模板拼装 | 继承上游、模块可组合、无 YAML 解析 |
| 许可证 | 代码 MIT；`data/` 内第三方数据 LGPL-3.0 | rime-emoji 与 rime-easy-en 实测均为 LGPL-3.0 |

## 4. 仓库结构

```
rime-emoji-plus/
├─ README.md                    中文为主：功能、截图、安装、卸载、FAQ、授权
├─ LICENSE                      MIT
├─ THIRD_PARTY_NOTICES.md       LGPL-3.0 署名、来源 URL、修改说明
├─ CHANGELOG.md
├─ installer/
│  ├─ install.bat               双击入口（-ExecutionPolicy Bypass 调 ps1）
│  ├─ install.ps1               文本菜单 → 生成 → 复制 → 部署 → 重启
│  ├─ uninstall.ps1             删除本项目文件、移除 schema_list 条目、部署、重启
│  └─ lib.ps1                   路径探测、备份、部署、重启、schema_list 编辑
├─ schema/
│  └─ luna_pinyin_emoji.schema.yaml    模板：全功能有效 YAML + 模块标记
├─ lua/
│  ├─ emoji_rank.lua           与当前线上版本一致
│  └─ en_rank.lua              与当前线上版本一致
├─ data/
│  ├─ easy_en.dict.yaml        3.8 MB，LGPL-3.0（派生自 rime-easy-en）
│  ├─ easy_en.schema.yaml      依赖占位（deploy 需要）
│  ├─ english_words.lua        1.7 MB，en_rank 闸门词表
│  ├─ symbols.dict.yaml        α/℃/≈ 等符号短语（Rime 字典格式）
│  ├─ symbols.schema.yaml      依赖方案（deploy 需要）
│  ├─ opencc/emoji.json
│  ├─ opencc/emoji_word.txt
│  ├─ opencc/emoji_category.txt
│  └─ licenses/{rime-emoji,rime-easy-en}.LICENSE
├─ tests/
│  └─ smoke.ps1                8 种模块组合的生成与部署自检
└─ pack.ps1                     打 Release zip
```

## 5. schema 模板与模块机制

### 5.1 模板骨架

模板是一份**全功能、可直接部署**的 YAML；安装器按勾选**删除未选模块的整块**（标记行含在内），不做 YAML 解析。

```yaml
__include: luna_pinyin_simp.schema:/

schema:
  schema_id: luna_pinyin_emoji
  name: 朙月拼音·Emoji
  version: "1.0.0"
  author:
    - rime-emoji-plus contributors
  description: |
    朙月拼音·简化字 + emoji 候选 + 英文混输 + 符号短语
  dependencies:
    - stroke
    # >>> module: english
    - easy_en
    # <<< module: english
    # >>> module: symbols
    - symbols
    # <<< module: symbols

switches:
  - { name: ascii_mode, reset: 0, states: [ 中文, 西文 ] }
  - { name: full_shape, states: [ 半角, 全角 ] }
  # >>> module: emoji
  - { name: emoji_suggestion, reset: 1, states: [ "🈚︎", "🈶️" ] }
  # <<< module: emoji
  - { name: zh_simp, reset: 1, states: [ 漢字, 汉字 ] }
  - { name: ascii_punct, states: [ 。，, ．， ] }

engine:
  filters:
    # >>> module: emoji
    - simplifier@emoji_suggestion
    # <<< module: emoji
    - simplifier
    # >>> module: emoji
    - lua_filter@*emoji_rank
    # <<< module: emoji
    # >>> module: english
    - lua_filter@*en_rank
    # <<< module: english
    - uniquifier
  translators:
    - punct_translator
    - table_translator@custom_phrase
    - reverse_lookup_translator
    - script_translator
    # >>> module: english
    - table_translator@english
    # <<< module: english
    # >>> module: symbols
    - table_translator@symbols
    # <<< module: symbols
```

### 5.2 关键约束

| 约束 | 说明 |
|---|---|
| `__include: luna_pinyin_simp.schema:/` | 继承上游字典、分词器、标点、`translator.dictionary=luna_pinyin`、`simplifier.option_name=zh_simp`；上游升级自动跟进 |
| `switches` 必须整段覆盖 | 覆盖后要抄全 simp 的四个开关（ascii_mode/full_shape/zh_simp/ascii_punct），少一个该开关就消失 |
| `schema.dependencies` 必须抄全 | 上游有 `stroke`（反查用），覆盖时漏掉会破坏 `` ` `` 反查 |
| `engine.filters` 整段覆盖 | 基础序列 = (emoji) `simplifier@emoji_suggestion` → `simplifier` → (emoji) `lua_filter@*emoji_rank` → (en_rank) → `uniquifier`；`uniquifier` 永远最后（它会对"菜单已准备的列表"去重，放前面会产生重复中文候选） |
| `engine.translators` 整段覆盖 | 基础四项 + 可选 english / symbols |
| `menu/page_size: 6` | 可选模块，默认不写；写入时用部署实测确认（v1.0.1 实测在 schema 内直接生效）。不选则沿用用户 `default.yaml` 的每页候选数 |

### 5.3 模块定义

| 模块 | 复制文件 | schema 内改动 | 外部依赖 |
|---|---|---|---|
| `emoji` | `lua/emoji_rank.lua`、`data/opencc/*`（3 个） | filters 增加 `simplifier@emoji_suggestion` + `lua_filter@*emoji_rank`；switches 增加 `emoji_suggestion`；追加 `emoji_suggestion:` 配置块 | 无（不依赖 english） |
| `english` | `lua/en_rank.lua`、`data/easy_en.dict.yaml`、`data/easy_en.schema.yaml`、`data/english_words.lua` | translators 增加 `table_translator@english`；dependencies 增加 `easy_en`；filters 增加 `lua_filter@*en_rank`；追加 `english:` 配置块 | 无（不依赖 emoji） |
| `symbols` | `data/symbols.dict.yaml`、`data/symbols.schema.yaml` | translators 增加 `table_translator@symbols`；dependencies 增加 `symbols`；追加 `symbols:` 配置块 | 无（`symbols.schema.yaml` 是随包部署的依赖方案：librime 只编译随已部署 schema 存在的词典） |
| `page_size` | 无 | 写入 `menu: page_size: 6`（可选模块，默认不安装） | 无 |

模块两两独立，共 2³=8 种组合（page_size 是独立布尔、默认关闭；测试时分别覆盖开/关）。

`symbols` 使用**新增独立翻译器**而不是覆盖 `custom_phrase` 的字典名，理由：`custom_phrase` 翻译器读的是用户自己的 `custom_phrase.txt`，覆盖字典会让用户已有个性短语失效。

## 6. 安装器

### 6.1 流程

1. **定位目录**
   - Weasel 安装目录：注册表 `HKCU\Software\Rime\Weasel` 的 `InstallDir`；失败则探测 `%ProgramFiles%\Rime\weasel-*`、`%ProgramFiles(x86)%\Rime\weasel-*`；再失败要求用户手动输入（校验目录内有 `rime.dll`）
   - 用户目录：`%APPDATA%\Rime`；不存在则询问是否由 Weasel 先初始化
2. **预检**：`rime.dll` 与共享数据目录 `data/` 存在；用户目录可写；磁盘剩余 > 20 MB
3. **备份**：将本次可能写入的每个文件（`schema/luna_pinyin_emoji.schema.yaml`、`lua/*.lua`、`data/*`、`opencc/*`、`default.custom.yaml`）若已存在则复制到 `Rime\backup-<yyyyMMdd-HHmmss>\`，并写 `backup-manifest.txt` 记录文件清单
4. **文本菜单**：
   ```
   请选择要安装的功能（逗号分隔，直接回车 = 安装 1-3）：
     1) emoji 候选（推荐）
     2) 英文单词混输（推荐）
     3) 符号短语 α/℃/≈（推荐）
     4) 每页 6 个候选（可选，不选则沿用你原有的每页候选数）
   ```
   非法输入重新询问；重复运行会按新选择重新生成（幂等）
5. **生成 schema**：从模板删除未选模块的标记块，写入 `Rime\luna_pinyin_emoji.schema.yaml`
6. **复制文件**：按模块清单复制；全部用覆盖写（备份已做）
7. **写安装清单**：`Rime\rime-emoji-plus.manifest` 记录本次写入的每个路径，以及该路径在安装前是否已存在（卸载时据此决定"删除"还是"从备份恢复"）
8. **编辑 `default.custom.yaml`**：在 `patch:` → `schema_list:` 末尾插入 `    - {schema: luna_pinyin_emoji}`；已存在则跳过；文件不存在则新建。文本编辑失败时不静默继续，打印手工修改指引
9. **部署（v1.0.1 重设计）**：`WeaselDeployer.exe /deploy` 在部分机器上对方案重建是静默空操作（2026-11-30 实测），改为：
   1. `stop_service.bat` 停止 `WeaselServer`（停不下来则报错中止，避免文件占用）
   2. PowerShell P/Invoke 调 `rime.dll`：`RimeSetup` → `RimeInitialize` → `RimeStartMaintenance(True)` → `RimeJoinMaintenanceThread` → `RimeFinalize`（RimeTraits 布局与 `data_size=sizeof-4` 同 `tools/check_schema.py`）
   3. 校验 `build/default.yaml` 的 `schema_list` 含 `luna_pinyin_emoji` 且 `build/luna_pinyin_emoji.schema.yaml` 存在；否则报错并提示删除 `build` 后重试
   4. `start_service.bat` 启动服务（无论校验成败都尝试启动）
   维护日志写入 `%TEMP%\rime-emoji-plus\`，新增行出现 glog 错误格式（`E\d{8}\s`）即失败
10. **收尾**：打印"按 F4 或 Ctrl+` 选择『朙月拼音·Emoji』"

### 6.2 失败处理

- 任一步失败：打印具体步骤与原因，提示"已备份到 <路径>，可手工恢复"，退出码非 0
- 不做：静默降级、自动重试、删除用户文件

### 6.3 卸载（`uninstall.ps1`）

1. 从 `default.custom.yaml` 移除 `luna_pinyin_emoji` 条目
2. 按 `rime-emoji-plus.manifest` 逐项处理：安装前不存在的文件直接删除；安装前已存在（即原本是用户/他项目的文件）的从最近一次 `backup-*` 恢复
3. 停服务 → `rime.dll` 完整维护重建 → 校验方案已从 `build/default.yaml` 与 `build/*` 移除 → 启服务
4. 保留 `backup-*` 目录，不删除用户任何数据

没有 manifest 时（手工复制的场景）：只删除本项目独有的文件名，并在删除前逐个列出让用户确认。

## 7. 测试

### 7.1 自动（`tests/smoke.ps1`）

1. 对 8 种模块组合调用生成逻辑，断言：
   - 输出中无残留 `# >>> module:` / `# <<< module:` 标记
   - `emoji` 未选时无 `emoji_suggestion`、`emoji_rank`；`english` 未选时无 `easy_en`、`english`、`en_rank`；`symbols` 未选时无 `symbols`
   - 所有组合中 `uniquifier` 都是 `filters` 最后一项
   - `dependencies` 恒含 `stroke`
2. 对"全选"、"默认（无 page_size）"与"仅 emoji"三种组合执行一次真实部署，断言部署日志无 ERROR、`build\luna_pinyin_emoji.schema.yaml` 生成成功、`build/default.yaml` 含新方案；默认组合断言每页 5 个候选
3. 用安装器自身的 PowerShell `Invoke-RimeMaintenance` 在临时目录实测一次维护部署，断言 `Assert-SchemaDeployed` 通过

### 7.2 手工验收清单（写入 README 与发布检查表）

| 输入 | 期望 |
|---|---|
| `kafei` | 咖啡 ☕️ 紧随首选 |
| `hun` | 无 emoji |
| `alpha` | α 首选（symbols 模块） |
| `hello` | hello 首选 |
| `he` | 和 为首选，`he` 在第一页末位（选 page_size 模块时第 6 位，默认每页 5 时第 5 位） |
| `zhegeyaowudeyaodaihenzhongyao` | 中文长句首选不变，每键 < 20 ms |
| 关闭 emoji 开关（F4）后 `kafei` | 无 emoji |

## 8. 授权

| 部分 | 许可证 | 说明 |
|---|---|---|
| `installer/`、`lua/` | MIT | 本项目原创 |
| `schema/luna_pinyin_emoji.schema.yaml` | LGPL-3.0 | 派生自 rime 的 `luna_pinyin.schema.yaml` / `luna_pinyin_simp.schema.yaml` |
| `data/opencc/*` | LGPL-3.0 | 来自 rime-emoji，未修改，保留原文与来源 |
| `data/easy_en.*`、`data/english_words.lua` | LGPL-3.0 | 派生自 rime-easy-en：仅保留 `word==code` 条目（20.6 万词），权重统一为 0；`english_words.lua` 为同集合的换行分隔串 |
| `data/symbols.dict.yaml` | MIT | 本项目原创 |

`THIRD_PARTY_NOTICES.md` 汇总来源 URL、许可证原文路径、修改说明。README 首页单列"授权"小节。

## 9. 发布流程

1. 本机：`winget install GitHub.cli`；配置仓库级 git 身份；`gh auth login`（走系统代理 127.0.0.1:7897）
2. `gh repo create rime-emoji-plus --public --source . --push`
3. `pack.ps1` 生成 `dist/rime-emoji-plus-v<version>.zip`（含 installer/schema/lua/data/README/LICENSE）
4. `git tag v<version>` + `gh release create v<version> dist/*.zip --notes-file CHANGELOG.md`
5. README 顶部放 Release 下载链接与三张截图（需实际打字截图/GIF）

以上第 1、2、4 步涉及安装软件与对外发布，执行前逐项与用户确认。

## 10. 风险与缓解

| 风险 | 影响 | 缓解 |
|---|---|---|
| `menu/page_size` 写在 schema 内不生效 | 候选数仍为默认 | v1.0.1 实测 schema 内直接生效；该模块默认不装，只有显式勾选才写入 |
| 用户改过上游 `luna_pinyin.schema.yaml` | 继承结果与预期不同 | README 注明"基于官方 luna_pinyin 方案"，FAQ 给出恢复建议 |
| Weasel 安装目录不在注册表/常见路径 | 安装失败 | 手动输入兜底 + 校验可执行文件 |
| `default.custom.yaml` 结构异常导致插入失败 | 方案不在选单 | 明确报错 + 打印手工修改步骤，不静默 |
| 系统缺彩色 emoji 字体 | emoji 显示为黑白/豆腐块 | FAQ：Win10+ 自带 Segoe UI Emoji；可装 Noto Color Emoji |
| LGPL 合规遗漏 | 授权风险 | 数据文件全部带 LICENSE 原文与来源，改动留痕 |

## 11. 验收标准

1. 干净的 Windows 10/11 + 小狼毫 0.16.x 上运行 `install.bat`，全模块安装后 F4 能看到「朙月拼音·Emoji」
2. 7.2 清单全部通过
3. 8 种模块组合的 smoke 测试全绿
4. 卸载后 `default.custom.yaml` 与安装前一致（除本项目条目），方案列表恢复原状
5. 安装全程不修改 `weasel.custom.yaml`、`user.yaml`、`custom_phrase.txt`、任何个人词库
