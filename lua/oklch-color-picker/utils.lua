local M = {}

---@type oklch.Opts
local opts

---@param opts_ oklch.Opts
function M.setup(opts_)
  opts = opts_
end

---@param fn_or_msg (fun(): string)|string
---@param level integer
function M.log(fn_or_msg, level)
  local log_level = opts and opts.log_level or vim.log.levels.INFO
  if level < log_level then
    return
  end

  vim.schedule(function()
    local msg = "oklch-color-picker: " .. (type(fn_or_msg) == "function" and fn_or_msg() or tostring(fn_or_msg))

    -- Keep short status messages from triggering the hit-enter prompt.
    -- Multiline messages trigger it anyway, so leave them intact.
    if level == vim.log.levels.INFO and not msg:find("\n") then
      local max_width = vim.v.echospace
      if vim.fn.strdisplaywidth(msg) > max_width then
        local ellipsis = "\226\128\166"
        local chars = max_width - 1
        local truncated
        -- Wide characters take two cells, so drop characters until it fits.
        repeat
          truncated = vim.fn.strcharpart(msg, 0, chars) .. ellipsis
          chars = chars - 1
        until chars < 0 or vim.fn.strdisplaywidth(truncated) <= max_width
        msg = truncated
      end
    end

    vim.notify(msg, level, { title = "oklch-color-picker" })
  end)
end

--- @param pattern_list_name string
--- @param i integer
--- @param pattern string
--- @param details string
function M.report_invalid_pattern(pattern_list_name, i, pattern, details)
  M.log(function()
    return string.format(
      [[
Pattern %s[%d] = '%s' is invalid: %s

The pattern should contain exactly two empty groups '()' to designate the replacement range and no other groups. Remember to escape literal parentheses: '%%(' and '%%)'
]],
      pattern_list_name,
      i,
      pattern,
      details
    )
  end, vim.log.levels.ERROR)
end

---@return boolean
function M.is_windows()
  return jit.os == "Windows"
end

---@return boolean
function M.is_macos()
  return jit.os == "OSX"
end

function M.is_wsl_and_use_exe()
  return opts.wsl_use_windows_app and vim.env.WSL_INTEROP ~= nil
end

---@return string
function M.executable()
  local executable_ext = (M.is_windows() or M.is_wsl_and_use_exe()) and ".exe" or ""
  return "oklch-color-picker" .. executable_ext
end

M.exec = nil

---@return string?, string?
function M.executable_full_path()
  if M.exec then
    return nil, M.exec
  end
  if not opts.auto_download then
    local path_exec = vim.fn.exepath(M.executable())
    if path_exec ~= "" then
      M.exec = path_exec
      return nil, M.exec
    end
  end
  local exec = M.get_path() .. "/" .. M.executable()
  if vim.fn.executable(exec) == 1 then
    M.exec = exec
    return nil, M.exec
  end
  if opts.auto_download then
    return "Picker executable not found at " .. exec, nil
  end
  return "Picker executable not found in PATH or at " .. exec, nil
end

--- @type string|nil
local path

---@return string
function M.get_path()
  if path ~= nil then
    return path
  end
  path = vim.fn.stdpath("data") .. "/oklch-color-picker"
  if vim.fn.isdirectory(path) == 0 then
    vim.fn.mkdir(path, "p")
  end
  return path
end

--- @return string
function M.get_lib_extension()
  if M.is_macos() then
    return ".dylib"
  end
  if M.is_windows() then
    return ".dll"
  end
  return ".so"
end

--- Like vim.system, but checks that cmd[1] is executable first.
--- Returns an error string if not found, nil on success.
---@param cmd string[]
---@param opts vim.SystemOpts
---@param on_exit fun(out: vim.SystemCompleted)
---@return string|nil
function M.system(cmd, opts, on_exit)
  if vim.fn.executable(cmd[1]) ~= 1 then
    return "'" .. cmd[1] .. "' not found, please install it"
  end
  vim.system(cmd, opts, on_exit)
  return nil
end

return M
