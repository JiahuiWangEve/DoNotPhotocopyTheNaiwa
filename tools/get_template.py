from pathlib import Path
import subprocess,struct,zipfile,io,zlib
url='https://godot-releases.nbg1.your-objectstorage.com/4.6.3-stable/Godot_v4.6.3-stable_export_templates.tpz'
def chunk(a,b):
    blob=subprocess.check_output(['curl.exe','-sSfL','--max-time','95','--retry','2','--range',f'{a}-{b}',url])
    if len(blob)!=b-a+1: raise RuntimeError((a,b,len(blob)))
    return blob
class Remote(io.RawIOBase):
    def __init__(self):
        self.size=1255918323
        self.pos=0
        self.buf=chunk(self.size-131072,self.size-1)
    def seek(self,offset,whence=0):
        self.pos=[0,self.pos,self.size][whence]+offset
        return self.pos
    def tell(self): return self.pos
    def read(self,n=-1):
        a=self.pos
        self.pos=self.size if n<0 else min(self.size,self.pos+n)
        return self.buf[a-self.size:] if self.pos==self.size else self.buf[a-self.size:self.pos-self.size]
r=Remote()
zf=zipfile.ZipFile(r)
info=zf.getinfo('templates/windows_release_x86_64.exe')
print('Windows x64',info.file_size,info.compress_size,flush=True)
blob=chunk(info.header_offset,info.header_offset+info.compress_size+1023)
assert blob[:4]==b'PK\x03\x04'
offset=30+sum(struct.unpack_from('<HH',blob,26))
raw=blob[offset:offset+info.compress_size]
if info.compress_type==zipfile.ZIP_DEFLATED: raw=zlib.decompress(raw,-15)
assert len(raw)==info.file_size and raw.startswith(b'MZ') and zlib.crc32(raw)==info.CRC
Path(__file__).with_name('windows_release_x86_64.exe').write_bytes(raw)
print('Godot 4.6.3 Windows template ready')
