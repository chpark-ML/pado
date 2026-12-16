"""Report time in the recording until a keystroke reaches 40% of its peak."""
from pathlib import Path
import struct
import sys
import numpy as np

for root in sys.argv[1:] or ["Resources"]:
    all_ms = []
    for file in sorted(Path(root).glob('*.bank')):
        data = file.read_bytes()
        offset = 4
        ms = []
        while offset < len(data):
            _, up, _, n = struct.unpack_from('<BBhI',data,offset)
            offset += 8
            pcm = np.frombuffer(data,dtype='<i2',count=n,offset=offset)
            offset += 2*n
            if not up:
                signal = abs(pcm.astype(float))
                ms.append(np.argmax(signal >= .40*signal.max())/48)
        all_ms.extend(ms)
        print(file.stem,'median, p95 (ms)',np.percentile(ms,[50,95]).round(2))
    assert len(all_ms)==1200
    print(root,'all downstrokes median, p95 (ms)',np.percentile(all_ms,[50,95]).round(2))
