-- LuaJIT test of the real launcher, no device or network needed.
local mock, settings, timers, files = {}, {}, {}, {}
local function nop() end
local function widget(t)
    function t:extend(opts) return widget(opts) end
    function t:new(data)
        local instance=setmetatable(data or {},{__index=self})
        if instance.init then instance:init() end
        return instance
    end
    return t
end
local pressed,rotation,slept,cover={},1,0,nil
local screen={getWidth=function() return 1264 end,getHeight=function() return 1680 end,
    getRotationMode=function() return rotation end,setRotationMode=function(_,r) rotation=r end}
local device={screen=screen,isKobo=function()return true end,isKindle=function()return false end,
    hasKeys=function()return true end,input={group={PgFwd={"RPgFwd"},PgBack={"RPgBack"}}},
    onPowerEvent=function()slept=slept+1 end}
local ui={show=function(_,w)cover=w end,close=nop,setDirty=nop,forceRePaint=nop,flushSettings=nop,
    scheduleIn=function(_,delay,f)table.insert(timers,f)end}
local function tick() table.remove(timers,1)() end
local root,launcher
mock["device"]=device
mock["ui/uimanager"]=ui
mock["libs/libkoreader-lfs"]={currentdir=function()return "/mnt/onboard/.adds/koreader" end,
    mkdir=function(p)root=p;return true end,rmdir=nop,
    attributes=function(p)return p:match("run.sh$") or files[p] end}
mock["ui/widget/container/widgetcontainer"]=widget({})
mock["ui/widget/container/inputcontainer"]=widget({})
mock["ui/geometry"]=widget({})
mock["ui/time"]={now=function()return 1 end,to_s=function(n)return n end}
mock["gettext"]=function(s)return s end
mock["ffi"]={cdef=nop,C={getpid=function()return 23 end,kob_open=function()return 6 end,
    kob_close=nop,kob_write=function(_,k)table.insert(pressed,k);return 1 end}}
G_reader_settings={readSetting=function(_,k,d)if settings[k]==nil then return d end return settings[k] end,
 saveSetting=function(_,k,v) settings[k]=v end}
local env=setmetatable({require=function(k)return mock[k] or {} end,
 os={execute=function(cmd)launcher=cmd;return 0 end,remove=nop},
 io={open=function(p)if files[p] then return {read=function()return files[p] end,close=nop} end end}}, {__index=_G})
local B=setfenv(assert(loadfile("package/koreader/plugins/kobrowser.koplugin/main.lua")),env)()
local b=setmetatable({path="plugins/kobrowser.koplugin",ui={menu={}}},{__index=B})
local menus={};b:addToMainMenu(menus)
local opts=menus.kobrowser.sub_item_table[4].sub_item_table
opts[1].sub_item_table[2].callback();opts[2].callback()
b:launch("file:///mnt/onboard/a%20b.html")
assert(rotation==0 and b.running and launcher:find("KO_TURN='1'") and launcher:find("KO_FULLSCREEN='1'"))
cover:onReaderNext();cover:onReaderPrevious();opts[6].callback();cover:onReaderNext()
assert(table.concat(pressed)=="npp")
device:onPowerEvent("Power");assert(slept==0 and pressed[4]=="q")
files[root.."/last"]="file:///mnt/onboard/last.html";files[root.."/done"]="0"
tick();assert(slept==1 and not b.running and rotation==1)
files={};b:onResume();tick();assert(b.running and launcher:find("last.html"))
files[root.."/done"]="0";tick();assert(not b.running and slept==1 and rotation==1)
b:onResume();assert(#timers==0)
print("Page keys, reversal, offline launch, guarded sleep, wake and exit passed")
