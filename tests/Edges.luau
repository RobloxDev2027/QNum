--!strict
--!native
--!optimize 2
local Q = require("../QuickNum")
local api:any = Q
local inf,nan = math.huge,0/0
local function same(x:buffer,y:buffer)
	assert(Q.isValid(x) and Q.isValid(y) and (Q.eq(x,y) or (Q.isNaN(x) and Q.isNaN(y))))
end
local function near(x:buffer,v:number)
	assert(math.abs(Q.toNumber(x)-v)<=1e-12*math.max(1,math.abs(v)))
end
local vals = {0,-0.0,1,-1,0.5,1.25,-3,2^-1074,2^-1022,2^31,2^32,2^53-1,2^53,2^53+2,1e308,1.7976931348623157e308,inf,-inf,nan}
local a = Q.fromNumber(0)
for _,x in vals do
	local value = Q.fromNumber(x)
	assert(Q.isValid(value) and (x~=x or Q.toNumber(value)==x))
	same(Q.fromBuffer(value),value)
	same(Q.cloneTo(a,value),value)
	same(Q.decode(Q.encode(value)),value)
	assert(Q.isInteger(value)==(math.abs(x)<inf and x%1==0))
	assert(Q.isNegative(value)==(x<0) and Q.isPositive(value)==(x>0))
	assert(Q.isInf(value)==(math.abs(x)==inf) and Q.isFinite(value)==(math.abs(x)<inf))
	if x==x then assert(Q.sign(value)==math.sign(x)) end
	for _,fn in {"abs","neg","recip","sqrt","log2","log10","ln","pow2","pow10","exp"} do
		local result = api[fn](x)
		local out = Q.clone(value)
		assert(api[fn.."eq"](out)==out)
		same(out,result)
		same(api[fn.."To"](a,x),result)
		assert(not pcall(api[fn.."To"],buffer.create(15),x))
	end
	for _,y in vals do
		for _,fn in {"add","sub","mul","div","intdiv","mod","pow","root","log"} do
			local out = Q.clone(value)
			local rhs = Q.fromNumber(y)
			local result = api[fn](x,y)
			assert(api[fn.."eq"](out,rhs)==out)
			same(out,result)
			same(api[fn.."To"](rhs,value,rhs),result)
			same(api[fn.."To"](a,value,y),result)
		end
	end
	for f=0,19 do
		assert(#Q.format(value,f)>0 and #Q.tostring(value,f)>0)
	end
end
assert(Q.isNaN(Q.div(0,0)) and Q.isInf(Q.div(1,0)))
assert(Q.isNaN(Q.mul(0,inf)) and Q.isNaN(Q.log(1,1)))
assert(Q.isNaN(Q.root(-8,2)) and Q.isNaN(Q.pow(-2,0.5)))
near(Q.root(-8,3),-2)
near(Q.root(-8,-3),-0.5)
near(Q.pow(-3,3),-27)
near(Q.log(81,3),4)
near(Q.pow2(-2^-60),1)
assert(Q.isValid(Q.pow2(-2^-60)))
near(Q.floor(-0.1),-1)
near(Q.ceil(-0.1),0)
near(Q.round(-1.5),-2)
near(Q.intdiv(-10,3),-4)
near(Q.min(1,2),1)
near(Q.max(1,2),2)
near(Q.clamp(11,2,10),10)
assert(not pcall(Q.clamp,0,2,1))
near(Q.random(5,5),5)
near(Q.linear(5,3,2),11)
near(Q.percent(1000,5),50)
near(Q.growth(100,10,2),121)
near(Q.exponential(10,2,3),80)
near(Q.diminishingReturns(5,10),1/3)
near(Q.inverseDiminishingReturns(0.5,10),10)
assert(Q.approxEq(1,1+1e-14) and not Q.approxEq(1,1.01))
assert(Q.isNaN(Q.geosumR(-1,1,0,1)))
assert(Q.buyMax(10,2,0,70)==3)
assert(Q.buyMax(1,1,0,2^53)==2^53-1)
for _,r in {1,1+2^-52,1+1e-10,1.05,1.125,2,100} do
	for _,start in {0,1,100,10000} do
		for _,n in {1,2,3,32,63,64,65,66,100,1000} do
			local p = Q.bulkCost(2,r,start,n)
			same(Q.geosumTo(a,2,r,start,start+n),p)
			same(Q.geosum(2,r,start,start+n),p)
			if start<100 then near(Q.geosumR(2,r,start,p),start+n) end
			for _,factor in {1-2^-52,1,1+2^-52} do
				local budget = Q.mul(p,factor)
				local k = Q.buyMax(2,r,start,budget,1001)
				assert(Q.lte(Q.bulkCost(2,r,start,k),budget))
				assert(k==1001 or Q.gt(Q.bulkCost(2,r,start,k+1),budget))
			end
		end
	end
end
for _,args in {{0,1,0,2},{1,0.9,0,2},{1,1,-1,2},{1,1,0,-2},{1,1,0,inf}} do
	assert(not pcall(Q.buyMax,args[1],args[2],args[3],args[4],nil))
end
for _,k in {0.5,-0.1,2^53,-2^53,inf,nan} do assert(not pcall(Q.lbdecode,k)) end
for _,s in {"","%","AAAAAAAAAAAAAAAAAAAAAB","AAAAAAAAAAAAAAAAAAAAA!","AAAAAAAAAAAAAAAAAAAAAA=a","AAAAAAAAAEAAAAAAAAAAAA"} do
	assert(not pcall(Q.decode,s))
end
for _,s in {"","1..2","1e","123\0x","1.2.3","1z",string.rep("1",4097)} do assert(not pcall(Q.fromString,s)) end
assert(not Q.isValid(buffer.create(15)) and not pcall(Q.fromBuffer,buffer.create(17)))
for s,x in {["AAAAAAAA4D8AAAAAAAAAQA"]=Q.fromNumber(2),["AAAAAAAA7L8AAAAAAAAAQA"]=Q.fromNumber(-3.5),["AAAAAAAA6D8AAAAAgIfDQA"]=Q.new(0.75,9999),["AAAAAAAA7L8AAAAAgIfDwA"]=Q.new(-0.875,-9999)} :: {[string]:buffer} do
	assert(Q.encode(x)==s)
	same(Q.decode(s.."=="),x)
end
for s,expected in {["999"]="999",["1000"]="1,000",["1000000"]="1M",["1234567"]="1.23M",["1e9"]="1B",["1e12"]="1T",["1.23e1000"]="1.23e1k",["1.23e1000000"]="1.23e1M"} :: {[string]:string} do
	assert(Q.format(Q.fromString(s),19)==expected)
end
assert(Q.format(Q.fromString("1e3004"),4)=="1.00e3.004k")
assert(Q.format(Q.fromString("1e123"),19)~=Q.format(Q.fromString("1e153"),19))
assert(Q.format(Q.fromString("1.23e1000"),19,{abbreviate=false})=="1.23e1,000")
assert(Q.format(1234567,19,{suffixAt=1e9})=="1,234,567")
assert(Q.format(-1.239,19,{truncate=true})=="-1.23")
assert(Q.format(999999.999,19)=="1M")
assert(Q.format(999999999,19)=="1B")
assert(Q.format(12345,0,{significant=3,separator="E"})=="1.23E4")
assert(Q.format(1.23e4,5,{decimals=1})=="12.3e3")
near(Q.fromString("1.5p2"),6)
near(Q.fromString("1.5M"),1500000)
for _,s in {"1e309","1e1000","1e1000000"} do
	local x = Q.fromString(s)
	assert(Q.isFinite(x) and Q.toNumber(x)==inf and #Q.scientific(x)>0)
end
for _,e in {961,65536,65537,2^53,2^53+2,1.7976931348623157e308} do
	local x = Q.new(0.5,e)
	near(Q.mod(x,3),if e%2==0 then 2 else 1)
	near(Q.mod(x,-3),if e%2==0 then -1 else -2)
	same(Q.new10To(a,1,e),Q.new10(1,e))
	same(Q.decode(Q.encode(x)),x)
end
local prev = -2^53
for i=-10000,10000 do
	local v = if i==0 then Q.fromNumber(0) else Q.new(math.sign(i)*0.75,math.abs(i)-5000)
	local score = Q.lbencode(v)
	assert(score>=prev)
	prev=score
end
assert(not pcall(Q.addBatch,buffer.create(15),a,a))
assert(not pcall(Q.sumBatch,buffer.create(15)))
assert(Q.eq(Q.sumBatch(buffer.create(0)),0) and Q.eq(Q.productBatch(buffer.create(0)),1))
print("PASS edge cases")
