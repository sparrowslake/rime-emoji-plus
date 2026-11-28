local M = {}

local DEFAULT_PAGE_SIZE = 6
-- 英文词在最多这么深的位置时仍然把它提到第一页；更深的候选流不去搜索。
-- 900 覆盖实测最深的 yi(842)；只有输入本身是英文单词时才会付这个预读代价。
local SCAN_LIMIT = 900
-- 超过这个长度的输入一定是拼音串，不可能需要英文提升
local MAX_INPUT_LEN = 12

local blob, blob_failed, memo, memo_n

local function load_blob()
  if blob or blob_failed then
    return blob
  end
  local ok, s = pcall(require, "english_words")
  if ok and type(s) == "string" then
    -- [[ 之后紧跟的换行会被 Lua 跳过，首词没有前导 \n，这里补齐边界
    blob = "\n" .. s .. "\n"
  else
    blob_failed = true
  end
  return blob
end

local function is_ascii_word(text)
  local n = #text
  if n < 2 then
    return false
  end
  for i = 1, n do
    local b = text:byte(i)
    if not ((b >= 65 and b <= 90) or (b >= 97 and b <= 122)) then
      return false
    end
  end
  return true
end

-- 只有当输入的这串字母本身是个英文单词时才需要往后翻找英文候选；
-- 否则（打中文）一律直通，一个候选都不多看。
local function wants_english(raw)
  local n = #raw
  if n < 2 or n > MAX_INPUT_LEN then
    return false
  end
  for i = 1, n do
    local b = raw:byte(i)
    if not (b >= 97 and b <= 122) then
      return false
    end
  end
  if not memo then
    memo, memo_n = {}, 0
  end
  local cached = memo[raw]
  if cached ~= nil then
    return cached
  end
  local s = load_blob()
  local r = s ~= nil and string.find(s, "\n" .. raw .. "\n", 1, true) ~= nil or false
  if memo_n < 4096 then
    memo[raw] = r
    memo_n = memo_n + 1
  end
  return r
end

local function page_size_of(env, fallback)
  local n = fallback
  pcall(function()
    local v = env.engine.schema.config:get_int("menu/page_size")
    if v and v > 0 then
      n = v
    end
  end)
  return n
end

local function raw_input(env)
  local s = ""
  pcall(function()
    s = env.engine.context.input or ""
  end)
  return s
end

-- 惰性过滤：需要提升英文时最多向后预读 SCAN_LIMIT 个候选，其余情况直通。
function M.func(input, env)
  local page_size = page_size_of(env, DEFAULT_PAGE_SIZE)
  local f, s = input:iter()

  if not wants_english(raw_input(env)) then
    local cand = f(s)
    while cand do
      yield(cand)
      cand = f(s)
    end
    return
  end

  local buf, i, en_idx, end_of_stream = {}, 0, nil, false
  while en_idx == nil and i < SCAN_LIMIT do
    local cand = f(s)
    if not cand then
      end_of_stream = true
      break
    end
    i = i + 1
    buf[i] = cand
    if is_ascii_word(cand.text or "") then
      if i > page_size then
        en_idx = i
      end
      break
    end
  end

  if en_idx then
    local moved = table.remove(buf, en_idx)
    table.insert(buf, page_size, moved)
  end

  for _, cand in ipairs(buf) do
    yield(cand)
  end

  if not end_of_stream then
    local cand = f(s)
    while cand do
      yield(cand)
      cand = f(s)
    end
  end
end

return M
