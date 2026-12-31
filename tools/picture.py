# picture.py <framebuffer> <picture>: 3200x2000 BGRX -> PNG, half size
import sys,zlib,struct
d=open(sys.argv[1],'rb').read(); w,h=3200,2000; r=bytearray()
for y in range(0,h,2):
    l=d[y*w*4:(y+1)*w*4]; o=bytearray(w//2*3); o[0::3]=l[2::8]; o[1::3]=l[1::8]; o[2::3]=l[0::8]; r+=b'\0'+o
c=lambda t,b: struct.pack('>I',len(b))+t+b+struct.pack('>I',zlib.crc32(t+b))
open(sys.argv[2],'wb').write(b'\x89PNG\r\n\x1a\n'+c(b'IHDR',struct.pack('>IIBBBBB',w//2,h//2,8,2,0,0,0))+c(b'IDAT',zlib.compress(bytes(r),6))+c(b'IEND',b''))
