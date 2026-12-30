# ============================================================================
#  text.s - fonts, content stream interpreter, line grouping and hit testing
#
#  Produces a RUN record for every text-showing operator of a page (including
#  form XObjects). A run remembers the exact byte range of its operator so that
#  edit.s can rewrite it in place.
# ============================================================================
# graphics state (current one at [gs_cur])
.set G_CTM,0
.set G_TFS,48
.set G_TC,56
.set G_TW,64
.set G_TH,72
.set G_TL,80
.set G_RISE,88
.set G_FONT,96
.set G_TR,104
.set GSIZE,112
# STREAM
.set S_BUF,0
.set S_LEN,8
.set S_NUM,16              # 0 = page contents, else form object number
.set S_DICT,24
.set S_RES,32
# FONT
.set F_DICT,0
.set F_TYPE0,8
.set F_MODE,12             # 0 identity 2-byte, 1 KSC/UHC multibyte, 2 UCS-2
.set F_UMAP,16
.set F_WID,24
.set F_USED,32
.set F_FLAGS,40            # 1 subset, 2 vertical, 4 bold
.set F_NAME,48
.set F_NLEN,56
.set F_WSCALE,64
.set F_NEXT,72
.set F_DW,80
# RUN
.set R_STRM,0
.set R_OPS,8
.set R_OPE,16
.set R_FONT,24
.set R_TFS,32
.set R_TC,40
.set R_TW,48
.set R_TH,56
.set R_RISE,64
.set R_KIND,72             # 0 Tj, 1 TJ, 2 ', 3 "
.set R_MARK,76
.set R_ADV,80
.set R_TEXT,88
.set R_LEN,96
.set R_M,104
.set R_X0,152
.set R_Y0,160
.set R_X1,168
.set R_Y1,176
.set R_SIZE,184
.set R_UX,192
.set R_UY,200
.set R_TR,100              # text render mode (dword)
.set R_A0,208
.set R_A1,216
.set R_BOX,224

# matmul: rcx = out, rdx = A, r8 = B; out = A x B (row vectors, out may alias)
matmul:
 .irp o,0,16,32
 movsd xmm0,[rdx+\o]
 movsd xmm1,[rdx+\o+8]
 movapd xmm2,xmm0
 movapd xmm3,xmm1
 mulsd xmm0,[r8]
 mulsd xmm1,[r8+16]
 mulsd xmm2,[r8+8]
 mulsd xmm3,[r8+24]
 addsd xmm0,xmm1
 addsd xmm2,xmm3
 .if \o==32
 addsd xmm0,[r8+32]
 addsd xmm2,[r8+40]
 .endif
 movsd [rip+mtmp+\o],xmm0
 movsd [rip+mtmp+\o+8],xmm2
 .endr
 movups xmm0,[rip+mtmp]
 movups [rcx],xmm0
 movups xmm0,[rip+mtmp+16]
 movups [rcx+16],xmm0
 movups xmm0,[rip+mtmp+32]
 movups [rcx+32],xmm0
 ret
# xform: xmm0,xmm1 through matrix rdx
xform:
 movapd xmm2,xmm0
 movapd xmm3,xmm1
 mulsd xmm0,[rdx]
 mulsd xmm1,[rdx+16]
 addsd xmm0,xmm1
 addsd xmm0,[rdx+32]
 mulsd xmm2,[rdx+8]
 mulsd xmm3,[rdx+24]
 addsd xmm2,xmm3
 addsd xmm2,[rdx+40]
 movapd xmm1,xmm2
 ret

# ---- page analysis -----------------------------------------------------------
# an_boxes: ecx = page. Fills pg_* and the view -> user space matrix p2u
PROC an_boxes,0x50
 LOC _box,0
 LOC _crop,0x20
 mov ebx,ecx
 inv arena_reset,+a_tmp
 lea rax,[rip+a_tmp]
 mov [rip+curarena],rax
 xor eax,eax
 mov [rip+nruns],eax
 mov [rip+nimg],eax        # and the pictures: mask.s keeps their boxes
 mov [rip+fontlist],rax
 mov [rip+pg_qdepth],eax
 inv page_find,ebx
 movups xmm0,[rip+defbox]
 movups [rbp+_box],xmm0
 movups xmm0,[rip+defbox+16]
 movups [rbp+_box+16],xmm0
 mov rax,[rip+pg_attr+8]
 lea rcx,[rbp+_box]
 mov edx,4
 call getnums
 lea rcx,[rbp+_box]
 call normbox
 movups xmm0,[rbp+_box]
 movups [rbp+_crop],xmm0
 movups xmm0,[rbp+_box+16]
 movups [rbp+_crop+16],xmm0
 mov rax,[rip+pg_attr+16]
 test rax,rax
 jz 2f
 lea rcx,[rbp+_crop]
 mov edx,4
 call getnums
 lea rcx,[rbp+_crop]
 call normbox
 movupd xmm0,[rbp+_crop]
 movupd xmm1,[rbp+_box]
 maxpd xmm0,xmm1
 movupd [rbp+_crop],xmm0
 movupd xmm0,[rbp+_crop+16]
 movupd xmm1,[rbp+_box+16]
 minpd xmm0,xmm1
 movupd [rbp+_crop+16],xmm0
2: mov rax,[rip+pg_attr+24]
 call getnum
 mov rax,r8
 cqo
 mov ecx,360
 idiv rcx
 test rdx,rdx
 jns 3f
 add rdx,360
3: mov esi,edx              # rotation
 xor edi,edi
 lea rdx,[rip+p2u]
 pxor xmm0,xmm0
 movups [rdx],xmm0
 movups [rdx+16],xmm0
 mov rax,[rip+pgw]
 cvtss2sd xmm5,dword ptr [rax+rbx*4]
 cmp esi,90
 je 4f
 cmp esi,270
 je 4f
 movsd xmm4,[rbp+_crop+16]
 subsd xmm4,[rbp+_crop]
 jmp 5f
4: movsd xmm4,[rbp+_crop+24]
 subsd xmm4,[rbp+_crop+8]
5: divsd xmm4,xmm5          # k = points per DIP
 movsd [rip+p2k],xmm4
 xorpd xmm5,xmm5
 subsd xmm5,xmm4
 movsd xmm0,[rbp+_crop]
 movsd xmm1,[rbp+_crop+8]
 movsd xmm2,[rbp+_crop+16]
 movsd xmm3,[rbp+_crop+24]
 cmp esi,90
 je 6f
 cmp esi,180
 je 7f
 cmp esi,270
 je 8f
 movsd [rdx],xmm4
 movsd [rdx+24],xmm5
 movsd [rdx+32],xmm0
 movsd [rdx+40],xmm3
 jmp 9f
6: movsd [rdx+8],xmm4
 movsd [rdx+16],xmm4
 movsd [rdx+32],xmm0
 movsd [rdx+40],xmm1
 jmp 9f
7: movsd [rdx],xmm5
 movsd [rdx+24],xmm4
 movsd [rdx+32],xmm2
 movsd [rdx+40],xmm1
 jmp 9f
8: movsd [rdx+8],xmm5
 movsd [rdx+16],xmm5
 movsd [rdx+32],xmm2
 movsd [rdx+40],xmm3
9: mov eax,1
 LEAVE_
normbox:                   # rcx = box: order the corners
 movupd xmm0,[rcx]
 movupd xmm1,[rcx+16]
 movapd xmm2,xmm0
 minpd xmm0,xmm1
 maxpd xmm1,xmm2
 movupd [rcx],xmm0
 movupd [rcx+16],xmm1
 ret
# user space xmm0,xmm1 -> view DIP xmm0,xmm1
u2p:
 subsd xmm0,[rip+p2u+32]
 subsd xmm1,[rip+p2u+40]
 movapd xmm2,xmm0
 movapd xmm3,xmm1
 mulsd xmm0,[rip+p2u]
 mulsd xmm1,[rip+p2u+8]
 addsd xmm0,xmm1
 mulsd xmm2,[rip+p2u+16]
 mulsd xmm3,[rip+p2u+24]
 addsd xmm2,xmm3
 movsd xmm3,[rip+p2k]
 mulsd xmm3,xmm3
 divsd xmm0,xmm3
 divsd xmm2,xmm3
 movapd xmm1,xmm2
 ret

# an_text: interpret the contents of the page found by an_boxes
PROC an_text
 mov rax,[rip+pg_ptr]
 DGETR Contents
 xor r12d,r12d             # streams
 xor r13d,r13d             # total length
 lea r14,[rip+conlist]
 test rax,rax
 jz 5f
 mov rsi,rax
 call skipws
 cmp al,'['
 je 2f
 mov rcx,rsi
 call 4f
 jmp 5f
2: call lex
3: call skipws
 cmp al,']'
 je 5f
 mov rcx,rsi
 call 4f
 call skipval
 test eax,eax
 jz 5f
 cmp r12d,4096
 jb 3b
 jmp 5f
4: mov rax,rcx             # local helper: append decoded stream rcx (one that is missing is empty)
 push rcx
 call strm
 pop rcx
 test eax,eax
 jz 45f
 call decode
 mov r8d,r12d
 shl r8d,4
 mov [r14+r8],rax
 mov [r14+r8+8],rdx
 lea r13,[r13+rdx+1]
 inc r12d
45: ret
5: lea rcx,[r13+32]
 call aalloc
 mov r15,rax
 mov rdi,rax
 xor edx,edx
6: cmp edx,r12d
 jae 7f
 mov eax,edx
 shl eax,4
 mov rsi,[r14+rax]
 mov rcx,[r14+rax+8]
 rep movsb
 mov byte ptr [rdi],10
 inc rdi
 inc edx
 jmp 6b
7: mov byte ptr [rdi],10
 mov rax,MAGICQ
 mov [rdi+1],rax
 sub rdi,r15
 mov ecx,64
 call aalloc
 mov [rax+S_BUF],r15
 mov [rax+S_LEN],rdi
 mov rcx,[rip+pg_ptr]
 mov [rax+S_DICT],rcx
 mov rcx,[rip+pg_attr]
 mov [rax+S_RES],rcx
 mov rbx,rax
 lea rdi,[rip+gs_cur]      # initial graphics state
 xor eax,eax
 mov ecx,GSIZE/8
 rep stosq
 mov rax,0x3FF0000000000000
 mov [rip+gs_cur+G_CTM],rax
 mov [rip+gs_cur+G_CTM+24],rax
 mov [rip+gs_cur+G_TH],rax
 mov dword ptr [rip+gsd],0
 mov dword ptr [rip+gsbase],0
 mov dword ptr [rip+formdepth],0
 mov dword ptr [rip+formleft],0x4000000
 mov dword ptr [rip+tpos],0
 inv interp,rbx
 mov eax,[rip+gsd]
 mov [rip+pg_qdepth],eax
 mov eax,1
 LEAVE_

gpush:
 mov eax,[rip+gsd]
 inc dword ptr [rip+gsd]
 cmp eax,64
 jae 2f
 push rsi
 push rdi
 imul eax,eax,GSIZE
 lea rdi,[rip+gstack]
 add rdi,rax
 lea rsi,[rip+gs_cur]
 mov ecx,GSIZE/8
 rep movsq
 pop rdi
 pop rsi
2: ret
gpop:
 mov eax,[rip+gsd]
 cmp eax,[rip+gsbase]
 jle 2b
 dec eax
 mov [rip+gsd],eax
 cmp eax,64
 jae 2b
 push rsi
 push rdi
 imul eax,eax,GSIZE
 lea rsi,[rip+gstack]
 add rsi,rax
 lea rdi,[rip+gs_cur]
 mov ecx,GSIZE/8
 rep movsq
 pop rdi
 pop rsi
 ret

# ---- interpreter ---------------------------------------------------------------
# operands: 32 bytes each {type, value, ptr, len}
.macro NEEDOPS n
 cmp r12d,\n
 jb .Lit_clear
.endm
PROC interp,0x140          # rcx = STREAM
 LOC _ops,0
 LOC _m,0x100
 mov rbx,rcx
 mov rsi,[rbx+S_BUF]
 xor r12d,r12d             # operand count
 xor r14d,r14d             # start of the current operation
.Lit_next:
 BZ_BEAT
 call skipws
 mov rdi,rsi
 call lex
 test eax,eax
 jz .Lit_done
 test r12d,r12d
 jnz 2f
 mov r14,rdi
2: cmp eax,T_KEY
 je .Lit_op
 cmp r12d,8
 jb 3f
 push rsi                  # more than 8 operands: keep the last 8
 push rdi
 push rcx
 lea rdi,[rbp+_ops]
 lea rsi,[rbp+_ops+32]
 mov ecx,28
 rep movsq
 pop rcx
 pop rdi
 pop rsi
 dec r12d
3: mov r8d,r12d
 shl r8d,5
 lea r8,[rbp+r8+_ops]
 mov [r8],rax
 movsd [r8+8],xmm0
 mov [r8+16],rdx
 mov [r8+24],rcx
 inc r12d
 cmp eax,T_LBR
 je 4f
 cmp eax,T_DICT
 jne .Lit_next
4: mov [r8+16],rdi
 mov rsi,rdi
 call skipval
 jmp .Lit_next
.Lit_clear:
 xor r12d,r12d
 jmp .Lit_next
.Lit_done:
 LEAVE_
.Lit_op:
 cmp rcx,3
 ja .Lit_clear
 xor eax,eax
5: shl eax,8
 mov al,[rdx+rcx-1]
 dec rcx
 jnz 5b
 .macro OPC code,lbl
 cmp eax,\code
 je \lbl
 .endm
 OPC 0x6A54,.Lit_Tj
 OPC 0x4A54,.Lit_TJ
 OPC 0x6454,.Lit_Td
 OPC 0x6D54,.Lit_Tm
 OPC 0x6654,.Lit_Tf
 OPC 0x71,.Lit_q
 OPC 0x51,.Lit_Q
 OPC 0x6D63,.Lit_cm
 OPC 0x5442,.Lit_BT
 OPC 0x4454,.Lit_TD
 OPC 0x2A54,.Lit_Tstar
 OPC 0x6354,.Lit_Tc
 OPC 0x7754,.Lit_Tw
 OPC 0x7A54,.Lit_Tz
 OPC 0x4C54,.Lit_TL
 OPC 0x7354,.Lit_Ts
 OPC 0x7254,.Lit_Tr
 OPC 0x27,.Lit_quote
 OPC 0x22,.Lit_dquote
 OPC 0x6F44,.Lit_Do
 OPC 0x4942,.Lit_BI
 jmp .Lit_clear
.Lit_q:
 call gpush
 jmp .Lit_clear
.Lit_Q:
 call gpop
 jmp .Lit_clear
.macro OPMAT               # six numeric operands -> [_m]
 NEEDOPS 6
 .irp o,0,1,2,3,4,5
 movsd xmm0,[rbp+_ops+8+32*\o]
 movsd [rbp+_m+8*\o],xmm0
 .endr
.endm
.Lit_cm:
 OPMAT
 lea rcx,[rip+gs_cur+G_CTM]
 lea rdx,[rbp+_m]
 mov r8,rcx
 call matmul
 jmp .Lit_clear
.Lit_BT:
 lea rdx,[rip+identity]
 jmp 6f
.Lit_Tm:
 OPMAT
 lea rdx,[rbp+_m]
6: .irp o,0,16,32
 movups xmm0,[rdx+\o]
 movups [rip+tm_+\o],xmm0
 movups [rip+tlm+\o],xmm0
 .endr
 jmp .Lit_clear
.Lit_TD:
 NEEDOPS 2
 xorpd xmm0,xmm0
 subsd xmm0,[rbp+_ops+8+32]
 movsd [rip+gs_cur+G_TL],xmm0
.Lit_Td:
 NEEDOPS 2
 movsd xmm0,[rbp+_ops+8]
 movsd xmm1,[rbp+_ops+8+32]
 call nextline
 jmp .Lit_clear
.Lit_Tstar:
 call tstar
 jmp .Lit_clear
tstar:
 xorpd xmm0,xmm0
 xorpd xmm1,xmm1
 subsd xmm1,[rip+gs_cur+G_TL]
nextline:                  # Tlm = translate(xmm0,xmm1) x Tlm; Tm = Tlm
 lea rdx,[rip+tlm]
 call xform
 movsd [rdx+32],xmm0
 movsd [rdx+40],xmm1
 .irp o,0,16,32
 movups xmm0,[rdx+\o]
 movups [rip+tm_+\o],xmm0
 .endr
 ret
.macro SETG lbl,fld
\lbl:
 NEEDOPS 1
 mov rax,[rbp+_ops+8]
 mov [rip+gs_cur+\fld],rax
 jmp .Lit_clear
.endm
 SETG .Lit_Tc,G_TC
 SETG .Lit_Tw,G_TW
 SETG .Lit_TL,G_TL
 SETG .Lit_Ts,G_RISE
.Lit_Tz:
 NEEDOPS 1
 movsd xmm0,[rbp+_ops+8]
 divsd xmm0,[rip+c100]
 movsd [rip+gs_cur+G_TH],xmm0
 jmp .Lit_clear
.Lit_Tr:
 NEEDOPS 1
 cvttsd2si eax,[rbp+_ops+8]
 mov [rip+gs_cur+G_TR],eax
 cmp eax,3
 je .Lit_clear
 mov dword ptr [rip+tr_seen],1
 jmp .Lit_clear
.Lit_Tf:
 NEEDOPS 2
 mov rax,[rbp+_ops+8+32]
 mov [rip+gs_cur+G_TFS],rax
 mov qword ptr [rip+gs_cur+G_FONT],0
 cmp dword ptr [rbp+_ops],T_NAME
 jne .Lit_clear
 mov rdx,[rbp+_ops+16]
 mov rcx,[rbp+_ops+24]
 call mkkey
 mov rax,[rbx+S_RES]
 DGET Font
 lea rdx,[rip+keybuf]
 call dget
 call resolve
 test rax,rax
 jz .Lit_clear
 inv loadfont,rax,[rbp+_ops+16],[rbp+_ops+24]
 mov [rip+gs_cur+G_FONT],rax
 jmp .Lit_clear
.Lit_Tj:
 NEEDOPS 1
 xor edi,edi
 xor r15d,r15d
 jmp 7f
.Lit_quote:
 NEEDOPS 1
 call tstar
 mov edi,2
 xor r15d,r15d
 jmp 7f
.Lit_dquote:
 NEEDOPS 3
 mov rax,[rbp+_ops+8]
 mov [rip+gs_cur+G_TW],rax
 mov rax,[rbp+_ops+8+32]
 mov [rip+gs_cur+G_TC],rax
 call tstar
 mov edi,3
 mov r15d,64
7: call run_begin          # string at operand offset r15
 mov eax,[rbp+r15+_ops]
 mov rdx,[rbp+r15+_ops+16]
 mov rcx,[rbp+r15+_ops+24]
 call show
 call run_end
 jmp .Lit_clear
.Lit_TJ:
 NEEDOPS 1
 cmp dword ptr [rbp+_ops],T_LBR
 jne .Lit_clear
 mov edi,1
 call run_begin
 push rsi
 push rsi
 mov rsi,[rbp+_ops+16]
 call lex
8: call lex
 cmp eax,T_STR
 je 2f
 cmp eax,T_HEX
 je 2f
 cmp eax,T_NUM
 jne 9f
 # kerning: move by -n/1000 * Tfs * Th; large gaps read as a space
 movapd xmm1,xmm0
 ucomisd xmm1,[rip+cm180]
 jae 4f
 call addspace
 movapd xmm1,xmm0
4: mulsd xmm0,[rip+gs_cur+G_TFS]
 mulsd xmm0,[rip+gs_cur+G_TH]
 divsd xmm0,[rip+c1000]
 movsd xmm1,[rip+cur_adv]
 subsd xmm1,xmm0
 movsd [rip+cur_adv],xmm1
 jmp 8b
2: call show
 jmp 8b
9: pop rsi
 pop rsi
 call run_end
 jmp .Lit_clear
.Lit_BI:                   # inline image: skip to EI
 call lex
 test eax,eax
 jz .Lit_done
 cmp eax,T_KEY
 jne .Lit_BI
 cmp rcx,2
 jne .Lit_BI
 cmp word ptr [rdx],0x4449
 jne .Lit_BI
 lea r11,[rip+ctab]
2: inc rsi
 mov al,[rsi]
 CHKEOF .Lit_done
 cmp word ptr [rsi],0x4945
 jne 2b
 movzx eax,byte ptr [rsi-1]
 test byte ptr [r11+rax],1
 jz 2b
 movzx eax,byte ptr [rsi+2]
 test byte ptr [r11+rax],1
 jz 2b
 add rsi,2
 jmp .Lit_clear
.Lit_Do:
 NEEDOPS 1
 cmp dword ptr [rip+formdepth],8
 jae .Lit_clear
 mov rdx,[rbp+_ops+16]
 mov rcx,[rbp+_ops+24]
 call mkkey
 mov rax,[rbx+S_RES]
 DGET XObject
 lea rdx,[rip+keybuf]
 call dget
 call resolve
 test rax,rax
 jz .Lit_clear
 mov r13,rax
 mov r15d,[rip+resnum]
 DGET Subtype
 lea rdx,[rip+k_Form]
 call nameis
 je .Lit_form
 mov rax,r13               # a picture: its box is kept (a click of the mask tool covers it)
 DGET Subtype
 lea rdx,[rip+k_Image]
 call nameis
 jne .Lit_clear
 call mk_imgbox
 jmp .Lit_clear
.Lit_form:                  # forms that call each other many times: what they draw is limited
 cmp dword ptr [rip+formleft],0
 jle .Lit_clear
 mov rax,r13
 call strm
 test eax,eax
 jz .Lit_clear
 inv decode,r13
 mov rdi,rax
 mov eax,0x7FFFFFFF
 cmp rdx,rax
 cmova rdx,rax
 lea eax,[rdx+1024]
 sub [rip+formleft],eax
 jo .Lit_clear
 push rdx
 push rdx
 mov ecx,64
 call aalloc
 pop rdx
 pop rdx
 mov [rax+S_BUF],rdi
 mov [rax+S_LEN],rdx
 mov [rax+S_NUM],r15
 mov [rax+S_DICT],r13
 mov rdi,rax
 mov rax,r13
 DGET Resources
 test rax,rax
 jnz 2f
 mov rax,[rbx+S_RES]
2: mov [rdi+S_RES],rax
 call gpush
 mov rax,r13
 DGET Matrix
 lea rcx,[rbp+_m]
 mov edx,6
 call getnums
 cmp eax,6
 jne 3f
 lea rcx,[rip+gs_cur+G_CTM]
 lea rdx,[rbp+_m]
 mov r8,rcx
 call matmul
3: mov eax,[rip+gsbase]
 mov r15d,eax
 mov eax,[rip+gsd]
 mov [rip+gsbase],eax
 mov r13d,eax
 inc dword ptr [rip+formdepth]
 inv interp,rdi
 dec dword ptr [rip+formdepth]
 mov [rip+gsd],r13d
 mov [rip+gsbase],r15d
 call gpop
 jmp .Lit_clear

mkkey:                     # rdx/rcx token -> asciz in keybuf
 push rsi
 push rdi
 mov rsi,rdx
 cmp rcx,127
 jbe 2f
 mov ecx,127
2: lea rdi,[rip+keybuf]
 rep movsb
 mov byte ptr [rdi],0
 pop rdi
 pop rsi
 ret

# run_begin: edi = kind, r14 = operation start, rbx = STREAM -> [cur_run]
PROC run_begin
 mov ecx,256
 call aalloc
 mov [rip+cur_run],rax
 mov [rax+R_STRM],rbx
 mov [rax+R_OPS],r14
 mov [rax+R_KIND],edi
 mov ecx,[rip+tpos]
 lea rdx,[rip+runtext]
 lea rdx,[rdx+rcx*2]
 mov [rax+R_TEXT],rdx
 mov qword ptr [rip+cur_adv],0
 LEAVE_
addspace:                  # add a blank unless the run is empty or ends with one
 mov r8,[rip+cur_run]
 mov r8,[r8+R_TEXT]
 mov eax,[rip+tpos]
 lea rcx,[rip+runtext]
 lea rcx,[rcx+rax*2]
 cmp rcx,r8
 je 2f
 cmp word ptr [rcx-2],32
 je 2f
 mov eax,32
addchar:                   # eax = UTF-16 unit
 mov ecx,[rip+tpos]
 cmp ecx,1048000
 jae 2f
 lea rdx,[rip+runtext]
 mov [rdx+rcx*2],ax
 inc dword ptr [rip+tpos]
2: ret

# show: string token as lex returns it (eax type, rdx start, rcx length).
# Advances [cur_adv]
PROC show
 mov rdi,[rip+gs_cur+G_FONT]
 test rdi,rdi
 jz .Lsh_ret
 call destring             # -> rsi bytes, r12 end
.Lsh_next:
 cmp rsi,r12
 jae .Lsh_ret
 movzx r13d,byte ptr [rsi]
 inc rsi
 mov r14d,1                # bytes in this code
 cmp dword ptr [rdi+F_TYPE0],0
 je 3f
 cmp dword ptr [rdi+F_MODE],1
 jne 2f
 cmp r13d,0x81
 jb 3f
2: cmp rsi,r12
 jae .Lsh_ret
 shl r13d,8
 mov r13b,[rsi]
 inc rsi
 inc r14d
3: mov rax,[rdi+F_USED]
 mov byte ptr [rax+r13],1
 mov ecx,r13d
 call fwidth
 mulsd xmm0,[rdi+F_WSCALE]
 mulsd xmm0,[rip+gs_cur+G_TFS]
 addsd xmm0,[rip+gs_cur+G_TC]
 cmp r14d,1
 jne 4f
 cmp r13d,32
 jne 4f
 addsd xmm0,[rip+gs_cur+G_TW]
4: mulsd xmm0,[rip+gs_cur+G_TH]
 addsd xmm0,[rip+cur_adv]
 movsd [rip+cur_adv],xmm0
 mov ecx,r13d
 call f2uni
 cmp eax,0xFB00            # expand ligatures so they stay editable
 jb 6f
 cmp eax,0xFB04
 ja 6f
 sub eax,0xFB00
 lea rbx,[rip+ligs]
 lea rbx,[rbx+rax*4]
5: movzx eax,byte ptr [rbx]
 test eax,eax
 jz .Lsh_next
 call addchar
 inc rbx
 jmp 5b
6: test eax,eax
 jnz 7f
 mov eax,0xFFFD            # no Unicode value: carry the code in the private use area
 cmp r13d,0x1900
 jae 7f
 lea eax,[r13+0xE000]
7: call addchar
 jmp .Lsh_next
.Lsh_ret:
 LEAVE_

# fwidth: rdi = FONT, ecx = code -> xmm0 glyph units
fwidth:
 cmp dword ptr [rdi+F_MODE],0
 je 2f
 sub ecx,31                # Adobe-Korea1 etc.: CIDs 1..95 are ASCII
 cmp ecx,95
 jbe 2f
 movsd xmm0,[rdi+F_DW]
 ret
2: mov rax,[rdi+F_WID]
 cvtss2sd xmm0,dword ptr [rax+rcx*4]
 ret
# f2uni: rdi = FONT, ecx = code -> eax = UTF-16 unit or 0
f2uni:
 mov rax,[rdi+F_UMAP]
 movzx eax,word ptr [rax+rcx*2]
 test eax,eax
 jnz 2f
 cmp dword ptr [rdi+F_MODE],1
 jne 2f
 jmp ksc2uni
2: ret
PROC ksc2uni,16
 LOC _b,0
 LOC _w,8
 mov dword ptr [rbp+_w],0
 mov r9d,1
 mov [rbp+_b],cl
 cmp ecx,256
 jb 2f
 xchg cl,ch
 mov [rbp+_b],cx
 mov r9d,2
2: inv MultiByteToWideChar,949,0,_b,r9,_w,2
 movzx eax,word ptr [rbp+_w]
 LEAVE_

# destring: eax type, rdx/rcx token -> rsi = bytes, r12 = end (in strtmp)
destring:
 push rdi
 lea rdi,[rip+strtmp]
 mov rsi,rdx
 cmp rcx,0xFFF0
 jbe 2f
 mov ecx,0xFFF0
2: lea r12,[rsi+rcx]
 cmp eax,T_HEX
 jne 3f
 call unhex
 jmp 9f
3: cmp rsi,r12
 jae 9f
 mov al,[rsi]
 inc rsi
 cmp al,0x5C
 je 5f
4: mov [rdi],al
 inc rdi
 jmp 3b
5: mov al,[rsi]
 inc rsi
 cmp al,10
 je 3b
 cmp al,13
 jne 6f
 cmp byte ptr [rsi],10
 jne 3b
 inc rsi
 jmp 3b
6: mov ah,al
 sub ah,'0'
 cmp ah,7
 ja 8f
 movzx eax,ah              # up to three octal digits
 mov ecx,2
7: movzx edx,byte ptr [rsi]
 sub edx,'0'
 cmp edx,7
 ja 4b
 lea eax,[rdx+rax*8]
 inc rsi
 dec ecx
 jnz 7b
 jmp 4b
8: cmp al,'n'
 jne 2f
 mov al,10
2: cmp al,'r'
 jne 2f
 mov al,13
2: cmp al,'t'
 jne 2f
 mov al,9
2: cmp al,'b'
 jne 2f
 mov al,8
2: cmp al,'f'
 jne 4b
 mov al,12
 jmp 4b
9: mov r12,rdi
 lea rsi,[rip+strtmp]
 pop rdi
 ret

# run_end: rsi = behind the operator. Finishes geometry, stores the run, moves Tm
PROC run_end,0x40
 LOC _mm,0
 mov rbx,[rip+cur_run]
 mov [rbx+R_OPE],rsi
 mov eax,[rip+gs_cur+G_TR]
 mov [rbx+R_TR],eax
 mov rax,[rip+gs_cur+G_TFS]
 mov [rbx+R_TFS],rax
 mov rax,[rip+gs_cur+G_TC]
 mov [rbx+R_TC],rax
 mov rax,[rip+gs_cur+G_TW]
 mov [rbx+R_TW],rax
 mov rax,[rip+gs_cur+G_TH]
 mov [rbx+R_TH],rax
 mov rax,[rip+gs_cur+G_RISE]
 mov [rbx+R_RISE],rax
 mov rax,[rip+gs_cur+G_FONT]
 mov [rbx+R_FONT],rax
 movsd xmm6,[rip+cur_adv]
 movsd [rbx+R_ADV],xmm6
 mov eax,[rip+tpos]
 lea rcx,[rip+runtext]
 lea rax,[rcx+rax*2]
 sub rax,[rbx+R_TEXT]
 shr eax,1
 mov [rbx+R_LEN],eax
 lea rcx,[rbx+R_M]
 lea rdx,[rip+tm_]
 lea r8,[rip+gs_cur+G_CTM]
 call matmul
 lea rdx,[rbx+R_M]
 xorpd xmm0,xmm0
 movsd xmm1,[rbx+R_RISE]
 call xform
 movsd [rbx+R_X0],xmm0
 movsd [rbx+R_Y0],xmm1
 movapd xmm0,xmm6
 movsd xmm1,[rbx+R_RISE]
 call xform
 movsd [rbx+R_X1],xmm0
 movsd [rbx+R_Y1],xmm1
 subsd xmm0,[rbx+R_X0]     # direction
 subsd xmm1,[rbx+R_Y0]
 movapd xmm2,xmm0
 movapd xmm3,xmm1
 mulsd xmm2,xmm2
 mulsd xmm3,xmm3
 addsd xmm2,xmm3
 sqrtsd xmm2,xmm2
 ucomisd xmm2,[rip+ceps]
 jbe .Lre_drop
 divsd xmm0,xmm2
 divsd xmm1,xmm2
 movsd [rbx+R_UX],xmm0
 movsd [rbx+R_UY],xmm1
 movsd xmm2,[rbx+R_M+16]   # em height in user space
 movsd xmm3,[rbx+R_M+24]
 mulsd xmm2,xmm2
 mulsd xmm3,xmm3
 addsd xmm2,xmm3
 sqrtsd xmm2,xmm2
 mulsd xmm2,[rbx+R_TFS]
 andpd xmm2,[rip+absmask]
 movsd [rbx+R_SIZE],xmm2
 ucomisd xmm2,[rip+ceps]
 jbe .Lre_drop
 # bounding box of the four corners
 movsd xmm7,[rbx+R_TFS]
 movapd xmm8,xmm7
 mulsd xmm7,[rip+cdesc]
 mulsd xmm8,[rip+casc]
 addsd xmm7,[rbx+R_RISE]
 addsd xmm8,[rbx+R_RISE]
 movsd xmm9,[rip+cbig]     # min x,y / max x,y
 movapd xmm10,xmm9
 xorpd xmm11,xmm11
 subsd xmm11,xmm9
 movapd xmm12,xmm11
 lea rdx,[rbx+R_M]
 xorpd xmm0,xmm0
 movapd xmm1,xmm7
 call corner
 xorpd xmm0,xmm0
 movapd xmm1,xmm8
 call corner
 movapd xmm0,xmm6
 movapd xmm1,xmm7
 call corner
 movapd xmm0,xmm6
 movapd xmm1,xmm8
 call corner
 movsd [rbx+R_BOX],xmm9
 movsd [rbx+R_BOX+8],xmm10
 movsd [rbx+R_BOX+16],xmm11
 movsd [rbx+R_BOX+24],xmm12
 cmp dword ptr [rip+gs_cur+G_TR],3
 je .Lre_drop
 mov rax,[rbx+R_FONT]
 test rax,rax
 jz .Lre_drop
 test dword ptr [rax+F_FLAGS],2
 jnz .Lre_drop
 mov ecx,[rip+nruns]
 cmp ecx,65536
 jae .Lre_drop
 lea rax,[rip+runlist]
 mov [rax+rcx*8],rbx
 inc dword ptr [rip+nruns]
.Lre_drop:
 movapd xmm0,xmm6          # Tm = translate(adv,0) x Tm
 xorpd xmm1,xmm1
 lea rdx,[rip+tm_]
 call xform
 movsd [rdx+32],xmm0
 movsd [rdx+40],xmm1
 LEAVE_

corner:                    # grow the box xmm9..xmm12 by the transformed point
 call xform
 minsd xmm9,xmm0
 minsd xmm10,xmm1
 maxsd xmm11,xmm0
 maxsd xmm12,xmm1
 ret

# ---- fonts -------------------------------------------------------------------
# loadfont: rcx = font dict, rdx/r8 = resource name token -> rax = FONT
PROC loadfont,0x30
 LOC _cp,0
 LOC _nm,8
 LOC _nl,16
 mov r12,rcx
 mov [rbp+_nm],rdx
 mov [rbp+_nl],r8
 mov rbx,[rip+fontlist]
2: test rbx,rbx
 jz 4f
 cmp [rbx+F_DICT],r12
 jne 3f
 cmp [rbx+F_NLEN],r8
 jne 3f
 mov rsi,[rbx+F_NAME]
 mov rdi,rdx
 mov rcx,r8
 repe cmpsb
 jne 3f
 mov rax,rbx
 jmp .Llf_ret
3: mov rbx,[rbx+F_NEXT]
 jmp 2b
4: mov ecx,96
 call aalloc
 mov rbx,rax
 mov [rbx+F_DICT],r12
 mov rax,[rbp+_nm]
 mov [rbx+F_NAME],rax
 mov rax,[rbp+_nl]
 mov [rbx+F_NLEN],rax
 mov rax,[rip+fontlist]
 mov [rbx+F_NEXT],rax
 mov [rip+fontlist],rbx
 mov rax,[rip+c0001]
 mov [rbx+F_WSCALE],rax
 mov rax,r12
 DGETR BaseFont
 test rax,rax
 jz 5f
 mov rsi,rax
 call lex
 call mkkey
 cmp byte ptr [rip+keybuf+6],'+'
 jne 5f
 or dword ptr [rbx+F_FLAGS],1
5: STR rdx,"Bold"
 call keyhas
 jne 6f
 or dword ptr [rbx+F_FLAGS],4
6: mov rax,r12
 DGET Subtype
 lea rdx,[rip+k_Type0]
 call nameis
 je .Llf_type0

 # ---- simple font ----
 mov ecx,2048
 call aalloc
 mov [rbx+F_UMAP],rax
 lea rcx,[rax+512]
 mov [rbx+F_WID],rcx
 lea rcx,[rax+1536]
 mov [rbx+F_USED],rcx
 mov dword ptr [rip+umapmax],255
 mov dword ptr [rbp+_cp],1252
 mov rax,r12
 DGETR Encoding
 mov r13,rax
 test rax,rax
 jz 8f
 mov rsi,r13
 call skipws
 cmp al,'/'
 je 2f
 mov rax,r13
 DGET BaseEncoding
 jmp 3f
2: mov rax,r13
3: lea rdx,[rip+k_MacRomanEncoding]
 call nameis
 jne 8f
 mov dword ptr [rbp+_cp],10000
8: lea rdi,[rip+strtmp]
 xor ecx,ecx
2: mov [rdi+rcx],cl
 inc ecx
 cmp ecx,256
 jb 2b
 inv MultiByteToWideChar,"dword ptr [rbp+_cp]",0,rdi,256,[rbx+F_UMAP],256
 mov rdi,[rbx+F_UMAP]
 xor eax,eax
 mov ecx,8
 rep stosq
 test r13,r13              # /Differences
 jz .Llf_w
 mov rax,r13
 DGETR Differences
 test rax,rax
 jz .Llf_w
 mov rsi,rax
 call lex
 cmp eax,T_LBR
 jne .Llf_w
 xor r14d,r14d
9: call lex
 cmp eax,T_NUM
 jne 2f
 mov r14,r8
 jmp 9b
2: cmp eax,T_NAME
 jne .Llf_w
 cmp r14,255
 ja 9b
 call glyph2uni
 mov rcx,[rbx+F_UMAP]
 mov [rcx+r14*2],ax
 inc r14
 jmp 9b
.Llf_w:
 mov rax,r12
 DGETR Widths
 test rax,rax
 jz .Llf_std
 mov rsi,rax
 mov rax,r12
 DGET FirstChar
 call getnum
 mov r14,r8
 call lex
 cmp eax,T_LBR
 jne .Llf_t3
3: call skipws
 cmp al,']'
 je .Llf_t3
 cmp r14,255
 ja .Llf_t3
 mov rax,rsi
 call getnum
 cvtsd2ss xmm0,xmm0
 mov rcx,[rbx+F_WID]
 movss [rcx+r14*4],xmm0
 inc r14
 call skipval
 test eax,eax
 jnz 3b
.Llf_t3:
 mov rax,r12
 DGET Subtype
 lea rdx,[rip+k_Type3]
 call nameis
 jne .Llf_tu
 mov rax,r12
 DGET FontMatrix
 lea rcx,[rbx+F_WSCALE]
 mov edx,1
 call getnums
 jmp .Llf_tu
.Llf_std:
 inv stdwidths,rbx
 jmp .Llf_tu

 # ---- composite font ----
.Llf_type0:
 mov dword ptr [rbx+F_TYPE0],1
 mov ecx,65536*7
 call aalloc
 mov [rbx+F_UMAP],rax
 lea rcx,[rax+131072]
 mov [rbx+F_WID],rcx
 lea rcx,[rax+131072+262144]
 mov [rbx+F_USED],rcx
 mov dword ptr [rip+umapmax],65535
 xor r13d,r13d
 mov rax,r12
 DGETR DescendantFonts
 test rax,rax
 jz 2f
 mov rsi,rax
 call lex
 call skipws
 mov rax,rsi
 call resolve
 mov r13,rax
2: mov rax,0x408F400000000000 # default width 1000
 mov [rbx+F_DW],rax
 mov rax,r13
 DGET DW
 call getnum
 test eax,eax
 jz 3f
 movsd [rbx+F_DW],xmm0
3: cvtsd2ss xmm0,[rbx+F_DW]
 movd eax,xmm0
 mov rdi,[rbx+F_WID]
 mov ecx,65536
 rep stosd
 mov rax,r13
 DGETR W
 test rax,rax
 jz .Llf_enc
 mov rsi,rax
 mov r13,[rbx+F_WID]
 call lex
4: call lex                # c [w...] | c1 c2 w
 cmp eax,T_NUM
 jne .Llf_enc
 mov r14,r8
 call skipws
 mov rax,rsi
 push rsi
 push rsi
 call resolve
 mov rsi,rax
 pop rcx
 pop rcx
 test rax,rax
 jz .Llf_enc
 mov rdi,rcx               # rdi = raw position of the second entry
 call lex
 cmp eax,T_LBR
 jne 6f
5: call skipws
 cmp al,']'
 je 8f
 mov rax,rsi
 call getnum
 test eax,eax
 jz 8f
 cmp r14,65535
 ja 8f
 cvtsd2ss xmm0,xmm0
 movss [r13+r14*4],xmm0
 inc r14
 call skipval
 jmp 5b
8: mov rsi,rdi
 call skipval
 test eax,eax
 jnz 4b
 jmp .Llf_enc
6: cmp eax,T_NUM
 jne .Llf_enc
 mov r15,r8
 mov rsi,rdi
 call skipval
 call skipws
 mov rax,rsi
 call getnum
 cvtsd2ss xmm6,xmm0
 call skipval
7: cmp r14,r15
 ja 4b
 cmp r14,65535
 ja 4b
 movss [r13+r14*4],xmm6
 inc r14
 jmp 7b
.Llf_enc:
 mov rax,r12
 DGETR Encoding
 test rax,rax
 jz .Llf_tu
 mov rsi,rax
 call lex
 cmp eax,T_NAME
 jne .Llf_tu
 cmp byte ptr [rdx+rcx-1],'V'
 jne 2f
 or dword ptr [rbx+F_FLAGS],2
2: mov eax,[rdx]
 and eax,0xFFFFFF
 cmp eax,0x43534B          # KSC...
 jne 3f
 mov dword ptr [rbx+F_MODE],1
3: cmp eax,0x696E55          # Uni...
 jne .Llf_tu
 mov dword ptr [rbx+F_MODE],2
 mov rdi,[rbx+F_UMAP]
 xor eax,eax
4: mov [rdi+rax*2],ax
 inc eax
 cmp eax,65536
 jb 4b
.Llf_tu:
 mov rax,r12
 DGET ToUnicode
 call strm                 # (a name, or a reference to nothing: as if there were none)
 test eax,eax
 jz 2f
 mov rax,r12
 DGETR ToUnicode
 inv tounicode,rax,[rbx+F_UMAP]
2: mov rax,rbx
.Llf_ret:
 LEAVE_
keyhas:                    # ZF set when keybuf contains the 4 characters at rdx
 mov edx,[rdx]
 lea rcx,[rip+keybuf]
2: cmp byte ptr [rcx],0
 je 3f
 cmp [rcx],edx
 je 4f
 inc rcx
 jmp 2b
3: or ecx,1
4: ret

# stdwidths: rcx = FONT without /Widths (standard 14): take metrics from the
# metric-compatible Windows faces. keybuf still holds the base font name
PROC stdwidths,32
 LOC _w,0
 LOC _dc,8
 LOC _old,16
 mov rbx,rcx
 mov rax,[rbx+F_DICT]
 DGETR BaseFont
 test rax,rax
 jz 2f
 mov rsi,rax
 call lex
 call mkkey
2: STR rsi,"Arial"
 STR rdx,"Time"
 call keyhas
 jne 3f
 STR rsi,"Times New Roman"
3: STR rdx,"Cour"
 call keyhas
 jne 4f
 STR rsi,"Courier New"
4: mov edi,400
 test dword ptr [rbx+F_FLAGS],4
 jz 5f
 mov edi,700
5: inv u8w,rsi
 mov rsi,rax
 inv mkfont,rsi,1000,rdi
 mov r12,rax
 inv CreateCompatibleDC,0
 mov [rbp+_dc],rax
 inv SelectObject,rax,r12
 mov [rbp+_old],rax
 xor r13d,r13d
6: mov rax,[rbx+F_UMAP]
 movzx edx,word ptr [rax+r13*2]
 test edx,edx
 jz 7f
 inv GetCharWidth32W,[rbp+_dc],rdx,rdx,_w
 cvtsi2ss xmm0,dword ptr [rbp+_w]
 mov rax,[rbx+F_WID]
 movss [rax+r13*4],xmm0
7: inc r13d
 cmp r13d,256
 jb 6b
 inv SelectObject,[rbp+_dc],[rbp+_old]
 inv DeleteDC,[rbp+_dc]
 inv DeleteObject,r12
 LEAVE_

# tounicode: rcx = CMap stream, rdx = WORD map
PROC tounicode
 mov rdi,rdx
 call decode
 mov rsi,rax
2: call lex
 test eax,eax
 jz 9f
 cmp eax,T_KEY
 jne 2b
 lea r8,[rip+k_beginbfchar]
 call nameq
 je 3f
 lea r8,[rip+k_beginbfrange]
 call nameq
 jne 2b
4: call lex                # <lo> <hi> <dst> | <lo> <hi> [<dst>...]
 cmp eax,T_HEX
 jne 2b
 call hexint
 mov r12,rax
 call lex
 call hexint
 mov r13,rax
 call lex
 cmp eax,T_LBR
 je 6f
 cmp eax,T_HEX
 jne 2b
 call hexuni
5: cmp r12,r13
 ja 4b
 call .Ltu_in
 ja 4b
 mov [rdi+r12*2],ax
 inc eax
 inc r12
 jmp 5b
6: call lex
 cmp eax,T_HEX
 jne 4b
 call hexuni
 call .Ltu_in
 ja 6b
 mov [rdi+r12*2],ax
 inc r12
 jmp 6b
3: call lex
 cmp eax,T_HEX
 jne 2b
 call hexint
 mov r12,rax
 call lex
 cmp eax,T_HEX
 jne 2b
 call hexuni
 call .Ltu_in
 ja 3b
 mov [rdi+r12*2],ax
 jmp 3b
9: LEAVE_
.Ltu_in:                   # flags: the code r12 (64 bits) against the last one of the map
 mov ecx,[rip+umapmax]
 cmp r12,rcx
 ret
hexint:                    # rdx/rcx hex digits -> rax
 xor r8d,r8d
2: dec rcx
 js 3f
 mov al,[rdx]
 inc rdx
 call hexval
 test eax,eax
 js 2b
 shl r8,4
 or r8,rax
 jmp 2b
3: mov rax,r8
 ret
hexuni:                    # destination string -> one UTF-16 unit (ligatures folded)
 call hexint
 cmp rax,0xFFFF
 jbe 4f
 lea r8,[rip+ligcodes]
 mov ecx,5
2: cmp [r8],rax
 je 3f
 add r8,16
 dec ecx
 jnz 2b
5: cmp rax,0xFFFF          # otherwise keep the first unit
 jbe 4f
 shr rax,16
 jmp 5b
3: mov eax,[r8+8]
4: ret

# glyph2uni: rdx/rcx glyph name -> eax = UTF-16 unit or 0
glyph2uni:
 cmp rcx,1
 jne 2f
 movzx eax,byte ptr [rdx]
 ret
2: push rsi
 push rdi
 push rbx
 cmp rcx,7                 # uniXXXX
 jne 3f
 mov eax,[rdx]
 and eax,0xFFFFFF
 cmp eax,0x696E75
 jne 3f
 add rdx,3
 mov ecx,4
 call hexint
 jmp 9f
3: lea rdi,[rip+gnames]
 mov ebx,0x20              # running code
4: mov al,[rdi]
 test al,al
 jz 8f
 cmp al,1                  # 1,word = set the running code
 jne 5f
 movzx ebx,word ptr [rdi+1]
 add rdi,3
 jmp 4b
5: xor esi,esi
6: mov al,[rdi]
 inc rdi
 cmp al,32
 jbe 7f
 cmp rsi,rcx
 jae 65f
 cmp al,[rdx+rsi]
 jne 65f
 inc rsi
 jmp 6b
65: or rsi,-1              # mismatch: run to the separator
 jmp 6b
7: cmp rsi,rcx
 je 75f
 inc ebx
 jmp 4b
75: mov eax,ebx
 jmp 9f
8: xor eax,eax
9: pop rbx
 pop rdi
 pop rsi
 ret

# ---- lines -------------------------------------------------------------------
# hit: xmm0,xmm1 = user space point -> rax = topmost RUN or 0
hit:
 mov ecx,[rip+nruns]
 lea rdx,[rip+runlist]
2: dec ecx
 js 3f
 mov rax,[rdx+rcx*8]
 ucomisd xmm0,[rax+R_BOX]
 jb 2b
 ucomisd xmm1,[rax+R_BOX+8]
 jb 2b
 ucomisd xmm0,[rax+R_BOX+16]
 ja 2b
 ucomisd xmm1,[rax+R_BOX+24]
 ja 2b
 ret
3: xor eax,eax
 ret

# group: rcx = RUN -> grp[grpn] = runs of the same visual line, left to right,
#        grpbox = union box, grptext/grplen = joined text
PROC group
 mov rbx,rcx
 mov ecx,[rip+nruns]
 lea rsi,[rip+runlist]
 movsd xmm6,[rbx+R_UX]
 movsd xmm7,[rbx+R_UY]
2: dec ecx
 js 3f
 mov rax,[rsi+rcx*8]
 mov dword ptr [rax+R_MARK],0
 movsd xmm0,[rax+R_X0]     # position along the line
 movsd xmm1,[rax+R_Y0]
 mulsd xmm0,xmm6
 mulsd xmm1,xmm7
 addsd xmm0,xmm1
 movsd [rax+R_A0],xmm0
 movsd xmm0,[rax+R_X1]
 movsd xmm1,[rax+R_Y1]
 mulsd xmm0,xmm6
 mulsd xmm1,xmm7
 addsd xmm0,xmm1
 movsd [rax+R_A1],xmm0
 jmp 2b
3: lea rdi,[rip+grp]
 mov [rdi],rbx
 mov r12d,1
 mov dword ptr [rbx+R_MARK],1
 movsd xmm8,[rbx+R_A0]
 movsd xmm9,[rbx+R_A1]
 movsd xmm10,[rbx+R_SIZE]
4: xor r13d,r13d           # grow until nothing more attaches
 xor ecx,ecx
5: cmp ecx,[rip+nruns]
 jae 6f
 mov rax,[rsi+rcx*8]
 inc ecx
 cmp dword ptr [rax+R_MARK],0
 jne 5b
 mov rdx,[rbx+R_STRM]
 cmp [rax+R_STRM],rdx
 jne 5b
 movsd xmm0,[rax+R_UX]     # same direction
 movsd xmm1,[rax+R_UY]
 mulsd xmm0,xmm6
 mulsd xmm1,xmm7
 addsd xmm0,xmm1
 ucomisd xmm0,[rip+c099]
 jb 5b
 movsd xmm0,[rax+R_X0]     # same baseline
 movsd xmm1,[rax+R_Y0]
 subsd xmm0,[rbx+R_X0]
 subsd xmm1,[rbx+R_Y0]
 mulsd xmm0,xmm7
 mulsd xmm1,xmm6
 subsd xmm1,xmm0
 andpd xmm1,[rip+absmask]
 movapd xmm2,xmm10
 mulsd xmm2,[rip+c025]
 ucomisd xmm1,xmm2
 ja 5b
 movsd xmm0,[rax+R_SIZE]   # similar size
 divsd xmm0,xmm10
 ucomisd xmm0,[rip+c06]
 jb 5b
 ucomisd xmm0,[rip+c16]
 ja 5b
 movapd xmm2,xmm10         # close enough
 mulsd xmm2,[rip+c12]
 movapd xmm3,xmm9
 addsd xmm3,xmm2
 ucomisd xmm3,[rax+R_A0]
 jb 5b
 movapd xmm3,xmm8
 subsd xmm3,xmm2
 ucomisd xmm3,[rax+R_A1]
 ja 5b
 cmp r12d,4096
 jae 6f
 mov dword ptr [rax+R_MARK],1
 minsd xmm8,[rax+R_A0]
 maxsd xmm9,[rax+R_A1]
 inc r13d
 movsd xmm0,[rax+R_A0]     # insertion sort
 mov edx,r12d
7: test edx,edx
 jz 8f
 mov r8,[rdi+rdx*8-8]
 ucomisd xmm0,[r8+R_A0]
 jae 8f
 mov [rdi+rdx*8],r8
 dec edx
 jmp 7b
8: mov [rdi+rdx*8],rax
 inc r12d
 jmp 5b
6: test r13d,r13d
 jnz 4b
 mov [rip+grpn],r12d
 # union box and text
 movupd xmm4,[rbx+R_BOX]
 movupd xmm5,[rbx+R_BOX+16]
 xor r13d,r13d             # text length
 xor ecx,ecx
 lea r8,[rip+grptext]
9: mov rax,[rdi+rcx*8]
 movupd xmm0,[rax+R_BOX]
 minpd xmm4,xmm0
 movupd xmm0,[rax+R_BOX+16]
 maxpd xmm5,xmm0
 test ecx,ecx
 jz 2f
 mov rdx,[rdi+rcx*8-8]     # gap to the previous run
 movsd xmm0,[rax+R_A0]
 subsd xmm0,[rdx+R_A1]
 movapd xmm1,xmm10
 mulsd xmm1,[rip+c018]
 ucomisd xmm0,xmm1
 jbe 2f
 test r13d,r13d
 jz 2f
 cmp word ptr [r8+r13*2-2],32
 je 2f
 cmp dword ptr [rax+R_LEN],0
 je 2f
 mov rdx,[rax+R_TEXT]
 cmp word ptr [rdx],32
 je 2f
 mov word ptr [r8+r13*2],32
 inc r13d
2: mov edx,[rax+R_LEN]
 mov r9,[rax+R_TEXT]
3: test edx,edx
 jz 4f
 cmp r13d,4000
 jae 4f
 mov r10w,[r9]
 mov [r8+r13*2],r10w
 add r9,2
 inc r13d
 dec edx
 jmp 3b
4: inc ecx
 cmp ecx,r12d
 jb 9b
 mov word ptr [r8+r13*2],0
 mov [rip+grplen],r13d
 movupd [rip+grpbox],xmm4
 movupd [rip+grpbox+16],xmm5
 mov eax,1
 LEAVE_
