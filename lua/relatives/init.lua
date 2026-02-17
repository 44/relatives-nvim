local M = {}
local function noop() end

local log = { debug = noop, trace = noop, info = noop, warn = noop, error = noop, fatal = noop }

local function init_log(level, notify_level)
    local ok, pl = pcall(require, "plenary.log")
    if ok then
        log = pl.new({
            plugin = "relatives",
            use_console = false,
            level = level,
        })
    end
end

local function load_project_level_config()
    local config_path = vim.fn.getcwd() .. "/.git/relatives.lua"
    local stat = (vim.uv or vim.loop).fs_stat(config_path)
    if stat and stat.type == "file" then
        log.debug("Loading project level config from", config_path)
        local ok, config = pcall(dofile, config_path)
        if ok then
            return config
        end
    end

    local project_name = vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
    local global_config_path = vim.fn.expand("~/.config/relatives/") .. project_name .. ".lua"
    stat = (vim.uv or vim.loop).fs_stat(global_config_path)
    if stat and stat.type == "file" then
        log.debug("Loading global project config from", global_config_path)
        local ok, config = pcall(dofile, global_config_path)
        if ok then
            return config
        end
    end
end

M.setup = function(opts)
    if opts and opts.log_level then
        init_log(opts.log_level)
    else
        if vim.g.relatives_log_level then
            init_log(vim.g.relatives_log_level)
        else
            init_log("warn")
        end
    end
end

local function get_mapping(opts)
    local mapping = (opts and opts.mapping)
    if not mapping then
        local project_config = load_project_level_config()
        if project_config and project_config.mapping then
            mapping = project_config.mapping
        else
            mapping = vim.g.relatives_mapping
        end
    end
    return mapping
end

M.generate_filter = function(opts)
    log.debug("Options", opts)
    local mapping = get_mapping(opts)
    if (mapping == nil) or (next(mapping) == nil) then
        log.warn("Mapping for relatives not defined")
        return nil
    end
    log.debug("Mapping", mapping)

    local current = opts and opts.file or vim.fn.fnamemodify(vim.fn.expand("%"), ":~:.")
    if not current or #current == 0 then
        log.warn("Current file name is empty")
        return nil
    end

    -- Here magic happens: we convert the mapping patterns into regexes and try
    -- to match the current file against them. Placeholders like =1, =2, etc. are replaced
    -- with regex groups that capture the corresponding parts of the file path. If we find
    -- a match, we extract the placeholders and use them to generate new patterns for the relatives.
    -- Not sure if patterns beyond =1 work, need to test it more.
    local resolved = {}
    for k, v in pairs(mapping) do
        local wo_placeholder = k
        local ptrn = vim.fn.glob2regpat(wo_placeholder)
        for i = 1, 9 do
            ptrn = ptrn:gsub("=" .. i, "\\([^/]*\\)")
        end
        local matched = vim.fn.matchlist(current, ptrn)
        if #matched > 0 then
            log.debug("Searching for relatives of ", current, "which is", v, "according to", ptrn, " => ", matched[2])
            for ik, iv in pairs(mapping) do
                for ip, vp in ipairs(matched) do
                    if ip > 1 then
                        if #vp > 0 then
                            local to_find = ik:gsub("=" .. (ip - 1), vp)
                            resolved[to_find] = iv
                        end
                    end
                end
            end
        end
    end
    if next(resolved) == nil then
        log.warn("No relatives found for current file", current)
        return nil
    end

    -- We cannot use vim regexes directly in the tight loop below, they are slow and do not
    -- support concurrent calls, crashing neovim. So we convert them to Lua patterns which use
    -- % for escaping instead of \.
    local matchers = {}
    for k, v in pairs(resolved) do
        local compiled = vim.fn.glob2regpat(k)
        compiled = compiled:gsub("%%", "%%%%") -- preserve literal % in the pattern
        compiled = compiled:gsub("\\", "%%") -- replace regex escape with lua pattern escape
        compiled = compiled:gsub("[%-%+]", "%%%1") -- escape - and + in the pattern
        log.debug("Resolved", k, v, compiled)
        matchers[compiled] = compiled
    end
    local cnt = 0
    for _, v in pairs(matchers) do
        log.debug("Matcher", v)
        cnt = cnt + 1
    end
    log.debug("Total matchers", cnt)

    local filter = function(path)
        for _, v in pairs(matchers) do
            if path then
                if path:match(v) then
                    return true
                end
            end
        end
        return false
    end
    return filter
end

return M
