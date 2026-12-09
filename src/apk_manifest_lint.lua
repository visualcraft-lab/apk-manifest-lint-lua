--- Zero-dependency Lua validator for Android APK/AAB and WebView wrapper manifests.
-- Online reference: https://wrapmyweb.com/
local M = {}

M.MIN_SUPPORTED_SDK = 21
M.PLAY_TARGET_SDK_BASELINE = 34
M.MAX_VERSION_CODE = 2100000000

local JAVA_KEYWORDS = {
  abstract = true, assert = true, boolean = true, ["break"] = true, byte = true,
  case = true, catch = true, char = true, class = true, const = true,
  continue = true, default = true, ["do"] = true, double = true, ["else"] = true,
  enum = true, extends = true, final = true, finally = true, float = true,
  ["for"] = true, ["goto"] = true, ["if"] = true, implements = true, import = true,
  instanceof = true, int = true, interface = true, long = true, native = true,
  new = true, package = true, private = true, protected = true, public = true,
  ["return"] = true, short = true, static = true, strictfp = true, super = true,
  switch = true, synchronized = true, this = true, throw = true, throws = true,
  transient = true, try = true, void = true, volatile = true, ["while"] = true,
  ["true"] = true, ["false"] = true, null = true,
}

local DANGEROUS_PERMISSIONS = {
  ["android.permission.CAMERA"] = true,
  ["android.permission.RECORD_AUDIO"] = true,
  ["android.permission.ACCESS_FINE_LOCATION"] = true,
  ["android.permission.ACCESS_COARSE_LOCATION"] = true,
  ["android.permission.ACCESS_BACKGROUND_LOCATION"] = true,
  ["android.permission.READ_CONTACTS"] = true,
  ["android.permission.WRITE_CONTACTS"] = true,
  ["android.permission.READ_EXTERNAL_STORAGE"] = true,
  ["android.permission.WRITE_EXTERNAL_STORAGE"] = true,
  ["android.permission.READ_PHONE_STATE"] = true,
  ["android.permission.READ_SMS"] = true,
  ["android.permission.SEND_SMS"] = true,
  ["android.permission.POST_NOTIFICATIONS"] = true,
}

local function starts_with(str, prefix)
  return type(str) == "string" and str:sub(1, #prefix) == prefix
end

function M.is_valid_application_id(app_id)
  if type(app_id) ~= "string" or app_id == "" then
    return false
  end
  if app_id:sub(1, 1) == "." or app_id:sub(-1) == "." or app_id:find("%.%.") then
    return false
  end
  local count = 0
  for seg in app_id:gmatch("[^%.]+") do
    count = count + 1
    if not seg:match("^[A-Za-z][A-Za-z0-9_]*$") then
      return false
    end
    if JAVA_KEYWORDS[seg] then
      return false
    end
  end
  return count >= 2
end

function M.is_valid_version_code(code)
  return type(code) == "number"
    and code == math.floor(code)
    and code >= 1
    and code <= M.MAX_VERSION_CODE
end

function M.is_valid_version_name(name)
  if type(name) ~= "string" or name == "" then
    return false
  end
  local core = name:match("^([^%-+]+)")
  if not core then
    return false
  end
  return core:match("^%d+%.%d+%.%d+$") ~= nil
end

function M.is_valid_deep_link(spec)
  if type(spec) ~= "table" or type(spec.scheme) ~= "string" then
    return false
  end
  if not spec.scheme:match("^[a-z][a-z0-9%+%-%.]*$") then
    return false
  end
  if spec.scheme == "http" or spec.scheme == "https" then
    if type(spec.host) ~= "string" or not spec.host:find("%.") then
      return false
    end
  end
  if spec.path_prefix and spec.path_prefix ~= "" then
    if not starts_with(spec.path_prefix, "/") then
      return false
    end
  end
  return true
end

function M.lint_manifest(cfg)
  local diags = {}
  local function add(severity, code, message)
    diags[#diags + 1] = { severity = severity, code = code, message = message }
  end

  if not M.is_valid_application_id(cfg.application_id) then
    add("error", "APP_ID_INVALID", "Invalid Android applicationId")
  end
  if not M.is_valid_version_code(cfg.version_code) then
    add("error", "VERSION_CODE_INVALID", "versionCode out of Play range")
  end
  if not M.is_valid_version_name(cfg.version_name) then
    add("error", "VERSION_NAME_INVALID", "versionName must follow MAJOR.MINOR.PATCH")
  end

  local min_sdk = cfg.min_sdk or 0
  local target_sdk = cfg.target_sdk or 0
  if min_sdk < M.MIN_SUPPORTED_SDK then
    add("error", "SDK_MIN_TOO_LOW", "minSdkVersion below API 21")
  end
  if target_sdk < min_sdk then
    add("error", "SDK_TARGET_BELOW_MIN", "targetSdkVersion below minSdkVersion")
  elseif target_sdk < M.PLAY_TARGET_SDK_BASELINE then
    add("warning", "SDK_TARGET_OUTDATED", "targetSdkVersion below Play API 34 baseline")
  end

  local start_url = cfg.start_url or ""
  local perms = cfg.permissions or {}
  local has_internet = false
  for i = 1, #perms do
    if perms[i] == "android.permission.INTERNET" then
      has_internet = true
    end
    if DANGEROUS_PERMISSIONS[perms[i]] then
      add("warning", "PERM_DANGEROUS_RUNTIME", "Dangerous runtime permission: " .. perms[i])
    end
  end

  if (starts_with(start_url, "http://") or starts_with(start_url, "https://")) and not has_internet then
    add("error", "PERM_MISSING_INTERNET", "Remote URL requires android.permission.INTERNET")
  end

  if starts_with(start_url, "http://") then
    if not cfg.uses_cleartext_traffic then
      add("error", "NET_CLEARTEXT_BLOCKED", "http:// blocked on Android 9+ without usesCleartextTraffic")
    else
      add("warning", "NET_CLEARTEXT_ENABLED", "Prefer https:// over cleartext HTTP")
    end
  elseif starts_with(start_url, "https://") and cfg.uses_cleartext_traffic then
    add("warning", "NET_CLEARTEXT_UNNECESSARY", "usesCleartextTraffic=true unnecessary for https://")
  end

  local links = cfg.deep_links or {}
  for i = 1, #links do
    if not M.is_valid_deep_link(links[i]) then
      add("error", "DEEP_LINK_INVALID", "Invalid deep link specification")
    end
  end

  local valid = true
  for i = 1, #diags do
    if diags[i].severity == "error" then
      valid = false
      break
    end
  end
  return { valid = valid, diagnostics = diags }
end

return M
