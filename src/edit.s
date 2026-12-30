# ============================================================================
#  edit.s - content editing. Every edit is appended to the in-memory document as
#  a standard PDF incremental update, so undo is just "shorten the document" and
#  the original bytes are never touched.
# ============================================================================

# ---- transaction ---------------------------------------------------------------
tx_begin:
 mov rax,[rip+docbuf]
 add rax,[rip+doclen]
 mov [rip+wp],rax
 mov dword ptr [rip+txn],0
 mov rax,[rip+trailer]     # never reuse numbers of free objects
 DGET Size
 call getnum
 cmp r8,MAXOBJ
 ja 2f
 cmp r8d,[rip+objmax]
 jbe 2f
 mov [rip+objmax],r8d
2: WS "\n"
 ret
newnum:                    # -> eax = fresh object number
 mov eax,[rip+objmax]
 cmp eax,MAXOBJ-1
 jae 2f
 inc dword ptr [rip+objmax]
 ret
2: THROW E_STRUCT
tx_obj:                    # eax = object number: record it, write "n g obj"
 push rbx
 mov ebx,eax
 mov ecx,[rip+txn]
 inc dword ptr [rip+txn]
 shl ecx,4
 test ecx,0xFFFF           # the list is committed in 64 KB steps
 jnz 2f
 call tx_grow
2: mov rdx,[rip+txlist]
 add rdx,rcx
 mov [rdx],ebx
 mov rcx,[rip+wp]
 xor eax,eax
 cmp dword ptr [rip+swapped],0
 jne 3f
 sub rcx,[rip+docbuf]
 mov eax,ebx
 shl rax,4
 add rax,[rip+objtab]
 mov rax,[rax+8]
 shr rax,48
 jmp 4f
3: sub rcx,[rip+sw_docbuf] # importing: always a new object
4: mov [rdx+8],rcx
 mov [rdx+4],eax
 push rax
 mov eax,ebx
 call wint
 WS " "
 pop rax
 call wint
 WS " obj\n"
 pop rbx
 ret
PROC tx_grow               # rcx = byte offset in txlist (kept)
 mov rbx,rcx
 add rcx,[rip+txlist]
 inv VirtualAlloc,rcx,0x10000,0x1000,4
 mov rcx,rbx
 test rax,rax
 jnz 2f
 THROW E_MEMORY
2: LEAVE_
st_begin:                  # open a stream dictionary with a patchable /Length
 WS "<< /Length "
 mov rax,[rip+wp]
 mov [rip+st_lenpos],rax
 WS "          "
 ret
st_data:                   # close the dictionary, start the data
 WS " >>\nstream\n"
 mov rax,[rip+wp]
 mov [rip+st_start],rax
 ret
st_end:
 mov rax,[rip+wp]
 sub rax,[rip+st_start]
 mov rcx,[rip+st_lenpos]
 add rcx,10
 mov r8d,10
2: xor edx,edx
 div r8
 add dl,'0'
 dec rcx
 mov [rcx],dl
 test rax,rax
 jnz 2b
 WS "\nendstream\nendobj\n"
 ret

# dict_copy: rcx = dict value (or 0), rdx = key list to leave out
#            (asciz strings, closed by an empty one)
PROC dict_copy
 mov r12,rdx
 mov rax,rcx
 call resolve
 test rax,rax
 jz 9f
 mov rsi,rax
 call lex
 cmp eax,T_DICT
 jne 9f
2: call lex
 test eax,eax
 jz 9f
 cmp eax,T_EDICT
 je 9f
 cmp eax,T_NAME
 jne 2b
 mov rbx,rdx
 mov rdi,rcx
 mov r8,r12
3: cmp byte ptr [r8],0
 je 5f
 call nameq
 je 7f
4: inc r8
 cmp byte ptr [r8-1],0
 jne 4b
 jmp 3b
5: WS "/"
 mov rdx,rbx
 mov rcx,rdi
 call wmem
 WS " "
 call skipws
 mov rbx,rsi
 call skipval
 test eax,eax
 jz 9f
 mov rdx,rbx
 mov rcx,rsi
 sub rcx,rbx
 call wval
 WS "\n"
 jmp 2b
7: call skipval
 test eax,eax
 jnz 2b
9: LEAVE_

# write_res: /Resources with one entry added.
#  rcx = old resources, rdx = category key list, r8 = new entry text,
#  r9 = key list to drop from the old category
PROC write_res
 mov rbx,rcx
 mov r12,rdx
 mov r13,r8
 mov r14,r9
 WS "/Resources <<\n"
 inv dict_copy,rbx,r12
 WS "/"
 mov rdx,r12
 call wstr
 WS " <<\n"
 mov rax,rbx
 mov rdx,r12
 call dget
 inv dict_copy,rax,r14
 mov rdx,r13
 call wstr
 WS " >>\n>>\n"
 LEAVE_

# tx_end: cross-reference section + trailer in the same flavour as the file uses
PROC tx_end
 cmp dword ptr [rip+xrefstm],0
 je 2f
 call newnum
 mov edi,eax
 mov rax,[rip+wp]
 sub rax,[rip+docbuf]
 mov r14,rax
 mov eax,edi
 call tx_obj
 jmp 3f
2: mov r14,[rip+wp]
 sub r14,[rip+docbuf]
3: mov rsi,[rip+txlist]    # sort by object number
 mov r12d,[rip+txn]
 mov ecx,1
4: cmp ecx,r12d
 jae 6f
 BZ_BEAT
 mov edx,ecx
5: test edx,edx
 jz 55f
 mov r8d,edx
 shl r8d,4
 add r8,rsi
 mov eax,[r8]
 cmp eax,[r8-16]
 jae 55f
 movups xmm0,[r8]
 movups xmm1,[r8-16]
 movups [r8],xmm1
 movups [r8-16],xmm0
 dec edx
 jmp 5b
55: inc ecx
 jmp 4b
6: cmp dword ptr [rip+xrefstm],0
 je .Ltx_classic
 call st_begin
 WS "/Type /XRef /W [1 8 2] /Index ["
 xor ebx,ebx
7: mov ecx,ebx
 shl ecx,4
 mov eax,[rsi+rcx]
 call wint
 WS " "
 call .Ltx_run
 add ebx,eax
 call wint
 WS " "
 cmp ebx,r12d
 jb 7b
 WS "]\n"
 call .Ltx_common
 call st_data
 xor ebx,ebx
8: mov r13d,ebx
 shl r13d,4
 add r13,rsi
 mov byte ptr [rip+xent],1
 mov rax,[r13+8]
 bswap rax
 mov [rip+xent+1],rax
 mov eax,[r13+4]
 xchg al,ah
 mov [rip+xent+9],ax
 lea rdx,[rip+xent]
 mov ecx,11
 call wmem
 inc ebx
 cmp ebx,r12d
 jb 8b
 call st_end
 jmp .Ltx_tail
.Ltx_common:               # /Size /Prev and everything inherited from the trailer
 WS "/Size "
 mov eax,[rip+objmax]
 call wint
 WS " /Prev "
 mov rax,[rip+prevxref]
 call wint
 WS "\n"
 inv dict_copy,[rip+trailer],+sk_trailer
 ret
.Ltx_run:                  # ebx = entry -> eax = how many consecutive numbers follow
 mov edx,ebx
 shl edx,4
 mov ecx,[rsi+rdx]
 xor eax,eax
2: inc eax
 lea edx,[rbx+rax]
 cmp edx,r12d
 jae 3f
 shl edx,4
 mov edx,[rsi+rdx]
 sub edx,ecx
 cmp edx,eax
 je 2b
3: ret
.Ltx_classic:
 WS "xref\n"
 xor ebx,ebx
8: mov r13d,ebx            # one subsection per run of numbers
 shl r13d,4
 add r13,rsi
 mov eax,[r13]
 call wint
 WS " "
 call .Ltx_run
 mov r15d,eax
 call wint
 WS "\n"
9: STR rdx,"%010u %05u n \n"
 inv wsprintfA,+fmtbuf,rdx,"dword ptr [r13+8]","dword ptr [r13+4]"
 lea rdx,[rip+fmtbuf]
 call wstr
 add r13,16
 inc ebx
 dec r15d
 jnz 9b
 cmp ebx,r12d
 jb 8b
 WS "trailer\n<< "
 call .Ltx_common
 WS ">>\n"
.Ltx_tail:
 WS "startxref\n"
 mov rax,r14
 call wint
 WS "\n%%EOF\n"
 mov rax,[rip+wp]
 sub rax,[rip+docbuf]
 mov [rip+doclen],rax
 call seal_doc
 mov eax,1
 LEAVE_

# ---- replacing a line of text ----------------------------------------------------
# findcode: rdi = FONT, eax = UTF-16 unit -> ecx = character code, or -1
#  Codes of subset fonts are only trusted when the page already shows them: then
#  the glyph is certainly embedded.
PROC findcode,16
 LOC _b,0
 LOC _d,8
 mov r8,[rdi+F_UMAP]
 mov r9,[rdi+F_USED]
 mov r10,[rdi+F_WID]
 cmp eax,0xE000            # undecodable glyph carried through the editor
 jb 2f
 cmp eax,0xF900
 jae 2f
 lea ecx,[rax-0xE000]
 cmp dword ptr [rdi+F_TYPE0],0
 jne 12f
 cmp ecx,255
 ja 2f
12: cmp word ptr [r8+rcx*2],0
 jne 2f
 cmp byte ptr [r9+rcx],0
 jne 9f
2: cmp dword ptr [rdi+F_MODE],0
 jne 5f
 mov edx,255
 cmp dword ptr [rdi+F_TYPE0],0
 je 3f
 mov edx,65535
3: xor ecx,ecx
4: cmp [r8+rcx*2],ax
 je 6f
44: inc ecx
 cmp ecx,edx
 jbe 4b
8: or ecx,-1
9: movsxd rcx,ecx
 LEAVE_
6: cmp byte ptr [r9+rcx],0
 jne 9b
 cmp dword ptr [rdi+F_TYPE0],0
 jne 44b
 test dword ptr [rdi+F_FLAGS],1
 jnz 44b
 xorps xmm0,xmm0
 ucomiss xmm0,dword ptr [r10+rcx*4]
 jae 44b
 jmp 9b
5: mov ecx,eax             # predefined CJK CMaps
 cmp dword ptr [rdi+F_MODE],2
 je 7f
 mov [rbp+_b],eax
 mov dword ptr [rbp+_d],0
 inv WideCharToMultiByte,949,0,_b,1,+numbuf,4,0,_d
 cmp dword ptr [rbp+_d],0
 jne 8b
 movzx ecx,byte ptr [rip+numbuf]
 cmp eax,2
 jne 7f
 shl ecx,8
 mov cl,[rip+numbuf+1]
7: test dword ptr [rdi+F_FLAGS],1
 jz 9b
 mov r9,[rdi+F_USED]
 cmp byte ptr [r9+rcx],0
 jne 9b
 jmp 8b

PROC ed_replace,0x60       # rcx = UTF-16 text, edx = length; works on grp[]
 LOC _page,0
 LOC _last,8
 LOC _nadv,16
 LOC _cnum,24
 mov r12,rcx
 mov r13d,edx
 mov rbx,[rip+grp]         # leader
 lea rdi,[rip+chfont]
 xor eax,eax
 mov ecx,4096
 rep stosq
 mov dword ptr [rip+fb_need],0
 xor r14d,r14d
 mov rsi,[rbx+R_FONT]      # font preferred for the next character
.Ler_char:
 cmp r14d,r13d
 jae .Ler_chosen
 mov rdi,rsi
 movzx eax,word ptr [r12+r14*2]
 call findcode
 test ecx,ecx
 jns 4f
 xor r15d,r15d
3: cmp r15d,[rip+grpn]
 jae 5f
 lea rax,[rip+grp]
 mov rax,[rax+r15*8]
 inc r15d
 mov rdi,[rax+R_FONT]
 cmp rdi,rsi
 je 3b
 movzx eax,word ptr [r12+r14*2]
 call findcode
 test ecx,ecx
 js 3b
4: lea rax,[rip+chfont]
 mov [rax+r14*8],rdi
 lea rax,[rip+chcode]
 mov [rax+r14*4],ecx
 cmp word ptr [r12+r14*2],32
 je 6f
 mov rsi,rdi
 jmp 6f
5: mov dword ptr [rip+fb_need],1
6: inc r14d
 jmp .Ler_char
.Ler_chosen:
 call tx_begin
 cmp dword ptr [rip+fb_need],0
 je 2f
 mov rax,[rbx+R_FONT]
 mov eax,[rax+F_FLAGS]
 and eax,4
 inv fb_build,r12,r13,eax,0
2: mov rdi,[rbx+R_STRM]
 mov eax,[rdi+S_NUM]
 test eax,eax
 jnz .Ler_form
 call newnum               # page: new content stream + new page object
 mov [rbp+_cnum],eax
 mov eax,[rip+pg_num]
 call tx_obj
 WS "<< "
 lea rdx,[rip+sk_contents]
 cmp dword ptr [rip+fb_need],0
 je 3f
 lea rdx,[rip+sk_contres]
3: inv dict_copy,[rip+pg_ptr],rdx
 WS "/Contents "
 mov eax,[rbp+_cnum]
 call wref
 call .Ler_res
 WS ">>\nendobj\n"
 mov eax,[rbp+_cnum]
 call tx_obj
 call st_begin
 jmp .Ler_body
.Ler_res:
 cmp dword ptr [rip+fb_need],0
 je 4f
 inv write_res,[rdi+S_RES],+sk_font,+fb_entry,+sk_none
4: ret
.Ler_form:
 call tx_obj
 call st_begin
 lea rdx,[rip+sk_stream]
 cmp dword ptr [rip+fb_need],0
 je 5f
 lea rdx,[rip+sk_streamres]
5: inv dict_copy,[rdi+S_DICT],rdx
 call .Ler_res
.Ler_body:
 call st_data
 mov rsi,[rdi+S_BUF]       # copy cursor
 xor r14d,r14d             # last handled operator position
.Ler_run:
 xor r15d,r15d             # next group member in stream order
 or r9,-1
 xor ecx,ecx
 lea rdx,[rip+grp]
6: mov rax,[rdx+rcx*8]
 mov r8,[rax+R_OPS]
 cmp r8,r14
 jbe 7f
 cmp r8,r9
 jae 7f
 mov r9,r8
 mov r15,rax
7: inc ecx
 cmp ecx,[rip+grpn]
 jb 6b
 test r15,r15
 jz .Ler_tail
 mov r14,[r15+R_OPS]
 mov rdx,rsi
 mov rcx,r14
 sub rcx,rsi
 call wmem
 mov rsi,[r15+R_OPE]
 WS "\n"
 cmp dword ptr [r15+R_KIND],2
 jb 9f
 je 8f
 movsd xmm0,[r15+R_TW]
 call wnum
 WS "Tw "
 movsd xmm0,[r15+R_TC]
 call wnum
 WS "Tc "
8: WS "T* "
9: mov qword ptr [rbp+_nadv],0
 cmp r15,rbx
 jne 2f
 inv ed_show,rbx,r12,r13
 movsd [rbp+_nadv],xmm0
2: movsd xmm0,[rbp+_nadv]  # restore the pen position of the original operator
 subsd xmm0,[r15+R_ADV]
 mulsd xmm0,[rip+c1000]
 divsd xmm0,[r15+R_TFS]
 divsd xmm0,[r15+R_TH]
 movapd xmm1,xmm0
 andpd xmm1,[rip+absmask]
 ucomisd xmm1,[rip+ceps]
 jbe 3f
 movsd [rbp+_nadv],xmm0
 WS "["
 movsd xmm0,[rbp+_nadv]
 call wnum
 WS "] TJ"
3: WS "\n"
 jmp .Ler_run
.Ler_tail:
 mov rdx,rsi
 mov rcx,[rdi+S_BUF]
 add rcx,[rdi+S_LEN]
 sub rcx,rsi
 call wmem
 call st_end
 cmp dword ptr [rip+fb_need],0
 je 4f
 call fb_write
4: call tx_end
 LEAVE_

# ed_show: rcx = leader RUN, rdx = text, r8 = length -> xmm0 = advance.
# Emits the characters using the fonts picked in chfont/chcode (0 = fallback)
PROC ed_show,16
 LOC _adv,0
 mov rbx,rcx
 mov r12,rdx
 mov r13d,r8d
 xorpd xmm0,xmm0
 movsd [rbp+_adv],xmm0
 mov rsi,[rbx+R_FONT]      # font currently selected in the stream
 xor r14d,r14d
.Les_seg:
 cmp r14d,r13d
 jae .Les_end
 lea rax,[rip+chfont]
 mov rdi,[rax+r14*8]
 cmp rdi,rsi
 je 3f
 mov rsi,rdi
 call .Les_tf
3: WS "<"
4: test rdi,rdi
 jnz 5f
 movzx eax,word ptr [r12+r14*2]
 call fb_gid
 mov r15d,eax
 call whex4
 lea rax,[rip+fb_w]
 movsd xmm0,[rax+r15*8]
 mulsd xmm0,[rip+c0001]
 mulsd xmm0,[rbx+R_TFS]
 addsd xmm0,[rbx+R_TC]
 jmp 8f
5: lea rax,[rip+chcode]
 mov r15d,[rax+r14*4]
 mov eax,r15d
 cmp dword ptr [rdi+F_TYPE0],0
 je 6f
 cmp dword ptr [rdi+F_MODE],1
 jne 55f
 cmp eax,256
 jb 6f
55: call whex4
 jmp 7f
6: call whex2
7: mov ecx,r15d
 call fwidth
 mulsd xmm0,[rdi+F_WSCALE]
 mulsd xmm0,[rbx+R_TFS]
 addsd xmm0,[rbx+R_TC]
 cmp r15d,32
 jne 8f
 cmp dword ptr [rdi+F_TYPE0],0
 jne 8f
 addsd xmm0,[rbx+R_TW]
8: mulsd xmm0,[rbx+R_TH]
 addsd xmm0,[rbp+_adv]
 movsd [rbp+_adv],xmm0
 inc r14d
 cmp r14d,r13d
 jae 9f
 lea rax,[rip+chfont]
 cmp [rax+r14*8],rdi
 je 4b
9: WS "> Tj "
 jmp .Les_seg
.Les_end:
 cmp rsi,[rbx+R_FONT]
 je 2f
 mov rsi,[rbx+R_FONT]
 call .Les_tf
2: movsd xmm0,[rbp+_adv]
 LEAVE_
.Les_tf:                   # select font rsi (0 = fallback) at the run's size
 WS "/"
 test rsi,rsi
 jnz 3f
 lea rdx,[rip+fb_name]
 call wstr
 jmp 4f
3: mov rdx,[rsi+F_NAME]
 mov rcx,[rsi+F_NLEN]
 call wmem
4: WS " "
 movsd xmm0,[rbx+R_TFS]
 call wnum
 WS "Tf "
 ret

# ---- appending new content to the page --------------------------------------------
# ap_begin: rcx = category list (or 0), rdx = entry text, r8 = entry key list.
# Wraps the old contents in q/Q and leaves a new content stream open
PROC ap_begin
 mov r13,rcx
 mov r14,rdx
 mov r15,r8
 call newnum
 mov esi,eax
 call newnum
 mov edi,eax
 mov eax,esi
 call tx_obj
 call st_begin
 call st_data
 WS "q\n"
 call st_end
 mov eax,[rip+pg_num]
 call tx_obj
 WS "<< "
 lea rdx,[rip+sk_contents]
 test r13,r13
 jz 2f
 lea rdx,[rip+sk_contres]
2: inv dict_copy,[rip+pg_ptr],rdx
 WS "/Contents ["
 mov eax,esi
 call wref
 mov rax,[rip+pg_ptr]
 DGET Contents
 mov rbx,rax
 call resolve
 test rax,rax
 jz 6f
 mov rsi,rax
 call skipws
 cmp al,'['
 je 3f
 mov rsi,rbx
 mov rbx,rsi
 call skipval
 mov rcx,rsi
 jmp 4f
3: lea rbx,[rsi+1]
 call skipval
 lea rcx,[rsi-1]
4: mov rdx,rbx
 sub rcx,rbx
 call wmem
6: WS " "
 mov eax,edi
 call wref
 WS "]\n"
 test r13,r13
 jz 7f
 inv write_res,[rip+pg_attr],r13,r14,r15
7: WS ">>\nendobj\n"
 mov eax,edi
 call tx_obj
 call st_begin
 call st_data
 mov ebx,[rip+pg_qdepth]
8: WS "\nQ"
 dec ebx
 jns 8b
 WS "\nq\n"
 LEAVE_
wcolor:                    # ecx = COLORREF -> "r g b "
 push rbx
 push rsi
 mov ebx,ecx
 mov esi,3
2: movzx eax,bl
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+c255]
 call wnum
 shr ebx,8
 dec esi
 jnz 2b
 pop rsi
 pop rbx
 ret

.section .rdata,"dr"
 .p2align 3
c_fbw: .double 0.045
.text
PROC ed_addtext            # rcx = text, edx = length; at ed_pt, ed_size, ed_color
 mov r12,rcx
 mov r13d,edx
 call tx_begin
 lea rdi,[rip+chfont]
 xor eax,eax
 mov ecx,4096
 rep stosq
 inv fb_build,r12,r13,"dword ptr [rip+tx_bold]","dword ptr [rip+tx_font]"
 inv ap_begin,+sk_font,+fb_entry,+sk_none
 mov ecx,[rip+ed_color]
 call wcolor
 WS "rg "
 cmp dword ptr [rip+fb_fake],0 # bold, and the font has no bold face: drawn with an outline
 je 1f
 mov ecx,[rip+ed_color]
 call wcolor
 WS "RG "
 movsd xmm0,[rip+ed_size]
 mulsd xmm0,[rip+c_fbw]
 call wnum
 WS "w BT 2 Tr /"
 jmp 2f
1: WS "BT /"
2:
 lea rdx,[rip+fb_name]
 call wstr
 WS " "
 movsd xmm0,[rip+ed_size]
 call wnum
 WS "Tf\n"
 call tx_matrix
 call wmatrix
 WS "Tm\n<"
 xor r14d,r14d
2: cmp r14d,r13d
 jae 5f
 movzx eax,word ptr [r12+r14*2]
 inc r14d
 cmp eax,13
 je 2b
 cmp eax,10
 je 3f
 call fb_gid
 call whex4
 jmp 2b
3: WS "> Tj\n0 "
 xorpd xmm0,xmm0
 subsd xmm0,[rip+ed_size]
 mulsd xmm0,[rip+clead]
 call wnum
 WS "Td\n<"
 jmp 2b
5: WS "> Tj\nET\n"
 cmp dword ptr [rip+tx_under],0
 je 8f
 # underline: in the text's own space, one rule per line
 WS "q "
 call wmatrix
 WS "cm "
 mov ecx,[rip+ed_color]
 call wcolor
 WS "RG "
 movsd xmm0,[rip+ed_size]
 mulsd xmm0,[rip+c_ul]
 call wnum
 WS "w\n"
 xor r14d,r14d             # character
 xor ebx,ebx               # line
6: xorpd xmm0,xmm0
 movsd [rip+mtmp],xmm0     # width in 1/1000 em
61: cmp r14d,r13d
 jae 62f
 movzx eax,word ptr [r12+r14*2]
 cmp eax,10
 je 62f
 inc r14d
 cmp eax,13
 je 61b
 call fb_gid
 lea rcx,[rip+fb_w]
 movsd xmm0,[rip+mtmp]
 addsd xmm0,[rcx+rax*8]
 movsd [rip+mtmp],xmm0
 jmp 61b
62: xorpd xmm0,xmm0
 ucomisd xmm0,[rip+mtmp]
 je 63f
 cvtsi2sd xmm0,ebx         # y = -(line * leading + 0.12) * size
 mulsd xmm0,[rip+clead]
 addsd xmm0,[rip+c012]
 mulsd xmm0,[rip+ed_size]
 xorpd xmm1,xmm1
 subsd xmm1,xmm0
 movsd [rip+mtmp+8],xmm1
 WS "0 "
 movsd xmm0,[rip+mtmp+8]
 call wnum
 WS "m "
 movsd xmm0,[rip+mtmp]
 mulsd xmm0,[rip+ed_size]
 divsd xmm0,[rip+c1000]
 call wnum
 movsd xmm0,[rip+mtmp+8]
 call wnum
 WS "l S\n"
63: cmp r14d,r13d
 jae 64f
 inc r14d                  # past the line break
 inc ebx
 jmp 6b
64: WS "Q\n"
8: WS "Q\n"
 call st_end
 call fb_write
 call tx_end
 LEAVE_
# tx_matrix: tx_m = text space -> user space for new text: upright in the view whatever
#  the page rotation is, slanted for italic, at ed_pt
tx_matrix:
 movsd xmm1,[rip+p2k]
 movsd xmm0,[rip+p2u]
 divsd xmm0,xmm1
 movsd [rip+tx_m],xmm0
 movsd xmm0,[rip+p2u+8]
 divsd xmm0,xmm1
 movsd [rip+tx_m+8],xmm0
 xorpd xmm0,xmm0
 subsd xmm0,[rip+p2u+16]
 divsd xmm0,xmm1
 movsd [rip+tx_m+16],xmm0
 xorpd xmm0,xmm0
 subsd xmm0,[rip+p2u+24]
 divsd xmm0,xmm1
 movsd [rip+tx_m+24],xmm0
 cmp dword ptr [rip+tx_italic],0
 je 2f
 movsd xmm0,[rip+tx_m]
 mulsd xmm0,[rip+c_slant]
 addsd xmm0,[rip+tx_m+16]
 movsd [rip+tx_m+16],xmm0
 movsd xmm0,[rip+tx_m+8]
 mulsd xmm0,[rip+c_slant]
 addsd xmm0,[rip+tx_m+24]
 movsd [rip+tx_m+24],xmm0
2: movsd xmm0,[rip+ed_pt]
 movsd [rip+tx_m+32],xmm0
 movsd xmm0,[rip+ed_pt+8]
 movsd [rip+tx_m+40],xmm0
 ret
wmatrix:                   # write tx_m
 push rbx
 xor ebx,ebx
2: lea rax,[rip+tx_m]
 movsd xmm0,[rax+rbx*8]
 call wnum
 inc ebx
 cmp ebx,6
 jb 2b
 pop rbx
 ret

PROC ed_stroke             # rcx = points (x,y doubles), edx = count
 mov rsi,rcx
 mov r12d,edx
 call tx_begin
 inv ap_begin,0,0,0
 mov ecx,[rip+ed_color]
 call wcolor
 WS "RG "
 movsd xmm0,[rip+ed_size]
 call wnum
 WS "w 1 J 1 j\n"
 xor ebx,ebx
2: movsd xmm0,[rsi]
 call wnum
 movsd xmm0,[rsi+8]
 call wnum
 test ebx,ebx
 jnz 3f
 WS "m\n"
 cmp r12d,1
 jne 4f
 movsd xmm0,[rsi]
 call wnum
 movsd xmm0,[rsi+8]
 call wnum
3: WS "l\n"
4: add rsi,16
 inc ebx
 cmp ebx,r12d
 jb 2b
 WS "S\nQ\n"
 call st_end
 call tx_end
 LEAVE_

PROC ed_highlight          # rcx = box (4 doubles)
 mov rsi,rcx
 call tx_begin
 STR rdx,"/InkGS << /Type /ExtGState /BM /Multiply >>"
 inv ap_begin,+sk_extg,rdx,+sk_inkgs
 WS "/InkGS gs "
 mov ecx,[rip+ed_color]
 call wcolor
 WS "rg "
 movsd xmm0,[rsi]
 call wnum
 movsd xmm0,[rsi+8]
 call wnum
 movsd xmm0,[rsi+16]
 subsd xmm0,[rsi]
 call wnum
 movsd xmm0,[rsi+24]
 subsd xmm0,[rsi+8]
 call wnum
 WS "re f\nQ\n"
 call st_end
 call tx_end
 LEAVE_

# ed_mask: rcx = box (4 doubles, user space): a black box that covers what is under it. The
#  name InkMask tells select.s (and the finishing of mask.s) that it is a mask
PROC ed_mask               # rcx = {count, -, boxes of 4 doubles}: one stream for all
 mov rsi,rcx
 call tx_begin
 STR rdx,"/InkMask << /Type /ExtGState /CA 1 /ca 1 >>"
 inv ap_begin,+sk_extg,rdx,+sk_inkmask
 WS "/InkMask gs 0 0 0 rg "
 mov r12d,[rsi]
 lea rsi,[rsi+8]
 mov rdi,rsi
2: test r12d,r12d
 jz 3f
 movsd xmm0,[rdi]
 call wnum
 movsd xmm0,[rdi+8]
 call wnum
 movsd xmm0,[rdi+16]
 subsd xmm0,[rdi]
 call wnum
 movsd xmm0,[rdi+24]
 subsd xmm0,[rdi+8]
 call wnum
 WS "re f\n"
 add rdi,32
 dec r12d
 jmp 2b
3: WS "Q\n"
 call st_end
 call tx_end
 LEAVE_

# ---- fallback font: a TrueType subset of Malgun Gothic -----------------------------
# New glyph ids are dense: 0 = .notdef, then characters in order of appearance, then
# the components of composite glyphs. fb_old[new] = old id, fb_uni[new] = character.
fb_gid:                    # eax = UTF-16 unit -> eax = new glyph id (0 if unknown)
 mov ecx,[rip+fb_n]
 lea rdx,[rip+fb_uni]
2: dec ecx
 jle 3f
 cmp [rdx+rcx*2],ax
 jne 2b
3: mov eax,ecx
 test eax,eax
 jns 4f
 xor eax,eax
4: ret
fb_add:                    # eax = old glyph id, edx = character (0 = component) -> new id
 mov r8d,[rip+fb_n]
 cmp r8d,4095
 jae 3f
 lea r9,[rip+fb_old]
 mov [r9+r8*2],ax
 lea r9,[rip+fb_uni]
 mov [r9+r8*2],dx
 inc dword ptr [rip+fb_n]
 mov eax,r8d
 ret
3: xor eax,eax
 ret
PROC gettab,16             # ecx = table tag -> rax = data (0 if missing), rdx = size
 mov ebx,ecx
 inv GetFontData,[rip+fb_dc],ebx,0,0,0
 xor edx,edx
 cmp eax,-1
 je 3f
 mov esi,eax
 lea rcx,[rsi+16]
 call aalloc
 mov rdi,rax
 inv GetFontData,[rip+fb_dc],ebx,0,rdi,rsi
 mov rax,rdi
 mov rdx,rsi
 LEAVE_
3: xor eax,eax
 LEAVE_

PROC fb_build,0x90         # rcx = text, edx = length, r8d = bold flag, r9d = font (tool.s)
 LOC _g,0
 LOC _loca,8
 LOC _lfmt,16
 LOC _hmtx,24
 LOC _nhm,32
 LOC _nloca,40
 LOC _tabs,48              # 9 pointers live in fb_tab instead; keep aligned
 LOC _font,56
 LOC _old,64
 LOC _bold,72
 LOC _gcap,80
 mov r12,rcx
 mov r13d,edx
 mov [rbp+_bold],r8d
 mov [rip+fb_face],r9d
 mov dword ptr [rip+fb_fake],0
 .irp i,0,1,2,3,4          # five object numbers in a row
 call newnum
 .if \i==0
 mov [rip+fb_num],eax
 .endif
 .endr
 mov r8d,[rip+fb_num]
 STR rdx,"InkF%u"
 inv wsprintfA,+fb_name,rdx,r8
 mov r8d,[rip+fb_num]
 STR rdx,"/InkF%u %u 0 R"
 inv wsprintfA,+fb_entry,rdx,r8,r8
.Lfb_font:
 cmp dword ptr [rip+fb_face],8 # NFONT (tool.s): an installed font: still there, and fit to be embedded
 jne .Lfb_fok
 inv fl_ok,+tx_fname
 test eax,eax
 jnz .Lfb_fok
 mov dword ptr [rip+fb_face],0
.Lfb_fok:
 mov dword ptr [rip+fb_bold],0
 mov r14d,400
 cmp dword ptr [rbp+_bold],0
 je 2f
 mov eax,[rip+fb_face]
 call tx_hasbold
 mov [rip+fb_fake],eax
 xor dword ptr [rip+fb_fake],1
 test eax,eax
 jz 2f
 mov r14d,700
 mov dword ptr [rip+fb_bold],1
2: mov eax,[rip+fb_face]
 call tx_face
 inv mkfont,rax,2048,r14
 mov [rbp+_font],rax
 inv CreateCompatibleDC,0
 mov [rip+fb_dc],rax
 inv SelectObject,rax,[rbp+_font]
 mov [rbp+_old],rax
 cmp dword ptr [rip+fb_face],0 # another font must have every character; if not, the default
 je .Lfb_have
 xor r14d,r14d
21: cmp r14d,r13d
 jae .Lfb_have
 movzx esi,word ptr [r12+r14*2]
 lea rax,[rip+chfont]
 mov rax,[rax+r14*8]
 inc r14d
 test rax,rax
 jnz 21b
 cmp esi,32
 jb 21b
 mov [rbp+_gcap],esi
 mov dword ptr [rbp+_g],0
 inv GetGlyphIndicesW,[rip+fb_dc],_gcap,1,_g,1 # GGI_MARK_NONEXISTING_GLYPHS
 cmp word ptr [rbp+_g],0xFFFF
 jne 21b
 inv SelectObject,[rip+fb_dc],[rbp+_old]
 inv DeleteDC,[rip+fb_dc]
 inv DeleteObject,[rbp+_font]
 mov dword ptr [rip+fb_face],0
 mov dword ptr [rip+fb_fake],0
 jmp .Lfb_font
.Lfb_have:
 mov dword ptr [rip+fb_n],0
 xor eax,eax
 xor edx,edx
 call fb_add
 xor r14d,r14d             # unique characters without a source font
3: cmp r14d,r13d
 jae 5f
 movzx esi,word ptr [r12+r14*2]
 lea rax,[rip+chfont]
 mov rax,[rax+r14*8]
 inc r14d
 test rax,rax
 jnz 3b
 cmp esi,32
 jb 3b
 mov eax,esi
 call fb_gid
 test eax,eax
 jnz 3b
 mov [rbp+_gcap],esi
 mov dword ptr [rbp+_g],0
 inv GetGlyphIndicesW,[rip+fb_dc],_gcap,1,_g,0
 movzx eax,word ptr [rbp+_g]
 mov edx,esi
 call fb_add
 jmp 3b
5: # source tables
 lea rdi,[rip+fb_tab]
 lea rsi,[rip+fb_tags]
 xor ebx,ebx
6: mov ecx,[rsi+rbx*4]
 xor eax,eax
 xor edx,edx
 cmp ecx,0x66796C67        # glyf is read glyph by glyph
 je 7f
 call gettab
7: mov r8d,ebx
 shl r8d,4
 mov [rdi+r8],rax
 mov [rdi+r8+8],rdx
 inc ebx
 cmp ebx,9
 jb 6b
 # tab index: 0 cvt 1 fpgm 2 glyf 3 head 4 hhea 5 hmtx 6 loca 7 maxp 8 prep
 mov rax,[rdi+3*16]
 test rax,rax
 jz .Lfb_bad
 movzx ecx,byte ptr [rax+51]
 mov [rbp+_lfmt],ecx
 mov dword ptr [rax+8],0   # checkSumAdjustment
 mov byte ptr [rax+51],1   # long loca
 mov rax,[rdi+4*16]
 test rax,rax
 jz .Lfb_bad
 movzx ecx,word ptr [rax+34]
 xchg cl,ch
 mov [rbp+_nhm],ecx
 mov rax,[rdi+5*16]
 mov [rbp+_hmtx],rax
 test rax,rax
 jz .Lfb_bad
 mov rax,[rdi+6*16]
 mov [rbp+_loca],rax
 test rax,rax
 jz .Lfb_bad
 cmp qword ptr [rdi+7*16],0
 je .Lfb_bad
 # glyf + loca: the list grows while components are discovered
 mov r14,[rip+curarena]
 mov ecx,4096*4+16
 call aalloc
 mov r15,rax               # new loca
 inv arena_ensure,r14,0x100000
 mov r13,[r14+8]           # new glyf base
 mov [rbp+_nloca],r13
 xor r12d,r12d
.Lfb_glyph:
 mov rax,r13               # loca entry
 sub rax,[rbp+_nloca]
 bswap eax
 mov [r15+r12*4],eax
 cmp r12d,[rip+fb_n]
 jae .Lfb_gdone
 lea rax,[rip+fb_old]
 movzx eax,word ptr [rax+r12*2]
 mov rdx,[rbp+_loca]
 cmp dword ptr [rbp+_lfmt],0
 jne 2f
 movzx esi,word ptr [rdx+rax*2]
 movzx edi,word ptr [rdx+rax*2+2]
 bswap esi
 bswap edi
 shr esi,15
 shr edi,15
 jmp 3f
2: mov esi,[rdx+rax*4]
 mov edi,[rdx+rax*4+4]
 bswap esi
 bswap edi
3: sub edi,esi             # edi = length
 jbe .Lfb_gnext
 mov [r14+8],r13
 lea rdx,[rdi+0x1000]
 inv arena_ensure,r14,rdx
 inv GetFontData,[rip+fb_dc],0x66796C67,esi,r13,edi
 cmp byte ptr [r13],0x80   # composite glyph: renumber the components
 jb 7f
 lea rbx,[r13+10]
4: movzx eax,word ptr [rbx]
 xchg al,ah
 mov esi,eax               # flags
 movzx eax,word ptr [rbx+2]
 xchg al,ah
 lea rdx,[rip+fb_old]
 mov ecx,1
5: cmp ecx,[rip+fb_n]
 jae 6f
 cmp [rdx+rcx*2],ax
 je 55f
 inc ecx
 jmp 5b
6: xor edx,edx
 call fb_add
 mov ecx,eax
55: xchg cl,ch
 mov [rbx+2],cx
 add rbx,6
 test esi,1                # ARG_1_AND_2_ARE_WORDS
 jz 6f
 add rbx,2
6: test esi,8              # scale / xy-scale / 2x2
 jz 6f
 add rbx,2
6: test esi,0x40
 jz 6f
 add rbx,4
6: test esi,0x80
 jz 6f
 add rbx,8
6: test esi,0x20
 jnz 4b
7: add r13,rdi
8: test r13d,3             # keep glyphs 4-byte aligned
 jz .Lfb_gnext
 mov byte ptr [r13],0
 inc r13
 jmp 8b
.Lfb_gnext:
 inc r12d
 jmp .Lfb_glyph
.Lfb_gdone:
 lea rax,[r13+15]
 and rax,-16
 mov [r14+8],rax
 lea rdi,[rip+fb_tab]
 mov rax,[rbp+_nloca]
 mov [rdi+2*16],rax
 sub r13,rax
 mov [rdi+2*16+8],r13
 mov [rdi+6*16],r15
 mov r12d,[rip+fb_n]
 lea eax,[r12*4+4]
 mov [rdi+6*16+8],rax
 # hmtx
 lea rcx,[r12*4+16]
 call aalloc
 mov r13,rax
 xor ebx,ebx
 lea r8,[rip+fb_old]
 mov r9,[rbp+_hmtx]
 mov r10d,[rbp+_nhm]
2: movzx eax,word ptr [r8+rbx*2]
 cmp eax,r10d
 jae 3f
 mov ecx,[r9+rax*4]
 jmp 4f
3: movzx ecx,word ptr [r9+r10*4-4]
 sub eax,r10d
 lea rdx,[r9+r10*4]
 movzx eax,word ptr [rdx+rax*2]
 shl eax,16
 or ecx,eax
4: mov [r13+rbx*4],ecx
 movzx ecx,cx
 xchg cl,ch
 cvtsi2sd xmm0,ecx
 mulsd xmm0,[rip+c1000]
 mov rax,[rdi+3*16]
 movzx ecx,word ptr [rax+18]
 xchg cl,ch
 cvtsi2sd xmm1,ecx         # unitsPerEm
 movsd [rip+fb_upem],xmm1
 divsd xmm0,xmm1
 lea rax,[rip+fb_w]
 movsd [rax+rbx*8],xmm0
 inc ebx
 cmp ebx,r12d
 jb 2b
 mov [rdi+5*16],r13
 lea eax,[r12*4]
 mov [rdi+5*16+8],rax
 mov eax,r12d
 xchg al,ah
 mov rcx,[rdi+4*16]
 mov [rcx+34],ax           # numberOfHMetrics
 mov rcx,[rdi+7*16]
 mov [rcx+4],ax            # numGlyphs
 # assemble the file
 xor ecx,ecx
 mov eax,12+9*16+64
2: mov edx,ecx
 shl edx,4
 add rax,[rdi+rdx+8]
 add rax,3
 inc ecx
 cmp ecx,9
 jb 2b
 mov rcx,rax
 call aalloc
 mov [rip+fb_ttf],rax
 mov r15,rax
 mov dword ptr [r15],0x00000100
 lea r14,[r15+12]          # directory cursor
 lea r13,[r15+12+9*16]     # data cursor (missing tables leave a small gap)
 xor ebx,ebx
 xor r12d,r12d             # tables written
3: mov edx,ebx
 shl edx,4
 mov rsi,[rdi+rdx]
 mov r8,[rdi+rdx+8]
 test rsi,rsi
 jz 6f
 lea rax,[rip+fb_tags]
 mov eax,[rax+rbx*4]
 mov [r14],eax
 mov rax,r13
 sub rax,r15
 bswap eax
 mov [r14+8],eax
 mov eax,r8d
 bswap eax
 mov [r14+12],eax
 push rdi
 mov rdi,r13
 mov rcx,r8
 rep movsb
 pop rdi
 lea rcx,[r8+3]
 shr rcx,2
 xor edx,edx
 jrcxz 5f
4: mov eax,[r13]           # checksum
 bswap eax
 add edx,eax
 add r13,4
 dec rcx
 jnz 4b
5: bswap edx
 mov [r14+4],edx
 add r14,16
 inc r12d
6: inc ebx
 cmp ebx,9
 jb 3b
 mov eax,r12d
 xchg al,ah
 mov [r15+4],ax
 mov dword ptr [r15+6],0x03008000 # searchRange 128, entrySelector 3
 lea eax,[r12-8]
 shl eax,4
 xchg al,ah
 mov [r15+10],ax
 sub r13,r15
 mov [rip+fb_ttflen],r13
 call .Lfb_free
 LEAVE_
.Lfb_bad:
 call .Lfb_free
 THROW E_FONT
.Lfb_free:                 # local helper: needs its own shadow space
 sub rsp,40
 inv SelectObject,[rip+fb_dc],[rbp+_old]
 inv DeleteDC,[rip+fb_dc]
 inv DeleteObject,[rbp+_font]
 add rsp,40
 ret

.Lfw_name:                 # the font's name in the PDF
 sub rsp,40
 mov eax,[rip+fb_face]
 call tx_pdfname
 mov rdx,rax
 call wstr
 cmp dword ptr [rip+fb_bold],0 # (so a copy knows it was bold)
 je 1f
 WS "-Bold"
1: add rsp,40
 ret
PROC fb_write              # the five font objects
 mov ebx,[rip+fb_num]
 mov eax,ebx
 call tx_obj
 WS "<< /Type /Font /Subtype /Type0 /BaseFont /INKAAA+"
 call .Lfw_name
 WS " /Encoding /Identity-H /DescendantFonts ["
 lea eax,[rbx+1]
 call wref
 WS "] /ToUnicode "
 lea eax,[rbx+4]
 call wref
 WS ">>\nendobj\n"
 lea eax,[rbx+1]
 call tx_obj
 WS "<< /Type /Font /Subtype /CIDFontType2 /BaseFont /INKAAA+"
 call .Lfw_name
 WS " /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> /CIDToGIDMap /Identity /DW 1000 /FontDescriptor "
 lea eax,[rbx+2]
 call wref
 WS "/W [0 ["
 xor esi,esi
2: lea rax,[rip+fb_w]
 movsd xmm0,[rax+rsi*8]
 call wnum
 inc esi
 cmp esi,[rip+fb_n]
 jb 2b
 WS "]] >>\nendobj\n"
 lea eax,[rbx+2]
 call tx_obj
 WS "<< /Type /FontDescriptor /FontName /INKAAA+"
 call .Lfw_name
 WS " /Flags 4 /ItalicAngle 0 /CapHeight 720 /StemV 80 /Ascent 1089 /Descent -241 /FontBBox [-980 -241 1256 1089] /FontFile2 "
 lea eax,[rbx+3]
 call wref
 WS ">>\nendobj\n"
 lea eax,[rbx+3]
 call tx_obj
 call st_begin
 WS "/Length1 "
 mov rax,[rip+fb_ttflen]
 call wint
 call st_data
 mov rdx,[rip+fb_ttf]
 mov rcx,[rip+fb_ttflen]
 call wmem
 call st_end
 lea eax,[rbx+4]
 call tx_obj
 call st_begin
 call st_data
 WS "/CIDInit /ProcSet findresource begin\n12 dict begin\nbegincmap\n/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n/CMapName /Adobe-Identity-UCS def\n/CMapType 2 def\n1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n"
 mov esi,1
3: cmp esi,[rip+fb_n]
 jae 5f
 lea rax,[rip+fb_uni]
 movzx edi,word ptr [rax+rsi*2]
 test edi,edi
 jz 4f
 WS "1 beginbfchar\n<"
 mov eax,esi
 call whex4
 WS "> <"
 mov eax,edi
 call whex4
 WS ">\nendbfchar\n"
4: inc esi
 jmp 3b
5: WS "endcmap\nCMapName currentdict /CMap defineresource pop\nend\nend\n"
 call st_end
 LEAVE_
