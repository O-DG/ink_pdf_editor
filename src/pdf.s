# ============================================================================
#  pdf.s - arenas, error unwinding, PDF lexer, object index, stream filters
#
#  Register contract of the small helpers (lex, skipval, dget, resolve, ...):
#  rbx rdi rbp r12-r15 are preserved; rsi is the cursor where documented and
#  preserved otherwise; everything else may be clobbered.
#  Every parsed buffer ends with an 0xFE"INKEOF"0xFE sentinel, so the lexer can
#  never walk past it. Anything nastier is caught by the vectored handler below.
# ============================================================================
.text
text_start:

# ---- guarded calls -----------------------------------------------------------
# guard: rax = function, rcx/rdx/r8 = args. Returns the function's rax, or 0 with
# [errcode] set when the callee THROWs or faults while parsing a broken file.
PROC guard
 mov [rip+errsp],rsp
 mov [rip+errbp],rbp
 mov dword ptr [rip+errcode],0
 mov dword ptr [rip+inguard],1
 call rax
guard_out:
 mov dword ptr [rip+inguard],0
 LEAVE_
throw:                     # ecx = error code
 mov [rip+errcode],ecx
 mov rsp,[rip+errsp]
 mov rbp,[rip+errbp]
 xor eax,eax
 jmp guard_out
throw_av:
 mov ecx,E_STRUCT
 jmp throw

# vectored exception handler: an access violation inside guarded parser code
# becomes a THROW instead of a crash
veh:
 mov rax,[rcx]
 cmp dword ptr [rax],0xC0000005
 jne 2f
 cmp dword ptr [rip+inguard],0
 je 2f
 mov edx,dword ptr gs:[0x48]
 cmp edx,[rip+uithread]
 jne 2f
 mov rdx,[rcx+8]
 mov r8,[rdx+0xF8]
 lea r9,[rip+text_start]
 cmp r8,r9
 jb 2f
 lea r9,[rip+text_end]
 cmp r8,r9
 jae 2f
 lea r9,[rip+throw_av]
 mov [rdx+0xF8],r9
 or eax,-1
 ret
2: xor eax,eax
 ret

# ---- arenas: {base, cur, commitEnd}, 4 GB reserved each, committed on demand --
PROC arena_init            # rcx = arena
 mov rbx,rcx
 mov rdx,0x100000000
 inv VirtualAlloc,0,rdx,0x2000,4
 mov [rbx],rax
 mov [rbx+8],rax
 mov [rbx+16],rax
 LEAVE_
PROC arena_reset           # rcx = arena
 mov rbx,rcx
 mov rdx,[rbx+16]
 sub rdx,[rbx]
 jz 2f
 inv VirtualFree,[rbx],rdx,0x4000
2: mov rax,[rbx]
 mov [rbx+8],rax
 mov [rbx+16],rax
 LEAVE_
PROC arena_ensure          # rcx = arena, rdx = bytes needed past cur
 mov rbx,rcx
 mov rsi,[rbx+8]
 add rsi,rdx
 cmp rsi,[rbx+16]
 jbe 3f
 mov rdx,rsi
 sub rdx,[rbx+16]
 add rdx,0x1FFFFF
 and rdx,-0x100000
 mov rdi,rdx
 inv VirtualAlloc,[rbx+16],rdx,0x1000,4
 test rax,rax
 jnz 2f
 THROW E_MEMORY
2: add [rbx+16],rdi
3: LEAVE_
PROC aalloc                # rcx = bytes -> rax = zeroed memory in current arena
 lea rsi,[rcx+15]
 and rsi,-16
 mov rbx,[rip+curarena]
 inv arena_ensure,rbx,rsi
 mov rax,[rbx+8]
 add [rbx+8],rsi
 LEAVE_

# ---- document buffer ---------------------------------------------------------
PROC doc_ensure            # rcx = bytes needed past [wp]
 mov rsi,[rip+wp]
 add rsi,rcx
 cmp rsi,[rip+doccommit]
 jbe 3f
 mov rdx,rsi
 sub rdx,[rip+doccommit]
 add rdx,0x1FFFFF
 and rdx,-0x100000
 mov rdi,rdx
 inv VirtualAlloc,[rip+doccommit],rdx,0x1000,4
 test rax,rax
 jnz 2f
 cmp dword ptr [rip+inguard],0
 je 3f
 THROW E_MEMORY
2: add [rip+doccommit],rdi
 mov eax,1
3: LEAVE_
seal_doc:                  # write the sentinel behind the document
 mov rax,[rip+docbuf]
 add rax,[rip+doclen]
 mov byte ptr [rax],10
 mov rcx,MAGICQ
 mov [rax+1],rcx
 mov dword ptr [rax+9],0x20202020
 ret

# ---- writer: everything appends at [wp] --------------------------------------
wmem:                      # rdx = ptr, rcx = len
 push rsi
 push rdi
 push rbx
 mov rsi,rdx
 mov rbx,rcx
 add rcx,64
 call doc_ensure
 mov rdi,[rip+wp]
 mov rcx,rbx
 rep movsb
 mov [rip+wp],rdi
 pop rbx
 pop rdi
 pop rsi
 ret
wstr:                      # rdx = asciz
 mov rcx,rdx
2: cmp byte ptr [rcx],0
 je 3f
 inc rcx
 jmp 2b
3: sub rcx,rdx
 jmp wmem
wint:                      # rax = signed integer
 lea r10,[rip+numbuf+40]
 xor r9d,r9d
 test rax,rax
 jns 2f
 neg rax
 inc r9d
2: mov r8d,10
3: xor edx,edx
 div r8
 add dl,'0'
 dec r10
 mov [r10],dl
 test rax,rax
 jnz 3b
 test r9d,r9d
 jz 4f
 dec r10
 mov byte ptr [r10],'-'
4: lea rcx,[rip+numbuf+40]
 sub rcx,r10
 mov rdx,r10
 jmp wmem
wref:                      # eax = object number -> "n 0 R "
 call wint
 WS " 0 R "
 ret
wnum:                      # xmm0 = real, followed by a space
 mulsd xmm0,[rip+c10000]
 cvtsd2si rax,xmm0
 lea r10,[rip+numbuf+40]
 mov byte ptr [r10],' '
 xor r9d,r9d
 test rax,rax
 jns 2f
 neg rax
 inc r9d
2: mov r8d,10
 xor r11d,r11d             # nonzero once a fractional digit was printed
 mov ecx,4
3: xor edx,edx
 div r8
 or r11d,edx
 jz 4f
 add dl,'0'
 dec r10
 mov [r10],dl
4: dec ecx
 jnz 3b
 test r11d,r11d
 jz 5f
 dec r10
 mov byte ptr [r10],'.'
5: xor edx,edx
 div r8
 add dl,'0'
 dec r10
 mov [r10],dl
 test rax,rax
 jnz 5b
 test r9d,r9d
 jz 6f
 dec r10
 mov byte ptr [r10],'-'
6: lea rcx,[rip+numbuf+41]
 sub rcx,r10
 mov rdx,r10
 jmp wmem
whex4:                     # eax = 16-bit value as 4 hex digits
 lea rdx,[rip+numbuf]
 lea r8,[rip+hexdig]
 mov ecx,4
2: rol ax,4
 movzx r9d,al
 and r9d,15
 mov r9b,[r8+r9]
 mov [rdx],r9b
 inc rdx
 dec ecx
 jnz 2b
 lea rdx,[rip+numbuf]
 mov ecx,4
 jmp wmem
whex2:                     # al = byte as 2 hex digits
 lea rdx,[rip+numbuf]
 lea r8,[rip+hexdig]
 movzx eax,al
 mov ecx,eax
 shr ecx,4
 and eax,15
 mov cl,[r8+rcx]
 mov al,[r8+rax]
 mov [rdx],cl
 mov [rdx+1],al
 mov ecx,2
 jmp wmem

# ---- lexer -------------------------------------------------------------------
.macro CHKEOF lbl          # al = [rsi]; jump when the sentinel starts here
 cmp al,0xFE
 jne .Lne\@
 mov r8,MAGICQ
 cmp [rsi],r8
 je \lbl
.Lne\@:
.endm
skipws:                    # rsi -> first significant character (also in al)
 lea r11,[rip+ctab]
2: movzx eax,byte ptr [rsi]
 test byte ptr [r11+rax],1
 jz 3f
 inc rsi
 jmp 2b
3: cmp al,0x25             # comment
 jne 5f
4: inc rsi
 movzx eax,byte ptr [rsi]
 cmp al,10
 je 2b
 cmp al,13
 je 2b
 CHKEOF 5f
 jmp 4b
5: ret
# lex: rsi cursor -> eax type, rdx token start, rcx length, rsi behind the token
#      numbers also give xmm0 (real) and r8 (integer)
lex:
 call skipws
 mov rdx,rsi
 cmp al,'/'
 je .Llx_name
 cmp al,'('
 je .Llx_str
 cmp al,'<'
 je .Llx_lt
 cmp al,'>'
 je .Llx_gt
 cmp al,'['
 je .Llx_lbr
 cmp al,']'
 je .Llx_rbr
 cmp al,'0'
 jb 2f
 cmp al,'9'
 jbe .Llx_num
2: cmp al,'.'
 je .Llx_num
 cmp al,'-'
 je .Llx_num
 cmp al,'+'
 je .Llx_num
 CHKEOF .Llx_eof
 call lexreg
 test rcx,rcx
 jnz 3f
 inc rsi
 inc ecx
3: mov eax,T_KEY
 ret
.Llx_eof:
 xor eax,eax
 xor ecx,ecx
 ret
.Llx_name:
 inc rsi
 inc rdx
 call lexreg
 mov eax,T_NAME
 ret
lexreg:                    # scan regular characters; rcx = count from rdx
 movzx eax,byte ptr [rsi]
 test byte ptr [r11+rax],3
 jnz 5f
 CHKEOF 5f
 inc rsi
 jmp lexreg
5: mov rcx,rsi
 sub rcx,rdx
 ret
.Llx_lbr:
 inc rsi
 mov ecx,1
 mov eax,T_LBR
 ret
.Llx_rbr:
 inc rsi
 mov ecx,1
 mov eax,T_RBR
 ret
.Llx_gt:
 inc rsi
 mov ecx,1
 mov eax,T_KEY
 cmp byte ptr [rsi],'>'
 jne 2f
 inc rsi
 inc ecx
 mov eax,T_EDICT
2: ret
.Llx_lt:
 inc rsi
 cmp byte ptr [rsi],'<'
 jne 2f
 inc rsi
 mov ecx,2
 mov eax,T_DICT
 ret
2: inc rdx
3: movzx eax,byte ptr [rsi]
 cmp al,'>'
 je 4f
 CHKEOF 5f
 inc rsi
 jmp 3b
4: mov rcx,rsi
 sub rcx,rdx
 inc rsi
 mov eax,T_HEX
 ret
5: mov rcx,rsi
 sub rcx,rdx
 mov eax,T_HEX
 ret
.Llx_str:
 inc rsi
 inc rdx
 mov ecx,1
3: movzx eax,byte ptr [rsi]
 cmp al,0x5C               # backslash
 je 6f
 cmp al,'('
 je 7f
 cmp al,')'
 je 8f
 CHKEOF 5f
 inc rsi
 jmp 3b
6: add rsi,2
 jmp 3b
7: inc ecx
 inc rsi
 jmp 3b
8: inc rsi
 dec ecx
 jnz 3b
 lea rcx,[rsi-1]
 sub rcx,rdx
 mov eax,T_STR
 ret
5: mov rcx,rsi
 sub rcx,rdx
 mov eax,T_STR
 ret
.Llx_num:
 xor r8d,r8d               # mantissa
 xor r9d,r9d               # fraction digits
 xor r10d,r10d             # bit0 negative, bit1 seen '.'
 xor ecx,ecx               # digits kept
3: movzx eax,byte ptr [rsi]
 cmp al,'0'
 jb 4f
 cmp al,'9'
 ja 7f
 inc rsi
 cmp ecx,17
 jae 3b
 inc ecx
 sub eax,'0'
 lea r8,[r8+r8*4]
 lea r8,[rax+r8*2]
 test r10d,2
 jz 3b
 inc r9d
 jmp 3b
4: cmp al,'.'
 jne 5f
 test r10d,2
 jnz 7f
 or r10d,2
 inc rsi
 jmp 3b
5: cmp al,'-'
 jne 6f
 inc rsi
 test ecx,ecx
 jnz 3b
 or r10d,1
 jmp 3b
6: cmp al,'+'
 jne 7f
 inc rsi
 jmp 3b
7: cmp rsi,rdx             # always make progress
 jne 8f
 inc rsi
8: cvtsi2sd xmm0,r8
 lea rax,[rip+pow10]
 divsd xmm0,[rax+r9*8]
 test r10d,1
 jz 9f
 xorpd xmm1,xmm1
 subsd xmm1,xmm0
 movapd xmm0,xmm1
9: cvttsd2si r8,xmm0
 mov rcx,rsi
 sub rcx,rdx
 mov eax,T_NUM
 ret

# skipval: rsi at a value -> rsi behind it (nested containers, "n g R"); eax=0 on EOF, or when
#          the object ends (another begins) inside a container that was never closed
skipval:
 call lex
 cmp eax,T_LBR
 je 2f
 cmp eax,T_DICT
 je 2f
 cmp eax,T_NUM
 je 5f
 ret
2: push rbx
 mov ebx,1
3: BZ_BEAT
 call lex
 test eax,eax
 jz 4f
 cmp eax,T_LBR
 je 6f
 cmp eax,T_DICT
 je 6f
 cmp eax,T_RBR
 je 7f
 cmp eax,T_EDICT
 je 7f
 cmp eax,T_KEY
 jne 3b
 mov eax,[rdx]
 cmp rcx,6
 je 9f
 cmp rcx,3
 jne 3b
 and eax,0xFFFFFF
 cmp eax,0x6A626F          # "obj"
 jne 3b
 jmp 12f
9: cmp eax,0x6F646E65      # "endo" "bj"
 jne 3b
 cmp word ptr [rdx+4],0x6A62
 jne 3b
12: xor eax,eax
 pop rbx
 ret
7: dec ebx
 jnz 3b
4: pop rbx
 ret
6: inc ebx
 jmp 3b
5: push rsi                # maybe an indirect reference
 mov rsi,rdx
 call isref
 test eax,eax
 jz 8f
 add rsp,8
 ret
8: pop rsi
 mov eax,1
 ret
# isref: rsi at a value. "n g R" -> eax = n (nonzero), r9 = g, rsi behind; else eax = 0
isref:
 push rbx
 push rsi
 call lex
 cmp eax,T_NUM
 jne 3f
 mov rbx,r8
 call skipws
 sub al,'0'
 cmp al,9
 ja 3f
 call lex
 cmp eax,T_NUM
 jne 3f
 push r8
 call skipws
 pop r9
 cmp al,'R'
 jne 3f
 movzx eax,byte ptr [rsi+1]
 test byte ptr [r11+rax],3
 jz 3f
 inc rsi
 mov eax,ebx
 add rsp,8
 pop rbx
 ret
3: pop rsi
 pop rbx
 xor eax,eax
 ret
# resolve: rax = value pointer (or 0) -> rax = pointer to the direct value or 0.
# [resnum] = object number of the last hop, 0 when the value was direct or is missing
resolve:
 mov dword ptr [rip+resnum],0
 test rax,rax
 jz 5f
 push rsi
 push rdi
 mov edi,16
2: mov rsi,rax
 push rax
 call isref
 pop rcx
 test eax,eax
 jz 4f
 mov [rip+resnum],eax
 cmp eax,MAXOBJ
 jae 3f
 shl rax,4
 add rax,[rip+objtab]
 mov rax,[rax]
 test rax,rax
 jz 3f
 dec edi
 jnz 2b
3: xor eax,eax
 mov [rip+resnum],eax      # (the number of a missing object may lie beyond every table)
 pop rdi
 pop rsi
 ret
4: mov rax,rcx
 pop rdi
 pop rsi
5: ret
# dget: rax = dict value (may be a reference or 0), rdx = key -> rax = raw value or 0
dget:
 push rsi
 push rbx
 mov rbx,rdx
 call resolve
 test rax,rax
 jz 4f
 mov rsi,rax
 call lex
 cmp eax,T_DICT
 jne 3f
2: call lex
 cmp eax,T_NAME
 jne 5f
 mov r8,rbx
 call nameq
 je 6f
 call skipval
 test eax,eax
 jnz 2b
3: xor eax,eax
4: pop rbx
 pop rsi
 ret
5: test eax,eax
 jz 3b
 cmp eax,T_EDICT
 je 3b
 jmp 2b
6: call skipws
 mov rax,rsi
 pop rbx
 pop rsi
 ret
# nameq: token rdx/rcx against asciz r8 -> ZF set when equal (rdx, rcx kept)
nameq:
 xor r9d,r9d
2: cmp r9,rcx
 je 3f
 mov al,[r8+r9]
 test al,al
 jz 4f
 cmp al,[rdx+r9]
 jne 4f
 inc r9
 jmp 2b
3: cmp byte ptr [r8+r9],0
 ret
4: or eax,1                # clears ZF
 ret
# nameis: rax = value pointer (or 0), rdx = asciz -> ZF set when it is that name
nameis:
 test rax,rax
 jz 4b
 push rsi
 push rdx
 mov rsi,rax
 call lex
 pop r8
 pop rsi
 cmp eax,T_NAME
 jne 4b
 jmp nameq
# getnum: rax = value (or 0) -> eax = 1, xmm0, r8 when a number; else 0 (xmm0 = 0)
getnum:
 call resolve
 test rax,rax
 jz 3f
 push rsi
 mov rsi,rax
 call lex
 pop rsi
 cmp eax,T_NUM
 je 2f
3: xor eax,eax
 xor r8d,r8d
 xorpd xmm0,xmm0
2: ret
# getnums: rax = array value, rcx = double*, edx = max -> eax = count stored
getnums:
 push rsi
 push rdi
 push rbx
 push r12
 mov rdi,rcx
 mov r12d,edx
 xor ebx,ebx
 call resolve
 test rax,rax
 jz 3f
 mov rsi,rax
 call lex
 cmp eax,T_LBR
 jne 3f
2: cmp ebx,r12d
 jae 3f
 call skipws
 cmp al,']'
 je 3f
 mov rax,rsi
 call getnum
 test eax,eax
 jz 3f
 movsd [rdi+rbx*8],xmm0
 inc ebx
 call skipval
 test eax,eax
 jnz 2b
3: mov eax,ebx
 pop r12
 pop rbx
 pop rdi
 pop rsi
 ret

# ---- streams -----------------------------------------------------------------
# strm: rax = dict value -> eax = 1, rdx = raw data, rcx = length; else eax = 0
strm:
 push rsi
 push rbx
 push rdi
 push r12
 call resolve
 mov rbx,rax
 test rax,rax
 jz .Lst_no
 mov rsi,rax
 call skipval
 call lex
 cmp eax,T_KEY
 jne .Lst_no
 lea r8,[rip+k_stream]
 call nameq
 jne .Lst_no
2: cmp byte ptr [rsi],' '
 jne 3f
 inc rsi
 jmp 2b
3: cmp byte ptr [rsi],13
 jne 4f
 inc rsi
4: cmp byte ptr [rsi],10
 jne 5f
 inc rsi
5: mov rdi,rsi
 mov rax,rbx
 DGET Length
 call getnum
 test eax,eax
 jz 6f
 mov r12,r8
 mov rax,[rip+docbuf]
 add rax,[rip+doclen]
 sub rax,rdi
 cmp r12,rax
 ja 6f
 lea rsi,[rdi+r12]
 call skipws
 mov rax,0x6165727473646E65  # "endstrea"
 cmp [rsi],rax
 je .Lst_ok
6: mov rsi,rdi             # missing or wrong /Length: look for the keyword
 mov rcx,[rip+docbuf]
 add rcx,[rip+doclen]
 mov rax,0x6165727473646E65
7: cmp rsi,rcx
 jae 8f
 cmp [rsi],rax
 je 8f
 inc rsi
 test esi,0xFFFFF
 jnz 7b
 call bz_beat
 jmp 7b
8: cmp rsi,rcx
 cmova rsi,rcx
 cmp rsi,rdi
 je 9f
 cmp byte ptr [rsi-1],10
 jne 9f
 dec rsi
 cmp rsi,rdi
 je 9f
 cmp byte ptr [rsi-1],13
 jne 9f
 dec rsi
9: mov r12,rsi
 sub r12,rdi
.Lst_ok:
 mov rdx,rdi
 mov rcx,r12
 mov eax,1
 jmp .Lst_ret
.Lst_no:
 xor eax,eax
.Lst_ret:
 pop r12
 pop rdi
 pop rbx
 pop rsi
 ret

# decode: rcx = stream dict -> rax = decoded data (sentinel terminated), rdx = length
PROC decode,16
 LOC _fi,0                 # which filter of the list
 LOC _parm,8               # /DecodeParms: a dictionary, or one for each filter
 mov rax,rcx
 call resolve
 mov r12,rax
 call strm
 test eax,eax
 jnz 2f
 THROW E_STRUCT
2: mov rsi,rdx             # current data
 mov rdi,rcx               # current length
 xor r13d,r13d             # r13 = data already lives in the arena
 mov dword ptr [rbp+_fi],r13d
 mov rax,r12
 DGETR DecodeParms
 mov [rbp+_parm],rax
 mov rax,r12
 DGETR Filter
 test rax,rax
 jz .Ldc_done
 mov r14,rsi               # r14 = data while rsi walks the filter list
 mov rsi,rax
 call lex
 mov r15d,eax
 cmp eax,T_NAME
 je 5f
4: call lex
 cmp eax,T_NAME
 jne 7f
5:
 lea r8,[rip+k_FlateDecode]
 call nameq
 je .Ldc_fl
 lea r8,[rip+k_Fl]
 call nameq
 je .Ldc_fl
 lea r8,[rip+k_LZWDecode]
 call nameq
 je .Ldc_lz
 lea r8,[rip+k_LZW]
 call nameq
 je .Ldc_lz
 lea r8,[rip+k_ASCII85Decode]
 call nameq
 je .Ldc_85
 lea r8,[rip+k_A85]
 call nameq
 je .Ldc_85
 lea r8,[rip+k_ASCIIHexDecode]
 call nameq
 je .Ldc_hx
 lea r8,[rip+k_AHx]
 call nameq
 je .Ldc_hx
 lea r8,[rip+k_RunLengthDecode]
 call nameq
 je .Ldc_rl
 lea r8,[rip+k_RL]
 call nameq
 je .Ldc_rl
 THROW E_FILTER
.Ldc_85:
 inv a85,r14,rdi
 jmp 6f
.Ldc_hx:
 inv ahx,r14,rdi
 jmp 6f
.Ldc_rl:
 inv unrl,r14,rdi
 jmp 6f
.Ldc_fl:
 inv inflate,r14,rdi
 mov r14,rax
 mov rdi,rdx
 call .Ldc_parm
 jmp 55f
.Ldc_lz:
 call .Ldc_parm
 DGET EarlyChange
 call getnum
 test eax,eax
 jnz 51f
 mov r8d,1
51: inv unlzw,r14,rdi,r8
 mov r14,rax
 mov rdi,rdx
 mov rax,rbx
55: inv unpred,r14,rdi,rax
6: mov r14,rax
 mov rdi,rdx
 mov r13d,1
 inc dword ptr [rbp+_fi]
 cmp r15d,T_LBR
 je 4b
7: mov rsi,r14
.Ldc_done:
 test r13d,r13d
 jnz 9f
 lea rcx,[rdi+32]
 call aalloc
 mov rbx,rax
 mov r12,rdi
 mov rcx,rdi
 mov rdi,rax
 rep movsb
 mov rsi,rbx
 mov rdi,r12
9: mov byte ptr [rsi+rdi],10
 mov rax,MAGICQ
 mov [rsi+rdi+1],rax
 mov rax,rsi
 mov rdx,rdi
 LEAVE_
.Ldc_parm:                 # -> rax = rbx = the parameters of the current filter, or 0
 push rsi
 push rsi
 mov rsi,[rbp+_parm]
 test rsi,rsi
 jz .Ldc_pno
 call skipws
 cmp al,'['
 jne .Ldc_pok
 inc rsi
 mov ebx,[rbp+_fi]
.Ldc_pskip:
 call skipws
 cmp al,']'
 je .Ldc_pno
 dec ebx
 js .Ldc_pok
 call skipval
 test eax,eax
 jnz .Ldc_pskip
.Ldc_pno:
 xor esi,esi
.Ldc_pok:
 mov rax,rsi
 call resolve
 mov rbx,rax
 pop rsi
 pop rsi
 ret

# room for \n more bytes at rdi, the end of the output that grows in arena r14
.macro ROOM n
 lea rax,[rdi+\n]
 cmp rax,[r14+16]
 jb .Lrm\@
 mov [r14+8],rdi
 inv arena_ensure,r14,0x100000
.Lrm\@:
.endm
grown:                     # rbx = start, rdi = end of that output -> rax, rdx; the arena goes on behind it
 mov rax,rbx
 mov rdx,rdi
 sub rdx,rax
 lea rcx,[rdi+31]
 and rcx,-16
 mov [r14+8],rcx
 ret
PROC unrl                  # RunLengthDecode: rcx src, rdx len -> rax, rdx
 mov rsi,rcx
 lea r12,[rcx+rdx]
 mov r14,[rip+curarena]
 mov rdi,[r14+8]
 mov rbx,rdi
2: ROOM 0x200
 cmp rsi,r12
 jae 5f
 movzx ecx,byte ptr [rsi]
 inc rsi
 cmp ecx,128
 je 5f
 ja 3f
 inc ecx                   # that many bytes as they are
 mov rax,r12
 sub rax,rsi
 cmp rcx,rax
 cmova rcx,rax
 rep movsb
 jmp 2b
3: cmp rsi,r12             # one byte many times
 jae 5f
 mov al,[rsi]
 inc rsi
 neg ecx
 add ecx,257
 rep stosb
 jmp 2b
5: call grown
 LEAVE_
# unlzw: rcx src, rdx len, r8d = /EarlyChange -> rax, rdx. Entry n of the table (in tlit) is
#  {where it was written first, length}: the text of a new code is the one of the code before
#  and the byte that follows it in the output
PROC unlzw,32
 LOC _early,0
 LOC _len,8
 LOC _word,16
 LOC _have,24
 mov rsi,rcx
 lea r12,[rcx+rdx]
 mov [rbp+_early],r8d
 mov r14,[rip+curarena]
 mov rdi,[r14+8]
 mov rbx,rdi
 xor r10d,r10d             # bits read
 xor r11d,r11d             # how many are left
.Llz_clear:
 mov r15d,9                # width of a code
 mov r13d,258              # next free code
 xor r9d,r9d               # length of the text before, 0 = none
.Llz_next:
 mov [rbp+_len],r9
 mov [rbp+_word],r10
 mov [rbp+_have],r11
 ROOM 0x1400
 mov r9,[rbp+_len]
 mov r10,[rbp+_word]
 mov r11,[rbp+_have]
2: cmp r11d,r15d
 jae 3f
 cmp rsi,r12
 jae .Llz_end
 shl r10d,8
 movzx eax,byte ptr [rsi]
 inc rsi
 or r10d,eax
 add r11d,8
 jmp 2b
3: mov ecx,r11d
 sub ecx,r15d
 mov r11d,ecx
 mov eax,r10d
 shr eax,cl
 mov ecx,r15d
 mov edx,1
 shl edx,cl
 dec edx
 and eax,edx
 cmp eax,256
 je .Llz_clear
 cmp eax,257
 je .Llz_end
 lea r8,[rip+tlit]
 test r9d,r9d
 jz 4f
 cmp r13d,4096
 jae 4f
 mov ecx,r13d              # a new code
 shl ecx,4
 mov rdx,rdi
 sub rdx,r9
 mov [r8+rcx],rdx
 inc r9d
 mov [r8+rcx+8],r9d
 inc r13d
4: mov rdx,rdi             # rdx = where this text begins
 cmp eax,256
 jae 5f
 mov [rdi],al
 inc rdi
 jmp 6f
5: cmp eax,r13d
 jae .Llz_end
 shl eax,4
 mov ecx,[r8+rax+8]
 push rsi
 mov rsi,[r8+rax]
 rep movsb
 pop rsi
6: mov r9,rdi
 sub r9,rdx
 mov eax,r13d
 add eax,[rbp+_early]
 mov r15d,9
 .irp n,512,1024,2048
 cmp eax,\n
 sbb r15d,-1
 .endr
 jmp .Llz_next
.Llz_end:
 call grown
 LEAVE_
# unpred: rcx = data (changed in place), rdx = length, r8 = parameters or 0 -> rax, rdx
PROC unpred,32
 LOC _colors,0
 LOC _bits,8
 LOC _cols,16
 mov rbx,rcx
 mov r12,rdx
 mov r13,r8
 mov rax,r8
 DGET Predictor
 call getnum
 cmp r8,1
 jle .Lup_same
 mov r15,r8
 mov rax,r13
 DGET Colors
 mov ecx,1
 mov edx,64
 call .Lup_num
 mov [rbp+_colors],rax
 mov rax,r13
 DGET BitsPerComponent
 mov ecx,8
 mov edx,16
 call .Lup_num
 mov [rbp+_bits],rax
 mov rax,r13
 DGET Columns
 mov ecx,1
 mov edx,0x4000000
 call .Lup_num
 mov [rbp+_cols],rax
 mov rax,[rbp+_colors]
 imul rax,[rbp+_bits]
 lea r14,[rax+7]
 shr r14,3                 # r14 = bytes of a pixel, at least one
 imul rax,[rbp+_cols]
 add rax,7
 shr rax,3
 mov r11,rax               # r11 = bytes of a row
 cmp r15,2
 je .Lup_tiff
 cmp r15,10
 jb .Lup_bad
 mov rsi,rbx               # PNG: a byte in front of each row says how it was made
 lea r12,[rbx+r12]
 mov rdi,rbx
 xor r15d,r15d             # the row above, 0 = none
.Lup_row:
 mov r10,r12
 sub r10,rsi
 dec r10
 jle .Lup_end
 cmp r10,r11
 cmova r10,r11             # bytes in this one
 movzx r9d,byte ptr [rsi]
 inc rsi
 xor r8d,r8d
2: xor eax,eax             # left, above, left of that
 xor ecx,ecx
 xor edx,edx
 test r15,r15
 jz 3f
 movzx ecx,byte ptr [r15+r8]
3: cmp r8,r14
 jb 4f
 mov r13,r8
 sub r13,r14
 movzx eax,byte ptr [rdi+r13]
 test r15,r15
 jz 4f
 movzx edx,byte ptr [r15+r13]
4: cmp r9d,1
 je 6f
 cmp r9d,2
 je 5f
 cmp r9d,3
 je 7f
 cmp r9d,4
 je 8f
 xor eax,eax
 jmp 6f
5: mov eax,ecx
 jmp 6f
7: add eax,ecx
 shr eax,1
 jmp 6f
8: call .Lup_paeth
6: add al,[rsi+r8]
 mov [rdi+r8],al
 inc r8
 cmp r8,r10
 jb 2b
 mov r15,rdi
 add rsi,r10
 add rdi,r10
 jmp .Lup_row
.Lup_end:
 mov rax,rbx
 mov rdx,rdi
 sub rdx,rbx
 LEAVE_
.Lup_paeth:                # al, cl, dl -> eax = the one nearest to a + b - c
 push rbx
 push rsi
 mov ebx,ecx               # |b - c|
 sub ebx,edx
 mov esi,eax               # |a - c|
 sub esi,edx
 lea r13d,[rbx+rsi]        # |a + b - 2c|
 .irp r,ebx,esi,r13d
 push rax
 mov eax,\r
 neg eax
 cmovns \r,eax
 pop rax
 .endr
 cmp ebx,esi
 ja .Lup_notleft
 cmp ebx,r13d
 jbe .Lup_pret
.Lup_notleft:
 mov eax,ecx
 cmp esi,r13d
 jbe .Lup_pret
 mov eax,edx
.Lup_pret:
 pop rsi
 pop rbx
 ret
.Lup_tiff:                 # each sample is the difference to the pixel on the left
 cmp dword ptr [rbp+_bits],8
 jne .Lup_bad
 mov rsi,rbx
 lea rdi,[rbx+r12]
2: mov rcx,r14
3: cmp rcx,r11
 jae 4f
 lea rdx,[rsi+rcx]
 cmp rdx,rdi
 jae .Lup_same
 mov rax,rdx
 sub rax,r14
 mov al,[rax]
 add [rdx],al
 inc rcx
 jmp 3b
4: add rsi,r11
 cmp rsi,rdi
 jb 2b
.Lup_same:
 mov rax,rbx
 mov rdx,r12
 LEAVE_
.Lup_bad:
 THROW E_FILTER
.Lup_num:                  # rax = value or 0, ecx = what counts without one, edx = the most -> rax
 push rcx
 push rdx
 call getnum
 pop rdx
 pop rcx
 test eax,eax
 cmovz r8,rcx
 dec r8
 cmp r8,rdx
 jae .Lup_bad
 lea rax,[r8+1]
 ret

PROC a85                   # rcx src, rdx len -> rax, rdx
 mov rsi,rcx
 lea r12,[rcx+rdx]
 lea rcx,[rdx*4+64]
 call aalloc
 mov r13,rax
 mov rdi,rax
 xor ebx,ebx
 xor r14d,r14d
2: cmp rsi,r12
 jae 5f
 movzx eax,byte ptr [rsi]
 inc rsi
 cmp al,'~'
 je 5f
 cmp al,'z'
 jne 3f
 test r14d,r14d
 jnz 2b
 mov dword ptr [rdi],0
 add rdi,4
 jmp 2b
3: sub eax,33
 cmp eax,84
 ja 2b
 imul ebx,ebx,85
 add ebx,eax
 inc r14d
 cmp r14d,5
 jne 2b
 bswap ebx
 mov [rdi],ebx
 add rdi,4
 xor ebx,ebx
 xor r14d,r14d
 jmp 2b
5: cmp r14d,2
 jb 7f
 lea r15d,[r14-1]
6: imul ebx,ebx,85
 add ebx,84
 inc r14d
 cmp r14d,5
 jne 6b
 bswap ebx
 mov [rdi],ebx
 add rdi,r15
7: mov rax,r13
 mov rdx,rdi
 sub rdx,rax
 LEAVE_

hexval:                    # al -> eax 0..15, or -1
 movzx eax,al
 sub eax,'0'
 cmp eax,9
 jbe 2f
 or eax,0x20               # 'A'-'0' = 0x11, 'a'-'0' = 0x31
 sub eax,0x31
 cmp eax,5
 ja 3f
 add eax,10
2: ret
3: or eax,-1
 ret
PROC ahx                   # rcx src, rdx len -> rax, rdx
 mov rsi,rcx
 lea r12,[rcx+rdx]
 lea rcx,[rdx+64]
 call aalloc
 mov r13,rax
 mov rdi,rax
 call unhex
 mov rax,r13
 mov rdx,rdi
 sub rdx,rax
 LEAVE_
unhex:                     # rsi..r12 hex text -> bytes at rdi (rdi advanced)
 xor r8d,r8d
 xor r9d,r9d
2: cmp rsi,r12
 jae 4f
 mov al,[rsi]
 inc rsi
 cmp al,'>'
 je 4f
 call hexval
 test eax,eax
 js 2b
 shl r9d,4
 or r9d,eax
 xor r8d,1
 jnz 2b
 mov [rdi],r9b
 inc rdi
 jmp 2b
4: test r8d,r8d
 jz 5f
 shl r9d,4
 mov [rdi],r9b
 inc rdi
5: ret

# ---- inflate (RFC 1950/1951) -------------------------------------------------
# 15-bit direct lookup tables: entry = symbol << 4 | code length
# rsi src, r13 src end, rdi out, rbx bit buffer, r12d bits available, r14 arena
.macro NEED                # at least 48 valid bits afterwards
 cmp r12d,48
 jae .Lnd\@
 call inf_refill
.Lnd\@:
.endm
.macro TAKE n              # eax = n low bits
 mov eax,ebx
 and eax,(1<<\n)-1
 shr rbx,\n
 sub r12d,\n
.endm
inf_refill:                # clobbers rax, rcx
2: cmp r12d,56
 ja 5f
 xor eax,eax
 cmp rsi,r13
 jae 3f
 mov al,[rsi]
 inc rsi
 jmp 4f
3: inc dword ptr [rip+inf_over]
4: mov ecx,r12d
 shl rax,cl
 or rbx,rax
 add r12d,8
 jmp 2b
5: ret
PROC inflate,0x220         # rcx src, rdx len -> rax, rdx
 LOC _lens,0
 LOC _start,0x200
 LOC _hlit,0x208
 LOC _hdist,0x20C
 mov rsi,rcx
 lea r13,[rcx+rdx]
 xor ebx,ebx
 xor r12d,r12d
 mov dword ptr [rip+inf_over],0
 mov r14,[rip+curarena]
 inv arena_ensure,r14,0x10000
 mov rdi,[r14+8]
 mov [rbp+_start],rdi
 movzx eax,byte ptr [rsi]  # zlib header (tolerate raw deflate)
 and al,15
 cmp al,8
 jne .Lin_block
 movzx eax,byte ptr [rsi]
 shl eax,8
 mov al,[rsi+1]
 xor edx,edx
 mov ecx,31
 div ecx
 test edx,edx
 jnz .Lin_block
 add rsi,2
.Lin_block:
 BZ_BEAT
 cmp dword ptr [rip+inf_over],16
 ja .Lin_end
 NEED
 TAKE 1
 mov r15d,eax              # final flag
 TAKE 2
 cmp eax,1
 je .Lin_fixed
 cmp eax,2
 je .Lin_dyn
 cmp eax,3
 je .Lin_end
 mov ecx,r12d              # stored block
 and ecx,7
 shr rbx,cl
 sub r12d,ecx
 NEED
 TAKE 16
 mov r8d,eax
 TAKE 16
 mov ecx,r12d              # hand unread whole bytes back
 shr ecx,3
 sub rsi,rcx
 xor ebx,ebx
 xor r12d,r12d
 mov rax,r13
 sub rax,rsi
 jle .Lin_end
 cmp r8,rax
 cmova r8,rax
 mov [rbp+_hlit],r8
 mov [r14+8],rdi
 lea rdx,[r8+0x10000]
 inv arena_ensure,r14,rdx
 mov rcx,[rbp+_hlit]
 rep movsb
 jmp .Lin_next
.Lin_fixed:
 lea rdx,[rbp+_lens]
 xor ecx,ecx
2: mov al,8
 cmp ecx,144
 jb 3f
 mov al,9
 cmp ecx,256
 jb 3f
 mov al,7
 cmp ecx,280
 jb 3f
 mov al,8
3: mov [rdx+rcx],al
 inc ecx
 cmp ecx,288
 jb 2b
4: mov byte ptr [rdx+rcx],5
 inc ecx
 cmp ecx,320
 jb 4b
 inv huff,_lens,288,+tlit
 lea rcx,[rbp+_lens+288]
 inv huff,rcx,32,+tdist
 jmp .Lin_codes
.Lin_dyn:
 NEED
 TAKE 5
 add eax,257
 mov [rbp+_hlit],eax
 TAKE 5
 inc eax
 mov [rbp+_hdist],eax
 TAKE 4
 lea r10d,[rax+4]
 pxor xmm0,xmm0
 movups [rbp+_lens],xmm0
 movups [rbp+_lens+16],xmm0
 xor r11d,r11d
5: NEED
 TAKE 3
 lea rcx,[rip+clorder]
 movzx ecx,byte ptr [rcx+r11]
 mov [rbp+rcx+_lens],al
 inc r11d
 cmp r11d,r10d
 jb 5b
 inv huff,_lens,19,+tlit
 xor r11d,r11d             # index
 mov r10d,[rbp+_hlit]
 add r10d,[rbp+_hdist]
.Lin_len:
 cmp r11d,r10d
 jae .Lin_tables
 NEED
 lea rcx,[rip+tlit]
 mov eax,ebx
 and eax,0x7FFF
 movzx edx,word ptr [rcx+rax*2]
 mov ecx,edx
 and ecx,15
 jz .Lin_end
 shr rbx,cl
 sub r12d,ecx
 shr edx,4
 cmp edx,16
 jae 6f
 mov [rbp+r11+_lens],dl
 inc r11d
 jmp .Lin_len
6: ja 7f
 test r11d,r11d
 jz .Lin_end
 movzx r8d,byte ptr [rbp+r11+_lens-1]
 TAKE 2
 lea ecx,[rax+3]
 jmp 9f
7: xor r8d,r8d
 cmp edx,17
 ja 8f
 TAKE 3
 lea ecx,[rax+3]
 jmp 9f
8: TAKE 7
 lea ecx,[rax+11]
9: cmp r11d,r10d
 jae .Lin_len
 mov [rbp+r11+_lens],r8b
 inc r11d
 dec ecx
 jnz 9b
 jmp .Lin_len
.Lin_tables:
 inv huff,_lens,"dword ptr [rbp+_hlit]",+tlit
 mov ecx,[rbp+_hlit]
 lea rcx,[rbp+rcx+_lens]
 inv huff,rcx,"dword ptr [rbp+_hdist]",+tdist
.Lin_codes:
 cmp dword ptr [rip+inf_over],16
 ja .Lin_end
 lea rax,[rdi+0x200]
 cmp rax,[r14+16]
 jb 2f
 mov [r14+8],rdi
 inv arena_ensure,r14,0x400000
2: NEED
 lea rcx,[rip+tlit]
 mov eax,ebx
 and eax,0x7FFF
 movzx edx,word ptr [rcx+rax*2]
 mov ecx,edx
 and ecx,15
 jz .Lin_end
 shr rbx,cl
 sub r12d,ecx
 shr edx,4
 cmp edx,256
 jae 3f
 mov [rdi],dl
 inc rdi
 jmp .Lin_codes
3: je .Lin_next
 sub edx,257
 cmp edx,28
 ja .Lin_end
 lea r8,[rip+lenbase]
 movzx r9d,word ptr [r8+rdx*2]
 lea r8,[rip+lenext]
 movzx ecx,byte ptr [r8+rdx]
 mov eax,1
 shl eax,cl
 dec eax
 and eax,ebx
 shr rbx,cl
 sub r12d,ecx
 add r9d,eax               # length
 lea rcx,[rip+tdist]
 mov eax,ebx
 and eax,0x7FFF
 movzx edx,word ptr [rcx+rax*2]
 mov ecx,edx
 and ecx,15
 jz .Lin_end
 shr rbx,cl
 sub r12d,ecx
 shr edx,4
 cmp edx,29
 ja .Lin_end
 lea r8,[rip+dstbase]
 movzx r10d,word ptr [r8+rdx*2]
 lea r8,[rip+dstext]
 movzx ecx,byte ptr [r8+rdx]
 mov eax,1
 shl eax,cl
 dec eax
 and eax,ebx
 shr rbx,cl
 sub r12d,ecx
 add r10d,eax              # distance
 mov rax,rdi
 sub rax,r10
 cmp rax,[rbp+_start]
 jb .Lin_end
 mov rdx,rsi
 mov rsi,rax
 mov ecx,r9d
 rep movsb
 mov rsi,rdx
 jmp .Lin_codes
.Lin_next:
 test r15d,r15d
 jz .Lin_block
.Lin_end:
 mov rax,[rbp+_start]
 mov rdx,rdi
 sub rdx,rax
 lea rcx,[rdi+31]
 and rcx,-16
 mov [r14+8],rcx
 LEAVE_
PROC huff,0x80             # rcx lengths, edx count, r8 table[32768] of word
 LOC _cnt,0
 LOC _next,0x40
 mov rsi,rcx
 mov r12d,edx
 mov rdi,r8
 mov rbx,r8
 xor eax,eax
 mov ecx,8192
 rep stosq
 lea rdi,[rbp+_cnt]
 mov ecx,16
 rep stosq
 xor ecx,ecx
2: movzx eax,byte ptr [rsi+rcx]
 inc dword ptr [rbp+rax*4+_cnt]
 inc ecx
 cmp ecx,r12d
 jb 2b
 mov dword ptr [rbp+_cnt],0
 xor eax,eax
 mov ecx,1
3: add eax,[rbp+rcx*4+_cnt-4]
 add eax,eax
 mov [rbp+rcx*4+_next],eax
 inc ecx
 cmp ecx,16
 jb 3b
 xor r13d,r13d
4: movzx ecx,byte ptr [rsi+r13]
 test ecx,ecx
 jz 7f
 mov eax,[rbp+rcx*4+_next]
 inc dword ptr [rbp+rcx*4+_next]
 xor edx,edx
 mov r8d,ecx
5: shr eax,1
 adc edx,edx
 dec r8d
 jnz 5b
 mov r9d,1
 shl r9d,cl
 mov eax,r13d
 shl eax,4
 or eax,ecx
6: cmp edx,0x8000
 jae 7f
 mov [rbx+rdx*2],ax
 add edx,r9d
 jmp 6b
7: inc r13d
 cmp r13d,r12d
 jb 4b
 LEAVE_

# ---- object index ------------------------------------------------------------
# Every "n g obj" in the file is indexed in file order, later definitions win.
# This handles incremental updates, broken xref tables and compressed objects the
# same way. objtab[n] = {pointer to value, file offset | gen << 48}
PROC doc_index,32
 LOC _nos,0
 LOC _val,8
 LOC _left,16              # how much may be read twice (values that never end)
 LOC _ofs,24
 mov dword ptr [rip+pt_ok],0
 STR rcx,"문서 구조를 읽는 중"
 call bz_say
 mov ecx,[rip+objmax]      # forget the old index
 add ecx,ecx
 mov rdi,[rip+objtab]
 xor eax,eax
 rep stosq
 mov [rip+objmax],eax
 mov [rip+trailer],rax
 mov [rip+encrypted],eax
 mov [rbp+_nos],rax
 inv arena_reset,+a_doc
 lea rax,[rip+a_doc]
 mov [rip+curarena],rax
 mov rsi,[rip+docbuf]
 mov r12,rsi
 mov rax,[rip+doclen]
 add r12,rax
 lea rax,[rax*4+0x4000000]
 mov [rbp+_left],rax
.Lix_loop:
 cmp rsi,r12
 jae .Lix_done
 mov al,[rsi]
 cmp al,'o'
 je .Lix_o
 cmp al,'t'
 je .Lix_t
.Lix_skip:
 inc rsi
 test esi,0xFFFFF
 jnz .Lix_loop
 call .Lix_tick
 jmp .Lix_loop
.Lix_tick:                 # how far
 sub rsp,40
 mov rcx,rsi
 sub rcx,[rip+docbuf]
 mov rdx,[rip+doclen]
 call bz_tick
 add rsp,40
 ret
.Lix_t:
 mov rax,0x72656C69617274   # "trailer"
 mov rcx,[rsi]
 shl rcx,8
 shr rcx,8
 cmp rax,rcx
 jne .Lix_skip
 add rsi,7
 mov rax,rsi
 DGET Root
 test rax,rax
 jz .Lix_loop
 mov [rip+trailer],rsi
 jmp .Lix_loop
.Lix_o:
 cmp word ptr [rsi+1],0x6A62 # "bj"
 jne .Lix_skip
 call .Lix_tick
 mov rdi,rsi               # walk back over "num gen "
 lea r11,[rip+ctab]
 mov r10,[rip+docbuf]
 call backws
 jz .Lix_skip
 call backnum
 jz .Lix_skip
 mov r14d,eax              # gen
 call backws
 jz .Lix_skip
 call backnum
 jz .Lix_skip
 mov r13d,eax              # num
 cmp r13d,MAXOBJ
 jae .Lix_skip
 sub rdi,r10
 mov [rbp+_ofs],rdi
 add rsi,3
 call skipws
 mov [rbp+_val],rsi
 call skipval
 test eax,eax
 jz 6f
 mov rax,r13
 shl rax,4
 add rax,[rip+objtab]
 mov rcx,[rbp+_val]
 mov [rax],rcx
 mov rcx,r14
 shl rcx,48
 or rcx,[rbp+_ofs]
 mov [rax+8],rcx
 lea ecx,[r13+1]
 cmp ecx,[rip+objmax]
 jbe 3f
 mov [rip+objmax],ecx
3: mov rbx,rsi
 call lex
 cmp eax,T_KEY
 jne 5f
 lea r8,[rip+k_stream]
 call nameq
 jne 5f
 mov rax,[rbp+_val]
 call strm
 test eax,eax
 jz 5f
 lea rsi,[rdx+rcx]
 mov rax,[rbp+_val]
 DGET Type
 mov rbx,rax
 lea rdx,[rip+k_ObjStm]
 call nameis
 jne 4f
 mov rcx,[rbp+_nos]
 cmp rcx,131072
 jae .Lix_loop
 lea rax,[rip+oslist]
 mov [rax+rcx*8],r13
 inc qword ptr [rbp+_nos]
 jmp .Lix_loop
4: mov rax,rbx
 lea rdx,[rip+k_XRef]
 call nameis
 jne .Lix_loop
 mov rax,[rbp+_val]
 DGET Root
 test rax,rax
 jz .Lix_loop
 mov rax,[rbp+_val]
 mov [rip+trailer],rax
 jmp .Lix_loop
5: mov rsi,rbx
 jmp .Lix_loop
6: sub rsi,[rbp+_val]      # unterminated object: resync right behind the header
 sub [rbp+_left],rsi
 js .Lix_done
 mov rsi,[rbp+_val]
 jmp .Lix_loop
.Lix_done:
 mov rax,[rip+trailer]
 test rax,rax
 jz .Lix_fail
 DGETR Encrypt
 test rax,rax
 jz 2f
 mov dword ptr [rip+encrypted],1
 jmp .Lix_ok
2: xor r15d,r15d           # expand compressed object streams
3: cmp r15,[rbp+_nos]
 jae .Lix_ok
 lea rax,[rip+oslist]
 mov r13,[rax+r15*8]
 inv bz_tick,r15,[rbp+_nos]
 inc r15
 shl r13,4
 add r13,[rip+objtab]
 mov r14,[r13+8]
 shl r14,16
 shr r14,16                # container offset decides precedence
 mov rcx,[r13]
 call decode
 mov rdi,rax
 add rdx,rax
 mov [rbp+_val],rdx        # its end
 mov rax,[r13]
 DGET N
 call getnum
 mov r12,r8
 mov rax,[r13]
 DGET First
 call getnum
 lea rbx,[rdi+r8]
 mov rax,[rbp+_val]
 sub rax,rdi
 cmp r8,rax                # /First outside of the stream
 ja 3b
 mov rsi,rdi
4: dec r12
 js 3b
 call lex
 cmp eax,T_NUM
 jne 3b
 mov rdi,r8
 call lex
 cmp eax,T_NUM
 jne 3b
 cmp rdi,MAXOBJ
 jae 4b
 mov rax,[rbp+_val]
 sub rax,rbx
 cmp r8,rax                # an object outside of it
 ja 4b
 lea ecx,[rdi+1]
 mov rax,rdi
 shl rax,4
 add rax,[rip+objtab]
 mov rdx,[rax+8]
 shl rdx,16
 shr rdx,16
 cmp qword ptr [rax],0
 je 5f
 cmp rdx,r14
 ja 4b
5: add r8,rbx
 mov [rax],r8
 mov [rax+8],r14
 cmp ecx,[rip+objmax]
 jbe 4b
 mov [rip+objmax],ecx
 jmp 4b
.Lix_ok:                   # last startxref and the kind of section it points to
 mov rsi,[rip+docbuf]
 add rsi,[rip+doclen]
 mov rax,0x6572787472617473  # "startxre"
6: dec rsi
 cmp rsi,[rip+docbuf]
 jb .Lix_fail
 cmp [rsi],rax
 jne 6b
 add rsi,9
 call lex
 cmp eax,T_NUM
 jne .Lix_fail
 mov [rip+prevxref],r8
 mov dword ptr [rip+xrefstm],0
 cmp r8,[rip+doclen]
 jae 7f
 mov rsi,[rip+docbuf]
 add rsi,r8
 call skipws
 cmp dword ptr [rsi],0x66657278 # "xref"
 je 7f
 mov dword ptr [rip+xrefstm],1
7: mov eax,1
 LEAVE_
.Lix_fail:
 THROW E_STRUCT
backws:                    # rdi back over whitespace; ZF set if there was none
 xor ecx,ecx
2: cmp rdi,r10
 jbe 3f
 movzx eax,byte ptr [rdi-1]
 test byte ptr [r11+rax],1
 jz 3f
 dec rdi
 inc ecx
 jmp 2b
3: test ecx,ecx
 ret
backnum:                   # rdi back over digits -> eax value; ZF set if none
 xor ecx,ecx
 xor r8d,r8d
 mov r9d,1
2: cmp rdi,r10
 jbe 3f
 movzx eax,byte ptr [rdi-1]
 sub eax,'0'
 cmp eax,9
 ja 3f
 imul eax,r9d
 add r8d,eax
 imul r9d,r9d,10
 dec rdi
 inc ecx
 cmp ecx,9
 jb 2b
3: mov eax,r8d
 test ecx,ecx
 ret

# ---- page tree ---------------------------------------------------------------
# page_find: ecx = index -> pg_num, pg_ptr and inherited pg_attr[4]
#            (Resources, MediaBox, CropBox, Rotate)
#            Walking to a page passes all before it: after some calls the leaves are put into a
#            table (pt_*), from where they come at once; reading every page of a large file
#            (find, mask) took most of its time here
.set PTSIZE,48             # address, number, attributes
.data
 .globl pt_ok
pt_ok: .long 0             # 0 not tried, 1.. calls so far, -1 no table, 0x100 there
pt_on: .long 0             # it is being made
pt_n: .long 0
.bss
 .p2align 4
pt_tab: .skip MAXPAGES*PTSIZE
.text
PROC page_find
 mov ebx,ecx
 mov eax,[rip+pt_ok]
 test eax,eax
 js 5f
 cmp eax,0x100
 je 3f
 inc eax
 mov [rip+pt_ok],eax
 cmp eax,8
 jb 5f
 mov dword ptr [rip+pt_ok],-1
 mov dword ptr [rip+pt_n],0
 mov dword ptr [rip+pt_on],1
 call .Lpf_walk
 mov dword ptr [rip+pt_on],0
 test eax,eax              # ended before all was seen
 jnz 5f
 mov eax,[rip+pt_n]        # another number than the renderer has: the file is not in order
 cmp eax,[rip+npages]
 jne 5f
 mov dword ptr [rip+pt_ok],0x100
3: cmp ebx,[rip+pt_n]
 jae 5f
 imul eax,ebx,PTSIZE
 lea rdx,[rip+pt_tab]
 add rdx,rax
 mov rax,[rdx]
 mov [rip+pg_ptr],rax
 mov eax,[rdx+8]
 mov [rip+pg_num],eax
 movups xmm0,[rdx+16]
 movups [rip+pg_attr],xmm0
 movups xmm0,[rdx+32]
 movups [rip+pg_attr+16],xmm0
 LEAVE_
5: mov dword ptr [rip+pt_on],0
 mov ecx,ebx
 call .Lpf_walk
 test eax,eax
 jnz 2f
 THROW E_STRUCT
2: LEAVE_
.Lpf_walk:                 # ecx = page -> eax = 1 when it was found
 mov [rip+pw_left],ecx
 mov dword ptr [rip+pw_depth],0
 mov dword ptr [rip+co_nodes],0
 xor eax,eax
 lea rdi,[rip+pg_attr]
 mov ecx,4
 rep stosq
 mov rax,[rip+trailer]
 DGETR Root
 DGET Pages
 jmp pagewalk
pagewalk:                  # rax = raw node -> eax = 1 when the page was found
 push rbx
 push rsi
 push rdi
 push r12
 call resolve
 mov rbx,rax
 test rax,rax
 jz .Lpw_no
 inc dword ptr [rip+co_nodes] # a tree that runs in circles
 cmp dword ptr [rip+co_nodes],MAXPAGES*2
 jbe 1f
 cmp dword ptr [rip+pt_on],0
 jne .Lpw_stop
 THROW E_STRUCT
1: BZ_BEAT
 mov r12d,[rip+resnum]
 DGETR Kids
 mov rdi,rax
 test rax,rax
 jz 2f
 cmp dword ptr [rip+pt_on],0
 jne 2f
 mov rax,rbx
 DGET Count
 call getnum
 test eax,eax
 jz 2f
 mov eax,[rip+pw_left]
 cmp r8,rax
 jg 2f
 test r8,r8
 jle 2f
 sub [rip+pw_left],r8d     # whole subtree lies before the page
 jmp .Lpw_no
2: push qword ptr [rip+pg_attr] # inherit attributes, restored on the way out
 push qword ptr [rip+pg_attr+8]
 push qword ptr [rip+pg_attr+16]
 push qword ptr [rip+pg_attr+24]
 .irp it,0,8,16,24
 lea rdx,[rip+attrkeys+\it*2]
 mov rax,rbx
 call dget
 test rax,rax
 jz 5f
 mov [rip+pg_attr+\it],rax
5:
 .endr
 test rdi,rdi
 jnz 3f
 cmp dword ptr [rip+pt_on],0
 je 55f
 mov eax,[rip+pt_n]        # a leaf for the table
 cmp eax,MAXPAGES
 jae .Lpw_found
 inc dword ptr [rip+pt_n]
 imul eax,eax,PTSIZE
 lea rdx,[rip+pt_tab]
 add rdx,rax
 mov [rdx],rbx
 mov [rdx+8],r12
 movups xmm0,[rip+pg_attr]
 movups [rdx+16],xmm0
 movups xmm0,[rip+pg_attr+16]
 movups [rdx+32],xmm0
 jmp 8f
55: cmp dword ptr [rip+pw_left],0
 jne 6f
 mov [rip+pg_ptr],rbx
 mov [rip+pg_num],r12d
.Lpw_found:
 add rsp,32
.Lpw_stop:
 mov eax,1
 jmp .Lpw_ret
6: dec dword ptr [rip+pw_left]
 jmp 8f
3: cmp dword ptr [rip+pw_depth],48
 jae 8f
 inc dword ptr [rip+pw_depth]
 mov rsi,rdi
 call lex
4: call skipws
 cmp al,']'
 je 7f
 mov rax,rsi
 call pagewalk
 test eax,eax
 jnz .Lpw_found
 call skipval
 test eax,eax
 jnz 4b
7: dec dword ptr [rip+pw_depth]
8: pop qword ptr [rip+pg_attr+24]
 pop qword ptr [rip+pg_attr+16]
 pop qword ptr [rip+pg_attr+8]
 pop qword ptr [rip+pg_attr]
.Lpw_no:
 xor eax,eax
.Lpw_ret:
 pop r12
 pop rdi
 pop rsi
 pop rbx
 ret
