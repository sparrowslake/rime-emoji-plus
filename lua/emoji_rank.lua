local M = {}

-- 只有排名 <= MAX_RANK 的候选词才带 emoji（1 = 仅首选词）
local MAX_RANK = 1
-- 少于 MIN_CHARS 个字的候选（如单字）不显示 emoji
local MIN_CHARS = 2

local function char_count(s)
  local n, i, len = 0, 1, #s
  while i <= len do
    local b = s:byte(i)
    if b < 0x80 then
      i = i + 1
    elseif b < 0xE0 then
      i = i + 2
    elseif b < 0xF0 then
      i = i + 3
    else
      i = i + 4
    end
    n = n + 1
  end
  return n
end

local function is_emoji(text)
  local i, n = 1, #text
  while i <= n do
    local b1 = text:byte(i)
    local b2 = text:byte(i + 1)
    local b3 = text:byte(i + 2)
    if b1 == 0xF0 and b2 == 0x9F then
      return true
    elseif b1 == 0xEF and b2 == 0xB8 and (b3 == 0x8F or b3 == 0x8E) then
      return true
    elseif b1 == 0xE2 and b2 then
      if (b2 >= 0x98 and b2 <= 0x9E) or (b2 >= 0xAC and b2 <= 0xAF)
          or (b2 >= 0x8C and b2 <= 0x8F) then
        return true
      end
    end
    if b1 < 0x80 then
      i = i + 1
    elseif b1 < 0xE0 then
      i = i + 2
    elseif b1 < 0xF0 then
      i = i + 3
    else
      i = i + 4
    end
  end
  return false
end

-- 沿 genuine 链找到 emoji 影子候选对应的原词
local function root_text(cand)
  local cur = cand
  local text = cand.text or ""
  for _ = 1, 8 do
    local ok, g = pcall(function() return cur:get_genuine() end)
    if not ok or g == nil or rawequal(g, cur) then
      break
    end
    local ok2, gt = pcall(function() return g.text end)
    if not ok2 or type(gt) ~= "string" then
      break
    end
    cur = g
    text = gt
  end
  return text
end

-- 惰性过滤：逐个候选决定去留并立刻 yield，不物化整条候选流。
-- 下游只取当前页需要的数量，所以每 keystroke 的工作量与页大小成正比，而不是全流。
function M.func(input, env)
  local rank, top_len, seen = 0, 0, {}
  for cand in input:iter() do
    local text = cand.text or ""
    local is_simplified = (cand.type == "simplified")
    local root = is_simplified and root_text(cand) or text
    -- 仅过滤由 simplifier@emoji_suggestion 生成的 emoji 影子候选：
    -- 直接来自 symbols 等词表的符号（如 ✓/✗/★，落在 U+2600..U+27BF）不是 simplified 派生候选，不误杀。
    local is_emoji_shadow = is_simplified and (root ~= text) and is_emoji(text)
    if not is_emoji_shadow then
      local r = seen[text] or seen[root]
      if r == nil then
        rank = rank + 1
        r = rank
        if rank == 1 then
          top_len = char_count(text)
        end
      end
      seen[text] = r
      seen[root] = r
      yield(cand)
    else
      local r = seen[root]
      if r == nil then
        rank = rank + 1
        seen[root] = rank
        r = rank
        if rank == 1 then
          top_len = char_count(root)
        end
      end
      if r <= MAX_RANK and top_len >= MIN_CHARS then
        yield(cand)
      end
    end
  end
end

return M
