# ============================================================================
#  select.s - the select state (no tool chosen). What this program added to the
#  pages (stamps, pen strokes, highlights) can be pointed at, selected, moved,
#  resized, recoloured and deleted; text under the pointer opens the line editor.
#  The right button opens menus for objects, text and pages.
#
#  An object is one content stream written by ap_begin: "Q .. Q q <ops> Q". Editing
#  it writes a new revision of that stream object (same number) as an incremental
#  update, so undo works as for any other edit.
# ============================================================================
.set OB_MAX,256
.set OB_NUM,0              # content stream object
.set OB_KIND,4             # 1 stamp, 2 stroke, 3 highlight
.set OB_X0,8               # box in user space
.set OB_Y0,16
.set OB_X1,24
.set OB_Y1,32
.set OB_IMG,40             # stamp: image object
.set OB_COL,44             # stroke, highlight: colour
.set OB_PX0,48             # box in view DIP of the page
.set OB_PY0,56
.set OB_PX1,64
.set OB_PY1,72
.set OB_SIZE,80
.set K_STAMP,1
.set K_STROKE,2
.set K_HIGH,3
.set K_MASK,4             # a black box that hides: /InkMask gs

.data
 .p2align 3
 .globl ob_n,ob_sel,ob_hov,ob_page,space_on,ob_selnum,ob_list
ob_page: .long -1
ob_gen: .long -1
ob_mask: .long 0           # a mask is on the page (also one past the end of ob_list)
ob_n: .long 0
ob_hov: .long -1
ob_sel: .long -1           # index in ob_list (page ob_page)
ob_selnum: .long 0         # the selection by stream number: survives a new scan
ob_selpg: .long -1
ob_sellast: .long 0        # after a new picture: the last object of the page
ob_part: .long 0           # what is held: 0 the object, 1..4 a corner
ob_moved: .long 0
ob_px: .long 0
ob_py: .long 0
ob_r0: .long 0,0,0,0       # the selection in client pixels when pressed
ob_rc: .long 0,0,0,0       # where it goes
ob_mode: .long 0           # parser: 0 list, 1 hit test
ob_hitok: .long 0
ob_e_num: .long 0          # the edit: stream, kind of change, colour
ob_e_mode: .long 0         # 1 transform, 2 delete, 3 colour, 4 another picture
ob_e_col: .long 0
ob_e_pg: .long 0
ob_e_rot: .long 0
ob_e_in: .long 0           # ob_edit_g called inside ms_del_g
space_on: .long 0          # Space held: the pointer moves the view
 .p2align 3
ob_e_m: .double 1,0,0,1,0,0
ob_e_box: .double 0,0,0,0
ob_hx: .double 0
ob_hy: .double 0
ob_tol: .double 0
c_big: .double 1e300
c_255: .double 255
c_mm: .double 0.26458333333333333  # DIP -> mm
 .p2align 4
c_abs: .quad 0x7FFFFFFFFFFFFFFF,0x7FFFFFFFFFFFFFFF
sk_rotate: .ascii "Rotate\0\0"
.bss
 .p2align 4
ob_list: .skip OB_MAX*OB_SIZE
ob_ctm: .skip 48*10
ob_txt: .skip 512
.text

# ---- reading the objects of a page ---------------------------------------------------
# ob_parse: rcx = decoded stream, edx = its object number. List mode: append the object
#  it draws. Hit mode: ob_hitok = 1 when it draws near ob_hx, ob_hy
PROC ob_parse,0x140
 LOC _ops,0                # 8 operands
 LOC _bb,64                # box
 LOC _m,96
 LOC _p,144                # previous point
 LOC _lw,160
 LOC _pad,168
 LOC _kind,176
 LOC _img,180
 LOC _col,184
 LOC _num,188
 LOC _d,192
 LOC _q,200
 LOC _op,204
 mov rsi,rcx
 mov [rbp+_num],edx
 xor eax,eax
 mov [rbp+_kind],eax
 mov [rbp+_img],eax
 mov dword ptr [rbp+_col],-1
 mov [rbp+_q],eax
 mov [rbp+_d],eax
 mov rax,0x3FF0000000000000
 mov [rbp+_lw],rax
 xorpd xmm0,xmm0
 movsd [rbp+_pad],xmm0
 movsd xmm0,[rip+c_big]
 movsd [rbp+_bb],xmm0
 movsd [rbp+_bb+8],xmm0
 xorpd xmm1,xmm1
 subsd xmm1,xmm0
 movsd [rbp+_bb+16],xmm1
 movsd [rbp+_bb+24],xmm1
 lea r12,[rip+ob_ctm]      # matrix stack
 lea rdi,[rip+identity]
 movups xmm0,[rdi]
 movups [r12],xmm0
 movups xmm0,[rdi+16]
 movups [r12+16],xmm0
 movups xmm0,[rdi+32]
 movups [r12+32],xmm0
 xor r13d,r13d             # operands
 # ours: Q .. Q q first
2: call lex
 cmp eax,T_KEY
 jne 9f
 cmp rcx,1
 jne 9f
 cmp byte ptr [rdx],'Q'
 jne 3f
 inc dword ptr [rbp+_q]
 jmp 2b
3: cmp byte ptr [rdx],'q'
 jne 9f
 cmp dword ptr [rbp+_q],0
 je 9f
 xor r15d,r15d             # depth
.Lob_next:
 call lex
 test eax,eax
 jz .Lob_end
 cmp eax,T_NUM
 jne 4f
 cmp r13d,8
 jb 31f
 xor r13d,r13d
31: movsd [rbp+_ops+r13*8],xmm0
 inc r13d
 jmp .Lob_next
4: cmp eax,T_NAME
 jne 5f
 mov r14,rdx               # the last name (for Do)
 mov [rbp+_d],ecx
 jmp .Lob_next
5: cmp eax,T_KEY
 jne .Lob_clear
 cmp rcx,2
 ja .Lob_clear
 movzx eax,byte ptr [rdx]
 cmp rcx,2
 jne 6f
 movzx ecx,byte ptr [rdx+1]
 shl ecx,8
 or eax,ecx
6: cmp eax,'q'
 je .Lob_q
 cmp eax,'Q'
 je .Lob_Q
 cmp eax,0x6D63            # cm
 je .Lob_cm
 cmp eax,'w'
 je .Lob_w
 cmp eax,0x4752            # RG
 je .Lob_col
 cmp eax,0x6772            # rg
 je .Lob_col
 cmp eax,0x7367            # gs: the name InkMask makes a mask of the box that follows
 jne 61f
 cmp dword ptr [rbp+_d],7
 jne .Lob_clear
 cmp dword ptr [r14],0x4D6B6E49 # "InkM"
 jne .Lob_clear
 cmp dword ptr [rbp+_kind],0
 jne .Lob_clear
 mov dword ptr [rbp+_kind],K_MASK
 mov dword ptr [rip+ob_mask],1
 jmp .Lob_clear
61:
 mov [rbp+_op],eax
 cmp eax,'m'
 je .Lob_ml
 cmp eax,'l'
 je .Lob_ml
 cmp eax,0x6572            # re
 je .Lob_re
 cmp eax,0x6F44            # Do
 je .Lob_do
 cmp eax,0x5442            # BT: text, not an object here
 je 9f
.Lob_clear:
 xor r13d,r13d
 jmp .Lob_next
.Lob_q:
 cmp r15d,8
 jae .Lob_clear
 inc r15d
 movups xmm0,[r12]
 movups [r12+48],xmm0
 movups xmm0,[r12+16]
 movups [r12+64],xmm0
 movups xmm0,[r12+32]
 movups [r12+80],xmm0
 add r12,48
 jmp .Lob_clear
.Lob_Q:
 test r15d,r15d
 jz .Lob_end               # the Q that closes the object
 dec r15d
 sub r12,48
 jmp .Lob_clear
.Lob_cm:
 cmp r13d,6
 jb .Lob_clear
 .irp o,0,1,2,3,4,5
 movsd xmm0,[rbp+_ops+8*\o]
 movsd [rbp+_m+8*\o],xmm0
 .endr
 mov rcx,r12
 lea rdx,[rbp+_m]
 mov r8,r12
 call matmul
 jmp .Lob_clear
.Lob_w:
 test r13d,r13d
 jz .Lob_clear
 movsd xmm0,[rbp+_ops]
 call .Lob_scalew          # half the width in user space
 mulsd xmm0,[rip+chalf]
 movsd [rbp+_lw],xmm0
 maxsd xmm0,[rbp+_pad]
 movsd [rbp+_pad],xmm0
 jmp .Lob_clear
.Lob_col:
 cmp r13d,3
 jb .Lob_clear
 cmp dword ptr [rbp+_col],-1
 jne .Lob_clear
 xor ecx,ecx
 .irp o,2,1,0
 movsd xmm0,[rbp+_ops+8*\o]
 mulsd xmm0,[rip+c_255]
 cvtsd2si eax,xmm0
 shl ecx,8
 or ecx,eax
 .endr
 and ecx,0xFFFFFF
 mov [rbp+_col],ecx
 jmp .Lob_clear
.Lob_ml:
 cmp r13d,2
 jb .Lob_clear
 cmp dword ptr [rbp+_kind],0
 jne 61f
 mov dword ptr [rbp+_kind],K_STROKE
61: movsd xmm0,[rbp+_ops]
 movsd xmm1,[rbp+_ops+8]
 mov rdx,r12
 call xform
 cmp dword ptr [rip+ob_mode],0
 je 63f
 cmp dword ptr [rbp+_op],'l' # hit test: the segment from the previous point
 jne 63f
 call .Lob_seg
63: movsd [rbp+_p],xmm0
 movsd [rbp+_p+8],xmm1
 call .Lob_grow
 jmp .Lob_clear
.Lob_re:
 cmp r13d,4
 jb .Lob_clear
 cmp dword ptr [rbp+_kind],0
 jne 64f
 mov dword ptr [rbp+_kind],K_HIGH
64: movsd xmm0,[rbp+_ops]
 movsd xmm1,[rbp+_ops+8]
 call .Lob_corner
 movsd xmm0,[rbp+_ops]
 addsd xmm0,[rbp+_ops+16]
 movsd xmm1,[rbp+_ops+8]
 call .Lob_corner
 movsd xmm0,[rbp+_ops]
 movsd xmm1,[rbp+_ops+8]
 addsd xmm1,[rbp+_ops+24]
 call .Lob_corner
 movsd xmm0,[rbp+_ops]
 addsd xmm0,[rbp+_ops+16]
 movsd xmm1,[rbp+_ops+8]
 addsd xmm1,[rbp+_ops+24]
 call .Lob_corner
 jmp .Lob_clear
.Lob_do:
 cmp dword ptr [rbp+_d],5  # /InkStN
 jbe .Lob_clear
 mov eax,[r14]
 cmp eax,0x536B6E49        # "InkS"
 jne .Lob_clear
 cmp byte ptr [r14+4],'t'
 jne .Lob_clear
 xor eax,eax
 mov ecx,5
65: cmp ecx,[rbp+_d]
 jae 66f
 movzx edx,byte ptr [r14+rcx]
 sub edx,'0'
 cmp edx,9
 ja 66f
 imul eax,eax,10
 add eax,edx
 inc ecx
 jmp 65b
66: mov [rbp+_img],eax
 mov dword ptr [rbp+_kind],K_STAMP
 .irp c,0,1,2,3
 xorpd xmm0,xmm0
 xorpd xmm1,xmm1
 .if \c&1
 movsd xmm0,[rip+c1]
 .endif
 .if \c&2
 movsd xmm1,[rip+c1]
 .endif
 call .Lob_corner
 .endr
 jmp .Lob_clear
.Lob_end:
 cmp dword ptr [rip+ob_mode],0
 jne 9f
 mov eax,[rbp+_kind]
 test eax,eax
 jz 9f
 mov ecx,[rip+ob_n]
 cmp ecx,OB_MAX
 jae 9f
 inc dword ptr [rip+ob_n]
 imul ecx,ecx,OB_SIZE
 lea rdi,[rip+ob_list]
 add rdi,rcx
 mov edx,[rbp+_num]
 mov [rdi+OB_NUM],edx
 mov [rdi+OB_KIND],eax
 mov eax,[rbp+_img]
 mov [rdi+OB_IMG],eax
 mov eax,[rbp+_col]
 mov [rdi+OB_COL],eax
 movsd xmm0,[rbp+_bb]      # strokes: half the line width around
 subsd xmm0,[rbp+_pad]
 movsd [rdi+OB_X0],xmm0
 movsd xmm0,[rbp+_bb+8]
 subsd xmm0,[rbp+_pad]
 movsd [rdi+OB_Y0],xmm0
 movsd xmm0,[rbp+_bb+16]
 addsd xmm0,[rbp+_pad]
 movsd [rdi+OB_X1],xmm0
 movsd xmm0,[rbp+_bb+24]
 addsd xmm0,[rbp+_pad]
 movsd [rdi+OB_Y1],xmm0
 mov rcx,rdi
 call ob_dip
9: LEAVE_
.Lob_corner:               # xmm0,xmm1 through the CTM, then into the box (hit: inside?)
 mov rdx,r12
 call xform
 cmp dword ptr [rip+ob_mode],0
 je .Lob_grow
 movsd [rbp+_p],xmm0       # hit test of filled shapes: the box of the corners so far
 movsd [rbp+_p+8],xmm1
 call .Lob_grow
 movsd xmm0,[rip+ob_hx]
 movsd xmm1,[rip+ob_hy]
 movsd xmm2,[rbp+_bb]
 subsd xmm2,[rip+ob_tol]
 ucomisd xmm0,xmm2
 jb 2f
 movsd xmm2,[rbp+_bb+16]
 addsd xmm2,[rip+ob_tol]
 ucomisd xmm0,xmm2
 ja 2f
 movsd xmm2,[rbp+_bb+8]
 subsd xmm2,[rip+ob_tol]
 ucomisd xmm1,xmm2
 jb 2f
 movsd xmm2,[rbp+_bb+24]
 addsd xmm2,[rip+ob_tol]
 ucomisd xmm1,xmm2
 ja 2f
 mov dword ptr [rip+ob_hitok],1
2: ret
.Lob_grow:                 # xmm0,xmm1 into the box
 movsd xmm2,[rbp+_bb]
 minsd xmm2,xmm0
 movsd [rbp+_bb],xmm2
 movsd xmm2,[rbp+_bb+16]
 maxsd xmm2,xmm0
 movsd [rbp+_bb+16],xmm2
 movsd xmm2,[rbp+_bb+8]
 minsd xmm2,xmm1
 movsd [rbp+_bb+8],xmm2
 movsd xmm2,[rbp+_bb+24]
 maxsd xmm2,xmm1
 movsd [rbp+_bb+24],xmm2
 ret
.Lob_scalew:               # xmm0 = width -> times sqrt|det CTM|
 movsd xmm1,[r12]
 mulsd xmm1,[r12+24]
 movsd xmm2,[r12+8]
 mulsd xmm2,[r12+16]
 subsd xmm1,xmm2
 andpd xmm1,[rip+c_abs]
 sqrtsd xmm1,xmm1
 mulsd xmm0,xmm1
 ret
.Lob_seg:                  # hit test: segment _p -> xmm0,xmm1 against ob_hx, ob_hy
 movapd xmm6,xmm0          # b
 movapd xmm7,xmm1
 movsd xmm2,[rbp+_p]       # a
 movsd xmm3,[rbp+_p+8]
 movapd xmm4,xmm6        # d = b - a
 subsd xmm4,xmm2
 movapd xmm5,xmm7
 subsd xmm5,xmm3
 movsd xmm8,[rip+ob_hx]    # p - a
 subsd xmm8,xmm2
 movsd xmm9,[rip+ob_hy]
 subsd xmm9,xmm3
 movapd xmm10,xmm4         # t = (p-a).d / d.d, clamped
 mulsd xmm10,xmm8
 movapd xmm11,xmm5
 mulsd xmm11,xmm9
 addsd xmm10,xmm11
 movapd xmm11,xmm4
 mulsd xmm11,xmm4
 movapd xmm12,xmm5
 mulsd xmm12,xmm5
 addsd xmm11,xmm12
 xorpd xmm12,xmm12
 ucomisd xmm11,xmm12
 jbe 3f
 divsd xmm10,xmm11
 maxsd xmm10,xmm12
 minsd xmm10,[rip+c1]
 jmp 4f
3: xorpd xmm10,xmm10
4: mulsd xmm4,xmm10        # closest point - p
 mulsd xmm5,xmm10
 subsd xmm4,xmm8
 subsd xmm5,xmm9
 mulsd xmm4,xmm4
 mulsd xmm5,xmm5
 addsd xmm4,xmm5
 sqrtsd xmm4,xmm4
 movsd xmm5,[rip+ob_tol]
 addsd xmm5,[rbp+_lw]
 ucomisd xmm4,xmm5
 ja 5f
 mov dword ptr [rip+ob_hitok],1
5: movapd xmm0,xmm6
 movapd xmm1,xmm7
 ret

# ob_dip: rcx = record: its user box -> view DIP box (an_page is its page)
PROC ob_dip,32
 mov rbx,rcx
 movsd xmm0,[rip+c_big]
 movsd [rbx+OB_PX0],xmm0
 movsd [rbx+OB_PY0],xmm0
 xorpd xmm1,xmm1
 subsd xmm1,xmm0
 movsd [rbx+OB_PX1],xmm1
 movsd [rbx+OB_PY1],xmm1
 .irp c,0,1,2,3
 .if \c&1
 movsd xmm0,[rbx+OB_X1]
 .else
 movsd xmm0,[rbx+OB_X0]
 .endif
 .if \c&2
 movsd xmm1,[rbx+OB_Y1]
 .else
 movsd xmm1,[rbx+OB_Y0]
 .endif
 call u2p
 movsd xmm2,[rbx+OB_PX0]
 minsd xmm2,xmm0
 movsd [rbx+OB_PX0],xmm2
 movsd xmm2,[rbx+OB_PX1]
 maxsd xmm2,xmm0
 movsd [rbx+OB_PX1],xmm2
 movsd xmm2,[rbx+OB_PY0]
 minsd xmm2,xmm1
 movsd [rbx+OB_PY0],xmm2
 movsd xmm2,[rbx+OB_PY1]
 maxsd xmm2,xmm1
 movsd [rbx+OB_PY1],xmm2
 .endr
 LEAVE_

# ob_scan_g (guarded): the objects of the analysed page into ob_list
PROC ob_scan_g
 mov dword ptr [rip+ob_n],0
 mov dword ptr [rip+ob_mask],0
 mov dword ptr [rip+ob_mode],0
 mov rax,[rip+pg_ptr]
 DGETR Contents
 test rax,rax
 jz 9f
 mov rsi,rax
 call skipws
 cmp al,'['
 jne 9f                    # one stream: nothing added by this program
 call lex
2: call skipws
 cmp al,']'
 je 9f
 mov r12,rsi               # an element: n g R
 call lex
 cmp eax,T_NUM
 jne 5f
 mov r13d,r8d
 mov rax,r12               # unfiltered streams only: the ones written here
 call resolve
 test rax,rax
 jz 5f
 mov rbx,rax
 DGET Filter
 test rax,rax
 jnz 5f
 inv decode,r12
 inv ob_parse,rax,r13
5: mov rsi,r12
 call skipval
 test eax,eax
 jz 9f
 jmp 2b
9: mov eax,1
 LEAVE_
# ob_hit_g (guarded): ecx = stream -> eax = 1 when its strokes pass near ob_hx, ob_hy
PROC ob_hit_g
 mov dword ptr [rip+ob_hitok],0
 mov dword ptr [rip+ob_mode],1
 mov eax,ecx
 shl rax,4
 add rax,[rip+objtab]
 mov rcx,[rax]
 test rcx,rcx
 jz 9f
 inv decode,rcx
 inv ob_parse,rax,0
9: mov dword ptr [rip+ob_mode],0
 mov eax,[rip+ob_hitok]
 LEAVE_
# ob_ensure: ecx = page -> eax = 1 when ob_list describes it (an_page is it)
PROC ob_ensure
 mov ebx,ecx
 call analyze
 test eax,eax
 jz 9f
 cmp ebx,[rip+ob_page]
 jne 2f
 mov eax,[rip+docgen]
 cmp eax,[rip+ob_gen]
 je 5f
2: mov dword ptr [rip+ob_hov],-1
 mov dword ptr [rip+ob_sel],-1
 lea rax,[rip+ob_scan_g]
 call guard
 mov [rip+ob_page],ebx
 mov eax,[rip+docgen]
 mov [rip+ob_gen],eax
 cmp ebx,[rip+ob_selpg]    # the selection again
 jne 5f
 cmp dword ptr [rip+ob_sellast],0
 je 3f
 mov dword ptr [rip+ob_sellast],0
 mov eax,[rip+ob_n]
 dec eax
 js 5f
 mov [rip+ob_sel],eax
 imul eax,eax,OB_SIZE
 lea rcx,[rip+ob_list]
 mov eax,[rcx+rax+OB_NUM]
 mov [rip+ob_selnum],eax
 jmp 5f
3: xor ecx,ecx
 lea rdx,[rip+ob_list]
4: cmp ecx,[rip+ob_n]
 jae 45f
 mov eax,[rdx+OB_NUM]
 cmp eax,[rip+ob_selnum]
 je 44f
 add rdx,OB_SIZE
 inc ecx
 jmp 4b
44: mov [rip+ob_sel],ecx
 jmp 5f
45: mov dword ptr [rip+ob_selpg],-1 # it is gone (undone)
5: mov eax,1
9: LEAVE_
ob_fresh:                  # the list of the selected page, up to date with the document
 mov ecx,[rip+ob_selpg]
 test ecx,ecx
 js 2f
 sub rsp,40
 call ob_ensure
 add rsp,40
2: ret
ob_rec:                    # eax = index -> rax = record
 imul eax,eax,OB_SIZE
 lea rcx,[rip+ob_list]
 add rax,rcx
 ret

# ob_hit: ecx, edx = client point -> eax = object index or -1 (ob_page is its page)
PROC ob_hit
 mov r12d,ecx
 mov r13d,edx
 inv pick_page,r12,r13
 test eax,eax
 js 8f
 mov r14d,eax
 inv ob_ensure,r14
 test eax,eax
 jz 8f
 mov ebx,r14d
 mov ecx,r12d
 mov edx,r13d
 call page_uv
 call pk_user
 movsd [rip+ob_hx],xmm0
 movsd [rip+ob_hy],xmm1
 SCALE eax,5               # tolerance: 5 pixels in user units
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+scale]
 mulsd xmm0,[rip+p2k]
 movsd [rip+ob_tol],xmm0
 mov esi,[rip+ob_n]        # the one on top first
2: dec esi
 js 8f
 mov eax,esi
 call ob_rec
 mov rdi,rax
 movsd xmm0,[rip+ob_hx]
 movsd xmm1,[rip+ob_hy]
 movsd xmm2,[rdi+OB_X0]
 subsd xmm2,[rip+ob_tol]
 ucomisd xmm0,xmm2
 jb 2b
 movsd xmm2,[rdi+OB_X1]
 addsd xmm2,[rip+ob_tol]
 ucomisd xmm0,xmm2
 ja 2b
 movsd xmm2,[rdi+OB_Y0]
 subsd xmm2,[rip+ob_tol]
 ucomisd xmm1,xmm2
 jb 2b
 movsd xmm2,[rdi+OB_Y1]
 addsd xmm2,[rip+ob_tol]
 ucomisd xmm1,xmm2
 ja 2b
 cmp dword ptr [rdi+OB_KIND],K_STROKE
 jne 7f
 lea rax,[rip+ob_hit_g]    # a stroke: near its line, not only inside its box
 mov ecx,[rdi+OB_NUM]
 call guard
 test eax,eax
 jz 2b
7: mov eax,esi
 LEAVE_
8: mov eax,-1
 LEAVE_
# ob_crect: ecx = index, rdx = RECT* -> the object in client pixels (page ob_page)
PROC ob_crect
 mov rsi,rdx
 mov eax,ecx
 call ob_rec
 mov rdi,rax
 mov ebx,[rip+ob_page]
 call page_px
 call page_xy
 .irp o,0,8,16,24
 movsd xmm0,[rdi+OB_PX0+\o]
 mulsd xmm0,[rip+scale]
 cvtsd2si eax,xmm0
 .if (\o/8)&1
 add eax,r9d
 .else
 add eax,r8d
 .endif
 mov [rsi+\o/2],eax
 .endr
 LEAVE_

# ---- the pointer in the select state ----------------------------------------------------
sel_ok:                    # ZF set when objects can be used now: select state, a document
 cmp dword ptr [rip+npages],0
 je 2f
 cmp dword ptr [rip+mode],M_HAND
 jne 2f
 cmp dword ptr [rip+mg_on],0
 jne 2f
 cmp dword ptr [rip+ov_on],0
2: ret
# sel_handle: ecx, edx = client point -> eax = corner 1..4 of the selection under it, or 0
PROC sel_handle,16
 LOC _rc,0
 mov r12d,ecx
 mov r13d,edx
 xor eax,eax
 mov ecx,[rip+ob_sel]
 test ecx,ecx
 js 9f
 mov eax,[rip+ob_page]
 cmp eax,[rip+ob_selpg]
 jne 8f
 mov eax,[rip+docgen]
 cmp eax,[rip+ob_gen]
 jne 8f
 inv ob_crect,rcx,_rc
 SCALE esi,6
 mov ebx,1
 .irp c,0,1,2,3            # top left, top right, bottom right, bottom left
 .if \c==0||\c==3
 mov eax,[rbp+_rc]
 .else
 mov eax,[rbp+_rc+8]
 .endif
 .if \c<2
 mov edx,[rbp+_rc+4]
 .else
 mov edx,[rbp+_rc+12]
 .endif
 sub eax,r12d
 mov ecx,eax
 neg ecx
 cmovns eax,ecx
 sub edx,r13d
 mov ecx,edx
 neg ecx
 cmovns edx,ecx
 cmp eax,esi
 jg 1\c\()f
 cmp edx,esi
 jg 1\c\()f
 mov eax,ebx
 LEAVE_
1\c\():
 inc ebx
 .endr
8: xor eax,eax
9: LEAVE_
# sel_down: ecx, edx = pointer pressed in the select state -> eax = 1 when it was used
PROC sel_down
 mov r12d,ecx
 mov r13d,edx
 cmp dword ptr [rip+pk_dbl],0 # a double click on text: the line opens for editing
 je 1f
 inv pick_page,r12,r13
 test eax,eax
 js 1f
 mov ecx,eax
 call analyze
 test eax,eax
 jz 1f
 call pk_user
 call hit
 test rax,rax
 jz 1f
 call pk_clear
 inv text_click,r12,r13
 mov eax,1
 LEAVE_
1: inv sel_handle,r12,r13  # a corner of the selection: resize
 test eax,eax
 jnz 3f
 inv ob_hit,r12,r13
 test eax,eax
 js 5f
 mov r14d,eax
 call mods_down            # Shift or Ctrl: it joins the chosen ones
 test eax,eax
 jz 6f
 mov eax,r14d
 call ms_toggle
 call redraw
 mov eax,1
 LEAVE_
6: mov eax,r14d
 cmp eax,[rip+ob_sel]      # already chosen: it can be moved
 jne 2f
 mov ecx,[rip+ob_page]
 cmp ecx,[rip+ob_selpg]
 jne 2f
 cmp dword ptr [rip+ms_n],0
 jne 2f
 xor eax,eax
 jmp 3f
2: mov [rip+ob_sel],eax    # chosen now, nothing changes yet
 mov ecx,[rip+ob_page]
 mov [rip+ob_selpg],ecx
 call ob_rec
 mov eax,[rax+OB_NUM]
 mov [rip+ob_selnum],eax
 call pk_clear
 call redraw
 mov eax,1
 LEAVE_
3: mov [rip+ob_part],eax
 mov dword ptr [rip+ob_moved],0
 mov [rip+ob_px],r12d
 mov [rip+ob_py],r13d
 inv ob_crect,"dword ptr [rip+ob_sel]",+ob_r0
 movups xmm0,[rip+ob_r0]
 movups [rip+ob_rc],xmm0
 mov dword ptr [rip+drag],D_OBJ
 inv SetCapture,[rip+hwnd]
 call redraw
 mov eax,1
 LEAVE_
5: call mods_down          # Shift or Ctrl: a line or picture joins the set
 test eax,eax
 jz 51f
 mov ecx,r12d
 mov edx,r13d
 call cs_click
 test eax,eax
 jnz 52f
 jmp 8f                    # (nothing there: a box adds to what is chosen)
52: LEAVE_
51: mov dword ptr [rip+ob_sel],-1 # nothing there: the selection goes
 mov dword ptr [rip+ob_selpg],-1
 call pk_clear
 call redraw
 inv pick_page,r12,r13     # text under it: the line is chosen
 test eax,eax
 js 8f
 mov ecx,eax
 call analyze
 test eax,eax
 jz 8f
 call pk_user
 call hit
 test rax,rax
 jz 8f
 call tl_pick
 mov eax,1
 LEAVE_
8: inv band_start,r12,r13  # an empty place: a box chooses what is inside it
 mov eax,1
 LEAVE_
# sel_move: ecx, edx = pointer while an object is held
PROC sel_move
 mov r12d,ecx
 mov r13d,edx
 mov eax,r12d
 sub eax,[rip+ob_px]
 mov r14d,eax
 mov eax,r13d
 sub eax,[rip+ob_py]
 mov r15d,eax
 cmp dword ptr [rip+ob_moved],0
 jne 2f
 SCALE esi,3
 mov eax,r14d
 mov ecx,eax
 neg ecx
 cmovns eax,ecx
 mov edx,r15d
 mov ecx,edx
 neg ecx
 cmovns edx,ecx
 cmp eax,edx
 cmovl eax,edx
 cmp eax,esi
 jl 9f
 mov dword ptr [rip+ob_moved],1
2: movups xmm0,[rip+ob_r0]
 movups [rip+ob_rc],xmm0
 lea rdi,[rip+ob_rc]
 mov eax,[rip+ob_part]
 test eax,eax
 jnz 3f
 add [rdi],r14d            # the whole object
 add [rdi+8],r14d
 add [rdi+4],r15d
 add [rdi+12],r15d
 jmp 8f
3: cmp eax,1               # the corner follows, the opposite one stays
 je 31f
 cmp eax,2
 je 32f
 cmp eax,3
 je 33f
 add [rdi],r14d            # 4: bottom left
 add [rdi+12],r15d
 jmp 4f
31: add [rdi],r14d
 add [rdi+4],r15d
 jmp 4f
32: add [rdi+8],r14d
 add [rdi+4],r15d
 jmp 4f
33: add [rdi+8],r14d
 add [rdi+12],r15d
4: SCALE esi,8             # not smaller than this, and stamps keep their shape
 mov eax,[rdi+8]
 sub eax,[rdi]
 cmp eax,esi
 jge 41f
 mov eax,esi
41: mov r14d,eax           # new width
 mov eax,[rdi+12]
 sub eax,[rdi+4]
 cmp eax,esi
 jge 42f
 mov eax,esi
42: mov r15d,eax           # new height
 mov eax,[rip+ob_sel]
 call ob_rec
 cmp dword ptr [rax+OB_KIND],K_STAMP
 jne 45f
 mov eax,[rip+ob_r0+8]     # aspect of the stamp: the larger change wins
 sub eax,[rip+ob_r0]
 mov ecx,[rip+ob_r0+12]
 sub ecx,[rip+ob_r0+4]
 cmp eax,1
 adc eax,0
 cmp ecx,1
 adc ecx,0
 cvtsi2sd xmm0,r14d
 cvtsi2sd xmm2,eax
 divsd xmm0,xmm2           # sx
 cvtsi2sd xmm1,r15d
 cvtsi2sd xmm3,ecx
 divsd xmm1,xmm3           # sy
 maxsd xmm0,xmm1
 mulsd xmm2,xmm0
 mulsd xmm3,xmm0
 cvtsd2si r14d,xmm2
 cvtsd2si r15d,xmm3
45: mov eax,[rip+ob_part]  # put the moving corner where the size says
 mov ecx,[rip+ob_r0]
 mov edx,[rip+ob_r0+4]
 mov r8d,[rip+ob_r0+8]
 mov r9d,[rip+ob_r0+12]
 cmp eax,1
 je 46f
 cmp eax,2
 je 47f
 cmp eax,3
 je 48f
 lea eax,[r8-0]            # 4: right and top stay
 sub eax,r14d
 mov [rdi],eax
 mov [rdi+8],r8d
 mov [rdi+4],edx
 lea eax,[rdx+r15]
 mov [rdi+12],eax
 jmp 8f
46: mov eax,r8d            # 1: right and bottom stay
 sub eax,r14d
 mov [rdi],eax
 mov [rdi+8],r8d
 mov eax,r9d
 sub eax,r15d
 mov [rdi+4],eax
 mov [rdi+12],r9d
 jmp 8f
47: mov [rdi],ecx          # 2: left and bottom stay
 lea eax,[rcx+r14]
 mov [rdi+8],eax
 mov eax,r9d
 sub eax,r15d
 mov [rdi+4],eax
 mov [rdi+12],r9d
 jmp 8f
48: mov [rdi],ecx          # 3: left and top stay
 lea eax,[rcx+r14]
 mov [rdi+8],eax
 mov [rdi+4],edx
 lea eax,[rdx+r15]
 mov [rdi+12],eax
8: call redraw
9: LEAVE_
# sel_up: the held object is let go: move or resize it
PROC sel_up,64
 LOC _u,0
 cmp dword ptr [rip+ob_moved],0
 je 8f
 mov ebx,[rip+ob_selpg]
 test ebx,ebx
 js 8f
 mov ecx,ebx
 call need_page
 test eax,eax
 jz 8f
 mov ecx,[rip+ob_rc]       # the new box: client -> user space, two corners
 mov edx,[rip+ob_rc+4]
 call page_uv
 call pk_user
 movsd [rbp+_u],xmm0
 movsd [rbp+_u+8],xmm1
 mov ecx,[rip+ob_rc+8]
 mov edx,[rip+ob_rc+12]
 call page_uv
 call pk_user
 movsd [rbp+_u+16],xmm0
 movsd [rbp+_u+24],xmm1
 lea rcx,[rbp+_u]
 call normbox
 mov eax,[rip+ob_sel]
 call ob_rec
 mov rdi,rax
 # x' = sx x + tx maps the old box onto the new one, per axis
 .irp a,0,8
 movsd xmm0,[rbp+_u+16+\a]
 subsd xmm0,[rbp+_u+\a]
 movsd xmm1,[rdi+OB_X1+\a]
 subsd xmm1,[rdi+OB_X0+\a]
 xorpd xmm2,xmm2
 ucomisd xmm1,xmm2
 jne 1\a\()f
 movsd xmm1,[rip+c1]
 movapd xmm0,xmm1
1\a\(): divsd xmm0,xmm1
 movsd xmm1,[rdi+OB_X0+\a]
 mulsd xmm1,xmm0
 movsd xmm2,[rbp+_u+\a]
 subsd xmm2,xmm1
 .if \a==0
 movsd [rip+ob_e_m],xmm0
 movsd [rip+ob_e_m+32],xmm2
 .else
 movsd [rip+ob_e_m+24],xmm0
 movsd [rip+ob_e_m+40],xmm2
 .endif
 .endr
 cmp dword ptr [rip+ob_part],0 # moved only: the same size exactly
 jne 3f
 movsd xmm0,[rip+c1]
 movsd [rip+ob_e_m],xmm0
 movsd [rip+ob_e_m+24],xmm0
 movsd xmm0,[rbp+_u]       # the corner nearer the pointer decides nothing: the left edge
 subsd xmm0,[rdi+OB_X0]
 movsd [rip+ob_e_m+32],xmm0
 movsd xmm0,[rbp+_u+8]
 subsd xmm0,[rdi+OB_Y0]
 movsd [rip+ob_e_m+40],xmm0
3: xorpd xmm0,xmm0
 movsd [rip+ob_e_m+8],xmm0
 movsd [rip+ob_e_m+16],xmm0
 mov eax,[rdi+OB_NUM]
 mov [rip+ob_e_num],eax
 mov dword ptr [rip+ob_e_mode],1
 lea rax,[rip+ob_edit_g]
 call do_edit
 call ob_fresh
8: call redraw
 LEAVE_
# sel_hover: ecx, edx = pointer in the select state -> eax = 1 when over an object
PROC sel_hover
 mov r12d,ecx
 mov r13d,edx
 mov ebx,-1
 cmp r13d,[rip+barh]
 jl 2f
 inv ob_hit,r12,r13
 mov ebx,eax
2: cmp ebx,[rip+ob_hov]
 je 3f
 mov [rip+ob_hov],ebx
 call redraw
3: xor eax,eax
 test ebx,ebx
 sets al
 xor eax,1
 LEAVE_
# sel_cursor: -> eax = cursor for the select state at curx, cury, or 0 for the usual one
PROC sel_cursor
 xor eax,eax
 call sel_ok
 jne 9f
 cmp dword ptr [rip+space_on],0
 je 2f
 xor eax,eax               # Space: the hand
 LEAVE_
2: inv sel_handle,"dword ptr [rip+curx]","dword ptr [rip+cury]"
 test eax,eax
 jz 3f
 test eax,1                # corners 1, 3: \  2, 4: /
 mov eax,32642
 jnz 9f
 mov eax,32643
 LEAVE_
3: xor eax,eax
 cmp dword ptr [rip+ob_hov],0
 js 4f
 mov eax,[rip+ob_hov]      # over the chosen object: it can be moved
 cmp eax,[rip+ob_sel]
 jne 4f
 mov eax,[rip+ob_page]
 cmp eax,[rip+ob_selpg]
 jne 4f
 mov eax,32646
 LEAVE_
4: xor eax,eax
9: LEAVE_

# ---- drawing ---------------------------------------------------------------------------
# paint_sel: rcx = dc. The object under the pointer, the selection with its corners,
#  the box where a held object goes
PROC paint_sel,80
 LOC _rc,0
 LOC _pen,16
 LOC _old,24
 LOC _sq,32
 mov r12,rcx
 call sel_ok
 jne 9f
 mov eax,[rip+ob_page]
 test eax,eax
 js 9f
 mov eax,[rip+docgen]
 cmp eax,[rip+ob_gen]
 jne 9f
 inv GetStockObject,5      # NULL_BRUSH
 inv SelectObject,r12,rax
 mov ecx,[rip+ob_hov]      # pointed at
 test ecx,ecx
 js 3f
 cmp ecx,[rip+ob_sel]
 je 3f
 inv ob_crect,rcx,_rc
 mov r8d,0xE8A05A
 xor r9d,r9d
 call .Lps_box
3: mov ecx,[rip+ob_sel]    # selected
 test ecx,ecx
 js 9f
 mov eax,[rip+ob_page]
 cmp eax,[rip+ob_selpg]
 jne 9f
 inv ob_crect,rcx,_rc
 mov r8d,0xD07828
 xor r9d,r9d
 call .Lps_box
 cmp dword ptr [rip+drag],D_OBJ # being moved: where it goes
 jne 4f
 cmp dword ptr [rip+ob_moved],0
 je 4f
 movups xmm0,[rip+ob_rc]
 movups [rbp+_rc],xmm0
 mov r8d,0xD07828
 mov r9d,2                 # PS_DOT
 call .Lps_box
 jmp 9f
4: SCALE r13d,4            # its corners
 .irp c,0,1,2,3
 .if \c==0||\c==3
 mov eax,[rbp+_rc]
 .else
 mov eax,[rbp+_rc+8]
 .endif
 .if \c<2
 mov edx,[rbp+_rc+4]
 .else
 mov edx,[rbp+_rc+12]
 .endif
 mov ecx,eax
 sub ecx,r13d
 mov [rbp+_sq],ecx
 add eax,r13d
 inc eax
 mov [rbp+_sq+8],eax
 mov ecx,edx
 sub ecx,r13d
 mov [rbp+_sq+4],ecx
 add edx,r13d
 inc edx
 mov [rbp+_sq+12],edx
 inv fill,r12,_sq,0xD07828
 inc dword ptr [rbp+_sq]
 inc dword ptr [rbp+_sq+4]
 dec dword ptr [rbp+_sq+8]
 dec dword ptr [rbp+_sq+12]
 inv fill,r12,_sq,0xFFFFFF
 .endr
9: LEAVE_
.Lps_box:                  # _rc, r8d = colour, r9d = pen style
 push rbx
 sub rsp,48
 mov ebx,r8d
 SCALE edx,1
 cmp r9d,0
 je 2f
 mov edx,1
2: inv CreatePen,r9,rdx,rbx
 mov [rbp+_pen],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 mov edx,[rbp+_rc]
 sub edx,2
 mov r8d,[rbp+_rc+4]
 sub r8d,2
 mov r9d,[rbp+_rc+8]
 add r9d,2
 mov eax,[rbp+_rc+12]
 add eax,2
 inv Rectangle,r12,rdx,r8,r9,rax
 inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_pen]
 add rsp,48
 pop rbx
 ret

# ---- changing an object ----------------------------------------------------------------
# ob_edit_g (guarded, from do_edit): a new revision of stream ob_e_num as ob_e_mode says
PROC ob_edit_g
 cmp dword ptr [rip+ob_e_in],0 # inside a larger edit: its own begin and end
 jne 1f
 call tx_begin
1:
 mov eax,[rip+ob_e_num]
 shl rax,4
 add rax,[rip+objtab]
 mov rcx,[rax]
 test rcx,rcx
 jnz 2f
 THROW E_STRUCT
2: inv decode,rcx
 mov r12,rax               # data
 lea r13,[rax+rdx]         # its end
 mov rsi,r12               # behind "Q .. Q q"
3: call lex
 cmp eax,T_KEY
 jne 4f
 cmp byte ptr [rdx],'Q'
 je 3b
 cmp byte ptr [rdx],'q'
 je 5f
4: THROW E_STRUCT
5: mov r14,rsi
 mov eax,[rip+ob_e_num]
 call tx_obj
 call st_begin
 call st_data
 mov rdx,r12
 mov rcx,r14
 sub rcx,r12
 call wmem
 WS "\n"
 mov eax,[rip+ob_e_mode]
 cmp eax,1
 jne 6f
 xor ebx,ebx               # moved or resized: one matrix in front
51: lea rax,[rip+ob_e_m]
 movsd xmm0,[rax+rbx*8]
 call wnum
 inc ebx
 cmp ebx,6
 jb 51b
 WS "cm\n"
 mov rdx,r14
 mov rcx,r13
 sub rcx,r14
 call wmem
 jmp 8f
6: cmp eax,3
 je 7f
 WS "Q\n"                  # deleted (2), or replaced by another picture (4)
 jmp 8f
7: mov rsi,r14             # colour: the three numbers before RG / rg
 mov rbx,r14               # written up to here
 xor r15d,r15d             # numbers in a row
 lea rdi,[rip+ob_txt]      # where the last three started
 xor r12d,r12d             # how many numbers in a row
71: call lex
 test eax,eax
 jz 79f
 cmp rdx,r13
 jae 79f
 cmp eax,T_NUM
 jne 72f
 cmp r15d,3                # keep the last three
 jb 711f
 mov rax,[rdi+8]
 mov [rdi],rax
 mov rax,[rdi+16]
 mov [rdi+8],rax
 mov r15d,2
711: mov [rdi+r15*8],rdx
 inc r15d
 inc r12d
 jmp 71b
72: cmp eax,T_KEY
 jne 78f
 cmp rcx,2
 jne 78f
 movzx eax,word ptr [rdx]
 cmp eax,0x4752
 je 73f
 cmp eax,0x6772
 jne 78f
73: cmp r12d,3
 jb 78f
 push rdx
 push rcx
 mov rdx,rbx
 mov rcx,[rdi]
 sub rcx,rbx
 call wmem
 mov ecx,[rip+ob_e_col]
 call wcolor
 pop rcx
 pop rdx
 mov rbx,rsi
 call wmem
78: xor r15d,r15d
 xor r12d,r12d
 jmp 71b
79: mov rdx,rbx
 mov rcx,r13
 sub rcx,rbx
 call wmem
8: call st_end
 cmp dword ptr [rip+ob_e_mode],4
 jne 9f
 inv ed_stamp_b,+ob_e_box
9: cmp dword ptr [rip+ob_e_in],0
 jne 91f
 call tx_end
91: LEAVE_
# ob_change: eax = edit mode (2 delete, 3 colour ob_e_col): on the selection
PROC ob_change
 mov ebx,eax
 call ob_fresh
 mov eax,[rip+ob_sel]
 test eax,eax
 js 9f
 mov ecx,[rip+ob_page]
 cmp ecx,[rip+ob_selpg]
 jne 9f
 call ob_rec
 mov eax,[rax+OB_NUM]
 mov [rip+ob_e_num],eax
 mov [rip+ob_e_mode],ebx
 lea rax,[rip+ob_edit_g]
 call do_edit
 cmp ebx,2
 jne 8f
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_selpg],-1
8: call ob_fresh
 call redraw
9: LEAVE_
# ob_stampinfo: eax = index of a stamp -> eax = library id (0 none), edx = colour (-1)
PROC ob_stampinfo
 call ob_rec
 mov eax,[rax+OB_IMG]
 xor ebx,ebx
 mov esi,-1
 cmp eax,MAXOBJ
 jae 9f
 shl rax,4
 add rax,[rip+objtab]
 mov rax,[rax]
 test rax,rax
 jz 9f
 mov rdi,rax
 STR rdx,"InkId"
 call dget
 call getnum
 test eax,eax
 jz 2f
 mov ebx,r8d
2: mov rax,rdi
 STR rdx,"InkTone"
 call dget
 call getnum
 test eax,eax
 jz 9f
 mov esi,r8d
9: mov eax,ebx
 mov edx,esi
 LEAVE_
# ob_tone: ecx = colour 0 as it is, 1 grey, 2 red: the selected stamp again from its
#  original picture in the list of saved stamps
PROC ob_tone,16
 LOC _old,0
 mov r12d,ecx
 call ob_fresh
 mov eax,[rip+ob_sel]
 test eax,eax
 js 9f
 mov r13d,eax
 call ob_stampinfo
 test eax,eax
 jz 7f
 xor ecx,ecx               # where it is in the list
 lea rdx,[rip+sl_rec]
2: cmp ecx,[rip+sl_n]
 jae 7f
 cmp [rdx],eax
 je 3f
 add rdx,16
 inc ecx
 jmp 2b
3: mov r14d,ecx
 call st_restore
 mov eax,[rip+sl_cur]
 mov [rbp+_old],eax
 inv sl_pick,r14
 test eax,eax
 jz 7f
 mov [rip+st_tone],r12d
 call st_process
 call st_zdata
 test eax,eax
 jz 6f
 mov ecx,[rip+ob_selpg]
 call need_page
 test eax,eax
 jz 6f
 mov eax,r13d
 call ob_rec
 mov rdi,rax
 mov ecx,[rdi+OB_NUM]
 mov [rip+ob_e_num],ecx
 mov dword ptr [rip+ob_e_mode],4
 movsd xmm0,[rdi+OB_PX0]   # the same place: left, top, width, height in DIP
 movsd [rip+ob_e_box],xmm0
 movsd xmm1,[rdi+OB_PY0]
 movsd [rip+ob_e_box+8],xmm1
 movsd xmm2,[rdi+OB_PX1]
 subsd xmm2,xmm0
 movsd [rip+ob_e_box+16],xmm2
 movsd xmm3,[rdi+OB_PY1]
 subsd xmm3,xmm1
 movsd [rip+ob_e_box+24],xmm3
 lea rax,[rip+ob_edit_g]
 call do_edit
 test eax,eax
 jz 6f
 mov dword ptr [rip+ob_sellast],1 # the new one is the selection
6: call ob_fresh
 mov eax,[rbp+_old]        # the stamp of the tool as it was
 test eax,eax
 js 65f
 cmp eax,[rip+sl_n]
 jae 65f
 inv sl_pick,rax
65: call redraw
 LEAVE_
7: STR rcx,"이 도장의 원본 그림이 저장한 도장 목록에 없어 색을 바꿀 수 없습니다.\n(이 버전 이전에 찍었거나 목록에서 지운 도장입니다.)"
 call message
9: LEAVE_
# ob_nudge: ecx, edx = pixels: the selection moves by that much. eax = 1 when there is one
PROC ob_nudge
 mov r12d,ecx
 mov r13d,edx
 xor eax,eax
 call sel_ok
 jne 9f
 call ob_fresh
 mov ecx,[rip+ob_sel]
 test ecx,ecx
 js 9f
 mov eax,[rip+ob_page]
 cmp eax,[rip+ob_selpg]
 jne 8f
 inv ob_crect,rcx,+ob_rc
 add [rip+ob_rc],r12d
 add [rip+ob_rc+8],r12d
 add [rip+ob_rc+4],r13d
 add [rip+ob_rc+12],r13d
 mov dword ptr [rip+ob_moved],1
 call sel_up
 mov eax,1
 LEAVE_
8: xor eax,eax
9: LEAVE_

# ---- pages --------------------------------------------------------------------------------
# ed_rotpage (guarded): ecx = page, edx = degrees to add (90 or 270)
PROC ed_rotpage
 mov r12d,ecx
 mov r13d,edx
 call tree_begin
 mov eax,r12d
 call leaf_ptr
 mov rbx,rax
 mov eax,[rbx+L_NUM]
 test eax,eax
 jnz 2f
 THROW E_STRUCT
2: mov rax,[rbx+L_ATTR+24] # /Rotate, maybe inherited
 call getnum
 mov rax,r8
 add rax,r13
 cqo
 mov ecx,360
 idiv rcx
 test rdx,rdx
 jns 3f
 add rdx,360
3: mov r14,rdx
 mov eax,[rbx+L_NUM]
 call tx_obj
 WS "<< "
 inv dict_copy,[rbx+L_PTR],+sk_rotate
 WS "/Rotate "
 mov rax,r14
 call wint
 WS "\n>>\nendobj\n"
 call tx_end
 LEAVE_
# ed_delpage (guarded): ecx = page leaves the document
PROC ed_delpage
 mov r12d,ecx
 call tree_begin
 lea rdi,[rip+ordlist]
 xor ebx,ebx
 xor eax,eax
2: cmp ebx,[rip+leafn]
 jae 3f
 cmp ebx,r12d
 je 25f
 mov [rdi+rax*4],ebx
 inc eax
25: inc ebx
 jmp 2b
3: mov [rip+ordn],eax
 call write_tree
 LEAVE_
PROC page_rotate           # ecx = page, edx = 90 or 270
 mov dword ptr [rip+ed_struct],2
 lea rax,[rip+ed_rotpage]
 call do_edit
 call redraw
 LEAVE_
PROC page_delete           # ecx = page
 mov ebx,ecx
 cmp dword ptr [rip+npages],1
 ja 2f
 STR rcx,"마지막 남은 쪽은 지울 수 없습니다."
 call message
 LEAVE_
2: mov dword ptr [rip+ed_struct],2
 lea rax,[rip+ed_delpage]
 mov ecx,ebx
 call do_edit
 call redraw
 LEAVE_

# ---- the menu of the right button ------------------------------------------------------------
.set CM_TONE,0x9001        # + 0..2
.set CM_DEL,0x9010
.set CM_COL,0x9020         # + 0..3
.set CM_COLX,0x9028
.set CM_EDIT,0x9030
.set CM_ADDTX,0x9040
.set CM_ADDST,0x9041
.set CM_ROTL,0x9050
.set CM_ROTR,0x9051
.set CM_PDEL,0x9052
.macro MITEM id,s,flags=0  # rbx = menu
 STR rcx,"\s"
 call u8w
 inv AppendMenuW,rbx,\flags,\id,rax
.endm
.macro MSEP
 inv AppendMenuW,rbx,0x800,0,0
.endm
# ctx_menu: ecx, edx = client point where the right button was let go
PROC ctx_menu,96
 LOC _pt,0
 LOC _pg,8
 LOC _ob,12
 LOC _kind,16
 LOC _tone,20
 LOC _txt,24
 mov r12d,ecx
 mov r13d,edx
 mov [rbp+_pt],ecx
 mov [rbp+_pt+4],edx
 cmp dword ptr [rip+mg_on],0
 jne 9f
 cmp dword ptr [rip+npages],0
 jne 11f
 inv CreatePopupMenu       # nothing open: the panes and windows
 test rax,rax
 jz 9f
 mov rbx,rax
 MITEM 1,"열기(&O)...\tCtrl+O"
 cmp dword ptr [rip+rc_n],0
 je 12f
 MITEM 76,"최근 파일 목록 비우기(&R)"
12: MSEP
 call pn_menu
 jmp 6f
11: inv edit_end,1
 mov dword ptr [rbp+_ob],-1
 mov dword ptr [rbp+_txt],0
 inv pick_page,r12,r13
 mov [rbp+_pg],eax
 test eax,eax
 js 9f
 cmp dword ptr [rip+ov_on],0
 jne 9f
 inv ob_hit,r12,r13        # an object: it becomes the selection
 mov [rbp+_ob],eax
 test eax,eax
 js 2f
 mov [rip+ob_sel],eax
 mov ecx,[rip+ob_page]
 mov [rip+ob_selpg],ecx
 mov esi,eax
 call ob_rec
 mov ecx,[rax+OB_NUM]
 mov [rip+ob_selnum],ecx
 mov ecx,[rax+OB_KIND]
 mov [rbp+_kind],ecx
 call redraw
 jmp 3f
2: mov ecx,[rbp+_pg]       # text?
 call analyze
 test eax,eax
 jz 3f
 inv pick_page,r12,r13
 call pk_user
 call hit
 test rax,rax
 jz 3f
 mov byte ptr [rbp+_txt],1
 mov rsi,rax
 call cs_valid             # what is chosen stays, else the line under the pointer is
 test eax,eax
 jnz 3f
 mov rax,rsi
 call tl_pick
3: inv CreatePopupMenu
 test rax,rax
 jz 9f
 mov rbx,rax
 cmp dword ptr [rbp+_ob],0
 js 5f
 cmp dword ptr [rbp+_kind],K_MASK
 jne 3f
 MITEM CM_DEL,"가림 상자 지우기\tDel"
 jmp 45f
3: cmp dword ptr [rbp+_kind],K_STAMP
 jne 4f
 mov eax,[rbp+_ob]
 call ob_stampinfo
 mov [rbp+_tone],edx
 .irp t,0,1,2
 xor r14d,r14d
 cmp dword ptr [rbp+_tone],\t
 jne 1\t\()f
 mov r14d,8                # MF_CHECKED
1\t\():
 .if \t==0
 STR rcx,"원래 색으로"
 .elseif \t==1
 STR rcx,"흑백으로"
 .else
 STR rcx,"붉은색(인주)으로"
 .endif
 call u8w
 inv AppendMenuW,rbx,r14,CM_TONE+\t,rax
 .endr
 MSEP
 MITEM CM_DEL,"도장 지우기\tDel"
 jmp 45f
4: lea rsi,[rip+colors]    # strokes and highlights: the colours of their tool
 cmp dword ptr [rbp+_kind],K_HIGH
 jne 41f
 lea rsi,[rip+hcolors]
41: xor r14d,r14d
42: STR rcx,"색: ■ #%06X"
 call u8w
 mov rdi,rax
 mov eax,[rsi+r14*4]       # COLORREF -> RRGGBB
 bswap eax
 shr eax,8
 inv wsprintfW,+ob_txt,rdi,rax
 lea r15d,[r14+CM_COL]
 inv AppendMenuW,rbx,0,r15,+ob_txt
 inc r14d
 cmp r14d,4
 jb 42b
 MITEM CM_COLX,"다른 색(&M)..."
 MSEP
 cmp dword ptr [rbp+_kind],K_HIGH
 je 43f
 MITEM CM_DEL,"펜 자국 지우기\tDel"
 jmp 45f
43: MITEM CM_DEL,"형광펜 지우기\tDel"
45: MSEP
 MITEM 84,"잘라내기(&X)\tCtrl+X"
 MITEM 78,"복사(&C)\tCtrl+C"
 MITEM 85,"복제(&U)\tCtrl+D"
 MSEP
 mov eax,[rbp+_ob]         # its size, in millimetres
 call ob_rec
 movsd xmm0,[rax+OB_PX1]
 subsd xmm0,[rax+OB_PX0]
 mulsd xmm0,[rip+c_mm]
 cvtsd2si r8d,xmm0
 movsd xmm0,[rax+OB_PY1]
 subsd xmm0,[rax+OB_PY0]
 mulsd xmm0,[rip+c_mm]
 cvtsd2si r9d,xmm0
 mov esi,r8d
 mov edi,r9d
 STR rcx,"크기: %u × %u mm  ·  끌면 옮기고, 모서리를 끌면 크기가 바뀝니다"
 call u8w
 inv wsprintfW,+ob_txt,rax,rsi,rdi
 inv AppendMenuW,rbx,1,0,+ob_txt # MF_GRAYED: information
 jmp 6f
5: cmp dword ptr [rbp+_txt],0
 je 55f
 MITEM CM_EDIT,"이 줄 고치기(&E)"
 MSEP
 MITEM 78,"텍스트 복사\tCtrl+C"
55: MITEM 79,"붙여넣기(&V)\tCtrl+V"
 inv rt_menu,rbx,"dword ptr [rbp+_txt]"
 MITEM CM_ADDTX,"여기에 글 쓰기(&T)"
 MITEM CM_ADDST,"여기에 도장 찍기(&S)"
 MSEP
 MITEM CM_ROTL,"이 쪽 왼쪽으로 돌리기(&L)\tCtrl+Shift+R"
 MITEM CM_ROTR,"이 쪽 오른쪽으로 돌리기(&R)\tCtrl+R"
 MITEM CM_PDEL,"이 쪽 지우기(&D)\tCtrl+Del"
 MSEP
 MITEM 31,"확대\tCtrl++"
 MITEM 30,"축소\tCtrl+-"
 MITEM 32,"창에 맞춤\tCtrl+0"
 MITEM 33,"너비 맞춤\t2"
 inv CreatePopupMenu
 mov rsi,rax
 inv pv_menu_fill,rsi
 STR rcx,"쪽 보기(&O)"
 call u8w
 inv AppendMenuW,rbx,0x10,rsi,rax
 MITEM 126,"지금 쪽부터 프레젠테이션(&W)\tShift+F5"
 MITEM 35,"전체보기\tG"
 MITEM 73,"찾기(&F)...\tCtrl+F"
 MITEM 89,"쪽 번호로 이동(&G)...\tCtrl+G"
 MITEM 110,"인쇄(&N)...\tCtrl+P"
 MITEM 111,"다른 형식으로 변환(&X)...\tCtrl+E"
 MITEM 82,"이 쪽을 그림으로 복사(&C)\tCtrl+Shift+A"
 MITEM 93,"단축키 보기(&H)\tF1"
 xor esi,esi               # checked while it shows
 cmp dword ptr [rip+viewx],0
 setne sil
 shl esi,3                 # MF_CHECKED
 MITEM 60,"페이지 목록 패널(&P)\tF4",rsi
 MSEP
 call pn_menu
 MSEP
 mov eax,[rbp+_pg]         # which page, how large
 mov rcx,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rcx+rax*4]
 mulsd xmm0,[rip+c_mm]
 cvtsd2si r8d,xmm0
 mov rcx,[rip+pgh]
 cvtss2sd xmm0,dword ptr [rcx+rax*4]
 mulsd xmm0,[rip+c_mm]
 cvtsd2si r9d,xmm0
 mov esi,r8d
 mov edi,r9d
 lea r14d,[rax+1]
 STR rcx,"%u / %u쪽  ·  %u × %u mm"
 call u8w
 inv wsprintfW,+ob_txt,rax,r14,"dword ptr [rip+npages]",rsi,rdi
 inv AppendMenuW,rbx,1,0,+ob_txt
6: inv ClientToScreen,[rip+hwnd],_pt
 inv TrackPopupMenu,rbx,0x102,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]",0,[rip+hwnd],0
 mov esi,eax
 inv DestroyMenu,rbx
 test esi,esi
 jz 9f
 mov eax,[rbp+_pt]         # (a paste goes where the menu was asked for)
 mov [rip+curx],eax
 mov eax,[rbp+_pt+4]
 mov [rip+cury],eax
 cmp esi,0x9000
 jae 7f
 inv command,rsi
 jmp 9f
7: lea eax,[rsi-CM_TONE]
 cmp eax,2
 ja 71f
 inv ob_tone,rax
 jmp 9f
71: cmp esi,CM_DEL
 jne 72f
 mov eax,2
 call ob_change
 jmp 9f
72: lea eax,[rsi-CM_COL]
 cmp eax,3
 ja 73f
 lea rcx,[rip+colors]
 cmp dword ptr [rbp+_kind],K_HIGH
 jne 721f
 lea rcx,[rip+hcolors]
721: mov eax,[rcx+rax*4]
 mov [rip+ob_e_col],eax
 mov eax,3
 call ob_change
 jmp 9f
73: cmp esi,CM_COLX
 jne 74f
 call ob_pickcolor
 test eax,eax
 jz 9f
 mov eax,3
 call ob_change
 jmp 9f
74: cmp esi,CM_EDIT
 jne 75f
 inv text_click,r12,r13
 jmp 9f
75: cmp esi,CM_ADDTX
 jne 76f
 mov dword ptr [rip+mode],M_TEXT
 inv text_click,r12,r13
 jmp 9f
76: cmp esi,CM_ADDST
 jne 77f
 call st_restore
 cmp dword ptr [rip+st_ok],0
 jne 761f
 call stamp_dialog         # no stamp yet: choose one first
 cmp dword ptr [rip+st_ok],0
 je 9f
761: mov ebx,[rip+mode]
 mov dword ptr [rip+mode],M_STAMP
 inv stamp_down,r12,r13
 test eax,eax
 jz 762f
 inv stamp_up,r12,r13
762: mov [rip+mode],ebx
 call redraw
 jmp 9f
77: mov ecx,[rbp+_pg]
 cmp esi,CM_PDEL
 jne 78f
 call page_delete
 jmp 9f
78: mov edx,270
 cmp esi,CM_ROTL
 je 79f
 mov edx,90
79: call page_rotate
9: LEAVE_
# ob_pickcolor: -> eax = 1 and ob_e_col when a colour was chosen in the system dialog
PROC ob_pickcolor,112
 LOC _cc,0
 lea rdi,[rbp+_cc]
 xor eax,eax
 mov ecx,9
 rep stosq
 mov dword ptr [rbp+_cc],72
 mov rax,[rip+hwnd]
 mov [rbp+_cc+8],rax
 mov eax,[rip+ob_sel]
 call ob_rec
 mov eax,[rax+OB_COL]
 mov [rbp+_cc+24],eax
 lea rax,[rip+cl_custom]
 mov [rbp+_cc+32],rax
 mov dword ptr [rbp+_cc+40],3 # CC_RGBINIT | CC_FULLOPEN
 inv ChooseColorW,_cc
 test eax,eax
 jz 9f
 mov eax,[rbp+_cc+24]
 mov [rip+ob_e_col],eax
 mov eax,1
9: LEAVE_
