--!strict
--!optimize 2
--!native
local current = require("../QuickNum")
local path = assert(...,"Supply the baseline module path relative to tests/")
local loadModule = require
local old = loadModule(path)
local repeats = 11
local sink = 0
local function fixtures(Q:any)
	local left,right,nums,wire,text = {},{},{},{},{}
	for i=1,256 do
		local a,b = 123456+i*0.375,1.25+i/256
		left[i],right[i],nums[i] = Q.fromNumber(a),Q.fromNumber(b),b
		wire[i],text[i] = Q.encode(left[i]),tostring(a)
	end
	local out = Q.fromNumber(0)
	local acc = Q.fromNumber(0)
	local unit = Q.fromNumber(1+2^-30)
	local giant = Q.new(0.71,65536)
	local function op(name:string)
		local f = Q[name]
		return function(i:number) return f(left[i],right[i]) end
	end
	local jobs:{[string]:(number)->...any} = {}
	for _,key in {"add","sub","mul","div","compare","eq","lt","gt","pow","mod","approxEq"} do jobs[key]=op(key) end
	for _,key in {"sqrt","log10","normalize","toNumber","scientific","encode","lbencode"} do
		local f = Q[key]
		jobs[key]=function(i:number) return f(left[i]) end
	end
	for _,key in {"add","sub","mul","div","compare","eq"} do
		local f = Q[key]
		jobs[key.." NN"]=function(i:number) return f(nums[i],i) end
		jobs[key.." BN"]=function(i:number) return f(left[i],nums[i]) end
		jobs[key.." NB"]=function(i:number) return f(nums[i],left[i]) end
	end
	for _,key in {"addTo","mulTo","divTo","subTo","powTo"} do
		local f = Q[key]
		jobs[key]=function(i:number) return f(out,left[i],right[i]) end
	end
	jobs.fromNumber=function(i:number) return Q.fromNumber(nums[i]) end
	jobs.new=function(i:number) return Q.new(nums[i],i) end
	jobs.new10=function(i:number) return Q.new10(nums[i],i) end
	jobs.fromString=function(i:number) return Q.fromString(text[i]) end
	jobs.decode=function(i:number) return Q.decode(wire[i]) end
	jobs.addeq=function(i:number) return Q.addeq(acc,right[i]) end
	jobs.muleq=function(i:number) return Q.muleq(acc,unit) end
	jobs.subeq=function(i:number) return Q.subeq(acc,right[i]) end
	jobs.diveq=function(i:number) return Q.diveq(acc,unit) end
	jobs.poweq=function(i:number) return Q.poweq(acc,1) end
	jobs.Auto=function(i:number) return Q.format(123456+i,19) end
	jobs.Scientific=function(i:number) return Q.format(left[i],0) end
	jobs.buyMax=function(i:number) return Q.buyMax(i,1.05,10,1e15) end
	jobs.bulkCost=function(i:number) return Q.bulkCost(i,1.05,10,100) end
	jobs.geosumR=function(i:number) return Q.geosumR(i,1.05,10,1e15) end
	jobs.largeMod=function(i:number) return Q.mod(giant,3) end
	return jobs
end
local function sample(f:(number)->...any,n:number):number
	local value:any
	local t = os.clock()
	for i=1,n do value=f(bit32.band(i,255)+1) end
	local dt = os.clock()-t
	if type(value)=="buffer" then sink+=buffer.readf64(value,0)
	elseif type(value)=="number" then sink+=value
	elseif type(value)=="string" then sink+=#value
	elseif value then sink+=1 end
	return dt*1e9/n
end
local function stats(t:{number}):string
	table.sort(t)
	local m = t[6]
	local sum,sq = 0,0
	for _,v in t do
		sum+=v
		sq+=v*v
	end
	local sd = math.sqrt(math.max(0,sq/repeats-(sum/repeats)^2))
	return string.format("%.2f %.2f %.2f %.6f",m,t[11],sd,1000/m)
end
local a,b = fixtures(old),fixtures(current)
local names = {}
for name in b do table.insert(names,name) end
table.sort(names)
for _,name in names do
	local n = if name=="largeMod" then 32 elseif name=="buyMax" then 512 elseif name=="fromString" or name=="Scientific" or name=="Auto" then 4096 else 16384
	local x,y = {},{}
	sample(a[name],math.min(512,n))
	sample(b[name],math.min(512,n))
	for i=1,repeats do
		if i%2==0 then y[i]=sample(b[name],n) end
		x[i]=sample(a[name],n)
		if i%2==1 then y[i]=sample(b[name],n) end
	end
	print(name,stats(x),stats(y))
end
print("checksum",sink)
