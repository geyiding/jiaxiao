-- Batch by moving part. Cabin curves use interpolated vertex lighting.
local Mesh = {}
Mesh.__index = Mesh
local sin,cos,pi = math.sin,math.cos,math.pi
local function rgb(hex,k)
    k=(k or 1)/255
    return Color(math.floor(hex/65536)*k,math.floor(hex/256)%256*k,hex%256*k,1)
end
Mesh.rgb=rgb

local function material(tech,texture)
    local mat=Material()
    mat:SetTechnique(0,cache:GetResource("Technique","Techniques/"..tech..".xml"))
    mat:SetCullMode(CULL_NONE)
    if texture then mat:SetTexture(TU_DIFFUSE,texture) end
    return mat
end

function Mesh.node(parent,name,x,y,z)
    local n=parent:CreateChild(name)
    n.position=Vector3(x or 0,y or 0,z or 0)
    return n
end

function Mesh.batch(parent,mask)
    local geom=parent:CreateComponent("CustomGeometry")
    geom:SetNumGeometries(1)
    geom:BeginGeometry(0,TRIANGLE_LIST)
    geom.viewMask=mask or 7
    return setmetatable({geom=geom},Mesh)
end

function Mesh:finishWith(mat)
    self.geom:Commit()
    self.geom:SetMaterial(mat)
end

function Mesh:finish()
    self:finishWith(material("NoTextureUnlitVCol"))
end
Mesh.material=material

local function point(g,p,c)
    g:DefineVertex(p)
    g:DefineColor(c)
end
function Mesh:quad(a,b,c,d,hex,k)
    local g,col=self.geom,rgb(hex,k)
    point(g,a,col)
    point(g,b,col)
    point(g,c,col)
    point(g,a,col)
    point(g,c,col)
    point(g,d,col)
end

function Mesh:box(x,y,z,w,h,d,col,roll,pitch)
    local cr,sr,cp,sp=cos(roll or 0),sin(roll or 0),cos(pitch or 0),sin(pitch or 0)
    local function p(i,j,k)
        local u,v,t=i*w*.5,j*h*.5,k*d*.5
        local a,b=u*cr-v*sr,u*sr+v*cr
        return Vector3(x+a,y+b*cp-t*sp,z+t*cp+b*sp)
    end
    local a,b,c,d1=p(-1,-1,-1),p(-1,1,-1),p(1,1,-1),p(1,-1,-1)
    local e,f,g,h1=p(-1,-1,1),p(-1,1,1),p(1,1,1),p(1,-1,1)
    self:quad(a,b,c,d1,col,.89)
    self:quad(e,f,g,h1,col,.83)
    self:quad(b,f,g,c,col,1.06)
    self:quad(a,e,h1,d1,col,.55)
    self:quad(a,b,f,e,col,.98)
    self:quad(d1,c,g,h1,col,.71)
end

function Mesh:cone(x,y,z,bottom,top,h,col,count)
    count=count or 10
    local function p(a,r,dy) return Vector3(x+r*cos(a),y+dy,z+r*sin(a)) end
    for j=1,count do
        local a,b=(j-1)*pi*2/count,j*pi*2/count
        self:quad(p(a,bottom,0),p(b,bottom,0),p(b,top,h),p(a,top,h),col,.84-.16*cos(a+.5))
        self:quad(p(a,top,h),p(b,top,h),p(0,0,h),p(0,0,h),col,1.04)
    end
end

function Mesh:surface(rows,cols,sample)
    local prev={}
    for i=0,rows do
        local row={}
        for j=0,cols do
            local p,c=sample(i/rows,j/cols)
            row[j]={p,c}
            if i>0 and j>0 then
                local a,b,d=prev[j-1],prev[j],row[j-1]
                local g=self.geom
                point(g,a[1],a[2])
                point(g,b[1],b[2])
                point(g,p,c)
                point(g,p,c)
                point(g,d[1],d[2])
                point(g,a[1],a[2])
            end
        end
        prev=row
    end
end

-- A rounded fascia with a rolled lip, facing local -Z.
function Mesh:fascia(x,y,z,w,h,d,r,col)
    r=math.min(w*.49,h*.49,r)
    local function corner(j,radius,depth)
        local q=math.floor(j/6)%4
        local a=(q+j%6/5)*pi/2
        return Vector3(x+((q==0 or q==3) and 1 or -1)*(w/2-r)+radius*cos(a),
            y+(q<=1 and 1 or -1)*(h/2-r)+radius*sin(a),z+depth)
    end
    local bevel=math.min(r*.45,d*.35)
    local center=Vector3(x,y,z)
    for j=0,23 do
        local a,b=corner(j,r-bevel,0),corner(j+1,r-bevel,0)
        local c,e=corner(j,r,bevel),corner(j+1,r,bevel)
        local k=(a.y-y)/h
        self:quad(center,a,b,center,col,.94)
        self:quad(a,b,e,c,col,1.08+k*.72)
        self:quad(c,e,corner(j+1,r,d),corner(j,r,d),col,.75+k*.65)
    end
end

function Mesh:oval(x,y,z,rx,ry,rz,col,n)
    n=n or 10
    if self.smooth then
        self:surface(math.max(7,math.floor(n*.54)),n,function(v,u)
            local a,b=2*pi*u,pi*(v-.5)
            local dx,dy,dz=cos(a)*cos(b),sin(b),sin(a)*cos(b)
            local l=.79+.24*dy-.12*dx-.065*dz
            return Vector3(x+rx*dx,y+ry*dy,z+rz*dz),rgb(col,l)
        end)
        return
    end
    local function p(a,b)
        return Vector3(x+rx*cos(a)*cos(b),y+ry*sin(b),z+rz*sin(a)*cos(b))
    end
    for i=1,5 do
        local u,v=(i-1)*pi/5-pi/2,i*pi/5-pi/2
        for j=1,n do
            local a,b=j*pi*2/n,(j+1)*pi*2/n
            self:quad(p(a,u),p(b,u),p(b,v),p(a,v),col,.83+.2*sin(v)-.13*cos(a)*cos(u))
        end
    end
end

function Mesh:ring(x,y,z,r,t,col,segments)
    self:surface(segments,14,function(u,v)
        local a,b=u*2*pi,v*2*pi
        local l=cos(a+.5)*cos(b)*.8-.6*sin(b)
        return Vector3(x+(r+t*cos(b))*sin(a),y+(r+t*cos(b))*cos(a),z+t*sin(b)),
            rgb(col,.77+.32*l+.3*math.max(0,l)^14)
    end)
end

function Mesh.panel(parent,x,y,z,w,h,texture,mirror,mask,repeatUV)
    local n=Mesh.node(parent,"Panel",x,y,z)
    local g=Mesh.batch(n,mask).geom
    local function vertex(u,v)
        g:DefineVertex(Vector3((u-.5)*w,(.5-v)*h,0))
        g:DefineTexCoord(Vector2((mirror and 1-u or u)*(repeatUV or 1),v*(repeatUV or 1)))
    end
    vertex(0,0)
    vertex(1,0)
    vertex(1,1)
    vertex(1,1)
    vertex(0,1)
    vertex(0,0)
    g:Commit()
    local mat=material((mirror or repeatUV) and "DiffUnlit" or "DiffUnlitAlpha",texture)
    g:SetMaterial(mat)
    return n,mat
end

return Mesh
