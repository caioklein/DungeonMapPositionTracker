local _, atlas = ...
local pose = {}
atlas.IndicatorPose = pose

local sin, cos, tan, atan, sqrt = math.sin, math.cos, math.tan, math.atan, math.sqrt
local bearing = math.atan2 or function(y, x) return math.atan(y, x) end
local abs, max, min, pi, rad = math.abs, math.max, math.min, math.pi, math.rad
local function clamp(t, a, b) return min(b, max(a, t)) end

-- Screen distances are in the indicator's coordinate system, origin at center.
function pose.Lens(width, height, fov, inset)
    local half = rad(fov * .3)
    local spread = half * width / height
    local rear = rad(160) - spread
    return { w=width/2, h=height/2, f=height/2/tan(half), edge=inset,
        front=min(spread-rad(10), rear-rad(5)), rear=rear,
        bottomScale=(width/2-inset)/(pi-rear+rad(5)) }
end

-- Resolve a vector in the horizontal camera basis, then tilt and dolly.
-- The unknowns are feet XYZ, yaw, pitch and optionally two angular rates.
local function project(l, r, horizontal, right, rise, pitch)
    local c,s = cos(pitch),sin(pitch)
    local depth = c*horizontal - s*rise + r.zoom
    local up = s*horizontal + c*rise
    local a = bearing(right,depth)
    local angle, side = abs(a), a < 0 and -1 or 1
    local limit, high = l.w-l.edge, l.h-l.edge
    local rearX = side*(pi-angle)*l.bottomScale
    if angle >= l.rear then return rearX,-high end
    local scale = l.f / max(.00001,abs(depth))
    local x,y = right*scale,up*scale
    if abs(y) > high then
        x = x*l.h/(abs(y)+l.edge)
        y = y < 0 and -high or high
    end
    x = clamp(x,-limit,limit)
    if angle > l.front then
        local arc = angle-l.front
        local lateral = (horizontal+r.zoom*c)*cos(arc)+abs(right)*sin(arc)
        local elevated = rise-r.zoom*s
        local horizon = l.f*(lateral*s+elevated*c)/max(.00001,abs(lateral*c-elevated*s))
        local border = clamp(horizon,-high,high-2*l.edge)
        local slide = min(1,arc/rad(20))
        x = x+(side*limit-x)*slide
        y = y+((border+high)*(l.rear-angle)/(l.rear-l.front)-high-y)*slide
    end
    local blend = 1-(l.rear-angle)/rad(5)
    if blend > 0 then
        x,y = x+(rearX-x)*blend, y-(high+y)*blend*blend
    end
    return x,y
end

local function residual(l,r,p,jx,jy,kind)
    local t = r.dt
    local yaw,pitch = p[4]+t*(p[6] or 0), p[5]+t*(p[7] or 0)
    local c,s = cos(yaw),sin(yaw)
    local u,v,dz = r.node[3]-p[1]-r.ox,r.node[4]-p[2]-r.oy,r.node[5]-p[3]-2
    local along,right = u*c+v*s,u*s-v*c
    -- Motion measured before we had a heading is already camera-relative.
    -- Only the landmark vector rotates when differentiating by yaw.
    local h,b = along-(r.rx or 0),right+(r.ry or 0)
    local x,y = project(l,r,h,b,dz,pitch)
    local ex,ey = x-r.x,y-r.y
    -- One independent reading at a clamped edge. Penalize crossing to
    -- the wrong edge during initialization without fitting a fixed axis.
    if r.kind == "side" and abs(ex)<1 then ex=0 end
    if (r.kind=="top" or r.kind=="low") and abs(ey)<1 then ey=0 end
    if jx then
        local cp,sp=cos(pitch),sin(pitch)
        local depth=h*cp-dz*sp+r.zoom
        local up=h*sp+dz*cp
        local dx,dy,dz1,dt,ax,ay,az,at
        if r.kind=="free" and depth>0 and abs(bearing(b,depth))<l.front
                and abs(up*l.f/depth)<l.h-l.edge and abs(b*l.f/depth)<l.w-l.edge then
            local k=l.f/depth
            dx,dy,dz1,dt = -k*b*cp/depth,k,k*b*sp/depth,k*b*up/depth
            ax,ay,az,at = k*(sp-up*cp/depth),0,k*(cp+up*sp/depth),k*(depth-r.zoom+up*up/depth)
        else
            -- Differentiate the piecewise edge warp locally in camera space.
            local x1,y1=project(l,r,h+.01,b,dz,pitch)
            local x2,y2=project(l,r,h,b+.01,dz,pitch)
            local x3,y3=project(l,r,h,b,dz+.01,pitch)
            local x4,y4=project(l,r,h,b,dz,pitch+.000001)
            dx,dy,dz1,dt=(x1-x)*100,(x2-x)*100,(x3-x)*100,(x4-x)*1e6
            ax,ay,az,at=(y1-y)*100,(y2-y)*100,(y3-y)*100,(y4-y)*1e6
        end
        jx[1],jx[2],jx[3],jx[4],jx[5]=-c*dx-s*dy,c*dy-s*dx,-dz1,along*dy-right*dx,dt
        jy[1],jy[2],jy[3],jy[4],jy[5]=-c*ax-s*ay,c*ay-s*ax,-az,along*ay-right*ax,at
        if kind==7 then
            jx[6],jx[7],jy[6],jy[7]=t*jx[4],t*dt,t*jy[4],t*at
        end
    end
    return ex,ey
end

-- Pivoted elimination. The extra three columns give the spatial covariance
-- of the fit after marginalizing camera angles and angular velocity.
local function eliminate(m,n,last)
    for k=1,n do
        local pivot=k
        for i=k+1,n do if abs(m[i][k])>abs(m[pivot][k]) then pivot=i end end
        m[k],m[pivot]=m[pivot],m[k]
        local row=m[k]
        local d=row[k]
        if abs(d)<1e-10 then return end
        for j=k,last do row[j]=row[j]/d end
        for i=1,n do
            if i~=k then
                local other=m[i]
                local f=other[k]
                for j=k,last do other[j]=other[j]-row[j]*f end
            end
        end
    end
    return true
end

local function normal(l,rows,p,n,cut,final,prior)
    local m,dx,dy={},{},{}
    for i=1,n do
        m[i]={}
        for j=1,n+4 do m[i][j]=0 end
        if i<=3 then m[i][n+1+i]=1 end
    end
    local count,cost,axes,latest,seen=0,0,0,-math.huge,{}
    for _,r in ipairs(rows) do
        local a,b=residual(l,r,p,dx,dy,n)
        local q=a*a+b*b
        local weight=1/(1+q/(cut*cut))
        if final then weight=q<=cut*cut and 1 or 0 end
        if weight>0 then
            if not seen[r.node] then seen[r.node]=true count=count+1 end
            latest=max(latest,r.dt)
            cost=cost+q*weight
            axes=axes+(r.kind=="free" and 2 or 1)
            for i=1,n do
                local line=m[i]
                local xx,yy=dx[i]*weight,dy[i]*weight
                for j=i,n do line[j]=line[j]+xx*dx[j]+yy*dy[j] end
                line[n+1]=line[n+1]-xx*a-yy*b
            end
        end
    end
    for i=1,n do
        for j=1,i-1 do m[i][j]=m[j][i] end
        if not final and i>5 then
            m[i][i]=m[i][i]+.02
            m[i][n+1]=m[i][n+1]-.02*p[i]
        elseif not final and prior and i<=3 then
            local w=(i==3 and .0625 or .25)*.01
            m[i][i]=m[i][i]+w
            m[i][n+1]=m[i][n+1]+w*(prior[i]-p[i])
        end
    end
    return m,count,cost,axes,latest
end

local function loss(l,rows,p,cut)
    local cost=0
    for _,r in ipairs(rows) do
        local x,y=residual(l,r,p)
        cost=cost+math.log(1+(x*x+y*y)/(cut*cut))
    end
    return cost
end

local function inside(box,p)
    return p[1]>=box[1] and p[1]<=box[3] and p[2]>=box[2] and p[2]<=box[4]
        and p[3]>=box[5] and p[3]<=box[6] and abs(p[5])<rad(85)
end

local function refine(job,seed,n,prior)
    local l,rows=job.lens,job.rows
    local p={unpack(seed,1,5)}
    if n==7 then p[6],p[7]=seed[6] or 0,seed[7] or 0 end
    local damping=.0001
    for _,cut in ipairs(prior and {20,5} or {300,80,20,5}) do
        for _=1,5 do
            local m=normal(l,rows,p,n,cut,false,prior)
            for i=1,n do m[i][i]=m[i][i]*(1+damping)+1e-10 end
            if not eliminate(m,n,n+1) then return end
            local trial,step={},0
            for i=1,n do
                local delta=m[i][n+1]
                step=step+abs(delta)
                trial[i]=p[i]+delta
            end
            if step<.0001 then break end
            if loss(l,rows,trial,cut)<loss(l,rows,p,cut) then
                p,damping=trial,max(1e-8,damping*.2)
            else
                damping=damping*10
            end
        end
    end
    if not inside(job.box,p) then return end
    local m,count,cost,axes,latest=normal(l,rows,p,n,5,true)
    if count<max(6,#rows*.7) or axes<n+2 or latest<-.22 or not eliminate(m,n,n+4) then return end
    local rms=sqrt(cost/axes)
    local sigma=max(.08,sqrt(cost/(axes-n)))
    local err=sigma*sqrt(max(0,m[1][n+2]+m[2][n+3]))
    local vertical=sigma*sqrt(max(0,m[3][n+4]))
    if not (rms<=1.5 and err<=4 and vertical<60) then return end
    p.error,p.zError,p.count,p.rms,p.when=err,vertical,count,rms,job.time+latest
    return p
end

-- Seed the yaw by undoing each usable observation at a trial pitch.
-- Circular averaging handles the wrap at the bottom center of the screen.
local function rank(job,x,y,z,pitch)
    local l=job.lens
    local cp,sp=cos(pitch),sin(pitch)
    local u,v,k=0,0,0
    for _,r in ipairs(job.rows) do
        local dx,dy=r.node[3]-x,r.node[4]-y
        local angle
        -- The indicator starts bending toward the edge before it is
        -- clamped. Its raw x is no longer a perspective bearing there.
        if r.kind=="free" and abs(r.x)<l.f*tan(l.front) then
            angle=bearing(r.x,l.f*cp+r.y*sp)
        elseif r.kind=="top" then
            angle=atan(r.x/l.h*sp)
        elseif r.kind=="low" then
            local theta=pi-abs(r.x)/l.bottomScale
            angle=bearing(sin(theta)*cp,cos(theta))*(r.x<0 and -1 or 1)
        end
        if angle then
            local candidate=bearing(dy,dx)+angle
            u,v,k=u+cos(candidate),v+sin(candidate),k+1
        end
    end
    if k<2 then return end
    local p={x,y,z,bearing(v,u),pitch}
    local score=loss(l,job.rows,p,80)
    local list=job.seeds
    if #list==6 and score>=list[6].score then return end
    p.score=score
    local index=#list+1
    while index>1 and list[index-1].score>score do
        list[index]=list[index-1]
        index=index-1
    end
    list[index],list[7]=p,nil
end

-- Resume the 150-yard search grid on the next frame once the slice is spent.
-- Each refinement starts from one of the six best coarse camera poses.
function pose.Start(lens,rows,box,time,prior,hint)
    return {lens=lens, rows=rows, box=box, time=time, prior=prior, hint=hint, seeds={}, at=0,
        nx=math.ceil((box[3]-box[1])/150), ny=math.ceil((box[4]-box[2])/150)}
end

-- On a quick turn the whole sampling window can disagree with the new
-- heading. Adjust the orientation only, never the position or freshness.
local function roughTurn(job)
    local p=job.prior
    local sum,info=0,0
    local dx,dy={},{}
    for _,r in ipairs(job.rows) do
        if r.dt>-.18 then
            local x,y=residual(job.lens,r,p,dx,dy,5)
            if x*x+y*y<150^2 then
                sum=sum+x*dx[4]+y*dy[4]
                info=info+dx[4]^2+dy[4]^2
            end
        end
    end
    if info>1000 then job.turn=clamp(-sum/info,-.16,.16) end
end

local function follow(job)
    local prior=job.prior
    local at=job.at
    if at==2 then
        local tail={}
        for _,r in ipairs(job.rows) do if r.dt>=-.32 then tail[#tail+1]=r end end
        if #tail<6 or #tail==#job.rows then roughTurn(job) return true end
        job.rows=tail
    end
    local p=refine(job,prior,at%2==0 and 5 or 7,prior)
    if at%2==0 then
        if p and p.rms<.35 then return true,p end
        job.simple=p
    else
        if p and (not job.simple or p.rms<job.simple.rms*.75) then return true,p end
        if job.simple then return true,job.simple end
        if at==3 then roughTurn(job) return true end
    end
end

function pose.Step(job)
    local b,nx,ny=job.box,job.nx,job.ny
    if job.hint and not job.prior then
        local trial=refine(job,job.hint,5)
        job.hint=nil
        if trial then return true,trial end
        return false
    end
    local start=debugprofilestop and debugprofilestop()
    repeat
        local at=job.at
        if job.prior then
            local done,p=follow(job)
            if done then return true,p end
        elseif at>=nx*ny*9 then
            local seed=job.seeds[at-nx*ny*9+1]
            if not seed then return true end
            local found=refine(job,seed,5)
            if found then return true,found end
        else
            local x=b[1]+(math.floor(at/(ny*9))+.5)*(b[3]-b[1])/nx
            local y=b[2]+(math.floor(at/9)%ny+.5)*(b[4]-b[2])/ny
            rank(job,x,y,clamp(b[7] or 0,b[5],b[6]),rad(at%9*10-10))
        end
        job.at=at+1
    until start and debugprofilestop()-start>=3.5
    return false
end
