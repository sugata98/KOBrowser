-- KOBrowser for KOReader. On Kobo the reader stays live for power and page keys.
-- On Kindle the upstream exclusive-input handoff remains in use.
local Device = require("device")
local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local NetworkMgr = require("ui/network/manager")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ffi = require("ffi")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local _ = require("gettext")

pcall(ffi.cdef, "int getpid(void);")

-- First entry of the Tools menu, in the file browser and in the reader.
for _, mod in ipairs({ "ui/elements/filemanager_menu_order", "ui/elements/reader_menu_order" }) do
    local ok, order = pcall(require, mod)
    if ok and type(order) == "table" and type(order.tools) == "table"
            and order.tools[1] ~= "kobrowser" then
        table.insert(order.tools, 1, "kobrowser")
    end
end

local Browser = WidgetContainer:extend{
    name = "kobrowser",
    is_doc_only = false,
}

function Browser:init()
    Dispatcher:registerAction("kobrowser", {
        category = "none", event = "OpenKOBrowser",
        title = _("KOBrowser"), general = true,
    })
    self.ui.menu:registerToMainMenu(self)
end

function Browser:runtimeDir()
    -- <base>/koreader/plugins/kobrowser.koplugin -> <base>/kobrowser
    -- (self.path is usually relative to KOReader's directory, the cwd)
    local path = self.path or ""
    if path:sub(1, 1) ~= "/" then
        path = lfs.currentdir() .. "/" .. path:gsub("^%./", "")
    end
    local base = path:match("^(.*)/[^/]+/plugins/[^/]+/?$")
    return base and (base .. "/kobrowser")
end

-- First-party reading controls, scoped to this plugin. File launches do
-- not need Wi-Fi. The original Kindle handoff is left alone.
local function get(k, default)
    return G_reader_settings:readSetting("kobrowser_" .. k, default)
end
local function put(k, value)
    G_reader_settings:saveSetting("kobrowser_" .. k, value)
end
local function choice(key, title, values, default)
    local items = {}
    for _, pair in ipairs(values) do
        local value, label = pair[1], pair[2]
        table.insert(items, {
            text = label,
            checked_func = function() return get(key, default) == value end,
            callback = function() put(key, value) end,
        })
    end
    return { text = title, sub_item_table = items }
end

local function fileURL(path)
    return "file://" .. path:gsub("([^%w%-%._~/])", function(c)
        return string.format("%%%02X", c:byte())
    end)
end
local function read(path)
    local f = io.open(path, "rb")
    if not f then return end
    local s = f:read("*a")
    f:close()
    return s
end

-- One disposable local copy keeps the author's file byte-for-byte intact.
-- A base URL preserves relative assets. The reader stores only scroll
-- progress, never the article or credentials, in Chromium localStorage.
local function prepare(dir, path)
    local original = fileURL(path)
    local js = read(dir .. "/progress.js")
    if not js or (lfs.attributes(path, "size") or 0) > 8388608 then return original end
    local html = read(path)
    if not html then return original end
    local head = html:lower():find("<head[%s>]")
    local after = head and html:find(">",head,true)
    if not after then return original end
    local target = dir .. "/profile/current-reading.html"
    local f = io.open(target .. ".tmp", "wb")
    if not f then return original end
    local base = '<meta charset="utf-8">'
    if not html:lower():find("<base[%s>]") then
        base = base .. '<base href="' .. original .. '">'
    end
    local ok = f:write(html:sub(1,after), base, '<script data-article="', original,
        '">', js, '</script>', html:sub(after+1))
    local closed = f:close()
    if not closed or not ok or not os.rename(target .. ".tmp",target) then
        os.remove(target .. ".tmp")
        return original
    end
    return fileURL(target)
end

function Browser:library()
    local items = {}
    local dir = self:runtimeDir()
    if not dir then return items end
    local shelf = "/mnt/onboard/KoboArticles"
    lfs.mkdir(shelf)
    lfs.mkdir(dir .. "/profile")
    local function scan(folder, prefix)
        if lfs.attributes(folder, "mode") ~= "directory" then return end
        for filename in lfs.dir(folder) do
            local path = folder .. "/" .. filename
            if filename:sub(1,1) ~= "." and filename:lower():match("%.html?$")
                and lfs.attributes(path, "mode") == "file" then
                table.insert(items, {
                    text = prefix .. filename,
                    callback = function()
                        self:launch(prefix == "" and prepare(dir, path) or fileURL(path))
                    end,
                })
            end
        end
    end
    scan(shelf,"")
    scan(dir .. "/article-test","Test / ")
    table.sort(items,function(a,b) return a.text:lower() < b.text:lower() end)
    if #items == 0 then
        table.insert(items,{text = _("Copy HTML files into KoboArticles over USB"), enabled = false})
    end
    return items
end

function Browser:addToMainMenu(menu_items)
    local items = {}
    if Device:isKobo() then
        items = {
            { text = _("Offline articles"), sub_item_table_func = function() return self:library() end },
            { text = _("Hosted library"), enabled_func = function() return get("library") ~= nil end,
              callback = function() self:launch(get("library")) end },
            { text = _("Set library URL…"), callback = function() self:askLibrary() end },
            { text = _("Reading settings"), sub_item_table = {
                choice("turn", _("Orientation at launch"), {
                    {0,_("Portrait")},{1,_("Landscape clockwise")},{-1,_("Landscape counterclockwise")}},0),
                { text = _("Start fullscreen"), help_text = _("Tap the top-left corner to show the toolbar."),
                  checked_func = function() return get("fullscreen",false) end,
                  callback = function() put("fullscreen", not get("fullscreen",false)) end },
                choice("gap", _("Scroll cleanup"), {
                    {3,_("Frequent · 3 s")},{6,_("Balanced · 6 s")},{12,_("Light · 12 s")},{0,_("Manual")}},6),
                { text = _("Black and white cycle"),
                  checked_func = function() return get("cycle",true) end,
                  callback = function() put("cycle",not get("cycle",true)) end },
                choice("fps", _("Page refresh limit"), {
                    {2,_("2 FPS")},{4,_("4 FPS")},{8,_("8 FPS")},{0,_("Panel speed")}},4),
                { text = _("Reverse page buttons"), checked_func = function() return get("reverse",false) end,
                  callback = function() put("reverse",not get("reverse",false)) end },
            }},
        }
    end
    table.insert(items,{text = _("Open home page"),callback = function() self:launch() end})
    table.insert(items,{text = _("Open URL…"),callback = function() self:askURL() end})
    menu_items.kobrowser = { text = _("KOBrowser"), sorting_hint = "tools", sub_item_table = items }
end

local function input(title, value, button, on_ok)
    local dialog
    dialog = InputDialog:new{
        title = title,
        input = value,
        input_type = "text",
        buttons = {{
            { text = _("Cancel"), id = "close", callback = function() UIManager:close(dialog) end },
            { text = button, is_enter_default = true, callback = function()
                local text = dialog:getInputText()
                UIManager:close(dialog)
                if text and text ~= "" then
                    if not text:match("^%a[%w+.-]*:") then text = "https://" .. text end
                    on_ok(text)
                end
            end },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function Browser:askLibrary()
    input(_("Trusted HTTPS library"),get("library","https://"),_("Save"),function(url)
        if url:match("^https://[^/%s]+") and not url:find("%s") and not url:match("^https://[^/]*@") then
            put("library",url)
        else
            UIManager:show(InfoMessage:new{text=_("Enter an HTTPS address without credentials.")})
        end
    end)
end

function Browser:askURL()
    input(_("Open URL"), G_reader_settings:readSetting("kobrowser_last_url") or "", _("Open"),
        function(url)
            G_reader_settings:saveSetting("kobrowser_last_url", url)
            self:launch(url)
        end)
end

function Browser:onOpenKOBrowser()
    self:launch()
end

function Browser:launch(url)
    local dir = self:runtimeDir()
    if not dir or not lfs.attributes(dir .. "/run.sh", "mode") then
        UIManager:show(InfoMessage:new{
            text = _("KOBrowser not found. Expected:\n") .. tostring(dir),
        })
        return
    end
    if url and url:match("^file:///") then self:start(dir,url); return end
    NetworkMgr:runWhenOnline(function() self:start(dir, url) end)
end

local function flag(v) return v and 1 or 0 end

local InputContainer = require("ui/widget/container/inputcontainer")
local Geom = require("ui/geometry")
local time = require("ui/time")
local active
local Cover = InputContainer:extend{ name="kobrowser_reader", covers_fullscreen=true }
function Cover:init()
    self.dimen = Geom:new{ x=0,y=0,w=Device.screen:getWidth(),h=Device.screen:getHeight() }
    if Device:hasKeys() then
        self.key_events = { ReaderNext={{Device.input.group.PgFwd}}, ReaderPrevious={{Device.input.group.PgBack}} }
    end
end
function Cover:paintTo() end
function Cover:onReaderNext() self.send(get("reverse",false) and "p" or "n"); return true end
function Cover:onReaderPrevious() self.send(get("reverse",false) and "n" or "p"); return true end

-- The FIFO is on tmpfs, never on the FAT USB volume. Open nonblocking
-- and read/write so a disappearing browser can't block or raise SIGPIPE.
ffi.cdef[[
  int kob_open(const char *, int, ...) __asm__("open");
  long kob_write(int, const void *, unsigned long) __asm__("write");
  int kob_close(int) __asm__("close");
]]
local function send(path, key)
    local fd = ffi.C.kob_open(path, 2050) -- O_RDWR | O_NONBLOCK
    if fd < 0 then return false end
    local ok = ffi.C.kob_write(fd,key,1) == 1
    ffi.C.kob_close(fd)
    return ok
end
local function quote(v) return "'" .. tostring(v):gsub("'", "'\\''") .. "'" end
local function now() return time.to_s(time.now()) end
local function mark(file)
    local f=io.open(file,"w")
    if f then f:close() end
end

function Browser:readOnKobo(dir,url,rotation)
    local base="/tmp/kobrowser-" .. ffi.C.getpid() .. "-" .. math.floor(now()*1000)
    if not lfs.mkdir(base) then
        self.running=false
        Device.screen:setRotationMode(rotation)
        UIManager:show(InfoMessage:new{text=_("Cannot create KOBrowser session.")})
        return
    end
    os.execute("chmod 700 " .. quote(base))
    local env={
        KO_OWNER=ffi.C.getpid(), KO_SESSION=base, KO_ACTIVITY=base.."/active",
        KO_READER_FIFO=base.."/commands", KO_LAST_PAGE=base.."/last",
        KO_TURN=get("turn",0), KO_GAP=get("gap",6), KO_CYCLE=flag(get("cycle",true)),
        KO_FPS=get("fps",4), FBDEV_TOUCH_SWAP_XY=flag(Device.touch_switch_xy),
        FBDEV_TOUCH_MIRROR_X=flag(Device.touch_mirrored_x),
        FBDEV_TOUCH_MIRROR_Y=flag(Device.touch_mirrored_y),
    }
    if get("fullscreen",false) then env.KO_FULLSCREEN=1 end
    local cmd={}
    for k,v in pairs(env) do cmd[#cmd+1]=k.."="..quote(v) end
    local done=base.."/done"
    local state={started=now()}
    active=state
    local cover=Cover:new{send=function(key) return send(env.KO_READER_FIFO,key) end}
    UIManager:show(cover)
    UIManager:forceRePaint()
    local original=Device.onPowerEvent
    local override=rawget(Device,"onPowerEvent")
    local function stop()
        if state.stopping then return end
        state.stopping=now()
        cover.send("q")
    end
    -- Keep KOReader live for page keys and the cover. Let Chromium release
    -- its exclusive touch grab before KOReader shows the sleep screen.
    local function power(dev,ev)
        if active==state and state.stopping and ev=="Resume" then
            -- Cover was reopened during the shutdown handoff.
            state.reopen=true
            return
        end
        if active==state and not dev.screen_saver_mode and (ev=="Power" or ev=="Suspend") then
            state.reopen=false
            state.sleep=ev
            stop()
            return
        end
        return original(dev,ev)
    end
    Device.onPowerEvent=power
    local function finish()
        if active~=state then return end
        active=nil
        self.running=false
        if Device.onPowerEvent==power then Device.onPowerEvent=override end
        local last=read(env.KO_LAST_PAGE)
        if last and not last:match("^file:///") and not last:match("^https://") then last=nil end
        local status=tonumber(read(done))
        for _,file in ipairs({"last","done","commands","active","terminate","pid"}) do
            os.remove(base.."/"..file)
        end
        lfs.rmdir(base)
        UIManager:close(cover)
        if Device.screen:getRotationMode()~=rotation then Device.screen:setRotationMode(rotation) end
        UIManager:setDirty("all","full")
        if not state.sleep then os.remove(dir .. "/profile/current-reading.html") end
        if state.sleep then
            self.resume_article={url=last or url}
            if state.reopen then self:onResume() else original(Device,state.sleep) end
        elseif status and status~=0 then
            UIManager:show(InfoMessage:new{text=_("Chromium exited unexpectedly. See /tmp/kobrowser.log.")})
        end
    end
    local function poll()
        if active~=state then return end
        if lfs.attributes(done) then finish(); return end
        if lfs.attributes(env.KO_ACTIVITY) then
            os.remove(env.KO_ACTIVITY)
            UIManager.event_hook:execute("InputEvent")
        end
        if state.stopping then
            if now()-state.stopping>1.5 then mark(base.."/terminate")
            else cover.send("q") end
        end
        if not lfs.attributes(base.."/pid") and now()-state.started>15 then
            finish()
            return
        end
        UIManager:scheduleIn(0.25,poll)
    end
    os.execute("(" .. table.concat(cmd," ") .. " sh " .. quote(dir.."/run.sh")
        .. " run " .. quote(url or "") .. "; echo $? > " .. quote(done)
        .. ") </dev/null >/dev/null 2>&1 &")
    UIManager:scheduleIn(0.25,poll)
end

function Browser:onResume()
    local pending=self.resume_article
    if not pending then return end
    local function reopen()
        if self.resume_article~=pending or self.running or active then return end
        if Device.screen_saver_mode or Device.is_cover_closed then
            UIManager:scheduleIn(1,reopen)
            return
        end
        self.resume_article=nil
        self:launch(pending.url)
    end
    UIManager:scheduleIn(0.8,reopen)
end

function Browser:start(dir, url)
    if self.running or active then return end
    self.running = true
    local tmp = Device:isKindle() and "/var/tmp" or "/tmp"
    local done = tmp .. "/kobrowser.done"
    os.remove(done)

    -- Close menus first so they aren't the last thing left on screen.
    if self.ui.menu.onCloseFileManagerMenu then pcall(self.ui.menu.onCloseFileManagerMenu, self.ui.menu) end
    if self.ui.menu.onCloseReaderMenu then pcall(self.ui.menu.onCloseReaderMenu, self.ui.menu) end
    UIManager:flushSettings()

    -- The browser draws unrotated.
    local rotation = Device.screen:getRotationMode()
    if rotation ~= 0 then Device.screen:setRotationMode(0) end

    if Device:isKobo() then return self:readOnKobo(dir,url,rotation) end

    -- Let go of the touchscreen and buttons (KOReader grabs them exclusively).
    local paths = {}
    for path in pairs(Device.input.opened_devices or {}) do table.insert(paths, path) end
    Device.input:teardown()
    logger.info("browser: released input devices", table.concat(paths, " "))

    local env = string.format(
        "KO_PID=%d FBDEV_TOUCH_SWAP_XY=%d FBDEV_TOUCH_MIRROR_X=%d FBDEV_TOUCH_MIRROR_Y=%d",
        ffi.C.getpid(), flag(Device.touch_switch_xy),
        flag(Device.touch_mirrored_x), flag(Device.touch_mirrored_y))
    local arg = url and string.format(" '%s'", (url:gsub("'", "%%27"))) or ""
    os.execute(string.format("(%s sh '%s/run.sh' run%s; touch '%s') </dev/null >/dev/null 2>&1 &",
        env, dir, arg, done))

    local function poll()
        if not lfs.attributes(done, "mode") then
            UIManager:scheduleIn(0.5, poll)
            return
        end
        os.remove(done)
        for _, path in ipairs(paths) do
            local ok, err = pcall(Device.input.open, Device.input, path)
            if not ok then logger.warn("browser: reopening", path, "failed:", err) end
        end
        if rotation ~= 0 then Device.screen:setRotationMode(rotation) end
        self.running = false
        UIManager:setDirty("all", "full")
        logger.info("browser: back in KOReader")
    end
    UIManager:scheduleIn(1, poll)
end

return Browser
