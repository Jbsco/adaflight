if request.IsInit:
    regs = {}
elif request.IsRead:
    request.Value = 0x80000000 if request.Offset == 0x10 else regs.get(request.Offset, 0)
elif request.IsWrite:
    regs[request.Offset] = request.Value
