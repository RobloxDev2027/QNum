--!strict
--!optimize 2
--!native
local Q = require("../QuickNum")
local function run(n:number)
	local out = Q.fromNumber(0)
	for i=1,n do
		local m = math.random(2^22,2^23-1)/2^23
		local e = math.random(-1000000000,1000000000)
		local x = Q.newTo(out,if i%2==0 then m else -m,e)
		local s = Q.encode(x)
		local y = Q.decode(if i%2==0 then s.."==" else s)
		assert(buffer.tostring(x)==buffer.tostring(y),"wire")
		assert(#s==22 and Q.encode(y)==s,"canonical")
		local score = Q.lbencode(x)
		assert(math.abs(score)<=2^53-1 and score%1==0 and score*buffer.readf64(x,0)>0,"score")
		local z = Q.lbdecode(score)
		assert(Q.isValid(z) and math.abs(Q.lbencode(z)-score)<=1,"quantized")
	end
end
return run
