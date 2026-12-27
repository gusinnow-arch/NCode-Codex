#!/usr/bin/env python3
"""Check actual x86_64 executable deployment and imports; not a 10.13 runtime test."""
import argparse
import pathlib
import struct
import sys


def bound_symbols(stream):
    idx = 0
    def leb():
        nonlocal idx
        for _ in range(10):
            if idx >= len(stream):
                raise ValueError('truncated dyld bind operand')
            byte = stream[idx]
            idx += 1
            if not byte & 0x80:
                return
        raise ValueError('invalid dyld bind operand')
    while idx < len(stream):
        byte = stream[idx]
        idx += 1
        op, imm = byte & 0xf0, byte & 0x0f
        if op == 0x40:
            end = stream.find(b'\0', idx)
            if end < 0:
                raise ValueError('unterminated dyld binding symbol')
            yield stream[idx:end].decode(errors='replace'), bool(imm & 1)
            idx = end + 1
        elif op in (0x20, 0x60, 0x70, 0x80, 0xa0):
            leb()
        elif op == 0xc0:
            leb()
            leb()
        elif op == 0xd0 and imm == 0:
            leb()
        elif op in (0x00, 0x10, 0x30, 0x50, 0x90, 0xb0) or (op == 0xd0 and imm == 1):
            continue
        else:
            raise ValueError(f'unknown dyld bind opcode {byte:#x}')


def verify(path):
    p = path.read_bytes()
    if len(p) < 32 or struct.unpack_from('<III', p)[:2] != (0xfeedfacf, 0x01000007):
        raise ValueError('not a thin little-endian x86_64 Mach-O')
    if struct.unpack_from('<I', p, 12)[0] != 2:
        raise ValueError('not an executable')
    count, sz = struct.unpack_from('<II', p, 16)
    i = 32
    mins, tables, deps, bind_streams = [], [], [], []
    for _ in range(count):
        cmd, length = struct.unpack_from('<II', p, i)
        if length < 8 or i+length > 32+sz or i+length > len(p):
            raise ValueError('invalid load command')
        if cmd in (0x24,0x32):
            if cmd == 0x32 and struct.unpack_from('<I', p,i+8)[0] != 1:
                raise ValueError('not macOS')
            version=struct.unpack_from('<I',p,i+(12 if cmd==0x32 else 8))[0]
            mins.append((version>>16,(version>>8)&255,version&255))
        if cmd in (0x22, 0x80000022): # LC_DYLD_INFO[_ONLY]
            if length != 48:
                raise ValueError('invalid dyld info command')
            fields = struct.unpack_from('<10I', p, i+8)
            # ordinary and lazy bindings, not the weak-definition coalescing stream
            for offset, size in (fields[2:4], fields[6:8]):
                if offset+size > len(p):
                    raise ValueError('invalid dyld bind stream')
                if size:
                    bind_streams.append(p[offset:offset+size])
        if cmd == 0x80000034: # LC_DYLD_CHAINED_FIXUPS unavailable on High Sierra
            raise ValueError('uses chained fixups unsupported by High Sierra dyld')
        if cmd == 2:
            tables.append(struct.unpack_from('<IIII',p,i+8))
        if cmd in (0xc, 0x80000018, 0x8000001f, 0x80000023):
            name_offset=struct.unpack_from('<I',p,i+8)[0]
            deps.append(p[i+name_offset:i+length].split(b'\0')[0].decode())
        i += length
    if i != 32+sz or len(mins)!=1 or not (mins[0] <= (10,13,6)) or len(tables)!=1:
        raise ValueError(f'wrong macOS floor or missing import metadata: {mins}')
    sol,n,st,ss=tables[0]
    if sol+n*16>len(p) or st+ss>len(p):
        raise ValueError('invalid symbol table')
    # Known unavailable imports from prior ports and upstream host audit. A full
    # device smoke is still required: a list of symbols does not prove execution.
    forbidden={'_aligned_alloc','_kSecUseDataProtectionKeychain','_posix_spawn_file_actions_addchdir_np','_AudioHardwareDestroyProcessTap',
               '_AudioHardwareCreateProcessTap','_SecTrustEvaluateWithError','____chkstk_darwin'}
    bad=[]
    for j in range(n):
        ix,t,sect,desc,value=struct.unpack_from('<IBBHQ',p,sol+16*j)
        if t & 0x01 and not(t & 0xee) and ix and not(desc & 0x40):
            if ix>=ss: raise ValueError('invalid symbol string index')
            sym=p[st+ix:p.index(b'\0',st+ix,st+ss)].decode(errors='replace')
            if sym in forbidden: bad.append(sym)
    # Do not rely solely on nlist: ld may strip symbols that are still present
    # in dyld's normal/lazy binding programs. Parse every symbol-setting opcode.
    for stream in bind_streams:
        for sym, weak in bound_symbols(stream):
            if sym in forbidden and (not weak or sym == '_kSecUseDataProtectionKeychain'):
                bad.append(sym)
    bad = sorted(set(bad))
    print(f'{path.name}: x86_64, macOS {".".join(map(str,mins[0]))}; dylibs={deps}; forbidden strong imports={bad}')
    if bad: raise ValueError('requires unavailable symbols: '+', '.join(bad))
    if any(not x.startswith(('/usr/lib/','/System/Library/')) for x in deps):
        raise ValueError('unbundled non-system dylib dependency')

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('files',nargs='+',type=pathlib.Path);args=ap.parse_args()
    for path in args.files:
        try: verify(path)
        except (ValueError,struct.error,OSError) as exc: sys.exit(f'{path}: {exc}')
