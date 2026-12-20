local helpers = require("UEHelpers")
local packs = {{"FT S1K-RR", {"Stock FT S1K-RR", "BMW S1000RR", "Suzuki GSX-R 1000", "Kawasaki ZX-10R 2021", "Honda CBR1000RR", "Kawasaki Ninja H2"}, {{"/Game/Bikes/S1000RR/SK_bike_s1000rr/SkeletalMeshes/SK_bike_s1000rr.SK_bike_s1000rr", "/Game/NightRide/Surface/SK_S1KBody.SK_S1KBody"}, {"/Game/Bikes/BMWBike/SK_bike_s1000rr/SkeletalMeshes/SK_bike_s1000rr.SK_bike_s1000rr", "/Game/NightRide/BMWBody/SK_S1KBody.SK_S1KBody"}, {"/Game/Bikes/GSXBike/SK_bike_s1000rr/SkeletalMeshes/SK_bike_s1000rr.SK_bike_s1000rr", "/Game/NightRide/GSXBody/SK_S1KBody.SK_S1KBody"}, {"/Game/Bikes/ZXKBike/SK_bike_s1000rr/SkeletalMeshes/SK_bike_s1000rr.SK_bike_s1000rr", "/Game/NightRide/ZXKBody/SK_S1KBody.SK_S1KBody"}, {"/Game/Bikes/CBKBike/SK_bike_s1000rr/SkeletalMeshes/SK_bike_s1000rr.SK_bike_s1000rr", "/Game/NightRide/CBKBody/SK_S1KBody.SK_S1KBody"}, {"/Game/Bikes/KH2Bike/SK_bike_s1000rr/SkeletalMeshes/SK_bike_s1000rr.SK_bike_s1000rr", "/Game/NightRide/KH2Body/SK_S1KBody.SK_S1KBody"}}}, {"FT Apex R", {"Stock FT Apex R", "Aprilia RSV4", "Ducati Panigale V4 R", "Yamaha YZF-R1"}, {{"/Game/Bikes/bike_r1/SK_bike_r1/SkeletalMeshes/SK_bike_r1.SK_bike_r1"}, {"/Game/Bikes/RSVBike/SK_bike_r1/SkeletalMeshes/SK_bike_r1.SK_bike_r1"}, {"/Game/Bikes/DVRBike/SK_bike_r1/SkeletalMeshes/SK_bike_r1.SK_bike_r1"}, {"/Game/Bikes/YR1Bike/SK_bike_r1/SkeletalMeshes/SK_bike_r1.SK_bike_r1"}}}, {"FT 600 RR", {"Stock FT 600 RR", "Honda CBR600RR 2021", "Yamaha YZF-R6", "Suzuki GSX-R750"}, {{"/Game/Bikes/bike_ft600/SK_bike_ft600/SkeletalMeshes/SK_bike_ft600.SK_bike_ft600"}, {"/Game/Bikes/H6RSixPack/SK_bike_ft600/SkeletalMeshes/SK_bike_ft600.SK_bike_ft600"}, {"/Game/Bikes/YR6SixPack/SK_bike_ft600/SkeletalMeshes/SK_bike_ft600.SK_bike_ft600"}, {"/Game/Bikes/G75SixPack/SK_bike_ft600/SkeletalMeshes/SK_bike_ft600.SK_bike_ft600"}}}}
local known, choices = {}, {1,1,1}
for group,pack in ipairs(packs) do
    for i,variants in ipairs(pack[3]) do
        for j,path in ipairs(variants) do known[path:lower()]={i,j,group} end
    end
end
local current,labels,paths=nil,{},{}
local request
local open, selected, applied, active = false,1,1,false
local widget, text, viewport, message
local hidden, failed = {},{}
local function log(s) print("[FTGarage] "..tostring(s).."\n") end
local function valid(o) return o and o:IsValid() end
local function pathof(o) return valid(o) and o:GetFullName():match("(/[Gg][Aa][Mm][Ee]/[^%s']+)") or "" end
local function load(path)
    local obj = StaticFindObject(path)
    if valid(obj) then return obj end
    local ok,result = pcall(function()
        local k=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local soft=k:Conv_SoftObjPathToSoftObjRef(k:MakeSoftObjectPath(path))
        return k:LoadAsset_Blocking(soft)
    end)
    if ok and valid(result) then return result end
    log("Soft load "..path.." "..tostring(result))
    return LoadAsset(path)
end
local function basicDraw()
    if not open then return end
    local lines={"  "..(current and packs[current][1] or "FT GARAGE").."    /    MODEL SELECT     ",""}
    for i,v in ipairs(labels) do
        lines[#lines+1]=(i==selected and "  >  " or "      ")..i.."    "..v.."   "
    end
    lines[#lines+1]=""
    lines[#lines+1]=current and ("  F6 close    /    1 - "..#labels.." select   ") or "  F6 close"
    lines[#lines+1]="  "..(message or "Choose a model").."   "
    if not valid(widget) or not valid(viewport) then
        viewport=FindFirstOf("GameViewportSubsystem")
        assert(valid(viewport),"No viewport subsystem")
        local outer=helpers.GetGameInstance()
        text=StaticConstructObject(StaticFindObject("/Script/UMG.TextBlock"),outer)
        assert(valid(text),"No text widget")
        pcall(function() text:SetShadowOffset({X=2,Y=2})
            text:SetShadowColorAndOpacity({R=0,G=0,B=0,A=1}) end)
        local root=text
        pcall(function()
            local border=StaticConstructObject(StaticFindObject("/Script/UMG.Border"),outer)
            border:SetBrushColor({R=.009,G=.016,B=.028,A=.96})
            border:SetPadding({Left=16,Top=14,Right=16,Bottom=14})
            border:SetContent(text)
            root=border
        end)
        root:SetVisibility(3)
        text:SetText(FText(table.concat(lines,"\n")))
        local slot={Anchors={Minimum={X=.04,Y=.16},Maximum={X=.04,Y=.16}},
            Offsets={Left=0,Top=0,Right=550,Bottom=490},Alignment={X=0,Y=0},
            ZOrder=9999,bAutoSize=true,bAutoRemoveOnWorldRemoved=true}
        assert(viewport:AddWidget(root,slot),"Viewport rejected menu")
        widget=root
    else
        text:SetText(FText(table.concat(lines,"\n")))
    end
end
local rows,groupUI={},nil
local cursorOwner,oldCursor
local function cursor(show)
    if show then
        if cursorOwner or not helpers.GetPlayerController then return end
        local pc=helpers.GetPlayerController()
        if not valid(pc) then return end
        oldCursor=pc.bShowMouseCursor
        cursorOwner=pc
        pc.bShowMouseCursor=true
        if oldCursor==false then
            StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_GameAndUIEx(pc,nil,0,false,false)
        end
    elseif cursorOwner then
        local pc=cursorOwner
        cursorOwner=nil
        if valid(pc) and oldCursor==false then
            pc.bShowMouseCursor=false
            StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_GameOnly(pc,false)
        end
    end
end
local function makeUI(class)
    local obj=StaticConstructObject(StaticFindObject("/Script/UMG."..class),helpers.GetGameInstance())
    assert(valid(obj),class.." unavailable")
    return obj
end
local function caption(str)
    local t=makeUI("TextBlock")
    t:SetText(FText(str))
    pcall(function() local f=t.Font; f.Size=13; t:SetFont(f) end)
    t:SetVisibility(3)
    return t
end
local function card(i)
    local lib=StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
    local file="bike"..current.."_"..i..".png"
    local path="ue4ss/Mods/FTGarage/Scripts/"..file
    pcall(function()
        local src=debug.getinfo(1,"S").source:gsub("^@",""):gsub("\\","/")
        local dir=src:match("^(.*[/])main%.lua$")
        if dir then path=dir..file end
    end)
    local tex=lib:ImportFileAsTexture2D(helpers.GetWorld(),path)
    assert(valid(tex),"Preview unavailable "..path)
    local pic=makeUI("Image")
    pic:SetBrushFromTexture(tex,false)
    pic:SetVisibility(3)
    return pic
end
local function paintRows()
    for i,row in pairs(rows) do
        local button=row.button
        local over=button:IsHovered()==true
        local style=over and 1 or (i==selected and 2 or 3)
        if row.style~=style then
            row.style=style
            local color=({{R=.12,G=.41,B=.56,A=1},{R=.06,G=.73,B=.98,A=1},{R=.026,G=.045,B=.078,A=1}})[style]
            row.edge:SetBrushColor(color)
            button:SetBackgroundColor(color)
        end
    end
end
-- The optional launcher writes only a numeric release tag. No network calls from Lua.
local updateVersion
local function updateFile(file,mode)
    local src=debug.getinfo(1,"S").source:gsub("^@",""):gsub("\\","/")
    local dir=src:match("^(.*[/])main%.lua$") or "ue4ss/Mods/FTGarage/Scripts/"
    return io.open(dir..file,mode)
end
local function readOffer()
    local f=updateFile("F6.offer","r")
    if not f then return end
    local v=tonumber(f:read("*l"));f:close()
    if v and v>2 and v<1000000 and v%1==0 then return v end
end
local function draw()
    if not open then return end
    if not current or not labels[selected] then
        if groupUI then widget:RemoveFromParent();widget=nil;groupUI=nil;rows={} end
        return basicDraw()
    end
    if groupUI==current and valid(widget) then
        paintRows()
        return
    end
    if valid(widget) then widget:RemoveFromParent() end
    widget=nil;rows={};groupUI=nil
    local ok,err=pcall(function()
        viewport=FindFirstOf("GameViewportSubsystem")
        local stack=makeUI("VerticalBox")
        local function row(i,content,h)
            local edge=makeUI("Border")
            edge:SetPadding({Left=4,Right=1,Top=1,Bottom=1})
            local btn=makeUI("Button")
            local inside=btn:SetContent(content)
            if inside and type(inside)~="boolean" and valid(inside) then
                inside:SetPadding({Left=0,Top=0,Right=0,Bottom=0})
                inside:SetHorizontalAlignment(0)
                inside:SetVerticalAlignment(0)
            end
            edge:SetContent(btn)
            local box=makeUI("SizeBox")
            box:SetWidthOverride(273);box:SetHeightOverride(h)
            box:SetContent(edge)
            stack:AddChildToVerticalBox(box)
            rows[i]={button=btn,edge=edge}
        end
        row(0,caption("   F6    GARAGE                 CLOSE   Ã—"),34)
        for i,name in ipairs(labels) do
            local loaded,image=pcall(card,i)
            if not loaded then
                if i==1 then log("Card fallback "..tostring(image)) end
                image=caption("   "..i.."    "..name)
            end
            row(i,image,50)
        end
        if updateVersion then
            row(-1,caption("   Update to v"..updateVersion.." after exit"),36)
        end
        paintRows()
        local slot={Anchors={Minimum={X=.025,Y=.14},Maximum={X=.025,Y=.14}},
            Offsets={Left=0,Top=0,Right=273,Bottom=34+#labels*50+(updateVersion and 36 or 0)},Alignment={X=0,Y=0},
            ZOrder=9999,bAutoSize=false,bAutoRemoveOnWorldRemoved=true}
        assert(viewport:AddWidget(stack,slot),"Menu rejected")
        widget=stack;groupUI=current
        pcall(cursor,true)
        log("Mouse menu ready")
    end)
    if not ok then rows={};log("Menu fallback "..tostring(err));basicDraw() end
end

local function close()
    rows={};groupUI=nil;pcall(cursor,false)
    open=false
    if valid(widget) then widget:RemoveFromParent() end
    widget=nil
    text=nil
end
local function accessory(c)
    local name=pathof(c.StaticMesh):lower():match("([^/]+)%.")
    if not name then return false end
    if name:match("^sm_s1k_") then
        local part=name:sub(8)
        return part=="fairing_l" or part=="fairing_r" or part=="belly" or part=="tail"
    end
    if name:match("^sm_brk_") then
        local part=name:sub(8)
        return part=="tail" or part=="nose" or part=="screen" or part=="fender" or
               part=="fairing_l" or part=="fairing_r" or part=="belly"
    end
    return name=="sm_screen_db" or name:match("^sm_rr_seat") or
        name:match("^sm_rr_fulltank_") or name:match("^sm_rr_halftank_")
end
local signalParts={}
local function signalPart(c)
    local name=c:GetFullName():lower()
    if name:find("indicator",1,true) or name:find("blinker",1,true) or name:find("turnsignal",1,true) then return true end
    local path=c.StaticMesh:GetFullName():lower()
    if not path:find("/engine/basicshapes/",1,true) then return false end
    if not (path:match("/sphere%.") or path:match("/cylinder%.") or path:match("/cube%.")) then return false end
    local p=c.RelativeLocation
    local scale=c.RelativeScale3D
    local x,y,z=p.X,math.abs(p.Y),p.Z
    local extent=math.max(math.abs(scale.X),math.abs(scale.Y),math.abs(scale.Z))
    return extent<.19 and x< -59 and x> -123 and y>4 and y<32 and z>62 and z<112
end
local function signalVisibility(owners)
    for addr,entry in pairs(signalParts) do
        local c=entry[1]
        if not valid(c) or not valid(c.StaticMesh) or c.StaticMesh:GetFullName()~=entry[3] then signalParts[addr]=nil
        elseif owners[entry[2]] then
            if selected==1 then
                c:SetVisibility(true,false)
                signalParts[addr]=nil
            elseif c:IsVisible() then c:SetVisibility(false,false) end
        end
    end
end
local function checkSignal(c,owners)
    local owner=c:GetOwner()
    if not valid(owner) or not owners[owner:GetFullName()] or not c:IsVisible() then return end
    if not signalPart(c) then return end
    signalParts[c:GetAddress()]={c,owner:GetFullName(),c.StaticMesh:GetFullName()}
    c:SetVisibility(false,false)
    log("Hidden indicator "..c:GetFullName().." "..pathof(c.StaticMesh))
end

local function panels(owners)
    for address,entry in pairs(hidden) do
        local c=entry[1]
        if not valid(c) then hidden[address]=nil
        elseif selected==1 and owners[entry[2]] then
            if pathof(c.StaticMesh)==entry[3] then c:SetVisibility(true,false) end
            hidden[address]=nil
        end
    end
    if selected==1 then return end
    for _,c in ipairs(FindAllOf("StaticMeshComponent") or {}) do
        if valid(c) and not accessory(c) then pcall(checkSignal,c,owners) end
        if valid(c) and accessory(c) then
            local owner=c:GetOwner()
            if valid(owner) and owners[owner:GetFullName()] and c:IsVisible() then
                hidden[c:GetAddress()]={c,owner:GetFullName(),pathof(c.StaticMesh)}
                c:SetVisibility(false,false)
            end
        end
    end
end
local function safe(fn)
    local ok,v=pcall(fn)
    if ok then return v end
end
local function id(o)
    local a=safe(function() return o:GetAddress() end)
    return type(a)=="number" and a or o
end
local function asset(c)
    for _,fn in ipairs({
        function() return c:GetSkinnedAsset() end,
        function() return c:GetSkeletalMeshAsset() end,
        function() return c.SkeletalMeshAsset end,
        function() return c.SkeletalMesh end
    }) do
        local o=safe(fn)
        if o and safe(function() return o:IsValid() end) then return o end
    end
end
local function identify(o)
    if not valid(o) then return end
    local p=pathof(o):lower()
    if known[p] then return known[p] end
    local outer=safe(function() return o:GetOuter():GetFName():ToString():lower() end)
    local name=safe(function() return o:GetFName():ToString():lower() end)
    if outer and name and known[outer.."."..name] then return known[outer.."."..name] end
    for key,ref in pairs(known) do
        if p==key:match("^([^%.]+)") then return ref end
    end
end
local function assign(c,target)
    local function same()
        local result=asset(c)
        return valid(result) and (id(result)==id(target) or
            (identify(target) and identify(result)==identify(target)))
    end
    local ok,err=pcall(function() c:SetSkinnedAssetAndUpdate(target,true) end)
    if not same() then
        log("Skinned setter did not apply: "..tostring(err))
        c:SetSkeletalMeshAsset(target)
    end
    assert(same(),"Mesh readback mismatch on "..c:GetFullName())
end
local centers={{{67.35, 80.9}, {75.02, 75.25}, {80.61, 77.45}, {79.09, 73.73}, {76.16, 78.08}, {80.16, 75.25}}, {{80.93, 76.36}, {78.75, 73.79}, {77.49, 72.7}, {72.37, 71.15}}, {{80.55, 69.63}, {76.6, 77.53}, {76.41, 71.7}, {83.42, 79.83}}}
-- Native beam only. Keep the original aim, brightness, switch and brake logic.
local beamHome={}
local function fitBeam(pawn,mesh)
    local lamp=safe(function() return pawn.Headlight end)
    if not lamp or not safe(function() return lamp:IsValid() end) then
        local cls=StaticFindObject("/Script/Engine.SpotLightComponent")
        if valid(cls) then lamp=pawn:GetComponentByClass(cls) end
    end
    if not valid(lamp) or lamp:GetFName():ToString():lower()~="headlight" then return end
    local idlamp=id(lamp)
    local key=pawn:GetFullName()
    local old=beamHome[idlamp]
    if old and old.key~=key then old=nil;beamHome[idlamp]=nil end
    if selected==1 and not old then return end
    local loc=lamp.RelativeLocation
    if not old then
        local parent=lamp:GetAttachParent()
        if not valid(parent) then return end
        local socket=lamp:GetAttachSocketName():ToString()
        if socket~="None" and socket~="" then return end
        local base=centers[current][1]
        if math.abs(loc.X-base[1])>30 or math.abs(loc.Y)>20 or math.abs(loc.Z-base[2])>30 then
            log("Kept game-controlled headlight offset")
            return
        end
        old={X=loc.X,Y=loc.Y,Z=loc.Z,key=key}
        beamHome[idlamp]=old
    end
    local home,fit=centers[current][1],centers[current][selected]
    local dest={X=old.X+fit[1]-home[1],Y=old.Y,Z=old.Z+fit[2]-home[2]}
    lamp:K2_SetRelativeLocation(dest,false,{},true)
    if selected==1 then beamHome[idlamp]=nil end
    log("Beam mount updated for "..labels[selected])
end

local trace=true
local tailState={}
local function tailColor(mesh)
    local slot=({43,58,64})[current]
    local key=mesh:GetFullName()
    local state=tailState[key]
    if selected==1 and not state then return end
    local mat=mesh:GetMaterial(slot)
    if not valid(mat) then return end
    local base=FName("BaseColorFactor")
    local glow=FName("EmissiveFactor")
    local function read(mid,param)
        local v=mid:K2_GetVectorParameterValue(param)
        return {R=v.R,G=v.G,B=v.B,A=v.A}
    end
    if state and (state.slot~=slot or state.addr~=id(mat)) then
        state=nil
        tailState[key]=nil
    end
    if selected==1 then
        if not state then return end
        if state.created and valid(state.original) then
            mesh:SetMaterial(slot,state.original)
        else
            mat:SetVectorParameterValue(base,state.base)
            mat:SetVectorParameterValue(glow,state.glow)
        end
        tailState[key]=nil
        log("Restored stock tail material")
        return
    end
    if state then
        local v=read(mat,glow)
        local color=read(mat,base)
        if v.G==0 and v.B==0 and color.G==0 and color.B==0 then return end
    end
    if not state then
        local src=mat
        local created=not mat:GetFullName():find("MaterialInstanceDynamic",1,true)
        if created then
            mat=mesh:CreateDynamicMaterialInstance(slot,src,FName("None"))
            assert(valid(mat),"Cannot create rear light material")
        end
        state={slot=slot,addr=id(mat),created=created,original=src,base=read(mat,base),glow=read(mat,glow)}
        tailState[key]=state
        log("Red tail slot "..slot.." on "..labels[selected].." from "..src:GetFullName())
    end
    -- Leave the game's emissive strength and brake state alone.
    local v=read(mat,glow)
    local peak=math.max(v.R,v.G,v.B)
    if peak<0.001 and state.created then peak=0.55 end
    mat:SetVectorParameterValue(base,{R=0.48,G=0,B=0,A=1})
    mat:SetVectorParameterValue(glow,{R=peak,G=0,B=0,A=1})
end

local glassOptions={
    {"ft.ScreenHazeFix",1},{"ft.ScreenGrime",0},{"ft.ScreenScratch",0},{"ft.ScreenWear",0}
}
local cleanActive=false
local function clearGlass(world,custom)
    if not valid(world) or custom==cleanActive then return end
    local lib=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    if not valid(lib) then return end
    for _,entry in ipairs(glassOptions) do
        local key=entry[1]
        local function read()
            if key=="ft.ScreenHazeFix" or key=="ft.ScreenGrime" then return lib:GetConsoleVariableIntValue(key) end
            return lib:GetConsoleVariableFloatValue(key)
        end
        local value=read()
        if type(value)=="number" then
            if custom and entry[3]==nil then entry[3]=value end
            local target=custom and entry[2] or entry[3]
            if target~=nil and math.abs(value-target)>.00001 then
                lib:ExecuteConsoleCommand(world,key.." "..string.format("%.9g",target),nil)
                value=read()
                log(key.." requested "..target.." actual "..tostring(value))
            end
            if not custom and value==target then entry[3]=nil end
        end
    end
    cleanActive=custom
end
local priorIndicators=nil
local moved=false
local function syncIndicators(world,custom)
    if not valid(world) or (not custom and priorIndicators==nil) then return end
    local lib=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    if not valid(lib) then return end
    if custom~=moved then
        local cmd=custom and 'ft.IndPos "2 1 46 1 1 46"' or 'ft.IndPos ""'
        lib:ExecuteConsoleCommand(world,cmd,nil)
        moved=custom
        log("Indicator mounts "..(custom and "recessed" or "reset"))
    end
    local now=safe(function() return lib:GetConsoleVariableIntValue("ft.Indicators") end)
    if custom and priorIndicators==nil then
        priorIndicators=type(now)=="number" and now or 1
    end
    local target=custom and 0 or priorIndicators
    if now~=target then
        lib:ExecuteConsoleCommand(world,"ft.Indicators "..target,nil)
        local actual=safe(function() return lib:GetConsoleVariableIntValue("ft.Indicators") end)
        log("ft.Indicators requested "..target.." read back "..tostring(actual))
        if type(actual)=="number" and actual~=target then return end
    end
    if not custom then priorIndicators=nil end
end

-- Only operate on the already verified BikeMesh. Store no component references.
local decalState={}
local function bikeDecals(c,custom)
    local key=c:GetFullName().."@"..tostring(id(c))
    local state=decalState[key]
    if not custom and not state then return end
    local value=safe(function() return c.bReceivesDecals end)
    if custom then
        if state and value~=true then return end
        if not state then
            state={prior=value~=false}
            decalState[key]=state
        end
        if value==false then return end
    end
    local target=not custom and state.prior or false
    if value~=target then
        c:SetReceivesDecals(target)
        local after=safe(function() return c.bReceivesDecals end)
        log("BikeMesh decals requested "..tostring(target).." read back "..tostring(after))
        if type(after)=="boolean" and after~=target then return end
    end
    if not custom then decalState[key]=nil end
end

local lastPaintCheck = ""
-- Only the local bike's procedural windscreen. No persistent component handles.
local screenState={}
local function fittedGlass(owners)
    if selected==1 and not next(screenState) then return end
    local slot=current==1 and 15 or 54
    local function process(c)
        if valid(c) then
            local owner=c:GetOwner()
            local name=valid(owner) and owner:GetFullName()
            local pair=owners[name]
            if pair and c:GetNumMaterials()==1 then
                local mat=c:GetMaterial(0)
                local materialName=valid(mat) and mat:GetFullName():lower() or ""
                if materialName:find("mid_m_ft_windscreen_",1,true) or materialName:match("/glass/m_ft_windscreen%.m_ft_windscreen$") then
                    local body=pair[2]
                    local key=name.."@"..tostring(id(body))
                    local state=screenState[key]
                    if state and (selected==1 or state.slot~=slot) then
                        local original=StaticFindObject(state.path)
                        if valid(original) then body:SetMaterial(state.slot,original) end
                        if state.visible then c:SetVisibility(true,false) end
                        if state.section then c:SetMeshSectionVisible(0,true) end
                        screenState[key]=nil
                        state=nil
                    end
                    if selected~=1 then
                        local active=body:GetMaterial(slot)
                        if not valid(active) then return end
                        local section=safe(function() return c:IsMeshSectionVisible(0) end)
                        if state and not c:IsVisible() and not section and id(active)==id(mat) then return end
                        if not state then
                            local path=active:GetFullName():match("^[^ ]+ (.+)$")
                            state={slot=slot,path=path,visible=c:IsVisible(),section=safe(function()return c:IsMeshSectionVisible(0) end)}
                            screenState[key]=state
                        end
                        if id(active)~=id(mat) then body:SetMaterial(slot,mat) end
                        assert(id(body:GetMaterial(slot))==id(mat),"Tint assignment failed")
                        if c:IsVisible() then c:SetVisibility(false,false) end
                        if section then c:SetMeshSectionVisible(0,false) end
                        log("Fitted screen "..slot.." procedural visible="..tostring(c:IsVisible()))
                    end
                end
            end
        end
    end
    for _,c in ipairs(FindAllOf("ProceduralMeshComponent") or {}) do process(c) end
end
local function apply()
    local world=safe(helpers.GetWorld)
    local prefix=valid(world) and world:GetFullName() or "preview"
    local found,owners,changes=0,{},{}
    local seen,scanned={},0
    local pending=request
    request=nil
    local function inspect(c)
        if not valid(c) or seen[id(c)] then return end
        seen[id(c)]=true
        local full=c:GetFullName()
        if not full:match("%.BikeMesh$") or full:find("Default__",1,true) or full:find("TrafficManager",1,true) then return end
        local owner=safe(function() return c:GetOwner() end)
        if not valid(owner) then return end
        local oname=owner:GetFullName()
        if not oname:find("BikePawn",1,true) or oname:find("Default__",1,true) then return end
        if safe(function() return owner:IsPlayerControlled() and not owner:IsLocallyControlled() end) then return end
        local obj=asset(c)
        if not valid(obj) then return end
        scanned=scanned+1
        local ref=identify(obj)
        if trace then log("Bike "..full.." -> "..obj:GetFullName()) end
        if not ref then return end
        if found==0 then
            local g=ref[3]
            if current~=g then failed={} end
            current=g
            labels,paths=packs[g][2],packs[g][3]
            applied=ref[1]
            selected=(pending and labels[pending]) and pending or choices[g]
        elseif current~=ref[3] then return end
        found=found+1
        owners[oname]={owner,c}
        if ref[1]~=selected then
            local path=paths[selected][ref[2]]
            local target=load(path)
            assert(valid(target) and identify(target)==known[path:lower()],"Could not load "..path)
            changes[#changes+1]={c,target,path,obj}
        end
    end
    local cls=StaticFindObject("/Script/Engine.SkinnedMeshComponent")
    for _,pawn in ipairs(FindAllOf("BikePawn") or {}) do
        if valid(pawn) and not pawn:GetFullName():find("Default__",1,true) then
            local direct=safe(function() return pawn.BikeMesh end)
            if safe(function() return direct:IsValid() end) then inspect(direct) end
            if valid(cls) then
                local comp=safe(function() return pawn:GetComponentByClass(cls) end)
                if safe(function() return comp:IsValid() end) then inspect(comp) end
            end
        end
    end
    if found==0 then
    for _,typ in ipairs({"PoseableMeshComponent","SkeletalMeshComponent","SkinnedMeshComponent"}) do
        for _,c in ipairs(FindAllOf(typ) or {}) do inspect(c) end
    end
    end
    if trace or #changes>0 then
        log(("Scan %s | %d meshes, %d bikes, %d changes"):format(prefix,scanned,found,#changes))
    end
    trace=false
    local done=0
    local ok,err=pcall(function()
        for i,v in ipairs(changes) do
            done=i
            assign(v[1],v[2])
            log("Verified "..v[1]:GetFullName().." -> "..v[3])
        end
    end)
    if not ok then
        for i=done,1,-1 do local v=changes[i];pcall(assign,v[1],v[4]) end
        error(err)
    end
    if found>0 then
        pcall(signalVisibility,owners)
        pcall(clearGlass,world,selected~=1)
        local synced,issue=pcall(syncIndicators,world,selected~=1)
        if not synced then log("Indicator setting: "..tostring(issue)) end
        local mark=prefix..current..selected..(next(owners) or "")
        for _,pair in pairs(owners) do
            local success,reason=pcall(bikeDecals,pair[2],selected~=1)
            if not success and not failed[mark] then log("Bike decal setting unavailable "..tostring(reason)) end
            if selected~=1 and lastPaintCheck~=mark then
                lastPaintCheck=mark
                local c=pair[2]
                local slot=current==1 and 41 or 43
                local result=safe(function()
                    local mat=c:GetMaterial(slot)
                    local name=mat:GetFullName()
                    local parent=safe(function() return mat.Parent:GetFullName() end)
                    return name.." parent="..tostring(parent)
                end)
                log("Paint "..tostring(selected).." slot="..slot.." "..tostring(result))
            end
            local ok,why=pcall(tailColor,pair[2])
            if not ok and not failed[mark] then log("Tail material: "..tostring(why)) end
        end
        -- The game may create or rebuild the screen after the mesh swap.
        if selected~=1 or next(screenState) then
            local glassOK,detail=pcall(fittedGlass,owners)
            if not glassOK and not failed[mark] then log("Screen update "..tostring(detail)) end
        end
        if #changes>0 or applied~=selected or not failed[mark] then
            for _,pair in pairs(owners) do
                local ok,why=pcall(fitBeam,pair[1],pair[2])
                if not ok then log("Kept default beam mount: "..tostring(why)) end
            end
            local good,why=pcall(panels,owners)
            if not good then log("Panel update: "..tostring(why)) end
            failed[mark]=true
        end
        choices[current]=selected
        applied=selected
        message="Active   /   "..labels[selected]
        active=choices[1]~=1 or choices[2]~=1 or choices[3]~=1
    else
        current=nil; labels={}
        message="Select S1K-RR, Apex R or 600 RR"
    end
end

local function refresh()
    local ok,e=pcall(apply)
    if not ok then
        log(e)
        active=false
        selected=applied
        if current then choices[current]=applied end
        message="Switch failed   /   See UE4SS.log"
    end
    if open then local ok,e=pcall(draw);if not ok then log(e) end end
end
local function bind(key,fn)
    RegisterKeyBind(key,function()
        ExecuteInGameThread(function()
            local ok,e=pcall(fn)
            if not ok then log(e) end
        end)
    end)
end
local lastPressed=nil
local function clickRow(i)
    if i==-1 and updateVersion then
        local ok=pcall(function()
            local f=assert(updateFile("F6.accept","w"))
            f:write(tostring(updateVersion));f:close()
        end)
        log(ok and "Update requested after exit" or "Use the launcher to update")
        close();return
    end
    if i==0 then close();return end
    if not open or not labels[i] then return end
    request=i;trace=true;failed={}
    refresh()
end
local function pointer(down)
    if not open or not groupUI or not valid(widget) then lastPressed=nil;return end
    paintRows()
    for i,row in pairs(rows) do
        if row.button:IsPressed()==true or (down and row.button:IsHovered()==true) then
            if lastPressed~=i then lastPressed=i;clickRow(i) end
            return
        end
    end
    lastPressed=nil
end
local queued=false
LoopAsync(30,function()
    if open and groupUI and not queued then
        queued=true
        ExecuteInGameThread(function() queued=false;pcall(pointer,false) end)
    end
    return false
end)
if Key.LEFT_MOUSE_BUTTON then
    pcall(bind,Key.LEFT_MOUSE_BUTTON,function() pointer(true) end)
end

bind(Key.F6,function()
    if open then close() else
        local ok,v=pcall(readOffer)
        updateVersion=ok and v or nil
        open=true
        trace=true
        log("Menu opened")
        refresh()
    end
end)
for i,key in ipairs({Key.ONE,Key.TWO,Key.THREE,Key.FOUR,Key.FIVE,Key.SIX}) do
    bind(key,function()
        if not open then return end
        request=i
        trace=true
        failed={}
        log("Requested "..i)
        refresh()
    end)
end
LoopAsync(1250,function()
    if active or open then
        ExecuteInGameThread(function() if active or open then refresh() end end)
    end
    return false
end)
log("Ready v2   F6 / model select")



