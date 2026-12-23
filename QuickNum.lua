--!strict
--!optimize 2
--!native
-- QuickNum by @Valkzius | QNum 2.0.0-rc.1
export type Value = number | buffer
local Q = {}
local inf,nan,L = math.huge,0/0,math.log10(2)
local ln2 = math.log(2)
local function read(x:Value):(number,number)
	if type(x)=="number" then return math.frexp(x) end
	if buffer.len(x)~=16 then error("Expected a 16-byte QNum",3) end
	return buffer.readf64(x,0),buffer.readf64(x,8)
end
local function put(b:buffer,m:number,e:number):buffer
	if m==0 or math.abs(m)>=inf or m~=m then e=0
	elseif e==inf then m,e=math.sign(m)*inf,0
	elseif e==-inf then m,e=0,0
	elseif e~=e then m,e=nan,0 end
	buffer.writef64(b,0,if m==0 then 0 else m)
	buffer.writef64(b,8,e)
	return b
end
local function make(m:number,e:number):buffer
	return put(buffer.create(16),m,e)
end
local function norm(m:number,e:number):(number,number)
	if m==0 then return 0,0 end
	local a,b = math.frexp(m)
	return a,e+b
end
local function native(m:number,e:number):number
	if m==0 then return 0 end
	if e>1024 then return math.sign(m)*inf end
	if e< -1074 then return 0 end
	return math.ldexp(m,e)
end
function Q.fromNumber(x:number):buffer
	local b = buffer.create(16)
	local m,e = math.frexp(x)
	buffer.writef64(b,0,if m==0 then 0 else m)
	buffer.writef64(b,8,e)
	return b
end
function Q.toNumber(x:Value):number
	if type(x)=="number" then return x end
	if buffer.len(x)~=16 then error("Invalid QNum length") end
	local m,e = buffer.readf64(x,0),buffer.readf64(x,8)
	if e>1024 or e< -1074 then return native(m,e) end
	return math.ldexp(m,e)
end
function Q.show(x:Value):(number,number) return read(x) end
function Q.clone(x:Value):buffer return make(read(x)) end
function Q.new(a:number,b:number):buffer
	if a==0 then return make(0,0) end
	if b%1==0 then return make(norm(a,b)) end
	if math.abs(b)==inf then return make(a,b) end
	local m,e = math.frexp(a)
	local k = math.floor(b)
	return make(norm(m*2^(b-k),k+e))
end
function Q.normalize(x:Value):buffer return Q.new(read(x)) end
function Q.isValid(x:unknown):boolean
	if type(x)=="number" then return true end
	if typeof(x)~="buffer" or buffer.len(x)~=16 then return false end
	local m,e = read(x)
	if m==0 or m~=m or math.abs(m)==inf then return e==0 end
	return math.abs(m)>=0.5 and math.abs(m)<1 and e%1==0
end
function Q.fromBuffer(x:buffer):buffer
	if not Q.isValid(x) then error("Invalid QNum") end
	return Q.clone(x)
end
local function cmp(a:number,b:number,c:number,d:number):number
	if a~=a or c~=c then return nan end
	if b==d or a==0 or c==0 or (a<0)~=(c<0) or math.abs(a)==inf or math.abs(c)==inf then
		return if a==c then 0 elseif a<c then -1 else 1
	end
	return if (b<d)==(a>0) then -1 else 1
end
function Q.compare(x:Value,y:Value):number
	local a,b = read(x)
	return cmp(a,b,read(y))
end
function Q.compareAbs(x:Value,y:Value):number
	local a,b = read(x)
	local c,d = read(y)
	return cmp(math.abs(a),b,math.abs(c),d)
end
function Q.min(x:Value,y:Value):buffer return Q.clone(if Q.compare(x,y)<=0 then x else y) end
function Q.max(x:Value,y:Value):buffer return Q.clone(if Q.compare(x,y)>=0 then x else y) end
function Q.clamp(x:Value,l:Value,h:Value):buffer
	assert(Q.compare(l,h)<=0,"Invalid bounds")
	return Q.clone(if Q.compare(x,l)<0 then l elseif Q.compare(x,h)>0 then h else x)
end
function Q.sign(x:Value):number local m = read(x)
	return math.sign(m) end
function Q.isPositive(x:Value):boolean local m = read(x)
	return m>0 end
function Q.isNegative(x:Value):boolean local m = read(x)
	return m<0 end
function Q.isZero(x:Value):boolean local m = read(x)
	return m==0 end
function Q.isNaN(x:Value):boolean local m = read(x)
	return m~=m end
function Q.isInf(x:Value):boolean local m = read(x)
	return math.abs(m)==inf end
function Q.isFinite(x:Value):boolean local m = read(x)
	return math.abs(m)<inf end
function Q.isInteger(x:Value):boolean
	local m,e = read(x)
	return m==0 or e>=53 or (e>0 and native(m,e)%1==0)
end
local powers = table.create(54,0)
for i=1,54 do powers[i]=2^-i end
local function add(a:number,b:number,c:number,d:number):(number,number)
	if a==0 then return c,d end
	if c==0 then return a,b end
	if not (math.abs(a)<inf and math.abs(c)<inf) then return a+c,0 end
	local gap = b-d
	if gap==0 then return norm(a+c,b) end
	if gap>54 then return a,b end
	if gap< -54 then return c,d end
	if gap>0 then return norm(a+c*powers[gap],b) end
	return norm(a*powers[-gap]+c,d)
end
local function sub(a:number,b:number,c:number,d:number):(number,number) return add(a,b,-c,d) end
local function mul(a:number,b:number,c:number,d:number):(number,number)
	local m = a*c
	if math.abs(m)<0.5 then return m*2,if d==1 then b elseif b==1 then d else b+d-1 end
	return m,b+d
end
local function div(a:number,b:number,c:number,d:number):(number,number)
	local m = a/c
	if math.abs(m)>=1 then return m*0.5,if d==1 then b else b-d+1 end
	return m,b-d
end
local function floor(a:number,b:number):(number,number)
	if b>=53 or a==0 then return a,b end
	if b<1 and math.abs(a)<inf then return if a<0 then -0.5 else 0,if a<0 then 1 else 0 end
	return math.frexp(math.floor(native(a,b)))
end
local function intdiv(a:number,b:number,c:number,d:number):(number,number)
	if a==0 or c==0 or not (math.abs(a)<inf and math.abs(c)<inf) then return a/c,0 end
	return floor(div(a,b,c,d))
end
local function mod(a:number,b:number,c:number,d:number):(number,number)
	if c==0 or not (math.abs(a)<inf and math.abs(c)<inf) then return nan,0 end
	if a==0 then return 0,0 end
	if b<d then
		if (a<0)==(c<0) then return a,b end
		return add(a,b,c,d)
	end
	local gap = b-d
	if math.abs(c)==0.5 and gap>=52 then return 0,0 end
	if gap>65536 then error("Modulo exponent gap exceeds 65536") end
	local r,t = math.abs(a),math.abs(c)
	if r>=t then r-=t end
	for i=1,gap do
		r*=2
		if r>=t then r-=t end
		if r==0 then return 0,0 end
	end
	if r~=0 and (a<0)~=(c<0) then r=t-r end
	return norm(math.sign(c)*r,d)
end
local function lg(a:number,b:number):number
	if a<0 then return nan end
	if a<0.75 then return b-1+math.log(a*2,2) end
	return b+math.log(a,2)
end
local function binary(p:number):(number,number)
	if p==inf then return inf,0 elseif p==-inf then return 0,0 end
	local k = math.floor(p)
	return 2^(p-k-1),k+1
end
local function power(a:number,b:number,c:number,d:number,root:boolean):(number,number)
	if c==0 then
		if root then return nan,0 end
		return 0.5,1
	end
	if a~=a or c~=c then return nan,0 end
	if a==0 then return if c<0 then inf else 0,0 end
	local n = native(c,d)
	if not root and n==0.5 then
		if b%2==0 then return math.sqrt(a),b/2 end
		return math.sqrt(a*0.5),(b+1)/2
	end
	local sign = 1
	if a<0 then
		if d<1 or (d<=53 and n%1~=0) then return nan,0 end
		if d<=53 and n%2~=0 then sign=-1 elseif root then return nan,0 end
	end
	if n==1 then return a,b end
	if root and n==2 then
		if b%2==0 then return math.sqrt(a),b/2 end
		return math.sqrt(a*0.5),(b+1)/2
	end
	if n==-1 then return div(0.5,1,a,b) end
	if not root and n==2 then return mul(a,b,a,b) end
	if math.abs(a)==0.5 and b==1 then return sign*0.5,1 end
	if not root and math.abs(a)<inf and n%1==0 and math.abs(n)<=64 and math.abs(b)<2^46 then
		local j = math.abs(n)
		local m,e = 0.5,1
		while j>0 do
			if j%2==1 then m,e=mul(m,e,a,b) end
			j=math.floor(j/2)
			if j>0 then a,b=mul(a,b,a,b) end
		end
		if n<0 then return div(0.5,1,m,e) end
		return m,e
	end
	local p = lg(math.abs(a),b)
	local v = if root then p/n else p*n
	if (math.abs(n)==inf or n==0) and math.abs(c)<inf and math.abs(p)<inf then
		local u,w = math.frexp(p)
		if root then v=native(div(u,w,c,d)) else v=native(mul(u,w,c,d)) end
	end
	local m,e = binary(v)
	return sign*m,e
end
local function pow(a:number,b:number,c:number,d:number):(number,number) return power(a,b,c,d,false) end
local function root(a:number,b:number,c:number,d:number):(number,number) return power(a,b,c,d,true) end
local function log(a:number,b:number,c:number,d:number):(number,number)
	if c<=0 or (c==0.5 and d==1) then return nan,0 end
	return math.frexp(lg(a,b)/lg(c,d))
end
local function sqrt(a:number,b:number):(number,number)
	if b%2==0 then return math.sqrt(a),b/2 end
	return math.sqrt(a*0.5),(b+1)/2
end
local function recip(a:number,b:number):(number,number) return div(0.5,1,a,b) end
local function abs(a:number,b:number):(number,number) return math.abs(a),b end
local function neg(a:number,b:number):(number,number) return -a,b end
local function pow2(a:number,b:number):(number,number) return binary(native(a,b)) end
local function pow10(a:number,b:number):(number,number) return binary(native(a,b)/L) end
local function exp(a:number,b:number):(number,number) return binary(native(a,b)/ln2) end
local function log2(a:number,b:number):(number,number) return math.frexp(lg(a,b)) end
local function log10(a:number,b:number):(number,number) return math.frexp(lg(a,b)*L) end
local function ln(a:number,b:number):(number,number) return math.frexp(lg(a,b)*ln2) end

function Q.lt(x:Value,y:Value):boolean
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	if b==d or a==0 or c==0 or (a<0)~=(c<0) or not (math.abs(a)<inf and math.abs(c)<inf) then return a<c end
	return (b<d)==(a>0)
end
function Q.lte(x:Value,y:Value):boolean
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	if b==d or a==0 or c==0 or (a<0)~=(c<0) or not (math.abs(a)<inf and math.abs(c)<inf) then return a<=c end
	return (b<=d)==(a>0)
end
function Q.gt(x:Value,y:Value):boolean
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	if b==d or a==0 or c==0 or (a<0)~=(c<0) or not (math.abs(a)<inf and math.abs(c)<inf) then return a>c end
	return (b>d)==(a>0)
end
function Q.gte(x:Value,y:Value):boolean
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	if b==d or a==0 or c==0 or (a<0)~=(c<0) or not (math.abs(a)<inf and math.abs(c)<inf) then return a>=c end
	return (b>=d)==(a>0)
end
function Q.eq(x:Value,y:Value):boolean
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	return (a==c and (b==d or a==0))
end
function Q.neq(x:Value,y:Value):boolean
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	return not (a==c and (b==d or a==0))
end
function Q.add(x:Value,y:Value):buffer
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	local gap = b-d
	local m,e
	if a==0 then m,e=c,d
	elseif c==0 then m,e=a,b
	elseif not (math.abs(a)<inf and math.abs(c)<inf) then m,e=a+c,0
	elseif gap>54 then m,e=a,b
	elseif gap< -54 then m,e=c,d
	else
		if gap<0 then a,c,b=c,a,d end
		if gap~=0 then c*=powers[math.abs(gap)] end
		m,e=math.frexp(a+c)
		e=if m==0 then 0 else b+e
	end
	local out = buffer.create(16)
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.addeq(x:buffer,y:Value):buffer
	if buffer.len(x)~=16 then error("Invalid QNum length") end
	local a,b = buffer.readf64(x,0),buffer.readf64(x,8)
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	local gap = b-d
	local m,e
	if a==0 then m,e=c,d
	elseif c==0 then m,e=a,b
	elseif not (math.abs(a)<inf and math.abs(c)<inf) then m,e=a+c,0
	elseif gap>54 then m,e=a,b
	elseif gap< -54 then m,e=c,d
	else
		if gap<0 then a,c,b=c,a,d end
		if gap~=0 then c*=powers[math.abs(gap)] end
		m,e=math.frexp(a+c)
		e=if m==0 then 0 else b+e
	end
	local out = x
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.addTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,add(a,b,read(y)))
end
function Q.sub(x:Value,y:Value):buffer
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	c=-c
	local gap = b-d
	local m,e
	if a==0 then m,e=c,d
	elseif c==0 then m,e=a,b
	elseif not (math.abs(a)<inf and math.abs(c)<inf) then m,e=a+c,0
	elseif gap>54 then m,e=a,b
	elseif gap< -54 then m,e=c,d
	else
		if gap<0 then a,c,b=c,a,d end
		if gap~=0 then c*=powers[math.abs(gap)] end
		m,e=math.frexp(a+c)
		e=if m==0 then 0 else b+e
	end
	local out = buffer.create(16)
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.subeq(x:buffer,y:Value):buffer
	if buffer.len(x)~=16 then error("Invalid QNum length") end
	local a,b = buffer.readf64(x,0),buffer.readf64(x,8)
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	c=-c
	local gap = b-d
	local m,e
	if a==0 then m,e=c,d
	elseif c==0 then m,e=a,b
	elseif not (math.abs(a)<inf and math.abs(c)<inf) then m,e=a+c,0
	elseif gap>54 then m,e=a,b
	elseif gap< -54 then m,e=c,d
	else
		if gap<0 then a,c,b=c,a,d end
		if gap~=0 then c*=powers[math.abs(gap)] end
		m,e=math.frexp(a+c)
		e=if m==0 then 0 else b+e
	end
	local out = x
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.subTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,sub(a,b,read(y)))
end
function Q.mul(x:Value,y:Value):buffer
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	local m,e = a*c,b+d
	if math.abs(m)<0.5 then
		m*=2
		e=if d==1 then b elseif b==1 then d else e-1
	end
	local out = buffer.create(16)
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.muleq(x:buffer,y:Value):buffer
	if buffer.len(x)~=16 then error("Invalid QNum length") end
	local a,b = buffer.readf64(x,0),buffer.readf64(x,8)
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	local m,e = a*c,b+d
	if math.abs(m)<0.5 then
		m*=2
		e=if d==1 then b elseif b==1 then d else e-1
	end
	local out = x
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.mulTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,mul(a,b,read(y)))
end
function Q.div(x:Value,y:Value):buffer
	local a,b
	if type(x)=="number" then
		a,b=math.frexp(x)
	else
		if buffer.len(x)~=16 then error("Invalid QNum length") end
		a,b=buffer.readf64(x,0),buffer.readf64(x,8)
	end
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	local m,e = a/c,b-d
	if math.abs(m)>=1 then
		m*=0.5
		e=if d==1 then b else e+1
	end
	local out = buffer.create(16)
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.diveq(x:buffer,y:Value):buffer
	if buffer.len(x)~=16 then error("Invalid QNum length") end
	local a,b = buffer.readf64(x,0),buffer.readf64(x,8)
	local c,d
	if type(y)=="number" then
		c,d=math.frexp(y)
	else
		if buffer.len(y)~=16 then error("Invalid QNum length") end
		c,d=buffer.readf64(y,0),buffer.readf64(y,8)
	end
	local m,e = a/c,b-d
	if math.abs(m)>=1 then
		m*=0.5
		e=if d==1 then b else e+1
	end
	local out = x
	if m==0 or not (math.abs(m)<inf and math.abs(e)<inf) then return put(out,m,e) end
	buffer.writef64(out,0,m)
	buffer.writef64(out,8,e)
	return out
end
function Q.divTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,div(a,b,read(y)))
end
function Q.intdiv(x:Value,y:Value):buffer
	local a,b = read(x)
	return make(intdiv(a,b,read(y)))
end
function Q.intdiveq(x:buffer,y:Value):buffer
	local a,b = read(x)
	return put(x,intdiv(a,b,read(y)))
end
function Q.intdivTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,intdiv(a,b,read(y)))
end
function Q.mod(x:Value,y:Value):buffer
	local a,b = read(x)
	return make(mod(a,b,read(y)))
end
function Q.modeq(x:buffer,y:Value):buffer
	local a,b = read(x)
	return put(x,mod(a,b,read(y)))
end
function Q.modTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,mod(a,b,read(y)))
end
function Q.pow(x:Value,y:Value):buffer
	local a,b = read(x)
	return make(pow(a,b,read(y)))
end
function Q.poweq(x:buffer,y:Value):buffer
	local a,b = read(x)
	return put(x,pow(a,b,read(y)))
end
function Q.powTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,pow(a,b,read(y)))
end
function Q.root(x:Value,y:Value):buffer
	local a,b = read(x)
	return make(root(a,b,read(y)))
end
function Q.rooteq(x:buffer,y:Value):buffer
	local a,b = read(x)
	return put(x,root(a,b,read(y)))
end
function Q.rootTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,root(a,b,read(y)))
end
function Q.log(x:Value,y:Value):buffer
	local a,b = read(x)
	return make(log(a,b,read(y)))
end
function Q.logeq(x:buffer,y:Value):buffer
	local a,b = read(x)
	return put(x,log(a,b,read(y)))
end
function Q.logTo(out:buffer,x:Value,y:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	local a,b = read(x)
	return put(out,log(a,b,read(y)))
end
function Q.abs(x:Value):buffer
	return make(abs(read(x)))
end
function Q.abseq(x:buffer):buffer
	return put(x,abs(read(x)))
end
function Q.absTo(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,abs(read(x)))
end
function Q.neg(x:Value):buffer
	return make(neg(read(x)))
end
function Q.negeq(x:buffer):buffer
	return put(x,neg(read(x)))
end
function Q.negTo(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,neg(read(x)))
end
function Q.sqrt(x:Value):buffer
	return make(sqrt(read(x)))
end
function Q.sqrteq(x:buffer):buffer
	return put(x,sqrt(read(x)))
end
function Q.sqrtTo(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,sqrt(read(x)))
end
function Q.recip(x:Value):buffer
	return make(recip(read(x)))
end
function Q.recipeq(x:buffer):buffer
	return put(x,recip(read(x)))
end
function Q.recipTo(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,recip(read(x)))
end
function Q.pow2(x:Value):buffer
	return make(pow2(read(x)))
end
function Q.pow2eq(x:buffer):buffer
	return put(x,pow2(read(x)))
end
function Q.pow2To(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,pow2(read(x)))
end
function Q.pow10(x:Value):buffer
	return make(pow10(read(x)))
end
function Q.pow10eq(x:buffer):buffer
	return put(x,pow10(read(x)))
end
function Q.pow10To(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,pow10(read(x)))
end
function Q.exp(x:Value):buffer
	return make(exp(read(x)))
end
function Q.expeq(x:buffer):buffer
	return put(x,exp(read(x)))
end
function Q.expTo(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,exp(read(x)))
end
function Q.log2(x:Value):buffer
	return make(log2(read(x)))
end
function Q.log2eq(x:buffer):buffer
	return put(x,log2(read(x)))
end
function Q.log2To(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,log2(read(x)))
end
function Q.log10(x:Value):buffer
	return make(log10(read(x)))
end
function Q.log10eq(x:buffer):buffer
	return put(x,log10(read(x)))
end
function Q.log10To(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,log10(read(x)))
end
function Q.ln(x:Value):buffer
	return make(ln(read(x)))
end
function Q.lneq(x:buffer):buffer
	return put(x,ln(read(x)))
end
function Q.lnTo(out:buffer,x:Value):buffer
	if buffer.len(out)~=16 then error("Invalid output buffer") end
	return put(out,ln(read(x)))
end
function Q.floor(x:Value):buffer return make(floor(read(x))) end
function Q.ceil(x:Value):buffer
	local a,b = read(x)
	local m,e = floor(-a,b)
	return make(-m,e)
end
function Q.round(x:Value):buffer
	local a,b = read(x)
	if b>=53 then return make(a,b) end
	return Q.fromNumber(math.round(native(a,b)))
end
function Q.new10(a:number,b:number):buffer
	if a==0 then return make(0,0) end
	if b>=-307 and b<=308 then
		local v = a*10^b
		if math.abs(v)>=2^-1022 and math.abs(v)<inf then return Q.fromNumber(v) end
	end
	local m,e = math.frexp(a)
	return make(mul(m,e,binary(b/L)))
end
function Q.approxEq(x:Value,y:Value,tol:number?):boolean
	if Q.eq(x,y) then return true end
	if not Q.isFinite(x) or not Q.isFinite(y) then return false end
	local s = if Q.compareAbs(x,y)>0 then x else y
	return Q.compareAbs(Q.sub(x,y),Q.mul(s,tol or 1e-12))<=0
end
function Q.random(x:Value,y:Value):buffer
	local t = math.random()
	return Q.add(Q.mul(x,1-t),Q.mul(y,t))
end
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local codes:{[number]:number} = {}
for i=1,64 do codes[string.byte(alphabet,i)]=i-1 end
function Q.encode(x:buffer):string
	if not Q.isValid(x) then error("Invalid QNum") end
	if Q.isZero(x) then return "0" elseif Q.eq(x,1) then return "1" end
	local out = buffer.create(22)
	local acc,bits,j = 0,0,0
	for i=0,15 do
		acc=acc*256+buffer.readu8(x,i)
		bits+=8
		while bits>=6 do
			bits-=6
			local k = 2^bits
			buffer.writeu8(out,j,(string.byte(alphabet,1+math.floor(acc/k))))
			j+=1
			acc%=k
		end
	end
	buffer.writeu8(out,21,(string.byte(alphabet,1+acc*16)))
	return buffer.tostring(out)
end
function Q.decode(s:string):buffer
	if s=="0" or s=="1" then return Q.fromNumber(if s=="0" then 0 else 1) end
	if #s==24 and s:sub(23)=="==" then s=s:sub(1,22) end
	assert(#s==22,"Invalid encoded length")
	local out = buffer.create(16)
	local acc,bits,j = 0,0,0
	for i=1,22 do
		local v = codes[string.byte(s,i)]
		assert(v,"Invalid Base64")
		acc=acc*64+v
		bits+=6
		if bits>=8 then
			bits-=8
			local k = 2^bits
			buffer.writeu8(out,j,math.floor(acc/k))
			j+=1
			acc%=k
		end
	end
	assert(acc==0,"Invalid padding")
	if Q.isZero(out) then return make(0,0) end
	if not Q.isValid(out) then
		local m,e = read(out)
		assert(math.abs(m)<inf and math.abs(e)<inf,"Invalid payload")
		return Q.normalize(out)
	end
	return out
end
local scale = 2^42
function Q.lbencode(x:Value):number
	local m,e = read(x)
	if m==0 then return 0 end
	assert(m==m,"Invalid leaderboard NaN")
	local p = lg(math.abs(m),e)
	local k = math.round((1024+math.sign(p)*math.log(1+math.abs(p),2))*scale)
	return math.sign(m)*math.clamp(k,1,2^53-1)
end
function Q.lbdecode(k:number):buffer
	assert(math.abs(k)<=2^53,"Invalid leaderboard score")
	if k==0 then return make(0,0) end
	local v = math.abs(k)/scale-1024
	local m,e = binary(math.sign(v)*(2^math.abs(v)-1))
	return make(math.sign(k)*m,e)
end
local suffixes = {
	{
		{'k','M','B','T','Qd','Qt','Sx','Sp','Oc','No'},
		{'','U','D','T','Qt','Qn','Sx','Sp','Oc','No'},
		{'','Dc','Vt','Tg','Qg','Qg','sg','Sg','og','ng'},
		{'','Ce','Du','Tr','Qa','Qi','Se','Si','Ot','Ni'},
	},
	{
		{'k','m','b','t','q','Q','s','S','o','n','d'},
	},
	{
		{'z','a','b','c','d','e','f','g','h','i','j','k','l','m','n','o','p','q','r','s','t','u','v','w','x','y'},
	},
}
local function suffix(i:number):string
	if i<=10 then return suffixes[1][1][i] end
	local n = i-1
	return suffixes[1][2][n%10+1]..suffixes[1][3][n//10%10+1]..suffixes[1][4][n//100%10+1]
end
local function alpha(i:number):string
	local n,s = i+26,""
	while n>0 do
		n-=1
		s=string.char(97+n%26)..s
		n=math.floor(n/26)
	end
	return s
end
Q.SuffixTypes = {Scientific=0,Scientific3=1,Scientific36=2,Scientific306=3,Scientific3006=4,Engineer=5,Engineer3=6,Engineer36=7,Engineer306=8,Engineer3006=9,Alphabet=10,Standard=11,Compact=12,ShortScale=13,LongScale=14,Comma=15,Logarithmic=16,Raw=17,BinaryScientific=18,Auto=19,CommaSuffix=19}
Q.DefaultSuffixType = 3
local units = {k=3,K=3,M=6,B=9,T=12,Qd=15,Qt=18,Sx=21,Sp=24,Oc=27,No=30}
function Q.fromString(s:string):buffer
	assert(#s<=4096,"Input too long")
	s=s:match("^%s*(.-)%s*$") or ""
	if s=="inf" or s=="Infinity" or s=="+inf" then return make(inf,0) end
	if s=="-inf" or s=="-Infinity" then return make(-inf,0) end
	if s=="NaN" or s=="nan" then return make(nan,0) end
	local a,b = s:match("^([+-]?[%d%.]+)p([+-]?%d+)$")
	if a and b then return Q.new(assert(tonumber(a)),assert(tonumber(b))) end
	local body,suf = s:match("^([+-]?[%d%.]+)(%a+)$")
	local shift = 0
	if body and suf then
		shift=assert((units::{[string]:number})[suf],"Unknown suffix")
		s=body
	end
	local coeff,ex = s:match("^([+-]?[%d%.]+)[Ee]([+-]?%d+)$")
	if coeff and ex then
		shift+=assert(tonumber(ex))
		s=coeff
	end
	local sign,left,right = s:match("^([+-]?)(%d*)%.?(%d*)$")
	assert(left and right and #left+#right>0,"Invalid decimal")
	local digits = left..right
	local first = digits:find("[1-9]")
	if not first then return make(0,0) end
	local places = #left-first
	local exponent = shift+places
	local prefix = digits:sub(first,first+17)
	local lead = if sign=="-" then "-" else ""
	local text = lead..prefix:sub(1,1).."."..prefix:sub(2)
	if exponent>=-324 and exponent<=308 then
		local v = tonumber(text.."e"..tostring(exponent))
		if v and v~=0 and math.abs(v)<inf then return Q.fromNumber(v) end
	end
	return Q.new10(assert(tonumber(text)),exponent)
end
local function decimal(m:number,e:number):(number,number)
	local n = native(m,e)
	if math.abs(n)>=2^-1022 and math.abs(n)<inf then
		local k = math.floor(math.log10(math.abs(n)))
		if k>=-307 then
			local v = n/10^k
			if math.abs(v)>=1 and math.abs(v)<10 then return v,k end
		end
		local t = string.format("%.16e",n)
		local c,parsed = t:match("^(.-)e(.*)$")
		return assert(tonumber(c)),assert(tonumber(parsed))
	end
	local p = (e-1)*L
	local k = math.floor(p)
	local v = m*2*10^(p-k)
	if math.abs(v)>=10 then return v/10,k+1 end
	return v,k
end
local function special(m:number):string?
	if m==0 then return "0" elseif m~=m then return "NaN" elseif math.abs(m)==inf then return if m<0 then "-inf" else "inf" end
	return nil
end
function Q.scientific(x:Value):string
	local a,b = read(x)
	local s = special(a)
	if s then return s end
	local m,e = decimal(a,b)
	if math.abs(e)>=1e15 then return string.format("%.17gp%.0f",a,b) end
	return tostring(m).."e"..tostring(e)
end
local function group(s:string):string
	local left,right = s:match("^(%d+)(.*)$")
	assert(left and right)
	return (left:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))..right
end
export type Options = {decimals:number?,significant:number?,trim:boolean?,truncate:boolean?,threshold:number?,separator:string?,abbreviate:boolean?,suffixAt:number?}
local limits = {0,3,36,306,3006}
local function exponentText(k:number,compact:boolean):string
	local n = math.abs(k)
	if n<1000 then return tostring(k) end
	local sign = if k<0 then "-" else ""
	if not compact then return sign..group(string.format("%.0f",n)) end
	if n>=1e36 then return sign.."("..string.format("%.3e",n)..")" end
	local i = 1
	local scale = 1000
	while i<11 and n>=scale*1000 do
		i+=1
		scale*=1000
	end
	local v = math.min(999.999,math.round(n/scale*1000)/1000)
	local text = string.format("%.3f",v):gsub("0+$",""):gsub("%.$","")
	return sign..text..suffixes[2][1][i]
end
local function formatValue(x:Value,kind:number?,options:Options?,legacy:boolean):string
	local f = kind or Q.DefaultSuffixType
	assert(f%1==0 and f>=0 and f<=19,"Invalid suffix type")
	local a,b = read(x)
	local sp = special(a)
	if sp then return sp end
	if f==17 then return string.format("%.17gp%.0f",a,b) end
	if f==18 then return tostring(a).." × 2^"..tostring(b) end
	local sign = if a<0 then "-" else ""
	if f==16 then return sign.."10^"..tostring(lg(math.abs(a),b)*L) end
	local m,e = decimal(math.abs(a),b)
	local threshold = (options and options.threshold) or limits[f%5+1]
	local sci = if f<10 then (e>=threshold or e<=-3 or f%5==0) else (e<=-3 or e>=3003)
	if f==15 then sci=e>=21 or e<=-3 end
	local auto = f==19
	local cutoff = 1e6
	local grouped = false
	if auto then
		cutoff=(options and options.suffixAt) or 1e6
		assert(cutoff>=1000 and cutoff<=1e15 and cutoff%1==0,"suffixAt must be an integer from 1000 to 1e15")
		threshold=(options and options.threshold) or 306
		sci=e<=-3 or e>=math.min(3003,threshold)
		grouped=not sci and e<=15 and math.abs(native(a,b))<cutoff
	end
	local engineer = f>=5 and f<=9
	local step = if f==14 and e>=6 then 6 else 3
	local k = if sci then (if engineer then e-e%3 else e) elseif grouped or f==15 or e<3 then 0 else e-e%step
	local value = m*10^(e-k)
	if grouped then value=math.abs(native(a,b)) end
	local places = if options and options.decimals then options.decimals elseif auto then 2 elseif k==0 and not sci then 2 elseif sci and not engineer then (if math.abs(e)>=1000 then 2 else 3) else 3-(e-k)
	if options and options.significant then places=options.significant-1-(e-k) end
	places=math.clamp(math.floor(places),-20,15)
	local factor = 10^places
	if options and options.truncate then value=math.floor(value*factor)/factor
	elseif places<0 then value=math.round(value*factor)/factor end
	local function render(v:number):string
		local s = string.format("%."..math.max(0,places).."f",v)
		if ((options and options.trim) or (auto and (not options or options.trim==nil))) and s:find("%.") then s=s:gsub("0+$",""):gsub("%.$","") end
		return s
	end
	local text = render(value)
	if grouped then
		local rounded = tonumber(text)::number
		if rounded<cutoff then return sign..group(text) end
		k=3
		while rounded>=10^(k+3) do k+=3 end
		if options and options.significant then places=math.clamp(math.floor(options.significant)-1,0,15) end
		text=render(rounded/10^k)
	end
	local cap = if sci and not engineer then 10 elseif f==14 and k>=6 then 1e6 else 1000
	if (f~=15 or (sci and not legacy)) and tonumber(text)::number>=cap then
		k+=if cap==10 then 1 elseif cap==1000 then 3 else 6
		if (f<10 or auto) and k>=threshold then sci=true end
		if k>=3003 then sci=true end
		text=render(1)
	end
	if sci then
		if not legacy then
			local compact = f~=15
			if options and options.abbreviate~=nil then compact=options.abbreviate end
			if not auto and math.abs(k)>=1000 and not engineer and not (options and (options.decimals or options.significant)) and places~=2 then
				places=2
				text=render(1)
			end
			return sign..text..((options and options.separator) or "e")..exponentText(k,compact)
		end
		local exptext = tostring(k)
		if math.abs(k)>=1e36 then return sign.."E"..(if k<0 then "-" else "+")..string.format("%.3e",math.abs(k)) end
		if math.abs(k)>=1e5 and (not options or options.abbreviate~=false) then
			local i = math.min(11,math.floor(math.log10(math.abs(k))/3))
			exptext=string.format("%.3f",k/10^(3*i))..suffixes[2][1][i]
		elseif math.abs(k)>=1000 and math.abs(k)<1e15 then exptext=(if k<0 then "-" else "")..group(tostring(math.abs(k))) end
		return sign..text..((options and options.separator) or "e")..exptext
	end
	if f==15 then return sign..group(text) end
	if k==0 then return sign..text end
	if f==10 then return sign..text..alpha(k/3) end
	if f==14 and k>=6 then return sign..text..suffix(k/6+1) end
	return sign..text..suffix(k/3)
end
function Q.format(x:Value,kind:number?,options:Options?):string
	return formatValue(x,kind,options,false)
end
function Q.tostring(x:Value,kind:number?):string
	local f = kind or Q.DefaultSuffixType
	if f>=1 and f<=15 and f~=5 and f%1==0 then
		local a,b = read(x)
		if b>=-6 and b<=10 then
			local v = math.ldexp(a,b)
			if math.abs(v)>=0.01 and math.abs(v)<999.995 then return string.format("%.2f",v) end
		end
	end
	return formatValue(x,kind,nil,true)
end
local function log1p(x:number):number
	local u = 1+x
	if u==1 then return x elseif u<=0 or u==inf then return math.log(u) end
	return math.log(u)*(x/(u-1))
end
local function expm1(x:number):number
	if math.abs(x)<1e-4 then return x*(1+x*(0.5+x*(1/6+x*(1/24+x/120)))) end
	return math.exp(x)-1
end
function Q.geosum(base:Value,mulBy:Value,start:number,last:number):buffer
	local count = last-start
	if count==0 or Q.isZero(base) then return make(0,0) end
	if Q.eq(mulBy,1) then return Q.mul(base,count) end
	if Q.isZero(mulBy) and start>=0 and count>0 then return Q.clone(if start==0 then base else 0) end
	local r = Q.toNumber(mulBy)
	local first = Q.mul(base,Q.pow(mulBy,start))
	if math.abs(r-1)<0.125 then
		local p = count*log1p(r-1)
		if p<700 then return Q.mul(first,expm1(p)/(r-1)) end
	end
	local sum = Q.sub(Q.pow(mulBy,count),1)
	return Q.mul(first,Q.div(sum,Q.sub(mulBy,1)))
end
function Q.geosumR(base:Value,mulBy:Value,start:number,amount:Value):buffer
	if not Q.isPositive(base) or not Q.isPositive(mulBy) or Q.isNegative(amount) then return make(nan,0) end
	if Q.isZero(amount) then return Q.fromNumber(start) end
	if Q.eq(mulBy,1) then return Q.add(start,Q.div(amount,base)) end
	local ratio = Q.div(amount,Q.mul(base,Q.pow(mulBy,start)))
	local t = Q.mul(ratio,Q.sub(mulBy,1))
	local v = Q.toNumber(t)
	if math.abs(v)<1e-6 and v~=0 then return Q.add(start,Q.div(log1p(v),Q.ln(mulBy))) end
	if v==0 then return Q.add(start,Q.div(t,Q.ln(mulBy))) end
	return Q.add(start,Q.log(Q.add(1,t),mulBy))
end
function Q.buyMax(base:Value,ratio:Value,start:number,budget:Value,cap:number?):number
	assert(Q.isPositive(base) and Q.gte(ratio,1) and Q.gte(budget,0) and Q.isFinite(base) and Q.isFinite(ratio) and Q.isFinite(budget))
	local high = cap or (2^53-1-start)
	assert(start>=0 and start%1==0 and high>=0 and high%1==0 and high<=2^53-1-start)
	local low = 0
	while low<high do
		local mid = low+math.ceil((high-low)/2)
		if Q.lte(Q.geosum(base,ratio,start,start+mid),budget) then low=mid else high=mid-1 end
	end
	return low
end
function Q.linear(base:Value,step:Value,n:number):buffer return Q.add(base,Q.mul(step,n)) end
function Q.cost(base:Value,ratio:Value,n:number):buffer return Q.mul(base,Q.pow(ratio,n)) end
Q.exponential = Q.cost
Q.bulkCost = function(base:Value,ratio:Value,start:number,count:number):buffer return Q.geosum(base,ratio,start,start+count) end
function Q.percent(x:Value,p:Value):buffer return Q.mul(x,Q.div(p,100)) end
function Q.growth(x:Value,p:Value,n:number):buffer return Q.cost(x,Q.add(1,Q.div(p,100)),n) end
function Q.diminishingReturns(x:Value,k:Value):buffer return Q.div(x,Q.add(x,k)) end
function Q.inverseDiminishingReturns(y:Value,k:Value):buffer return Q.mul(k,Q.div(y,Q.sub(1,y))) end
return Q

