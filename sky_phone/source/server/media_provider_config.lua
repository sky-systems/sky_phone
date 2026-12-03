SkyPhoneMediaProviderConfig = {}

local providers = {
    fivemanage = {
        section = "FiveManage",
        AllowedApiHosts = { ["api.fivemanage.com"] = true, ["fmapi.net"] = true },
        AllowedMediaHosts = { ["r2.fivemanage.com"] = true },
    },
    qbox = {
        section = "Qbox",
        AllowedApiHosts = { ["api.qbox.re"] = true },
        AllowedMediaHosts = { ["r2.qbox.re"] = true },
    },
    custom = { section = "Custom" },
}

local function trim_key(value)
    if type(value) ~= "string" then
        return ""
    end
    return value:match("^%s*(.-)%s*$")
end

function SkyPhoneMediaProviderConfig.NormalizeHost(value)
    if type(value) ~= "string" then return nil end
    local host = value:match("^%s*([A-Za-z0-9.%-]+)%s*$")
    if not host or #host > 253 or not host:match("%.[A-Za-z][A-Za-z0-9%-]*$")
        or host:sub(1, 1) == "." or host:find("..", 1, true) then
        return nil
    end

    for label in host:gmatch("[^.]+") do
        if #label > 63 or label:sub(1, 1) == "-" or label:sub(-1) == "-" then
            return nil
        end
    end
    return host:lower()
end

function SkyPhoneMediaProviderConfig.HttpsHost(url)
    if type(url) ~= "string" or url:find("[%s%c\\]") then return nil end
    local authority = url:match("^https://([A-Za-z0-9.%-]+)[/?#]") or url:match("^https://([A-Za-z0-9.%-]+)$")
    return authority and authority:lower()
end

function SkyPhoneMediaProviderConfig.GetUploadProvider(name)
    name = name or Config.Media.Provider or "fivemanage"
    local definition = providers[name]
    local config = definition and Config.Media[definition.section]
    if type(config) ~= "table" then return nil end

    local base_url = trim_key(config.BaseUrl):gsub("/+$", "")
    return {
        name = name,
        section = definition.section,
        api_key = trim_key(config.ApiKey),
        base_url = not base_url:find("[?#]") and SkyPhoneMediaProviderConfig.HttpsHost(base_url) and base_url or nil,
        request_timeout_ms = tonumber(config.RequestTimeoutMs) or 10000,
        upload_timeout_ms = tonumber(config.UploadTimeoutMs) or 25000,
    }
end

function SkyPhoneMediaProviderConfig.AllowsHost(name, setting, host)
    if not host then return false end
    if name ~= "custom" then
        return providers[name][setting][host] == true
    end

    local custom = Config.Media.Custom
    local hosts = type(custom) == "table" and custom[setting]
    if type(hosts) ~= "table" then return false end
    for _, configured in ipairs(hosts) do
        if SkyPhoneMediaProviderConfig.NormalizeHost(configured) == host then
            return true
        end
    end
    return false
end

function SkyPhoneMediaProviderConfig.QboxStorageKey(url)
    local host = SkyPhoneMediaProviderConfig.HttpsHost(url)
    if not SkyPhoneMediaProviderConfig.AllowsHost("qbox", "AllowedMediaHosts", host) then return nil end
    local path = url:match("^https://[^/?#]+/([^?#]+)$")
    if not path then return nil end

    local key = path:gsub("%%(%x%x)", function(byte)
        return string.char(tonumber(byte, 16))
    end)
    local filename = key:match("/([^/]+)$")
    if not filename or key:find("[%c\\]") or key:find("//", 1, true) or key:sub(1, 1) == "/" then return nil end
    for segment in key:gmatch("[^/]+") do
        if segment == "." or segment == ".." then return nil end
    end
    return key, filename
end

function SkyPhoneMediaProviderConfig.FiveManageApiKey(override_key)
    local api_key = trim_key(override_key)
    if api_key ~= "" then
        return api_key
    end

    return trim_key(Config.Media.FiveManage.ApiKey)
end

function SkyPhoneMediaProviderConfig.FiveManageSetupHint()
    if Config.PhoneConfigurator.Enabled == true then
        return "Add a FiveManage V3 token with Media access to FiveManage.ApiKey in /phonepanel > Phone Configurator and save with the green check. The token applies immediately; config/media.lua is ignored while the Phone Configurator is enabled."
    end

    return "Add a FiveManage V3 token with Media access to Config.Media.FiveManage.ApiKey in config/media.lua and restart sky_phone."
end
