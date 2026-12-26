--!strict
--!optimize 2
--!native
local Q = require("../QuickNum")
local wire = require("./Serialization")
local display = require("./Formatting")
local scale = if ...=="quick" then 1000 else 1
local N = 1000000/scale
local total = 0
local function done(label:string,count:number)
	total+=count
	print(label,count,total)
end
math.randomseed(21001)
local A,B,C = Q.fromNumber(0),Q.fromNumber(0),Q.fromNumber(0)
local function matches(v:buffer,x:number):boolean
	return Q.isValid(v) and Q.toNumber(v)==x
end
local function pair()
	local a = math.ldexp(math.random(-100000000,100000000),math.random(-450,450))
	local b = math.ldexp(math.random(1,100000000),math.random(-450,450))
	return a,if math.random()<0.5 then b else -b
end
for i=1,3*N do
	local a,b = pair()
	local x = if i%2==0 then a else Q.fromNumberTo(A,a)
	local y = if i%4<2 then b else Q.fromNumberTo(B,b)
	assert(matches(Q.add(x,y),a+b),"add")
	assert(matches(Q.sub(x,y),a-b),"sub")
	assert(matches(Q.mul(x,y),a*b),"mul")
	assert(matches(Q.div(x,y),a/b),"div")
	assert(matches(Q.sqrt(math.abs(a)),math.sqrt(math.abs(a))),"sqrt")
end
done("arithmetic",15*N)
for i=1,N do
	local a,b = pair()
	if i%8==0 then b=a elseif i%8==1 then b=-a end
	local x = if i%2==0 then a else Q.fromNumberTo(A,a)
	local y = if i%4<2 then b else Q.fromNumberTo(B,b)
	assert(Q.eq(x,y)==(a==b),"eq")
	assert(Q.neq(x,y)==(a~=b),"neq")
	assert(Q.lt(x,y)==(a<b),"lt")
	assert(Q.gt(x,y)==(a>b),"gt")
	assert(Q.lte(x,y)==(a<=b),"lte")
	assert(Q.gte(x,y)==(a>=b),"gte")
	assert(Q.compare(x,y)==math.sign(a-b),"compare")
	assert(Q.compareAbs(x,y)==math.sign(math.abs(a)-math.abs(b)),"abs")
end
done("comparison",8*N)
for i=1,N do
	local a = math.random(-999999999,999999999)
	local b = math.random(-1000000000,1000000000)
	local m,e = math.frexp(a)
	Q.newTo(A,a,b)
	local u,v = Q.show(A)
	assert(m==u,"mantissa")
	assert(v==(if a==0 then 0 else e+b),"exponent")
	assert(Q.isValid(A),"invariant")
	assert(Q.eq(Q.normalizeTo(B,A),A),"idempotence")
	assert(Q.eq(Q.newTo(C,a,b-0.5),Q.new(a*math.sqrt(2),b-1)),"fraction")
end
done("normalization",5*N)
for i=1,N do
	local m = math.random(2^25,2^26-1)/2^26
	if i%2==0 then m=-m end
	local e = math.ldexp(math.random(2^24,2^25-1),math.random(28,999))
	if i%3==0 then e=-e end
	Q.newTo(A,m,e)
	assert(Q.eq(Q.mulTo(C,A,1),A),"unit product")
	assert(Q.eq(Q.divTo(C,A,1),A),"unit quotient")
	assert(Q.isZero(Q.subTo(C,A,A)),"cancellation")
	assert(Q.eq(Q.addTo(C,A,1),if e>0 then A else 1),"large gap")
	local k = math.random(-1090,-1022)
	assert(Q.toNumber(Q.newTo(C,m,k))==math.ldexp(m,k),"subnormal")
end
done("boundaries",5*N)
for i=1,N do
	local a,b = pair()
	Q.fromNumberTo(A,a)
	Q.fromNumberTo(B,b)
	assert(Q.addTo(C,A,B)==C and matches(C,a+b),"out")
	assert(Q.mulTo(C,A,A)==C and matches(C,a*a),"square")
	assert(Q.subTo(B,A,B)==B and matches(B,a-b),"rhs")
	assert(Q.diveq(A,b)==A and matches(A,a/b),"lhs")
	assert(Q.addeq(A,A)==A and matches(A,(a/b)*2),"both")
end
done("mutation",5*N)
wire(N)
done("wire",4*N)
for i=1,N do
	local base = math.random(1,1000000)
	local r = math.random(1,4)
	local start = math.random(0,4)
	local n = math.random(0,10)
	local sum = 0
	local price = base*r^start
	for j=1,n do
		sum+=price
		price*=r
	end
	local budget = sum+math.floor(math.random()*price)
	assert(matches(Q.bulkCostTo(C,base,r,start,n),sum),"series")
	assert(Q.buyMax(base,r,start,budget,20)==n,"affordability")
	local limit = math.random(0,15)
	assert(Q.buyMax(base,r,start,budget,limit)==math.min(n,limit),"cap")
end
done("economy",3*N)
display(N)
done("display",2*N)
for i=1,N do
	local a = math.random(1,1000000000)
	assert(not pcall(Q.fromString,tostring(a).."."..i..".0"),"malformed")
	assert(not pcall(Q.lbdecode,(if i%2==0 then -a else a)+0.25),"fractional score")
end
done("invalid",2*N)
for i=1,N do
	local a = math.random(-1000000000,1000000000)
	local d = math.random(1,1000000)
	if i%2==0 then d=-d end
	assert(matches(Q.modTo(C,a,d),a%d),"mod")
end
done("regression",N)
assert(total==50*N)
print("PASS",total)
