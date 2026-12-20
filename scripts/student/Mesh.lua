-- Static scenery is batched by moving part, with a flat colour per face.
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

function Mesh:finish()
    self.geom:Commit()
    self.geom:SetMaterial(material("NoTextureUnlitVCol"))
end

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

function Mesh:oval(x,y,z,rx,ry,rz,col,n)
    n=n or 10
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
    local function p(a,b)
        return Vector3(x+(r+t*cos(b))*sin(a),y+(r+t*cos(b))*cos(a),z+t*sin(b))
    end
    for i=1,segments do
        local a,b=(i-1)*2*pi/segments,i*2*pi/segments
        for j=1,10 do
            local c,d=(j-1)*pi/5,j*pi/5
            self:quad(p(a,c),p(a,d),p(b,d),p(b,c),col,.85+.26*cos(a+.5)*cos(c)-.1*sin(c))
        end
    end
end

function Mesh.panel(parent,x,y,z,w,h,texture,mirror,mask)
    local n=Mesh.node(parent,"Panel",x,y,z)
    local g=Mesh.batch(n,mask).geom
    local function vertex(u,v)
        g:DefineVertex(Vector3((u-.5)*w,(.5-v)*h,0))
        g:DefineTexCoord(Vector2(mirror and 1-u or u,v))
    end
    vertex(0,0)
    vertex(1,0)
    vertex(1,1)
    vertex(1,1)
    vertex(0,1)
    vertex(0,0)
    g:Commit()
    local mat=material(mirror and "DiffUnlit" or "DiffUnlitAlpha",texture)
    g:SetMaterial(mat)
    return n,mat
end

return Mesh
