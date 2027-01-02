local V={} ; V.__index=function(s,k) if k=="Position" then return s end if k=="Magnitude" then return math.sqrt(s.X*s.X+s.Y*s.Y+s.Z*s.Z) elseif k=="Unit" then local m=s.Magnitude return V.new(s.X/m,s.Y/m,s.Z/m) end return V[k] end
function V.new(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0,_v=true},V) end
V.__add=function(a,b) return V.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end V.__sub=function(a,b) return V.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end V.__unm=function(a) return V.new(-a.X,-a.Y,-a.Z) end
V.__mul=function(a,b) if type(a)=="number" then a,b=b,a end if type(b)=="number" then return V.new(a.X*b,a.Y*b,a.Z*b) end return V.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end V.__div=function(a,b) return V.new(a.X/b,a.Y/b,a.Z/b) end
function V:Cross(b) return V.new(self.Y*b.Z-self.Z*b.Y,self.Z*b.X-self.X*b.Z,self.X*b.Y-self.Y*b.X) end
function V:Lerp(b,t) return self+(b-self)*t end
V.one=V.new(1,1,1) V.zero=V.new()
Vector3=V
local C={} ; C.__index=function(s,k) return C[k] end
local function mk(p,r) return setmetatable({Position=p,r=r,X=p.X,Y=p.Y,Z=p.Z},C) end
local I={1,0,0,0,1,0,0,0,1}
local function mm(a,b) local o={} for i=0,2 do for j=1,3 do o[i*3+j]=a[i*3+1]*b[j]+a[i*3+2]*b[3+j]+a[i*3+3]*b[6+j] end end return o end
local function mv(a,v) return V.new(a[1]*v.X+a[2]*v.Y+a[3]*v.Z,a[4]*v.X+a[5]*v.Y+a[6]*v.Z,a[7]*v.X+a[8]*v.Y+a[9]*v.Z) end
function C.new(x,y,z) if type(x)=="table" then return mk(x,I) end return mk(V.new(x,y,z),I) end
function C.Angles(x,y,z) local c,s=math.cos,math.sin local X={1,0,0,0,c(x),-s(x),0,s(x),c(x)} local Y={c(y),0,s(y),0,1,0,-s(y),0,c(y)} local Z={c(z),-s(z),0,s(z),c(z),0,0,0,1} return mk(V.new(),mm(X,mm(Y,Z))) end
function C.fromMatrix(p,a,b,c) return mk(p,{a.X,b.X,c.X,a.Y,b.Y,c.Y,a.Z,b.Z,c.Z}) end
C.__mul=function(a,b) if b.r then return mk(mv(a.r,b.Position)+a.Position,mm(a.r,b.r)) end return mv(a.r,b)+a.Position end
C.__add=function(a,v) return mk(a.Position+v,a.r) end C.__sub=function(a,v) return mk(a.Position-v,a.r) end
function C:ToObjectSpace(b) local r=self.r local t={r[1],r[4],r[7],r[2],r[5],r[8],r[3],r[6],r[9]} return mk(mv(t,b.Position-self.Position),mm(t,b.r)) end
CFrame=C
Color3={new=function(...) return {...} end,fromRGB=function(...) return {...} end}
local function E(n) return setmetatable({},{__index=function(_,k) return n.."."..k end}) end
Enum=setmetatable({},{__index=function(_,k) return E(k) end})
local IM={} local count=0
local function inst(cls) return setmetatable({_c=cls,_k={},_a={},_p={Name=cls}},IM) end
local M={}
function M.GetChildren(s) return table.clone(s._k) end
function M.GetDescendants(s) local o={} local function w(x) for _,c in x._k do table.insert(o,c) w(c) end end w(s) return o end
function M.FindFirstChild(s,n) for _,c in s._k do if c._p.Name==n then return c end end end
function M.FindFirstChildOfClass(s,n) for _,c in s._k do if c._c==n then return c end end end
function M.IsA(s,n) return s._c==n or n=="BasePart" and (s._c=="Part" or s._c=="MeshPart") or n=="LuaSourceContainer" and s._c:find("Script")~=nil or n=="BaseScript" and (s._c=="Script" or s._c=="LocalScript") end
function M.SetAttribute(s,k,v) s._a[k]=v end function M.GetAttribute(s,k) return s._a[k] end
function M.Clone(s) local o=inst(s._c) for k,v in s._p do if k~="Parent" then o._p[k]=v end end for k,v in s._a do o._a[k]=v end for _,c in s._k do local d=c:Clone() d.Parent=o end return o end
IM.__index=function(s,k) if k=="Position" and s._p.CFrame then return s._p.CFrame.Position end if M[k] then return M[k] end if k=="ClassName" then return s._c end if s._p[k]~=nil then return s._p[k] end return s:FindFirstChild(k) end
IM.__newindex=function(s,k,v) if k=="Parent" then local p=s._p.Parent if p then table.remove(p._k,table.find(p._k,s)) end if v then table.insert(v._k,s) end end s._p[k]=v end
Instance={new=function(c) return inst(c) end}
game=inst("DataModel") workspace=inst("Workspace") workspace.Name="Workspace" workspace.FallenPartsDestroyHeight=-500
local S={} function M.GetService(_,n) if n=="Workspace" then return workspace end if not S[n] then S[n]=inst(n) S[n].Name=n end return S[n] end
local ter=inst("Terrain") ter.Name="Terrain" ter.Parent=workspace local fills=0 function M.FillBlock() fills+=1 end
os.date=nil
GX={}
