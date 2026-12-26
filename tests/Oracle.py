"""Run independent integer remainder and persistence vectors with the Luau CLI."""
import base64
import pathlib
import random
import struct
import subprocess
import sys
import tempfile

rng = random.Random(997)
folder = pathlib.Path(__file__).resolve().parent
cli = sys.argv[1] if len(sys.argv) > 1 else "luau"
with tempfile.TemporaryDirectory(dir=folder) as tmp:
    for chunk in range(10):
        lines = ['local Q = require("../../QuickNum")']
        for j in range(500):
            i = chunk * 500 + j
            b = rng.choice([rng.randint(0, 200000), rng.randrange(1 << 52, 1 << 56),
                            rng.randint(0, 970), rng.randrange(1 << 900, 1 << 901)])
            b = int(float(b))
            d = rng.randint(-200, 0)
            if i % 3 == 0:
                b, d = -d, -b
            if i % 3 == 1:
                d = min(b, rng.randint(1, 200))
            a = rng.randrange(1 << 52, 1 << 53) * rng.choice([-1, 1])
            c = rng.randrange(1 << 52, 1 << 53) * rng.choice([-1, 1])
            r = a * pow(2, b-d, abs(c)) % c
            x = f"Q.new({a / 2**53},{float(b)})"
            y = f"Q.new({c / 2**53},{float(d)})"
            z = f"Q.new({r / 2**53},{float(d)})"
            expected = base64.b64encode(struct.pack("<dd", a / 2**53, b)).decode().rstrip("=")
            lines.append(f'assert(Q.eq(Q.mod({x},{y}),{z}),"mod {i}")')
            lines.append(f'assert(Q.encode({x})=="{expected}","wire {i}")')
        script = pathlib.Path(tmp) / "Vectors.luau"
        script.write_text("\n".join(lines), encoding="utf-8")
        subprocess.run([cli, "-O2", "--codegen", str(script)], check=True)
print("PASS 5000 exact modulo and 5000 Base64 vectors")
