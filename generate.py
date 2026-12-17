import struct,zlib,pathlib
def u(n):
    return struct.pack(">I",n)
def chunk(tag,b):
    return u(len(b))+tag+b+u(zlib.crc32(tag+b))
for k in range(8):
    pixels=b"".join(b"\0"+bytes((x+y+k)%256 for x in range(256*3)) for y in range(256))
    png=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",u(256)+u(256)+bytes([8,2,0,0,0]))+chunk(b"IDAT",zlib.compress(pixels))+chunk(b"IEND",b"")
    pathlib.Path("probe/Q"+chr(65+k)+".png").write_bytes(png)
