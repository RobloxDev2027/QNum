--!strict
--!optimize 2
--!native
local Q = require("../QuickNum")
local function heap():number
	(_G :: any).collectgarbage("collect")
	return gcinfo()
end
local function batch(n:number)
	local before = heap()
	local a,b,out,orders = buffer.create(16*n),buffer.create(16*n),buffer.create(16*n),buffer.create(n)
	local retained = heap()-before
	local x,y,z = Q.fromNumber(0),Q.fromNumber(0),Q.fromNumber(0)
	local sum = 0
	for i=0,n-1 do
		local value = i%1024+1
		sum+=value
		buffer.copy(a,i*16,Q.fromNumberTo(x,value))
		buffer.copy(b,i*16,Q.fromNumberTo(y,1))
	end
	local function bench(name:string,fn:()->...any)
		local times = {}
		for j=1,7 do
			local t = os.clock()
			fn()
			times[j]=(os.clock()-t)*1e9/n
		end
		table.sort(times)
		print(n,name,times[4],times[7])
	end
	bench("scalar",function()
		for i=0,n-1 do
			buffer.copy(x,0,a,i*16,16)
			buffer.copy(y,0,b,i*16,16)
			buffer.copy(out,i*16,Q.addTo(z,x,y))
		end
	end)
	bench("add",function() return Q.addBatch(out,a,b) end)
	for i=0,n-1 do
		buffer.copy(x,0,out,i*16,16)
		assert(Q.toNumber(x)==i%1024+2)
	end
	bench("sub",function() return Q.subBatch(out,a,b) end)
	Q.addBatch(out,out,b)
	bench("mul",function() return Q.mulBatch(out,out,b) end)
	bench("div",function() return Q.divBatch(out,out,b) end)
	bench("compare",function() return Q.compareBatch(orders,out,a) end)
	for i=0,n-1 do assert(buffer.readi8(orders,i)==0) end
	bench("sum",function() return Q.sumBatch(a) end)
	bench("product",function() return Q.productBatch(b) end)
	bench("min",function() return Q.minBatch(a) end)
	bench("max",function() return Q.maxBatch(a) end)
	assert(Q.eq(Q.sumBatch(a),sum) and Q.eq(Q.productBatch(b),1))
	assert(Q.eq(Q.minBatch(a),1) and Q.eq(Q.maxBatch(a),math.min(n,1024)))
	print("packed KiB",n,retained)
end
for _,n in {1000,10000,100000,1000000} do batch(n) end
local wallet:{buffer} = {}
for i=1,100 do wallet[i]=Q.fromNumber(i) end
local count,chars,score = 0,0,0
local price = Q.fromNumber(0)
local initial = heap()
local ticks = tonumber((... or "10000")) or 10000
local elapsed,peak = 0,initial
for tick=1,ticks do
	local t = os.clock()
	for i=1,100 do
		local w = wallet[i]
		for j=1,10 do Q.addeq(w,j) end
		if tick%10==0 then
			local n = Q.buyMax(5,1.05,i,w,100)
			Q.bulkCostTo(price,5,1.05,i,n)
			assert(Q.lte(price,w) and (n==100 or Q.gt(Q.bulkCost(5,1.05,i,n+1),w)))
			Q.subeq(w,price)
			assert(Q.gte(w,0) and Q.isFinite(w))
			count+=n
		end
		if tick%4==0 then
			chars+=#Q.format(w,19)
			score+=Q.lbencode(w)
		end
	end
	if tick%100==0 then
		for i=1,10000 do
			Q.bulkCostTo(price,10,1.05,i,25)
			assert(Q.isPositive(price) and Q.isFinite(price))
		end
	end
	elapsed+=os.clock()-t
	peak=math.max(peak,gcinfo())
	if tick%10000==0 then print("tick",tick,heap()-initial) end
end
print("session",ticks,elapsed,peak-initial,heap()-initial,count,chars,score)
