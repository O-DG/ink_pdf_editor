"""Checks inv/com lines for argument registers that are overwritten before use.

The macros store stack arguments first (through rax), then load rcx, rdx, r8, r9.
"""
import glob, os, re, sys
ORDER = [{'rcx', 'ecx'}, {'rdx', 'edx'}, {'r8', 'r8d'}, {'r9', 'r9d'}]
RAX = {'rax', 'eax'}
bad = 0
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src')
for f in sorted(glob.glob(os.path.join(root, '*.s'))):
    for n, line in enumerate(open(f, encoding='utf-8'), 1):
        m = re.match(r'\s*(?:\d+:)?\s*(inv|com)\s+(.*)', line.split(' #')[0])
        if not m or '\\' in line:
            continue
        a = [x.strip().strip('"') for x in re.findall(r'"[^"]*"|[^,]+|(?<=,)(?=,)', m[2])]
        a = a[1:] if m[1] == 'inv' else [a[0]] + a[2:]
        regs = [set(re.findall(r'\b(?:r\d+d?|[er][a-d]x|[er][sd]i)\b', x)) for x in a]
        clob = False                      # has a stack argument gone through rax?
        for i in range(4, len(a)):
            if clob and regs[i] & RAX:
                print(f'{os.path.basename(f)}:{n}: rax lost before stack argument: {line.strip()}'); bad = 1
            if a[i][:1] in '+_[d':
                clob = True
        for i in range(min(4, len(a))):
            lost = set().union(*(ORDER[j] for j in range(i) if a[j] not in ORDER[j])) | (RAX if clob else set())
            if regs[i] & lost:
                print(f'{os.path.basename(f)}:{n}: {regs[i] & lost} lost: {line.strip()}'); bad = 1
sys.exit(bad)
