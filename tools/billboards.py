"""Encode the variation's WHERES BEACH and Free Play billboards for the Out Run sprite board."""
import struct

# Absolute byte offsets in the logical four-lane region. The board selects a
# 256 KiB bank and indexes 32-bit words inside that bank. Rows are 4 bpp.
BASES = (0x60000, 0x3d000, 0x5ec40, 0x3e748)
SIZES = ((120, 73), (64, 36), (32, 18), (24, 9), (16, 4))
LANES = ('mpr-10371.9', 'mpr-10373.10', 'mpr-10375.11', 'mpr-10377.12')


def _encode(source, main, sizes, tables, addresses):
    """Validate the descriptors and encode parallel columns of indexed pixels."""
    streams = [bytearray() for _ in tables]
    groups = source.read_text(encoding='ascii').strip().split('\n\n')
    for level, ((width, height), group) in enumerate(zip(sizes, groups, strict=True)):
        rows = group.splitlines()
        if len(rows) != height:
            raise ValueError(f'wrong billboard height at level {level}')
        for side, table in enumerate(tables):
            bank, offset = divmod(addresses[side][level], 0x40000)
            fields = struct.unpack_from('>5H', main, table+10*level)
            if fields != (width, height-1, width//8, bank, offset//4):
                raise ValueError(f'billboard descriptor {level}, side {side}')
        for row in rows:
            for target, line in zip(streams, row.split(), strict=True):
                if (len(line) != width or line[:2] != '..' or line[-2:] != '..'
                        or set(line) - set('.123456789abcde')):
                    raise ValueError(f'bad billboard pixels at level {level}')
                # Stop in both scan directions. Keep the transparent margins.
                target.extend(bytes.fromhex('0f'+line[2:-2].replace('.', '0')+'f0'))
    return tuple(bytes(s) for s in streams)


def encode(source, main):
    coast = _encode(source, main, SIZES, (0x1046a, 0x3f800),
                    [[base+offset for offset in (0, 4380, 5532, 5820, 5928)]
                     for base in BASES[:2]])
    arcade, = _encode(source.with_name('freeplay.pixels'), main,
                     ((120,80), (64,40), (32,20), (24,10), (16,5)), (0x3f840,),
                     ((BASES[2], BASES[3], 0x3ec48, 0x3ed88, 0x3ee00),))
    return (*coast, arcade[:4800], arcade[4800:])


def apply(original, streams):
    """Only the lower four graphics sockets contain the approved spans."""
    chips = {}
    for lane, name in enumerate(LANES):
        data = bytearray(original[name])
        if len(data) != 0x20000:
            raise ValueError(name)
        for base, stream in zip(BASES, streams, strict=True):
            # MAME loads the four physical bytes as a little-endian word.
            part = stream[3-lane::4]
            start = base//4
            end = start+len(part)
            if end > len(data) or (base != BASES[0] and data[start:end] != b'\xff'*len(part)):
                raise ValueError(f'occupied billboard storage in {name}')
            data[start:end] = part
        chips[name] = bytes(data)
    for base, stream in zip(BASES, streams, strict=True):
        check = bytearray(len(stream))
        for lane, name in enumerate(LANES):
            check[3-lane::4] = chips[name][base//4:(base+len(stream))//4]
        if check != stream:
            raise ValueError('billboard lane order')
    return chips


# Stage 1 has two separate scenery runs. The pattern reader walks
# backwards and the road event can end before the first record is used.
BEACH_BOARDS = (0x3b4e0, 0x3b518, 0x3b560, 0x3b590, 0x3b5c8, 0x3b600, 0x3b630)


# The fixed grid uses 16-byte records. Keep both faces unflipped.
START_PAIRS = {0x2bb0: 12, 0x2bf0: 36, 0x2c30: 89}


def validate_placements(main):
    """Check every Rev B scenery pattern, including the mixed left-side set."""
    # Check the course lists as well as the individual sprite slots.
    uses = []
    for row in range(5):
        for branch in range(row+1):
            slot = 8*row+branch
            road = main[0xe49c+slot]
            record, = struct.unpack_from('>I', main, 0xe528+4*road)
            event, = struct.unpack_from('>I', main, record+0x20)
            while struct.unpack_from('>H', main, event)[0] < 0x7fff:
                pattern = main[event+3]
                if pattern in (0x72, 0x81):
                    uses.append((slot, event, pattern))
                event += 4
    if uses != [(0, 0x1deb6, 0x81), (0, 0x1df06, 0x72)]:
        raise ValueError(f'unexpected Free Play events: {uses}')
    found = set()
    for pattern in range(230):
        base, = struct.unpack_from('>I', main, 0x1a43c+4*pattern)
        last, = struct.unpack_from('>H', main, base+2)
        for pos in range(base+4, base+5+last, 8):
            sprite, palette = main[pos+5], main[pos+7]
            if pattern in (0x72, 0x81) and sprite == 9:
                raise ValueError(f"blue sign at {pos:x}")
            if sprite in (0x06, 0x23, 0x2a) or palette in (0x50, 0x6c):
                x, = struct.unpack_from('b', main, pos+1)
                found.add((pattern, pos, x, sprite, palette))
    expected = {(0x17, 0x38dcc, -23, 0x23, 0x50),
                 (0x18, 0x38e20, -23, 0x23, 0x50),
                 (0x33, 0x39668,  23, 0x2a, 0x50),
                 (0x81, 0x3bd04,  23, 0x06, 0x6c)}
    expected.update((0x72, pos, 23, 6, 0x6c) for pos in BEACH_BOARDS)
    if found != expected:
        raise ValueError(f'unexpected billboard or palette use: {found}')
    grid = {base+16*side: (offset, depth) for base,depth in START_PAIRS.items()
            for side,offset in enumerate((-336,336))}
    for source in (0x2b6e, 0x2fb0):
        count, = struct.unpack_from('>H', main, source)
        for pos in range(source+2,source+2+16*count,16):
            if pos in grid:
                offset, depth = grid.pop(pos)
                if main[pos:pos+16] != struct.pack('>3Hh2HI', 0x9408, 0x076c, 0x18,
                                                   offset, 0, depth, 0x4048):
                    raise ValueError(f'bad start sign at {pos:x}')
                continue
            index, = struct.unpack_from('>H', main, pos+4)
            if index in (0x18, 0x8c, 0xa8) or main[pos+3] in (0x50, 0x6c):
                raise ValueError('billboard slot used by fixed scenery')
    if grid:
        raise ValueError('missing start signs')
