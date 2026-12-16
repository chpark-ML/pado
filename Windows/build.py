"""Create a portable 64-bit Pado. Use MinGW-w64 on Windows or LLVM-MinGW on macOS."""
import argparse
from pathlib import Path
import os
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
parser = argparse.ArgumentParser()
parser.add_argument('--llvm-bin', type=Path, help='LLVM-MinGW bin directory for cross compilation')
parser.add_argument('--test', action='store_true', help='Run the native Windows test executables')
args = parser.parse_args()
if args.llvm_bin:
    prefix = str(args.llvm_bin.resolve() / 'x86_64-w64-mingw32-')
    cc, cxx, rc = (prefix+t for t in ['clang','clang++','windres'])
else:
    cc, cxx, rc = 'gcc','g++','windres'

def run(*cmd):
    subprocess.run(cmd,check=True)

if not subprocess.check_output([cc,'-dumpmachine']).startswith(b'x86_64-w64'):
    raise SystemExit('Use the x86_64 MinGW-w64 toolchain.')
out = Path('.build/windows')
out.mkdir(parents=True,exist_ok=True)
Path('dist').mkdir(exist_ok=True)
exe = out / 'Pado.exe'
res = out / 'Pado.res.o'
flags = ['-Wall','-Wextra','-O2','-finput-charset=UTF-8']
# Audio.cpp loads each bank by its upper-case preset name, so every bank is embedded.
script = out / 'Pado.rc'
banks = sorted(Path('Resources').glob('*.bank'))
script.write_text(Path('Windows/Pado.rc').read_text() +
                  ''.join(f'{bank.stem.upper()} RCDATA "{bank.as_posix()}"\n' for bank in banks))
run(rc,'-i',script,'-O','coff','-o',res)
core = []
for source in sorted(Path('Core').glob('*.c')):
    core.append(out / f'{source.stem}.o')
    run(cc,'-std=c11',*flags,'-c',source,'-o',core[-1])
run(cxx,'-std=c++17',*flags,'-DUNICODE','-D_UNICODE','-DNOMINMAX','-D_WIN32_WINNT=0x0A00',
    '-static','-s','-municode','-mwindows','Windows/Main.cpp','Windows/Audio.cpp',*core,res,
    '-lgdiplus','-lshell32','-ladvapi32','-lole32','-luuid','-lgdi32','-luser32','-o',exe)
if args.test:
    run(cc,'-std=c11',*flags,'-static','Tests/MixerTests.c',*core,'-o',out/'MixerTests.exe')
    run(cxx,'-std=c++17',*flags,'-static','Tests/WindowsTests.cpp','-o',out/'WindowsTests.exe')
    run(out/'MixerTests.exe')
    run(out/'WindowsTests.exe')
    run(exe,'--self-test')
    print('Windows smoke test passed')
with zipfile.ZipFile('dist/Pado-Windows-x64.zip','w',zipfile.ZIP_DEFLATED) as archive:
    for item in [exe,Path('Resources/Credits.txt'),Path('Resources/Mechvibes-LICENSE.txt'),Path('Windows/README.txt')]:
        archive.write(item,item.name)
print('dist/Pado-Windows-x64.zip')
