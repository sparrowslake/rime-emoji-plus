# rime-emoji-plus

给 Windows 小狼毫（Weasel）原生方案的轻量一键增强包：**emoji 候选**、**英文单词混输**、**31 组常用符号短语**（可选每页 6 个候选）。

采用 Rime 原生的 `__include` + `__patch` 增量继承机制，安装为独立的「xxx·Emoji」方案（默认「朙月拼音·Emoji」`luna_pinyin_emoji`），不修改现有的方案、词库或 `custom_phrase.txt`，不覆盖原有默认方案列表，随时可一键卸载还原。

> **定位说明**：如果你希望获得大而全的词库和丰富的扩展功能，建议直接使用 [雾凇拼音（rime-ice）](https://github.com/iDvel/rime-ice)。本项目面向想留在原生小狼毫、不想折腾 plum 命令行、只希望轻量加上 emoji / 英文混输 / 常用符号的用户。

## 功能

| 输入 | 效果 |
|---|---|
| `kafei` | 咖啡 ☕️ 紧随首选；`hun` 这类单字词不会乱加 emoji |
| `hello` | `hello` 直接作为首选；`he` 打中文时 `he` 排在候选页末尾，不抢中文首选 |
| `alpha` / `neq` / `checkmark` | α / ≠ / ✓ 首选（共 31 组常用符号编码，见下） |
| 长句 | 首选中文长句；流式 Lua 过滤，预热后单键响应 < 20 ms |
<img width="200" height="290" alt="图片" src="https://github.com/user-attachments/assets/73d95959-9bcb-44de-a105-42f46b34ce44" />
<img width="197" height="287" alt="图片" src="https://github.com/user-attachments/assets/782b490d-481d-410f-af71-7973304d94b3" />
<img width="201" height="290" alt="图片" src="https://github.com/user-attachments/assets/c73ce619-74fe-4447-8f43-ea9e4594f04a" />

- **emoji 不乱冒**：仅在首选为多字词时显示，且只过滤 `emoji_suggestion` 产生的影子候选，不会误杀 `✓`、`✗` 等符号；不需要时可在 F4 菜单里用 `emoji_suggestion` 随时关闭。
- **支持多种原生输入模式**：
  - 内置支持 6 个小狼毫原生拼音方案（安装时可单选或多选）：
    - 朙月拼音·简化字（`luna_pinyin_simp` → `luna_pinyin_emoji`，默认推荐）
    - 朙月拼音·繁体（`luna_pinyin` → `luna_pinyin_trad_emoji`）
    - 朙月拼音·臺灣正體（`luna_pinyin_tw` → `luna_pinyin_tw_emoji`）
    - 朙月拼音·语句流（`luna_pinyin_fluency` → `luna_pinyin_fluency_emoji`）
    - 朙月全拼（`luna_quanpin` → `luna_quanpin_emoji`）
    - 地球拼音（`terra_pinyin` → `terra_pinyin_emoji`）
  - **自动探测本机双拼**：若用户目录或小狼毫目录里已安装 `double_pinyin*.schema.yaml`（如小鹤双拼、微软双拼、自然码等），安装器会自动识别并列在菜单中供选择。

### 符号短语编码（31 组）

编码已避开常用汉语拼音与高频英文词冲突，走独立翻译器，不污染你自己的 `custom_phrase.txt`：

- **希腊字母**：`alpha`→α、`beta`→β、`gamma`→γ、`delta`→δ、`epsilon`→ε、`theta`→θ、`lambda`→λ、`micro`→μ、`sigma`→σ、`phi`→φ、`omega`→Ω
- **数学与单位**：`deg`→°、`degc`→℃、`degf`→℉、`permil`→‰、`pm`→±、`approx`→≈、`neq`→≠、`leq`→≤、`geq`→≥、`sqrt`→√、`inf`→∞、`times`→×、`div`→÷
- **箭头与标记**：`arrow`→→、`leftarrow`→←、`uparrow`→↑、`downarrow`→↓、`lrarrow`→↔、`checkmark`→✓、`xmark`→✗

## 安装

环境要求：**Windows 10/11 + 小狼毫 0.16.x**（自带 librime-lua），无需安装 plum，也无需命令行操作。

1. 前往 [Releases](https://github.com/sparrowslake/rime-emoji-plus/releases) 下载最新压缩包并解压到任意目录（例如 `D:\rime-emoji-plus`）。
2. 双击 `installer\install.bat`：
   - 第一步选择要增强的输入方案（支持逗号分隔多选，直接回车默认选「朙月拼音·简化字」）；
   - 第二步选择要安装的功能模块（直接回车默认安装 emoji + 英文 + 符号）。
3. 安装器会自动备份同名旧文件、生成方案、调用 `rime.dll` 重建并校验 `build/` 产物，随后重启小狼毫。
4. 按 **F4** 或 **Ctrl+`** 打开方案选单，选择对应的「xxx·Emoji」方案即可使用。

> 如需非交互式安装，可直接调用 `installer/install.ps1` 并传入 `-BaseSchemas` 和 `-Modules`，例如：
> ```powershell
> powershell -NoProfile -ExecutionPolicy Bypass -File installer/install.ps1 -BaseSchemas luna_pinyin_simp,terra_pinyin -Modules emoji,english,symbols -Quiet
> ```

**卸载**：双击 `installer\uninstall.bat`。安装器会清理所有由本项目生成的方案与依赖文件，并从最早一次安装前的 `Rime\backup-*` 目录恢复原有同名文件（避免重装/升级后恢复错版本）；`backup-*` 目录会保留，确认无误后可手工删除。

## 使用

- **方案切换**：F4 / Ctrl+`。
- **emoji 开关**：F4 菜单里切换 `emoji_suggestion`。
- **每页候选数**：默认沿用你原有的设置（通常为 5）；如需每页 6 个，可在安装时勾选「每页 6 个候选」，或编辑 `%APPDATA%\Rime\<方案ID>.schema.yaml` 里的 `menu/page_size` 后重新部署。

## 模块

安装时可选，两两独立：

- **emoji**：`lua/emoji_rank.lua` + `data/opencc/emoji.json`（同目录还有 `data/opencc/emoji_word.txt`、`data/opencc/emoji_category.txt`）
- **english**：`lua/en_rank.lua` + `data/english_words.lua`（安装到用户目录的 `lua/`）+ `data/easy_en.dict.yaml` + `data/easy_en.schema.yaml`
- **symbols**：`data/symbols.dict.yaml` + `data/symbols.schema.yaml`（独立符号翻译器，不影响 `custom_phrase.txt`）
- **page_size（可选）**：方案内写入 `menu/page_size: 6`；默认不勾选，沿用你原有的每页候选数
- **方案模板**：`schema/luna_pinyin_emoji.schema.yaml`（安装器按所选上游方案动态生成目标 `.schema.yaml`）

## 常见问题

**安装后原来的默认方案会不见吗？**
不会。若你原本没有 `default.custom.yaml`（或其中未写 `schema_list:`），安装器会使用 Rime 的追加语法 `schema_list/+:` 注册新方案，不会覆盖上游 `default.yaml` 中的原有方案列表；若你原本已自定义了 `schema_list:`，则追加到列表末尾。

**emoji 显示成黑白或方块？**
Windows 10+ 自带 Segoe UI Emoji；若系统字体缺失，可安装 Noto Color Emoji。

**英文候选不出来？**
确认安装时勾选了 `english` 模块，并在 `%APPDATA%\Rime\build\` 里能看到 `easy_en.*` 编译产物；如有异常可重新部署。

**安装后 F4 里找不到新方案？**
安装器会先停止小狼毫服务，再直接调用 `rime.dll` 完整重建方案，并校验 `build/default.yaml` 与对应 `build/<方案ID>.schema.yaml`；校验失败会直接报错退出，不会假装成功。按报错提示删除 `%APPDATA%\Rime\build` 后重跑安装即可。

**我自己改过上游方案怎么办？**
生成的方案通过 `__include: <上游方案>.schema:/` 与 `__patch` 增量继承本机上游方案，会跟随你的上游改动；如遇异常，先恢复对应的官方上游方案排查。

**卸载后方案列表里还有残留？**
卸载器会自动移除 `default.custom.yaml` 中由本项目注册的方案条目；若你手工改过该文件导致无法自动清理，按提示手工删掉对应行即可。

## 开发与测试

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/assets.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/docs.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/lib.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/install.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/uninstall.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/pack.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
```

`tests/smoke.ps1` 会通过 `tools/check_schema.py` 在**临时用户目录**里调用本机 `rime.dll` 真实部署多种方案组合与多输入模式并抓取候选（需要 Python 3 且本机已安装小狼毫），并在另一个临时目录里实测安装器自身的 PowerShell 维护部署；两者都不会触碰你的真实配置。

## 授权

本项目代码与 `data/symbols.dict.yaml`：MIT（见 `LICENSE`）。  
`data/opencc/emoji.json`、`data/opencc/emoji_word.txt`、`data/opencc/emoji_category.txt`、`data/easy_en.dict.yaml`、`data/easy_en.schema.yaml`、`data/english_words.lua`、`schema/luna_pinyin_emoji.schema.yaml`：LGPL-3.0，来源与修改说明见 `THIRD_PARTY_NOTICES.md`。

## 致谢

[rime-emoji](https://github.com/rime/rime-emoji)、[rime-easy-en](https://github.com/BlindingDark/rime-easy-en)、[Rime](https://rime.im/)、[Weasel](https://github.com/rime/weasel)。
