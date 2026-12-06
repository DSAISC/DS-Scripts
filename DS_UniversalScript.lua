local Players,TweenService,UserInputService,RunService,StarterGui,Lighting,HttpService,Stats=game:GetService("Players"),game:GetService("TweenService"),game:GetService("UserInputService"),game:GetService("RunService"),game:GetService("StarterGui"),game:GetService("Lighting"),game:GetService("HttpService"),game:GetService("Stats")
local LP=Players.LocalPlayer
local PG=LP:WaitForChild("PlayerGui")
local CAM=workspace.CurrentCamera
local UD=UDim2

local Persist={}
local PERSIST_FILE="VoidV4_Config.json"
local _store=nil
local function fileOK() return type(writefile)=="function" and type(readfile)=="function" and type(isfile)=="function" end
local function tryDecode(s)
    if type(s)~="string" or s=="" then return nil end
    local ok,t=pcall(function() return HttpService:JSONDecode(s) end)
    if ok and type(t)=="table" then return t end
    return nil
end
local function loadStore()
    if _store then return _store end
    local d={}
    local src={}
    if fileOK() then
        local ok,raw=pcall(function() if isfile(PERSIST_FILE) then return readfile(PERSIST_FILE) end end)
        local p=ok and tryDecode(raw)
        if p then src[#src+1]=p end
    end
    local okA,a=pcall(function() return LP:GetAttribute("VoidPersist") end)
    local pA=okA and tryDecode(a)
    if pA then src[#src+1]=pA end
    if type(_G.VoidPersist)=="table" then src[#src+1]=_G.VoidPersist end
    for _,s in ipairs(src) do for k,v in pairs(s) do if d[k]==nil then d[k]=v end end end
    _store=d
    return d
end
function Persist.get(k,def)
    local d=loadStore()
    if d[k]~=nil then return d[k] end
    return def
end
function Persist.set(k,v)
    local d=loadStore()
    d[k]=v
    _G.VoidPersist=_G.VoidPersist or {}
    _G.VoidPersist[k]=v
    local ok,js=pcall(function() return HttpService:JSONEncode(d) end)
    if ok and type(js)=="string" then
        pcall(function() LP:SetAttribute("VoidPersist",js) end)
        if fileOK() then pcall(function() writefile(PERSIST_FILE,js) end) end
    end
end
function Persist.flush()
    local d=loadStore()
    local ok,js=pcall(function() return HttpService:JSONEncode(d) end)
    if ok and type(js)=="string" then
        pcall(function() LP:SetAttribute("VoidPersist",js) end)
        if fileOK() then pcall(function() writefile(PERSIST_FILE,js) end) end
    end
end
function Persist.clear()
    _store={}
    _G.VoidPersist={}
    pcall(function() LP:SetAttribute("VoidPersist","{}") end)
    if fileOK() then pcall(function() writefile(PERSIST_FILE,"{}") end) end
end

local totalBase=tonumber(Persist.get("TotalSeconds",0)) or 0
local sessionStart=tick()
local function getTotalElapsed() return totalBase+(tick()-sessionStart) end
local function resetElapsed() totalBase=0 sessionStart=tick() Persist.set("TotalSeconds",0) end
local function saveElapsed() Persist.set("TotalSeconds",getTotalElapsed()) end

local UI_STYLE=Persist.get("UIStyle","zvm")
local LOAD_SCREEN=Persist.get("LoadScreenEnabled",true)
local UI_LOCALE=Persist.get("UILocale","en")
local BG_ENABLED=Persist.get("ZvmBackgroundEnabled",false)
local HINT_SHOWN=Persist.get("FitHintShown",false)
local THEME_NAME=Persist.get("ZvmTheme","purple")
local ONBOARDING_SHOWN=Persist.get("OnboardingShown",false)

local C={
    Void=Color3.fromRGB(6,2,16),
    Bg=Color3.fromRGB(14,5,28),
    Panel=Color3.fromRGB(24,12,45),
    Panel2=Color3.fromRGB(38,20,65),
    Line=Color3.fromRGB(70,40,110),
    Cyan=Color3.fromRGB(180,100,255),
    Purple=Color3.fromRGB(110,50,200),
    Green=Color3.fromRGB(160,220,255),
    Red=Color3.fromRGB(255,70,120),
    Text=Color3.fromRGB(230,215,255),
    Dim=Color3.fromRGB(140,110,180),
    BarBg=Color3.fromRGB(20,20,25),
}
local BASE_JUMP=50
local baseSpeed,lastSetSpeed=16,16
local speedToggleDesc
local spectateTarget,followTarget,spectateSetOn,followSetOn

local State={
    NoclipEnabled=false,
    InfiniteJumpEnabled=false,
    SpeedEnabled=false,
    JumpEnabled=false,
    ESPHighlightEnabled=false,
    ESPNameEnabled=false,
    ESPHealthEnabled=false,
    InstantInteractEnabled=false,
    PromptESPEnabled=false,
    RemoveFogEnabled=false,
    NightVisionEnabled=false,
    HitboxEnabled=false,
    SpeedMultiplier=1,
    CustomJump=50,
    HitboxSize=10,
    HitboxTransparency=0.7,
    HitboxColor=Color3.fromRGB(255,215,0),
    LoadScreenEnabled=LOAD_SCREEN,
    AntiDecayEnabled=false,
    PerfMonitorEnabled=false,
}
local ESPObjects,PromptESPObjects={},{}
local infJumpConn,instantConn,promptConn,hitboxConn,noclipConn
local HitboxOrig=setmetatable({},{__mode="k"})

local function new(c,p)
    local i=Instance.new(c)
    local pt
    for k,v in pairs(p or {}) do
        if k=="Parent" then pt=v else i[k]=v end
    end
    if pt then i.Parent=pt end
    return i
end
local function corner(p,r) return new("UICorner",{CornerRadius=UDim.new(0,r),Parent=p}) end
local function stroke(p,c,t,tr) return new("UIStroke",{Color=c,Thickness=t or 1,Transparency=tr or 0,ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Parent=p}) end
local function grad(p,a,b,r) return new("UIGradient",{Color=ColorSequence.new(a,b),Rotation=r or 0,Parent=p}) end
local function tw(i,d,p,s,dr)
    local t=TweenService:Create(i,TweenInfo.new(d,s or Enum.EasingStyle.Quad,dr or Enum.EasingDirection.Out),p)
    t:Play()
    return t
end
local function hex(n)
    local s=""
    for _=1,n do s=s..string.format("%X",math.random(0,15)) end
    return s
end
local function techCorners(parent,color,len,thick,trans)
    for _,s in ipairs({{0,0,len,thick},{0,0,thick,len},{1,0,len,thick},{1,0,thick,len},{0,1,len,thick},{0,1,thick,len},{1,1,len,thick},{1,1,thick,len}}) do
        new("Frame",{AnchorPoint=Vector2.new(s[1],s[2]),Position=UD.new(s[1],0,s[2],0),Size=UD.fromOffset(s[3],s[4]),BackgroundColor3=color,BackgroundTransparency=trans or 0,BorderSizePixel=0,Parent=parent})
    end
end
local function diamond(parent,x,y,sz,color,trans)
    local d=new("Frame",{Position=UD.fromOffset(x,y),Size=UD.fromOffset(sz,sz),BackgroundColor3=color,BackgroundTransparency=trans or 0,BorderSizePixel=0,Rotation=45,Parent=parent})
    corner(d,2)
    return d
end
local function ring(parent,sz,color,thick,trans)
    local f=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(sz,sz),BackgroundTransparency=1,Parent=parent})
    corner(f,sz/2)
    stroke(f,color,thick,trans)
    return f
end
local function fitScale(g,bw,pd,mn)
    local s=g:FindFirstChildOfClass("UIScale") or new("UIScale",{Scale=1,Parent=g})
    local function u() s.Scale=math.clamp((CAM.ViewportSize.X-(pd or 40))/bw,mn or .6,1) end
    u()
    CAM:GetPropertyChangedSignal("ViewportSize"):Connect(u)
    return s
end
local function makeAlpha(root)
    local d={}
    local function col(x)
        local pr
        if x:IsA("TextLabel") or x:IsA("TextButton") or x:IsA("TextBox") then pr="TextTransparency"
        elseif x:IsA("ImageLabel") or x:IsA("ImageButton") then pr="ImageTransparency"
        elseif x:IsA("Frame") then pr="BackgroundTransparency"
        elseif x:IsA("UIStroke") then pr="Transparency" end
        if pr then d[#d+1]={i=x,p=pr,b=x[pr]} end
    end
    col(root)
    for _,x in ipairs(root:GetDescendants()) do col(x) end
    local a={}
    function a.set(t) for _,r in ipairs(d) do r.i[r.p]=r.b+(1-r.b)*t end end
    function a.tweenTo(t,du) for _,r in ipairs(d) do tw(r.i,du,{[r.p]=r.b+(1-r.b)*t},Enum.EasingStyle.Quart) end end
    return a
end
local function makeDraggable(t,h,onClick)
    h=h or t
    local dg,ds,sp,mv=false,nil,nil,false
    h.InputBegan:Connect(function(input,gp)
        if gp then return end
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dg,mv=true,false
            ds=input.Position
            sp=t.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if not dg then return end
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then
            local d=input.Position-ds
            if d.Magnitude>4 then mv=true end
            local vp=CAM.ViewportSize
            t.Position=UD.new(0,math.clamp(sp.X.Offset+d.X,-t.AbsoluteSize.X+60,vp.X-60),0,math.clamp(sp.Y.Offset+d.Y,0,vp.Y-30))
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if not dg then return end
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dg=false
            if not mv and onClick then task.defer(onClick) end
        end
    end)
end
local function notify(t,x) pcall(function() StarterGui:SetCore("SendNotification",{Title=t,Text=x,Duration=4}) end) end
local function getChar() local c=LP.Character if not c then return nil,nil end return c,c:FindFirstChildOfClass("Humanoid") end
local function updateBaseSpeedLbl() if speedToggleDesc and speedToggleDesc.Parent then speedToggleDesc.Text="Base Speed: "..math.floor(baseSpeed+0.5) end end
local function fmtTime(sec) sec=math.floor(sec) return string.format("%02d:%02d:%02d",math.floor(sec/3600),math.floor((sec%3600)/60),sec%60) end

local function setNoclip(enabled)
    State.NoclipEnabled=enabled
    if noclipConn then noclipConn:Disconnect() noclipConn=nil end
    local char=LP.Character if not char then return end
    if not enabled then
        for _,p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Name~="HumanoidRootPart" then p.CanCollide=true end
        end
        return
    end
    for _,p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide=false end end
    noclipConn=RunService.Heartbeat:Connect(function()
        if not State.NoclipEnabled then return end
        local c=LP.Character if not c then return end
        for _,p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide=false end
        end
    end)
end

local function setInfiniteJump(enabled)
    State.InfiniteJumpEnabled=enabled
    if infJumpConn then infJumpConn:Disconnect() infJumpConn=nil end
    if enabled then
        infJumpConn=UserInputService.JumpRequest:Connect(function()
            local _,h=getChar()
            if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
        end)
    end
end
local function applyJump()
    local _,h=getChar()
    if not h then return end
    h.UseJumpPower=true
    h.JumpPower=State.JumpEnabled and State.CustomJump or BASE_JUMP
end
local function setJump(v) State.CustomJump=v applyJump() end
local function setJumpEnabled(v) State.JumpEnabled=v applyJump() end

local AntiDecay={Enabled=false,Connections={},LastSpeed=nil,SelfSet=false}
local function clearAntiDecay()
    for _,c in ipairs(AntiDecay.Connections) do pcall(function() c:Disconnect() end) end
    AntiDecay.Connections={}
    AntiDecay.LastSpeed=nil
    AntiDecay.SelfSet=false
end
local function bindAntiDecay(character)
    clearAntiDecay()
    if not character then return end
    local humanoid=character:WaitForChild("Humanoid",10)
    if not humanoid then return end
    AntiDecay.LastSpeed=humanoid.WalkSpeed
    local function restore()
        if AntiDecay.SelfSet then return end
        AntiDecay.SelfSet=true
        humanoid.WalkSpeed=AntiDecay.LastSpeed
        AntiDecay.SelfSet=false
    end
    table.insert(AntiDecay.Connections,humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
        if AntiDecay.SelfSet or not AntiDecay.Enabled or State.SpeedEnabled then return end
        local cur=humanoid.WalkSpeed
        if cur<AntiDecay.LastSpeed-0.05 then restore() else AntiDecay.LastSpeed=cur end
    end))
    table.insert(AntiDecay.Connections,RunService.Heartbeat:Connect(function()
        if AntiDecay.SelfSet or not AntiDecay.Enabled or State.SpeedEnabled then return end
        if not humanoid.Parent or humanoid.Health<=0 then return end
        if humanoid.WalkSpeed<AntiDecay.LastSpeed-0.05 then restore() end
    end))
    table.insert(AntiDecay.Connections,humanoid.Died:Connect(function() clearAntiDecay() end))
end
local function setAntiDecayEnabled(on)
    AntiDecay.Enabled=on
    State.AntiDecayEnabled=on
    if on then
        if LP.Character then task.spawn(bindAntiDecay,LP.Character) end
    else
        clearAntiDecay()
    end
end
LP.CharacterAdded:Connect(function(c) if AntiDecay.Enabled then task.spawn(bindAntiDecay,c) end end)

local PerfMonitor={Enabled=false,Gui=nil,FpsRow=nil,PingRow=nil,Frames=0,Elapsed=0,Fps=0,RenderConn=nil}
local function getPing()
    local ok,v=pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
    if ok and typeof(v)=="number" and v>0 then return v end
    local ok2,v2=pcall(function() return LP:GetNetworkPing()*1000 end)
    if ok2 and typeof(v2)=="number" then return v2 end
    return -1
end
local function colorForFps(v) if v>=55 then return Color3.fromRGB(0,220,160) end if v>=30 then return Color3.fromRGB(255,200,60) end return Color3.fromRGB(255,80,80) end
local function colorForPing(v) if v<0 then return Color3.fromRGB(150,158,180) end if v<=80 then return Color3.fromRGB(0,220,160) end if v<=150 then return Color3.fromRGB(255,200,60) end return Color3.fromRGB(255,80,80) end
local function buildPerfMonitor()
    if PerfMonitor.Gui and PerfMonitor.Gui.Parent then return end
    local sg=new("ScreenGui",{Name="PerfMonitor",ResetOnSpawn=false,IgnoreGuiInset=true,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=100,Parent=PG})
    local panel=new("Frame",{Name="Panel",AnchorPoint=Vector2.new(1,0),Position=UD.new(1,-16,0,16),Size=UD.fromOffset(158,78),BackgroundColor3=Color3.fromRGB(18,20,28),BackgroundTransparency=0.1,BorderSizePixel=0,Parent=sg})
    corner(panel,12)
    stroke(panel,Color3.fromRGB(60,65,85),1,0.3)
    new("UIPadding",{PaddingTop=UDim.new(0,8),PaddingBottom=UDim.new(0,8),PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12),Parent=panel})
    new("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder,Parent=panel})
    local function mkRow(order,txt)
        local row=new("Frame",{Size=UD.new(1,0,0,26),BackgroundTransparency=1,LayoutOrder=order,Parent=panel})
        local dot=new("Frame",{AnchorPoint=Vector2.new(0,0.5),Position=UD.new(0,0,0.5,0),Size=UD.fromOffset(8,8),BackgroundColor3=Color3.fromRGB(0,220,160),BorderSizePixel=0,Parent=row})
        corner(dot,4)
        new("TextLabel",{Position=UD.new(0,16,0,0),Size=UD.new(0,60,1,0),BackgroundTransparency=1,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=Color3.fromRGB(150,158,180),TextXAlignment=Enum.TextXAlignment.Left,Text=txt,Parent=row})
        local vl=new("TextLabel",{AnchorPoint=Vector2.new(1,0),Position=UD.new(1,0,0,0),Size=UD.new(0,80,1,0),BackgroundTransparency=1,Font=Enum.Font.GothamBold,TextSize=14,TextColor3=Color3.fromRGB(240,245,255),TextXAlignment=Enum.TextXAlignment.Right,Text="--",Parent=row})
        return {Row=row,Dot=dot,Value=vl}
    end
    PerfMonitor.FpsRow=mkRow(1,"FPS")
    PerfMonitor.PingRow=mkRow(2,"PING")
    PerfMonitor.Gui=sg
    PerfMonitor.Frames=0
    PerfMonitor.Elapsed=0
    PerfMonitor.Fps=0
    if PerfMonitor.RenderConn then PerfMonitor.RenderConn:Disconnect() end
    PerfMonitor.RenderConn=RunService.RenderStepped:Connect(function(dt)
        if not PerfMonitor.Enabled then return end
        PerfMonitor.Frames+=1
        PerfMonitor.Elapsed+=dt
        if PerfMonitor.Elapsed>=0.5 then
            PerfMonitor.Fps=PerfMonitor.Frames/PerfMonitor.Elapsed
            PerfMonitor.Frames=0
            PerfMonitor.Elapsed=0
        end
    end)
    task.spawn(function()
        while PerfMonitor.Enabled and PerfMonitor.Gui and PerfMonitor.Gui.Parent do
            task.wait(0.25)
            local fc=colorForFps(PerfMonitor.Fps)
            if PerfMonitor.FpsRow and PerfMonitor.FpsRow.Value then
                PerfMonitor.FpsRow.Value.Text=string.format("%d",math.floor(PerfMonitor.Fps+0.5))
                PerfMonitor.FpsRow.Value.TextColor3=fc
                PerfMonitor.FpsRow.Dot.BackgroundColor3=fc
            end
            local ping=getPing()
            if PerfMonitor.PingRow and PerfMonitor.PingRow.Value then
                if ping<0 then
                    PerfMonitor.PingRow.Value.Text="--"
                    PerfMonitor.PingRow.Value.TextColor3=Color3.fromRGB(150,158,180)
                    PerfMonitor.PingRow.Dot.BackgroundColor3=Color3.fromRGB(150,158,180)
                else
                    PerfMonitor.PingRow.Value.Text=string.format("%d ms",math.floor(ping+0.5))
                    local pc=colorForPing(ping)
                    PerfMonitor.PingRow.Value.TextColor3=pc
                    PerfMonitor.PingRow.Dot.BackgroundColor3=pc
                end
            end
        end
    end)
end
local function setPerfMonitorEnabled(on)
    PerfMonitor.Enabled=on
    State.PerfMonitorEnabled=on
    if on then
        buildPerfMonitor()
    else
        if PerfMonitor.RenderConn then PerfMonitor.RenderConn:Disconnect() PerfMonitor.RenderConn=nil end
        if PerfMonitor.Gui then PerfMonitor.Gui:Destroy() PerfMonitor.Gui=nil end
        PerfMonitor.FpsRow=nil
        PerfMonitor.PingRow=nil
    end
end

local GuardZones={Enabled=false,Size=0,Buttons={},FadeToken=0,Gui=nil}
local function setupGuardZones()
    if GuardZones.Gui then return end
    local sg=new("ScreenGui",{Name="VoidGuard",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=9998,Parent=PG})
    GuardZones.Gui=sg
    for _,cfg in ipairs({
        {name="Top",anchor=Vector2.new(0,0),pos=UD.new(0,0,0,0),size=UD.new(1,0,0,0)},
        {name="Bottom",anchor=Vector2.new(0,1),pos=UD.new(0,0,1,0),size=UD.new(1,0,0,0)},
        {name="Left",anchor=Vector2.new(0,0),pos=UD.new(0,0,0,0),size=UD.new(0,0,1,0)},
        {name="Right",anchor=Vector2.new(1,0),pos=UD.new(1,0,0,0),size=UD.new(0,0,1,0)},
    }) do
        GuardZones.Buttons[cfg.name]=new("TextButton",{Name=cfg.name,AnchorPoint=cfg.anchor,Position=cfg.pos,Size=cfg.size,BackgroundColor3=Color3.fromRGB(255,90,140),BackgroundTransparency=1,BorderSizePixel=0,Text="",AutoButtonColor=false,Active=false,Parent=sg})
    end
end
local function applyGuardSize(size)
    size=math.clamp(math.floor(size+0.5),0,200)
    GuardZones.Size=size
    local b=GuardZones.Buttons if not b.Top then return end
    b.Top.Size=UD.new(1,0,0,size)
    b.Bottom.Size=UD.new(1,0,0,size)
    b.Left.Size=UD.new(0,size,1,0)
    b.Right.Size=UD.new(0,size,1,0)
    local active=GuardZones.Enabled and size>0
    for _,v in pairs(b) do v.Active=active pcall(function() v.Interactable=active end) end
end
local function flashGuardZones(size)
    applyGuardSize(size)
    GuardZones.FadeToken=GuardZones.FadeToken+1
    local mt=GuardZones.FadeToken
    if size<=0 then return end
    for _,v in pairs(GuardZones.Buttons) do v.BackgroundTransparency=0.45 end
    task.delay(5,function()
        if GuardZones.FadeToken~=mt then return end
        for _,v in pairs(GuardZones.Buttons) do tw(v,1.4,{BackgroundTransparency=1},Enum.EasingStyle.Quart) end
    end)
end
local function setGuardEnabled(on)
    GuardZones.Enabled=on
    GuardZones.FadeToken=GuardZones.FadeToken+1
    if not on then for _,v in pairs(GuardZones.Buttons) do v.BackgroundTransparency=1 end end
    applyGuardSize(GuardZones.Size)
end
setupGuardZones()

local function stopSpectate()
    spectateTarget=nil
    local _,h=getChar()
    if h then CAM.CameraSubject=h end
    if spectateSetOn then spectateSetOn(false) end
end
local function stopFollow()
    followTarget=nil
    if followSetOn then followSetOn(false) end
end
RunService.Heartbeat:Connect(function(dt)
    local char,h=getChar() if not h then return end
    if not State.SpeedEnabled then
        local cur=h.WalkSpeed
        if math.abs(cur-lastSetSpeed)>0.01 then baseSpeed=cur lastSetSpeed=cur updateBaseSpeedLbl() end
    else
        local cur=h.WalkSpeed
        if math.abs(cur-lastSetSpeed)>0.01 then baseSpeed=cur updateBaseSpeedLbl() end
        h.WalkSpeed=baseSpeed
        lastSetSpeed=baseSpeed
        local hrp=char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local extra=baseSpeed*State.SpeedMultiplier-baseSpeed
            if extra>0 then
                local dir=h.MoveDirection
                if dir.Magnitude>0.01 then
                    local delta=dir.Unit*extra*dt
                    hrp.CFrame=hrp.CFrame+delta
                    if CAM then CAM.CFrame=CAM.CFrame+delta end
                end
            end
        end
    end
    if spectateTarget then
        if not spectateTarget.Parent then
            stopSpectate()
        else
            local tc=spectateTarget.Character
            if tc then
                local th=tc:FindFirstChildOfClass("Humanoid")
                if th and th.Health>0 and CAM.CameraSubject~=th then CAM.CameraSubject=th end
            end
        end
    end
    if followTarget then
        if not followTarget.Parent then
            stopFollow()
        else
            local tc=followTarget.Character
            if tc then
                local thrp=tc:FindFirstChild("HumanoidRootPart")
                if thrp then
                    local mhrp=char:FindFirstChild("HumanoidRootPart")
                    if mhrp then mhrp.CFrame=CFrame.new(thrp.Position) end
                end
            end
        end
    end
end)

local function saveHitboxOrig(char)
    if HitboxOrig[char] then return end
    local head=char:FindFirstChild("Head")
    local root=char:FindFirstChild("HumanoidRootPart")
    HitboxOrig[char]={
        head=head and {Size=head.Size,Transparency=head.Transparency,CanCollide=head.CanCollide,Material=head.Material,Color=head.Color},
        root=root and {Size=root.Size,Transparency=root.Transparency,CanCollide=root.CanCollide,Material=root.Material,Color=root.Color},
    }
end
local function applyHitbox(char)
    if not char then return end
    local h=char:FindFirstChildOfClass("Humanoid") if not h or h.Health<=0 then return end
    saveHitboxOrig(char)
    local sz=Vector3.new(State.HitboxSize,State.HitboxSize,State.HitboxSize)
    for _,name in ipairs({"HumanoidRootPart","Head"}) do
        local part=char:FindFirstChild(name)
        if part then
            part.Size=sz
            part.Transparency=State.HitboxTransparency
            part.Color=State.HitboxColor
            part.Material=Enum.Material.Neon
            part.CanCollide=false
        end
    end
end
local function resetHitbox(char)
    local d=HitboxOrig[char] if not d then return end
    local head=char:FindFirstChild("Head")
    local root=char:FindFirstChild("HumanoidRootPart")
    if head and d.head then
        head.Size=d.head.Size
        head.Transparency=d.head.Transparency
        head.CanCollide=d.head.CanCollide
        head.Material=d.head.Material
        head.Color=d.head.Color
    end
    if root and d.root then
        root.Size=d.root.Size
        root.Transparency=d.root.Transparency
        root.CanCollide=d.root.CanCollide
        root.Material=d.root.Material
        root.Color=d.root.Color
    end
    HitboxOrig[char]=nil
end
local function refreshHitbox()
    if not State.HitboxEnabled then return end
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=LP and p.Character then applyHitbox(p.Character) end
    end
end
local function setHitboxEnabled(enabled)
    State.HitboxEnabled=enabled
    if hitboxConn then hitboxConn:Disconnect() hitboxConn=nil end
    if not enabled then
        for char,_ in pairs(HitboxOrig) do resetHitbox(char) end
        return
    end
    refreshHitbox()
    hitboxConn=RunService.RenderStepped:Connect(function()
        if not State.HitboxEnabled then return end
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LP and p.Character then applyHitbox(p.Character) end
        end
    end)
end
local function setHitboxSize(v) State.HitboxSize=v refreshHitbox() end
local function setHitboxTransparency(v) State.HitboxTransparency=v refreshHitbox() end
local function setHitboxColor(c) State.HitboxColor=c refreshHitbox() end

local function setInstantInteract(enabled)
    State.InstantInteractEnabled=enabled
    if instantConn then instantConn:Disconnect() instantConn=nil end
    if enabled then
        local function patch(p) if p:IsA("ProximityPrompt") then p.HoldDuration=0 end end
        for _,o in ipairs(workspace:GetDescendants()) do patch(o) end
        instantConn=workspace.DescendantAdded:Connect(function(o) if State.InstantInteractEnabled then patch(o) end end)
    end
end
local function runExternal(url,name)
    local ok,err=pcall(function() loadstring(game:HttpGet(url))() end)
    if not ok then notify(name,"Load failed: "..tostring(err)) end
end
local function flyingScript() runExternal("https://pastebin.com/raw/ZBzcTm1f","Fly") end

local function clearPlayerESP(player)
    local d=ESPObjects[player] if not d then return end
    if d.highlight then d.highlight:Destroy() end
    if d.billboard then d.billboard:Destroy() end
    ESPObjects[player]=nil
end
local function createPlayerESP(player)
    if player==LP then return end
    clearPlayerESP(player)
    if not (State.ESPHighlightEnabled or State.ESPNameEnabled or State.ESPHealthEnabled) then return end
    local char=player.Character if not char then return end
    local d={}
    if State.ESPHighlightEnabled then
        local hl=Instance.new("Highlight")
        hl.Adornee=char
        hl.FillColor=Color3.fromRGB(0,255,150)
        hl.FillTransparency=0.4
        hl.OutlineColor=Color3.fromRGB(255,255,255)
        hl.OutlineTransparency=0
        hl.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent=char
        d.highlight=hl
    end
    if State.ESPNameEnabled or State.ESPHealthEnabled then
        local head=char:FindFirstChild("Head")
        if head then
            local bg=Instance.new("BillboardGui")
            bg.Adornee=head
            bg.Size=UDim2.new(0,110,0,30)
            bg.StudsOffset=Vector3.new(0,2.2,0)
            bg.AlwaysOnTop=true
            bg.Parent=head
            if State.ESPNameEnabled then
                local nl=Instance.new("TextLabel")
                nl.Size=UDim2.new(1,0,0,12)
                nl.BackgroundTransparency=1
                nl.TextColor3=Color3.fromRGB(255,255,255)
                nl.TextStrokeTransparency=0
                nl.TextStrokeColor3=Color3.fromRGB(0,0,0)
                nl.Font=Enum.Font.SourceSansBold
                nl.TextSize=12
                nl.Text=player.Name
                nl.Parent=bg
            end
            if State.ESPHealthEnabled then
                local barBg=Instance.new("Frame")
                barBg.Size=UDim2.new(1,0,0,5)
                barBg.Position=UDim2.new(0,0,0,State.ESPNameEnabled and 14 or 10)
                barBg.BackgroundColor3=C.BarBg
                barBg.BorderSizePixel=0
                barBg.Parent=bg
                corner(barBg,2)
                stroke(barBg,Color3.fromRGB(0,0,0),1,0.3)
                local fill=Instance.new("Frame")
                fill.Size=UDim2.new(1,0,1,0)
                fill.BackgroundColor3=Color3.fromRGB(0,220,80)
                fill.BorderSizePixel=0
                fill.Parent=barBg
                corner(fill,2)
                d.barFill=fill
            end
            d.billboard=bg
        end
    end
    ESPObjects[player]=d
end
local function updateESPLabels()
    for player,d in pairs(ESPObjects) do
        if d.barFill and d.barFill.Parent then
            local char=player.Character
            if char then
                local h=char:FindFirstChildOfClass("Humanoid")
                if h and h.MaxHealth>0 then
                    local pct=math.clamp(h.Health/h.MaxHealth,0,1)
                    d.barFill.Size=UDim2.new(pct,0,1,0)
                    d.barFill.BackgroundColor3=pct>0.6 and Color3.fromRGB(0,220,80) or (pct>0.3 and Color3.fromRGB(255,200,40) or Color3.fromRGB(255,60,60))
                end
            end
        end
    end
end
local function refreshAllESP()
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=LP then createPlayerESP(p) end
    end
end
local function clearAllESP()
    for player,_ in pairs(ESPObjects) do clearPlayerESP(player) end
end

local function createPromptESP(prompt)
    if PromptESPObjects[prompt] then return end
    local parent=prompt.Parent if not parent or not parent:IsA("BasePart") then return end
    local bg=Instance.new("BillboardGui")
    bg.Adornee=parent
    bg.Size=UDim2.new(0,200,0,40)
    bg.StudsOffset=Vector3.new(0,2.5,0)
    bg.AlwaysOnTop=true
    bg.Parent=parent
    local lbl=Instance.new("TextLabel")
    lbl.Size=UDim2.new(1,0,1,0)
    lbl.BackgroundTransparency=1
    lbl.TextColor3=Color3.fromRGB(180,220,255)
    lbl.TextStrokeTransparency=0
    lbl.TextStrokeColor3=Color3.fromRGB(0,0,0)
    lbl.Font=Enum.Font.SourceSansBold
    lbl.TextSize=14
    lbl.Parent=bg
    PromptESPObjects[prompt]={gui=bg,label=lbl}
    task.spawn(function()
        local raw=prompt.ObjectText
        if raw=="" or raw==nil then raw=prompt.ActionText end
        if raw=="" or raw==nil then raw=prompt.Name end
        if lbl.Parent then lbl.Text="🔧 "..(raw or "Interact") end
    end)
end
local function clearPromptESP(p)
    local d=PromptESPObjects[p]
    if d and d.gui then d.gui:Destroy() end
    PromptESPObjects[p]=nil
end
local function refreshPromptESP()
    for prompt,_ in pairs(PromptESPObjects) do
        if not prompt.Parent then clearPromptESP(prompt) end
    end
    for _,o in ipairs(workspace:GetDescendants()) do
        if o:IsA("ProximityPrompt") then createPromptESP(o) end
    end
end
local function updatePromptESPLabels()
    for prompt,d in pairs(PromptESPObjects) do
        if d.label and d.label.Parent then
            local raw=prompt.ObjectText
            if raw=="" or raw==nil then raw=prompt.ActionText end
            if raw=="" or raw==nil then raw=prompt.Name end
            local nt="🔧 "..(raw or "Interact")
            if d.label.Text~=nt then d.label.Text=nt end
        end
    end
end
local function setPromptESP(enabled)
    State.PromptESPEnabled=enabled
    if promptConn then promptConn:Disconnect() promptConn=nil end
    if enabled then
        refreshPromptESP()
        promptConn=workspace.DescendantAdded:Connect(function(o)
            if State.PromptESPEnabled and o:IsA("ProximityPrompt") then createPromptESP(o) end
        end)
    else
        for prompt,_ in pairs(PromptESPObjects) do clearPromptESP(prompt) end
    end
end

local fogOrig,atmoOrig=nil,nil
local function setRemoveFog(enabled)
    State.RemoveFogEnabled=enabled
    local atmo=Lighting:FindFirstChildOfClass("Atmosphere")
    if enabled then
        if fogOrig==nil then fogOrig={Lighting.FogStart,Lighting.FogEnd,Lighting.FogColor} end
        Lighting.FogStart=0
        Lighting.FogEnd=1000000
        Lighting.FogColor=Color3.fromRGB(255,255,255)
        if atmo then
            if atmoOrig==nil then atmoOrig={atmo.Density,atmo.Offset} end
            atmo.Density=0
            atmo.Offset=0
        end
    else
        if fogOrig then
            Lighting.FogStart=fogOrig[1]
            Lighting.FogEnd=fogOrig[2]
            Lighting.FogColor=fogOrig[3]
            fogOrig=nil
        end
        if atmoOrig and atmo then
            atmo.Density=atmoOrig[1]
            atmo.Offset=atmoOrig[2]
            atmoOrig=nil
        end
    end
end
local nvOrig,nvCC=nil,nil
local function setNightVision(enabled)
    State.NightVisionEnabled=enabled
    if enabled then
        if nvOrig==nil then nvOrig={Lighting.Brightness,Lighting.Ambient,Lighting.OutdoorAmbient,Lighting.GlobalShadows,Lighting.ClockTime} end
        Lighting.Brightness=3
        Lighting.Ambient=Color3.fromRGB(140,140,140)
        Lighting.OutdoorAmbient=Color3.fromRGB(160,160,160)
        Lighting.GlobalShadows=false
        if not nvCC then
            nvCC=Instance.new("ColorCorrectionEffect")
            nvCC.Name="VoidNightVision"
            nvCC.Brightness=0.15
            nvCC.Contrast=0.05
            nvCC.Saturation=0
            nvCC.Parent=Lighting
        end
    else
        if nvOrig then
            Lighting.Brightness=nvOrig[1]
            Lighting.Ambient=nvOrig[2]
            Lighting.OutdoorAmbient=nvOrig[3]
            Lighting.GlobalShadows=nvOrig[4]
            Lighting.ClockTime=nvOrig[5]
            nvOrig=nil
        end
        if nvCC then nvCC:Destroy() nvCC=nil end
    end
end

local Freecam={Speed=2,Sensitivity=0.01,Enabled=false,Rig=nil,Loop=nil,Yaw=0,Pitch=0,MoveInput=Vector2.zero,Connections={},Touch={Move=nil,Look=nil,MoveStart=nil},_InputInited=false}
local function InitFreecamInput()
    if Freecam._InputInited then return end
    Freecam._InputInited=true
    local UIS=UserInputService
    table.insert(Freecam.Connections,UIS.TouchStarted:Connect(function(t)
        if not Freecam.Enabled then return end
        if t.Position.X<CAM.ViewportSize.X/2 then
            if not Freecam.Touch.Move then
                Freecam.Touch.Move=t
                Freecam.Touch.MoveStart=t.Position
                Freecam.MoveInput=Vector2.zero
            end
        else
            if not Freecam.Touch.Look then Freecam.Touch.Look=t end
        end
    end))
    table.insert(Freecam.Connections,UIS.TouchMoved:Connect(function(t)
        if not Freecam.Enabled then return end
        if t==Freecam.Touch.Move and Freecam.Touch.MoveStart then
            local d=t.Position-Freecam.Touch.MoveStart
            Freecam.MoveInput=Vector2.new(math.clamp(d.X/80,-1,1),math.clamp(-d.Y/80,-1,1))
        elseif t==Freecam.Touch.Look then
            local d=t.Delta
            Freecam.Yaw-=d.X*Freecam.Sensitivity
            Freecam.Pitch=math.clamp(Freecam.Pitch-d.Y*Freecam.Sensitivity,math.rad(-85),math.rad(85))
        end
    end))
    table.insert(Freecam.Connections,UIS.TouchEnded:Connect(function(t)
        if t==Freecam.Touch.Move then
            Freecam.Touch.Move=nil
            Freecam.Touch.MoveStart=nil
            Freecam.MoveInput=Vector2.zero
        end
        if t==Freecam.Touch.Look then Freecam.Touch.Look=nil end
    end))
end
local function StartFreecam()
    if Freecam.Enabled then return end
    Freecam.Enabled=true
    InitFreecamInput()
    local char=LP.Character if not char then return end
    local root=char:FindFirstChild("HumanoidRootPart")
    local hum=char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    if not Freecam.Rig then
        Freecam.Rig=Instance.new("Part")
        Freecam.Rig.Anchored=true
        Freecam.Rig.CanCollide=false
        Freecam.Rig.Transparency=1
        Freecam.Rig.Size=Vector3.new(1,1,1)
        Freecam.Rig.Parent=workspace
    end
    Freecam.Rig.CFrame=CAM.CFrame
    root.Anchored=true
    hum.AutoRotate=false
    hum.PlatformStand=true
    CAM.CameraType=Enum.CameraType.Scriptable
    local x,y=CAM.CFrame:ToEulerAnglesYXZ()
    Freecam.Yaw=y
    Freecam.Pitch=x
    Freecam.Loop=RunService.RenderStepped:Connect(function()
        local r=LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if r then
            r.AssemblyLinearVelocity=Vector3.zero
            r.AssemblyAngularVelocity=Vector3.zero
        end
        local rotCF=CFrame.Angles(0,Freecam.Yaw,0)*CFrame.Angles(Freecam.Pitch,0,0)
        local cf=CFrame.new(Freecam.Rig.Position)*rotCF
        local move=(cf.RightVector*Freecam.MoveInput.X)+(cf.LookVector*Freecam.MoveInput.Y)
        Freecam.Rig.CFrame=CFrame.new(Freecam.Rig.Position+move*Freecam.Speed)*rotCF
        CAM.CFrame=Freecam.Rig.CFrame
    end)
end
local function StopFreecam()
    if not Freecam.Enabled then return end
    Freecam.Enabled=false
    if Freecam.Loop then Freecam.Loop:Disconnect() Freecam.Loop=nil end
    for _,c in pairs(Freecam.Connections) do pcall(function() c:Disconnect() end) end
    Freecam.Connections={}
    Freecam._InputInited=false
    Freecam.MoveInput=Vector2.zero
    Freecam.Touch.Move=nil
    Freecam.Touch.Look=nil
    local char=LP.Character
    if char then
        local r=char:FindFirstChild("HumanoidRootPart")
        local h=char:FindFirstChildOfClass("Humanoid")
        if r then r.Anchored=false end
        if h then
            h.AutoRotate=true
            h.PlatformStand=false
        end
    end
    if Freecam.Rig then Freecam.Rig:Destroy() Freecam.Rig=nil end
    CAM.CameraType=Enum.CameraType.Custom
end

local AntiFallEnabled=false
local AntiFallConn=nil
local function StartAntiFall(ch)
    if AntiFallConn then AntiFallConn:Disconnect() AntiFallConn=nil end
    local root=ch:WaitForChild("HumanoidRootPart")
    AntiFallConn=RunService.Heartbeat:Connect(function()
        if not AntiFallEnabled or not root or not root.Parent then return end
        local v=root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity=Vector3.zero
        RunService.RenderStepped:Wait()
        root.AssemblyLinearVelocity=v
    end)
end
local function ToggleAntiFall(s)
    AntiFallEnabled=s
    if s then
        if LP.Character then StartAntiFall(LP.Character) end
        notify("Anti Fall","Enabled")
    else
        if AntiFallConn then AntiFallConn:Disconnect() AntiFallConn=nil end
        notify("Anti Fall","Disabled")
    end
end
LP.CharacterAdded:Connect(function(c) if AntiFallEnabled then StartAntiFall(c) end end)

local InteractESP={Enabled=false,Color=Color3.fromRGB(0,255,0),Highlights={},Conn=nil}
local function IsInteractive(o) return o and (o:IsA("ProximityPrompt") or o:IsA("ClickDetector")) end
local function FindAdornPart(t)
    if not t then return nil end
    if t:IsA("BasePart") then return t end
    if t:IsA("Model") then
        if t.PrimaryPart then return t.PrimaryPart end
        for _,c in pairs(t:GetChildren()) do if c:IsA("BasePart") then return c end end
    end
    return nil
end
local function AddInteractESP(target)
    if not target or InteractESP.Highlights[target] then return end
    if not (target:IsA("BasePart") or target:IsA("Model")) then return end
    local ok,hl=pcall(function()
        local h=Instance.new("Highlight")
        h.Name="InteractESP"
        h.Adornee=target
        h.FillColor=InteractESP.Color
        h.OutlineColor=Color3.fromRGB(255,255,255)
        h.FillTransparency=0.5
        h.OutlineTransparency=0
        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent=target
        return h
    end)
    if not ok or not hl then return end
    InteractESP.Highlights[target]=hl
    local part=FindAdornPart(target)
    if part and not part:FindFirstChild("InteractLabel") then
        local prompt=target:FindFirstChildWhichIsA("ProximityPrompt") or (target.Parent and target.Parent:FindFirstChildWhichIsA("ProximityPrompt"))
        local txt=(prompt and (prompt.ActionText~="" and prompt.ActionText)) or "Interactable"
        local bb=Instance.new("BillboardGui")
        bb.Name="InteractLabel"
        bb.Adornee=part
        bb.Size=UDim2.new(0,120,0,30)
        bb.StudsOffset=Vector3.new(0,3,0)
        bb.AlwaysOnTop=true
        bb.Parent=part
        local lb=Instance.new("TextLabel")
        lb.Size=UDim2.new(1,0,1,0)
        lb.BackgroundTransparency=1
        lb.Text=txt
        lb.TextColor3=InteractESP.Color
        lb.TextStrokeTransparency=0.5
        lb.TextStrokeColor3=Color3.new(0,0,0)
        lb.Font=Enum.Font.SourceSansBold
        lb.TextSize=14
        lb.Parent=bb
    end
    pcall(function()
        target.AncestryChanged:Connect(function(_,p)
            if not p and InteractESP.Highlights[target] then
                pcall(function() InteractESP.Highlights[target]:Destroy() end)
                InteractESP.Highlights[target]=nil
            end
        end)
    end)
end
local function RemoveInteractESP(t)
    if not t then return end
    if InteractESP.Highlights[t] then
        pcall(function() if InteractESP.Highlights[t].Parent then InteractESP.Highlights[t]:Destroy() end end)
        InteractESP.Highlights[t]=nil
    end
    pcall(function()
        for _,v in pairs(t:GetDescendants()) do
            if v:IsA("BillboardGui") and v.Name=="InteractLabel" then pcall(function() v:Destroy() end) end
        end
    end)
end
local function ToggleInteractESP(s)
    InteractESP.Enabled=s
    if s then
        task.spawn(function()
            for _,o in ipairs(workspace:GetDescendants()) do
                if IsInteractive(o) and o.Parent then pcall(function() AddInteractESP(o.Parent) end) end
            end
        end)
        if not InteractESP.Conn then
            InteractESP.Conn=workspace.DescendantAdded:Connect(function(c)
                task.delay(1,function()
                    if c and IsInteractive(c) and c.Parent then
                        AddInteractESP(c.Parent)
                    elseif c and c:IsA("BasePart") and c.Parent then
                        for _,d in pairs(c:GetDescendants()) do
                            if IsInteractive(d) and d.Parent then AddInteractESP(d.Parent) end
                        end
                    end
                end)
            end)
        end
    else
        local rm={}
        for t,_ in pairs(InteractESP.Highlights) do table.insert(rm,t) end
        for _,t in ipairs(rm) do RemoveInteractESP(t) end
        if InteractESP.Conn then pcall(function() InteractESP.Conn:Disconnect() end) InteractESP.Conn=nil end
    end
end

local ESP_SETTINGS={HighlightEnabled=false,TeamCheck=false,SmoothAim=false,WallCheck=false}
local AimbotTeamWhitelist={}
local AimbotTeamWhitelistEnabled=false
local FOV=120
local Smoothness=0.18
local AimPart="Head"
local ShowFOVCircle=true
local AimPartsList={"Head","HumanoidRootPart","UpperTorso","Torso"}
local MaxDistance=1000
local SelectedTarget=nil
local LockTargetEnabled=false
local CurrentTarget=nil
local LastSwitchTime=0
local SWITCH_DELAY=0.25
local SWITCH_THRESHOLD=0.7
local VisibilityCache={}
local function GetAimPart(ch)
    if not ch then return nil end
    local p=ch:FindFirstChild(AimPart)
    return p or ch:FindFirstChild("Head") or ch:FindFirstChild("HumanoidRootPart")
end
local FOVGui=new("ScreenGui",{Name="FOVCircle_UI",IgnoreGuiInset=true,ResetOnSpawn=false,Parent=PG})
local circle=new("Frame",{Name="FOVCircle",AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.new(0.5,0,0.5,0),Size=UDim2.new(0,240,0,240),BackgroundTransparency=1,Visible=false,Parent=FOVGui})
new("UIStroke",{Thickness=2,Color=Color3.fromRGB(0,255,150),Parent=circle})
corner(circle,999)
local function isVisible(p,part)
    if not CAM then return false end
    if not ESP_SETTINGS.WallCheck then return true end
    local origin=CAM.CFrame.Position
    local rp=RaycastParams.new()
    rp.FilterType=Enum.RaycastFilterType.Blacklist
    rp.IgnoreWater=true
    local ig={LP.Character,CAM}
    local tool=LP.Character and LP.Character:FindFirstChildOfClass("Tool")
    if tool then table.insert(ig,tool) end
    rp.FilterDescendantsInstances=ig
    local offs={Vector3.new(0,0,0),Vector3.new(0.25,0,0),Vector3.new(-0.25,0,0),Vector3.new(0,0.25,0),Vector3.new(0,-0.25,0)}
    local vc=0
    for _,o in ipairs(offs) do
        local tp=part.Position+o
        local dir=tp-origin
        local co,rem=origin,dir
        local hitCh=false
        for i=1,3 do
            local r=workspace:Raycast(co,rem,rp)
            if not r then hitCh=true break end
            local h=r.Instance
            if h and h:IsDescendantOf(p.Character) then hitCh=true break end
            if h and (h.Transparency>0.4 or h.CanCollide==false or h.Material==Enum.Material.Glass or h.Name:lower():find("scope") or h.Name:lower():find("view")) then
                co=r.Position+(rem.Unit*0.1)
                rem=(part.Position-co)
            else
                break
            end
        end
        if hitCh then vc+=1 end
    end
    local nv=vc>=2
    local last=VisibilityCache[p]
    if last==nil then VisibilityCache[p]=nv return nv end
    if nv~=last then
        VisibilityCache[p]=last
        task.delay(0.03,function() VisibilityCache[p]=nv end)
        return last
    end
    VisibilityCache[p]=nv
    return nv
end
local function isAlive(p)
    local c=p.Character
    local h=c and c:FindFirstChildOfClass("Humanoid")
    return h and h.Health>0
end
local function shouldForceSwitch(t)
    if not t then return true end
    if not isAlive(t) then return true end
    local ch=t.Character
    local part=ch and GetAimPart(ch)
    if not part then return true end
    if not isVisible(t,part) then return true end
    local pos,vis=CAM:WorldToViewportPoint(part.Position)
    if not vis then return true end
    local ctr=CAM.ViewportSize/2
    return (Vector2.new(pos.X,pos.Y)-ctr).Magnitude>FOV
end
local function getTarget()
    local now=tick()
    local ctr=CAM.ViewportSize/2
    local bt,bd=nil,math.huge
    local cands={}
    if LockTargetEnabled and SelectedTarget then
        table.insert(cands,SelectedTarget)
    else
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LP then table.insert(cands,p) end
        end
    end
    for _,p in ipairs(cands) do
        if p and isAlive(p) then
            if not LockTargetEnabled then
                if AimbotTeamWhitelistEnabled and next(AimbotTeamWhitelist)~=nil then
                    if not p.Team or not AimbotTeamWhitelist[p.Team.Name] then continue end
                elseif ESP_SETTINGS.TeamCheck then
                    if p.Team==LP.Team then continue end
                end
            end
            local ch=p.Character
            local part=ch and GetAimPart(ch)
            if part then
                local cp=CAM.CFrame.Position
                if (part.Position-cp).Magnitude>MaxDistance then continue end
                if not isVisible(p,part) then continue end
                local pos,vis=CAM:WorldToViewportPoint(part.Position)
                if not vis then continue end
                local d2=(Vector2.new(pos.X,pos.Y)-ctr).Magnitude
                if d2<=FOV and d2<bd then bd=d2 bt=p end
            end
        end
    end
    if shouldForceSwitch(CurrentTarget) then
        CurrentTarget=bt
        LastSwitchTime=now
        return bt
    end
    if bt then
        if now-LastSwitchTime<SWITCH_DELAY then return CurrentTarget end
        if CurrentTarget and CurrentTarget~=bt then
            local ch=CurrentTarget.Character
            local part=ch and GetAimPart(ch)
            if part then
                local pos,vis=CAM:WorldToViewportPoint(part.Position)
                if vis and bd>(Vector2.new(pos.X,pos.Y)-ctr).Magnitude*SWITCH_THRESHOLD then return CurrentTarget end
            end
        end
        CurrentTarget=bt
        LastSwitchTime=now
        return bt
    end
    return nil
end
RunService.RenderStepped:Connect(function()
    if circle then
        local sz=FOV*2
        circle.Size=UDim2.new(0,sz,0,sz)
        local sh=ESP_SETTINGS.HighlightEnabled and ShowFOVCircle
        if circle.Visible~=sh then circle.Visible=sh end
    end
    if not CAM or not ESP_SETTINGS.HighlightEnabled then return end
    local t=getTarget()
    if t and t.Character then
        local part=GetAimPart(t.Character)
        if part then
            local cp=CAM.CFrame.Position
            local dir=(part.Position-cp).Unit
            local ncf=CFrame.new(cp,cp+dir)
            if ESP_SETTINGS.SmoothAim then
                CAM.CFrame=CAM.CFrame:Lerp(ncf,Smoothness)
            else
                CAM.CFrame=ncf
            end
        end
    end
end)

local FlingLoop=false
local Flinging=false
local AlreadyNotified={}
local TP_Loop=false
local TP_LoopConn=nil
local TP_SelectedPlayer=nil
local function TeleportToPlayer(t)
    if not t then return end
    local ch=LP.Character
    local tc=t.Character
    if not ch or not tc then return end
    local r=ch:FindFirstChild("HumanoidRootPart")
    local tr=tc:FindFirstChild("HumanoidRootPart")
    if r and tr then r.CFrame=tr.CFrame*CFrame.new(0,4,0) end
end
local function SpectatePlayer(t)
    if not t then return end
    local cam=workspace.CurrentCamera if not cam then return end
    local ch=t.Character if not ch then return end
    local h=ch:FindFirstChildOfClass("Humanoid") if not h then return end
    cam.CameraSubject=h
    cam.CameraType=Enum.CameraType.Custom
end
local function StopSpectateTP()
    local cam=workspace.CurrentCamera if not cam then return end
    local ch=LP.Character if not ch then return end
    local h=ch:FindFirstChildOfClass("Humanoid")
    if h then cam.CameraSubject=h end
end
local function SkidFling(TP)
    if not TP or TP==LP or Flinging then return end
    Flinging=true
    local Ch=LP.Character
    local H=Ch and Ch:FindFirstChildOfClass("Humanoid")
    local R=H and H.RootPart
    local TC=TP.Character
    if not (Ch and H and R and TC) then Flinging=false return end
    local TH=TC:FindFirstChildOfClass("Humanoid")
    local TR=TH and TH.RootPart
    local THead=TC:FindFirstChild("Head")
    local Acc=TC:FindFirstChildOfClass("Accessory")
    local HD=Acc and Acc:FindFirstChild("Handle")
    local Cam=workspace.CurrentCamera
    local Dead=false
    local DC
    DC=LP.CharacterAdded:Connect(function() Dead=true if DC then DC:Disconnect() DC=nil end end)
    if R.Velocity.Magnitude<50 then getgenv().OldPos=R.CFrame end
    if Cam then
        if THead then Cam.CameraSubject=THead
        elseif HD then Cam.CameraSubject=HD
        elseif TH then Cam.CameraSubject=TH end
    end
    local function FPos(bp,pos,ang)
        if Dead or not bp or not bp.Parent or not R or not R.Parent then return end
        R.CFrame=CFrame.new(bp.Position)*pos*ang
        Ch:SetPrimaryPartCFrame(CFrame.new(bp.Position)*pos*ang)
        R.Velocity=Vector3.new(9e7,9e7*10,9e7)
        R.RotVelocity=Vector3.new(9e8,9e8,9e8)
    end
    local function SFBP(bp)
        local T=tick()
        local Ang=0
        repeat
            if Dead or not bp or not bp.Parent or not R or not R.Parent or not TR or not TR.Parent or not TH or TH.Health<=0 then break end
            if bp.Velocity.Magnitude>1 then
                Ang=Ang+100
                FPos(bp,CFrame.new(0,1.5,0)+TH.MoveDirection*bp.Velocity.Magnitude/1.25,CFrame.Angles(math.rad(Ang),0,0))
                task.wait()
                FPos(bp,CFrame.new(0,-1.5,0)+TH.MoveDirection*bp.Velocity.Magnitude/1.25,CFrame.Angles(math.rad(Ang),0,0))
                task.wait()
            else
                FPos(bp,CFrame.new(0,1.5,TH.WalkSpeed),CFrame.Angles(math.rad(90),0,0))
                task.wait()
                FPos(bp,CFrame.new(0,-1.5,-TH.WalkSpeed),CFrame.Angles(0,0,0))
                task.wait()
            end
        until bp.Velocity.Magnitude>500 or not bp.Parent or Dead or tick()>T+2
    end
    local BV=Instance.new("BodyVelocity")
    BV.Parent=R
    BV.Velocity=Vector3.new(9e8,9e8,9e8)
    BV.MaxForce=Vector3.new(1/0,1/0,1/0)
    H:SetStateEnabled(Enum.HumanoidStateType.Seated,false)
    if not Dead then
        if TR then SFBP(TR)
        elseif THead then SFBP(THead)
        elseif HD then SFBP(HD) end
    end
    BV:Destroy()
    H:SetStateEnabled(Enum.HumanoidStateType.Seated,true)
    if Cam then
        local nc=LP.Character
        local nh=nc and nc:FindFirstChildOfClass("Humanoid")
        if nh then Cam.CameraSubject=nh end
    end
    if not Dead and getgenv().OldPos then
        local nc=LP.Character
        local nr=nc and nc:FindFirstChild("HumanoidRootPart")
        local nh=nc and nc:FindFirstChildOfClass("Humanoid")
        if nr and nh then
            repeat
                nr.CFrame=getgenv().OldPos*CFrame.new(0,.5,0)
                nc:SetPrimaryPartCFrame(getgenv().OldPos*CFrame.new(0,.5,0))
                nh:ChangeState("GettingUp")
                for _,x in ipairs(nc:GetChildren()) do
                    if x:IsA("BasePart") then
                        x.Velocity=Vector3.zero
                        x.RotVelocity=Vector3.zero
                    end
                end
                task.wait()
            until (nr.Position-getgenv().OldPos.Position).Magnitude<25
        end
    end
    if DC then DC:Disconnect() DC=nil end
    Flinging=false
end
local function MonitorTarget(t)
    if not t or not (TP_Loop or FlingLoop or Flinging) then return end
    if not AlreadyNotified[t] then AlreadyNotified[t]={dead=false,left=false} end
    local st=AlreadyNotified[t]
    task.spawn(function()
        while true do
            if not (TP_Loop or FlingLoop or Flinging) then break end
            if not t or not t.Parent then
                if not st.left then st.left=true notify("Target","Player left, action stopped") end
                break
            end
            local ch=t.Character
            local h=ch and ch:FindFirstChildOfClass("Humanoid")
            if not ch or not h or h.Health<=0 then
                if not st.dead then st.dead=true notify("Target",t.Name.." died or vanished") end
                repeat task.wait(0.5) ch=t.Character h=ch and ch:FindFirstChildOfClass("Humanoid") until h and h.Health>0 or not t.Parent
                if h and h.Health>0 then st.dead=false end
            end
            task.wait(0.5)
        end
    end)
end
local function StartFlingLoop(t)
    if FlingLoop then return end
    FlingLoop=true
    AlreadyNotified={}
    task.spawn(function()
        while FlingLoop do
            local sc=LP.Character
            local sh=sc and sc:FindFirstChildOfClass("Humanoid")
            if not sc or not sh or sh.Health<=0 then task.wait(0.5) continue end
            if t then
                if not AlreadyNotified[t] then MonitorTarget(t) end
                local t1=tick() repeat task.wait() until not Flinging or tick()-t1>3
                SkidFling(t)
                local t2=tick() repeat task.wait() until not Flinging or tick()-t2>3
            end
            task.wait(0.2)
        end
    end)
end
local function StopFlingLoop() FlingLoop=false end

local SpinEnabled=false
local SpinSpeed=5
local SpinConn=nil
local AnimLockThread=nil
local function ApplyAnimLock(ch)
    if not ch then return end
    local h=ch:FindFirstChildOfClass("Humanoid") if h then h.AutoRotate=false end
    if AnimLockThread then task.cancel(AnimLockThread) AnimLockThread=nil end
    AnimLockThread=task.spawn(function()
        local a=ch:WaitForChild("Animate",3)
        while SpinEnabled and a and a.Parent do a.Disabled=true task.wait(0.2) end
    end)
end
local function RemoveAnimLock(ch)
    if not ch then return end
    local h=ch:FindFirstChildOfClass("Humanoid") if h then h.AutoRotate=true end
    if AnimLockThread then task.cancel(AnimLockThread) AnimLockThread=nil end
    local a=ch:FindFirstChild("Animate") if a then a.Disabled=false end
end
local function StartSpin()
    if SpinConn then return end
    SpinConn=RunService.RenderStepped:Connect(function(dt)
        if not SpinEnabled then return end
        local ch=LP.Character if not ch then return end
        local hrp=ch:FindFirstChild("HumanoidRootPart") if not hrp then return end
        hrp.CFrame=hrp.CFrame*CFrame.Angles(0,math.rad(SpinSpeed)*dt*60,0)
    end)
    ApplyAnimLock(LP.Character)
end
local function StopSpin()
    SpinEnabled=false
    if SpinConn then SpinConn:Disconnect() SpinConn=nil end
    RemoveAnimLock(LP.Character)
end
LP.CharacterAdded:Connect(function(c)
    if SpinEnabled then
        task.wait(0.5)
        ApplyAnimLock(c)
        if not SpinConn then StartSpin() end
    end
end)

local function closeAllFeatures()
    setNoclip(false)
    setInfiniteJump(false)
    setInstantInteract(false)
    setPromptESP(false)
    setRemoveFog(false)
    setNightVision(false)
    setHitboxEnabled(false)
    setAntiDecayEnabled(false)
    setPerfMonitorEnabled(false)
    State.ESPHighlightEnabled=false
    State.ESPNameEnabled=false
    State.ESPHealthEnabled=false
    State.SpeedEnabled=false
    State.JumpEnabled=false
    stopSpectate()
    stopFollow()
    StopFreecam()
    ToggleAntiFall(false)
    ToggleInteractESP(false)
    ESP_SETTINGS.HighlightEnabled=false
    StopFlingLoop()
    StopSpin()
    TP_Loop=false
    if TP_LoopConn then TP_LoopConn:Disconnect() TP_LoopConn=nil end
    setGuardEnabled(false)
    applyGuardSize(0)
    local _,h=getChar()
    if h then
        h.WalkSpeed=baseSpeed
        h.UseJumpPower=true
        h.JumpPower=BASE_JUMP
    end
    clearAllESP()
    saveElapsed()
end

local function onPlayerAdded(player)
    if player==LP then return end
    if State.ESPHighlightEnabled or State.ESPNameEnabled or State.ESPHealthEnabled then
        task.spawn(function() if player.Character then createPlayerESP(player) end end)
    end
    if State.HitboxEnabled then
        task.spawn(function() if player.Character then applyHitbox(player.Character) end end)
    end
    player.CharacterAdded:Connect(function(char)
        task.wait(0.5)
        if State.ESPHighlightEnabled or State.ESPNameEnabled or State.ESPHealthEnabled then createPlayerESP(player) end
        if State.HitboxEnabled then task.wait(0.2) applyHitbox(char) end
    end)
end
LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    if State.NoclipEnabled then setNoclip(true) end
    local _,h=getChar()
    if h then
        baseSpeed=h.WalkSpeed
        lastSetSpeed=baseSpeed
        updateBaseSpeedLbl()
        h.UseJumpPower=true
        h.JumpPower=State.JumpEnabled and State.CustomJump or BASE_JUMP
    end
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=LP then task.defer(createPlayerESP,p) end
    end
end)
for _,p in ipairs(Players:GetPlayers()) do onPlayerAdded(p) end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
    if spectateTarget==player then stopSpectate() end
    if followTarget==player then stopFollow() end
    clearPlayerESP(player)
end)
task.spawn(function()
    while task.wait(0.2) do
        if State.ESPHealthEnabled then updateESPLabels() end
        if State.PromptESPEnabled then
            updatePromptESPLabels()
            for prompt,d in pairs(PromptESPObjects) do
                if not prompt.Parent or not d.gui.Parent then clearPromptESP(prompt) end
            end
        end
    end
end)
local function runLoadScreen()
    local gui=new("ScreenGui",{Name="VoidLoad",ResetOnSpawn=false,IgnoreGuiInset=true,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=9999,Parent=PG})
    local scene=new("Frame",{Size=UD.fromScale(1,1),BackgroundTransparency=1,ClipsDescendants=true,ZIndex=1,Parent=gui})
    local deepBg=new("Frame",{Size=UD.fromScale(1,1),BackgroundColor3=Color3.fromRGB(10,3,22),BorderSizePixel=0,ZIndex=1,Parent=scene})
    local deepG=grad(deepBg,Color3.fromRGB(18,6,40),Color3.fromRGB(2,0,8),90)
    deepG.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(1,0.35)})
    local galaxyRoot=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromScale(2.1,.65),BackgroundTransparency=1,BorderSizePixel=0,Rotation=-22,ZIndex=2,Parent=scene})
    local band1=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromScale(1,1),BackgroundColor3=Color3.fromRGB(90,40,180),BackgroundTransparency=0.8,BorderSizePixel=0,Parent=galaxyRoot})
    corner(band1,400)
    local band2=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromScale(.82,.5),BackgroundColor3=Color3.fromRGB(150,90,240),BackgroundTransparency=0.72,BorderSizePixel=0,Parent=galaxyRoot})
    corner(band2,400)
    local band3=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromScale(.58,.24),BackgroundColor3=Color3.fromRGB(220,190,255),BackgroundTransparency=0.7,BorderSizePixel=0,Parent=galaxyRoot})
    corner(band3,400)
    local stars={}
    for i=1,90 do
        local sz=math.random(1,3)
        local cval=math.random(180,255)
        local s=new("Frame",{Position=UD.fromOffset(math.random(0,2000),math.random(0,1200)),Size=UD.fromOffset(sz,sz),BackgroundColor3=Color3.fromRGB(cval,cval-15,255),BackgroundTransparency=math.random(20,75)/100,BorderSizePixel=0,ZIndex=3,Parent=scene})
        corner(s,sz)
        table.insert(stars,{inst=s,phase=math.random()*math.pi*2,speed=math.random(10,40)/10,baseAlpha=s.BackgroundTransparency,driftY=math.random(2,7)/10})
    end
    local planets={}
    local function addPlanet(x,y,sz,c1,c2,rotSpd,floatAmp,floatSpd)
        local p=new("Frame",{Position=UD.fromOffset(x,y),Size=UD.fromOffset(sz,sz),BackgroundColor3=c1,BorderSizePixel=0,ZIndex=3,Parent=scene})
        corner(p,sz)
        local pg=grad(p,c1,c2,45)
        stroke(p,c2,1.2,0.35)
        local moonSz=math.max(4,math.floor(sz*0.14))
        local moon=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(moonSz,moonSz),BackgroundColor3=Color3.fromRGB(230,220,255),BorderSizePixel=0,ZIndex=4,Parent=p})
        corner(moon,moonSz)
        table.insert(planets,{inst=p,grad=pg,moon=moon,baseX=x,baseY=y,floatAmp=floatAmp,floatSpd=floatSpd,rot=0,rotSpd=rotSpd,phase=math.random()*math.pi*2})
    end
    addPlanet(60,100,90,Color3.fromRGB(120,60,200),Color3.fromRGB(40,15,80),10,7,0.6)
    addPlanet(1050,530,140,Color3.fromRGB(180,80,220),Color3.fromRGB(60,20,100),-6,12,0.42)
    addPlanet(880,80,50,Color3.fromRGB(150,120,255),Color3.fromRGB(60,40,140),14,5,0.85)
    local vstars={}
    local function addVStar(x,y,sz)
        local wrap=new("Frame",{Position=UD.fromOffset(x,y),Size=UD.fromOffset(sz,sz),BackgroundTransparency=1,ZIndex=4,Parent=scene})
        local glow=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(sz*3,sz*3),BackgroundColor3=Color3.fromRGB(180,120,255),BackgroundTransparency=0.85,BorderSizePixel=0,Parent=wrap})
        corner(glow,sz*3)
        local h1=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(sz*6,1),BackgroundColor3=Color3.fromRGB(230,210,255),BackgroundTransparency=0.4,BorderSizePixel=0,Parent=wrap})
        corner(h1,1)
        local h2=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(1,sz*6),BackgroundColor3=Color3.fromRGB(230,210,255),BackgroundTransparency=0.4,BorderSizePixel=0,Parent=wrap})
        corner(h2,1)
        local core=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(sz,sz),BackgroundColor3=Color3.fromRGB(255,235,255),BorderSizePixel=0,Parent=wrap})
        corner(core,sz)
        table.insert(vstars,{inst=wrap,core=core,glow=glow,h1=h1,h2=h2,phase=math.random()*math.pi*2,speed=math.random(15,45)/10,baseSize=sz})
    end
    addVStar(240,190,4)
    addVStar(1380,320,5)
    addVStar(680,520,3)
    addVStar(1620,700,4)
    addVStar(320,820,3)
    addVStar(1020,140,3)
    addVStar(1500,180,2)
    addVStar(500,650,2)
    local animConn=RunService.RenderStepped:Connect(function(dt)
        if not gui or not gui.Parent then if animConn then animConn:Disconnect() animConn=nil end return end
        local t=os.clock()
        for _,s in ipairs(stars) do
            local inst=s.inst
            if inst and inst.Parent then
                local pulse=(math.sin(t*s.speed+s.phase)+1)*0.5
                inst.BackgroundTransparency=s.baseAlpha+(1-s.baseAlpha)*(1-pulse)*0.45
                local pos=inst.Position
                local ny=pos.Y.Offset-s.driftY*dt*40
                if ny<-20 then ny=1220 end
                inst.Position=UD.new(pos.X.Scale,pos.X.Offset,pos.Y.Scale,ny)
            end
        end
        for _,p in ipairs(planets) do
            local inst=p.inst
            if inst and inst.Parent then
                p.phase=p.phase+dt*p.floatSpd
                local fy=math.sin(p.phase)*p.floatAmp
                local fx=math.cos(p.phase*0.7)*p.floatAmp*0.6
                inst.Position=UD.new(0,p.baseX+fx,0,p.baseY+fy)
                p.rot=p.rot+dt*p.rotSpd
                p.grad.Rotation=p.rot
                if p.moon and p.moon.Parent then
                    local ang=t*p.rotSpd*math.pi/180
                    p.moon.Position=UD.new(0.5+math.cos(ang)*0.62,0,0.5+math.sin(ang)*0.62,0)
                end
            end
        end
        for _,v in ipairs(vstars) do
            local inst=v.inst
            if inst and inst.Parent then
                local pulse=(math.sin(t*v.speed+v.phase)+1)*0.5
                local sc=0.75+pulse*0.55
                if v.core and v.core.Parent then v.core.Size=UD.fromOffset(v.baseSize*sc,v.baseSize*sc) end
                if v.glow and v.glow.Parent then
                    v.glow.Size=UD.fromOffset(v.baseSize*sc*3.4,v.baseSize*sc*3.4)
                    v.glow.BackgroundTransparency=0.75+pulse*0.15
                end
                if v.h1 and v.h1.Parent then
                    v.h1.BackgroundTransparency=0.3+pulse*0.4
                    v.h1.Size=UD.fromOffset(v.baseSize*sc*7,1)
                end
                if v.h2 and v.h2.Parent then
                    v.h2.BackgroundTransparency=0.3+pulse*0.4
                    v.h2.Size=UD.fromOffset(1,v.baseSize*sc*7)
                end
            end
        end
    end)
    local mask=new("Frame",{Size=UD.fromScale(1,1),BackgroundColor3=C.Void,BackgroundTransparency=0,BorderSizePixel=0,ZIndex=50,Parent=gui})
    local splash=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(260,130),BackgroundColor3=C.Bg,BorderSizePixel=0,Visible=false,ZIndex=100,Parent=gui})
    corner(splash,6)
    stroke(splash,C.Cyan,1,0.4)
    techCorners(splash,C.Cyan,12,2,0.1)
    local splashScale=new("UIScale",{Scale=0.8,Parent=splash})
    local logoBox=new("Frame",{AnchorPoint=Vector2.new(.5,0),Position=UD.new(.5,0,0,16),Size=UD.fromOffset(44,44),BackgroundTransparency=1,Parent=splash})
    local oRing=ring(logoBox,44,C.Cyan,1.5,0.25)
    local mRing=ring(logoBox,32,C.Purple,1.2,0.35)
    local dCore=diamond(logoBox,12,12,20,C.Cyan,0)
    grad(dCore,C.Cyan,C.Purple,45)
    diamond(logoBox,17,17,10,C.Bg,0)
    new("TextLabel",{Position=UD.new(0,0,0,68),Size=UD.new(1,0,0,16),BackgroundTransparency=1,Text="V O I D",TextColor3=C.Text,Font=Enum.Font.GothamBold,TextSize=14,Parent=splash})
    new("TextLabel",{Position=UD.new(0,0,0,86),Size=UD.new(1,0,0,12),BackgroundTransparency=1,Text="INITIALIZING",TextColor3=C.Dim,Font=Enum.Font.Code,TextSize=9,Parent=splash})
    local sBar=new("Frame",{AnchorPoint=Vector2.new(.5,0),Position=UD.new(.5,0,0,106),Size=UD.fromOffset(180,3),BackgroundColor3=C.Panel2,BorderSizePixel=0,Parent=splash})
    corner(sBar,2)
    local sFill=new("Frame",{Size=UD.new(0,0,1,0),BackgroundColor3=C.Cyan,BorderSizePixel=0,Parent=sBar})
    corner(sFill,2)
    grad(sFill,C.Cyan,C.Purple,0)
    local root=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(340,140),BackgroundColor3=C.Bg,BorderSizePixel=0,Visible=false,ZIndex=101,Parent=gui})
    corner(root,6)
    stroke(root,C.Cyan,1,0.4)
    techCorners(root,C.Cyan,14,2,0.1)
    local scale=fitScale(root,340,40,0.65)
    local header=new("Frame",{Size=UD.new(1,0,0,26),BackgroundColor3=C.Panel,BorderSizePixel=0,Parent=root})
    corner(header,6)
    new("Frame",{Position=UD.new(0,0,0,20),Size=UD.new(1,0,0,6),BackgroundColor3=C.Panel,BorderSizePixel=0,Parent=root})
    diamond(header,10,8,10,C.Cyan,0)
    new("TextLabel",{Position=UD.fromOffset(26,0),Size=UD.new(1,-90,1,0),BackgroundTransparency=1,Text="VOID  //  INJECTION",TextColor3=C.Text,Font=Enum.Font.GothamBold,TextSize=10,TextXAlignment=Enum.TextXAlignment.Left,Parent=header})
    new("TextLabel",{Position=UD.new(1,-70,0,0),Size=UD.fromOffset(62,26),BackgroundTransparency=1,Text="SECURE",TextColor3=C.Green,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Right,Parent=header})
    new("Frame",{Position=UD.new(0,0,0,26),Size=UD.new(1,0,0,1),BackgroundColor3=C.Line,BackgroundTransparency=0.5,BorderSizePixel=0,Parent=root})
    local pArea=new("Frame",{Position=UD.fromOffset(12,36),Size=UD.fromOffset(96,94),BackgroundColor3=C.Panel,BorderSizePixel=0,Parent=root})
    corner(pArea,5)
    stroke(pArea,C.Line,1,0.5)
    local avBox=new("Frame",{AnchorPoint=Vector2.new(.5,0),Position=UD.new(.5,0,0,8),Size=UD.fromOffset(48,48),BackgroundTransparency=1,Parent=pArea})
    local avRing=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(48,48),BackgroundTransparency=1,Parent=avBox})
    corner(avRing,24)
    stroke(avRing,C.Cyan,1.2,0.3)
    local avImg=new("ImageLabel",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(40,40),BackgroundColor3=C.Panel2,BorderSizePixel=0,Image="",Parent=avBox})
    corner(avImg,20)
    stroke(avImg,C.Line,1,0.3)
    local pNameLbl=new("TextLabel",{Position=UD.fromOffset(4,60),Size=UD.new(1,-8,0,12),BackgroundTransparency=1,Text="Player",TextColor3=C.Text,Font=Enum.Font.GothamBold,TextSize=9,TextTruncate=Enum.TextTruncate.AtEnd,Parent=pArea})
    local uidLbl=new("TextLabel",{Position=UD.fromOffset(4,74),Size=UD.new(1,-8,0,10),BackgroundTransparency=1,Text="UID 000000",TextColor3=C.Dim,Font=Enum.Font.Code,TextSize=8,TextTruncate=Enum.TextTruncate.AtEnd,Parent=pArea})
    local lArea=new("Frame",{Position=UD.fromOffset(116,36),Size=UD.fromOffset(212,94),BackgroundColor3=C.Panel,BorderSizePixel=0,Parent=root})
    corner(lArea,5)
    stroke(lArea,C.Line,1,0.5)
    local spinBox=new("Frame",{Position=UD.fromOffset(10,22),Size=UD.fromOffset(38,38),BackgroundTransparency=1,Parent=lArea})
    local spinOut=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(38,38),BackgroundTransparency=1,Parent=spinBox})
    corner(spinOut,19)
    stroke(spinOut,C.Cyan,1.4,0.3)
    local spinOutDot=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.new(1,0,.5,0),Size=UD.fromOffset(5,5),BackgroundColor3=C.Cyan,BorderSizePixel=0,Parent=spinOut})
    corner(spinOutDot,2.5)
    local spinMid=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(24,24),BackgroundTransparency=1,Parent=spinBox})
    corner(spinMid,12)
    stroke(spinMid,C.Purple,1.2,0.4)
    local spinCore=diamond(spinBox,13,13,12,C.Cyan,0)
    grad(spinCore,C.Cyan,C.Purple,45)
    local titleLbl=new("TextLabel",{Position=UD.fromOffset(58,10),Size=UD.new(1,-68,0,14),BackgroundTransparency=1,Text="Injecting...",TextColor3=C.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=lArea})
    local subLbl=new("TextLabel",{Position=UD.fromOffset(58,26),Size=UD.new(1,-68,0,11),BackgroundTransparency=1,Text="INJECT  CORE",TextColor3=C.Dim,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,Parent=lArea})
    local pctLbl=new("TextLabel",{Position=UD.fromOffset(58,40),Size=UD.new(1,-68,0,16),BackgroundTransparency=1,Text="  0%",TextColor3=C.Cyan,Font=Enum.Font.Code,TextSize=14,TextXAlignment=Enum.TextXAlignment.Left,Parent=lArea})
    local barBg=new("Frame",{Position=UD.fromOffset(58,64),Size=UD.new(1,-68,0,5),BackgroundColor3=C.Panel2,BorderSizePixel=0,Parent=lArea})
    corner(barBg,3)
    local barFill=new("Frame",{Size=UD.new(0,0,1,0),BackgroundColor3=C.Cyan,BorderSizePixel=0,Parent=barBg})
    corner(barFill,3)
    grad(barFill,C.Cyan,C.Purple,0)
    local streamLbl=new("TextLabel",{Position=UD.fromOffset(58,74),Size=UD.new(1,-68,0,11),BackgroundTransparency=1,Text=">> 0000 0000 0000",TextColor3=C.Dim,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=lArea})
    task.spawn(function()
        local ok,th=pcall(function() return Players:GetUserThumbnailAsync(LP.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size100x100) end)
        if ok and th then avImg.Image=th end
    end)
    pNameLbl.Text=LP.Name
    uidLbl.Text="UID "..LP.UserId
    local okCard=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(320,110),BackgroundColor3=C.Bg,BorderSizePixel=0,Visible=false,ZIndex=101,Parent=gui})
    corner(okCard,6)
    stroke(okCard,C.Green,1,0.35)
    techCorners(okCard,C.Green,12,2,0.15)
    local okScale=new("UIScale",{Scale=0.9,Parent=okCard})
    local pulseOuter=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromOffset(46,42),Size=UD.fromOffset(42,42),BackgroundTransparency=1,Parent=okCard})
    corner(pulseOuter,21)
    stroke(pulseOuter,C.Green,1.2,0.7)
    local checkBox=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromOffset(46,42),Size=UD.fromOffset(22,22),BackgroundTransparency=1,Parent=okCard})
    for _,cfg in ipairs({{7,12,9,2.5,45},{14,9,15,2.5,-48}}) do
        local f=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromOffset(cfg[1],cfg[2]),Size=UD.fromOffset(cfg[3],cfg[4]),Rotation=cfg[5],BackgroundColor3=C.Green,BorderSizePixel=0,Parent=checkBox})
        corner(f,1.5)
    end
    new("TextLabel",{Position=UD.fromOffset(80,26),Size=UD.new(1,-90,0,16),BackgroundTransparency=1,Text="Script Loaded",TextColor3=C.Text,Font=Enum.Font.GothamBold,TextSize=13,TextXAlignment=Enum.TextXAlignment.Left,Parent=okCard})
    new("TextLabel",{Position=UD.fromOffset(80,46),Size=UD.new(1,-90,0,32),BackgroundTransparency=1,Text="Network latency may significantly extend the load time",TextColor3=C.Dim,Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=true,Parent=okCard})
    local function runLoader(title,sub,accent,dur)
        root.Visible=true
        titleLbl.Text=title
        subLbl.Text=sub
        root:FindFirstChildOfClass("UIStroke").Color=accent
        pctLbl.TextColor3=accent
        local so=spinOut:FindFirstChildOfClass("UIStroke")
        if so then so.Color=accent end
        spinOutDot.BackgroundColor3=accent
        spinCore.BackgroundColor3=accent
        barFill.BackgroundColor3=accent
        scale.Scale=0.82
        tw(scale,0.55,{Scale=1},Enum.EasingStyle.Back)
        task.wait(0.14)
        local a1,a2=0,0
        local c1=RunService.RenderStepped:Connect(function(dt) a1=a1+dt*300 a2=a2-dt*200 spinOut.Rotation=a1 spinMid.Rotation=a2 end)
        local acc=0
        local c2=RunService.RenderStepped:Connect(function(dt)
            acc=acc+dt
            if acc>0.09 then acc=0 streamLbl.Text=">> "..hex(4).." "..hex(4).." "..hex(4) end
        end)
        local t0=os.clock()
        local c3=RunService.RenderStepped:Connect(function()
            local t=math.clamp((os.clock()-t0)/dur,0,1)
            local e=1-(1-t)^2
            barFill.Size=UD.new(e,0,1,0)
            pctLbl.Text=string.format("  %d%%",math.floor(e*100))
        end)
        task.wait(dur)
        c3:Disconnect()
        barFill.Size=UD.new(1,0,1,0)
        pctLbl.Text="  100%"
        task.wait(0.2)
        c1:Disconnect()
        c2:Disconnect()
        tw(scale,0.32,{Scale=0.9},Enum.EasingStyle.Back)
        task.wait(0.34)
        root.Visible=false
    end
    task.wait(0.1)
    local aS=makeAlpha(splash)
    splash.Visible=true
    splashScale.Scale=0.78
    aS.set(1)
    tw(splashScale,0.7,{Scale=1},Enum.EasingStyle.Back)
    aS.tweenTo(0,0.7)
    task.wait(0.95)
    tw(mask,1.8,{BackgroundTransparency=0.35},Enum.EasingStyle.Quart)
    local a=0
    local sC=RunService.RenderStepped:Connect(function(dt) a=a+dt*90 oRing.Rotation=a mRing.Rotation=-a*0.7 end)
    local t0=os.clock()
    local bC=RunService.RenderStepped:Connect(function()
        local t=math.clamp((os.clock()-t0)/1.8,0,1)
        sFill.Size=UD.new(1-(1-t)^2,0,1,0)
    end)
    task.wait(1.9)
    bC:Disconnect()
    sC:Disconnect()
    aS.tweenTo(1,0.42)
    task.wait(0.45)
    splash.Visible=false
    splash:Destroy()
    task.wait(0.4)
    runLoader("Injecting script core...","INJECT  CORE",C.Cyan,1.6)
    task.wait(0.12)
    runLoader("Loading feature modules...","LOAD  FEATURES",C.Purple,1.4)
    task.wait(0.12)
    local aO=makeAlpha(okCard)
    okCard.Visible=true
    okScale.Scale=0.8
    aO.set(1)
    tw(okScale,0.6,{Scale=1},Enum.EasingStyle.Back)
    aO.tweenTo(0,0.6)
    local pC=RunService.RenderStepped:Connect(function(dt) pulseOuter.Rotation=pulseOuter.Rotation+dt*200 end)
    task.wait(1.6)
    pC:Disconnect()
    aO.tweenTo(1,0.35)
    task.wait(0.37)
    okCard.Visible=false
    okCard:Destroy()
    root:Destroy()
    tw(mask,0.7,{BackgroundTransparency=0},Enum.EasingStyle.Quart)
    task.wait(0.72)
    if animConn then animConn:Disconnect() animConn=nil end
    gui:Destroy()
end

-- ============ ZvmUI 库 ============
local PresetThemes={
    purple={
        Accent=Color3.fromRGB(124,108,255),
        AccentSoft=Color3.fromRGB(162,136,255),
        HasBackground=true,
        Background=Color3.fromRGB(19,19,27),
        BackgroundTop=Color3.fromRGB(31,30,45),
        Surface=Color3.fromRGB(31,31,44),
        SurfaceHover=Color3.fromRGB(44,44,62),
        Track=Color3.fromRGB(48,48,68),
        Text=Color3.fromRGB(238,238,248),
        SubText=Color3.fromRGB(150,150,180),
        Stroke=Color3.fromRGB(58,58,84),
    },
    blue={
        Accent=Color3.fromRGB(65,145,255),
        AccentSoft=Color3.fromRGB(120,180,255),
        HasBackground=false,
        Background=Color3.fromRGB(11,18,34),
        BackgroundTop=Color3.fromRGB(16,28,52),
        Surface=Color3.fromRGB(20,32,56),
        SurfaceHover=Color3.fromRGB(30,46,78),
        Track=Color3.fromRGB(36,52,84),
        Text=Color3.fromRGB(230,240,255),
        SubText=Color3.fromRGB(140,165,210),
        Stroke=Color3.fromRGB(40,60,100),
    },
}
local Theme={}
for k,v in pairs(PresetThemes.purple) do Theme[k]=v end
local ZvmUI={Theme=Theme}
function ZvmUI.ApplyTheme(name)
    local t=PresetThemes[name] or PresetThemes.purple
    for k,v in pairs(t) do Theme[k]=v end
end
ZvmUI.ApplyTheme(THEME_NAME)

local Animator={}
Animator.__index=Animator
local animators={}
local loopConnection=nil
local function stepAnimators(dt)
    dt=math.min(dt,1/30)
    local dead=nil
    for a in pairs(animators) do
        if not a.Object or not a.Object.Parent then
            dead=dead or {}
            dead[#dead+1]=a
        elseif a.Active then
            local moving=false
            for i=1,#a.Springs do
                local s=a.Springs[i]
                local diff=s.Target-s.Value
                if math.abs(diff)>0.00005 or math.abs(s.Velocity)>0.00005 then
                    local accel=diff*a.Stiffness-s.Velocity*a.Damping
                    s.Velocity=s.Velocity+accel*dt
                    s.Value=s.Value+s.Velocity*dt
                    moving=true
                else
                    s.Value=s.Target
                    s.Velocity=0
                end
            end
            a:Write()
            if not moving then a.Active=false end
        end
    end
    if dead then
        for _,a in ipairs(dead) do animators[a]=nil end
    end
end
function Animator.new(object,property,stiffness,damping,clampMin)
    local self=setmetatable({},Animator)
    self.Object=object
    self.Property=property
    self.Stiffness=stiffness or 340
    self.Damping=damping or 22
    self.ClampMin=clampMin
    self.Active=false
    local value=object[property]
    local kind=typeof(value)
    self.Kind=kind
    if kind=="number" then
        self.Springs={{Value=value,Target=value,Velocity=0}}
    elseif kind=="Color3" then
        self.Springs={{
            {Value=value.R,Target=value.R,Velocity=0},
            {Value=value.G,Target=value.G,Velocity=0},
            {Value=value.B,Target=value.B,Velocity=0},
        }}
    elseif kind=="UDim2" then
        self.Springs={
            {Value=value.X.Scale,Target=value.X.Scale,Velocity=0},
            {Value=value.X.Offset,Target=value.X.Offset,Velocity=0},
            {Value=value.Y.Scale,Target=value.Y.Scale,Velocity=0},
            {Value=value.Y.Offset,Target=value.Y.Offset,Velocity=0},
        }
    else
        self.Springs={{Value=0,Target=0,Velocity=0}}
    end
    if not loopConnection then loopConnection=RunService.Heartbeat:Connect(stepAnimators) end
    animators[self]=true
    return self
end
function Animator:Write()
    local s=self.Springs
    if self.Kind=="number" then
        local v=s[1].Value
        if self.ClampMin and v<self.ClampMin then v=self.ClampMin end
        self.Object[self.Property]=v
    elseif self.Kind=="Color3" then
        self.Object[self.Property]=Color3.new(s[1].Value,s[2].Value,s[3].Value)
    elseif self.Kind=="UDim2" then
        self.Object[self.Property]=UDim2.new(s[1].Value,s[2].Value,s[3].Value,s[4].Value)
    end
end
function Animator:Set(target)
    local s=self.Springs
    if self.Kind=="number" then
        s[1].Target=target
    elseif self.Kind=="Color3" then
        s[1].Target=target.R
        s[2].Target=target.G
        s[3].Target=target.B
    elseif self.Kind=="UDim2" then
        s[1].Target=target.X.Scale
        s[2].Target=target.X.Offset
        s[3].Target=target.Y.Scale
        s[4].Target=target.Y.Offset
    end
    self.Active=true
end
function Animator:Snap(target)
    self:Set(target)
    local s=self.Springs
    for i=1,#s do
        s[i].Value=s[i].Target
        s[i].Velocity=0
    end
    self:Write()
    self.Active=false
end

local function createUICorner(parent,radius)
    local c=Instance.new("UICorner")
    c.CornerRadius=UDim.new(0,radius)
    c.Parent=parent
    return c
end
local function createUIStroke(parent,color,thickness,transparency)
    local s=Instance.new("UIStroke")
    s.Color=color or Theme.Stroke
    s.Thickness=thickness or 1
    s.Transparency=transparency or 0
    s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
    s.Parent=parent
    return s
end
local function createBall(parent,size,colorA,colorB)
    local ball=Instance.new("Frame")
    ball.Size=UDim2.fromOffset(size,size)
    ball.AnchorPoint=Vector2.new(0.5,0.5)
    ball.BackgroundColor3=colorA
    ball.BorderSizePixel=0
    ball.ZIndex=500
    ball.Parent=parent
    createUICorner(ball,size)
    local g=Instance.new("UIGradient")
    g.Color=ColorSequence.new(colorA,colorB)
    g.Rotation=45
    g.Parent=ball
    return ball
end
local function flyBalls(parent,origin,target,duration,onDone)
    local ballA=createBall(parent,24,Theme.Accent,Theme.AccentSoft)
    local ballB=createBall(parent,15,Theme.AccentSoft,Theme.Accent)
    local elapsed=0
    local conn
    conn=RunService.Heartbeat:Connect(function(dt)
        if not ballA.Parent or not ballB.Parent then
            conn:Disconnect()
            return
        end
        elapsed=elapsed+dt
        local raw=math.clamp(elapsed/duration,0,1)
        local t=1-(1-raw)^3
        local cx=origin.X+(target.X-origin.X)*t
        local cy=origin.Y+(target.Y-origin.Y)*t
        local envelope=math.sin(raw*math.pi)
        local amp=54*envelope
        local spin=raw*math.pi*2.8
        local ax=math.cos(spin)*amp
        local ay=math.sin(spin)*amp*0.55
        ballA.Position=UDim2.fromOffset(cx+ax,cy+ay)
        ballB.Position=UDim2.fromOffset(cx-ax,cy-ay)
        local shrink=raw>0.82 and (1-(raw-0.82)/0.18) or 1
        ballA.Size=UDim2.fromOffset(24*math.max(shrink,0.01),24*math.max(shrink,0.01))
        ballB.Size=UDim2.fromOffset(15*math.max(shrink,0.01),15*math.max(shrink,0.01))
        if raw>=1 then
            conn:Disconnect()
            ballA:Destroy()
            ballB:Destroy()
            if onDone then onDone() end
        end
    end)
end
local function makeTitleButton(parent,text,xOffset,hoverColor)
    local btn=Instance.new("TextButton")
    btn.Size=UDim2.fromOffset(30,30)
    btn.Position=UDim2.new(1,xOffset,0,17)
    btn.BackgroundColor3=Theme.Surface
    btn.Text=text
    btn.TextColor3=Theme.SubText
    btn.TextSize=13
    btn.Font=Enum.Font.GothamBold
    btn.AutoButtonColor=false
    btn.BorderSizePixel=0
    btn.Parent=parent
    createUICorner(btn,10)
    local scale=Instance.new("UIScale")
    scale.Parent=btn
    local scaleAnim=Animator.new(scale,"Scale",620,14)
    local bgAnim=Animator.new(btn,"BackgroundColor3",340,24)
    local colorAnim=Animator.new(btn,"TextColor3",340,24)
    btn.MouseEnter:Connect(function()
        bgAnim:Set(hoverColor)
        colorAnim:Set(Theme.Text)
        scaleAnim:Set(1.08)
    end)
    btn.MouseLeave:Connect(function()
        bgAnim:Set(Theme.Surface)
        colorAnim:Set(Theme.SubText)
        scaleAnim:Set(1)
    end)
    btn.MouseButton1Down:Connect(function() scaleAnim:Set(0.86) end)
    btn.MouseButton1Up:Connect(function() scaleAnim:Set(1) end)
    return btn
end

local Window={}
Window.__index=Window
function Window:_registerText(target,value,property,transform)
    property=property or "Text"
    transform=transform or function(s) return s end
    if type(value)=="table" then
        table.insert(self._localizers,{target=target,value=value,property=property,transform=transform})
        target[property]=transform(value[self._locale] or value.en or value.zh or "")
    else
        target[property]=transform(value or "")
    end
end
function Window:SetLocale(locale)
    if locale~="zh" and locale~="en" then return end
    self._locale=locale
    for _,e in ipairs(self._localizers) do
        if e.target and e.target.Parent then
            e.target[e.property]=e.transform(e.value[locale] or e.value.en or e.value.zh or "")
        end
    end
    if self._langButton and self._langButton.Parent then
        self._langButton.Text=(locale=="zh") and "中" or "EN"
    end
    if self._onLocaleChange then self._onLocaleChange(locale) end
end
function Window:_register(element)
    self._index=self._index+1
    element.LayoutOrder=self._index
    local scale=Instance.new("UIScale")
    scale.Scale=0.8
    scale.Parent=element
    local anim=Animator.new(scale,"Scale",560,15)
    task.delay(self._index*0.03,function() if element.Parent then anim:Set(1) end end)
    return anim
end
function Window:Tab(options)
    options=options or {}
    local tabId=options.Id or tostring(math.random(1,100000))
    local page=Instance.new("ScrollingFrame")
    page.Size=UDim2.fromScale(1,1)
    page.BackgroundTransparency=1
    page.BorderSizePixel=0
    page.ScrollBarThickness=3
    page.ScrollBarImageColor3=Theme.Accent
    page.ScrollBarImageTransparency=0.5
    page.CanvasSize=UDim2.new()
    page.AutomaticCanvasSize=Enum.AutomaticSize.Y
    page.ScrollingDirection=Enum.ScrollingDirection.Y
    page.Visible=false
    page.Parent=self.ContentContainer
    self.Pages[tabId]=page
    local layout=Instance.new("UIListLayout")
    layout.Padding=UDim.new(0,10)
    layout.SortOrder=Enum.SortOrder.LayoutOrder
    layout.Parent=page
    local pad=Instance.new("UIPadding")
    pad.PaddingLeft=UDim.new(0,4)
    pad.PaddingRight=UDim.new(0,16)
    pad.PaddingTop=UDim.new(0,4)
    pad.PaddingBottom=UDim.new(0,20)
    pad.Parent=page
    if not self._pageAnimCache[tabId] then
        local ps=Instance.new("UIScale")
        ps.Parent=page
        self._pageAnimCache[tabId]={Scale=Animator.new(ps,"Scale",500,20),Pos=Animator.new(page,"Position",500,20)}
    end
    local tabBtn=Instance.new("TextButton")
    tabBtn.Size=UDim2.new(1,-16,0,42)
    tabBtn.BackgroundTransparency=1
    tabBtn.Text=""
    tabBtn.AutoButtonColor=false
    tabBtn.Parent=self.TabButtonsContainer
    createUICorner(tabBtn,10)
    local tabLabel=Instance.new("TextLabel")
    tabLabel.Size=UDim2.fromScale(1,1)
    tabLabel.BackgroundTransparency=1
    tabLabel.TextColor3=Theme.SubText
    tabLabel.TextSize=14
    tabLabel.Font=Enum.Font.GothamMedium
    tabLabel.TextXAlignment=Enum.TextXAlignment.Left
    tabLabel.Parent=tabBtn
    local tp=Instance.new("UIPadding")
    tp.PaddingLeft=UDim.new(0,16)
    tp.Parent=tabLabel
    self:_registerText(tabLabel,options.Text or "Tab")
    self._tabCount=self._tabCount+1
    tabBtn.LayoutOrder=self._tabCount
    local textColorAnim=Animator.new(tabLabel,"TextColor3",340,24)
    local function updateHighlight(instant)
        if not tabBtn.Parent or not self.Sidebar.Parent then return end
        local targetY=tabBtn.AbsolutePosition.Y-self.Sidebar.AbsolutePosition.Y
        if instant then
            self.TabHighlightAnim:Snap(UDim2.fromOffset(8,targetY))
        else
            self.TabHighlightAnim:Set(UDim2.fromOffset(8,targetY))
        end
    end
    tabBtn.MouseButton1Click:Connect(function()
        if self.ActiveTab==tabId then return end
        for id,p in pairs(self.Pages) do
            p.Visible=false
            p.Position=UDim2.fromOffset(0,5)
            if self._pageAnimCache[id] then self._pageAnimCache[id].Scale:Set(0.95) end
        end
        page.Visible=true
        self.ActiveTab=tabId
        self.Content=page
        if self._pageAnimCache[tabId] then
            self._pageAnimCache[tabId].Scale:Set(1)
            self._pageAnimCache[tabId].Pos:Set(UDim2.fromOffset(0,0))
        end
        for _,ob in ipairs(self.TabButtonsContainer:GetChildren()) do
            if ob:IsA("TextButton") then
                local lbl=ob:FindFirstChildOfClass("TextLabel")
                if lbl then
                    Animator.new(lbl,"TextColor3",340,24):Set(ob==tabBtn and Theme.Text or Theme.SubText)
                end
            end
        end
        updateHighlight(false)
        if self.TabHighlight.BackgroundTransparency>0 then
            Animator.new(self.TabHighlight,"BackgroundTransparency",340,24):Set(0)
        end
    end)
    tabBtn.MouseEnter:Connect(function() if self.ActiveTab~=tabId then textColorAnim:Set(Theme.Text) end end)
    tabBtn.MouseLeave:Connect(function() if self.ActiveTab~=tabId then textColorAnim:Set(Theme.SubText) end end)
    if self._tabCount==1 then
        task.defer(function()
            local conn
            conn=tabBtn:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
                if tabBtn.AbsolutePosition.Y>0 then
                    conn:Disconnect()
                    updateHighlight(true)
                    tabBtn.MouseButton1Click:Fire()
                    self.TabHighlight.BackgroundTransparency=0
                end
            end)
        end)
    end
    self.Content=page
    return page
end
function Window:Button(options)
    options=options or {}
    local button=Instance.new("TextButton")
    button.Size=UDim2.new(1,0,0,42)
    button.BackgroundColor3=Theme.Surface
    button.Text=""
    button.AutoButtonColor=false
    button.BorderSizePixel=0
    button.Parent=self.Content
    createUICorner(button,12)
    button:SetAttribute("NoWindowDrag",true)
    local st=createUIStroke(button,Theme.Stroke,1)
    local label=Instance.new("TextLabel")
    label.Size=UDim2.new(1,-28,1,0)
    label.Position=UDim2.fromOffset(16,0)
    label.BackgroundTransparency=1
    label.TextColor3=Theme.Text
    label.TextSize=14
    label.Font=Enum.Font.GothamMedium
    label.TextXAlignment=Enum.TextXAlignment.Left
    label.Parent=button
    self:_registerText(label,options.Text or "Button")
    local bgAnim=Animator.new(button,"BackgroundColor3",340,24)
    local stAnim=Animator.new(st,"Color",340,24)
    local scaleAnim=self:_register(button)
    button.MouseEnter:Connect(function()
        bgAnim:Set(Theme.SurfaceHover)
        stAnim:Set(Theme.Accent)
        scaleAnim:Set(1.025)
    end)
    button.MouseLeave:Connect(function()
        bgAnim:Set(Theme.Surface)
        stAnim:Set(Theme.Stroke)
        scaleAnim:Set(1)
    end)
    button.MouseButton1Down:Connect(function() scaleAnim:Set(0.92) end)
    button.MouseButton1Up:Connect(function() scaleAnim:Set(1) end)
    button.MouseButton1Click:Connect(function() if options.Callback then task.spawn(options.Callback) end end)
    return button
end
function Window:Toggle(options)
    options=options or {}
    local row=Instance.new("Frame")
    row.Size=UDim2.new(1,0,0,44)
    row.BackgroundColor3=Theme.Surface
    row.BorderSizePixel=0
    row.Active=true
    row.Parent=self.Content
    createUICorner(row,12)
    row:SetAttribute("NoWindowDrag",true)
    local st=createUIStroke(row,Theme.Stroke,1)
    local label=Instance.new("TextLabel")
    label.Size=UDim2.new(1,-96,1,0)
    label.Position=UDim2.fromOffset(16,0)
    label.BackgroundTransparency=1
    label.TextColor3=Theme.Text
    label.TextSize=14
    label.Font=Enum.Font.GothamMedium
    label.TextXAlignment=Enum.TextXAlignment.Left
    label.Parent=row
    self:_registerText(label,options.Text or "Toggle")
    local track=Instance.new("Frame")
    track.Size=UDim2.fromOffset(46,24)
    track.Position=UDim2.new(1,-62,0.5,-12)
    track.BackgroundColor3=Theme.Track
    track.BorderSizePixel=0
    track.Parent=row
    createUICorner(track,12)
    local knob=Instance.new("Frame")
    knob.Size=UDim2.fromOffset(18,18)
    knob.Position=UDim2.fromOffset(3,3)
    knob.BackgroundColor3=Theme.SubText
    knob.BorderSizePixel=0
    knob.Parent=track
    createUICorner(knob,9)
    local knobScale=Instance.new("UIScale")
    knobScale.Parent=knob
    local bgAnim=Animator.new(row,"BackgroundColor3",340,24)
    local trackAnim=Animator.new(track,"BackgroundColor3",380,20)
    local knobPosAnim=Animator.new(knob,"Position",460,17)
    local knobColorAnim=Animator.new(knob,"BackgroundColor3",380,20)
    local knobScaleAnim=Animator.new(knobScale,"Scale",560,12)
    local rowScaleAnim=self:_register(row)
    local value=options.Default or false
    local function apply(state,instant)
        if instant then
            trackAnim:Snap(state and Theme.Accent or Theme.Track)
            knobPosAnim:Snap(state and UDim2.fromOffset(25,3) or UDim2.fromOffset(3,3))
            knobColorAnim:Snap(state and Color3.fromRGB(255,255,255) or Theme.SubText)
        else
            trackAnim:Set(state and Theme.Accent or Theme.Track)
            knobPosAnim:Set(state and UDim2.fromOffset(25,3) or UDim2.fromOffset(3,3))
            knobColorAnim:Set(state and Color3.fromRGB(255,255,255) or Theme.SubText)
        end
    end
    apply(value,true)
    row.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            rowScaleAnim:Set(0.955)
            knobScaleAnim:Set(1.32)
            task.delay(0.11,function()
                if row.Parent then rowScaleAnim:Set(1) end
                if knob.Parent then knobScaleAnim:Set(1) end
            end)
            value=not value
            apply(value,false)
            if options.Callback then task.spawn(options.Callback,value) end
        end
    end)
    row.MouseEnter:Connect(function() bgAnim:Set(Theme.SurfaceHover) st.Color=Theme.Accent end)
    row.MouseLeave:Connect(function() bgAnim:Set(Theme.Surface) st.Color=Theme.Stroke end)
    return row
end
function Window:Slider(options)
    options=options or {}
    local minValue,maxValue=options.Min or 0,options.Max or 100
    local defaultValue=options.Default or minValue
    local suffix=options.Suffix or ""
    local container=Instance.new("Frame")
    container.Size=UDim2.new(1,0,0,64)
    container.BackgroundColor3=Theme.Surface
    container.BorderSizePixel=0
    container.Active=true
    container.Parent=self.Content
    createUICorner(container,12)
    container:SetAttribute("NoWindowDrag",true)
    local st=createUIStroke(container,Theme.Stroke,1)
    local label=Instance.new("TextLabel")
    label.Size=UDim2.new(1,-110,0,20)
    label.Position=UDim2.fromOffset(16,12)
    label.BackgroundTransparency=1
    label.TextColor3=Theme.Text
    label.TextSize=14
    label.Font=Enum.Font.GothamMedium
    label.TextXAlignment=Enum.TextXAlignment.Left
    label.Parent=container
    self:_registerText(label,options.Text or "Slider")
    local valueLabel=Instance.new("TextLabel")
    valueLabel.Size=UDim2.new(0,90,0,20)
    valueLabel.Position=UDim2.new(1,-106,0,12)
    valueLabel.BackgroundTransparency=1
    valueLabel.Text=tostring(defaultValue)..suffix
    valueLabel.TextColor3=Theme.AccentSoft
    valueLabel.TextSize=14
    valueLabel.Font=Enum.Font.GothamBold
    valueLabel.TextXAlignment=Enum.TextXAlignment.Right
    valueLabel.Parent=container
    local track=Instance.new("Frame")
    track.Size=UDim2.new(1,-32,0,8)
    track.Position=UDim2.fromOffset(16,44)
    track.BackgroundColor3=Theme.Track
    track.BorderSizePixel=0
    track.Parent=container
    createUICorner(track,4)
    local fill=Instance.new("Frame")
    fill.Size=UDim2.fromScale(0,1)
    fill.BackgroundColor3=Theme.Accent
    fill.BorderSizePixel=0
    fill.Parent=track
    createUICorner(fill,4)
    local knob=Instance.new("Frame")
    knob.Size=UDim2.fromOffset(18,18)
    knob.AnchorPoint=Vector2.new(0.5,0.5)
    knob.Position=UDim2.new(0,0,0.5,0)
    knob.BackgroundColor3=Color3.fromRGB(255,255,255)
    knob.BorderSizePixel=0
    knob.ZIndex=3
    knob.Parent=track
    createUICorner(knob,9)
    local knobScale=Instance.new("UIScale")
    knobScale.Parent=knob
    local fillAnim=Animator.new(fill,"Size",720,46)
    local knobAnim=Animator.new(knob,"Position",720,46)
    local knobScaleAnim=Animator.new(knobScale,"Scale",520,14)
    self:_register(container)
    local dragging=false
    local function setValue(value,instant)
        value=math.clamp(value,minValue,maxValue)
        local rel=(maxValue==minValue) and 0 or (value-minValue)/(maxValue-minValue)
        if instant then
            fillAnim:Snap(UDim2.fromScale(rel,1))
            knobAnim:Snap(UDim2.new(rel,0,0.5,0))
        else
            fillAnim:Set(UDim2.fromScale(rel,1))
            knobAnim:Set(UDim2.new(rel,0,0.5,0))
        end
        valueLabel.Text=tostring(math.floor(value*10+0.5)/10)..suffix
        if options.Callback then task.spawn(options.Callback,value) end
    end
    setValue(defaultValue,true)
    local function fromX(x)
        local rel=math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
        setValue(minValue+(maxValue-minValue)*rel,false)
    end
    container.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dragging=true
            knobScaleAnim:Set(1.36)
            fromX(input.Position.X)
        end
    end)
    local changedConn=UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then
            fromX(input.Position.X)
        end
    end)
    local endedConn=UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            if dragging then dragging=false knobScaleAnim:Set(1) end
        end
    end)
    container.Destroying:Connect(function() changedConn:Disconnect() endedConn:Disconnect() end)
    container.MouseEnter:Connect(function()
        st.Color=Theme.Accent
        if not dragging then knobScaleAnim:Set(1.14) end
    end)
    container.MouseLeave:Connect(function()
        st.Color=Theme.Stroke
        if not dragging then knobScaleAnim:Set(1) end
    end)
    return container
end
function Window:Label(options)
    options=options or {}
    local label=Instance.new("TextLabel")
    label.Size=UDim2.new(1,0,0,24)
    label.BackgroundTransparency=1
    label.TextColor3=options.Color or Theme.SubText
    label.TextSize=options.TextSize or 13
    label.Font=Enum.Font.GothamMedium
    label.TextXAlignment=Enum.TextXAlignment.Left
    label.Parent=self.Content
    self:_registerText(label,options.Text or "Label")
    self:_register(label)
    return label
end
function Window:Section(options)
    options=options or {}
    local frame=Instance.new("Frame")
    frame.Size=UDim2.new(1,0,0,28)
    frame.BackgroundTransparency=1
    frame.Parent=self.Content
    local label=Instance.new("TextLabel")
    label.Size=UDim2.fromScale(1,1)
    label.BackgroundTransparency=1
    label.TextColor3=Theme.SubText
    label.TextSize=11
    label.Font=Enum.Font.GothamBold
    label.TextXAlignment=Enum.TextXAlignment.Left
    label.Parent=frame
    self:_registerText(label,options.Text or "SECTION","Text",string.upper)
    self:_register(frame)
    return frame
end

function ZvmUI.CreateWindow(config)
    config=config or {}
    local titleText=config.Title or {en="ZvmUI",zh="ZvmUI"}
    local subtitleText=config.Subtitle or {en="Elastic Interface",zh="弹性界面"}
    local windowSize=config.Size or UDim2.fromOffset(600,460)
    local initialLocale=config.Locale or "en"
    local playerGui=LP:FindFirstChildOfClass("PlayerGui") or LP:WaitForChild("PlayerGui",10)
    if not playerGui then error("PlayerGui not available") end
    local gui=Instance.new("ScreenGui")
    gui.Name="ZvmUI"
    gui.ResetOnSpawn=false
    gui.IgnoreGuiInset=true
    gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder=999
    gui.Parent=playerGui
    local root=Instance.new("Frame")
    root.AnchorPoint=Vector2.new(0.5,0.5)
    root.Position=UDim2.fromScale(0.5,0.5)
    root.Size=windowSize
    root.BackgroundTransparency=1
    root.Parent=gui
    local rootScale=Instance.new("UIScale")
    rootScale.Scale=0
    rootScale.Parent=root
    local rootScaleAnim=Animator.new(rootScale,"Scale",220,15,0)
    local dragPulse=Instance.new("UIScale")
    dragPulse.Scale=1
    dragPulse.Parent=root
    local dragPulseAnim=Animator.new(dragPulse,"Scale",480,18)
    local main=Instance.new("Frame")
    main.Size=UDim2.fromScale(1,1)
    main.BackgroundColor3=Theme.Background
    main.BorderSizePixel=0
    main.ClipsDescendants=true
    main.Parent=root
    createUICorner(main,18)
    createUIStroke(main,Theme.Stroke,1)
    local bgImg
    if config.Background and Theme.HasBackground then
        bgImg=Instance.new("ImageLabel")
        bgImg.Name="ZvmBackground"
        bgImg.Size=UDim2.fromScale(1,1)
        bgImg.BackgroundTransparency=1
        bgImg.Image=config.Background
        bgImg.ImageTransparency=config.BackgroundTransparency or 0.35
        bgImg.ScaleType=Enum.ScaleType.Crop
        bgImg.ZIndex=0
        bgImg.Parent=main
        createUICorner(bgImg,18)
        bgImg.Visible=(config.BackgroundEnabled==true)
    end
    local bgG=Instance.new("UIGradient")
    bgG.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Theme.BackgroundTop),ColorSequenceKeypoint.new(1,Theme.Background)})
    bgG.Rotation=90
    bgG.Parent=main
    local titleBar=Instance.new("Frame")
    titleBar.Size=UDim2.new(1,0,0,64)
    titleBar.BackgroundTransparency=1
    titleBar.Parent=main
    local accentBar=Instance.new("Frame")
    accentBar.Size=UDim2.fromOffset(3,26)
    accentBar.Position=UDim2.fromOffset(14,20)
    accentBar.BackgroundColor3=Theme.Accent
    accentBar.BorderSizePixel=0
    accentBar.Parent=titleBar
    createUICorner(accentBar,2)
    local titleLabel=Instance.new("TextLabel")
    titleLabel.Position=UDim2.fromOffset(26,14)
    titleLabel.Size=UDim2.new(1,-156,0,22)
    titleLabel.BackgroundTransparency=1
    titleLabel.TextColor3=Theme.Text
    titleLabel.TextSize=17
    titleLabel.Font=Enum.Font.GothamBold
    titleLabel.TextXAlignment=Enum.TextXAlignment.Left
    titleLabel.Parent=titleBar
    local subtitleLabel=Instance.new("TextLabel")
    subtitleLabel.Position=UDim2.fromOffset(26,36)
    subtitleLabel.Size=UDim2.new(1,-156,0,16)
    subtitleLabel.BackgroundTransparency=1
    subtitleLabel.TextColor3=Theme.SubText
    subtitleLabel.TextSize=12
    subtitleLabel.Font=Enum.Font.Gotham
    subtitleLabel.TextXAlignment=Enum.TextXAlignment.Left
    subtitleLabel.Parent=titleBar
    local langButton=makeTitleButton(titleBar,"EN",-116,Theme.Accent)
    local minimizeButton=makeTitleButton(titleBar,"−",-80,Theme.SurfaceHover)
    local closeButton=makeTitleButton(titleBar,"X",-44,Color3.fromRGB(90,40,60))
    local sidebar=Instance.new("Frame")
    sidebar.Size=UDim2.new(0,140,1,-80)
    sidebar.Position=UDim2.fromOffset(12,64)
    sidebar.BackgroundTransparency=1
    sidebar.Parent=main
    local tabButtonsContainer=Instance.new("Frame")
    tabButtonsContainer.Size=UDim2.fromScale(1,1)
    tabButtonsContainer.BackgroundTransparency=1
    tabButtonsContainer.ZIndex=2
    tabButtonsContainer.Parent=sidebar
    local sidebarLayout=Instance.new("UIListLayout")
    sidebarLayout.Padding=UDim.new(0,8)
    sidebarLayout.HorizontalAlignment=Enum.HorizontalAlignment.Center
    sidebarLayout.Parent=tabButtonsContainer
    local contentContainer=Instance.new("Frame")
    contentContainer.Size=UDim2.new(1,-168,1,-80)
    contentContainer.Position=UDim2.fromOffset(164,64)
    contentContainer.BackgroundTransparency=1
    contentContainer.Parent=main
    local tabHighlight=Instance.new("Frame")
    tabHighlight.Size=UDim2.new(1,-16,0,42)
    tabHighlight.Position=UDim2.fromOffset(8,8)
    tabHighlight.BackgroundColor3=Theme.Accent
    tabHighlight.BackgroundTransparency=1
    tabHighlight.ZIndex=1
    tabHighlight.Parent=sidebar
    createUICorner(tabHighlight,10)
    local tabHighlightAnim=Animator.new(tabHighlight,"Position",400,22)
    local window=setmetatable({
        Gui=gui,Root=root,Main=main,Sidebar=sidebar,TabButtonsContainer=tabButtonsContainer,
        ContentContainer=contentContainer,TabHighlight=tabHighlight,TabHighlightAnim=tabHighlightAnim,
        Pages={},ActiveTab=nil,Content=nil,_index=0,_tabCount=0,_pageAnimCache={},
        _locale=initialLocale,_localizers={},_langButton=langButton,
        _rootScaleAnim=rootScaleAnim,_connections={},_scaleGrip=nil,
        _dragPulse=dragPulse,_dragPulseAnim=dragPulseAnim,_backgroundImage=bgImg,
    },Window)
    window:_registerText(titleLabel,titleText)
    window:_registerText(subtitleLabel,subtitleText)
    langButton.Text=(initialLocale=="zh") and "中" or "EN"
    local pill=Instance.new("Frame")
    pill.Name="MinimizedPill"
    pill.Size=UDim2.fromOffset(180,44)
    pill.AnchorPoint=Vector2.new(0.5,0)
    pill.Position=UDim2.new(0.5,0,0,16)
    pill.BackgroundColor3=Theme.Surface
    pill.BorderSizePixel=0
    pill.Visible=false
    pill.Active=true
    pill.ZIndex=150
    pill.Parent=gui
    createUICorner(pill,22)
    createUIStroke(pill,Theme.Accent,1)
    local pillScale=Instance.new("UIScale")
    pillScale.Parent=pill
    local pillScaleAnim=Animator.new(pillScale,"Scale",280,13)
    local pillBgAnim=Animator.new(pill,"BackgroundColor3",340,24)
    local pillDot=Instance.new("Frame")
    pillDot.Size=UDim2.fromOffset(10,10)
    pillDot.Position=UDim2.fromOffset(18,17)
    pillDot.BackgroundColor3=Theme.Accent
    pillDot.BorderSizePixel=0
    pillDot.ZIndex=151
    pillDot.Parent=pill
    createUICorner(pillDot,5)
    local pillLabel=Instance.new("TextLabel")
    pillLabel.Size=UDim2.new(1,-50,1,0)
    pillLabel.Position=UDim2.fromOffset(38,0)
    pillLabel.BackgroundTransparency=1
    pillLabel.TextColor3=Theme.Text
    pillLabel.TextSize=14
    pillLabel.Font=Enum.Font.GothamMedium
    pillLabel.TextXAlignment=Enum.TextXAlignment.Left
    pillLabel.ZIndex=151
    pillLabel.Parent=pill
    window:_registerText(pillLabel,titleText)
    local minimized,animating,closing=false,false,false
    local savedCenter=Vector2.new(0,0)
    local function getRootCenter() return Vector2.new(root.AbsolutePosition.X+root.AbsoluteSize.X/2,root.AbsolutePosition.Y+root.AbsoluteSize.Y/2) end
    local function getPillCenter() return Vector2.new(gui.AbsoluteSize.X/2,16+22) end
    local function doMinimize()
        if minimized or animating or closing then return end
        animating=true
        minimized=true
        savedCenter=getRootCenter()
        local targetCenter=getPillCenter()
        rootScaleAnim:Set(0)
        if window._scaleGrip then window._scaleGrip.Visible=false end
        task.delay(0.06,function()
            if not gui.Parent then return end
            flyBalls(gui,savedCenter,targetCenter,0.6,function()
                if not gui.Parent then return end
                pill.Visible=true
                pillScaleAnim:Set(1)
                animating=false
            end)
        end)
    end
    local function doRestore()
        if not minimized or animating or closing then return end
        animating=true
        minimized=false
        local startCenter=getPillCenter()
        local targetCenter=savedCenter
        pillScaleAnim:Set(0)
        task.delay(0.08,function()
            if not gui.Parent then return end
            flyBalls(gui,startCenter,targetCenter,0.6,function()
                if not gui.Parent then return end
                rootScaleAnim:Set(1)
                pill.Visible=false
                animating=false
                if window._scaleGrip then window._scaleGrip.Visible=true end
            end)
        end)
    end
    pill.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            doRestore()
        end
    end)
    pill.MouseEnter:Connect(function() pillBgAnim:Set(Theme.SurfaceHover) end)
    pill.MouseLeave:Connect(function() pillBgAnim:Set(Theme.Surface) end)
    minimizeButton.MouseButton1Click:Connect(function() if minimized then doRestore() else doMinimize() end end)
    local confirmModal=Instance.new("Frame")
    confirmModal.Size=UDim2.fromScale(1,1)
    confirmModal.BackgroundColor3=Color3.fromRGB(0,0,0)
    confirmModal.BackgroundTransparency=1
    confirmModal.Visible=false
    confirmModal.ZIndex=400
    confirmModal.Parent=gui
    local modalBox=Instance.new("Frame")
    modalBox.Size=UDim2.fromOffset(260,140)
    modalBox.AnchorPoint=Vector2.new(0.5,0.5)
    modalBox.Position=UDim2.fromScale(0.5,0.5)
    modalBox.BackgroundColor3=Theme.Surface
    modalBox.BorderSizePixel=0
    modalBox.ZIndex=401
    modalBox.Parent=confirmModal
    createUICorner(modalBox,16)
    createUIStroke(modalBox,Theme.Stroke,1)
    local modalScale=Instance.new("UIScale")
    modalScale.Parent=modalBox
    local modalScaleAnim=Animator.new(modalScale,"Scale",380,18)
    local modalBgAnim=Animator.new(confirmModal,"BackgroundTransparency",340,24)
    local modalTitle=Instance.new("TextLabel")
    modalTitle.Size=UDim2.new(1,0,0,40)
    modalTitle.Position=UDim2.fromOffset(0,15)
    modalTitle.BackgroundTransparency=1
    modalTitle.TextColor3=Theme.Text
    modalTitle.TextSize=16
    modalTitle.Font=Enum.Font.GothamBold
    modalTitle.ZIndex=402
    modalTitle.Parent=modalBox
    window:_registerText(modalTitle,{en="Close now?",zh="确定要关闭吗？"})
    local btnYes=Instance.new("TextButton")
    btnYes.Size=UDim2.fromOffset(100,36)
    btnYes.Position=UDim2.fromOffset(30,80)
    btnYes.BackgroundColor3=Theme.Accent
    btnYes.TextColor3=Theme.Text
    btnYes.Font=Enum.Font.GothamBold
    btnYes.TextSize=14
    btnYes.AutoButtonColor=false
    btnYes.ZIndex=402
    btnYes.Parent=modalBox
    createUICorner(btnYes,10)
    window:_registerText(btnYes,{en="Yes",zh="确定"})
    local btnNo=Instance.new("TextButton")
    btnNo.Size=UDim2.fromOffset(100,36)
    btnNo.Position=UDim2.fromOffset(130,80)
    btnNo.BackgroundColor3=Theme.BackgroundTop
    btnNo.TextColor3=Theme.SubText
    btnNo.Font=Enum.Font.GothamBold
    btnNo.TextSize=14
    btnNo.AutoButtonColor=false
    btnNo.ZIndex=402
    btnNo.Parent=modalBox
    createUICorner(btnNo,10)
    window:_registerText(btnNo,{en="No",zh="取消"})
    local function openModal() confirmModal.Visible=true modalBgAnim:Set(0.6) modalScaleAnim:Set(1) end
    local function closeModal() modalBgAnim:Set(1) modalScaleAnim:Set(0) task.delay(0.3,function() confirmModal.Visible=false end) end
    closeButton.MouseButton1Click:Connect(openModal)
    btnNo.MouseButton1Click:Connect(closeModal)
    btnYes.MouseButton1Click:Connect(function()
        if closing then return end
        closing=true
        confirmModal.Visible=false
        rootScaleAnim.Stiffness=450
        rootScaleAnim.Damping=22
        rootScaleAnim:Set(0)
        saveElapsed()
        task.delay(0.6,function()
            for _,c in ipairs(window._connections) do pcall(function() c:Disconnect() end) end
            if gui then gui:Destroy() end
        end)
    end)
    local function topInGui(pos)
        local ok,list=pcall(function() return UserInputService:GetGuiObjectsAtPosition(pos.X,pos.Y) end)
        if not ok or not list then return nil end
        for i=#list,1,-1 do
            local o=list[i]
            if o and o:IsDescendantOf(gui) and o~=pill and o~=window._scaleGrip and o~=confirmModal and not o:IsDescendantOf(confirmModal) then
                return o
            end
        end
        return nil
    end
    local function startsOnNoDrag(pos)
        local top=topInGui(pos)
        if not top then return false end
        local check=top
        while check and check~=main and check~=gui do
            if check:IsA("ScrollingFrame") or check:IsA("TextBox") then return true end
            if check:GetAttribute("NoWindowDrag") then return true end
            check=check.Parent
        end
        return false
    end
    local draggingAll=false
    local dragStartPos,dragStartRoot
    table.insert(window._connections,main.InputBegan:Connect(function(input)
        if minimized or closing then return end
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            if startsOnNoDrag(input.Position) then return end
            draggingAll=true
            dragStartPos=input.Position
            dragStartRoot=root.Position
            dragPulseAnim:Set(1.018)
        end
    end))
    table.insert(window._connections,UserInputService.InputChanged:Connect(function(input)
        if not draggingAll then return end
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then
            local delta=input.Position-dragStartPos
            root.Position=UDim2.new(dragStartRoot.X.Scale,dragStartRoot.X.Offset+delta.X,dragStartRoot.Y.Scale,dragStartRoot.Y.Offset+delta.Y)
        end
    end))
    table.insert(window._connections,UserInputService.InputEnded:Connect(function(input)
        if not draggingAll then return end
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingAll=false
            dragPulseAnim:Set(1)
        end
    end))
    local dragging,dragStart,startPos=false,nil,nil
    table.insert(window._connections,titleBar.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dragging=true
            dragStart=input.Position
            startPos=root.Position
            dragPulseAnim:Set(1.018)
        end
    end))
    table.insert(window._connections,UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then
            local delta=input.Position-dragStart
            root.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
        end
    end))
    table.insert(window._connections,UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            if dragging then dragging=false dragPulseAnim:Set(1) end
        end
    end))
    rootScaleAnim:Set(1)
    return window
end
local function zvmPickPlayer(win,cb)
    local gui=win.Gui
    local overlay=new("TextButton",{Size=UD.fromScale(1,1),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=1,Text="",AutoButtonColor=false,ZIndex=400,Parent=gui})
    tw(overlay,0.22,{BackgroundTransparency=0.55})
    local box=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(240,300),BackgroundColor3=Theme.Surface,BorderSizePixel=0,ZIndex=401,Parent=overlay})
    corner(box,14);stroke(box,Theme.Stroke,1)
    local boxScale=Instance.new("UIScale");boxScale.Scale=0.85;boxScale.Parent=box
    tw(boxScale,0.3,{Scale=1},Enum.EasingStyle.Back)
    local ttl=new("TextLabel",{Size=UD.new(1,0,0,44),BackgroundTransparency=1,TextColor3=Theme.Text,TextSize=15,Font=Enum.Font.GothamBold,ZIndex=402,Parent=box})
    win:_registerText(ttl,{en="Select Player",zh="选择玩家"})
    local sc=new("ScrollingFrame",{Position=UD.fromOffset(10,50),Size=UD.new(1,-20,1,-60),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=Theme.Accent,CanvasSize=UD.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ZIndex=402,Parent=box})
    local lay=Instance.new("UIListLayout");lay.Padding=UDim.new(0,6);lay.SortOrder=Enum.SortOrder.LayoutOrder;lay.Parent=sc
    local idx=0
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=LP then
            idx=idx+1
            local b=new("TextButton",{Size=UD.new(1,0,0,32),BackgroundColor3=Theme.BackgroundTop,BorderSizePixel=0,Text="",AutoButtonColor=false,LayoutOrder=idx,ZIndex=403,Parent=sc})
            corner(b,8)
            new("TextLabel",{Size=UD.new(1,-16,1,0),Position=UD.fromOffset(8,0),BackgroundTransparency=1,Text=p.Name,TextColor3=Theme.Text,TextSize=13,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=404,Parent=b})
            b.MouseEnter:Connect(function() b.BackgroundColor3=Theme.SurfaceHover end)
            b.MouseLeave:Connect(function() b.BackgroundColor3=Theme.BackgroundTop end)
            b.MouseButton1Click:Connect(function()
                cb(p)
                tw(overlay,0.2,{BackgroundTransparency=1});tw(boxScale,0.2,{Scale=0.85})
                task.delay(0.22,function() overlay:Destroy() end)
            end)
        end
    end
    overlay.MouseButton1Click:Connect(function()
        tw(overlay,0.2,{BackgroundTransparency=1});tw(boxScale,0.2,{Scale=0.85})
        task.delay(0.22,function() overlay:Destroy() end)
    end)
end
local function zvmColorRow(win,text,colors,idx,cb)
    local row=new("Frame",{Size=UD.new(1,0,0,44),BackgroundColor3=Theme.Surface,BorderSizePixel=0,Parent=win.Content})
    corner(row,12);stroke(row,Theme.Stroke,1);win:_register(row);row:SetAttribute("NoWindowDrag",true)
    new("TextLabel",{Position=UD.fromOffset(16,0),Size=UD.new(1,-140,1,0),BackgroundTransparency=1,Text=text,TextColor3=Theme.Text,TextSize=14,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
    local btns={};local cur=idx
    for i,c in ipairs(colors) do
        local b=new("TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UD.new(1,-16-(#colors-i)*28,.5,0),Size=UD.fromOffset(22,22),BackgroundColor3=c.Color,BorderSizePixel=0,Text="",AutoButtonColor=false,Parent=row})
        corner(b,11);stroke(b,i==cur and Theme.Accent or Theme.Stroke,2,i==cur and 0 or 0.4)
        btns[i]=b
        b.MouseButton1Click:Connect(function()
            if i==cur then return end
            local old=cur;cur=i
            local os=btns[old]:FindFirstChildOfClass("UIStroke")
            if os then os.Color=Theme.Stroke;os.Transparency=0.4 end
            local ns=btns[i]:FindFirstChildOfClass("UIStroke")
            if ns then ns.Color=Theme.Accent;ns.Transparency=0 end
            cb(c.Color)
        end)
    end
    return row
end
local function zvmPlayerRow(win,text,onPick)
    local row=new("Frame",{Size=UD.new(1,0,0,44),BackgroundColor3=Theme.Surface,BorderSizePixel=0,Parent=win.Content})
    corner(row,12);stroke(row,Theme.Stroke,1);win:_register(row);row:SetAttribute("NoWindowDrag",true)
    local lbl=new("TextLabel",{Position=UD.fromOffset(16,0),Size=UD.new(1,-110,1,0),BackgroundTransparency=1,Text=text,TextColor3=Theme.Text,TextSize=14,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
    local btn=new("TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UD.new(1,-16,.5,0),Size=UD.fromOffset(70,28),BackgroundColor3=Theme.Accent,BorderSizePixel=0,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false,Parent=row})
    corner(btn,8);win:_registerText(btn,{en="Pick",zh="选择"})
    btn.MouseButton1Click:Connect(function() zvmPickPlayer(win,onPick) end)
    return lbl
end
local function setUIStyle(target)
    if UI_STYLE==target then return end
    UI_STYLE=target
    Persist.set("UIStyle",target)
    notify("UI Style","Saved as "..(target=="zvm" and "ZvmUI" or "Classic")..". Reload to apply.")
end
local function showFitHint(win)
    local modal=new("Frame",{Size=UD.fromScale(1,1),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=350,Parent=win.Gui})
    tw(modal,0.3,{BackgroundTransparency=0.55})
    local box=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(360,210),BackgroundColor3=Theme.Surface,BorderSizePixel=0,ZIndex=351,Parent=modal})
    corner(box,16);stroke(box,Theme.Accent,1.5,0.2)
    local boxScale=Instance.new("UIScale");boxScale.Scale=0.85;boxScale.Parent=box
    tw(boxScale,0.35,{Scale=1},Enum.EasingStyle.Back)
    local ttl=new("TextLabel",{Position=UD.fromOffset(0,18),Size=UD.new(1,0,0,22),BackgroundTransparency=1,TextColor3=Theme.Text,TextSize=16,Font=Enum.Font.GothamBold,ZIndex=352,Parent=box})
    win:_registerText(ttl,{en="UI Adaptation Notice",zh="UI 适配提示"})
    local body=new("TextLabel",{Position=UD.fromOffset(20,50),Size=UD.new(1,-40,0,80),BackgroundTransparency=1,TextColor3=Theme.SubText,TextSize=12,Font=Enum.Font.Gotham,TextWrapped=true,TextYAlignment=Enum.TextYAlignment.Top,ZIndex=352,Parent=box})
    win:_registerText(body,{en="The UI may not fit your screen. Use the bottom-right circular grip to resize, or drag the window to reposition.",zh="当前界面可能存在适配问题。可在右下角圆形标志处手动调整大小，或直接拖动界面进行位置调整。"})
    local okBtn=new("TextButton",{Position=UD.fromOffset(20,148),Size=UD.fromOffset(150,36),BackgroundColor3=Theme.Accent,BorderSizePixel=0,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false,ZIndex=352,Parent=box})
    corner(okBtn,10);win:_registerText(okBtn,{en="Don't show again",zh="不再提醒"})
    local cancel=new("TextButton",{Position=UD.fromOffset(190,148),Size=UD.fromOffset(150,36),BackgroundColor3=Theme.BackgroundTop,BorderSizePixel=0,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false,ZIndex=352,Parent=box})
    corner(cancel,10);win:_registerText(cancel,{en="Got it",zh="知道了"})
    local function close()
        tw(modal,0.25,{BackgroundTransparency=1});tw(boxScale,0.25,{Scale=0.85})
        task.delay(0.26,function() if modal.Parent then modal:Destroy() end end)
    end
    okBtn.MouseButton1Click:Connect(function() Persist.set("FitHintShown",true);HINT_SHOWN=true;close() end)
    cancel.MouseButton1Click:Connect(close)
end

local activeWindow=nil
local function rebuildZvmUI()
    if activeWindow then
        for _,c in ipairs(activeWindow._connections) do pcall(function() c:Disconnect() end) end
        pcall(function() activeWindow.Gui:Destroy() end)
        activeWindow=nil
    end
    task.defer(buildZvmUI)
end
local function switchTheme(name)
    if THEME_NAME==name then return end
    THEME_NAME=name
    Persist.set("ZvmTheme",name)
    Persist.flush()
    ZvmUI.ApplyTheme(name)
    rebuildZvmUI()
end

function buildZvmUI()
    local win=ZvmUI.CreateWindow({
        Title={en="VOID",zh="VOID"},
        Subtitle={en="V4 Release · ZvmUI",zh="V4 正式版 · ZvmUI"},
        Size=UDim2.fromOffset(600,480),
        Locale=UI_LOCALE,
        Background="rbxassetid://131769990624851",
        BackgroundEnabled=(Theme.HasBackground and BG_ENABLED) or false,
    })
    activeWindow=win
    local BASE_W,BASE_H=600,480
    local UI_MARGIN=24
    local ZVM_SCALE_KEY="ZvmUIScale"
    local zvmUserScale=tonumber(Persist.get(ZVM_SCALE_KEY,1)) or 1
    zvmUserScale=math.clamp(zvmUserScale,0.5,1.5)
    local fitFrame=Instance.new("Frame")
    fitFrame.Name="ZvmFitFrame"
    fitFrame.Size=UDim2.fromScale(1,1)
    fitFrame.BackgroundTransparency=1
    fitFrame.BorderSizePixel=0
    fitFrame.Parent=win.Root
    local fitScale=Instance.new("UIScale")
    fitScale.Scale=1
    fitScale.Parent=fitFrame
    win.Main.Parent=fitFrame
    local scaleGripPct
    local function computeMaxFit()
        local vp=CAM.ViewportSize
        return math.min(math.max(vp.X-UI_MARGIN*2,120)/BASE_W,math.max(vp.Y-UI_MARGIN*2,120)/BASE_H)
    end
    local function applyFit()
        local maxFit=computeMaxFit()
        local final=math.min(zvmUserScale,maxFit)
        fitScale.Scale=final
        if scaleGripPct and scaleGripPct.Parent then scaleGripPct.Text=tostring(math.floor(final*100+0.5)).."%" end
    end
    applyFit()
    table.insert(win._connections,CAM:GetPropertyChangedSignal("ViewportSize"):Connect(applyFit))
    local saveScaleToken=0
    local function scheduleSaveScale(v)
        saveScaleToken=saveScaleToken+1
        local mt=saveScaleToken
        task.delay(0.5,function() if saveScaleToken==mt then Persist.set(ZVM_SCALE_KEY,v) end end)
    end
    local grip=Instance.new("TextButton")
    grip.Name="ZvmScaleGrip"
    grip.AnchorPoint=Vector2.new(1,1)
    grip.Position=UDim2.new(1,-16,1,-16)
    grip.Size=UDim2.fromOffset(54,54)
    grip.BackgroundColor3=Theme.Surface
    grip.BackgroundTransparency=0.05
    grip.Text=""
    grip.AutoButtonColor=false
    grip.BorderSizePixel=0
    grip.ZIndex=200
    grip.Parent=win.Gui
    createUICorner(grip,27)
    local gripStroke=createUIStroke(grip,Theme.Accent,1.5,0.2)
    local gripIcon=Instance.new("Frame")
    gripIcon.Size=UDim2.fromOffset(16,16)
    gripIcon.AnchorPoint=Vector2.new(0.5,0.5)
    gripIcon.Position=UDim2.fromScale(0.5,0.4)
    gripIcon.Rotation=45
    gripIcon.BackgroundColor3=Theme.Accent
    gripIcon.BorderSizePixel=0
    gripIcon.ZIndex=201
    gripIcon.Parent=grip
    createUICorner(gripIcon,3)
    local gg=Instance.new("UIGradient")
    gg.Color=ColorSequence.new(Theme.Accent,Theme.AccentSoft)
    gg.Rotation=45
    gg.Parent=gripIcon
    local pctLabel=Instance.new("TextLabel")
    pctLabel.Size=UDim2.new(1,0,0,16)
    pctLabel.Position=UDim2.new(0,0,1,-20)
    pctLabel.BackgroundTransparency=1
    pctLabel.TextColor3=Theme.Text
    pctLabel.TextSize=11
    pctLabel.Font=Enum.Font.GothamBold
    pctLabel.Text="100%"
    pctLabel.ZIndex=201
    pctLabel.Parent=grip
    scaleGripPct=pctLabel
    local gripUScale=Instance.new("UIScale")
    gripUScale.Parent=grip
    local gripScaleAnim=Animator.new(gripUScale,"Scale",500,14)
    local draggingGrip=false
    local dragStartY=0
    local dragStartScale=0
    local lastTapTime=0
    grip.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingGrip=true
            dragStartY=input.Position.Y
            dragStartScale=zvmUserScale
            gripScaleAnim:Set(1.15)
            tw(gripStroke,0.18,{Transparency=0})
        end
    end)
    table.insert(win._connections,UserInputService.InputChanged:Connect(function(input)
        if not draggingGrip then return end
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then
            local deltaY=dragStartY-input.Position.Y
            zvmUserScale=math.clamp(dragStartScale+deltaY/220,0.5,1.5)
            applyFit()
        end
    end))
    table.insert(win._connections,UserInputService.InputEnded:Connect(function(input)
        if not draggingGrip then return end
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            draggingGrip=false
            gripScaleAnim:Set(1)
            tw(gripStroke,0.18,{Transparency=0.2})
            scheduleSaveScale(zvmUserScale)
        end
    end))
    grip.MouseEnter:Connect(function() if not draggingGrip then gripScaleAnim:Set(1.08) end end)
    grip.MouseLeave:Connect(function() if not draggingGrip then gripScaleAnim:Set(1) end end)
    grip.MouseButton1Click:Connect(function()
        local now=tick()
        if now-lastTapTime<0.4 then
            zvmUserScale=1.0
            applyFit()
            scheduleSaveScale(1.0)
            lastTapTime=0
            tw(grip,0.15,{BackgroundColor3=Theme.Accent})
            tw(grip,0.35,{BackgroundColor3=Theme.Surface})
        else
            lastTapTime=now
        end
    end)
    win._scaleGrip=grip
    applyFit()

    win:Tab({Text={en="Home",zh="主要"}})
    win:Section({Text={en="Account",zh="账户"}})
    win:Label({Text="Player: "..LP.Name.."  |  UID: "..LP.UserId.."  |  AGE: "..LP.AccountAge.."D"})
    local timeLbl=win:Label({Text="Total Usage: "..fmtTime(getTotalElapsed()),Color=Theme.AccentSoft})
    task.spawn(function() while timeLbl.Parent do timeLbl.Text="Total Usage: "..fmtTime(getTotalElapsed()) task.wait(1) end end)
    win:Section({Text={en="Performance",zh="性能"}})
    win:Toggle({Text={en="Show FPS / Ping",zh="显示 FPS / Ping"},Default=false,Callback=function(on) setPerfMonitorEnabled(on) end})
    win:Section({Text={en="Appearance",zh="外观"}})
    if THEME_NAME=="purple" then
        win:Toggle({Text={en="Background Image",zh="背景图"},Default=BG_ENABLED,Callback=function(on)
            BG_ENABLED=on
            Persist.set("ZvmBackgroundEnabled",on)
            if win._backgroundImage then win._backgroundImage.Visible=on end
        end})
    end
    win:Label({Text={en="Choose theme. Purple: exclusive background image + dark base. Blue: minimalist, no image, deep blue base.",zh="选择主题色。紫色：专属背景图 + 深色底。蓝色：更简约，无背景图，深蓝底。"}})
    win:Button({Text={en="Purple Theme",zh="紫色主题"},Callback=function()
        if THEME_NAME=="purple" then notify("Theme","Already on Purple Theme") return end
        switchTheme("purple")
    end})
    win:Button({Text={en="Blue Theme",zh="蓝色主题"},Callback=function()
        if THEME_NAME=="blue" then notify("Theme","Already on Blue Theme") return end
        switchTheme("blue")
    end})
    win:Section({Text={en="Memory & Settings",zh="记忆与设置"}})
    win:Label({Text="Current UI: "..(UI_STYLE=="zvm" and "ZvmUI" or "Classic"),Color=Theme.AccentSoft})
    win:Label({Text="Drag the bottom-right circular grip to adjust size (up/down), double-tap to reset."})
    win:Button({Text={en="Save Memory Now",zh="手动保存记忆"},Callback=function()
        Persist.set("UIStyle",UI_STYLE)
        Persist.set("LoadScreenEnabled",LOAD_SCREEN)
        Persist.set("TotalSeconds",getTotalElapsed())
        Persist.set("ZvmUIScale",zvmUserScale)
        Persist.set("UILocale",UI_LOCALE)
        Persist.set("ZvmBackgroundEnabled",BG_ENABLED)
        Persist.set("ZvmTheme",THEME_NAME)
        Persist.flush()
        if fileOK() then notify("Memory","Saved to local file") else notify("Memory","Saved to session memory") end
    end})
    win:Button({Text={en="Reset All Features",zh="重置所有功能"},Callback=function() closeAllFeatures() notify("Reset","All features reset") end})
    local clearBtn=win:Button({Text={en="Clear All Memory",zh="清空所有记忆"}})
    local clearLbl=clearBtn:FindFirstChildOfClass("TextLabel")
    local clearPending=false
    clearBtn.MouseButton1Click:Connect(function()
        if not clearPending then
            clearPending=true
            if clearLbl then clearLbl.Text=(win._locale=="zh") and "再次点击确认清空" or "Click again to confirm" end
            task.delay(3,function()
                clearPending=false
                if clearLbl and clearLbl.Parent then clearLbl.Text=(win._locale=="zh") and "清空所有记忆" or "Clear All Memory" end
            end)
        else
            clearPending=false
            Persist.clear()
            resetElapsed()
            if clearLbl and clearLbl.Parent then clearLbl.Text=(win._locale=="zh") and "已清空" or "Cleared" end
            notify("Memory","All memory cleared, reload to restore defaults")
            task.delay(2,function()
                if clearLbl and clearLbl.Parent then clearLbl.Text=(win._locale=="zh") and "清空所有记忆" or "Clear All Memory" end
            end)
        end
    end)
    win:Toggle({Text={en="Use ZvmUI",zh="使用 ZvmUI 界面"},Default=(UI_STYLE=="zvm"),Callback=function(on) setUIStyle(on and "zvm" or "classic") end})
    win:Toggle({Text={en="Load Screen",zh="启动加载界面"},Default=LOAD_SCREEN,Callback=function(on) LOAD_SCREEN=on;State.LoadScreenEnabled=on;Persist.set("LoadScreenEnabled",on) end})
    win:Section({Text={en="Tools",zh="工具"}})
    local txBtn=win:Button({Text={en="TX Script Auto-Translate",zh="TX Script 全自动翻译"},Callback=function()
        local ok,err=pcall(function() loadstring(game:HttpGet("https://raw.githubusercontent.com/JsYb666/Item/refs/heads/main/Auto-language"))() end)
        if not ok then notify("TX Script","Load failed: "..tostring(err)) end
    end})
    txBtn.Visible=(UI_LOCALE=="zh")
    win._onLocaleChange=function(loc) if txBtn then txBtn.Visible=(loc=="zh") end end
    win:Toggle({Text={en="Edge Touch Lock",zh="屏幕防误触"},Default=false,Callback=function(on) setGuardEnabled(on) end})
    win:Slider({Text={en="Lock Range",zh="防误触范围"},Min=0,Max=200,Default=GuardZones.Size,Suffix=" px",Callback=function(v) flashGuardZones(v) end})
    win:Tab({Text={en="General",zh="通用"}})
    win:Toggle({Text={en="Speed",zh="启用移动速度"},Default=false,Callback=function(on) State.SpeedEnabled=on end})
    win:Slider({Text={en="Speed Multiplier",zh="速度倍数"},Min=0.1,Max=20,Default=State.SpeedMultiplier,Suffix="x",Callback=function(v) State.SpeedMultiplier=v end})
    win:Toggle({Text={en="Anti Speed Decay",zh="防衰减速度"},Default=false,Callback=function(on) setAntiDecayEnabled(on) end})
    win:Toggle({Text={en="Custom Jump",zh="启用跳跃高度"},Default=false,Callback=function(on) setJumpEnabled(on) end})
    win:Slider({Text={en="Jump Power",zh="跳跃高度"},Min=50,Max=300,Default=State.CustomJump,Callback=function(v) setJump(v) end})
    win:Toggle({Text={en="Infinite Jump",zh="无限跳跃"},Default=State.InfiniteJumpEnabled,Callback=function(on) setInfiniteJump(on) end})
    win:Button({Text={en="Fly Mode",zh="飞行模式"},Callback=flyingScript})
    win:Toggle({Text={en="Noclip",zh="穿墙模式"},Default=State.NoclipEnabled,Callback=function(on) setNoclip(on) end})
    win:Toggle({Text={en="Instant Interact",zh="秒互动"},Default=State.InstantInteractEnabled,Callback=function(on) setInstantInteract(on) end})
    win:Toggle({Text={en="Anti Fall",zh="防摔落伤害"},Default=false,Callback=function(on) ToggleAntiFall(on) end})
    win:Tab({Text={en="Visual",zh="视觉"}})
    win:Toggle({Text={en="ESP Highlight",zh="ESP 高亮"},Default=State.ESPHighlightEnabled,Callback=function(on) State.ESPHighlightEnabled=on;refreshAllESP() end})
    win:Toggle({Text={en="ESP Name",zh="透视名字"},Default=State.ESPNameEnabled,Callback=function(on) State.ESPNameEnabled=on;refreshAllESP() end})
    win:Toggle({Text={en="ESP Health",zh="透视血量"},Default=State.ESPHealthEnabled,Callback=function(on) State.ESPHealthEnabled=on;refreshAllESP() end})
    win:Toggle({Text={en="Interact ESP",zh="互动透视"},Default=false,Callback=function(on) ToggleInteractESP(on) end})
    win:Toggle({Text={en="No Fog",zh="除雾效果"},Default=State.RemoveFogEnabled,Callback=function(on) setRemoveFog(on) end})
    win:Toggle({Text={en="Night Vision",zh="夜视模式"},Default=State.NightVisionEnabled,Callback=function(on) setNightVision(on) end})
    win:Toggle({Text={en="Free Cam",zh="自由视角"},Default=false,Callback=function(on) if on then StartFreecam() else StopFreecam() end end})
    win:Slider({Text={en="Free Cam Speed",zh="自由视角速度"},Min=1,Max=20,Default=2,Callback=function(v) Freecam.Speed=v end})
    win:Tab({Text={en="Exploit",zh="剥削"}})
    local targetLbl
    targetLbl=zvmPlayerRow(win,"Select Target",function(plr) TP_SelectedPlayer=plr;targetLbl.Text="Selected: "..plr.Name end)
    win:Button({Text={en="Teleport to Player",zh="传送到玩家"},Callback=function() if not TP_SelectedPlayer then notify("Tip","Select a player first") return end;TeleportToPlayer(TP_SelectedPlayer) end})
    win:Toggle({Text={en="Loop Teleport",zh="循环传送"},Default=false,Callback=function(on)
        TP_Loop=on
        if on then
            if not TP_SelectedPlayer then notify("Tip","Select a player first");TP_Loop=false;return end
            AlreadyNotified={}
            TP_LoopConn=RunService.Heartbeat:Connect(function()
                if TP_SelectedPlayer then
                    if not AlreadyNotified[TP_SelectedPlayer] then MonitorTarget(TP_SelectedPlayer) end
                    TeleportToPlayer(TP_SelectedPlayer)
                end
            end)
        else
            if TP_LoopConn then TP_LoopConn:Disconnect();TP_LoopConn=nil end
            local ch=LP.Character
            if ch then local r=ch:FindFirstChild("HumanoidRootPart") if r then r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero end end
        end
    end})
    win:Toggle({Text={en="Spectate",zh="观战玩家"},Default=false,Callback=function(on)
        if on then
            if not TP_SelectedPlayer then notify("Tip","Select a player first");return end
            SpectatePlayer(TP_SelectedPlayer)
        else StopSpectateTP() end
    end})
    win:Button({Text={en="Fling Once",zh="甩飞一次"},Callback=function() if not TP_SelectedPlayer then notify("Tip","Select a player first") return end;SkidFling(TP_SelectedPlayer) end})
    win:Toggle({Text={en="Loop Fling",zh="循环甩飞"},Default=false,Callback=function(on) if on then if not TP_SelectedPlayer then notify("Tip","Select a player first");return end;StartFlingLoop(TP_SelectedPlayer) else StopFlingLoop() end end})
    win:Toggle({Text={en="Spin",zh="人物自转"},Default=false,Callback=function(on) SpinEnabled=on;if on then StartSpin() else StopSpin() end end})
    win:Slider({Text={en="Spin Speed",zh="旋转速度"},Min=1,Max=200,Default=5,Callback=function(v) SpinSpeed=v end})
    win:Tab({Text={en="Hitbox",zh="碰撞"}})
    win:Toggle({Text={en="Hitbox Toggle",zh="启用碰撞箱"},Default=false,Callback=function(on) setHitboxEnabled(on) end})
    win:Slider({Text={en="Hitbox Size",zh="碰撞箱大小"},Min=1,Max=50,Default=State.HitboxSize,Callback=function(v) setHitboxSize(v) end})
    win:Slider({Text={en="Transparency",zh="碰撞箱透明度"},Min=0,Max=1,Default=State.HitboxTransparency,Callback=function(v) setHitboxTransparency(v) end})
    zvmColorRow(win,"Hitbox Color",{
        {Color=Color3.fromRGB(255,215,0)},{Color=Color3.fromRGB(255,60,60)},{Color=Color3.fromRGB(60,150,255)},
        {Color=Color3.fromRGB(60,255,120)},{Color=Color3.fromRGB(0,255,200)},{Color=Color3.fromRGB(255,255,255)}
    },1,function(c) setHitboxColor(c) end)
    win:Tab({Text={en="Aimbot",zh="自瞄"}})
    win:Toggle({Text={en="Aimbot Toggle",zh="自瞄开关"},Default=false,Callback=function(on) ESP_SETTINGS.HighlightEnabled=on end})
    win:Toggle({Text={en="Show FOV Circle",zh="显示 FOV 圈"},Default=true,Callback=function(on) ShowFOVCircle=on end})
    win:Toggle({Text={en="Team Check",zh="队伍检测"},Default=false,Callback=function(on) ESP_SETTINGS.TeamCheck=on end})
    win:Toggle({Text={en="Wall Check",zh="墙体检测"},Default=false,Callback=function(on) ESP_SETTINGS.WallCheck=on end})
    win:Slider({Text={en="FOV",zh="自瞄范围 (FOV)"},Min=10,Max=700,Default=FOV,Callback=function(v) FOV=v end})
    win:Slider({Text={en="Max Distance",zh="最大距离"},Min=50,Max=6000,Default=MaxDistance,Callback=function(v) MaxDistance=v end})
    win:Toggle({Text={en="Smooth Aim",zh="平滑自瞄"},Default=false,Callback=function(on) ESP_SETTINGS.SmoothAim=on end})
    win:Slider({Text={en="Smoothness",zh="平滑度"},Min=0.05,Max=1,Default=0.18,Callback=function(v) Smoothness=v end})
    local aimBtn
    aimBtn=win:Button({Text={en="Aim Part: "..AimPart,zh="瞄准部位: "..AimPart},Callback=function()
        local i=table.find(AimPartsList,AimPart) or 1
        i=i%#AimPartsList+1
        AimPart=AimPartsList[i]
        aimBtn.Text=(win._locale=="zh") and ("瞄准部位: "..AimPart) or ("Aim Part: "..AimPart)
    end})
    win:Toggle({Text={en="Lock Target",zh="指定自瞄目标"},Default=false,Callback=function(on) LockTargetEnabled=on end})
    local aimTargetLbl
    aimTargetLbl=zvmPlayerRow(win,"Select Aim Target",function(plr) SelectedTarget=plr;aimTargetLbl.Text="Selected: "..plr.Name end)
    win:Toggle({Text={en="Team Whitelist",zh="启用团队白名单"},Default=false,Callback=function(on) AimbotTeamWhitelistEnabled=on end})
    win:Button({Text={en="Toggle My Team Whitelist",zh="切换当前队伍白名单"},Callback=function()
        local mt=LP.Team
        if mt then
            if AimbotTeamWhitelist[mt.Name] then AimbotTeamWhitelist[mt.Name]=nil;notify("Whitelist","Removed: "..mt.Name)
            else AimbotTeamWhitelist[mt.Name]=true;notify("Whitelist","Added: "..mt.Name) end
        else notify("Whitelist","You have no team") end
    end})
    local langModalOpen=false
    win._langButton.MouseButton1Click:Connect(function()
        if langModalOpen then return end
        local newLocale=(win._locale=="zh") and "en" or "zh"
        win:SetLocale(newLocale)
        langModalOpen=true
        local lm=new("Frame",{Size=UD.fromScale(1,1),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=360,Parent=win.Gui})
        tw(lm,0.25,{BackgroundTransparency=0.55})
        local lbox=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(300,180),BackgroundColor3=Theme.Surface,BorderSizePixel=0,ZIndex=361,Parent=lm})
        corner(lbox,16);stroke(lbox,Theme.Accent,1.5,0.2)
        local lbScale=Instance.new("UIScale");lbScale.Scale=0.85;lbScale.Parent=lbox
        tw(lbScale,0.3,{Scale=1},Enum.EasingStyle.Back)
        local lttl=new("TextLabel",{Position=UD.fromOffset(0,20),Size=UD.new(1,0,0,20),BackgroundTransparency=1,TextColor3=Theme.Text,TextSize=15,Font=Enum.Font.GothamBold,ZIndex=362,Parent=lbox})
        win:_registerText(lttl,{en="Save language change?",zh="确定保存语言更改吗？"})
        local lbody=new("TextLabel",{Position=UD.fromOffset(20,48),Size=UD.new(1,-40,0,40),BackgroundTransparency=1,TextColor3=Theme.SubText,TextSize=12,Font=Enum.Font.Gotham,TextWrapped=true,TextYAlignment=Enum.TextYAlignment.Top,ZIndex=362,Parent=lbox})
        win:_registerText(lbody,{en="The new language will be applied on next load.",zh="新语言将在下次加载时生效。"})
        local lOk=new("TextButton",{Position=UD.fromOffset(20,120),Size=UD.fromOffset(120,36),BackgroundColor3=Theme.Accent,BorderSizePixel=0,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false,ZIndex=362,Parent=lbox})
        corner(lOk,10);win:_registerText(lOk,{en="Save",zh="保存"})
        local lNo=new("TextButton",{Position=UD.fromOffset(160,120),Size=UD.fromOffset(120,36),BackgroundColor3=Theme.BackgroundTop,BorderSizePixel=0,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false,ZIndex=362,Parent=lbox})
        corner(lNo,10);win:_registerText(lNo,{en="Cancel",zh="取消"})
        local function closeL()
            tw(lm,0.22,{BackgroundTransparency=1});tw(lbScale,0.22,{Scale=0.85})
            task.delay(0.24,function() if lm.Parent then lm:Destroy() end end)
        end
        lOk.MouseButton1Click:Connect(function()
            UI_LOCALE=newLocale
            Persist.set("UILocale",newLocale)
            Persist.flush()
            notify("Language","Saved. Will apply on next load.")
            langModalOpen=false;closeL()
        end)
        lNo.MouseButton1Click:Connect(function()
            win:SetLocale(UI_LOCALE)
            langModalOpen=false;closeL()
        end)
    end)
    if not HINT_SHOWN then task.delay(0.8,function() showFitHint(win) end) end
end

-- ============ 完整经典 UI ============
local function buildClassicUI()
    local gui=new("ScreenGui",{Name="VoidUI",ResetOnSpawn=false,IgnoreGuiInset=true,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=9999,Parent=PG})
    local WIN_W,WIN_H=320,380
    local mainHomePos=UD.fromOffset(math.max(8,(CAM.ViewportSize.X-WIN_W)/2),math.max(8,(CAM.ViewportSize.Y-WIN_H)/2))
    local main=new("Frame",{Position=mainHomePos,Size=UD.fromOffset(WIN_W,WIN_H),BackgroundColor3=Theme.Background,BorderSizePixel=0,Visible=true,Parent=gui})
    corner(main,8)
    if Theme.HasBackground and BG_ENABLED then
        local bg=new("ImageLabel",{Name="VoidBackground",Size=UD.fromScale(1,1),BackgroundTransparency=1,Image="rbxassetid://131769990624851",ImageTransparency=0.35,ScaleType=Enum.ScaleType.Crop,ZIndex=0,Parent=main})
        corner(bg,8)
    end
    local mainStroke=stroke(main,Theme.Accent,1,0.5)
    techCorners(main,Theme.Accent,14,2,0.1)
    local mainScale=fitScale(main,WIN_W,30,0.75)
    local topGrad=grad(new("Frame",{Size=UD.new(1,-24,0,2),Position=UD.new(0,12,0,0),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,Parent=main}),Theme.Accent,Theme.AccentSoft,0)
    topGrad.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.5,0),NumberSequenceKeypoint.new(1,1)})
    local titleBar=new("Frame",{Size=UD.new(1,0,0,32),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.35,BorderSizePixel=0,Parent=main})
    corner(titleBar,8)
    new("Frame",{Position=UD.new(0,0,0,24),Size=UD.new(1,0,0,8),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.35,BorderSizePixel=0,Parent=main})
    local dragHandle=new("TextButton",{Size=UD.fromScale(1,1),BackgroundTransparency=1,Text="",AutoButtonColor=false,ZIndex=1,Parent=titleBar})
    local logoMini=new("Frame",{Position=UD.fromOffset(10,9),Size=UD.fromOffset(14,14),BackgroundTransparency=1,Parent=titleBar})
    local lmR=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(14,14),BackgroundTransparency=1,Parent=logoMini});corner(lmR,7);stroke(lmR,Theme.Accent,1.2,0.3)
    local lmD=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(7,7),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Rotation=45,Parent=logoMini});corner(lmD,1.5);grad(lmD,Theme.Accent,Theme.AccentSoft,45)
    new("TextLabel",{Position=UD.fromOffset(30,0),Size=UD.new(1,-140,1,0),BackgroundTransparency=1,Text="VOID",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,Parent=titleBar})
    new("TextLabel",{Position=UD.fromOffset(72,0),Size=UD.fromOffset(60,32),BackgroundTransparency=1,Text="V4",TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,Parent=titleBar})
    local onlineDot=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.new(1,-88,.5,0),Size=UD.fromOffset(6,6),BackgroundColor3=Color3.fromRGB(160,220,255),BorderSizePixel=0,Parent=titleBar});corner(onlineDot,3)
    new("TextLabel",{Position=UD.new(1,-78,.5,-5),Size=UD.fromOffset(28,10),BackgroundTransparency=1,Text="ONLINE",TextColor3=Color3.fromRGB(160,220,255),Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=titleBar})
    local minBtn=new("TextButton",{Position=UD.new(1,-38,0,7),Size=UD.fromOffset(14,14),BackgroundColor3=Theme.Track,BorderSizePixel=0,Text="",AutoButtonColor=false,ZIndex=5,Parent=titleBar});corner(minBtn,3);stroke(minBtn,Theme.Stroke,1,0.4)
    new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(6,1.5),BackgroundColor3=Theme.SubText,BorderSizePixel=0,Parent=minBtn})
    local closeBtn=new("TextButton",{Position=UD.new(1,-22,0,7),Size=UD.fromOffset(14,14),BackgroundColor3=Theme.Track,BorderSizePixel=0,Text="",AutoButtonColor=false,ZIndex=5,Parent=titleBar});corner(closeBtn,3);stroke(closeBtn,Theme.Stroke,1,0.4)
    new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(6,1.5),Rotation=45,BackgroundColor3=Theme.SubText,BorderSizePixel=0,Parent=closeBtn})
    new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(6,1.5),Rotation=-45,BackgroundColor3=Theme.SubText,BorderSizePixel=0,Parent=closeBtn})
    local tabs={"Home","General","Visual","Exploit","Hitbox","Aimbot"}
    local tabCount=#tabs
    local tabBar=new("Frame",{Position=UD.new(0,0,0,32),Size=UD.new(1,0,0,26),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.35,BorderSizePixel=0,Parent=main})
    new("Frame",{Position=UD.new(0,0,0,25),Size=UD.new(1,0,0,1),BackgroundColor3=Theme.Stroke,BackgroundTransparency=0.4,BorderSizePixel=0,Parent=tabBar})
    local tabBtns={}
    local tabHighlight=new("Frame",{Position=UD.fromOffset(0,23),Size=UD.new(1/tabCount,0,0,2),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Parent=tabBar});grad(tabHighlight,Theme.Accent,Theme.AccentSoft,0)
    for i,name in ipairs(tabs) do tabBtns[i]=new("TextButton",{Position=UD.new((i-1)/tabCount,0,0,0),Size=UD.new(1/tabCount,0,1,0),BackgroundTransparency=1,Text=name,TextColor3=(i==1) and Theme.Text or Theme.SubText,Font=Enum.Font.GothamBold,TextSize=10,AutoButtonColor=false,TextXAlignment=Enum.TextXAlignment.Center,Parent=tabBar}) end
    local content=new("Frame",{Position=UD.new(0,0,0,58),Size=UD.new(1,0,1,-84),BackgroundTransparency=1,ClipsDescendants=true,Parent=main})
    local pages={}
    local pageCanvas={540,440,420,620,190,560}
    for i=1,tabCount do
        pages[i]=new("ScrollingFrame",{Position=UD.new(0,0,0,0),Size=UD.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=Theme.Accent,CanvasSize=UD.new(0,0,0,pageCanvas[i] or 300),ScrollingDirection=Enum.ScrollingDirection.Y,Visible=(i==1),Parent=content})
    end
    local resetToggles,resetSliders,resetColors={},{},{}
    local function makeToggle(parent,y,label,desc,accent,default,cb,noReset)
        local row=new("Frame",{Position=UD.fromOffset(10,y),Size=UD.new(1,-20,0,36),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=parent})
        corner(row,5);stroke(row,Theme.Stroke,1,0.5)
        local bar=new("Frame",{Position=UD.fromOffset(0,8),Size=UD.fromOffset(2,20),BackgroundColor3=Theme.Stroke,BorderSizePixel=0,Parent=row});corner(bar,1)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-90,0,14),BackgroundTransparency=1,Text=label,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
        local dl=new("TextLabel",{Position=UD.fromOffset(12,19),Size=UD.new(1,-90,0,11),BackgroundTransparency=1,Text=desc,TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
        local track=new("Frame",{AnchorPoint=Vector2.new(1,.5),Position=UD.new(1,-12,.5,0),Size=UD.fromOffset(30,16),BackgroundColor3=Theme.Track,BorderSizePixel=0,Parent=row});corner(track,8)
        local ts=stroke(track,Theme.Stroke,1,0.2)
        local knob=new("Frame",{AnchorPoint=Vector2.new(0,.5),Position=UD.new(0,2,.5,0),Size=UD.fromOffset(12,12),BackgroundColor3=Theme.SubText,BorderSizePixel=0,Parent=track});corner(knob,6)
        local hit=new("TextButton",{Size=UD.fromScale(1,1),BackgroundTransparency=1,Text="",AutoButtonColor=false,Parent=row})
        local on=default or false
        local function setOn(v)
            on=v
            tw(knob,0.28,{Position=on and UD.new(0,16,.5,0) or UD.new(0,2,.5,0),BackgroundColor3=on and accent or Theme.SubText},Enum.EasingStyle.Back)
            ts.Color=on and accent or Theme.Stroke;ts.Transparency=on and 0.2 or 0.6
            tw(bar,0.22,{BackgroundColor3=on and accent or Theme.Stroke})
            dl.TextColor3=on and accent or Theme.SubText
            tw(row,0.22,{BackgroundTransparency=on and 0.3 or 0.15})
            if cb then cb(on) end
        end
        if on then knob.Position=UD.new(0,16,.5,0);knob.BackgroundColor3=accent;ts.Color=accent;ts.Transparency=0.2;bar.BackgroundColor3=accent;dl.TextColor3=accent;row.BackgroundTransparency=0.3 end
        hit.Activated:Connect(function()
            tw(knob,0.08,{Size=UD.fromOffset(15,15)},Enum.EasingStyle.Back)
            tw(knob,0.22,{Size=UD.fromOffset(12,12)},Enum.EasingStyle.Back)
            setOn(not on)
        end)
        if not noReset then table.insert(resetToggles,setOn) end
        return setOn,dl
    end
    local function makeSlider(parent,y,label,accent,minV,maxV,defV,suffix,prec,cb)
        local row=new("Frame",{Position=UD.fromOffset(10,y),Size=UD.new(1,-20,0,38),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=parent})
        corner(row,5);stroke(row,Theme.Stroke,1,0.5)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-130,0,14),BackgroundTransparency=1,Text=label,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
        local initTxt=(prec==0) and (tostring(math.floor(defV+0.5))..(suffix or "")) or (string.format("%."..prec.."f",defV)..(suffix or ""))
        local vb=new("TextBox",{Position=UD.new(1,-92,0,4),Size=UD.fromOffset(80,16),BackgroundColor3=Theme.Track,BorderSizePixel=0,Text=initTxt,TextColor3=accent,Font=Enum.Font.Code,TextSize=10,TextXAlignment=Enum.TextXAlignment.Center,ClearTextOnFocus=false,Parent=row});corner(vb,3);stroke(vb,Theme.Stroke,1,0.4)
        local function fmt(v) return (prec==0) and (math.floor(v+0.5)..(suffix or "")) or (string.format("%."..prec.."f",v)..(suffix or "")) end
        local function rnd(v) v=math.clamp(v,minV,maxV);if prec==0 then return math.floor(v+0.5) end;local m=10^prec;return math.floor(v*m+0.5)/m end
        local pct=(defV-minV)/(maxV-minV)
        local track=new("Frame",{Position=UD.fromOffset(12,26),Size=UD.new(1,-24,0,5),BackgroundColor3=Theme.Track,BorderSizePixel=0,Parent=row});corner(track,2.5)
        local fill=new("Frame",{Size=UD.new(pct,0,1,0),BackgroundColor3=accent,BorderSizePixel=0,Parent=track});corner(fill,2.5);grad(fill,accent,Theme.AccentSoft,0)
        local dot=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.new(pct,0,.5,0),Size=UD.fromOffset(11,11),BackgroundColor3=accent,BorderSizePixel=0,Parent=track});corner(dot,5.5);stroke(dot,Theme.Background,2,0)
        local hit=new("TextButton",{Size=UD.fromScale(1,1),BackgroundTransparency=1,Text="",AutoButtonColor=false,Parent=track})
        local dragging=false;local focused=false
        local function setV(v,fire)
            v=rnd(v);local pp=(v-minV)/(maxV-minV)
            fill.Size=UD.new(pp,0,1,0);dot.Position=UD.new(pp,0,.5,0)
            if not focused then vb.Text=fmt(v) end
            if fire and cb then cb(v) end
        end
        local function setVal(v) setV(v,true) end
        local function upd(input)
            local pp=math.clamp((input.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
            local v=rnd(minV+pp*(maxV-minV));local pp2=(v-minV)/(maxV-minV)
            fill.Size=UD.new(pp2,0,1,0);dot.Position=UD.new(pp2,0,.5,0)
            if not focused then vb.Text=fmt(v) end
            if cb then cb(v) end
        end
        hit.InputBegan:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                dragging=true;upd(input);tw(dot,0.18,{Size=UD.fromOffset(15,15)},Enum.EasingStyle.Back)
            end
        end)
        UserInputService.InputChanged:Connect(function(input) if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then upd(input) end end)
        UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
                if dragging then tw(dot,0.24,{Size=UD.fromOffset(11,11)},Enum.EasingStyle.Back) end
                dragging=false
            end
        end)
        vb.Focused:Connect(function() focused=true;task.defer(function() if focused then vb.Text="";pcall(function() vb.CursorPosition=0 end) end end) end)
        vb.FocusLost:Connect(function()
            focused=false
            local cleaned=vb.Text:gsub("[^%d%.%-]","");local n=tonumber(cleaned)
            if n then setV(n,true) else setV(defV,false) end
        end)
        table.insert(resetSliders,{fn=setVal,default=defV})
    end
    local function makeColorPicker(parent,y,label,desc,accent,colors,defIdx,cb)
        local row=new("Frame",{Position=UD.fromOffset(10,y),Size=UD.new(1,-20,0,36),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=parent})
        corner(row,5);stroke(row,Theme.Stroke,1,0.5)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-90,0,14),BackgroundTransparency=1,Text=label,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
        new("TextLabel",{Position=UD.fromOffset(12,19),Size=UD.new(1,-90,0,11),BackgroundTransparency=1,Text=desc,TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
        local btns={};local bw,gap=18,4;local cur=defIdx or 1
        for i,c in ipairs(colors) do
            local ro=-12-(#colors-i)*(bw+gap)
            local b=new("TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UD.new(1,ro,.5,0),Size=UD.fromOffset(bw,bw),BackgroundColor3=c.Color,BorderSizePixel=0,Text="",AutoButtonColor=false,Parent=row});corner(b,3);stroke(b,(i==cur) and accent or Theme.Stroke,2,(i==cur) and 0 or 0.6)
            btns[i]=b
            b.Activated:Connect(function()
                if i==cur then return end
                local old=cur;cur=i
                local os_=btns[old]:FindFirstChildOfClass("UIStroke");if os_ then os_.Color=Theme.Stroke;os_.Transparency=0.6 end
                local ns=btns[i]:FindFirstChildOfClass("UIStroke");if ns then ns.Color=accent;ns.Transparency=0 end
                tw(b,0.18,{Size=UD.fromOffset(bw+3,bw+3)},Enum.EasingStyle.Back)
                tw(b,0.26,{Size=UD.fromOffset(bw,bw)},Enum.EasingStyle.Back)
                if cb then cb(c.Color) end
            end)
        end
        table.insert(resetColors,function()
            if cur==1 then return end
            local old=cur;cur=1
            local os_=btns[old]:FindFirstChildOfClass("UIStroke");if os_ then os_.Color=Theme.Stroke;os_.Transparency=0.6 end
            local ns=btns[1]:FindFirstChildOfClass("UIStroke");if ns then ns.Color=accent;ns.Transparency=0 end
            if cb then cb(colors[1].Color) end
        end)
    end
    local function makeActionBtn(parent,y,label,desc,accent,btnText,cb)
        local row=new("Frame",{Position=UD.fromOffset(10,y),Size=UD.new(1,-20,0,36),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=parent})
        corner(row,5);stroke(row,Theme.Stroke,1,0.5)
        local bar=new("Frame",{Position=UD.fromOffset(0,8),Size=UD.fromOffset(2,20),BackgroundColor3=accent,BorderSizePixel=0,Parent=row});corner(bar,1)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-120,0,14),BackgroundTransparency=1,Text=label,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
        new("TextLabel",{Position=UD.fromOffset(12,19),Size=UD.new(1,-120,0,11),BackgroundTransparency=1,Text=desc,TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=row})
        local txt=btnText or "Run"
        local btn=new("TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UD.new(1,-12,.5,0),Size=UD.fromOffset(60,22),BackgroundColor3=accent,BorderSizePixel=0,Text=txt,TextColor3=Theme.Background,Font=Enum.Font.GothamBold,TextSize=10,AutoButtonColor=false,Parent=row});corner(btn,4)
        local active=false
        local function setActive(v)
            active=v
            btn.Text=v and "Stop" or txt
            btn.BackgroundColor3=v and Color3.fromRGB(255,70,120) or accent
            btn.TextColor3=v and Theme.Text or Theme.Background
        end
        btn.MouseEnter:Connect(function() if not active then tw(btn,0.18,{BackgroundTransparency=0.15}) end end)
        btn.MouseLeave:Connect(function() if not active then tw(btn,0.18,{BackgroundTransparency=0}) end end)
        btn.Activated:Connect(function()
            tw(btn,0.08,{Size=UD.fromOffset(56,20)},Enum.EasingStyle.Back)
            tw(btn,0.22,{Size=UD.fromOffset(60,22)},Enum.EasingStyle.Back)
            if cb then cb(setActive,active) end
        end)
        return setActive
    end
    local function showPlayerSelect(cb)
        local overlay=new("Frame",{Size=UD.fromScale(1,1),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=100,Parent=gui})
        tw(overlay,0.24,{BackgroundTransparency=0.5},Enum.EasingStyle.Quart)
        local list=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(220,240),BackgroundColor3=Theme.Background,BorderSizePixel=0,ZIndex=101,Parent=overlay})
        corner(list,6);stroke(list,Theme.Accent,1,0.3)
        local listScale=new("UIScale",{Scale=0.82,Parent=list});tw(listScale,0.36,{Scale=1},Enum.EasingStyle.Back)
        local header=new("Frame",{Size=UD.new(1,0,0,28),BackgroundColor3=Theme.Surface,BorderSizePixel=0,ZIndex=102,Parent=list});corner(header,6)
        new("TextLabel",{Position=UD.fromOffset(10,0),Size=UD.new(1,-40,1,0),BackgroundTransparency=1,Text="Select Player",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=103,Parent=header})
        local xBtn=new("TextButton",{Position=UD.new(1,-24,0,5),Size=UD.fromOffset(18,18),BackgroundColor3=Theme.Track,BorderSizePixel=0,Text="×",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=12,AutoButtonColor=false,ZIndex=103,Parent=header});corner(xBtn,3)
        local scroll=new("ScrollingFrame",{Position=UD.fromOffset(6,34),Size=UD.new(1,-12,1,-40),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,ScrollBarImageColor3=Theme.Accent,CanvasSize=UD.new(0,0,0,2000),ZIndex=102,Parent=list})
        local layout=new("UIListLayout",{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder,Parent=scroll})
        for _,plr in ipairs(Players:GetPlayers()) do
            if plr~=LP then
                local btn=new("TextButton",{Size=UD.new(1,-8,0,26),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Text="",AutoButtonColor=false,ZIndex=103,Parent=scroll});corner(btn,4);stroke(btn,Theme.Stroke,1,0.5)
                new("TextLabel",{Position=UD.fromOffset(8,0),Size=UD.new(1,-8,1,0),BackgroundTransparency=1,Text=plr.Name,TextColor3=Theme.Text,Font=Enum.Font.Gotham,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=104,Parent=btn})
                btn.MouseEnter:Connect(function() tw(btn,0.14,{BackgroundTransparency=0.3}) end)
                btn.MouseLeave:Connect(function() tw(btn,0.14,{BackgroundTransparency=0.15}) end)
                btn.Activated:Connect(function() cb(plr);overlay:Destroy() end)
            end
        end
        scroll.CanvasSize=UD.new(0,0,0,layout.AbsoluteContentSize.Y+10)
        xBtn.Activated:Connect(function() overlay:Destroy() end)
    end
    do
        local p=pages[1]
        local sc=new("Frame",{Position=UD.fromOffset(10,6),Size=UD.new(1,-20,0,66),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=p})
        corner(sc,5);stroke(sc,Theme.Stroke,1,0.5)
        local av=new("Frame",{Position=UD.fromOffset(10,8),Size=UD.fromOffset(36,36),BackgroundTransparency=1,Parent=sc})
        local ar=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(36,36),BackgroundTransparency=1,Parent=av});corner(ar,18);stroke(ar,Theme.Accent,1.2,0.3)
        local ai=new("ImageLabel",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(30,30),BackgroundColor3=Theme.Track,BorderSizePixel=0,Parent=av});corner(ai,15)
        task.spawn(function() local ok,th=pcall(function() return Players:GetUserThumbnailAsync(LP.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size100x100) end);if ok and th then ai.Image=th end end)
        new("TextLabel",{Position=UD.fromOffset(54,8),Size=UD.new(1,-64,0,14),BackgroundTransparency=1,Text=LP.Name,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd,Parent=sc})
        new("TextLabel",{Position=UD.fromOffset(54,24),Size=UD.new(1,-64,0,11),BackgroundTransparency=1,Text="UID  "..LP.UserId,TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,Parent=sc})
        new("TextLabel",{Position=UD.fromOffset(54,36),Size=UD.new(1,-64,0,11),BackgroundTransparency=1,Text="AGE  "..LP.AccountAge.."D   |   ONLINE",TextColor3=Theme.AccentSoft,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,Parent=sc})
        local tl=new("TextLabel",{Position=UD.fromOffset(54,50),Size=UD.new(1,-64,0,12),BackgroundTransparency=1,Text="Usage  "..fmtTime(getTotalElapsed()),TextColor3=Theme.AccentSoft,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,Parent=sc})
        task.spawn(function() while tl.Parent do tl.Text="Usage  "..fmtTime(getTotalElapsed()) task.wait(1) end end)
        local rb=new("TextButton",{Position=UD.fromOffset(10,80),Size=UD.new(1,-20,0,26),BackgroundColor3=Theme.Track,BorderSizePixel=0,Text="Reset All Features",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,AutoButtonColor=false,Parent=p});corner(rb,5);stroke(rb,Theme.Stroke,1,0.5)
        rb.MouseEnter:Connect(function() tw(rb,0.16,{BackgroundColor3=Theme.Surface}) end)
        rb.MouseLeave:Connect(function() tw(rb,0.16,{BackgroundColor3=Theme.Track}) end)
        rb.Activated:Connect(function()
            for _,s in ipairs(resetToggles) do s(false) end
            for _,s in ipairs(resetSliders) do s.fn(s.default) end
            for _,r in ipairs(resetColors) do r() end
            closeAllFeatures()
            tw(rb,0.08,{BackgroundColor3=Theme.Accent})
            tw(rb,0.24,{BackgroundColor3=Theme.Track},Enum.EasingStyle.Back)
        end)
        local saveBtn=new("TextButton",{Position=UD.fromOffset(10,116),Size=UD.new(0.5,-15,0,26),BackgroundColor3=Theme.Track,BorderSizePixel=0,Text="Save Memory",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,AutoButtonColor=false,Parent=p});corner(saveBtn,5);stroke(saveBtn,Theme.Stroke,1,0.5)
        saveBtn.MouseEnter:Connect(function() tw(saveBtn,0.16,{BackgroundColor3=Theme.Surface}) end)
        saveBtn.MouseLeave:Connect(function() tw(saveBtn,0.16,{BackgroundColor3=Theme.Track}) end)
        saveBtn.Activated:Connect(function()
            Persist.set("UIStyle",UI_STYLE)
            Persist.set("LoadScreenEnabled",LOAD_SCREEN)
            Persist.set("TotalSeconds",getTotalElapsed())
            Persist.flush()
            if fileOK() then notify("Memory","Saved to local file") else notify("Memory","Saved to session memory") end
            tw(saveBtn,0.08,{BackgroundColor3=Theme.Accent})
            tw(saveBtn,0.24,{BackgroundColor3=Theme.Track},Enum.EasingStyle.Back)
        end)
        local clearBtn=new("TextButton",{Position=UD.fromOffset(165,116),Size=UD.new(0.5,-15,0,26),BackgroundColor3=Theme.Track,BorderSizePixel=0,Text="Clear All Memory",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,AutoButtonColor=false,Parent=p});corner(clearBtn,5);stroke(clearBtn,Theme.Stroke,1,0.5)
        local clearPending=false
        clearBtn.MouseEnter:Connect(function() tw(clearBtn,0.16,{BackgroundColor3=Theme.Surface}) end)
        clearBtn.MouseLeave:Connect(function() tw(clearBtn,0.16,{BackgroundColor3=Theme.Track}) end)
        clearBtn.Activated:Connect(function()
            if not clearPending then
                clearPending=true;clearBtn.Text="Click again"
                task.delay(3,function() clearPending=false;if clearBtn.Parent then clearBtn.Text="Clear All Memory" end end)
            else
                clearPending=false;Persist.clear();resetElapsed();clearBtn.Text="Cleared"
                notify("Memory","All memory cleared, reload to restore defaults")
                task.delay(2,function() if clearBtn.Parent then clearBtn.Text="Clear All Memory" end end)
            end
        end)
        makeToggle(p,156,"Show FPS / Ping","PERFORMANCE MONITOR",Theme.Accent,false,function(on) setPerfMonitorEnabled(on) end)
        makeToggle(p,200,"Use ZvmUI","RELOAD REQUIRED",Theme.Accent,(UI_STYLE=="zvm"),function(on) setUIStyle(on and "zvm" or "classic") end,true)
        makeToggle(p,244,"Load Screen","BOOT ANIMATION",Theme.Accent,LOAD_SCREEN,function(on) LOAD_SCREEN=on;State.LoadScreenEnabled=on;Persist.set("LoadScreenEnabled",on) end,true)
        makeToggle(p,288,"Background Image","ONLY IN PURPLE THEME",Theme.Accent,Theme.HasBackground and BG_ENABLED or false,function(on) if not Theme.HasBackground then return end;BG_ENABLED=on;Persist.set("ZvmBackgroundEnabled",on) end,true)
        makeActionBtn(p,332,"TX Script","AUTO TRANSLATE (ZH ONLY)",Theme.AccentSoft,"Start",function()
            if UI_LOCALE~="zh" then notify("TX Script","Only available in Chinese mode") return end
            local ok,err=pcall(function() loadstring(game:HttpGet("https://raw.githubusercontent.com/JsYb666/Item/refs/heads/main/Auto-language"))() end)
            if not ok then notify("TX Script","Load failed: "..tostring(err)) end
        end)
        makeToggle(p,372,"Edge Touch Lock","PREVENT MISCLICKS",Theme.Accent,false,function(on) setGuardEnabled(on) end)
        makeSlider(p,412,"Lock Range",Theme.Accent,0,200,GuardZones.Size," px",0,function(v) flashGuardZones(v) end)
        local themeRow=new("Frame",{Position=UD.fromOffset(10,456),Size=UD.new(1,-20,0,36),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=p})
        corner(themeRow,5);stroke(themeRow,Theme.Stroke,1,0.5)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-160,0,14),BackgroundTransparency=1,Text="Theme",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=themeRow})
        new("TextLabel",{Position=UD.fromOffset(12,19),Size=UD.new(1,-160,0,11),BackgroundTransparency=1,Text=THEME_NAME:upper(),TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=themeRow})
        local pBtn=new("TextButton",{AnchorPoint=Vector2.new(1,0.5),Position=UD.new(1,-78,0.5,0),Size=UD.fromOffset(60,22),BackgroundColor3=Color3.fromRGB(124,108,255),BorderSizePixel=0,Text="Purple",TextColor3=Color3.fromRGB(255,255,255),Font=Enum.Font.GothamBold,TextSize=10,AutoButtonColor=false,Parent=themeRow})
        corner(pBtn,4)
        local bBtn=new("TextButton",{AnchorPoint=Vector2.new(1,0.5),Position=UD.new(1,-12,0.5,0),Size=UD.fromOffset(60,22),BackgroundColor3=Color3.fromRGB(65,145,255),BorderSizePixel=0,Text="Blue",TextColor3=Color3.fromRGB(255,255,255),Font=Enum.Font.GothamBold,TextSize=10,AutoButtonColor=false,Parent=themeRow})
        corner(bBtn,4)
        pBtn.Activated:Connect(function() if THEME_NAME~="purple" then THEME_NAME="purple";Persist.set("ZvmTheme","purple");Persist.flush();ZvmUI.ApplyTheme("purple");gui:Destroy();buildClassicUI() end end)
        bBtn.Activated:Connect(function() if THEME_NAME~="blue" then THEME_NAME="blue";Persist.set("ZvmTheme","blue");Persist.flush();ZvmUI.ApplyTheme("blue");gui:Destroy();buildClassicUI() end end)
    end
    do
        local p=pages[2]
        local _,dl=makeToggle(p,6,"Speed","BASE SPEED",Theme.Accent,false,function(on) State.SpeedEnabled=on end)
        speedToggleDesc=dl;updateBaseSpeedLbl()
        makeSlider(p,46,"Speed Multiplier",Theme.Accent,0.1,20,State.SpeedMultiplier,"x",1,function(v) State.SpeedMultiplier=v end)
        makeToggle(p,88,"Anti Speed Decay","KEEP SPEED",Theme.Accent,false,function(on) setAntiDecayEnabled(on) end)
        makeToggle(p,130,"Custom Jump","JUMP TOGGLE",Theme.AccentSoft,false,function(on) setJumpEnabled(on) end)
        makeSlider(p,170,"Jump Power",Theme.AccentSoft,50,300,State.CustomJump,"",0,function(v) setJump(v) end)
        makeToggle(p,212,"Infinite Jump","INFINITE JUMP",Theme.Accent,State.InfiniteJumpEnabled,function(on) setInfiniteJump(on) end)
        makeActionBtn(p,252,"Fly Mode","FLY MODE",Theme.Accent,"Start",flyingScript)
        makeToggle(p,292,"Noclip","NOCLIP",Theme.Accent,State.NoclipEnabled,function(on) setNoclip(on) end)
        makeToggle(p,332,"Instant Interact","INSTANT INTERACT",Theme.AccentSoft,State.InstantInteractEnabled,function(on) setInstantInteract(on) end)
        makeToggle(p,372,"Anti Fall","ANTI FALL",Theme.Accent,false,function(on) ToggleAntiFall(on) end)
    end
    do
        local p=pages[3]
        makeToggle(p,6,"ESP Highlight","HIGHLIGHT PLAYERS",Theme.Accent,State.ESPHighlightEnabled,function(on) State.ESPHighlightEnabled=on;refreshAllESP() end)
        makeToggle(p,46,"ESP Name","PLAYER NAME",Theme.AccentSoft,State.ESPNameEnabled,function(on) State.ESPNameEnabled=on;refreshAllESP() end)
        makeToggle(p,86,"ESP Health","PLAYER HEALTH",Theme.Accent,State.ESPHealthEnabled,function(on) State.ESPHealthEnabled=on;refreshAllESP() end)
        makeToggle(p,126,"Interact ESP","INTERACT ESP",Theme.AccentSoft,false,function(on) ToggleInteractESP(on) end)
        makeToggle(p,166,"No Fog","NO FOG",Theme.Accent,State.RemoveFogEnabled,function(on) setRemoveFog(on) end)
        makeToggle(p,206,"Night Vision","NIGHT VISION",Theme.AccentSoft,State.NightVisionEnabled,function(on) setNightVision(on) end)
        makeToggle(p,246,"Free Cam","FREE CAM",Theme.Accent,false,function(on) if on then StartFreecam() else StopFreecam() end end)
        makeSlider(p,286,"Free Cam Speed",Theme.Accent,1,20,2,"",1,function(v) Freecam.Speed=v end)
    end
    do
        local p=pages[4]
        local selRow=new("Frame",{Position=UD.fromOffset(10,6),Size=UD.new(1,-20,0,36),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=p})
        corner(selRow,5);stroke(selRow,Theme.Stroke,1,0.5)
        local selBar=new("Frame",{Position=UD.fromOffset(0,8),Size=UD.fromOffset(2,20),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Parent=selRow});corner(selBar,1)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-120,0,14),BackgroundTransparency=1,Text="Select Target",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=selRow})
        local selDesc=new("TextLabel",{Position=UD.fromOffset(12,19),Size=UD.new(1,-120,0,11),BackgroundTransparency=1,Text="Click to pick player",TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=selRow})
        local selBtn=new("TextButton",{AnchorPoint=Vector2.new(1,0.5),Position=UD.new(1,-12,0.5,0),Size=UD.fromOffset(60,22),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Text="Pick",TextColor3=Theme.Background,Font=Enum.Font.GothamBold,TextSize=10,AutoButtonColor=false,Parent=selRow});corner(selBtn,4)
        selBtn.Activated:Connect(function() showPlayerSelect(function(plr) TP_SelectedPlayer=plr;selDesc.Text="Selected: "..plr.Name;selDesc.TextColor3=Theme.Accent end) end)
        makeActionBtn(p,50,"Teleport to Player","TELEPORT TO TARGET",Theme.Accent,"Run",function() if not TP_SelectedPlayer then notify("Tip","Select a player first") return end;TeleportToPlayer(TP_SelectedPlayer) end)
        makeToggle(p,90,"Loop Teleport","CONTINUOUS TELEPORT",Theme.Accent,false,function(on)
            TP_Loop=on
            if on then
                if not TP_SelectedPlayer then notify("Tip","Select a player first");TP_Loop=false;return end
                AlreadyNotified={}
                TP_LoopConn=RunService.Heartbeat:Connect(function()
                    if TP_SelectedPlayer then
                        if not AlreadyNotified[TP_SelectedPlayer] then MonitorTarget(TP_SelectedPlayer) end
                        TeleportToPlayer(TP_SelectedPlayer)
                    end
                end)
            else
                if TP_LoopConn then TP_LoopConn:Disconnect();TP_LoopConn=nil end
                local ch=LP.Character
                if ch then local r=ch:FindFirstChild("HumanoidRootPart") if r then r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero end end
            end
        end)
        makeToggle(p,130,"Spectate","CAMERA FOLLOW",Theme.AccentSoft,false,function(on) if on then if not TP_SelectedPlayer then notify("Tip","Select a player first");return end;SpectatePlayer(TP_SelectedPlayer) else StopSpectateTP() end end)
        makeActionBtn(p,170,"Fling Once","FLING TARGET ONCE",Color3.fromRGB(255,70,120),"Run",function() if not TP_SelectedPlayer then notify("Tip","Select a player first") return end;SkidFling(TP_SelectedPlayer) end)
        makeToggle(p,210,"Loop Fling","LOOP FLING TARGET",Color3.fromRGB(255,70,120),false,function(on) if on then if not TP_SelectedPlayer then notify("Tip","Select a player first");return end;StartFlingLoop(TP_SelectedPlayer) else StopFlingLoop() end end)
        makeToggle(p,250,"Spin","CHARACTER SPIN",Theme.AccentSoft,false,function(on) SpinEnabled=on;if on then StartSpin() else StopSpin() end end)
        makeSlider(p,290,"Spin Speed",Theme.AccentSoft,1,200,5,"",0,function(v) SpinSpeed=v end)
    end
    do
        local p=pages[5]
        local colors={{Color=Color3.fromRGB(255,215,0)},{Color=Color3.fromRGB(255,60,60)},{Color=Color3.fromRGB(60,150,255)},{Color=Color3.fromRGB(60,255,120)},{Color=Color3.fromRGB(0,255,200)},{Color=Color3.fromRGB(255,255,255)}}
        makeToggle(p,6,"Hitbox Toggle","HITBOX TOGGLE",Theme.Accent,false,function(on) setHitboxEnabled(on) end)
        makeSlider(p,46,"Hitbox Size",Theme.Accent,1,50,State.HitboxSize,"",0,function(v) setHitboxSize(v) end)
        makeSlider(p,86,"Transparency",Theme.Accent,0,1,State.HitboxTransparency,"",2,function(v) setHitboxTransparency(v) end)
        makeColorPicker(p,126,"Hitbox Color","Click to switch",Theme.Accent,colors,1,function(c) setHitboxColor(c) end)
    end
    do
        local p=pages[6]
        makeToggle(p,6,"Aimbot Toggle","AIMBOT TOGGLE",Color3.fromRGB(255,70,120),false,function(on) ESP_SETTINGS.HighlightEnabled=on end)
        makeToggle(p,46,"Show FOV Circle","SHOW FOV CIRCLE",Theme.Accent,true,function(on) ShowFOVCircle=on end)
        makeToggle(p,86,"Team Check","TEAM CHECK",Theme.AccentSoft,false,function(on) ESP_SETTINGS.TeamCheck=on end)
        makeToggle(p,126,"Wall Check","WALL CHECK",Theme.Accent,false,function(on) ESP_SETTINGS.WallCheck=on end)
        makeSlider(p,166,"FOV",Color3.fromRGB(255,70,120),10,700,FOV,"",0,function(v) FOV=v end)
        makeSlider(p,206,"Max Distance",Theme.Accent,50,6000,MaxDistance,"",0,function(v) MaxDistance=v end)
        makeToggle(p,246,"Smooth Aim","SMOOTH AIM",Theme.AccentSoft,false,function(on) ESP_SETTINGS.SmoothAim=on end)
        makeSlider(p,286,"Smoothness",Theme.AccentSoft,0.05,1,0.18,"",2,function(v) Smoothness=v end)
        local aimRow=new("Frame",{Position=UD.fromOffset(10,326),Size=UD.new(1,-20,0,36),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=p})
        corner(aimRow,5);stroke(aimRow,Theme.Stroke,1,0.5)
        local aimBar=new("Frame",{Position=UD.fromOffset(0,8),Size=UD.fromOffset(2,20),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Parent=aimRow});corner(aimBar,1)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-120,0,14),BackgroundTransparency=1,Text="Aim Part",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=aimRow})
        local aimDesc=new("TextLabel",{Position=UD.fromOffset(12,19),Size=UD.new(1,-120,0,11),BackgroundTransparency=1,Text="Current: Head",TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=aimRow})
        local aimBtn=new("TextButton",{AnchorPoint=Vector2.new(1,0.5),Position=UD.new(1,-12,0.5,0),Size=UD.fromOffset(60,22),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Text="Switch",TextColor3=Theme.Background,Font=Enum.Font.GothamBold,TextSize=10,AutoButtonColor=false,Parent=aimRow});corner(aimBtn,4)
        local aimIdx=1
        aimBtn.Activated:Connect(function() aimIdx=aimIdx%#AimPartsList+1;AimPart=AimPartsList[aimIdx];aimDesc.Text="Current: "..AimPart end)
        makeToggle(p,366,"Lock Target","LOCK TARGET",Theme.AccentSoft,false,function(on) LockTargetEnabled=on end)
        local tgtRow=new("Frame",{Position=UD.fromOffset(10,406),Size=UD.new(1,-20,0,36),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.15,BorderSizePixel=0,Parent=p})
        corner(tgtRow,5);stroke(tgtRow,Theme.Stroke,1,0.5)
        local tgtBar=new("Frame",{Position=UD.fromOffset(0,8),Size=UD.fromOffset(2,20),BackgroundColor3=Theme.AccentSoft,BorderSizePixel=0,Parent=tgtRow});corner(tgtBar,1)
        new("TextLabel",{Position=UD.fromOffset(12,4),Size=UD.new(1,-120,0,14),BackgroundTransparency=1,Text="Select Aim Target",TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Parent=tgtRow})
        local tgtDesc=new("TextLabel",{Position=UD.fromOffset(12,19),Size=UD.new(1,-120,0,11),BackgroundTransparency=1,Text="Click to pick",TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=8,TextXAlignment=Enum.TextXAlignment.Left,Parent=tgtRow})
        local tgtBtn=new("TextButton",{AnchorPoint=Vector2.new(1,0.5),Position=UD.new(1,-12,0.5,0),Size=UD.fromOffset(60,22),BackgroundColor3=Theme.AccentSoft,BorderSizePixel=0,Text="Pick",TextColor3=Theme.Background,Font=Enum.Font.GothamBold,TextSize=10,AutoButtonColor=false,Parent=tgtRow});corner(tgtBtn,4)
        tgtBtn.Activated:Connect(function() showPlayerSelect(function(plr) SelectedTarget=plr;tgtDesc.Text="Selected: "..plr.Name;tgtDesc.TextColor3=Theme.AccentSoft end) end)
        makeToggle(p,446,"Team Whitelist","TEAM WHITELIST",Theme.Accent,false,function(on) AimbotTeamWhitelistEnabled=on end)
        makeActionBtn(p,486,"Toggle My Team Whitelist","ADD/REMOVE MY TEAM",Theme.Accent,"Toggle",function()
            local mt=LP.Team
            if mt then
                if AimbotTeamWhitelist[mt.Name] then AimbotTeamWhitelist[mt.Name]=nil;notify("Whitelist","Removed: "..mt.Name)
                else AimbotTeamWhitelist[mt.Name]=true;notify("Whitelist","Added: "..mt.Name) end
            else notify("Whitelist","You have no team") end
        end)
    end
    local currentTab=1
    local function switchTab(idx)
        if idx==currentTab then return end
        tabBtns[currentTab].TextColor3=Theme.SubText;tabBtns[idx].TextColor3=Theme.Text
        local oldPage=pages[currentTab];local newPage=pages[idx]
        oldPage.Visible=false;newPage.Visible=true
        newPage.Position=UD.new(0,18,0,0)
        tw(newPage,0.42,{Position=UD.new(0,0,0,0)},Enum.EasingStyle.Back)
        tw(tabHighlight,0.34,{Position=UD.fromOffset((idx-1)/tabCount*WIN_W,23)},Enum.EasingStyle.Back)
        currentTab=idx
    end
    for i,b in ipairs(tabBtns) do
        b.Activated:Connect(function() switchTab(i) end)
        b.MouseEnter:Connect(function() if i~=currentTab then tw(b,0.18,{TextColor3=Theme.Text}) end end)
        b.MouseLeave:Connect(function() if i~=currentTab then tw(b,0.18,{TextColor3=Theme.SubText}) end end)
    end
    local sb=new("Frame",{Position=UD.new(0,1,-24),Size=UD.new(1,0,0,24),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.35,BorderSizePixel=0,Parent=main});corner(sb,8)
    new("Frame",{Position=UD.new(0,0,0,0),Size=UD.new(1,0,0,8),BackgroundColor3=Theme.Surface,BackgroundTransparency=0.35,BorderSizePixel=0,Parent=sb})
    new("Frame",{Position=UD.new(0,0,0,0),Size=UD.new(1,0,0,1),BackgroundColor3=Theme.Stroke,BackgroundTransparency=0.4,BorderSizePixel=0,Parent=sb})
    local bl=new("Frame",{AnchorPoint=Vector2.new(0,.5),Position=UD.new(0,10,.5,0),Size=UD.fromOffset(5,5),BackgroundColor3=Theme.AccentSoft,BorderSizePixel=0,Parent=sb});corner(bl,2.5)
    new("TextLabel",{Position=UD.fromOffset(20,0),Size=UD.fromOffset(90,24),BackgroundTransparency=1,Text="READY",TextColor3=Theme.AccentSoft,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,Parent=sb})
    local pl=new("TextLabel",{Position=UD.new(1,-90,0,0),Size=UD.fromOffset(80,24),BackgroundTransparency=1,Text="PING 12ms",TextColor3=Theme.SubText,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Right,Parent=sb})
    local MINI=46
    local miniHomePos=UD.fromOffset(CAM.ViewportSize.X-MINI-20,CAM.ViewportSize.Y*0.4)
    local mini=new("TextButton",{Position=miniHomePos,Size=UD.fromOffset(MINI,MINI),BackgroundColor3=Theme.Background,BorderSizePixel=0,Text="",AutoButtonColor=false,Visible=false,Parent=gui})
    corner(mini,MINI/2);stroke(mini,Theme.Accent,1.4,0.2)
    local msc=new("UIScale",{Scale=1,Parent=mini})
    local orb=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.fromScale(.5,.5),Size=UD.fromOffset(30,30),BackgroundTransparency=1,Parent=mini})
    local od=new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UD.new(1,0,.5,0),Size=UD.fromOffset(4,4),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Parent=orb});corner(od,2)
    local mc2=diamond(mini,15,15,16,Theme.Accent,0);grad(mc2,Theme.Accent,Theme.AccentSoft,45)
    diamond(mini,19,19,8,Theme.Background,0)
    RunService.RenderStepped:Connect(function(dt)
        if not mini.Visible then return end
        orb.Rotation=orb.Rotation+dt*140
        msc.Scale=1+((math.sin(os.clock()*3)+1)/2)*0.04
    end)
    main:GetPropertyChangedSignal("Position"):Connect(function() if main.Visible then mainHomePos=main.Position end end)
    mini:GetPropertyChangedSignal("Position"):Connect(function() if mini.Visible then miniHomePos=mini.Position end end)
    makeDraggable(mini,mini,function()
        mini.Visible=false;main.Position=mainHomePos;main.Visible=true
        mainScale.Scale=0.72;tw(mainScale,0.55,{Scale=1},Enum.EasingStyle.Back)
    end)
    makeDraggable(main,dragHandle)
    minBtn.Activated:Connect(function()
        tw(minBtn,0.08,{BackgroundColor3=Theme.Accent});tw(minBtn,0.2,{BackgroundColor3=Theme.Track})
        main.Visible=false;mainScale.Scale=1
        mini.Position=UD.fromOffset(CAM.ViewportSize.X-MINI-20,CAM.ViewportSize.Y*0.4);miniHomePos=mini.Position
        mini.Visible=true;msc.Scale=0.3;tw(msc,0.5,{Scale=1},Enum.EasingStyle.Back)
    end)
    closeBtn.Activated:Connect(function()
        tw(closeBtn,0.08,{BackgroundColor3=Color3.fromRGB(255,70,120)})
        tw(mainScale,0.26,{Scale=0.8},Enum.EasingStyle.Back)
        task.wait(0.28)
        mini.Visible=false;main.Visible=false;mainScale.Scale=1
        closeAllFeatures()
        task.wait(0.05);gui:Destroy()
    end)
    main.Visible=true;mainScale.Scale=0.78
    tw(mainScale,0.6,{Scale=1},Enum.EasingStyle.Back)
    task.spawn(function()
        while main.Parent do
            local p2=(math.sin(os.clock()*2)+1)/2
            mainStroke.Transparency=0.65-p2*0.35
            bl.BackgroundTransparency=p2*0.4
            pl.Text="PING "..math.random(10,18).."ms"
            task.wait(0.8)
        end
    end)
end

-- ============ Onboarding ============
local function runOnboarding()
    local locale=UI_LOCALE
    local pendingStyle=UI_STYLE
    local pendingLoad=LOAD_SCREEN
    local pendingTheme=THEME_NAME
    local page=1
    local maxPages=4
    local gui=new("ScreenGui",{Name="VoidOnboarding",ResetOnSpawn=false,IgnoreGuiInset=true,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=9990,Parent=PG})
    local bg=new("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(0,0,0),BackgroundTransparency=0.35,BorderSizePixel=0,Parent=gui})
    local card=new("Frame",{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromOffset(540,440),BackgroundColor3=Theme.Background,BorderSizePixel=0,Parent=gui})
    corner(card,20)
    stroke(card,Theme.Stroke,1)
    local cardScale=Instance.new("UIScale")
    cardScale.Scale=0.85
    cardScale.Parent=card
    tw(cardScale,0.45,{Scale=1},Enum.EasingStyle.Back)
    local accent=new("Frame",{Size=UDim2.fromOffset(3,28),Position=UDim2.fromOffset(22,24),BackgroundColor3=Theme.Accent,BorderSizePixel=0,Parent=card})
    corner(accent,2)
    local titleLabel=new("TextLabel",{Position=UDim2.fromOffset(34,20),Size=UDim2.new(1,-56,0,24),BackgroundTransparency=1,TextColor3=Theme.Text,TextSize=18,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,Parent=card})
    local subLabel=new("TextLabel",{Position=UDim2.fromOffset(34,46),Size=UDim2.new(1,-56,0,16),BackgroundTransparency=1,TextColor3=Theme.SubText,TextSize=12,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,Parent=card})
    local progressLabel=new("TextLabel",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-22,0,26),Size=UDim2.fromOffset(60,20),BackgroundTransparency=1,TextColor3=Theme.AccentSoft,TextSize=12,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Right,Parent=card})
    local content=new("Frame",{Position=UDim2.fromOffset(22,80),Size=UDim2.new(1,-44,1,-150),BackgroundTransparency=1,Parent=card})
    local backBtn=new("TextButton",{Position=UDim2.fromOffset(22,440-52),Size=UDim2.fromOffset(120,36),BackgroundColor3=Theme.BackgroundTop,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false,BorderSizePixel=0,Parent=card})
    corner(backBtn,10)
    local nextBtn=new("TextButton",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-22,0,440-52),Size=UDim2.fromOffset(140,36),BackgroundColor3=Theme.Accent,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false,BorderSizePixel=0,Parent=card})
    corner(nextBtn,10)
    local function T(en,zh) return {en=en,zh=zh} end
    local pageTitle={
        T("Choose Your Language","选择你的语言"),
        T("Choose UI Style","选择界面风格"),
        T("Load Screen","启动加载动画"),
        T("Choose Theme","选择主题色"),
    }
    local pageSub={
        T("Pick a language for this script. You can change it later.","选择脚本语言。此项后续可在设置中更改。"),
        T("Pick your preferred interface. You can change this later.","选择偏好的界面。此项后续可以更改。"),
        T("Enable the intro animation on launch. You can change this later.","启动时是否播放开场动画。此项后续可以更改。"),
        T("Purple: exclusive background image + dark base. Blue: minimalist, no image, deep blue base. You can change this later.","紫色：专属背景图 + 深色底。蓝色：更简约，无背景图，深蓝底。此项后续可以更改。"),
    }
    local function loc(t) return t[locale] or t.en end
    local function setHead()
        titleLabel.Text=loc(pageTitle[page])
        subLabel.Text=loc(pageSub[page])
        progressLabel.Text=string.format("%d / %d",page,maxPages)
        backBtn.Visible=page>1
        backBtn.Text=(locale=="zh") and "上一步" or "Back"
        nextBtn.Text=(page==maxPages) and ((locale=="zh") and "完成" or "Finish") or ((locale=="zh") and "下一步" or "Next")
    end
    local function clearContent()
        for _,c in ipairs(content:GetChildren()) do c:Destroy() end
    end
    local function buildPage()
        clearContent()
        setHead()
        if page==1 then
            local function langBtn(y,label,code,hint)
                local b=new("TextButton",{Position=UDim2.fromOffset(0,y),Size=UDim2.new(1,0,0,60),BackgroundColor3=(code==locale) and Theme.Accent or Theme.Surface,BorderSizePixel=0,Text="",AutoButtonColor=false,Parent=content})
                corner(b,14)
                stroke(b,(code==locale) and Theme.Accent or Theme.Stroke,1)
                new("TextLabel",{Position=UDim2.fromOffset(16,10),Size=UDim2.new(1,-32,0,24),BackgroundTransparency=1,Text=label,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=16,TextXAlignment=Enum.TextXAlignment.Left,Parent=b})
                new("TextLabel",{Position=UDim2.fromOffset(16,32),Size=UDim2.new(1,-32,0,20),BackgroundTransparency=1,Text=hint,TextColor3=Theme.SubText,Font=Enum.Font.Gotham,TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,Parent=b})
                b.MouseButton1Click:Connect(function() locale=code buildPage() end)
            end
            langBtn(20,"English","en","Continue in English")
            langBtn(100,"中文","zh","使用中文继续")
        elseif page==2 then
            local function styleBtn(y,title,desc,code)
                local b=new("TextButton",{Position=UDim2.fromOffset(0,y),Size=UDim2.new(1,0,0,72),BackgroundColor3=(code==pendingStyle) and Theme.Accent or Theme.Surface,BorderSizePixel=0,Text="",AutoButtonColor=false,Parent=content})
                corner(b,14)
                stroke(b,(code==pendingStyle) and Theme.Accent or Theme.Stroke,1)
                new("TextLabel",{Position=UDim2.fromOffset(16,10),Size=UDim2.new(1,-32,0,24),BackgroundTransparency=1,Text=title,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=15,TextXAlignment=Enum.TextXAlignment.Left,Parent=b})
                new("TextLabel",{Position=UDim2.fromOffset(16,36),Size=UDim2.new(1,-32,0,32),BackgroundTransparency=1,Text=desc,TextColor3=Theme.SubText,Font=Enum.Font.Gotham,TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,Parent=b})
                b.MouseButton1Click:Connect(function() pendingStyle=code buildPage() end)
            end
            styleBtn(10,"ZvmUI",loc(T("Elastic modern UI. Recommended.","弹性现代界面，推荐。")),"zvm")
            styleBtn(96,"Classic",loc(T("Lightweight classic UI.","轻量经典界面。")),"classic")
        elseif page==3 then
            local function loadBtn(y,title,desc,value)
                local b=new("TextButton",{Position=UDim2.fromOffset(0,y),Size=UDim2.new(1,0,0,72),BackgroundColor3=(value==pendingLoad) and Theme.Accent or Theme.Surface,BorderSizePixel=0,Text="",AutoButtonColor=false,Parent=content})
                corner(b,14)
                stroke(b,(value==pendingLoad) and Theme.Accent or Theme.Stroke,1)
                new("TextLabel",{Position=UDim2.fromOffset(16,10),Size=UDim2.new(1,-32,0,24),BackgroundTransparency=1,Text=title,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=15,TextXAlignment=Enum.TextXAlignment.Left,Parent=b})
                new("TextLabel",{Position=UDim2.fromOffset(16,36),Size=UDim2.new(1,-32,0,32),BackgroundTransparency=1,Text=desc,TextColor3=Theme.SubText,Font=Enum.Font.Gotham,TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,Parent=b})
                b.MouseButton1Click:Connect(function() pendingLoad=value buildPage() end)
            end
            loadBtn(10,loc(T("Enable Load Screen","开启加载动画")),loc(T("Show intro animation on launch.","启动时播放开场动画。")),true)
            loadBtn(96,loc(T("Disable Load Screen","关闭加载动画")),loc(T("Skip intro animation.","跳过开场动画。")),false)
        elseif page==4 then
            local function themeBtn(y,title,desc,code,accentC,accentSoftC)
                local b=new("TextButton",{Position=UDim2.fromOffset(0,y),Size=UDim2.new(1,0,0,88),BackgroundColor3=(code==pendingTheme) and accentC or Theme.Surface,BorderSizePixel=0,Text="",AutoButtonColor=false,Parent=content})
                corner(b,14)
                stroke(b,(code==pendingTheme) and accentC or Theme.Stroke,1)
                new("TextLabel",{Position=UDim2.fromOffset(16,10),Size=UDim2.new(1,-120,0,24),BackgroundTransparency=1,Text=title,TextColor3=Theme.Text,Font=Enum.Font.GothamBold,TextSize=15,TextXAlignment=Enum.TextXAlignment.Left,Parent=b})
                new("TextLabel",{Position=UDim2.fromOffset(16,36),Size=UDim2.new(1,-120,0,50),BackgroundTransparency=1,Text=desc,TextColor3=Theme.SubText,Font=Enum.Font.Gotham,TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,TextYAlignment=Enum.TextYAlignment.Top,Parent=b})
                local d1=new("Frame",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-84,0,22),Size=UDim2.fromOffset(24,24),BackgroundColor3=accentC,BorderSizePixel=0,Parent=b})
                corner(d1,12)
                local d2=new("Frame",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-52,0,22),Size=UDim2.fromOffset(24,24),BackgroundColor3=accentSoftC,BorderSizePixel=0,Parent=b})
                corner(d2,12)
                b.MouseButton1Click:Connect(function() pendingTheme=code buildPage() end)
            end
            themeBtn(10,loc(T("Purple Theme","紫色主题")),loc(T("Exclusive background image + dark base.","专属背景图 + 深色底。")),"purple",Color3.fromRGB(124,108,255),Color3.fromRGB(162,136,255))
            themeBtn(108,loc(T("Blue Theme","蓝色主题")),loc(T("Minimalist, deep blue base, no image.","简约风格，深蓝底，无背景图。")),"blue",Color3.fromRGB(65,145,255),Color3.fromRGB(120,180,255))
        end
    end
    backBtn.MouseButton1Click:Connect(function() if page>1 then page=page-1 buildPage() end end)
    nextBtn.MouseButton1Click:Connect(function()
        if page<maxPages then
            page=page+1
            buildPage()
        else
            UI_LOCALE=locale
            UI_STYLE=pendingStyle
            LOAD_SCREEN=pendingLoad
            THEME_NAME=pendingTheme
            State.LoadScreenEnabled=pendingLoad
            Persist.set("UILocale",UI_LOCALE)
            Persist.set("UIStyle",UI_STYLE)
            Persist.set("LoadScreenEnabled",LOAD_SCREEN)
            Persist.set("ZvmTheme",THEME_NAME)
            Persist.set("OnboardingShown",true)
            Persist.flush()
            ONBOARDING_SHOWN=true
            ZvmUI.ApplyTheme(THEME_NAME)
            tw(cardScale,0.28,{Scale=0.85})
            tw(bg,0.28,{BackgroundTransparency=1})
            task.wait(0.3)
            gui:Destroy()
            if UI_STYLE=="classic" then buildClassicUI() else buildZvmUI() end
        end
    end)
    buildPage()
end

-- ============ 启动入口 ============
task.spawn(function()
    while true do
        task.wait(10)
        saveElapsed()
        Persist.flush()
    end
end)
if not ONBOARDING_SHOWN then
    if LOAD_SCREEN then runLoadScreen() end
    runOnboarding()
else
    if LOAD_SCREEN then runLoadScreen() end
    if UI_STYLE=="classic" then buildClassicUI() else buildZvmUI() end
end
