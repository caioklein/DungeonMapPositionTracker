local _, atlas = ...
local indicator, pose = {}, atlas.IndicatorPose
atlas.IndicatorLocator = indicator
local context, note, recent, lastReport
local max,min,abs,pi,sin,cos,sqrt = math.max,math.min,math.abs,math.pi,math.sin,math.cos,math.sqrt
local bearing = math.atan2 or function(y,x) return math.atan(y,x) end
local function secret(v) return issecretvalue and issecretvalue(v) end
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b=pcall(fn,...)
    if ok and not secret(a) and not secret(b) then return a,b end
end
local function clamp(v,a,b) return min(b,max(a,v)) end
local function wrap(t) return (t+pi)%(2*pi)-pi end

local function bounds(dungeon,remote)
    local box={math.huge,math.huge,-math.huge,-math.huge,math.huge,-math.huge}
    local function band(z)
        box[5],box[6]=min(box[5],z*6),max(box[6],z*6+6)
    end
    for _,area in pairs(atlas.calibration[dungeon.id] or {}) do
        local b=area.world
        if b and area.remote==remote then
            box[1],box[2]=min(box[1],b[1],b[3]),min(box[2],b[2],b[4])
            box[3],box[4]=max(box[3],b[1],b[3]),max(box[4],b[2],b[4])
            box[7]=area.startHeight or box[7]
        end
        for level in pairs(area.terrain or {}) do band(level) end
    end
    local survey=atlas.surveys and atlas.surveys[dungeon.id]
    if survey then
        local b=survey.common
        box[1],box[2],box[3],box[4]=min(box[1],b[3]),min(box[2],b[4]),max(box[3],b[1]),max(box[4],b[2])
        for _,section in ipairs(survey.stack.floors) do
            for level in pairs(section.stack.heights or {}) do band(level) end
        end
    end
    if box[1]>=box[3] or box[2]>=box[4] then return end
    if box[5]>box[6] then box[5],box[6]=-2400,2400 end
    box[7]=box[7] or (box[5]+box[6])/2
    box[5],box[6]=box[5]-12,box[6]+12
    return box
end

-- On these outdoor instance maps the local continent's pins also appear
-- on the minimap. Use distant landmarks from a different continent.
local localTerrain = { [2959]=0, [3001]=1, [3039]=0 }
local function selectPins(s,cx,cy)
    local b=s.box
    local x,y=cx or (b[1]+b[3])/2,cy or (b[2]+b[4])/2
    s.ringX,s.ringY=x,y
    s.landmarks={}
    local candidates,used,covered,list={},{},{},{}
    local function add(nodes,kind)
        if not kind then return end
        s.landmarks[kind]={}
        for _,node in ipairs(nodes or {}) do
            local a,d=node[3],node[4]
            local dx,dy=max(0,b[1]-a,a-b[3]),max(0,b[2]-d,d-b[4])
            if node[2]~=localTerrain[s.id] and dx*dx+dy*dy>=900^2 and not s.rejected[node] then
                s.landmarks[kind][node[1]]=node
                local angle=bearing(d-y,a-x)
                -- From the Pinnacle all usable landmarks lie to the east.
                -- Sample both near and far points across that narrower arc.
                local sector=s.remote and math.floor(angle*20/pi+.5) or math.floor(angle*8/pi+.5)%16
                candidates[#candidates+1]={node=node,kind=kind,angle=angle,
                    range=(a-x)^2+(d-y)^2,sector=sector}
            end
        end
    end
    local types=Enum.SuperTrackingMapPinType
    add(atlas.flightNodes,types.TaxiNode)
    add(atlas.fixedPOI,types.AreaPOI)
    table.sort(candidates,function(a,b) return a.range<b.range end)
    for pass=1,2 do
        if s.remote and pass==2 then
            table.sort(candidates,function(a,b) return a.range>b.range end)
            covered={}
        end
        for _,entry in ipairs(candidates) do
            if #list>=20 then break end
            local n=entry.node
            local key=math.floor(n[3]).."/"..math.floor(n[4])
            if not used[key] and ((pass==2 and not s.remote) or not covered[entry.sector]) then
                used[key],covered[entry.sector]=true,true
                list[#list+1]=entry
            end
        end
    end
    table.sort(list,function(a,b) return a.angle<b.angle end)
    s.ring,s.cursor={},0
    local stride=math.ceil(#list*.35)
    local function gcd(a,d) while d~=0 do a,d=d,a%d end return a end
    while stride>1 and gcd(stride,#list)~=1 do stride=stride-1 end
    for i=0,#list-1 do s.ring[i+1]=list[i*stride%#list+1] end
    return #list>=8
end

local function target()
    return read(C_SuperTrack.GetSuperTrackedMapPin)
end

-- A different map can change the target earlier in the same UI tick.
-- The currently drawn center then belongs to the preceding target.
local function pinChanged(kind,id)
    local s=context
    if not s or not s.landmarks or secret(kind) or secret(id) then return end
    local now=GetTime()
    if s.changedAt~=now then
        s.changedAt,s.priorNode=now,s.currentNode
    end
    s.currentNode=s.landmarks[kind] and s.landmarks[kind][id]
end
if hooksecurefunc and C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin then
    hooksecurefunc(C_SuperTrack,"SetSuperTrackedMapPin",pinChanged)
end

local function sharedLandmark(s,now)
    local kind,id=target()
    local node=s.landmarks[kind] and s.landmarks[kind][id]
    if s.changedAt==now and node==s.currentNode then node=s.priorNode end
    if node==s.sharedNode then return end
    s.sharedNode=node
    return node
end
local function matches(entry,kind,id)
    return entry and entry.kind==kind and entry.node[1]==id
end
local function owns(s)
    local kind,id=target()
    return matches(s.pin,kind,id) or matches(s.pending,kind,id)
end
local function release(s)
    if owns(s) then atlas.NavigationLocator.Restore(s.saved) end
    if s.alpha and read(s.marker.GetAlpha,s.marker)==0 then
        read(s.marker.SetAlpha,s.marker,s.alpha)
    end
    s.pin,s.pending,s.marker,s.alpha=nil,nil,nil,nil
    s.opened,s.nextRequest,s.ready,s.missingSince=nil,nil,nil,nil
end
function indicator.Stop()
    if context then
        local p=context.fix
        lastReport={id=context.id,time=GetTime(),status=indicator.Status(),
            samples=#context.samples,requests=context.requests}
        if p and GetTime()-p.when<.4 and context.doubt<3 then
            -- A search hint only. The next open must solve fresh observations.
            recent={id=context.id,remote=context.remote,time=p.when,point={unpack(p,1,5)}}
        end
        release(context)
    end
    context,note=nil,nil
end
local function clear(s)
    s.samples,s.fresh,s.nextSolve,s.job,s.fix,s.out={},0,0,nil,nil,nil
    s.walkX,s.walkY,s.stalled,s.lastRead,s.lastX=0,0,nil,nil,nil
    s.heading,s.early,s.strikes,s.validSeen=nil,nil,0,false
    s.rawX,s.rawY=0,0
end
local function pause(s,message)
    release(s)
    clear(s)
    note=message
end
function indicator.Available()
    return not (DungeonAtlasDB and DungeonAtlasDB.estimate==false)
        and C_Navigation and type(C_Navigation.GetFrame)=="function"
        and type(C_Navigation.HasValidScreenPosition)=="function"
        and C_SuperTrack and C_SuperTrack.GetSuperTrackedMapPin
        and C_SuperTrack.SetSuperTrackedMapPin and C_SuperTrack.ClearSuperTrackedMapPin
        and Enum and Enum.SuperTrackingMapPinType and WorldFrame~=nil
end

local keys={}
local function watchKey(action)
    for _,suffix in ipairs({"Start","Stop"}) do
        local down=suffix=="Start"
        if hooksecurefunc and type(_G[action..suffix])=="function" then
            hooksecurefunc(action..suffix,function() keys[action]=down end)
        end
    end
end
for _,key in ipairs({"MoveForward","MoveBackward","StrafeLeft","StrafeRight","TurnLeft","TurnRight"}) do
    watchKey(key)
end

local function advance(s,dt)
    local speed=atlas.Number(read(GetUnitSpeed,"player"))
    local back=keys.MoveBackward and not keys.MoveForward
    if speed and speed>0 and not back then s.pace=speed end
    s.speed=speed or (read(IsPlayerMoving) and (back and 4.5 or s.pace) or 0)
    local steering=read(IsMouselooking)
    local facing=atlas.Number(read(GetPlayerFacing))
    local ahead=(keys.MoveForward and 1 or 0)-(back and 1 or 0)
    local side=((keys.StrafeLeft or steering and keys.TurnLeft) and 1 or 0)
        -((keys.StrafeRight or steering and keys.TurnRight) and 1 or 0)
    local offset=(ahead==0 and side==0) and 0 or bearing(side,ahead)
    local p=s.fix
    if not p then
        -- During acquisition the camera yaw is still unknown. Keep relative
        -- motion separate until the solver can orient it against the pins.
        local distance=s.speed*dt
        if facing then
            s.walkX=s.walkX+distance*cos(facing+offset)
            s.walkY=s.walkY+distance*sin(facing+offset)
        else
            s.rawX=s.rawX+distance*cos(offset)
            s.rawY=s.rawY+distance*sin(offset)
        end
        return
    end
    p[4]=wrap(p[4]+(p[6] or 0)*dt)
    p[5]=p[5]+(p[7] or 0)*dt
    s.heading=facing or ((steering or keys.TurnLeft or keys.TurnRight) and p[4]) or s.heading or p[4]
    local angle=s.heading+offset
    if s.speed==0 or s.stalled and abs(wrap(angle-s.stalled))>.12 then s.stalled=nil end
    local distance=s.stalled and 0 or s.speed*dt
    local dx,dy=distance*cos(angle),distance*sin(angle)
    s.walkX,s.walkY=s.walkX+dx,s.walkY+dy
    p[1],p[2]=p[1]+dx,p[2]+dy
    s.travel=angle
    s.doubt=s.doubt+dt*.2+distance*(speed and .25 or .6)
    local ease=math.exp(-dt/.15)
    for i=1,3 do s.out[i]=s.out[i]*ease end
end

local function measure(s,frame)
    local scale=atlas.Number(read(frame.GetEffectiveScale,frame))
    local base=atlas.Number(read(WorldFrame.GetEffectiveScale,WorldFrame))
    local w,h=read(WorldFrame.GetSize,WorldFrame)
    if not w or not h then
        w,h=read(WorldFrame.GetWidth,WorldFrame),read(WorldFrame.GetHeight,WorldFrame)
    end
    local fov=tonumber((read(C_CVar and C_CVar.GetCVar or GetCVar,"cameraFov"))) or 90
    if not (w and h and base and scale and scale>0 and w>0 and h>0 and fov>0 and fov<180) then return end
    local ratio=base/scale
    if w~=s.width or h~=s.height or fov~=s.fov or ratio~=s.scale then
        clear(s)
        s.width,s.height,s.scale,s.fov=w,h,ratio,fov
        local size=atlas.Number(read(frame.GetWidth,frame)) or atlas.Number(read(frame.GetSize,frame))
        s.lens=pose.Lens(w*ratio,h*ratio,fov,(size and size>0 and size or 16)*ratio/2)
        s.edges={}
    end
    return true
end

local function classify(l,x,y)
    if abs(x)>=l.w-l.edge-.8 then return "side" end
    if y>=l.h-l.edge-.8 then return "top" end
    if y<=l.edge-l.h+.8 then return "low" end
    return "free"
end
local function observe(s,frame,now,shared)
    if frame.IsShown and read(frame.IsShown,frame)~=true then return end
    local ok,x,y=pcall(frame.GetCenter,frame)
    if not ok or secret(x) or secret(y) then return false end
    if not atlas.Number(x) or not atlas.Number(y) then return end
    local valid=read(C_Navigation.HasValidScreenPosition)
    if valid==nil then return end
    if valid then s.validSeen=true end
    -- Some UI configurations never assert the flag even while the visible
    -- indicator moves. Require the multi-pin consistency test in either case.
    if not valid and s.validSeen and read(C_Navigation.WasClampedToScreen)~=true then return end
    local l=s.lens
    x,y=x-l.w,y-l.h
    if abs(x)>l.w or abs(y)>l.h then return end
    if not shared and s.wait==2 and s.frames==1 then s.early=x return end
    if not shared and s.frames<s.wait then return end
    if s.early and s.lastX and abs(x-s.lastX)>8 then
        if abs(x-s.early)<1 then s.quick=s.quick+1 else s.slow=s.slow+1 end
        if s.quick>=10 and s.slow*5<s.quick then s.wait=1 end
    end
    s.early,s.lastX=nil,x
    local n=shared or s.pin.node
    if read(C_Navigation.WasClampedToScreen) then
        local margin=min(l.w-abs(x),l.h-abs(y))
        if margin>=0 and margin<l.h*.15 then
            local key=math.floor(margin*10+.5)
            local votes=s.edges[key] or {}
            s.edges[key]=votes
            votes[n]=true
            local count=0
            for _ in pairs(votes) do count=count+1 end
            if count>=3 and abs(l.edge-margin)>.2 then
                s.lens=pose.Lens(l.w*2,l.h*2,s.fov,margin)
                l=s.lens
                for _,r in ipairs(s.samples) do r.kind=classify(l,r.x,r.y) end
            end
        end
    end
    local row={node=n,x=x,y=y,kind=classify(l,x,y),time=s.before,zoom=s.zoom,
        wx=s.previousX,wy=s.previousY,rx=s.previousRawX,ry=s.previousRawY}
    s.samples[#s.samples+1]=row
    s.fresh=s.fresh+1
    s.lastRead=now
    return true
end

-- Walk back from the nominal pivot towards the camera when a ceiling
-- or wall shortens the boom. Only accept occupied height cells.
local function ground(s,p)
    local areas=atlas.calibration[s.id]
    local survey=atlas.surveys and atlas.surveys[s.id]
    if not survey and not s.dungeon.terrainTracking then return end
    local cp=cos(p[5])
    local dx,dy,dz=-cp*cos(p[4]),-cp*sin(p[4]),sin(p[5])
    local best,bx,by,bz
    for step=0,math.floor(s.zoom) do
        local x,y,z=p[1]+step*dx,p[2]+step*dy,p[3]+step*dz
        for _,area in ipairs(survey and survey.stack.floors or areas) do
            local b=survey and survey.common or area.world
            local u,v=(y-b[2])/(b[4]-b[2]),(x-b[1])/(b[3]-b[1])
            if u>=0 and v>=0 and u<1 and v<1 then
                local col,row,width,heights
                if survey then
                    col,row=atlas.PlateCell(area.stack,u,v)
                    width,heights=atlas.stackGrid[1],area.stack.heights
                else
                    width,heights=atlas.coverageGrid[1],area.terrain
                    col,row=math.floor(u*width),math.floor(v*atlas.coverageGrid[2])
                end
                if col and heights then
                    for level,cells in pairs(heights) do
                        local gap=max(0,level*6-z,z-level*6-6)
                        local cost=gap+step*.25
                        if gap<=min(8,2+p.zError) and (not best or cost<best)
                                and cells:byte(row*width+col+1)==49 then
                            best,bx,by,bz=cost,x,y,clamp(z,level*6+.1,level*6+5.9)
                        end
                    end
                end
            end
        end
        if best and step*.25>=best then break end
    end
    if best then
        p.groundX,p.groundY,p.groundZ=bx-p[1],by-p[2],bz-p[3]
    end
end

local function accept(s,p,job,now)
    if now-p.when>.65 then return end
    if not s.fix then
        -- Rebase the pending readings once, so subsequent motion is in yards
        -- along world axes even when the client withheld the initial facing.
        local c,d=cos(p[4]),sin(p[4])
        for _,r in ipairs(s.samples) do
            local x,y=r.rx-s.rawX,r.ry-s.rawY
            r.wx,r.wy=r.wx+c*x-d*y,r.wy+d*x+c*y
            r.rx,r.ry=0,0
        end
        local x,y=s.rawX-job.rx,s.rawY-job.ry
        p[1],p[2]=p[1]+c*x-d*y,p[2]+d*x+c*y
        s.rawX,s.rawY=0,0
    end
    p[1],p[2]=p[1]+s.walkX-job.wx,p[2]+s.walkY-job.wy
    p[4]=p[4]+(p[6] or 0)*(now-job.time)
    p[5]=p[5]+(p[7] or 0)*(now-job.time)
    local old=s.fix
    if old and s.speed>0 and s.travel then
        local along=(p[1]-old[1])*cos(s.travel)+(p[2]-old[2])*sin(s.travel)
        s.strikes=along<-.55*s.speed*(now-s.accepted) and (s.strikes or 0)+1 or 0
        if s.strikes>=3 then s.stalled=s.travel end
        if along>.4 then s.stalled=nil end
    end
    if old and (p[1]-old[1])^2+(p[2]-old[2])^2<400 and abs(p[3]-old[3])<10 then
        for i=1,3 do s.out[i]=s.out[i]+old[i]-p[i] end
    else
        s.out={0,0,0}
    end
    ground(s,p)
    s.heading=atlas.Number(read(GetPlayerFacing)) or (not old or read(IsMouselooking)) and p[4] or s.heading
    s.fix,s.accepted,s.doubt=p,now,p.error
    if (p[1]-s.ringX)^2+(p[2]-s.ringY)^2>180^2 then selectPins(s,p[1],p[2]) end
    s.nextSolve=job.time+.10
    note=("Estimated from %d navigation pins"):format(p.count)
end

local function solve(s,now)
    local span=clamp(1.25*#s.ring*s.wait*s.interval,.30,2)
    while s.samples[1] and now-s.samples[1].time>span do table.remove(s.samples,1) end
    if s.fix and (now-s.fix.when>1.5 or s.doubt>60) then
        s.fix,s.job,s.nextSolve=nil,nil,0
        note="Reacquiring navigation position"
    end
    if not s.job and now>=s.nextSolve and s.fresh>=3 then
        local rows,seen,unique,forward={},{},0,0
        for i=#s.samples,1,-1 do
            local r=s.samples[i]
            if not seen[r.node] then
                unique=unique+1
                seen[r.node]=true
                if r.kind=="free" or r.kind=="top" then forward=forward+1 end
                rows[#rows+1]={node=r.node,x=r.x,y=r.y,kind=r.kind,zoom=r.zoom,
                    dt=r.time-now,ox=r.wx-s.walkX,oy=r.wy-s.walkY,rx=r.rx-s.rawX,ry=r.ry-s.rawY}
            end
        end
        -- Leave room for outliers on the first fit. A six-pin batch can
        -- otherwise spend the whole search window on one bad landmark.
        local required=s.fix and 6 or min(10,#s.ring)
        if unique<required then
            note=("Reading navigation pins (%d/%d)"):format(unique,required)
            return
        end
        local prior=s.fix and {unpack(s.fix,1,7)}
        s.job=pose.Start(s.lens,rows,s.box,now,prior,s.hint)
        s.hint=nil
        s.job.wx,s.job.wy=s.walkX,s.walkY
        s.job.rx,s.job.ry=s.rawX,s.rawY
        s.fresh=0
        s.nextSolve=now+(prior and .1 or .5)
        if not prior then
            note=forward<2 and "Turn the camera around to find your position" or "Finding position · Hold camera steady"
            if s.remote and forward<6 then note="Face the camera east and hold steady to find your position" end
        end
    end
    if s.job then
        local done,p=pose.Step(s.job)
        if done then
            if p then
                accept(s,p,s.job,now)
            elseif s.fix and s.job.turn then
                s.fix[4]=s.fix[4]+s.job.turn
                s.doubt=s.doubt+.5
            end
            s.job=nil
        end
    end
end

local function blocked(s,reason)
    pause(s,reason)
    s.blocked=true
end

local function clickingPanel()
    if not (read(IsMouseButtonDown,"LeftButton") or read(IsMouseButtonDown,"RightButton")) then return false end
    if read(IsMouselooking) or (DungeonAtlasWindow and read(DungeonAtlasWindow.IsMouseOver,DungeonAtlasWindow)) then return false end
    local foci=read(GetMouseFoci)
    return foci and foci[1] and foci[1]~=WorldFrame
end

local function rememberMarker(s,frame)
    local marker=SuperTrackedFrame or frame
    if marker and not s.marker then
        local alpha=atlas.Number(read(marker.GetAlpha,marker))
        if alpha then s.marker,s.alpha=marker,alpha end
    end
    if s.marker and s.pin then read(s.marker.SetAlpha,s.marker,0) end
end

-- A request and the new target can arrive on different frames. Keep the
-- original destination until the request is confirmed, declined or canceled.
local function confirmPin(s,now)
    local entry=s.pending
    local kind,id=target()
    if matches(entry,kind,id) then
        s.pin,s.frames,s.pending=entry,0,nil
        if s.marker then read(s.marker.SetAlpha,s.marker,0) end
        return true
    end
    if kind and not matches(s.pin,kind,id) and (kind~=s.saved.kind or id~=s.saved.id) then
        pause(s,"Navigation target changed · Watching for shared pins")
        s.shared=true
        return
    end
    if now<s.deadline then return end
    s.pending=nil
    if not kind and s.pin then
        atlas.NavigationLocator.Restore(s.saved)
        release(s)
    end
    entry.failed=(entry.failed or 0)+1
    if entry.failed>=3 then
        s.rejected[entry.node]=true
        if not selectPins(s) then blocked(s,"Too few available navigation pins") end
    end
end

local function requestPin(s,now,frame)
    if clickingPanel() then return end
    if not s.pin then
        s.started=now
        s.saved=atlas.NavigationLocator.Remember()
        rememberMarker(s,frame)
    end
    s.cursor=s.cursor%#s.ring+1
    local entry=s.ring[s.cursor]
    s.requests=s.requests+1
    s.pending,s.deadline=entry,now+.08
    read(C_SuperTrack.SetSuperTrackedMapPin,entry.kind,entry.node[1])
    confirmPin(s,now)
end

-- The client may create its indicator lazily, only after accepting a
-- navigation target. Give each request time to attach before trying another.
local function awaitFrame(s,now)
    if s.ready then
        -- Some clients detach the widget briefly while changing targets.
        s.missingSince=s.missingSince or now
        if now-s.missingSince<.12 then return end
        pause(s,"Navigation frame lost · Retrying")
        s.resume=now+1
        return
    end
    s.opened=s.opened or now
    if now-s.opened>=2.5 then
        pause(s,"No navigation frame after requesting pins · Retrying")
        s.resume=now+1
        return
    end
    if now<(s.nextRequest or 0) then return end
    note="Starting the navigation indicator"
    s.nextRequest=now+.25
    requestPin(s,now)
end

local function update(s,now)
    if s.blocked then return end
    if WorldMapFrame and WorldMapFrame:IsShown() then
        if s.pin or s.pending or s.opened or s.ready then pause(s,"Navigation paused") end
        s.resume=now+.10
        return
    end
    if now<s.resume then return end
    if s.pending and not confirmPin(s,now) then return end
    if s.pin and not owns(s) then
        -- Leave a new user target or a competing map in control.
        pause(s,"Navigation target changed · Watching for shared pins")
        s.shared=true
    end
    if s.shared then
        local kind=target()
        if kind~=nil then
            s.vacantSince=nil
        else
            s.vacantSince=s.vacantSince or now
            if now-s.vacantSince<.5 then return end
            local priority=read(C_SuperTrack.GetHighestPrioritySuperTrackingType)
            if priority and Enum.SuperTrackingType and priority~=Enum.SuperTrackingType.MapPin then return end
            pause(s,"Restarting navigation")
            s.shared,s.sharedNode,s.vacantSince=nil,nil,nil
        end
    end
    local frame=read(C_Navigation.GetFrame)
    if s.shared and not frame then
        if s.ready then pause(s,"Waiting for shared indicator") end
        return
    end
    if not frame then return awaitFrame(s,now) end
    s.missingSince=nil
    if frame.IsAnchoringRestricted and read(frame.IsAnchoringRestricted,frame)~=false then
        blocked(s,"Navigation frame is restricted")
        return
    end
    if not measure(s,frame) then pause(s,"Waiting for navigation frame dimensions") return end
    if not s.ready then
        s.ready,s.started,s.frames=true,now,0
        s.before,s.zoom=now,atlas.Number(read(GetCameraZoom)) or 0
        if not s.shared then rememberMarker(s,frame) end
        note=s.shared and "Navigation target changed · Watching for shared pins" or "Waiting for navigation pins"
    end
    local dt=now-s.before
    if dt>.25 then clear(s) dt=0 end
    s.interval=s.interval*.9+dt*.1
    s.previousX,s.previousY=s.walkX,s.walkY
    s.previousRawX,s.previousRawY=s.rawX,s.rawY
    advance(s,dt)
    local shared=s.shared and sharedLandmark(s,now)
    if s.pin or shared then
        local priority=read(C_SuperTrack.GetHighestPrioritySuperTrackingType)
        if priority and Enum.SuperTrackingType and priority~=Enum.SuperTrackingType.MapPin then
            blocked(s,"Another navigation destination has priority")
            return
        end
        s.frames=s.frames+1
        local result=observe(s,frame,now,shared)
        if result==false then blocked(s,"Navigation frame coordinates unavailable") return end
        if now-(s.lastRead or s.started)>2 then
            pause(s,"Waiting for a readable navigation indicator")
            s.resume=now+1
            return
        end
    end
    s.before=now
    local zoom=atlas.Number(read(GetCameraZoom)) or 0
    s.zoom=s.pin and s.zoom+(zoom-s.zoom)*(1-math.exp(-dt/.12)) or zoom
    solve(s,now)
    if s.shared or (s.pin and s.frames<s.wait) then return end
    requestPin(s,now,frame)
end

function indicator.Update(dungeon)
    if context and (not dungeon or dungeon.id~=context.id) then indicator.Stop() end
    if not dungeon or not indicator.Available() then return end
    local now=GetTime()
    -- Teleport destinations can be thousands of yards outside the main map.
    -- Split the search at that boundary and discard the old camera fit.
    local areas=atlas.calibration[dungeon.id]
    local remote=context and context.remote
    if areas and areas[1] and areas[1].hasRemote and (not context or now>=context.checkRoom) then
        local floor=atlas.SuggestFloor(dungeon)
        remote=floor and areas[floor.index] and areas[floor.index].remote or nil
        if context and context.remote~=remote then indicator.Stop() end
        if context then context.checkRoom=now+.2 end
    end
    if not context then
        local box=bounds(dungeon,remote)
        if not box then return end
        context={id=dungeon.id,dungeon=dungeon,box=box,rejected={},wait=2,quick=0,slow=0,requests=0,
            before=now,interval=1/60,pace=7,resume=0,zoom=0,remote=remote,checkRoom=now+.2}
        clear(context)
        if recent and recent.id==dungeon.id and recent.remote==remote and now-recent.time<6 then context.hint=recent.point end
        recent=nil
        if not selectPins(context) then blocked(context,"Too few fixed navigation pins") end
    end
    local ok,problem=pcall(update,context,now)
    if not ok then
        blocked(context,"Navigation stopped · See Lua error")
        if geterrorhandler then geterrorhandler()(problem) else error(problem) end
    end
end

function indicator.Fix()
    local s=context
    local p=s and s.fix
    if not p or GetTime()-p.when>.65 or s.doubt>8 then return end
    p.heading,p.confidence=s.heading or p[4],clamp(1-s.doubt/10,.2,1)
    return p[1]+s.out[1]+(p.groundX or 0),p[2]+s.out[2]+(p.groundY or 0),
        p[3]+s.out[3]+(p.groundZ or 0),p
end
function indicator.Status()
    if not context and indicator.Available() then return "Tracker inactive · Open the dungeon map with /dmpt" end
    if context and context.fix and not indicator.Fix() then return "Reacquiring navigation position" end
    return note or "Waiting for navigation pins"
end
function indicator.Probe(instance)
    if not indicator.Available() then return "Navigation estimator off or unavailable" end
    if not context then
        if lastReport and lastReport.id==instance and GetTime()-lastReport.time<120 then
            return ("Last map session · %d requests · %d samples · %s"):format(lastReport.requests,lastReport.samples,lastReport.status)
        end
        return "Run /da probe while the dungeon map is open"
    end
    local frame=read(C_Navigation.GetFrame)
    local x,y
    if frame and (not frame.IsAnchoringRestricted or read(frame.IsAnchoringRestricted,frame)==false) then
        x,y=read(frame.GetCenter,frame)
    end
    local kind,id=target()
    local s=context
    local a,b,c,p=indicator.Fix()
    local label=frame and (read(frame.GetName,frame) or "unnamed") or "missing"
    if s.shared then label=label.." (shared)" end
    local flag=read(C_Navigation.HasValidScreenPosition)
    local edge=read(C_Navigation.WasClampedToScreen)
    return ("Indicator %s · shown %s · valid %s · clamped %s · center %s,%s · pin %s/%s · %d requests · %d samples · %s")
        :format(label,tostring(frame and read(frame.IsShown,frame)),tostring(flag),tostring(edge),tostring(x),tostring(y),
            tostring(kind),tostring(id),s.requests,#s.samples,
            p and ("XYZ %.1f %.1f %.1f, %.0f%% confidence, %.2f px RMS, %.2fs old"):format(a,b,c,p.confidence*100,p.rms,GetTime()-p.when) or "no reliable fix")
end
