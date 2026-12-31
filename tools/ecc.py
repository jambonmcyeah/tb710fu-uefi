# ecc.py: the checksum that Linux expects for the header of the log, as data for BootShim.S
# ecc.py <dump of a zone>: compares this calculation with a zone that Linux wrote
import struct,sys
exp=[0]*512; log=[0]*256; x=1
for i in range(255):
    exp[i]=x; log[x]=i; x<<=1
    if x&256: x^=0x11d
for i in range(255,512): exp[i]=exp[i-255]
mul=lambda a,b: exp[log[a]+log[b]] if a and b else 0
N=64; g=[1]
for i in range(N):
    n=g+[0]
    for j,c in enumerate(g): n[j+1]^=mul(c,exp[i])
    g=n
def parity(data):
    r=[0]*N
    for b in data:
        f=b^r[0]; r=r[1:]+[0]
        if f: r=[a^mul(f,c) for a,c in zip(r,g[1:])]
    return bytes(r)
if len(sys.argv)>1:
    z=open(sys.argv[1],'rb').read(); ok=parity(z[:12])==z[-64:]; print('header',struct.unpack('<3I',z[:12]),'same checksum' if ok else 'DIFFERENT'); sys.exit(not ok)
p=parity(struct.pack('<3I',0x43474244,0,160000))
for i in range(0,N,16): print('\t.byte\t'+', '.join('0x%02x'%b for b in p[i:i+16]))
