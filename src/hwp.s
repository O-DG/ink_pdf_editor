# ============================================================================
#  hwp.s - hwp (version 5.0) from what export.s has read: a compound file with the streams
#  FileHeader, DocInfo, BodyText/Section0.. and BinData/BIN0001.png.., not compressed.
#  A stream is a row of records {tag 10 bits, level 10, size 12} and their data.
#  Lengths are HWPUNIT (1/7200 inch); distances of a paragraph are kept doubled.
# ============================================================================
.macro REC tag,level,size
 mov r8d,\size
 mov edx,\level
 mov ecx,\tag
 call hw_rec
.endm
.macro W4 v
 mov ecx,\v
 call xw4
.endm
.macro W2 v
 mov ecx,\v
 call xw2
.endm
.macro W1 v
 mov ecx,\v
 call xw1
.endm
.macro WZ n
 mov ecx,\n
 call xzero
.endm
.data
 .p2align 2
hw_mask: .long 0           # kinds of control characters in the paragraph
hw_n: .long 0              # its characters
hw_cs: .long 0             # look of the last ones
hw_ncs: .long 0
hw_secn: .long 0           # section being written
hw_inst: .long 0
hw_first: .long 0          # the paragraph carries the section's settings
hw_last: .long 0           # it is the last one of its section
.bss
 .p2align 3
hw_key: .skip 96
.text
PROC hw_rec                # ecx = tag, edx = level, r8d = size
 mov ebx,edx
 shl ebx,10
 or ebx,ecx
 mov esi,r8d
 cmp esi,0xFFF
 jae 1f
 mov eax,esi
 shl eax,20
 or ebx,eax
 W4 ebx
 LEAVE_
1: or ebx,0xFFF00000
 W4 ebx
 W4 esi
 LEAVE_
# hw_stream: rcx = folder, rdx = name (UTF-16), r8 = data, r9 = length
PROC hw_stream,16
 LOC _st,0
 LOC _n,8
 mov rbx,rcx
 mov r12,rdx
 mov rsi,r8
 mov rdi,r9
 mov qword ptr [rbp+_st],0
 com rbx,3,r12,0x1012,0,0,_st
 test eax,eax
 js 8f
 com [rbp+_st],4,rsi,rdi,_n
 test eax,eax
 js 7f
 cmp [rbp+_n],edi
 je 9f
7: mov dword ptr [rip+ex_err],1
9: mov rcx,[rbp+_st]
 call rel
 LEAVE_
8: mov dword ptr [rip+ex_err],1
 LEAVE_
PROC hw_flush              # rcx = folder, rdx = name: the current buffer becomes that stream
 mov rax,[rip+eb]
 mov r8,[rax]
 mov r9,[rax+8]
 sub r9,r8
 call hw_stream
 call eb_reset
 LEAVE_
PROC hw_open               # the file and its folders. eax = 1
 inv StgCreateDocfile,+ex_tmp,0x1012,0,+ex_stg
 test eax,eax
 js 9f
 STR rcx,"BinData"
 call u8w
 mov rbx,rax
 com [rip+ex_stg],5,rbx,0x1012,0,0,+ex_sbin
 test eax,eax
 js 9f
 STR rcx,"BodyText"
 call u8w
 mov rbx,rax
 com [rip+ex_stg],5,rbx,0x1012,0,0,+ex_sbody
 test eax,eax
 js 9f
 mov eax,1
 LEAVE_
9: xor eax,eax
 LEAVE_
PROC hw_close
 cmp qword ptr [rip+ex_stg],0
 je 9f
 com [rip+ex_stg],9,0      # Commit
 test eax,eax
 jns 1f
 mov dword ptr [rip+ex_err],1
1: .irp o,ex_sbin,ex_sbody,ex_stg
 mov rcx,[rip+\o]
 mov qword ptr [rip+\o],0
 call rel
 .endr
9: LEAVE_
# hw_id: rcx = buffer of keys, edx = size of a key, hw_key = the key -> eax = its number there
PROC hw_id
 mov rbx,rcx
 mov r12d,edx
 mov rax,[rbx+8]
 sub rax,[rbx]
 xor edx,edx
 div r12
 mov r13d,eax              # so many
 mov r14d,eax
 mov rdx,[rbx+8]
1: sub rdx,r12             # the last ones first
 dec r14d
 js 2f
 mov rsi,rdx
 lea rdi,[rip+hw_key]
 mov ecx,r12d
 repe cmpsb
 jne 1b
 mov eax,r14d
 LEAVE_
2: mov rsi,[rip+eb]
 mov [rip+eb],rbx
 mov ecx,r12d
 call eb_room
 mov [rip+eb],rsi
 mov rdi,rax
 lea rsi,[rip+hw_key]
 mov ecx,r12d
 rep movsb
 mov eax,r13d
 mov ecx,65534
 cmp eax,ecx
 cmova eax,ecx
 LEAVE_
# hw_setcs: rcx = XR, or 0: the characters that follow look like that (eb_b: {place, kind})
PROC hw_setcs
 xor eax,eax
 mov [rip+hw_key],rax
 mov dword ptr [rip+hw_key+8],0
 mov dword ptr [rip+hw_key+12],0
 mov dword ptr [rip+hw_key],1000
 test rcx,rcx
 jz 1f
 mov eax,[rcx+XR_SZ]       # hundredths of a point
 lea eax,[rax+rax*4]
 mov edx,100
 cmp eax,edx
 cmovl eax,edx
 mov edx,409600
 cmp eax,edx
 cmovg eax,edx
 mov [rip+hw_key],eax
 mov eax,[rcx+XR_COL]      # RRGGBB -> BBGGRR
 bswap eax
 shr eax,8
 mov [rip+hw_key+4],eax
 mov eax,[rcx+XR_FL]
 and eax,XF_B|XF_I|XF_SERIF
 mov [rip+hw_key+8],eax
1: inv hw_id,+eb_kc,16
 cmp eax,[rip+hw_cs]
 je 9f
 mov [rip+hw_cs],eax
 inc dword ptr [rip+hw_ncs]
 mov rbx,[rip+eb]
 EB eb_b
 W4 "dword ptr [rip+hw_n]"
 W4 "dword ptr [rip+hw_cs]"
 mov [rip+eb],rbx
9: LEAVE_
# hw_ctl: ecx = character, edx = id: a control of 8 characters in the text (eb_a)
PROC hw_ctl
 mov ebx,ecx
 mov esi,edx
 W2 ebx
 W4 esi
 WZ 8
 W2 ebx
 add dword ptr [rip+hw_n],8
 mov eax,1
 mov ecx,ebx
 shl eax,cl
 or [rip+hw_mask],eax
 LEAVE_
PROC hw_tab
 inv hw_ctl,9,0
 LEAVE_
PROC hw_run                # rcx = XR, edx = 1: a blank first
 mov rbx,rcx
 mov esi,edx
 call hw_setcs
 test esi,esi
 jz 1f
 W2 32
 inc dword ptr [rip+hw_n]
1: mov esi,[rbx+XR_LEN]
 lea ecx,[rsi+rsi]
 call eb_room
 mov rdi,rax
 mov rdx,[rbx+XR_TXT]
 add [rip+hw_n],esi
2: movzx eax,word ptr [rdx]
 cmp eax,32
 jae 3f
 mov eax,32
3: stosw
 add rdx,2
 dec esi
 jnz 2b
 LEAVE_
# hw_para: the paragraph pa_*
PROC hw_para
 EB eb_a
 call eb_reset
 EB eb_b
 call eb_reset
 EB eb_a
 xor eax,eax
 mov [rip+hw_mask],eax
 mov [rip+hw_n],eax
 mov [rip+hw_ncs],eax
 mov dword ptr [rip+hw_cs],-1
 xor ecx,ecx
 call hw_setcs
 cmp dword ptr [rip+hw_first],0
 je 1f
 inv hw_ctl,2,0x73656364   # "secd", "cold"
 inv hw_ctl,2,0x636F6C64
1: mov rdi,[rip+of_xp]
 xor r15d,r15d             # pictures
 cmp dword ptr [rip+ex_new],0
 je 2f
 mov r15d,[rdi+XP_IMN]
2: mov ebx,r15d
21: dec ebx
 js 22f
 inv hw_ctl,11,0x67736F20  # "gso "
 jmp 21b
22: mov dword ptr [rip+hw_key],0
 lea rdi,[rip+hw_key]
 xor eax,eax
 mov ecx,11
 rep stosq
 mov ecx,[rip+pa_tn]       # tab stops
 mov [rip+hw_key],ecx
 lea rsi,[rip+pa_tab]
 lea rdi,[rip+hw_key+4]
 rep movsd
 inv hw_id,+eb_kt,84
 mov r12d,eax
 xor eax,eax               # the kind of paragraph
 lea rdi,[rip+hw_key]
 mov ecx,4
 rep stosq
 mov eax,[rip+pa_l]
 mov [rip+hw_key],eax
 mov eax,[rip+pa_first]
 mov [rip+hw_key+4],eax
 mov eax,[rip+pa_before]
 mov [rip+hw_key+8],eax
 mov eax,[rip+pa_line]
 mov [rip+hw_key+12],eax
 mov eax,[rip+pa_both]
 mov [rip+hw_key+16],eax
 mov [rip+hw_key+20],r12d
 inv hw_id,+eb_kp,32
 mov r12d,eax
 mov eax,[rip+pa_a]
 cmp eax,[rip+pa_z]
 ja 3f
 inv ex_text,+hw_tab,+hw_run
3: W2 13                    # its end
 inc dword ptr [rip+hw_n]
 EB eb_doc
 REC 0x42,0,24
 mov ebx,[rip+hw_n]
 cmp dword ptr [rip+hw_last],0
 je 31f
 or ebx,0x80000000
31: W4 ebx
 W4 "dword ptr [rip+hw_mask]"
 W2 r12d
 W1 0
 xor ebx,ebx               # a new page in front of it
 cmp dword ptr [rip+ex_new],0
 je 32f
 cmp dword ptr [rip+hw_first],0
 jne 32f
 mov ebx,4
32: W1 ebx
 W2 "dword ptr [rip+hw_ncs]"
 WZ 10
 mov ebx,[rip+hw_n]
 add ebx,ebx
 cmp ebx,2                 # an empty paragraph must not have this record: Hangul calls the file damaged
 je 33f
 REC 0x43,1,ebx
 inv xmem,[rip+eb_a],rbx
33:
 mov ebx,[rip+hw_ncs]
 shl ebx,3
 REC 0x44,1,ebx
 inv xmem,[rip+eb_b],rbx
 cmp dword ptr [rip+hw_first],0
 je 4f
 call hw_secd
 mov dword ptr [rip+hw_first],0
4: test r15d,r15d
 jz 9f
 mov rdi,[rip+of_xp]
 mov ebx,[rdi+XP_IM0]
 shl rbx,5
 add rbx,[rip+eb_im]
5: inv hw_pic,rbx
 add rbx,32
 dec r15d
 jnz 5b
9: LEAVE_
PROC hw_secd               # the settings of the section, and one column
 mov rsi,[rip+of_xp]
 REC 0x47,1,47
 W4 0x73656364
 W4 0
 W2 1134
 W4 0
 W4 8000
 WZ 29
 REC 0x49,2,40
 mov eax,[rsi+XP_W]
 mov edi,[rsi+XP_H]
 xor ebx,ebx
 cmp eax,edi               # lying: the shorter side is the width, and it is turned
 jle 1f
 xchg eax,edi
 inc ebx
1: lea eax,[rax+rax*4]
 W4 eax
 lea eax,[rdi+rdi*4]
 W4 eax
 .irp m,ex_ml,ex_mr,ex_mt,ex_mb
 mov eax,[rip+\m]
 lea eax,[rax+rax*4]
 W4 eax
 .endr
 WZ 12
 W4 ebx
 mov edi,2
2: REC 0x4A,2,28            # footnotes, endnotes
 W4 0
 WZ 24
 dec edi
 jnz 2b
 mov edi,3
3: REC 0x4B,2,14
 W4 1
 W4 0x05890589
 W4 0x05890589
 W2 1
 dec edi
 jnz 3b
 REC 0x47,1,16
 W4 0x636F6C64
 W2 0x1004
 W2 0
 WZ 8
 LEAVE_
# hw_pic: rcx = picture of the page: where it is on the paper, behind the text
PROC hw_pic
 mov rbx,rcx
 mov r12d,[rbx+8]
 sub r12d,[rbx]
 lea r12d,[r12+r12*4]      # width, height
 mov r13d,[rbx+12]
 sub r13d,[rbx+4]
 lea r13d,[r13+r13*4]
 mov r14d,[rbx]
 lea r14d,[r14+r14*4]
 mov r15d,[rbx+4]
 lea r15d,[r15+r15*4]
 inc dword ptr [rip+hw_inst]
 REC 0x47,1,46
 W4 0x67736F20
 W4 0x044A4000
 W4 r15d
 W4 r14d
 W4 r12d
 W4 r13d
 W4 "dword ptr [rip+hw_inst]"
 WZ 8
 mov esi,[rip+hw_inst]
 add esi,0x10000000
 W4 esi
 WZ 6
 REC 0x4C,2,196
 W4 0x24706963             # "$pic", twice
 W4 0x24706963
 WZ 10
 W2 1
 W4 r12d
 W4 r13d
 W4 r12d
 W4 r13d
 W4 0x24080000
 W2 0
 mov eax,r12d
 shr eax,1
 W4 eax
 mov eax,r13d
 shr eax,1
 W4 eax
 W2 1
 mov esi,3                 # moved, sized, turned: none of it
1: W4 0
 W4 0x3FF00000
 WZ 24
 W4 0
 W4 0x3FF00000
 WZ 8
 dec esi
 jnz 1b
 REC 0x55,3,82
 WZ 12
 W4 0
 W4 0
 W4 r12d
 W4 0
 W4 r12d
 W4 r13d
 W4 0
 W4 r13d
 W4 0                      # what is seen of it: all, in units of 1/75 pixel
 W4 0
 mov eax,[rbx+16]
 lea rcx,[rip+ex_mpx]
 mov esi,[rcx+rax*4]
 movzx eax,si
 imul eax,eax,75
 W4 eax
 shr esi,16
 imul esi,esi,75
 W4 esi
 WZ 8
 WZ 3
 W2 "dword ptr [rbx+16]"
 W1 0
 mov esi,[rip+hw_inst]
 add esi,0x20000000
 W4 esi
 W4 0
 LEAVE_
PROC hw_endsec             # the section closes with an empty line of no height
 mov dword ptr [rip+hw_last],1
 mov dword ptr [rip+pa_a],1
 xor eax,eax
 mov [rip+pa_z],eax
 mov [rip+pa_l],eax
 mov [rip+pa_first],eax
 mov [rip+pa_before],eax
 mov [rip+pa_both],eax
 mov [rip+pa_tn],eax
 mov dword ptr [rip+pa_line],20
 call hw_para
 mov dword ptr [rip+hw_last],0
 STR rcx,"Section%u"
 call u8w
 inv wsprintfW,+ex_ps2,rax,"dword ptr [rip+hw_secn]"
 inv hw_flush,[rip+ex_sbody],+ex_ps2
 inc dword ptr [rip+hw_secn]
 LEAVE_
PROC hw_all
 call ex_dark
 EB eb_doc
 call eb_reset
 mov dword ptr [rip+hw_secn],0
 mov dword ptr [rip+hw_inst],0
 mov dword ptr [rip+hw_last],0
 xor ebx,ebx
1: mov r12d,ebx
 shl r12,6
 add r12,[rip+eb_xp]
 test ebx,ebx
 jz 2f
 mov eax,[r12+XP_W]
 cmp eax,[r12-64+XP_W]
 jne 15f
 mov eax,[r12+XP_H]
 cmp eax,[r12-64+XP_H]
 je 3f
15: call hw_endsec
2: inv ex_margins,rbx
 mov dword ptr [rip+hw_first],1
3: mov [rip+of_xp],r12
 inv ex_flow,rbx,+hw_para
 inc ebx
 cmp ebx,[rip+npages]
 jb 1b
 call hw_endsec
 # DocInfo
 REC 0x10,0,26
 W2 "dword ptr [rip+hw_secn]"
 mov esi,6
4: W2 1
 dec esi
 jnz 4b
 WZ 12
 REC 0x11,0,72
 W4 "dword ptr [rip+ex_med]"
 mov esi,7
5: W4 2
 dec esi
 jnz 5b
 W4 1
 mov rax,[rip+eb_kc+8]
 sub rax,[rip+eb_kc]
 shr rax,4
 mov r12d,eax
 W4 r12d
 mov rax,[rip+eb_kt+8]
 sub rax,[rip+eb_kt]
 xor edx,edx
 mov ecx,84
 div rcx
 mov r13d,eax
 W4 r13d
 W4 0
 W4 0
 mov rax,[rip+eb_kp+8]
 sub rax,[rip+eb_kp]
 shr rax,5
 mov r14d,eax
 W4 r14d
 W4 1
 WZ 12
 xor ebx,ebx               # pictures
6: cmp ebx,[rip+ex_med]
 jae 7f
 inc ebx
 REC 0x12,1,12
 W2 0x121
 W2 ebx
 W2 3
 lea rax,[rip+ex_mext]
 lea rcx,[rip+ex_png]
 lea rdx,[rip+ex_jpg]
 cmp byte ptr [rax+rbx],0
 cmovne rcx,rdx
 call u8w
 inv xmem,rax,6
 jmp 6b
7: mov esi,7                # fonts, by group of characters
8: .irp f,of_sans,of_serif
 lea rcx,[rip+\f]
 call u8w
 mov rbx,rax
 inv lstrlenW,rax
 mov edi,eax
 lea eax,[rdi+rdi+3]
 REC 0x13,1,eax
 W1 0
 W2 edi
 lea edx,[rdi+rdi]
 inv xmem,rbx,rdx
 .endr
 dec esi
 jnz 8b
 REC 0x14,1,40
 WZ 40
 mov rbx,[rip+eb_kc]
10: REC 0x15,1,74
 mov edi,[rbx+8]
 mov eax,edi
 shr eax,2
 and eax,1
 mov esi,7
11: mov eax,edi
 shr eax,2
 and eax,1
 W2 eax
 dec esi
 jnz 11b
 .irp v,100,0,100,0
 W4 \v*0x01010101
 W2 \v*0x0101
 W1 \v
 .endr
 W4 "dword ptr [rbx]"
 mov eax,edi               # bit 0 slanted, 1 bold
 and eax,XF_I
 shr eax,1
 test edi,XF_B
 jz 12f
 or eax,2
12: or eax,1<<25            # blanks as wide as the font has them
 W4 eax
 W2 0x0A0A
 W4 "dword ptr [rbx+4]"
 W4 0
 W4 0xFFFFFFFF
 W4 0xB2B2B2
 W2 1
 W4 0
 add rbx,16
 dec r12d
 jnz 10b
 mov rbx,[rip+eb_kt]
13: mov edi,[rbx]
 lea eax,[rdi*8+8]
 REC 0x16,1,eax
 W4 0
 W4 edi
 xor esi,esi
14: cmp esi,edi
 jae 16f
 mov eax,[rbx+rsi*4+4]
 imul eax,eax,10
 W4 eax
 W4 0
 inc esi
 jmp 14b
16: add rbx,84
 dec r13d
 jnz 13b
 mov rbx,[rip+eb_kp]
17: REC 0x19,1,54
 xor eax,eax                # 0 both sides, 1 left
 cmp dword ptr [rbx+16],0
 sete al
 shl eax,2                 # (lines break between words)
 W4 eax
 mov eax,[rbx]
 imul eax,eax,10
 W4 eax
 W4 0
 mov eax,[rbx+4]
 imul eax,eax,10
 W4 eax
 mov eax,[rbx+8]
 imul eax,eax,10
 W4 eax
 W4 0
 mov eax,[rbx+12]
 imul eax,eax,10
 W4 eax
 W2 "dword ptr [rbx+20]"
 W2 0
 W2 1
 WZ 8
 W4 0
 W4 1                      # the distance of lines is a length
 mov eax,[rbx+12]
 imul eax,eax,10
 W4 eax
 add rbx,32
 dec r14d
 jnz 17b
 REC 0x1A,1,30
 STR rcx,"바탕글"
 call u8w
 mov rbx,rax
 W2 3
 inv xmem,rbx,6
 STR rcx,"Normal"
 call u8w
 mov rbx,rax
 W2 6
 inv xmem,rbx,12
 W2 0
 W2 1042
 W4 0                      # kinds of paragraph and of character
 REC 0x1E,0,4
 W4 0
 REC 0x1F,1,20
 WZ 20
 STR rcx,"DocInfo"
 call u8w
 inv hw_flush,[rip+ex_stg],rax
 X "HWP Document File"
 WZ 15
 W4 0x05000300
 W4 0
 WZ 216
 STR rcx,"FileHeader"
 call u8w
 inv hw_flush,[rip+ex_stg],rax
 LEAVE_
