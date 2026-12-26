--!strict
--!optimize 2
--!native
local Q = require("../QuickNum")
local function run(n:number)
	local out = Q.fromNumber(0)
	for i=1,n do
		local x = math.random(-999999,999999)
		local s = tostring(math.abs(x))
		if #s>3 then s=s:sub(1,-4)..","..s:sub(-3) end
		assert(Q.format(x,19)==(if x<0 then "-" else "")..s,"group")
		local v = math.ldexp(math.random(-1000000,1000000),math.random(-950,950))
		assert(Q.toNumber(Q.fromStringTo(out,string.format("%.17g",v)))==v,"parse")
	end
end
return run
