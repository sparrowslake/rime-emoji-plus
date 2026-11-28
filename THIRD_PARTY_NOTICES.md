# 第三方代码与数据声明

本项目代码（`installer/`、`lua/`、`tools/`、`tests/`、`pack.ps1`）
与 `data/symbols.dict.yaml` 以 MIT 许可证发布，见 [LICENSE](LICENSE)。

以下内容来自 Rime 生态，按 LGPL-3.0 分发。许可证原文保存于
`data/licenses/`，与上游仓库一致，未做修改。

## rime-emoji

- 来源：https://github.com/rime/rime-emoji
- 许可证：LGPL-3.0（原文：`data/licenses/rime-emoji.LICENSE`）
- 本项目使用其中未修改的 `emoji.json`、`emoji_word.txt`、
  `emoji_category.txt`（位于 `data/opencc/`），供
  `simplifier@emoji_suggestion` 使用。**未做修改。**

## rime-easy-en

- 来源：https://github.com/BlindingDark/rime-easy-en
- 许可证：LGPL-3.0（原文：`data/licenses/rime-easy-en.LICENSE`）
- 本项目使用其英文词库，做了如下修改后分发（LGPL-3.0 §2 要求说明）：
  1. `data/easy_en.dict.yaml`：仅保留 `word == code` 的条目（约 20.6 万词），
     权重统一改为 `0`（不抢中文候选），文件头重写为 compact 说明。
  2. `data/english_words.lua`：同一词集合的换行分隔串，包装成
     `return [[ ... ]]` 供 Lua 过滤器 `require`。
  3. `data/easy_en.schema.yaml`：仅作为依赖占位（librime 部署依赖方案
     需要 `<id>.schema.yaml` 存在）。

## luna_pinyin / luna_pinyin_simp

- 来源：https://github.com/rime/rime-luna-pinyin（小狼毫自带 `data/` 内版本）
- 许可证：LGPL-3.0
- `schema/luna_pinyin_emoji.schema.yaml` 通过 `__include:
  luna_pinyin_simp.schema:/` 派生自 `luna_pinyin_simp.schema.yaml`，
  并覆盖 `switches`、`schema.dependencies`、`engine.filters`、
  `engine.translators`，新增本项目自己的配置块。

## librime / Weasel

- https://github.com/rime/librime 、https://github.com/rime/weasel
- 本项目不重新分发其二进制，仅在安装/部署时调用用户已安装的小狼毫。
