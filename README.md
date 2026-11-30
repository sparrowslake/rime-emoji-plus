# rime-emoji-plus

给 Windows 小狼毫（Weasel）的一键增强包：**emoji 候选**、**英文单词混输**、
**符号短语**（可选每页 6 个候选）。安装为独立方案
「朙月拼音·Emoji」（`luna_pinyin_emoji`），不修改现有的方案、
词库或 `custom_phrase.txt`。

## 功能

| 输入 | 效果 |
|---|---|
| `kafei` | 咖啡 ☕️ 紧随首选；`hun` 这类单字词不会乱加 emoji |
| `hello` | `hello` 直接作为首选；`he` 打中文时 `he` 在候选第 6 位，不抢首选 |
| `alpha` | α 首选（还有 ℃、≈、±、√、→、× 等，见下） |
| 长句 | 首选中文长句；预热后每键实测 < 20 ms（首键约 40–60 ms） |
<img width="200" height="290" alt="图片" src="https://github.com/user-attachments/assets/73d95959-9bcb-44de-a105-42f46b34ce44" />
<img width="197" height="287" alt="图片" src="https://github.com/user-attachments/assets/782b490d-481d-410f-af71-7973304d94b3" />
<img width="201" height="290" alt="图片" src="https://github.com/user-attachments/assets/c73ce619-74fe-4447-8f43-ea9e4594f04a" />

emoji 候选只在**首选是多字词**时出现，且可以用方案开关
`emoji_suggestion` 随时关掉（F4 菜单里切换）。

### 符号短语编码

`alpha`→α、`beta`→β、`gamma`→γ、`delta`→δ、`theta`→θ、`lambda`→λ、
`micro`→μ、`deg`→°、`degc`→℃、`pm`→±、`approx`→≈、`sqrt`→√、
`arrow`→→、`times`→×

## 安装

1. 打开 [Releases](https://github.com/sparrowslake/rime-emoji-plus/releases)
   下载最新的 `rime-emoji-plus-v1.0.1.zip`（GitHub 用户名如与链接不符，以
   Release 页面为准）。
2. 解压到任意目录（例如 `D:\rime-emoji-plus`）。
3. 双击 `installer\install.bat`，按提示选择功能（直接回车 = 推荐模块）。
4. 安装器会备份、复制文件、部署并重启小狼毫。
5. 按 **F4** 或 **Ctrl+`** 打开方案选单，选择「朙月拼音·Emoji」。

要求：Windows 10/11 + 小狼毫 0.16.x（自带 librime-lua）。

卸载：双击 `installer\uninstall.bat`。安装前已存在的同名文件会从
`Rime\backup-*` 恢复；`backup-*` 目录会保留，确认无误后可手工删除。

## 使用

- 方案切换：F4 / Ctrl+`。
- emoji 开关：F4 菜单里勾选 `emoji_suggestion`，或使用方案开关快捷键。
- 每页候选数沿用你原有的设置（通常 5）；想要每页 6 个，可重装时选
  「每页 6 个候选」，或编辑 `%APPDATA%\Rime\luna_pinyin_emoji.schema.yaml`
  里的 `menu/page_size` 后重新部署。

## 模块

安装时可选，两两独立：

- **emoji**：`lua/emoji_rank.lua` + `data/opencc/emoji.json`
  （同目录还有 `emoji_word.txt`、`emoji_category.txt`）
- **english**：`lua/en_rank.lua` + `data/english_words.lua`
  （安装到用户目录的 `lua/`）+ `data/easy_en.dict.yaml` +
  `data/easy_en.schema.yaml`
- **symbols**：`data/symbols.dict.yaml` + `data/symbols.schema.yaml`
  （符号短语，独立翻译器，不影响你自己的 `custom_phrase.txt`）
- **page_size（可选）**：schema 内 `menu/page_size: 6`；默认不安装，
  不选时沿用你原有的每页候选数（通常 5）

## 常见问题

**emoji 显示成黑白或方块？** Windows 10+ 自带 Segoe UI Emoji；若系统
字体缺失，可安装 Noto Color Emoji。

**英文候选不出来？** 确认安装时选了 english 模块，并在
`%APPDATA%\Rime\build\` 里能看到 `easy_en.*` 编译产物；然后重新部署。

**安装后 F4 里找不到「朙月拼音·Emoji」？** 安装器会先停止小狼毫服务，再用
`rime.dll` 完整重建方案，并校验 `build/default.yaml` 与
`build/luna_pinyin_emoji.schema.yaml`；校验失败会直接报错退出，不会假装成功。
按报错提示删除 `%APPDATA%\Rime\build` 后重跑安装即可。

**我自己改过上游 `luna_pinyin` 方案怎么办？** 本方案用
`__include: luna_pinyin_simp.schema:/` 继承你机器上的上游方案，
所以会跟随你的上游改动；如遇异常，先恢复官方 `luna_pinyin` /
`luna_pinyin_simp` 方案。

**卸载后方案列表里还有？** 卸载器会删除 `default.custom.yaml` 里的
`luna_pinyin_emoji` 条目；若你手工改过该文件导致删除失败，按提示
手工删掉那一行即可。

## 开发与测试

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/assets.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/lib.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/install.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/uninstall.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
```

`tests/smoke.ps1` 会用 `tools/check_schema.py` 在**临时用户目录**里
调用 `rime.dll` 真实部署并抓候选（需要 Python 3，小狼毫已安装），
并在另一个临时目录里实测安装器自身的 PowerShell 维护部署；
两者都不会碰你的真实配置。

## 授权

本项目代码与 `data/symbols.dict.yaml`：MIT（见 `LICENSE`）。
`data/opencc/emoji.json`、`data/opencc/emoji_word.txt`、
`data/opencc/emoji_category.txt`、`data/easy_en.dict.yaml`、
`data/easy_en.schema.yaml`、`data/english_words.lua`、
`schema/luna_pinyin_emoji.schema.yaml`：LGPL-3.0，来源与修改说明见
`THIRD_PARTY_NOTICES.md`。

## 致谢

[rime-emoji](https://github.com/rime/rime-emoji)、
[rime-easy-en](https://github.com/BlindingDark/rime-easy-en)、
[Rime](https://rime.im/)、
[Weasel](https://github.com/rime/weasel)。
