# ============================================================================
#  mask.s - the mask tool: finding what is private. The text of every page (find.s: small
#  letters, no blanks) is looked through for identity numbers, telephone numbers and
#  addresses of mail; each one found gets a black box (ed_mask, edit.s) - one stream a page,
#  so one undo takes the boxes of a page back. Nothing is removed from the file by that: the
#  finishing (mk_final, below) makes the boxes final.
# ============================================================================
.set MK_MAX,128            # boxes on one page
.set MM_MAX,128            # things found on one page
.set MK_ID,1               # kinds of what is looked for
.set MK_TEL,2
.set MK_MAIL,4
.set MK_NAME,8
.set IMG_MAX,64            # pictures kept for one page

.section .rdata,"dr"
 .p2align 3
c_mkpad: .double 0.45      # a box is wider than the letters it covers: by about half a letter
c_mk100: .double 100
c_mk56: .double 56
mk_wt:
 .byte 28,28,28,28,28,28,28,28,28,28,28,28,28,28,28,28
 .byte 28,28,28,28,28,28,28,28,28,28,28,28,28,28,28,28
 .byte 28,28,35,56,56,89,67,19,33,33,39,58,28,33,28,28
 .byte 56,56,56,56,56,56,56,56,56,56,28,28,58,58,58,56
 .byte 102,67,67,72,72,67,61,78,72,28,50,67,56,83,72,78
 .byte 67,78,72,67,61,72,67,94,67,67,61,28,28,28,47,56
 .byte 33,56,56,50,56,56,28,56,56,22,22,50,22,83,56,56
 .byte 56,56,33,50,28,56,50,72,50,50,50,33,26,33,58,56
c_mkpady: .double 0.12
c_mkgap: .double 0.02
.data
 .p2align 3
 mk_px: .double 0
mk_py: .double 0
 .globl mk_n
mk_n: .long 0              # the boxes to write: how many, then (from +8) 4 doubles each
mk_pad: .long 0
mk_box: .fill MK_MAX*32,1,0
mk_total: .long 0          # boxes made by the search
mk_pages: .long 0          # pages that got some
mk_dash: .long 0           # digits before the first dash
mk_dsin: .long 0           # dashes inside what was read
mk_fnd: .long 0            # things found on this page
.bss
mk_dg: .skip 16            # the digits of a number, as numbers
mk_pos: .skip MM_MAX*4
mk_len: .skip MM_MAX*4
.text

.section .rdata,"dr"
 .p2align 1
mk_sur: .short 44608,51060,48149,52572,51221,44053,51312,50980,51109,51076,54620,50724,49436,49888,44428,54889,50504,49569,47448,54861,51204,44256,47928,50577,49552,48176,48177,54728,50976,45224,49900,45432,54616,44285,49457,52264,51452,50864,44396,48124,45208,51652,51648,50628,52292,50896,52380,48169,44277,54788,54632,48320,50684,50668,52628,46020,49548,49437,49440,49444,47560,44600,50672,50948,54364,47749,44592,48152,50773,44552,50725,50977,51064,47609,51228,47784,53441,44397,50612,51008,54200,50857,0
mk_labels:
 .short 49457,47749,0
 .short 51060,47492,0
 .short 49457,54632,0
 .short 51089,49457,51088,0
 .short 49888,52397,51064,0
 .short 45824,54364,51088,0
 .short 45812,45817,51088,0
 .short 50696,44552,51452,0
 .short 49548,50976,51088,0
 .short 48372,54840,51088,0
 .short 54872,51088,47749,0
 .short 44256,44061,47749,0
 .short 0
.data
mk_shift: .long 0          # a name is found after its label: how far from where the search stands
 .p2align 3
 .globl nimg,imglist
nimg: .long 0              # pictures of the page analysed (text.s fills them)
 .p2align 4
img_t: .double 0,0,0,0
.bss
 .p2align 4
imglist: .skip IMG_MAX*32  # their boxes in user space
.text

# mk_local / mk_domain: eax = a character as find.s keeps it -> eax = 1 when it can be part of
#  the part before / after the @ of an address
mk_local:
 lea ecx,[rax-'a']
 cmp ecx,25
 jbe 1f
 lea ecx,[rax-'0']
 cmp ecx,9
 jbe 1f
 cmp eax,'.'
 je 1f
 cmp eax,'_'
 je 1f
 cmp eax,'%'
 je 1f
 cmp eax,'+'
 je 1f
 cmp eax,'-'
 je 1f
 xor eax,eax
 ret
1: mov eax,1
 ret
mk_domain:
 lea ecx,[rax-'a']
 cmp ecx,25
 jbe 1f
 lea ecx,[rax-'0']
 cmp ecx,9
 jbe 1f
 cmp eax,'.'
 je 1f
 cmp eax,'-'
 je 1f
 xor eax,eax
 ret
1: mov eax,1
 ret

# mk_adj: ecx = a place in the page text -> eax = 1 when the next character follows it at once
#  (the same run, no blank between): an address of mail has no blanks in it
mk_adj:
 mov rdx,[rip+fd_r]
 mov eax,[rdx+rcx*4]
 cmp eax,[rdx+rcx*4+4]
 jne 1f
 mov rdx,[rip+fd_c]
 mov eax,[rdx+rcx*4]
 inc eax
 cmp eax,[rdx+rcx*4+4]
 jne 1f
 mov eax,1
 ret
1: xor eax,eax
 ret

# mk_try: r13d = place, r14 = the text, r15d = its length, r12d = kinds wanted
#  -> eax = how many characters of what is found there, 0 nothing
mk_try:
 test r12d,MK_MAIL
 jz 5f
 test r13d,r13d            # an address starts where the part before the @ starts
 jz 1f
 movzx eax,word ptr [r14+r13*2-2]
 call mk_local
 test eax,eax
 jnz 5f
1: mov r8d,r13d
2: cmp r8d,r15d
 jae 5f
 movzx eax,word ptr [r14+r8*2]
 call mk_local
 test eax,eax
 jz 3f
 inc r8d
 cmp r8d,r15d
 jae 5f
 lea ecx,[r8-1]
 call mk_adj
 test eax,eax
 jnz 2b
 jmp 5f
3: cmp r8d,r13d
 je 5f
 cmp word ptr [r14+r8*2],'@'
 jne 5f
 lea r9d,[r8+1]            # the part after the @
 mov r10d,r9d
4: cmp r10d,r15d
 jae 41f
 lea ecx,[r10-1]
 call mk_adj
 test eax,eax
 jz 41f
 movzx eax,word ptr [r14+r10*2]
 call mk_domain
 test eax,eax
 jz 41f
 inc r10d
 jmp 4b
41: cmp r10d,r9d           # not a dot or a dash at the end
 jbe 5f
 movzx eax,word ptr [r14+r10*2-2]
 cmp eax,'.'
 je 42f
 cmp eax,'-'
 jne 43f
42: dec r10d
 jmp 41b
43: mov r11d,r10d          # the last dot: letters after it, a name before it
44: dec r11d
 cmp r11d,r9d
 jle 5f
 cmp word ptr [r14+r11*2],'.'
 jne 44b
 mov eax,r10d
 sub eax,r11d
 cmp eax,3
 jb 5f
 lea ecx,[r11+1]
45: movzx eax,word ptr [r14+rcx*2]
 sub eax,'a'
 cmp eax,25
 ja 5f
 inc ecx
 cmp ecx,r10d
 jb 45b
 mov eax,r10d
 sub eax,r13d
 ret
5: test r12d,MK_ID|MK_TEL
 jz 9f
 movzx eax,word ptr [r14+r13*2]
 sub eax,'0'
 cmp eax,9
 ja 9f
 test r13d,r13d            # a number is read whole, from its first digit
 jz 51f
 movzx eax,word ptr [r14+r13*2-2]
 sub eax,'0'
 cmp eax,9
 jbe 9f
51: mov r8d,r13d
 xor r9d,r9d               # digits
 xor r10d,r10d             # dashes
 mov r11d,r13d             # the end: after the last digit
 mov dword ptr [rip+mk_dash],0
 mov dword ptr [rip+mk_dsin],0
52: cmp r8d,r15d
 jae 54f
 movzx eax,word ptr [r14+r8*2]
 lea ecx,[rax-'0']
 cmp ecx,9
 ja 53f
 cmp r9d,15
 jae 54f
 lea rdx,[rip+mk_dg]
 mov [rdx+r9],cl
 inc r9d
 inc r8d
 mov r11d,r8d
 mov [rip+mk_dsin],r10d
 jmp 52b
53: cmp eax,'-'
 je 531f
 lea ecx,[rax-0x2010]      # other dashes
 cmp ecx,5
 ja 54f
531: test r10d,r10d
 jnz 532f
 mov [rip+mk_dash],r9d
532: inc r10d
 cmp r10d,3
 jae 54f
 inc r8d
 jmp 52b
54: mov r10d,[rip+mk_dsin]
 test r12d,MK_ID           # an identity number: 6 + 7 digits, a date, a sex digit
 jz 6f
 cmp r9d,13
 jne 6f
 cmp r10d,1
 ja 6f
 jb 541f
 cmp dword ptr [rip+mk_dash],6
 jne 6f
541: lea rdx,[rip+mk_dg]
 movzx eax,byte ptr [rdx+2]
 imul eax,eax,10
 movzx ecx,byte ptr [rdx+3]
 add eax,ecx
 dec eax
 cmp eax,11
 ja 6f
 movzx eax,byte ptr [rdx+4]
 imul eax,eax,10
 movzx ecx,byte ptr [rdx+5]
 add eax,ecx
 dec eax
 cmp eax,30
 ja 6f
 movzx eax,byte ptr [rdx+6]
 dec eax
 cmp eax,7
 ja 6f
 mov eax,r11d
 sub eax,r13d
 ret
6: test r12d,MK_TEL        # a telephone number: 0, then 9 to 11 digits in all
 jz 9f
 cmp r9d,9
 jb 9f
 cmp r9d,11
 ja 9f
 lea rdx,[rip+mk_dg]
 cmp byte ptr [rdx],0
 jne 9f
 movzx eax,byte ptr [rdx+1]
 test eax,eax
 jz 9f
 test r10d,r10d
 jnz 63f
 cmp eax,2                 # without dashes: 02 has 9 or 10, the others 10 or 11
 jne 62f
 cmp r9d,10
 ja 9f
 jmp 63f
62: cmp r9d,10
 jb 9f
63: mov eax,r11d
 sub eax,r13d
 ret
9: xor eax,eax
 ret

# mk_cw: eax = a character -> xmm0 = about how wide it is (a Helvetica-like table; full width
#  characters 100). The width of a run is shared out by these, not evenly
mk_cw:
 cmp eax,0x1100
 jb 1f
 movsd xmm0,[rip+c_mk100]
 ret
1: cmp eax,128
 jb 2f
 movsd xmm0,[rip+c_mk56]
 ret
2: lea rcx,[rip+mk_wt]
 movzx eax,byte ptr [rcx+rax]
 cvtsi2sd xmm0,eax
 ret

# mk_boxadd: ecx = first character, edx = how many (in the page text of find.s): the boxes of
#  that piece of text, a piece of a run each, in user space, appended to the list
PROC mk_boxadd
 mov r12d,ecx
 lea r13d,[rcx+rdx]
 mov r14,[rip+fd_r]
 mov r15,[rip+fd_c]
2: cmp r12d,r13d
 jae 9f
 mov ebx,[r14+r12*4]       # the run, from its first character here to its last
 mov esi,[r15+r12*4]
 mov edi,r12d
3: lea eax,[rdi+1]
 cmp eax,r13d
 jae 4f
 cmp [r14+rax*4],ebx
 jne 4f
 mov edi,eax
 jmp 3b
4: mov r11d,[r15+rdi*4]    # its last character, in the run
 lea rax,[rip+runlist]
 mov rdx,[rax+rbx*8]
 mov r8,[rdx+R_TEXT]
 mov r9d,[rdx+R_LEN]
 xorpd xmm10,xmm10         # the weight of the run: all of it, up to the first, up to the last
 xorpd xmm11,xmm11
 xorpd xmm12,xmm12
 xor r10d,r10d
41: cmp r10d,r9d
 jae 43f
 cmp r10d,esi
 jne 42f
 movapd xmm11,xmm10
42: movzx eax,word ptr [r8+r10*2]
 call mk_cw
 addsd xmm10,xmm0
 cmp r10d,r11d
 jne 44f
 movapd xmm12,xmm10
44: inc r10d
 jmp 41b
43: movsd xmm5,[rdx+R_BOX+16]
 subsd xmm5,[rdx+R_BOX]    # the width of the run
 movapd xmm6,xmm5
 mulsd xmm6,xmm11
 divsd xmm6,xmm10
 addsd xmm6,[rdx+R_BOX]    # where the piece starts
 movapd xmm7,xmm5
 mulsd xmm7,xmm12
 divsd xmm7,xmm10
 addsd xmm7,[rdx+R_BOX]    # where it ends
 cvtsi2sd xmm4,r9d
 divsd xmm5,xmm4           # an average character
 movapd xmm0,xmm5
 mulsd xmm0,[rip+c_mkpad]
 subsd xmm6,xmm0
 addsd xmm7,xmm0
 movsd xmm8,[rdx+R_BOX+8]
 movsd xmm9,[rdx+R_BOX+24]
 movapd xmm1,xmm9
 subsd xmm1,xmm8
 mulsd xmm1,[rip+c_mkpady]
 movapd xmm2,xmm8
 subsd xmm2,xmm1
 movapd xmm3,xmm9
 addsd xmm3,xmm1
 movapd xmm0,xmm6
 minsd xmm0,xmm7
 maxsd xmm7,xmm6
 movapd xmm1,xmm2
 minsd xmm1,xmm3
 maxsd xmm3,xmm2
 mov eax,[rip+mk_n]
 cmp eax,MK_MAX
 jae 5f
 shl eax,5
 lea rdx,[rip+mk_box]
 movsd [rdx+rax],xmm0
 movsd [rdx+rax+8],xmm1
 movsd [rdx+rax+16],xmm7
 movsd [rdx+rax+24],xmm3
 inc dword ptr [rip+mk_n]
5: lea r12d,[rdi+1]
 jmp 2b
9: LEAVE_


# mk_isha / mk_sur1: eax = a character -> eax = 1 when it is a Hangul syllable / a common family name
mk_isha:
 sub eax,0xAC00
 cmp eax,0x2BA3
 setbe al
 movzx eax,al
 ret
mk_sur1:
 lea rdx,[rip+mk_sur]
1: movzx ecx,word ptr [rdx]
 test ecx,ecx
 jz 2f
 cmp ecx,eax
 je 3f
 add rdx,2
 jmp 1b
2: xor eax,eax
 ret
3: mov eax,1
 ret
# .Lmk_tok: r10d = a place -> eax = 3 or 4 when a name of that many syllables starts there (the
#  family name first, the syllables follow one another without a blank), else 0
.Lmk_tok:
 cmp r10d,r15d
 jae 8f
 movzx eax,word ptr [r14+r10*2]
 mov r9d,eax
 call mk_isha
 test eax,eax
 jz 8f
 mov eax,r9d
 call mk_sur1
 test eax,eax
 jz 8f
 mov r11d,1
1: lea ecx,[r10+r11-1]
 call mk_adj
 test eax,eax
 jz 2f
 lea ecx,[r10+r11]
 cmp ecx,r15d
 jae 2f
 movzx eax,word ptr [r14+rcx*2]
 call mk_isha
 test eax,eax
 jz 2f
 inc r11d
 cmp r11d,5
 jb 1b
2: cmp r11d,3
 jb 8f
 cmp r11d,4
 ja 8f
 mov eax,r11d
 ret
8: xor eax,eax
 ret
# mk_name: as mk_try, for a name: after a word like 성명 or 이름, or alone in a field (a run of
#  just three syllables). mk_shift = where it starts, counted from the place
mk_name:
 mov dword ptr [rip+mk_shift],0
 lea r8,[rip+mk_labels]
1: movzx eax,word ptr [r8]
 test eax,eax
 jz 4f
 xor r9d,r9d
2: movzx eax,word ptr [r8+r9*2]
 test eax,eax
 jz 3f
 lea ecx,[r13+r9]
 cmp ecx,r15d
 jae 5f
 cmp ax,word ptr [r14+rcx*2]
 jne 5f
 inc r9d
 jmp 2b
5: movzx eax,word ptr [r8]
 add r8,2
 test eax,eax
 jnz 5b
 jmp 1b
3: lea r10d,[r13+r9]       # the label is here: the name follows, after a colon perhaps
 cmp r10d,r15d
 jae 4f
 movzx eax,word ptr [r14+r10*2]
 cmp eax,':'
 je 31f
 cmp eax,0xFF1A
 jne 32f
31: inc r10d
32: call .Lmk_tok
 test eax,eax
 jz 4f
 mov ecx,r10d
 sub ecx,r13d
 mov [rip+mk_shift],ecx
 ret
4: movzx eax,word ptr [r14+r13*2] # alone: the whole run is three syllables
 call mk_isha
 test eax,eax
 jz 9f
 test r13d,r13d
 jz 41f
 lea ecx,[r13-1]
 call mk_adj
 test eax,eax
 jnz 9f
41: mov rdx,[rip+fd_r]
 mov ecx,[rdx+r13*4]
 lea rax,[rip+runlist]
 mov rdx,[rax+rcx*8]
 cmp dword ptr [rdx+R_LEN],3
 jne 9f
 mov r10d,r13d
 call .Lmk_tok
 cmp eax,3
 jne 9f
 ret
9: xor eax,eax
 ret

# mk_imgbox: (text.s, while a page is read) the unit square under the current matrix: where a
#  picture is drawn, in user space -> imglist
mk_imgbox:
 mov eax,[rip+nimg]
 cmp eax,IMG_MAX
 jae 9f
 movsd xmm0,[rip+c_big]
 movsd [rip+img_t],xmm0
 movsd [rip+img_t+8],xmm0
 xorpd xmm1,xmm1
 subsd xmm1,xmm0
 movsd [rip+img_t+16],xmm1
 movsd [rip+img_t+24],xmm1
 xor r8d,r8d
1: mov eax,r8d
 and eax,1
 cvtsi2sd xmm0,eax
 mov eax,r8d
 shr eax,1
 cvtsi2sd xmm1,eax
 lea rdx,[rip+gs_cur+G_CTM]
 call xform
 movsd xmm2,[rip+img_t]
 minsd xmm2,xmm0
 movsd [rip+img_t],xmm2
 movsd xmm2,[rip+img_t+8]
 minsd xmm2,xmm1
 movsd [rip+img_t+8],xmm2
 movsd xmm2,[rip+img_t+16]
 maxsd xmm2,xmm0
 movsd [rip+img_t+16],xmm2
 movsd xmm2,[rip+img_t+24]
 maxsd xmm2,xmm1
 movsd [rip+img_t+24],xmm2
 inc r8d
 cmp r8d,4
 jb 1b
 mov eax,[rip+nimg]
 shl eax,5
 lea rdx,[rip+imglist]
 movups xmm0,[rip+img_t]
 movups xmm1,[rip+img_t+16]
 movups [rdx+rax],xmm0
 movups [rdx+rax+16],xmm1
 inc dword ptr [rip+nimg]
9: ret

# mk_click: ecx, edx = a press of the mask tool, not dragged: the line of text or the picture
#  under it gets a box
PROC mk_click
 mov r12d,ecx
 mov r13d,edx
 inv pick_page,r12,r13
 test eax,eax
 js 9f
 mov ebx,eax
 inv need_page,rbx
 test eax,eax
 jz 9f
 call pk_user
 movsd [rip+mk_px],xmm0
 movsd [rip+mk_py],xmm1
 call hit
 test rax,rax
 jz 4f
 movsd xmm0,[rax+R_BOX]    # a run of text: its box, a little wider
 movsd xmm1,[rax+R_BOX+8]
 movsd xmm2,[rax+R_BOX+16]
 movsd xmm3,[rax+R_BOX+24]
 movapd xmm4,xmm3
 subsd xmm4,xmm1
 mulsd xmm4,[rip+c_mkpady]
 subsd xmm1,xmm4
 addsd xmm3,xmm4
 movsd xmm4,[rip+c_mk100]
 mulsd xmm4,[rip+c_mkgap]
 subsd xmm0,xmm4
 addsd xmm2,xmm4
 jmp 6f
4: xor ecx,ecx             # a picture: the smallest one that has the point
 xor esi,esi
 movsd xmm5,[rip+c_big]
5: cmp ecx,[rip+nimg]
 jae 55f
 mov eax,ecx
 shl eax,5
 lea rdx,[rip+imglist]
 add rdx,rax
 movsd xmm0,[rip+mk_px]
 ucomisd xmm0,[rdx]
 jb 52f
 ucomisd xmm0,[rdx+16]
 ja 52f
 movsd xmm1,[rip+mk_py]
 ucomisd xmm1,[rdx+8]
 jb 52f
 ucomisd xmm1,[rdx+24]
 ja 52f
 movsd xmm0,[rdx+16]
 subsd xmm0,[rdx]
 movsd xmm1,[rdx+24]
 subsd xmm1,[rdx+8]
 mulsd xmm0,xmm1
 ucomisd xmm0,xmm5
 jae 52f
 movapd xmm5,xmm0
 lea rsi,[rdx+1]           # (0 means none)
52: inc ecx
 jmp 5b
55: test rsi,rsi
 jz 9f
 dec rsi
 movsd xmm0,[rsi]
 movsd xmm1,[rsi+8]
 movsd xmm2,[rsi+16]
 movsd xmm3,[rsi+24]
6: lea rdx,[rip+mk_box]
 movsd [rdx],xmm0
 movsd [rdx+8],xmm1
 movsd [rdx+16],xmm2
 movsd [rdx+24],xmm3
 mov dword ptr [rip+mk_n],1
 lea rax,[rip+ed_mask]
 lea rcx,[rip+mk_n]
 call do_edit
9: LEAVE_

# mk_page: ecx = page, edx = kinds -> eax = boxes made there
PROC mk_page
 mov ebx,ecx
 mov r12d,edx
 mov dword ptr [rip+mk_n],0
 mov dword ptr [rip+mk_fnd],0
 inv fd_build,rbx
 test eax,eax
 jz 8f
 mov r14,[rip+fd_t]
 mov r15d,[rip+fd_tn]
 xor r13d,r13d
2: cmp r13d,r15d
 jae 4f
 mov dword ptr [rip+mk_shift],0
 call mk_try
 test eax,eax
 jnz 3f
 test r12d,MK_NAME
 jz 21f
 call mk_name
 test eax,eax
 jnz 3f
21: inc r13d
 jmp 2b
3: mov ecx,[rip+mk_fnd]
 cmp ecx,MM_MAX
 jae 4f
 mov r8d,r13d
 add r8d,[rip+mk_shift]    # a name: after its label
 lea rdx,[rip+mk_pos]
 mov [rdx+rcx*4],r8d
 lea rdx,[rip+mk_len]
 mov [rdx+rcx*4],eax
 inc dword ptr [rip+mk_fnd]
 add r13d,eax
 add r13d,[rip+mk_shift]
 jmp 2b
4: cmp dword ptr [rip+mk_fnd],0
 je 8f
 inv analyze,rbx           # the matrix and the runs of that page (fd_build may have kept them)
 test eax,eax
 jz 8f
 xor r13d,r13d
5: cmp r13d,[rip+mk_fnd]
 jae 6f
 lea rdx,[rip+mk_pos]
 mov ecx,[rdx+r13*4]
 lea rdx,[rip+mk_len]
 mov edx,[rdx+r13*4]
 call mk_boxadd
 inc r13d
 jmp 5b
6: cmp dword ptr [rip+mk_n],0
 je 8f
 inv need_page,rbx
 test eax,eax
 jz 8f
 lea rax,[rip+ed_mask]
 lea rcx,[rip+mk_n]
 call do_edit
 test eax,eax
 jz 8f
 mov eax,[rip+mk_n]
 LEAVE_
8: xor eax,eax
 LEAVE_

# mk_scan: ecx = kinds: every page is looked through, a box on each thing found
PROC mk_scan
 mov r12d,ecx
 cmp dword ptr [rip+npages],0
 je 9f
 xor r13d,r13d
 mov dword ptr [rip+mk_total],0
 mov dword ptr [rip+mk_pages],0
 inv LoadCursorW,0,32514
 inv SetCursor,rax
2: cmp r13d,[rip+npages]
 jae 5f
 inv mk_page,r13,r12
 test eax,eax
 jz 3f
 add [rip+mk_total],eax
 inc dword ptr [rip+mk_pages]
3: inc r13d
 jmp 2b
5: call set_cursor
 cmp dword ptr [rip+mk_total],0
 jne 6f
 STR rcx,"가릴 곳을 찾지 못했습니다."
 call mk_say
 LEAVE_
6: STR rcx,"%u곳을 가렸습니다(%u쪽). 눈으로 확인하고, 필요 없는 상자는 지우세요."
 call u8w
 inv wsprintfW,+statbuf,rax,"dword ptr [rip+mk_total]","dword ptr [rip+mk_pages]"
 lea rdx,[rip+statbuf]
 call mk_say16
9: LEAVE_
# mk_say: rcx = UTF-8 text; mk_say16: rdx = UTF-16 text. A notice (not a warning)
mk_say:
 sub rsp,40
 call u8w
 add rsp,40
 mov rdx,rax
mk_say16:
 push rbx
 sub rsp,48
 mov rbx,rdx
 STR rcx,"INK PDF"
 call u8w
 mov rcx,[rip+hwnd]
 mov rdx,rbx
 mov r8,rax
 mov r9d,0x40
 call MessageBoxW
 add rsp,48
 pop rbx
 ret

# mk_action: ecx = the button pressed in the options of the mask tool
PROC mk_action
 lea eax,[rcx-410]
 cmp eax,4
 ja 5f
 lea rdx,[rip+mk_kinds]
 mov ecx,[rdx+rax*4]
 call mk_scan
 LEAVE_
5: call mk_final
 LEAVE_
.section .rdata,"dr"
 .p2align 2
mk_kinds: .long MK_ID,MK_TEL,MK_MAIL,MK_NAME,MK_ID|MK_TEL|MK_MAIL|MK_NAME
.text

# ============================================================================
#  The finishing. A page with a black box on it is drawn by the renderer, with the boxes, and
#  that picture becomes the page: its text and pictures are gone. The picture pages go into a
#  small file of their own (mk_raster); the document is rebuilt from that file and from the
#  other pages of the current one (im_file with im_skip: the pages that were replaced are not
#  copied at all), so nothing of what was covered stays anywhere in the new file.
# ============================================================================
.data
 .p2align 3
 .globl cmd_mask,mk_hg,im_skip
cmd_mask: .long 0          # the UI asks the worker for a page (mk_rpage, mk_rw, mk_rh)
mk_rpage: .long 0
mk_rw: .long 0
mk_rh: .long 0
mk_k: .long 0              # pages that get a picture
mk_pw: .long 0             # the picture got: size in pixels
mk_ph: .long 0
mk_oldw: .long 0
mk_oldh: .long 0
mk_err: .long 0
 .p2align 3
mk_hg: .quad 0             # the page the worker drew: a bitmap file in a global block
im_skip: .quad 0           # 1 byte a page of the file being imported: 1 = not copied
mk_fh: .quad 0             # the file being written
mk_off: .quad 0            # where in it
.bss
 .p2align 3
mk_skip: .skip MAXPAGES
mk_mpg: .skip MAXPAGES*4   # the pages that get a picture, in order
mk_rof: .skip MAXPAGES*4   # a page of the document -> its picture (index), or -1
mk_xref: .skip (MAXPAGES+4)*8
mk_tmp: .skip 600
mk_oldp: .skip 700
mk_rasp: .skip 700
mk_orig: .skip 2080
mk_fmt: .skip 1200
.text

# mk_render: (worker) draws mk_rpage with the size mk_rw x mk_rh into mk_hg
PROC mk_render
 mov qword ptr [rip+mk_hg],0
 inv EnterCriticalSection,+g_lock
 mov eax,[rip+docgen]
 mov [rip+j_gen],eax
 mov eax,[rip+mk_rpage]
 mov [rip+j_page],eax
 mov dword ptr [rip+j_kind],4
 xor eax,eax
 mov [rip+j_x],eax
 mov [rip+j_y],eax
 mov eax,[rip+mk_rw]
 mov [rip+j_rw],eax
 mov [rip+j_w],eax
 mov [rip+j_fw],eax
 mov eax,[rip+mk_rh]
 mov [rip+j_rh],eax
 mov [rip+j_fh],eax
 inv LeaveCriticalSection,+g_lock
 call do_render
 LEAVE_

# mk_pixels: the page in mk_rpage -> rax = its pixels as the picture needs them (tight rows
#  of 3 bytes, top row first; VirtualAlloc), or 0. mk_pw, mk_ph = their size
PROC mk_pixels
 mov dword ptr [rip+cmd_mask],1
 inv SetEvent,[rip+ev_work]
 inv WaitForSingleObject,[rip+ev_done],120000
 mov r12,[rip+mk_hg]
 test r12,r12
 jz 8f
 inv GlobalLock,r12
 test rax,rax
 jz 7f
 mov rbx,rax
 cmp word ptr [rbx],0x4D42
 jne 6f
 cmp word ptr [rbx+28],32
 jne 6f
 mov esi,[rbx+18]          # width
 mov edi,[rbx+22]          # height: positive = the bottom row first
 mov r14d,edi
 test edi,edi
 jns 1f
 neg edi
1: test esi,esi
 jle 6f
 test edi,edi
 jle 6f
 mov [rip+mk_pw],esi
 mov [rip+mk_ph],edi
 mov eax,esi
 imul eax,edi
 lea eax,[rax+rax*2]
 mov r8d,eax
 inv VirtualAlloc,0,r8,0x3000,4
 mov r15,rax
 test rax,rax
 jz 6f
 mov r13d,[rbx+10]
 add r13,rbx               # the pixels as drawn
 xor r8d,r8d               # row
2: cmp r8d,edi
 jae 5f
 mov eax,r8d
 test r14d,r14d
 jle 21f
 mov eax,edi
 dec eax
 sub eax,r8d
21: imul eax,esi
 lea rdx,[r13+rax*4]       # source row
 mov eax,r8d
 imul eax,esi
 lea eax,[rax+rax*2]
 lea r9,[r15+rax]          # target row
 mov ecx,esi
3: movzx eax,word ptr [rdx]
 mov [r9],ax
 movzx eax,byte ptr [rdx+2]
 mov [r9+2],al
 add rdx,4
 add r9,3
 dec ecx
 jnz 3b
 inc r8d
 jmp 2b
5: inv GlobalUnlock,r12
 inv GlobalFree,r12
 mov qword ptr [rip+mk_hg],0
 mov rax,r15
 LEAVE_
6: inv GlobalUnlock,r12
7: inv GlobalFree,r12
 mov qword ptr [rip+mk_hg],0
8: xor eax,eax
 LEAVE_

# ---- writing the file of pictures -------------------------------------------------------
# mk_put: rcx = bytes, rdx = how many -> eax = 1 (the failure is kept in mk_err)
PROC mk_put,16
 LOC _n,0
 test rdx,rdx
 jz 9f
 mov rbx,rcx
 mov rsi,rdx
 inv WriteFile,[rip+mk_fh],rbx,rsi,_n,0
 test eax,eax
 jz 8f
 mov eax,[rbp+_n]
 cmp rax,rsi
 jne 8f
 add [rip+mk_off],rsi
 mov eax,1
 LEAVE_
8: mov dword ptr [rip+mk_err],1
9: xor eax,eax
 LEAVE_
# mk_str: rcx = a text (ASCII)
PROC mk_str
 mov rbx,rcx
 inv lstrlenA,rbx
 mov rcx,rbx
 mov rdx,rax
 call mk_put
 LEAVE_
# mk_fmtput: what wsprintfA put in mk_fmt is written
PROC mk_fmtput
 inv lstrlenA,+mk_fmt
 lea rcx,[rip+mk_fmt]
 mov rdx,rax
 call mk_put
 LEAVE_
# mk_objbegin: ecx = the number of the object that starts here
PROC mk_objbegin
 mov ebx,ecx
 lea rdx,[rip+mk_xref]
 mov rax,[rip+mk_off]
 mov [rdx+rbx*8],rax
 STR rdx,"%u 0 obj\n"
 inv wsprintfA,+mk_fmt,rdx,rbx
 call mk_fmtput
 LEAVE_

# mk_raster: the pictures of the pages in mk_mpg -> the file mk_rasp. eax = 1 on success
#  Objects: 1 catalog, 2 page tree; picture k: 3+3k page, 4+3k what draws it, 5+3k the picture
PROC mk_raster
 mov dword ptr [rip+mk_err],0
 mov qword ptr [rip+mk_off],0
 inv CreateFileW,+mk_rasp,0x40000000,0,0,2,0x80,0
 cmp rax,-1
 je 9f
 mov [rip+mk_fh],rax
 STR rcx,"%PDF-1.5\n"
 call mk_str
 xor r13d,r13d             # the picture
2: cmp r13d,[rip+mk_k]
 jae 6f
 lea rax,[rip+mk_mpg]
 mov ebx,[rax+r13*4]
 mov [rip+mk_rpage],ebx
 mov rax,[rip+pgw]         # page size in DIP (1/96 inch)
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 mov rax,[rip+pgh]
 cvtss2sd xmm1,dword ptr [rax+rbx*4]
 movapd xmm6,xmm0
 movapd xmm7,xmm1
 mulsd xmm0,[rip+c_mkdpi]  # 150 dots to the inch
 mulsd xmm1,[rip+c_mkdpi]
 movapd xmm3,xmm0          # not more than about 9 million pixels
 mulsd xmm3,xmm1
 movsd xmm4,[rip+c_mkmax]
 ucomisd xmm3,xmm4
 jbe 21f
 divsd xmm4,xmm3
 sqrtsd xmm4,xmm4
 mulsd xmm0,xmm4
 mulsd xmm1,xmm4
21: addsd xmm0,[rip+c_mkhalf]
 addsd xmm1,[rip+c_mkhalf]
 cvttsd2si eax,xmm0
 mov [rip+mk_rw],eax
 cvttsd2si eax,xmm1
 mov [rip+mk_rh],eax
 mulsd xmm6,[rip+c_mkpt]   # the page in points, in hundredths
 mulsd xmm7,[rip+c_mkpt]
 cvttsd2si eax,xmm6
 mov [rip+mk_a],eax
 cvttsd2si eax,xmm7
 mov [rip+mk_b],eax
 call mk_pixels
 test rax,rax
 jz 8f
 mov r14,rax
 mov eax,[rip+st_w]        # the stamp's code makes the picture: it takes the size from there
 mov [rip+mk_oldw],eax
 mov eax,[rip+st_h]
 mov [rip+mk_oldh],eax
 mov eax,[rip+mk_pw]
 mov [rip+st_w],eax
 mov eax,[rip+mk_ph]
 mov [rip+st_h],eax
 inv png_idat,r14,+PF_BGR,3
 mov r15,rax
 mov rsi,rdx
 mov eax,[rip+mk_oldw]
 mov [rip+st_w],eax
 mov eax,[rip+mk_oldh]
 mov [rip+st_h],eax
 mov rcx,r14
 call vfree
 test r15,r15
 jz 8f
 lea ecx,[r13+r13*2+5]     # the picture itself
 call mk_objbegin
 mov [rip+mk_c],esi
 STR rdx,"<< /Type /XObject /Subtype /Image /Width %u /Height %u /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /DecodeParms << /Predictor 15 /Colors 3 /BitsPerComponent 8 /Columns %u >> /Length %u >>\nstream\n"
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_pw]","dword ptr [rip+mk_ph]","dword ptr [rip+mk_pw]","dword ptr [rip+mk_c]"
 call mk_fmtput
 mov rcx,r15
 mov rdx,rsi
 call mk_put
 STR rcx,"\nendstream\nendobj\n"
 call mk_str
 mov rcx,r15
 call vfree
 call mk_wh                # mk_a, mk_b -> mk_w1, mk_w2, mk_h1, mk_h2 (whole and hundredths)
 STR rdx,"q %u.%02u 0 0 %u.%02u 0 0 cm /Im0 Do Q\n"
 inv wsprintfA,+mk_fm2,rdx,"dword ptr [rip+mk_w1]","dword ptr [rip+mk_w2]","dword ptr [rip+mk_h1]","dword ptr [rip+mk_h2]"
 inv lstrlenA,+mk_fm2
 mov [rip+mk_c],eax
 lea ecx,[r13+r13*2+4]     # what draws it
 call mk_objbegin
 STR rdx,"<< /Length %u >>\nstream\n"
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_c]"
 call mk_fmtput
 lea rcx,[rip+mk_fm2]
 call mk_str
 STR rcx,"endstream\nendobj\n"
 call mk_str
 lea ecx,[r13+r13*2+3]     # the page
 call mk_objbegin
 lea eax,[r13+r13*2+5]
 mov [rip+mk_d],eax
 dec eax
 mov [rip+mk_c],eax
 STR rdx,"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %u.%02u %u.%02u] /Resources << /XObject << /Im0 %u 0 R >> >> /Contents %u 0 R >>\nendobj\n"
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_w1]","dword ptr [rip+mk_w2]","dword ptr [rip+mk_h1]","dword ptr [rip+mk_h2]","dword ptr [rip+mk_d]","dword ptr [rip+mk_c]"
 call mk_fmtput
 inc r13d
 jmp 2b
6: mov ecx,2               # the page tree
 call mk_objbegin
 STR rdx,"<< /Type /Pages /Count %u /Kids [ "
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_k]"
 call mk_fmtput
 xor r13d,r13d
61: cmp r13d,[rip+mk_k]
 jae 62f
 lea eax,[r13+r13*2+3]
 mov [rip+mk_c],eax
 STR rdx,"%u 0 R "
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_c]"
 call mk_fmtput
 inc r13d
 jmp 61b
62: STR rcx,"] >>\nendobj\n"
 call mk_str
 mov ecx,1                 # the catalog
 call mk_objbegin
 STR rcx,"<< /Type /Catalog /Pages 2 0 R >>\nendobj\n"
 call mk_str
 mov r14,[rip+mk_off]      # the table of the places of the objects
 mov eax,[rip+mk_k]
 lea eax,[rax+rax*2+3]
 mov [rip+mk_c],eax
 STR rdx,"xref\n0 %u\n0000000000 65535 f \n"
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_c]"
 call mk_fmtput
 mov r13d,1
63: cmp r13d,[rip+mk_c]
 jae 64f
 lea rax,[rip+mk_xref]
 mov edx,[rax+r13*8]
 mov [rip+mk_d],edx
 STR rdx,"%010u 00000 n \n"
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_d]"
 call mk_fmtput
 inc r13d
 jmp 63b
64: mov [rip+mk_d],r14d
 STR rdx,"trailer\n<< /Size %u /Root 1 0 R >>\nstartxref\n%u\n"
 inv wsprintfA,+mk_fmt,rdx,"dword ptr [rip+mk_c]","dword ptr [rip+mk_d]"
 call mk_fmtput
 STR rcx,"%EOF\n"
 call mk_str
 inv CloseHandle,[rip+mk_fh]
 mov eax,1
 cmp dword ptr [rip+mk_err],0
 je 99f
 jmp 91f
8: mov dword ptr [rip+mk_err],1
 inv CloseHandle,[rip+mk_fh]
91: inv DeleteFileW,+mk_rasp
9: xor eax,eax
99: LEAVE_
# mk_wh: mk_a, mk_b (hundredths of a point) -> mk_w1.mk_w2, mk_h1.mk_h2
mk_wh:
 mov eax,[rip+mk_a]
 xor edx,edx
 mov ecx,100
 div ecx
 mov [rip+mk_w1],eax
 mov [rip+mk_w2],edx
 mov eax,[rip+mk_b]
 xor edx,edx
 div ecx
 mov [rip+mk_h1],eax
 mov [rip+mk_h2],edx
 ret
.section .rdata,"dr"
 .p2align 3
c_mkdpi: .double 1.5625    # 150 / 96
c_mkmax: .double 9000000
c_mkhalf: .double 0.5
c_mkpt: .double 75         # DIP -> hundredths of a point (0.75 * 100)
.data
mk_a: .long 0
mk_b: .long 0
mk_c: .long 0
mk_d: .long 0
mk_w1: .long 0
mk_w2: .long 0
mk_h1: .long 0
mk_h2: .long 0
.bss
mk_fm2: .skip 200
.text

# mk_dump: rcx = path: the document as it is now, boxes and all, written there. eax = 1 on success
PROC mk_dump,16
 LOC _got,0
 inv CreateFileW,rcx,0x40000000,0,0,2,0x80,0
 cmp rax,-1
 je 9f
 mov r12,rax
 xor r13d,r13d
2: mov r8,[rip+doclen]
 sub r8,r13
 jz 3f
 mov eax,0x10000000
 cmp r8,rax
 cmova r8,rax
 mov r14,r8
 mov rdx,[rip+docbuf]
 add rdx,r13
 inv WriteFile,r12,rdx,r8,_got,0
 test eax,eax
 jz 7f
 mov eax,[rbp+_got]
 cmp rax,r14
 jne 7f
 add r13,rax
 jmp 2b
3: inv CloseHandle,r12
 mov eax,1
 LEAVE_
7: inv CloseHandle,r12
9: xor eax,eax
 LEAVE_

# ed_maskfinal: (through do_edit) the open document is the file of pictures; the pages of the
#  file mk_oldp come in, except the ones the pictures replace, and the page tree is rewritten
PROC ed_maskfinal
 call tree_begin
 mov esi,[rip+leafn]       # the pictures are leaves 0..k-1; the pages that come in follow
 mov [rip+mk_base],esi
 lea rax,[rip+mk_skip]
 mov [rip+im_skip],rax
 lea rcx,[rip+mk_oldp]
 call im_file
 mov qword ptr [rip+im_skip],0
 xor ebx,ebx               # the pages of the document, in their order
 mov dword ptr [rip+ordn],0
 lea rdi,[rip+ordlist]
 xor r12d,r12d             # the picture to come
2: mov eax,[rip+leafn]
 sub eax,[rip+mk_base]
 cmp ebx,eax
 jae 5f
 lea rax,[rip+mk_skip]
 cmp byte ptr [rax+rbx],0
 je 3f
 mov eax,r12d              # a page that was covered: its picture
 inc r12d
 jmp 4f
3: lea eax,[rbx+rsi]
4: mov ecx,[rip+ordn]
 mov [rdi+rcx*4],eax
 inc dword ptr [rip+ordn]
 inc ebx
 jmp 2b
5: call write_tree
 LEAVE_
.data
mk_base: .long 0
.text

# mk_final: the boxes made final: the pages that have one become pictures, the file is new
PROC mk_final
 cmp dword ptr [rip+npages],0
 je 9f
 cmp dword ptr [rip+mg_on],0
 jne 9f
 xor r12d,r12d             # the pages that carry a box
 xor r13d,r13d
2: cmp r13d,[rip+npages]
 jae 4f
 lea rax,[rip+mk_skip]
 mov byte ptr [rax+r13],0
 inv ob_ensure,r13
 test eax,eax
 jz 3f
 xor ecx,ecx
 lea rdx,[rip+ob_list]
21: cmp ecx,[rip+ob_n]
 jae 3f
 cmp dword ptr [rdx+OB_KIND],K_MASK
 je 22f
 add rdx,OB_SIZE
 inc ecx
 jmp 21b
22: lea rax,[rip+mk_skip]
 mov byte ptr [rax+r13],1
 lea rax,[rip+mk_mpg]
 mov [rax+r12*4],r13d
 inc r12d
 cmp r12d,20000
 jae 4f
3: inc r13d
 jmp 2b
4: mov [rip+mk_k],r12d
 test r12d,r12d
 jnz 5f
 STR rcx,"가린 곳이 없습니다. 먼저 가릴 곳을 지정하세요."
 call mk_say
 LEAVE_
5: STR rcx,"INKPDF_MASKOUT"  # the tests give the new file's name here and are not asked
 call u8w
 inv GetEnvironmentVariableW,rax,+dlgpath,1000
 test eax,eax
 jnz 6f
 STR rcx,"가림이 있는 %u쪽은 그림으로 바뀌어 글을 고르거나 찾을 수 없게 되고, 가린 부분 밑의 내용은 새 파일에 남지 않습니다. 지금 파일은 그대로 두고 다른 이름으로 저장합니다. 계속할까요?"
 call u8w
 inv wsprintfW,+statbuf,rax,r12
 STR rcx,"INK PDF"
 call u8w
 inv MessageBoxW,[rip+hwnd],+statbuf,rax,0x34
 cmp eax,6
 jne 9f
 inv file_dialog,1
 test eax,eax
 jz 9f
6: inv GetTempPathW,260,+mk_tmp
 inv GetCurrentProcessId
 mov esi,eax
 STR rcx,"%sinkpdf-mask-%X-a.pdf"
 call u8w
 inv wsprintfW,+mk_oldp,rax,+mk_tmp,rsi
 STR rcx,"%sinkpdf-mask-%X-b.pdf"
 call u8w
 inv wsprintfW,+mk_rasp,rax,+mk_tmp,rsi
 inv LoadCursorW,0,32514
 inv SetCursor,rax
 lea rcx,[rip+mk_oldp]
 call mk_dump
 test eax,eax
 jz 8f
 call mk_raster
 test eax,eax
 jz 8f
 inv lstrcpynW,+mk_orig,+filepath,1024
 inv open_path,+mk_rasp
 test eax,eax
 jz 7f
 mov dword ptr [rip+ed_struct],1
 lea rax,[rip+ed_maskfinal]
 call do_edit
 mov qword ptr [rip+im_skip],0
 test eax,eax
 jz 7f
 inv save_file,+dlgpath
 test eax,eax
 jz 7f
 inv open_path,+dlgpath    # the new file, as it is: no steps to undo back into the pictures
 inv DeleteFileW,+mk_oldp
 inv DeleteFileW,+mk_rasp
 call set_cursor
 STR rcx,"저장했습니다. 가린 쪽은 그림으로 바뀌었고, 원래 파일은 그대로입니다."
 call mk_say
 LEAVE_
7: inv open_path,+mk_oldp  # it did not work out: the document as it was
 inv lstrcpynW,+filepath,+mk_orig,1024
 mov dword ptr [rip+need_as],1
 call set_title
8: inv DeleteFileW,+mk_oldp
 inv DeleteFileW,+mk_rasp
 call set_cursor
 STR rcx,"가림을 확정하지 못했습니다. 문서는 그대로 두었습니다."
 call mk_say
9: LEAVE_
