--!strict
--!optimize 2
--!native
local Q = require("../QuickNum")
local n = 100000
local function heap():number
	(_G :: any).collectgarbage("collect")
	return gcinfo()*1024
end
local function measure(name:string,create:(number)->any,read:(any)->number)
	local base = heap()
	local a:{any} = table.create(n)
	local slots = heap()
	local t = os.clock()
	for i=1,n do a[i]=create(i) end
	local build = (os.clock()-t)*1e9/n
	local live = heap()
	local total = 0
	t=os.clock()
	for i=1,n do total+=read(a[i]) end
	local ns = (os.clock()-t)*1e9/n
	assert(total==n*(n+1)/2)
	print(name,(live-base)/n,(live-slots)/n,build,ns)
end
measure("f64",function(i)
	local x = buffer.create(8)
	buffer.writef64(x,0,i)
	return x
end,function(x) return buffer.readf64(x,0) end)
measure("f64+i16",function(i)
	local x = buffer.create(10)
	local m,e = math.frexp(i)
	buffer.writef64(x,0,m)
	buffer.writei16(x,8,e)
	return x
end,function(x) return math.ldexp(buffer.readf64(x,0),buffer.readi16(x,8)) end)
measure("f64+i32",function(i)
	local x = buffer.create(12)
	local m,e = math.frexp(i)
	buffer.writef64(x,0,m)
	buffer.writei32(x,8,e)
	return x
end,function(x) return math.ldexp(buffer.readf64(x,0),buffer.readi32(x,8)) end)
measure("QNum",Q.fromNumber,Q.toNumber)
measure("native",function(i) return i end,function(x) return x end)
measure("hybrid",function(i) return if i%10==0 then Q.fromNumber(i) else i end,Q.toNumber)
local x,y = Q.fromNumber(1),Q.fromNumber(0.1)
local function pressure(name:string,op:()->any)
	local start = heap()
	local last,drops,delta = start,0,0
	local value:any
	for i=1,100000 do
		value=op()
		if i%100==0 then
			local now = gcinfo()*1024
			if now<last then drops+=1 else delta+=now-last end
			last=now
		end
	end
	assert(value~=nil)
	print(name,delta/100000,drops,(heap()-start)/100000)
end
pressure("add",function() return Q.add(x,y) end)
pressure("addeq",function() return Q.addeq(x,y) end)
pressure("addTo",function() return Q.addTo(x,x,y) end)
pressure("buyMax",function() return Q.buyMax(10,1.05,50,x) end)
pressure("bulkCostTo",function() return Q.bulkCostTo(x,10,1.05,50,12) end)
