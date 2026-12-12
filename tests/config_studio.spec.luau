-- Offline production-module checks. No Roblox/executor process is used.
local nativeTypeof = typeof
local function typeof(v) return type(v)=="table" and v.__kind or nativeTypeof(v) end
local function clone(v) if type(v)~="table" then return v end; local r={}; for k,x in pairs(v) do r[k]=clone(x) end; return r end
local Color3={new=function(r,g,b) return {__kind="Color3",R=r,G=g,B=b} end}
local UDim2={new=function(xs,xo,ys,yo) return {__kind="UDim2",X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end}
local Enum={KeyCode={Unknown={__kind="EnumItem",Name="Unknown"},H={__kind="EnumItem",Name="H"}},EasingStyle={Quart="Quart"},EasingDirection={Out="Out"}}
local TweenInfo={new=function(duration) return {Time=duration} end}
local Vector2={new=function(x,y)return {X=x,Y=y}end}
Enum.Font={GothamMedium="GothamMedium",GothamBold="GothamBold",Code="Code"}
Enum.TextXAlignment={Left="Left"}
Enum.UserInputType={MouseButton1="MouseButton1",MouseMovement="MouseMovement",Touch="Touch"}
local documents,serial={},0
local http={}
function http:JSONEncode(v) serial=serial+1; local key="json-"..serial; documents[key]=clone(v); return key end
function http:JSONDecode(key) if not documents[key] then error("Malformed JSON") end; return clone(documents[key]) end
function http:GenerateGUID() serial=serial+1; return "guid-"..serial end
local game={GetService=function() return http end}
local task={spawn=function(fn) fn() end,wait=function() return .1 end}
local __onrusha_modules={}
-- PRODUCTION_MODULE
local Manager=__onrusha_modules["Core/ConfigManager"]()
local Studio=__onrusha_modules["Core/ConfigStudio"]()
local enabled=false
local owner={_components={toggle={Name="Enabled",Type="Toggle",Get=function() return enabled end,Set=function(_,v) enabled=v end}},_settings={},_ctx={_scale=1}}
owner.Theme={GetName=function() return "Minimal" end,Get=function() return {} end}
local manager=Manager.new(owner)
local json=http:JSONEncode({Version=1,Values={toggle=true}})
local fs,failWrite={},false
local api={isfolder=function() return true end,isfile=function(path) return fs[path]~=nil end,readfile=function(path) if not fs[path] then error("Missing file") end; return fs[path] end,writefile=function(path,value) if failWrite then error("Disk unavailable") end; fs[path]=value end}
local studio=Studio.new(owner,manager,http,{api})
local item,failure=studio:Create("Private config",json,1818,"")
assert(item,failure)
assert(studio.Storage=="file" and studio.Revision==1)
assert(enabled==false,"Creating/saving a config must never apply it")
local preview=assert(studio:Preview(item.Id))
assert(not studio:Apply(item.Id,preview,999),"Wrong-game Apply was allowed")
assert(studio:Apply(item.Id,preview,1818))
assert(enabled==true)
enabled=false
assert(studio:SetDraft(item.Id,"malformed")==false)
assert(not studio:Save(item.Id))
assert(item.Json==json,"Invalid draft overwrote the last saved version")
assert(studio:Persist())
local restored=Studio.new(owner,manager,http,{api})
assert(#restored.Items==1 and restored.Items[1].Draft=="malformed")
assert(restored.Items[1].Json==json,"Journal recovery lost the saved copy")
fs["OnrushaConfigStudio/workspace-"..(studio.Revision%2==0 and "a" or "b")..".json"]="corrupted"
local recovered=Studio.new(owner,manager,http,{api})
assert(#recovered.Items==1 and recovered.Items[1].Draft==nil,"Previous verified slot was not recovered")
assert(not studio:Create("../", "invalid",1818,""))
assert(studio:Rename(item.Id,"../../display name"),"Display names should not become file paths")
for path in pairs(fs) do assert(path:match("^OnrushaConfigStudio/workspace%-%a%.json$"),"User name leaked into a filesystem path") end
failWrite=true
local valid=http:JSONEncode({Version=1,Values={toggle=false}})
assert(studio:SetDraft(item.Id,valid))
local durable,message=studio:Save(item.Id)
assert(not durable and studio.Storage=="memory" and item.Json==valid and message:find("retained"),"Failed writes were reported as durable saves")
local weak=Studio.new(owner,manager,http,{{readfile=false,writefile=false}})
assert(weak.Storage=="memory")
local weakItem=assert(weak:Create("Memory only",json,1818,""))
assert(not weak:Save(weakItem.Id))
assert(weak:Export(weakItem.Id)==json)
local schema={schemaVersion=1,categories={{id="general",label="General",settings={{id="toggle",type="toggle",default=false},{id="strength",type="slider",min=0,max=10,step=.5}}}}}
assert(weak:RegisterSchema("test-v1",schema))
local good=http:JSONEncode({Version=1,Values={toggle=true,strength=2.5}})
assert(weak:Validate(good,"test-v1"))
assert(not weak:Validate(http:JSONEncode({Version=1,Values={strength=2.3}}),"test-v1"))
assert(not weak:Validate(http:JSONEncode({Version=1,Values={unexpected=true}}),"test-v1"))
local badAdapter=assert(weak:Create("Needs adapter",good,1818,"test-v1"))
assert(not weak:Apply(badAdapter.Id,weak:Preview(badAdapter.Id),1818),"Missing adapter was reported as success")
assert(weak:RegisterSchema("adapter-v1",schema,function() return false,"Simulated failure" end))
local adapted=assert(weak:Create("Adapter config",good,1818,"adapter-v1"))
assert(not weak:Apply(adapted.Id,weak:Preview(adapted.Id),1818))
local nested={schemaVersion=1,categories={{id="nested",label="Nested",settings={{id="group",type="group",children={{id="custom",type="trusted"}}}}}}}
local serialized,deserialized=0,0
assert(weak:RegisterControl("trusted",{Validate=function(value) return type(value)=="number" and value>=0 end,Serialize=function(value) serialized=serialized+1;return tostring(value) end,Deserialize=function(value) deserialized=deserialized+1;return tonumber(value) end}))
assert(weak:RegisterSchema("nested-v1",nested))
local nestedItem=assert(weak:Create("Nested custom",http:JSONEncode({Version=1,Values={custom="5"}}),1818,"nested-v1"))
assert(weak:SetValue(nestedItem.Id,"custom",7))
assert(serialized==1 and deserialized>0)
assert(weak:Validate(nestedItem.Draft,"nested-v1"))
print("PASS: file read-back, recovery journal, malformed drafts, memory fallback, path isolation, schema values and guarded application")

assert(weak:RegisterAction("trusted-action",function(doc)return doc.Values.toggle==true end))
assert(weak:InvokeAction("trusted-action",weakItem.Id))
assert(weak:RegisterAction("failed-action",function()return false end))
assert(not weak:InvokeAction("failed-action",weakItem.Id))
local requestCount=0
weak.Requester=function(options)
    requestCount=requestCount+1
    assert(options.Method=="GET" and options.Url:sub(1,20)=="https://onrusha.fun/")
    return {StatusCode=200,Body=http:JSONEncode({ok=true,items={{id=1,game="QA game",has_schema=true,schema_id="qa-v1"}},schema=schema,place_id=1818,universe_id=123})}
end
local games,remoteFailure=weak:Games();assert(games,remoteFailure);assert(#games==1)
assert(#weak:Games()==1 and requestCount==1,"Game catalog cache was bypassed")
assert(weak:RemoteGET("/api/config-schemas/qa-v1").schema.schemaVersion==1)
assert(weak:ResolveGame("universe",123).place_id==1818)
assert(not weak:ResolveGame("universe","../evil"))
weak.Requester=function()return {StatusCode=500,Body=http:JSONEncode({ok=true})}end
assert(not weak:RemoteGET("/api/config-games"),"HTTP errors were accepted")
print("PASS: public game/schema adapter, safe identifiers, cache and HTTP status handling")

local Motion=__onrusha_modules["Core/Motion"]()
local created,cancelled,connections=0,0,0
local service={}
function service:Create(object,info,goal)
    created=created+1
    local event={listeners={}}
    function event:Connect(fn) connections=connections+1; local connected=true; table.insert(self.listeners,fn); return {Disconnect=function() if connected then connections=connections-1; connected=false end end} end
    local tween={Completed=event,Play=function() end,Cancel=function() cancelled=cancelled+1 end}
    return tween
end
local settings={AnimationsEnabled=true,AnimationSpeed=1}
local motion=Motion.new(service,function() return settings end)
local object={Value=0}
motion:Play(object,.2,{Value=1});motion:Play(object,.2,{Value=2})
assert(created==2 and cancelled==1 and motion.Count==1 and connections==1)
settings.ReducedMotion=true
motion:Play(object,.2,{Value=3})
assert(motion.Count==0 and connections==0 and object.Value==3,"Reduced motion did not cancel its previous tween")
settings.ReducedMotion=false
motion:Play(object,.2,{Value=4})
motion:SetQuality("Minimal",false)
assert(object.Value==4 and connections==0 and motion.Count==0,"Minimal froze an in-flight transition")
motion:SetQuality("Cinematic",true)
for _=1,300 do motion:Sample(.06) end
assert(motion.Quality=="Minimal","Sustained slow frames did not lower quality")
for _=1,2000 do motion:Sample(.01) end
assert(motion.Quality=="Balanced","Hysteresis did not recover after sustained fast frames")
motion:SetQuality("Cinematic",false)
for _=1,400 do motion:Sample(.1) end
assert(motion.Quality=="Cinematic","Manual quality was overridden")
motion:Play(object,.2,{Value=4});motion:Destroy()
assert(motion.Count==0 and connections==0)
print("PASS: tween cancellation, reduced motion, cleanup, adaptive hysteresis and manual quality")

-- Capability fallback creates only supported instances and caps decorative resources.
local eventConnections=0
local function signal()
    local handlers={}
    return {Connect=function(_,fn) eventConnections=eventConnections+1;handlers[fn]=true;local live=true;return {Disconnect=function()if live then live=false;eventConnections=eventConnections-1;handlers[fn]=nil end end}end,Fire=function()local queued={};for fn in pairs(handlers)do table.insert(queued,fn)end;for _,fn in ipairs(queued)do fn()end end}
end
local objectCount=0
Instance={new=function(class)
    if class=="UIShadow" then error("Unsupported native class") end
    assert(class=="Frame" or class=="UICorner")
    objectCount=objectCount+1
    return {Destroy=function() end}
end}
UDim={new=function(_,offset)return {Offset=offset}end}
UDim2.fromOffset=function(x,y)return UDim2.new(0,x,0,y)end
local Shadow=__onrusha_modules["Core/Shadow"]()
local parent={ZIndex=5,Destroying=signal()}
local shadow=Shadow.new({Settings={MotionQuality="Balanced"}})
shadow.Parent=parent
assert(objectCount==6 and eventConnections==1)
shadow.Transparency=.7
assert(objectCount==6,"Property updates leaked decorative instances")
shadow:Destroy()
assert(eventConnections==0)
local before=objectCount
local minimal=Shadow.new({Settings={MotionQuality="Minimal"}})
minimal.Parent=parent
assert(objectCount==before,"Minimal mode created shadow layers")
minimal:Destroy()
local shadows={}
for index=1,50 do local item=Shadow.new({Settings={}});item.Parent=parent;table.insert(shadows,item)end
assert(objectCount-before==32*6,"Shadow resource budget was exceeded")
for _,item in ipairs(shadows)do item:Destroy()end
assert(eventConnections==0)
print("PASS: shadow capability fallback, bounded instance budget and connection cleanup")

do
    -- Owned-script binding: real production Studio/Manager, persisted fake device storage.
    local radius=100
    local widget={Name="Presentation radius",Type="Slider",_tabName="Visuals",_options={Min=100,Max=5000,Step=1},Get=function()return radius end,Set=function(_,value)radius=value end}
    local scale=100
    local buttonScale={Name="Button scale",Type="Slider",_tabName="Mobile",_options={Min=50,Max=200,Step=1},Get=function()return scale end,Set=function(_,value)scale=value end}
    local runtimeOwner={_components={espMaxDist=widget,mobileBtnScale=buttonScale},_settings={},_ctx={_scale=1},Theme=owner.Theme}
    local runtimeManager=Manager.new(runtimeOwner)
    local storage={}
    local files={isfile=function(path)return storage[path]~=nil end,readfile=function(path)return storage[path]end,writefile=function(path,value)storage[path]=value end}
    local runtime=Studio.new(runtimeOwner,runtimeManager,http,{files})
    local binding={Id="syi-presentation-v1",PlaceId=1818,Controls={"espMaxDist","mobileBtnScale"}}
    assert(runtime:BindRuntime(binding))
    local item=assert(runtime:Create("Owned presentation",runtime:RuntimeDocument(),1818,binding.Id))
    assert(runtime:SetValue(item.Id,"espMaxDist",175))
    assert(runtime:SetValue(item.Id,"mobileBtnScale",125))
    assert(radius==100,"Editor changed the running feature before Apply")
    assert(runtime:Save(item.Id))
    assert(runtime:Apply(item.Id,assert(runtime:Preview(item.Id)),1818))
    assert(radius==175)
    assert(runtime:SetAutoload(1818,item.Id))
    radius=100
    scale=100
    local nextRuntime=Studio.new(runtimeOwner,Manager.new(runtimeOwner),http,{files})
    assert(radius==100,"Restore implicitly applied settings before controls were ready")
    assert(nextRuntime:BindRuntime({Id="syi-presentation-v2",PlaceId=1818,Controls=binding.Controls}))
    assert(not nextRuntime:Ready(1818) and radius==100 and scale==100)
    local ui={Studio=nextRuntime}
    game.PlaceId=1818
    -- PUBLIC_READY_BRIDGE
    assert(not ui:BindConfigRuntime({PlaceId=999,Id=binding.Id,Controls=binding.Controls}))
    local bound,applied=ui:BindConfigRuntime(binding)
    assert(bound and applied,"Public binding did not signal readiness")
    assert(radius==175 and scale==125,"Reload/Auto Apply lost the saved value")
    assert(not nextRuntime:Ready(999),"Autoload crossed a game boundary")
    assert(not nextRuntime:BindRuntime({Id="unsafe",PlaceId=1818,Controls={"not-registered"}}))
    local wrong={schemaVersion=1,categories={false}}
    assert(not nextRuntime:RegisterSchema("malformed",wrong),"Malformed schema escaped validation")
    print("PASS: owned binding Create/Edit/Save/Apply/Reload/Auto Apply without feature behavior changes")
end

do
    local Form=__onrusha_modules["Core/FormControls"]()
    assert(Form.Quantize(4.76,0,10,.5)==5)
    assert(Form.Quantize(-1,0,10,.5)==0)
    assert(Form.Quantize(0/0,0,10,.5)==nil)
    local Surface=__onrusha_modules["Core/Surface"]()
    local state={Settings={},Motion={Quality="Minimal"}}
    assert(Surface.Profile(state).Depth==0)
    local reduced, density
    local qualityState={Settings={LowPerformance=false},Effects={SetReducedMotion=function(_,value)reduced=value end,SetDensity=function(_,value)density=value end},WindowShadow={}}
    Surface.ApplyQuality(qualityState,"Minimal")
    assert(reduced==true and qualityState.Settings.LowPerformance and qualityState.WindowShadow.Enabled==false)
    Surface.ApplyQuality(qualityState,"Balanced")
    assert(reduced==false and density==4 and not qualityState.Settings.LowPerformance and qualityState.WindowShadow.Enabled)
    state.Motion.Quality="Balanced"
    local balanced=Surface.Profile(state).Depth
    state.Motion.Quality="Cinematic"
    assert(Surface.Profile(state).Depth>balanced)
    state.Settings.ReducedMotion=true
    assert(Surface.Profile(state).Depth==0)
    local Assets=__onrusha_modules["Core/Assets"]()
    local calls=0
    local images=Assets.new({PreloadAsync=function()calls=calls+1 end})
    assert(not images:Warm("rbxassetid://1","Minimal"))
    for _=1,3 do assert(images:Warm("rbxassetid://1","Balanced")) end
    assert(calls==1,"Image warm cache repeated a request")
    for index=2,90 do images:Warm("rbxassetid://"..index,"Cinematic")end
    assert(#images.Order<=64)
    images:Destroy()
    assert(not images:Warm("rbxassetid://99","Cinematic"))
    print("PASS: quantized visual controls, distinct motion profiles and bounded image cache")
end

do
    -- Deterministic native-GUI mock: lifecycle and events, not a visual Roblox claim.
    local pending,delayed={},{}
    local oldSpawn,oldDelay=task.spawn,task.delay
    task.spawn=function(fn)table.insert(pending,fn)end
    task.delay=function(_,fn)table.insert(delayed,fn)end
    local connected,live=0,0
    local function event()
        local callbacks={}
        return {Connect=function(_,fn)
            connected=connected+1
            callbacks[fn]=true
            local active=true
            return {Disconnect=function()if active then active=false;callbacks[fn]=nil;connected=connected-1 end end}
        end,Fire=function(_,...)local list={};for fn in pairs(callbacks)do table.insert(list,fn)end;for _,fn in ipairs(list)do fn(...)end end}
    end
    UDim2.fromScale=function(x,y)return UDim2.new(x,0,y,0)end
    -- Production module resolves Vector2/UDim2/Enum through lexical globals below.
    local function make(class,props,parent)
        local object={ClassName=class,Parent=parent,Children={},AbsoluteSize={X=300,Y=200},AbsolutePosition={X=0,Y=0},Destroying=event(),Activated=event(),MouseEnter=event(),MouseLeave=event(),InputBegan=event(),InputEnded=event(),Attributes={}}
        for key,value in pairs(props)do object[key]=value end
        if parent and parent.Children then table.insert(parent.Children,object)end
        live=live+1
        function object:Destroy()
            if self.Dead then return end
            self.Dead=true
            self.Destroying:Fire()
            for _,child in ipairs(self.Children)do child:Destroy()end
            self.Parent=nil
            live=live-1
        end
        function object:GetAttribute(key)return self.Attributes[key]end
        function object:SetAttribute(key,value)self.Attributes[key]=value end
        function object:FindFirstChild(name)for _,child in ipairs(self.Children)do if child.Name==name then return child end end end
        return object
    end
    -- Intro is instantiated with mock constructors injected through its environment.
    -- Constructors used by the module need globals, provided through a trusted test factory.
    local Intro=__onrusha_modules["Core/Intro"]()
    local Form=__onrusha_modules["Core/FormControls"]()
    local input={InputChanged=event(),InputEnded=event()}
    local colors={}
    local style={Bind=function()end}
    local row=make("Frame",{},nil)
    local slider
    assert(Form.Build({Spec={type="slider",min=0,max=10,step=.5},Parent=row,Make=make,Theme=style,Input=input,Value=2,Set=function(value)slider=value;return true end}))
    local track=row.Children[1]
    local pointer={UserInputType=Enum.UserInputType.MouseButton1,Position={X=150,Y=0}}
    track.InputBegan:Fire(pointer)
    assert(slider==5,"Slider pointer did not map to a quantized value")
    input.InputChanged:Fire({UserInputType=Enum.UserInputType.MouseMovement,Position={X=300,Y=0}})
    assert(slider==10)
    input.InputEnded:Fire(pointer)
    row:Destroy()
    assert(connected==0 and live==0,"Slider leaked global input listeners")
    local picker=make("Frame",{},nil)
    assert(Form.Build({Spec={type="color"},Parent=picker,Make=make,Theme=style,Input=input,Value={__onrushaType="Color3",R=1,G=1,B=1},Set=function(value)colors=value;return true end}))
    local redRail=picker.Children[2]
    redRail.InputBegan:Fire({UserInputType=Enum.UserInputType.Touch,Position={X=60,Y=0}})
    assert(math.abs(colors.R-.2)<1e-6 and colors.G==1 and colors.B==1)
    picker:Destroy()
    assert(connected==0 and live==0,"Color picker leaked input listeners")
    local Surface=__onrusha_modules["Core/Surface"]()
    local uiMotion=Motion.new(service,function()return {}end)
    local button=make("TextButton",{},nil)
    local surfaceContext={Settings={},Motion=uiMotion}
    Surface.Interactive(surfaceContext,button,nil,make)
    local boundConnections=connected
    Surface.Interactive(surfaceContext,button,nil,make)
    assert(connected==boundConnections,"Repeated surface binding duplicated listeners")
    button.MouseEnter:Fire()
    button:Destroy()
    assert(connected==0 and live==0 and uiMotion.Count==0)
    uiMotion:Destroy()
    print("PASS: native slider pointer, RGB picker, listener disposal and idempotent surface binding")
    local context={Settings={},Motion=Motion.new(service,function()return {}end),_bootStages={Interface=true,Controls=true,Configs=true,Storage=true}}
    context.Motion:SetQuality("Cinematic",false)
    local finishes=0
    local env={Context=context,UI={Studio={Storage="file"}},Make=make,Theme={Get=function()return {Background={},Card={},Accent={},Border={},Text={},SecondaryText={},Warning={}}end},Options={},Parent={AbsoluteSize={X=320,Y=480},Children={}},Finish=function()finishes=finishes+1 end}
    -- The no-animation branch does not depend on Roblox constructors.
    context.Motion:SetQuality("Minimal",false)
    local lightweight=Intro(env)
    assert(lightweight.Lightweight and finishes==1 and live==0)
    context.Motion:SetQuality("Cinematic",false)
    local cinematic=Intro(env)
    assert(live>15 and context._introController==cinematic)
    local countBefore=live
    local second=Intro(env)
    assert(cinematic.Closed and live==countBefore,"Repeated Intro duplicated live GUI")
    second:Skip()
    assert(second.Closed and finishes==2 and live==0)
    for _,run in ipairs(pending)do run()end
    for _,run in ipairs(delayed)do run()end
    assert(finishes==2 and connected==0 and context.Motion.Count==0,"Skip leaked connections/tweens or opened twice")
    table.clear(pending);table.clear(delayed)
    local completed=Intro(env)
    for _,run in ipairs(pending)do run()end
    assert(completed.Closed and finishes==3 and live==0 and connected==0,"Full composition did not finish cleanly")
    context.Motion:Destroy()
    task.spawn=oldSpawn
    task.delay=oldDelay
    assert(connected==0)
    print("PASS: Minimal Intro, full composition, Skip, repeat initialization and tween/GUI cleanup")
end
