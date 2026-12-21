"""Build register-only RV32I scheduler ROM with Zig 0.14.1 or RV32I GCC."""
from pathlib import Path
import subprocess, shutil, tempfile, struct
with tempfile.TemporaryDirectory() as d:
    obj,raw=Path(d)/'scheduler.o',Path(d)/'scheduler.bin'
    if shutil.which('zig'):
        cc=['zig','cc','-target','riscv32-freestanding','-mcpu=generic_rv32']
        ld=['zig','ld.lld']
    else:
        cc=['riscv64-unknown-elf-gcc','-march=rv32i']
        ld=['riscv64-unknown-elf-ld','-m','elf32lriscv']
    subprocess.run(cc+['-mabi=ilp32','-Os','-ffreestanding','-fno-stack-protector','-c','scheduler.c','-o',obj],check=True)
    subprocess.run(ld+['-T','firmware.ld','--oformat=binary',obj,'-o',raw],check=True)
    blob=raw.read_bytes()
    if not 0<len(blob)<=256 or len(blob)%4: raise ValueError('Invalid scheduler ROM')
    print(len(blob)//4,'RV32I instructions')
    Path('rom/scheduler.hex').write_text(''.join(f'{w:08x}\n' for w, in struct.iter_unpack('<I',blob.ljust(256,b'\0'))))
