# ============================================================================
#  capture.s - pictures of a page and of the screen
#  - the capture tool (C): a drag takes what of it lies on the pages in view (it may begin, end and
#    go outside them), a click takes the picture under it. The pages are drawn again for it at 300
#    dots an inch, so the zoom does not matter
#  - the whole page (Ctrl+Shift+A), an area of the screen (Ctrl+Shift+C): this window steps
#    aside, the screen stands still, a drag chooses
#  - what was taken goes to the clipboard, and to a PNG file too when that is switched on
#  - Ctrl+V puts a picture from the clipboard on the page, as an object like a stamp
#  Also here: the notice at the bottom of the window, "go to page", the list of shortcuts.
# ============================================================================
.set SHOT_MAX,20000000     # pixels of a page drawn for a capture

.section .rdata,"dr"
 .p2align 3
c_sh96: .double 96
c_shmax: .double 20000000
c_shmin: .double 0.8
c_shhalf: .double 0.5
 .p2align 2
dlg_goto:
 .long 0x80C808C0,0
 .short 4,0,0,170,56
 .short 0,0,0
 .short 9
 .short 'M','a','l','g','u','n',' ','G','o','t','h','i','c',0
 ITEM 201,0x82,0,10,11,78,10
 ITEM 202,0x81,0x812080,90,9,70,14     # a number
 ITEM 1,0x80,0x10001,54,34,50,15
 ITEM 2,0x80,0x10000,110,34,50,15
# the list of shortcuts: "keys\0what\0"; a heading has no keys
hk_list:
 .asciz ""
 .asciz "파일"
 .asciz "Ctrl+O"
 .asciz "열기"
 .asciz "Ctrl+S"
 .asciz "저장"
 .asciz "Ctrl+Shift+S"
 .asciz "다른 이름으로 저장"
 .asciz "Ctrl+M"
 .asciz "병합"
 .asciz "Ctrl+P"
 .asciz "인쇄"
 .asciz "Ctrl+E"
 .asciz "다른 형식으로 변환"
 .asciz "Ctrl+W"
 .asciz "탭 닫기"
 .asciz "Ctrl+Tab"
 .asciz "다음 탭 (Shift: 이전 탭)"
 .asciz "Ctrl+Shift+N"
 .asciz "탭을 새 창으로"
 .asciz "Ctrl+Shift+M"
 .asciz "다른 창들을 합치기"
 .asciz "Ctrl+\\"
 .asciz "화면 분할 (Shift: 아래로)"
 .asciz ""
 .asciz "보기"
 .asciz "Ctrl +  /  Ctrl -"
 .asciz "확대 / 축소"
 .asciz "0  ·  1  ·  2"
 .asciz "창에 맞춤 · 100% · 너비 맞춤"
 .asciz "3 · 4 · 5 · 6"
 .asciz "한 쪽씩 · 연속 · 두 쪽씩 · 연속"
 .asciz "PgUp / PgDn"
 .asciz "이전 쪽 / 다음 쪽"
 .asciz "Home / End"
 .asciz "첫 쪽 / 마지막 쪽"
 .asciz "Ctrl+G"
 .asciz "쪽 번호로 이동"
 .asciz "Ctrl+F"
 .asciz "찾기 (F3: 다음, Shift+F3: 이전)"
 .asciz "G"
 .asciz "전체보기"
 .asciz "F4"
 .asciz "페이지 패널"
 .asciz "F5"
 .asciz "프레젠테이션 (Shift: 지금 쪽부터)"
 .asciz "Space"
 .asciz "누른 채 끌어 화면 옮기기"
 .asciz ""
 .asciz "도구"
 .asciz "T  ·  P  ·  H"
 .asciz "텍스트 · 펜 · 형광펜"
 .asciz "S  ·  M  ·  C"
 .asciz "도장 · 마스킹 · 캡처"
 .asciz "[  /  ]"
 .asciz "펜 굵기·글자 크기 줄이기 / 키우기"
 .asciz "Ctrl+B / I / U"
 .asciz "굵게 / 기울임 / 밑줄"
 .asciz "Esc  ·  V"
 .asciz "도구 풀기 (선택 상태)"
 .asciz ""
 .asciz "편집"
 .asciz "Ctrl+Z / Ctrl+Y"
 .asciz "실행 취소 / 다시 실행"
 .asciz "Ctrl+A"
 .asciz "이 쪽의 모두 고르기"
 .asciz "Ctrl+C / X / V"
 .asciz "복사 / 잘라내기 / 붙여넣기"
 .asciz "Ctrl+Alt+C / V"
 .asciz "서식 유지하여 복사 / 붙여넣기"
 .asciz "Ctrl+Shift+V"
 .asciz "텍스트만 붙여넣기"
 .asciz "Ctrl+D"
 .asciz "고른 개체 복제"
 .asciz "Delete"
 .asciz "고른 개체 지우기"
 .asciz "Enter / F2"
 .asciz "고른 글줄 고치기"
 .asciz "Ctrl+R"
 .asciz "쪽 오른쪽으로 돌리기 (Shift: 왼쪽)"
 .asciz "Ctrl+Delete"
 .asciz "이 쪽 지우기"
 .asciz ""
 .asciz "캡처"
 .asciz "Ctrl+Shift+A"
 .asciz "이 쪽 전체를 캡처"
 .asciz "Ctrl+Shift+C"
 .asciz "화면 영역을 캡처"
 .asciz ""
 .asciz "도움말"
 .asciz "F1"
 .asciz "단축키 보기"
 .byte 0xFF
.set HK_COL,24             # rows in a column

.data
 .p2align 3
 .globl shot_w,shot_h,shot_file,shot_n,toast_on,hk_hwnd,shot_ovl
shot_px: .quad 0           # what was taken: BGRA rows, the top one first (VirtualAlloc)
shot_w: .long 0
shot_h: .long 0
shot_n: .long 0            # how many so far (the tests look at it)
shot_file: .long 0         # 1 = to a PNG file too
shot_dpi: .long 300
shot_state: .long 0        # screen: 0 choosing, 1 chosen, -1 given up
shot_busy: .long 0
shot_dn: .long 0           # the button is held
toast_on: .long 0
shot_cls: .long 0
hk_cls: .long 0
 .p2align 3
shot_ovl: .quad 0          # the window over the screen
hk_hwnd: .quad 0
.bss
 .p2align 4
shot_box: .skip 32         # DIP on the page: left, top, right, bottom
shot_vx: .skip 4           # the screen, all monitors
shot_vy: .skip 4
shot_vw: .skip 4
shot_vh: .skip 4
shot_ax: .skip 4           # the drag on it
shot_ay: .skip 4
shot_bx: .skip 4
shot_by: .skip 4
 .p2align 3
shot_dcf: .skip 8          # as it is, darker, and the picture being put together
shot_dcd: .skip 8
shot_dcb: .skip 8
shot_bmf: .skip 8
shot_bmd: .skip 8
shot_bmb: .skip 8
shot_bits: .skip 8
shot_save: .skip 64        # the stamp, while a pasted picture takes its place
toast_t: .skip 400
.text

# ---- the notice ----------------------------------------------------------------------------
# toast: rcx = UTF-8 format, edx, r8d = its numbers: shown at the bottom for a moment
PROC toast
 mov esi,edx
 mov edi,r8d
 call u8w
 inv wsprintfW,+toast_t,rax,rsi,rdi
 mov dword ptr [rip+toast_on],1
 inv SetTimer,[rip+hwnd],7,2600,0
 call redraw
 LEAVE_
PROC toast_off             # timer 7
 inv KillTimer,[rip+hwnd],7
 mov dword ptr [rip+toast_on],0
 call redraw
 LEAVE_
PROC toast_paint,32        # rcx = dc
 LOC _rc,0
 mov r12,rcx
 cmp dword ptr [rip+toast_on],0
 je 9f
 inv SelectObject,r12,[rip+font_ui]
 xor eax,eax
 mov [rbp+_rc],rax
 mov [rbp+_rc+8],rax
 inv DrawTextW,r12,+toast_t,~0,_rc,0x420 # measured
 SCALE esi,16
 SCALE edi,9
 mov ebx,[rbp+_rc+8]
 lea ebx,[rbx+rsi*2]
 mov r13d,[rbp+_rc+12]
 lea r13d,[r13+rdi*2]
 mov eax,[rip+clientw]
 sub eax,ebx
 sar eax,1
 mov [rbp+_rc],eax
 add eax,ebx
 mov [rbp+_rc+8],eax
 SCALE eax,26
 mov ecx,[rip+clienth]
 sub ecx,eax
 mov [rbp+_rc+12],ecx
 sub ecx,r13d
 mov [rbp+_rc+4],ecx
 inv fill,r12,_rc,0x3A3430
 inv SetBkMode,r12,1
 inv SetTextColor,r12,0xFFFFFF
 inv DrawTextW,r12,+toast_t,~0,_rc,0x25
9: LEAVE_

# ---- a page --------------------------------------------------------------------------------
shot_drop:                 # the last picture goes
 mov rcx,[rip+shot_px]
 mov qword ptr [rip+shot_px],0
 jmp vfree
# shot_whole: ebx = page: shot_box = all of it
shot_whole:
 xor eax,eax
 mov [rip+shot_box],rax
 mov [rip+shot_box+8],rax
 mov rax,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 movsd [rip+shot_box+16],xmm0
 mov rax,[rip+pgh]
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 movsd [rip+shot_box+24],xmm0
 ret
# pg_pixels: ecx = page -> rax = all of it drawn at shot_dpi (as mk_pixels gives it), or 0
PROC pg_pixels
 mov ebx,ecx
 mov [rip+mk_rpage],ebx
 mov rax,[rip+pgw]
 cvtss2sd xmm6,dword ptr [rax+rbx*4]
 mov rax,[rip+pgh]
 cvtss2sd xmm7,dword ptr [rax+rbx*4]
 cvtsi2sd xmm0,dword ptr [rip+shot_dpi]
 divsd xmm0,[rip+c_sh96]
 movapd xmm1,xmm0          # a very large page: fewer dots
 mulsd xmm1,xmm0
 mulsd xmm1,xmm6
 mulsd xmm1,xmm7
 movsd xmm2,[rip+c_shmax]
 ucomisd xmm1,xmm2
 jbe 1f
 divsd xmm2,xmm1
 sqrtsd xmm2,xmm2
 mulsd xmm0,xmm2
1: mulsd xmm6,xmm0
 mulsd xmm7,xmm0
 cvtsd2si eax,xmm6
 cvtsd2si ecx,xmm7
 cmp eax,1
 jl 8f
 cmp ecx,1
 jl 8f
 mov [rip+mk_rw],eax
 mov [rip+mk_rh],ecx
 call mk_pixels
 LEAVE_
8: xor eax,eax
 LEAVE_
# shot_page: ecx = page, shot_box = part of it -> eax = 1, shot_px, shot_w, shot_h
PROC shot_page
 mov ebx,ecx
 call shot_drop
 inv pg_pixels,rbx
 test rax,rax
 jz 8f
 mov r12,rax
 mov rax,[rip+pgw]         # DIP -> pixels of what came back
 cvtss2sd xmm6,dword ptr [rax+rbx*4]
 cvtsi2sd xmm0,dword ptr [rip+mk_pw]
 divsd xmm0,xmm6
 mov rax,[rip+pgh]
 cvtss2sd xmm7,dword ptr [rax+rbx*4]
 cvtsi2sd xmm1,dword ptr [rip+mk_ph]
 divsd xmm1,xmm7
 movsd xmm2,[rip+shot_box]
 mulsd xmm2,xmm0
 cvtsd2si esi,xmm2
 movsd xmm2,[rip+shot_box+16]
 mulsd xmm2,xmm0
 cvtsd2si r13d,xmm2
 movsd xmm2,[rip+shot_box+8]
 mulsd xmm2,xmm1
 cvtsd2si edi,xmm2
 movsd xmm2,[rip+shot_box+24]
 mulsd xmm2,xmm1
 cvtsd2si r14d,xmm2
 xor eax,eax               # inside the page
 test esi,esi
 cmovs esi,eax
 test edi,edi
 cmovs edi,eax
 cmp r13d,[rip+mk_pw]
 cmovg r13d,[rip+mk_pw]
 cmp r14d,[rip+mk_ph]
 cmovg r14d,[rip+mk_ph]
 cmp esi,r13d              # (a few pixels of a page shown very large: one dot at least)
 jne 1f
 dec esi
 jns 1f
 xor esi,esi
 inc r13d
1: cmp edi,r14d
 jne 1f
 dec edi
 jns 1f
 xor edi,edi
 inc r14d
1: sub r13d,esi
 jle 7f
 sub r14d,edi
 jle 7f
 mov [rip+shot_w],r13d
 mov [rip+shot_h],r14d
 mov eax,r13d
 imul eax,r14d
 shl rax,2
 inv VirtualAlloc,0,rax,0x3000,4
 mov [rip+shot_px],rax
 test rax,rax
 jz 7f
 mov r8,rax
 mov r9d,[rip+mk_pw]       # 3 bytes a pixel -> 4
 lea r9,[r9+r9*2]
 mov eax,edi
 imul rax,r9
 lea rcx,[rsi+rsi*2]
 add rax,rcx
 lea r10,[r12+rax]
2: mov rdx,r10
 mov ecx,r13d
3: movzx eax,word ptr [rdx]
 movzx r11d,byte ptr [rdx+2]
 shl r11d,16
 or eax,r11d
 or eax,0xFF000000
 mov [r8],eax
 add rdx,3
 add r8,4
 dec ecx
 jnz 3b
 add r10,r9
 dec r14d
 jnz 2b
 mov rcx,r12
 call vfree
 mov eax,1
 LEAVE_
7: mov rcx,r12
 call vfree
8: xor eax,eax
 LEAVE_

# shot_dib: -> rax = shot_px as CF_DIB (24 bits, the bottom row first) in global memory, or 0
PROC shot_dib
 mov esi,[rip+shot_w]
 mov edi,[rip+shot_h]
 lea r12d,[rsi+rsi*2+3]
 and r12d,-4               # a row
 mov eax,r12d
 imul eax,edi
 mov r13d,eax
 lea edx,[rax+40]
 inv GlobalAlloc,0x42,rdx  # zeroed
 test rax,rax
 jz 9f
 mov rbx,rax
 inv GlobalLock,rbx
 test rax,rax
 jz 8f
 mov dword ptr [rax],40
 mov [rax+4],esi
 mov [rax+8],edi
 mov dword ptr [rax+12],0x180001
 mov [rax+20],r13d
 lea r8,[rax+40]
 mov r9,[rip+shot_px]
1: dec edi
 js 3f
 mov eax,edi
 imul rax,r12
 lea rdx,[r8+rax]
 mov ecx,esi
2: mov eax,[r9]
 mov [rdx],ax
 shr eax,16
 mov [rdx+2],al
 add r9,4
 add rdx,3
 dec ecx
 jnz 2b
 jmp 1b
3: inv GlobalUnlock,rbx
 mov rax,rbx
 LEAVE_
8: inv GlobalFree,rbx
 xor eax,eax
9: LEAVE_

# shot_out: the picture goes to the clipboard, and to a file when that is chosen
PROC shot_out
 call shot_dib
 test rax,rax
 jz 8f
 mov rbx,rax
 call clip_open
 test eax,eax
 jz 7f
 inv EmptyClipboard
 inv SetClipboardData,8,rbx
 mov rsi,rax
 inv CloseClipboard
 test rsi,rsi              # not taken: the memory is still this program's
 jz 7f
 inc dword ptr [rip+shot_n]
 STR rcx,"INKPDF_SHOTOUT"  # the tests give the file's name here and are not asked
 call u8w
 inv GetEnvironmentVariableW,rax,+dlgpath,1000
 test eax,eax
 jnz 2f
 cmp dword ptr [rip+shot_file],0
 je 3f
 inv img_dialog,1,[rip+hwnd]
 test eax,eax
 jz 3f
2: mov esi,[rip+st_w]      # the stamp's code writes it: it takes the size from there
 mov edi,[rip+st_h]
 mov eax,[rip+shot_w]
 mov [rip+st_w],eax
 mov eax,[rip+shot_h]
 mov [rip+st_h],eax
 inv png_save,+dlgpath,[rip+shot_px]
 mov [rip+st_w],esi
 mov [rip+st_h],edi
 test eax,eax
 jnz 3f
 STR rcx,"그림 파일을 저장하지 못했습니다."
 call message
3: STR rcx,"캡처하여 복사했습니다 (%u × %u)"
 inv toast,rcx,"dword ptr [rip+shot_w]","dword ptr [rip+shot_h]"
 jmp 9f
7: inv GlobalFree,rbx
8: STR rcx,"캡처한 그림을 클립보드에 넣지 못했습니다."
 call message
9: call shot_drop
 LEAVE_
# shot_take: ecx = page: shot_box of it is taken
PROC shot_take
 mov ebx,ecx
 mov dword ptr [rip+shot_dpi],300
 STR rcx,"그림을 만드는 중"
 inv bz_begin,rcx,0
 inv shot_page,rbx
 call bz_end
 test eax,eax
 jz 8f
 call shot_out
 LEAVE_
8: STR rcx,"이 쪽을 그림으로 만들지 못했습니다."
 call message
 LEAVE_
PROC shot_cur              # Ctrl+Shift+A: the page in view, whole
 mov ebx,[rip+curpage]
 call shot_whole
 inv shot_take,rbx
 LEAVE_
# shot_ubox: rcx = box in user space (4 doubles): shot_box = the same on the page analysed
PROC shot_ubox
 mov rbx,rcx
 movsd xmm0,[rbx]
 movsd xmm1,[rbx+8]
 call u2p
 movsd [rip+shot_box],xmm0
 movsd [rip+shot_box+8],xmm1
 movsd xmm0,[rbx+16]
 movsd xmm1,[rbx+24]
 call u2p
 movsd [rip+shot_box+16],xmm0
 movsd [rip+shot_box+24],xmm1
 lea rcx,[rip+shot_box]
 call normbox
 LEAVE_
# cap_part: ecx = page, rdx = RECT* of a drag, r8 = RECT* -> eax = 1 when some of the drag lies on
#  that page and in view: [r8] = that part (client pixels, all of them)
PROC cap_part
 mov ebx,ecx
 mov rsi,rdx
 mov rdi,r8
 call page_px
 mov r12d,eax
 mov r13d,edx
 call page_xy
 add r12d,r8d              # the page's right and bottom edge
 add r13d,r9d
 cmp r8d,[rip+viewx]       # the view
 cmovl r8d,[rip+viewx]
 cmp r9d,[rip+barh]
 cmovl r9d,[rip+barh]
 cmp r12d,[rip+clientw]
 cmovg r12d,[rip+clientw]
 cmp r13d,[rip+clienth]
 cmovg r13d,[rip+clienth]
 cmp r8d,[rsi]             # the drag
 cmovl r8d,[rsi]
 cmp r9d,[rsi+4]
 cmovl r9d,[rsi+4]
 cmp r12d,[rsi+8]
 cmovg r12d,[rsi+8]
 cmp r13d,[rsi+12]
 cmovg r13d,[rsi+12]
 mov [rdi],r8d
 mov [rdi+4],r9d
 mov [rdi+8],r12d
 mov [rdi+12],r13d
 xor eax,eax
 sub r12d,r8d
 sub r13d,r9d
 cmp r12d,3                # (a sliver of the next page is not meant)
 jl 9f
 cmp r13d,3
 jl 9f
 inc eax
9: LEAVE_
# shot_drag: rcx = RECT* of a drag in client pixels, wherever it began and ended: what of it lies on
#  the pages in view is taken
PROC shot_drag,80
 LOC _rc,0
 LOC _p,16
 LOC _u,32
 LOC _pg,48
 LOC _cnt,52
 movups xmm0,[rcx]
 movups [rbp+_rc],xmm0
 mov dword ptr [rbp+_cnt],0
 mov ebx,[rip+vis0]
1: cmp ebx,[rip+vis1]
 ja 4f
 cmp ebx,[rip+npages]
 jae 4f
 inv cap_part,rbx,_rc,_p
 test eax,eax
 jz 3f
 mov [rbp+_pg],ebx
 inc dword ptr [rbp+_cnt]
 cmp dword ptr [rbp+_cnt],1
 jne 2f
 movups xmm0,[rbp+_p]
 movups [rbp+_u],xmm0
2: .irp o,0,4               # the box around all the parts
 mov eax,[rbp+_p+\o]
 cmp eax,[rbp+_u+\o]
 cmovg eax,[rbp+_u+\o]
 mov [rbp+_u+\o],eax
 mov eax,[rbp+_p+8+\o]
 cmp eax,[rbp+_u+8+\o]
 cmovl eax,[rbp+_u+8+\o]
 mov [rbp+_u+8+\o],eax
 .endr
3: inc ebx
 jmp 1b
4: cmp dword ptr [rbp+_cnt],1
 ja 6f
 je 5f
 STR rcx,"여기에는 문서가 없습니다. 쪽 위를 끌어서 캡처할 곳을 고르세요."
 inv toast,rcx,0,0
 LEAVE_
5: mov ebx,[rbp+_pg]
 mov ecx,[rbp+_u]
 mov edx,[rbp+_u+4]
 call page_uv
 movsd xmm0,[rip+pk_u]
 movsd [rip+shot_box],xmm0
 movsd xmm0,[rip+pk_v]
 movsd [rip+shot_box+8],xmm0
 mov ecx,[rbp+_u+8]
 mov edx,[rbp+_u+12]
 call page_uv
 movsd xmm0,[rip+pk_u]
 movsd [rip+shot_box+16],xmm0
 movsd xmm0,[rip+pk_v]
 movsd [rip+shot_box+24],xmm0
 inv shot_take,rbx
 LEAVE_
6: inv shot_join,_rc,_u
 LEAVE_
# shot_join: rcx = RECT* of a drag over several pages, rdx = RECT* around what of it lies on them:
#  one picture, every page at its place, white between them
PROC shot_join,80
 LOC _rc,0
 LOC _u,16
 LOC _p,32
 LOC _f,48                 # dots of the picture in a client pixel
 LOC _sx,56
 LOC _sy,60
 movups xmm0,[rcx]
 movups [rbp+_rc],xmm0
 movups xmm0,[rdx]
 movups [rbp+_u],xmm0
 mov eax,[rbp+_u+8]        # how fine: 300 dots an inch, fewer when it or a page would get too large
 sub eax,[rbp+_u]
 cvtsi2sd xmm6,eax
 mov eax,[rbp+_u+12]
 sub eax,[rbp+_u+4]
 cvtsi2sd xmm0,eax
 mulsd xmm6,xmm0
 divsd xmm6,[rip+scale]
 divsd xmm6,[rip+scale]    # (its area in units of 1/96 inch)
 mov ebx,[rip+vis0]
1: inv cap_part,rbx,_rc,_p
 test eax,eax
 jz 2f
 mov rax,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 mov rax,[rip+pgh]
 cvtss2sd xmm1,dword ptr [rax+rbx*4]
 mulsd xmm0,xmm1
 maxsd xmm6,xmm0
2: inc ebx
 cmp ebx,[rip+vis1]
 ja 3f
 cmp ebx,[rip+npages]
 jb 1b
3: movsd xmm0,[rip+c_shmax]
 divsd xmm0,xmm6
 sqrtsd xmm0,xmm0
 mulsd xmm0,[rip+c_sh96]
 cvttsd2si eax,xmm0
 mov ecx,300
 cmp eax,ecx
 cmova eax,ecx
 mov ecx,1
 cmp eax,ecx
 cmovb eax,ecx
 mov [rip+shot_dpi],eax
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+c_sh96]
 divsd xmm0,[rip+scale]
 movsd [rbp+_f],xmm0
 call shot_drop
 mov eax,[rbp+_u+8]
 sub eax,[rbp+_u]
 call .Lsj_dots
 mov [rip+shot_w],eax
 mov esi,eax
 mov eax,[rbp+_u+12]
 sub eax,[rbp+_u+4]
 call .Lsj_dots
 mov [rip+shot_h],eax
 imul eax,esi
 mov r13d,eax
 lea rdx,[r13*4]
 inv VirtualAlloc,0,rdx,0x3000,4
 mov [rip+shot_px],rax
 test rax,rax
 jz 8f
 mov rdi,rax
 mov ecx,r13d
 or eax,-1
 rep stosd
 mov ebx,[rip+vis0]
4: inv cap_part,rbx,_rc,_p
 test eax,eax
 jz 6f
 inv pg_pixels,rbx
 test rax,rax
 jz 8f
 mov r12,rax
 call page_px              # where the part begins on the page, in dots
 call page_xy
 mov eax,[rbp+_p]
 sub eax,r8d
 call .Lsj_dot0
 mov [rbp+_sx],eax
 mov eax,[rbp+_p+4]
 sub eax,r9d
 call .Lsj_dot0
 mov [rbp+_sy],eax
 mov eax,[rbp+_p]          # and in the picture
 sub eax,[rbp+_u]
 call .Lsj_dot0
 mov esi,eax
 mov eax,[rbp+_p+4]
 sub eax,[rbp+_u+4]
 call .Lsj_dot0
 mov edi,eax
 mov eax,[rbp+_p+8]        # its size: no more than there is on both
 sub eax,[rbp+_u]
 call .Lsj_dot0
 cmp eax,[rip+shot_w]
 cmovg eax,[rip+shot_w]
 sub eax,esi
 mov ecx,[rip+mk_pw]
 sub ecx,[rbp+_sx]
 cmp eax,ecx
 cmovg eax,ecx
 mov r13d,eax
 mov eax,[rbp+_p+12]
 sub eax,[rbp+_u+4]
 call .Lsj_dot0
 cmp eax,[rip+shot_h]
 cmovg eax,[rip+shot_h]
 sub eax,edi
 mov ecx,[rip+mk_ph]
 sub ecx,[rbp+_sy]
 cmp eax,ecx
 cmovg eax,ecx
 mov r14d,eax
 test r13d,r13d
 jle 55f
 test r14d,r14d
 jle 55f
 mov eax,[rip+shot_w]
 mov r15,rax               # dots in a row of the picture
 imul rax,rdi
 add rax,rsi
 mov rdx,[rip+shot_px]
 lea r8,[rdx+rax*4]
 mov r9d,[rip+mk_pw]       # bytes in a row of the page
 lea r9,[r9+r9*2]
 mov eax,[rbp+_sy]
 imul rax,r9
 mov ecx,[rbp+_sx]
 lea rcx,[rcx+rcx*2]
 add rax,rcx
 lea r10,[r12+rax]
5: xor ecx,ecx
 mov rdx,r10
51: movzx eax,word ptr [rdx]
 movzx r11d,byte ptr [rdx+2]
 shl r11d,16
 or eax,r11d
 or eax,0xFF000000
 mov [r8+rcx*4],eax
 add rdx,3
 inc ecx
 cmp ecx,r13d
 jb 51b
 add r10,r9
 lea r8,[r8+r15*4]
 dec r14d
 jnz 5b
55: mov rcx,r12
 call vfree
6: inc ebx
 cmp ebx,[rip+vis1]
 ja 7f
 cmp ebx,[rip+npages]
 jb 4b
7: call shot_out
 LEAVE_
8: call shot_drop
 STR rcx,"이 쪽을 그림으로 만들지 못했습니다."
 call message
 LEAVE_
.Lsj_dots:                 # eax = client pixels -> eax = dots, one at least
 call .Lsj_dot0
 mov ecx,1
 cmp eax,ecx
 cmovl eax,ecx
 ret
.Lsj_dot0:                 # the same, none is possible
 cvtsi2sd xmm0,eax
 mulsd xmm0,[rbp+_f]
 cvtsd2si eax,xmm0
 ret
# cap_paint: rcx = dc: the drag of the capture tool: a frame around it, and a tint over what will be
#  taken
PROC cap_paint,64
 LOC _rc,0
 LOC _p,16
 LOC _br,32
 LOC _old,40
 mov r12,rcx
 inv hl_rect,_rc
 inv CreateSolidBrush,0xFFD9A8
 mov [rbp+_br],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 mov ebx,[rip+vis0]
1: cmp ebx,[rip+vis1]
 ja 3f
 cmp ebx,[rip+npages]
 jae 3f
 inv cap_part,rbx,_rc,_p
 test eax,eax
 jz 2f
 mov r9d,[rbp+_p+8]
 sub r9d,[rbp+_p]
 mov eax,[rbp+_p+12]
 sub eax,[rbp+_p+4]
 inv PatBlt,r12,"dword ptr [rbp+_p]","dword ptr [rbp+_p+4]",r9,rax,0xA000C9 # PATAND: what is under it shows
2: inc ebx
 jmp 1b
3: inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_br]
 inv frame,r12,_rc,ACCENT,1
 LEAVE_
# shot_click: ecx, edx = a press of the capture tool: the picture under it is taken
PROC shot_click
 mov r12d,ecx
 mov r13d,edx
 inv pick_page,r12,r13
 test eax,eax
 js 8f
 mov ebx,eax
 inv analyze,rbx           # (a page that cannot be read, or only be looked at: a drag still works)
 test eax,eax
 jz 8f
 call pk_user
 call img_at
 test rax,rax
 jz 8f
 inv shot_ubox,rax
 inv shot_take,rbx
 LEAVE_
8: STR rcx,"여기에는 그림이 없습니다. 끌어서 캡처할 곳을 고르세요."
 inv toast,rcx,0,0
9: LEAVE_
# img_at: xmm0, xmm1 = point in user space -> rax = box of the smallest picture there, or 0
img_at:
 xor eax,eax
 xor ecx,ecx
 movsd xmm5,[rip+c_big]
 lea rdx,[rip+imglist]
1: cmp ecx,[rip+nimg]
 jae 9f
 ucomisd xmm0,[rdx]
 jb 2f
 ucomisd xmm0,[rdx+16]
 ja 2f
 ucomisd xmm1,[rdx+8]
 jb 2f
 ucomisd xmm1,[rdx+24]
 ja 2f
 movsd xmm2,[rdx+16]
 subsd xmm2,[rdx]
 movsd xmm3,[rdx+24]
 subsd xmm3,[rdx+8]
 mulsd xmm2,xmm3
 ucomisd xmm2,xmm5
 jae 2f
 movapd xmm5,xmm2
 mov rax,rdx
2: add rdx,32
 inc ecx
 jmp 1b
9: ret

# cs_bitmap: -> rax = a picture (CF_DIB, global memory) of the chosen rectangles (pick.s), or 0
PROC cs_bitmap,32
 LOC _b,0
 movups xmm0,[rip+cs_r]
 movups xmm1,[rip+cs_r+16]
 mov ecx,1
 lea rdx,[rip+cs_r+32]
1: cmp ecx,[rip+cs_n]
 jae 2f
 movups xmm2,[rdx]
 minpd xmm0,xmm2
 movups xmm2,[rdx+16]
 maxpd xmm1,xmm2
 add rdx,32
 inc ecx
 jmp 1b
2: movups [rbp+_b],xmm0
 movups [rbp+_b+16],xmm1
 inv shot_ubox,_b
 mov dword ptr [rip+shot_dpi],200
 STR rcx,"그림을 만드는 중"
 inv bz_begin,rcx,0
 inv shot_page,"dword ptr [rip+cs_page]"
 call bz_end
 test eax,eax
 jz 9f
 call shot_dib
 mov rbx,rax
 call shot_drop
 mov rax,rbx
9: LEAVE_

# ---- the screen ----------------------------------------------------------------------------
# shot_mem: rcx = screen dc, rdx, r8 = where the dc and the bitmap go, r9 = where the address of
#  the pixels goes, or 0: a picture as large as the screen (32 bits, the top row first)
PROC shot_mem,48
 LOC _bi,0
 LOC _bits,40
 mov r12,rcx
 mov rsi,rdx
 mov rdi,r8
 mov r13,r9
 xorps xmm0,xmm0
 movups [rbp+_bi],xmm0
 movups [rbp+_bi+16],xmm0
 mov dword ptr [rbp+_bi],40
 mov eax,[rip+shot_vw]
 mov [rbp+_bi+4],eax
 mov eax,[rip+shot_vh]
 neg eax
 mov [rbp+_bi+8],eax
 mov dword ptr [rbp+_bi+12],0x200001
 mov qword ptr [rbp+_bi+32],0
 inv CreateCompatibleDC,r12
 mov [rsi],rax
 inv CreateDIBSection,r12,_bi,0,_bits,0,0
 mov [rdi],rax
 test rax,rax
 jz 9f
 inv SelectObject,[rsi],rax
 test r13,r13
 jz 2f
 mov rax,[rbp+_bits]
 mov [r13],rax
2: mov eax,1
9: LEAVE_
PROC shot_free
 lea rsi,[rip+shot_dcf]
 mov ebx,3
1: mov rcx,[rsi]
 test rcx,rcx
 jz 2f
 call DeleteDC
2: mov rcx,[rsi+24]
 test rcx,rcx
 jz 3f
 call DeleteObject
3: xor eax,eax
 mov [rsi],rax
 mov [rsi+24],rax
 add rsi,8
 dec ebx
 jnz 1b
 LEAVE_
# shot_sel: rcx = RECT*: the box of the drag, in order
shot_sel:
 mov eax,[rip+shot_ax]
 mov edx,[rip+shot_bx]
 cmp eax,edx
 jle 1f
 xchg eax,edx
1: mov [rcx],eax
 mov [rcx+8],edx
 mov eax,[rip+shot_ay]
 mov edx,[rip+shot_by]
 cmp eax,edx
 jle 2f
 xchg eax,edx
2: mov [rcx+4],eax
 mov [rcx+12],edx
 ret
# shot_screen: ecx = 0: an area is chosen on the screen, 1: all of it
PROC shot_screen,112
 LOC _wc,0
 LOC _msg,0
 LOC _rc,80
 LOC _bf,96
 cmp dword ptr [rip+shot_busy],0
 jne 99f
 mov dword ptr [rip+shot_busy],1
 mov r15d,ecx
 call tp_close
 mov qword ptr [rip+shot_bits],0
 inv GetAncestor,[rip+hwnd],2
 mov r14,rax
 .irp i,0,1,2,3
 inv GetSystemMetrics,76+\i
 mov [rip+shot_vx+4*\i],eax
 .endr
 inv ShowWindow,r14,0      # out of the way, and time for the screen to show it
 inv Sleep,300
 inv GetDC,0
 mov r13,rax
 inv shot_mem,r13,+shot_dcf,+shot_bmf,+shot_bits
 test eax,eax
 jz 80f
 inv BitBlt,[rip+shot_dcf],0,0,"dword ptr [rip+shot_vw]","dword ptr [rip+shot_vh]",r13,"dword ptr [rip+shot_vx]","dword ptr [rip+shot_vy]",0x40CC0020
 test eax,eax
 jnz 05f
 STR rcx,"INKPDF_SHOTFAKE" # the desktop of the tests cannot be read: a pattern stands in for it
 call u8w
 inv GetEnvironmentVariableW,rax,+dlgpath,1000
 test eax,eax
 jz 80f
 mov rdx,[rip+shot_bits]
 xor r8d,r8d               # blue = x, green = y
01: xor ecx,ecx
02: mov [rdx],cl
 mov [rdx+1],r8b
 add rdx,4
 inc ecx
 cmp ecx,[rip+shot_vw]
 jb 02b
 inc r8d
 cmp r8d,[rip+shot_vh]
 jb 01b
05: inv GdiFlush
 xor eax,eax               # all of it, unless an area is chosen
 mov [rip+shot_ax],rax
 mov eax,[rip+shot_vw]
 mov [rip+shot_bx],eax
 mov eax,[rip+shot_vh]
 mov [rip+shot_by],eax
 test r15d,r15d
 jnz 60f
 inv shot_mem,r13,+shot_dcd,+shot_bmd,0
 test eax,eax
 jz 80f
 inv shot_mem,r13,+shot_dcb,+shot_bmb,0
 test eax,eax
 jz 80f
 mov dword ptr [rbp+_bf],0x00960000 # over black: darker
 inv AlphaBlend,[rip+shot_dcd],0,0,"dword ptr [rip+shot_vw]","dword ptr [rip+shot_vh]",[rip+shot_dcf],0,0,"dword ptr [rip+shot_vw]","dword ptr [rip+shot_vh]","dword ptr [rbp+_bf]"
 cmp dword ptr [rip+shot_cls],0
 jne 1f
 mov dword ptr [rip+shot_cls],1
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 lea rax,[rip+shot_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 inv LoadCursorW,0,32515
 mov [rbp+_wc+40],rax
 STR rcx,"InkShot"
 call u8w
 mov [rbp+_wc+64],rax
 inv RegisterClassExW,_wc
1: mov dword ptr [rip+shot_state],0
 mov dword ptr [rip+shot_dn],0
 xor eax,eax
 mov [rip+shot_ax],rax
 mov [rip+shot_bx],rax
 STR rcx,"InkShot"
 call u8w
 mov rbx,rax
 inv CreateWindowExW,0x88,rbx,0,0x90000000,"dword ptr [rip+shot_vx]","dword ptr [rip+shot_vy]","dword ptr [rip+shot_vw]","dword ptr [rip+shot_vh]",0,0,[rip+hinst],0
 mov [rip+shot_ovl],rax
 test rax,rax
 jz 80f
 inv SetForegroundWindow,rax
 inv SetFocus,[rip+shot_ovl]
2: cmp dword ptr [rip+shot_state],0
 jne 4f
 inv GetMessageW,_msg,0,0,0
 test eax,eax
 jg 3f
 inv PostQuitMessage,0     # the program ends meanwhile
 mov dword ptr [rip+shot_state],-1
 jmp 4f
3: inv TranslateMessage,_msg
 inv DispatchMessageW,_msg
 jmp 2b
4: mov rcx,[rip+shot_ovl]
 mov qword ptr [rip+shot_ovl],0
 call DestroyWindow
 cmp dword ptr [rip+shot_state],1
 jne 70f
60: lea rcx,[rbp+_rc]      # cut out
 call shot_sel
 call shot_drop
 mov esi,[rbp+_rc+8]
 sub esi,[rbp+_rc]
 mov edi,[rbp+_rc+12]
 sub edi,[rbp+_rc+4]
 mov [rip+shot_w],esi
 mov [rip+shot_h],edi
 mov eax,esi
 imul eax,edi
 shl rax,2
 inv VirtualAlloc,0,rax,0x3000,4
 mov [rip+shot_px],rax
 test rax,rax
 jz 80f
 mov r8,rax
 mov r9d,[rip+shot_vw]
 mov eax,[rbp+_rc+4]
 imul rax,r9
 mov ecx,[rbp+_rc]
 add rax,rcx
 mov rdx,[rip+shot_bits]
 lea r10,[rdx+rax*4]
61: xor ecx,ecx
62: mov eax,[r10+rcx*4]
 or eax,0xFF000000
 mov [r8],eax
 add r8,4
 inc ecx
 cmp ecx,esi
 jb 62b
 lea r10,[r10+r9*4]
 dec edi
 jnz 61b
 xor ebx,ebx
 jmp 81f
70: mov ebx,1              # given up
 jmp 81f
80: mov ebx,2
81: inv ReleaseDC,0,r13
 call shot_free
 inv ShowWindow,r14,5
 inv SetForegroundWindow,r14
 inv SetFocus,[rip+hwnd]
 mov dword ptr [rip+shot_busy],0
 cmp ebx,1
 je 99f
 ja 82f
 call shot_out
 jmp 99f
82: STR rcx,"화면을 캡처하지 못했습니다."
 call message
99: LEAVE_
# shot_proc: the window over the screen
PROC shot_proc,176
 LOC _ps,0
 LOC _rc,80
 LOC _r2,96
 LOC _t,112
 mov rbx,rcx
 mov esi,r8d
 movsx r12d,r9w
 mov eax,r9d
 sar eax,16
 mov r13d,eax
 cmp edx,0x0F
 je .Lsh_paint
 cmp edx,0x14
 je .Lsh_one
 cmp edx,0x201
 je .Lsh_down
 cmp edx,0x200
 je .Lsh_move
 cmp edx,0x202
 je .Lsh_up
 cmp edx,0x204             # the right button, Esc, a close: given up
 je .Lsh_no
 cmp edx,0x10
 je .Lsh_no
 cmp edx,0x100
 je .Lsh_key
 inv DefWindowProcW,rcx,rdx,r8,r9
 LEAVE_
.Lsh_key:
 cmp esi,27
 je .Lsh_no
 cmp esi,13
 jne .Lsh_zero
 mov dword ptr [rip+shot_ax],0 # Enter: all of it
 mov dword ptr [rip+shot_ay],0
 mov eax,[rip+shot_vw]
 mov [rip+shot_bx],eax
 mov eax,[rip+shot_vh]
 mov [rip+shot_by],eax
 mov dword ptr [rip+shot_state],1
 jmp .Lsh_zero
.Lsh_no:
 mov dword ptr [rip+shot_state],-1
 jmp .Lsh_zero
.Lsh_down:
 mov dword ptr [rip+shot_dn],1
 mov [rip+shot_ax],r12d
 mov [rip+shot_ay],r13d
 mov [rip+shot_bx],r12d
 mov [rip+shot_by],r13d
 inv SetCapture,rbx
 jmp .Lsh_zero
.Lsh_up:
 cmp dword ptr [rip+shot_dn],0
 je .Lsh_zero
 call .Lsh_here
 mov dword ptr [rip+shot_dn],0
 call ReleaseCapture
 lea rcx,[rbp+_rc]
 call shot_sel
 mov eax,[rbp+_rc+8]
 sub eax,[rbp+_rc]
 cmp eax,3
 jl .Lsh_zero              # only a press: choose again
 mov eax,[rbp+_rc+12]
 sub eax,[rbp+_rc+4]
 cmp eax,3
 jl .Lsh_zero
 mov dword ptr [rip+shot_state],1
 jmp .Lsh_zero
.Lsh_move:
 cmp dword ptr [rip+shot_dn],0
 je .Lsh_zero
 call .Lsh_here
 inv InvalidateRect,rbx,0,0
.Lsh_zero:
 xor eax,eax
 LEAVE_
.Lsh_one:
 mov eax,1
 LEAVE_
.Lsh_here:                 # the pointer, inside the screen
 xor eax,eax
 test r12d,r12d
 cmovs r12d,eax
 test r13d,r13d
 cmovs r13d,eax
 cmp r12d,[rip+shot_vw]
 cmovg r12d,[rip+shot_vw]
 cmp r13d,[rip+shot_vh]
 cmovg r13d,[rip+shot_vh]
 mov [rip+shot_bx],r12d
 mov [rip+shot_by],r13d
 ret
.Lsh_paint:
 inv BeginPaint,rbx,_ps
 mov r15,rax
 mov r12,[rip+shot_dcb]
 inv BitBlt,r12,0,0,"dword ptr [rip+shot_vw]","dword ptr [rip+shot_vh]",[rip+shot_dcd],0,0,0xCC0020
 inv SelectObject,r12,[rip+font_ui]
 inv SetBkMode,r12,1
 inv SetTextColor,r12,0xFFFFFF
 lea rcx,[rbp+_rc]
 call shot_sel
 mov esi,[rbp+_rc+8]
 sub esi,[rbp+_rc]
 mov edi,[rbp+_rc+12]
 sub edi,[rbp+_rc+4]
 mov eax,esi
 or eax,edi
 jz 3f
 movups xmm0,[rbp+_rc]     # a frame, and inside it the screen as it is
 movups [rbp+_r2],xmm0
 SCALE eax,2
 sub [rbp+_r2],eax
 sub [rbp+_r2+4],eax
 add [rbp+_r2+8],eax
 add [rbp+_r2+12],eax
 inv fill,r12,_r2,ACCENT
 inv BitBlt,r12,"dword ptr [rbp+_rc]","dword ptr [rbp+_rc+4]",rsi,rdi,[rip+shot_dcf],"dword ptr [rbp+_rc]","dword ptr [rbp+_rc+4]",0xCC0020
 STR rcx,"%u × %u"
 call u8w
 inv wsprintfW,_t,rax,rsi,rdi
 SCALE eax,26              # its size, above it or inside
 mov ecx,[rbp+_rc+4]
 sub ecx,eax
 jns 2f
 mov ecx,[rbp+_rc+4]
2: mov [rbp+_r2+4],ecx
 add ecx,eax
 mov [rbp+_r2+12],ecx
 SCALE eax,130
 mov ecx,[rbp+_rc]
 mov [rbp+_r2],ecx
 add ecx,eax
 mov [rbp+_r2+8],ecx
 inv fill,r12,_r2,0x3A3430
 inv DrawTextW,r12,_t,~0,_r2,0x25
 jmp 4f
3: inv GetSystemMetrics,0  # what to do, on the main monitor
 sar eax,1
 sub eax,[rip+shot_vx]
 mov esi,eax
 SCALE eax,230
 mov ecx,esi
 sub ecx,eax
 mov [rbp+_r2],ecx
 add esi,eax
 mov [rbp+_r2+8],esi
 SCALE ecx,40
 mov eax,ecx
 sub eax,[rip+shot_vy]
 mov [rbp+_r2+4],eax
 add eax,ecx
 mov [rbp+_r2+12],eax
 inv fill,r12,_r2,0x3A3430
 STR rcx,"끌어서 캡처할 곳을 고르세요  ·  Enter 전체  ·  Esc 취소"
 call u8w
 inv DrawTextW,r12,rax,~0,_r2,0x25
4: inv BitBlt,r15,0,0,"dword ptr [rip+shot_vw]","dword ptr [rip+shot_vh]",r12,0,0,0xCC0020
 inv EndPaint,rbx,_ps
 jmp .Lsh_zero

# ---- a picture from the clipboard -----------------------------------------------------------
# shot_paste: -> eax = 1 when the clipboard held a picture: it is on the page in view now
PROC shot_paste,160
 LOC _bm,0                 # BITMAP
 LOC _bi,32
 LOC _bits,72
 LOC _dc,80
 LOC _dib,88
 LOC _src,96
 LOC _box,112
 inv IsClipboardFormatAvailable,2 # Windows makes a bitmap of any kind of picture there
 test eax,eax
 jz 99f
 mov ebx,[rip+curpage]
 inv need_page,rbx
 test eax,eax
 jz 90f
 call shot_drop
 call clip_open
 test eax,eax
 jz 80f
 inv GetClipboardData,2
 test rax,rax
 jz 70f
 mov r12,rax
 inv GetObjectW,r12,32,_bm
 mov esi,[rbp+_bm+4]
 mov edi,[rbp+_bm+8]
 test esi,esi
 jle 70f
 test edi,edi
 jle 70f
 mov eax,esi
 imul rax,rdi
 cmp rax,60000000
 ja 70f
 mov [rip+shot_w],esi
 mov [rip+shot_h],edi
 shl rax,2
 inv VirtualAlloc,0,rax,0x3000,4
 mov [rip+shot_px],rax
 test rax,rax
 jz 70f
 xorps xmm0,xmm0
 movups [rbp+_bi],xmm0
 movups [rbp+_bi+16],xmm0
 mov qword ptr [rbp+_bi+32],0
 mov dword ptr [rbp+_bi],40
 mov [rbp+_bi+4],esi
 mov eax,edi
 neg eax
 mov [rbp+_bi+8],eax
 mov dword ptr [rbp+_bi+12],0x200001
 inv GetDC,0
 mov r13,rax
 inv GetDIBits,r13,r12,0,rdi,[rip+shot_px],_bi,0
 mov r14d,eax
 inv ReleaseDC,0,r13
 inv CloseClipboard
 test r14d,r14d
 jz 80f
 mov ecx,esi               # no transparency in it
 imul ecx,edi
 mov rdx,[rip+shot_px]
1: or dword ptr [rdx],0xFF000000
 add rdx,4
 dec ecx
 jnz 1b
 # its place: the middle of the page, as large as on the screen but inside the page
 cvtsi2sd xmm0,esi
 cvtsi2sd xmm1,edi
 cvtsi2sd xmm2,dword ptr [rip+dpi]
 movsd xmm3,[rip+c_sh96]
 divsd xmm3,xmm2
 mulsd xmm0,xmm3
 mulsd xmm1,xmm3
 mov rax,[rip+pgw]
 cvtss2sd xmm4,dword ptr [rax+rbx*4]
 mov rax,[rip+pgh]
 cvtss2sd xmm5,dword ptr [rax+rbx*4]
 movapd xmm2,xmm4          # how far it may be shrunk: 80 % of the page
 mulsd xmm2,[rip+c_shmin]
 divsd xmm2,xmm0
 movapd xmm3,xmm5
 mulsd xmm3,[rip+c_shmin]
 divsd xmm3,xmm1
 minsd xmm2,xmm3
 minsd xmm2,[rip+c1]
 mulsd xmm0,xmm2
 mulsd xmm1,xmm2
 movsd [rbp+_box+16],xmm0
 movsd [rbp+_box+24],xmm1
 subsd xmm4,xmm0
 mulsd xmm4,[rip+c_shhalf]
 movsd [rbp+_box],xmm4
 subsd xmm5,xmm1
 mulsd xmm5,[rip+c_shhalf]
 movsd [rbp+_box+8],xmm5
 # the stamp's code writes it: the stamp steps aside meanwhile
 lea rdi,[rip+shot_save]
 mov rax,[rip+st_src]
 mov [rdi],rax
 .irp p,st_w,st_h,st_ok,st_bg,st_tone,sl_cur
 mov eax,[rip+\p]
 .ifc \p,st_w
 mov [rdi+8],eax
 .endif
 .ifc \p,st_h
 mov [rdi+12],eax
 .endif
 .ifc \p,st_ok
 mov [rdi+16],eax
 .endif
 .ifc \p,st_bg
 mov [rdi+20],eax
 .endif
 .ifc \p,st_tone
 mov [rdi+24],eax
 .endif
 .ifc \p,sl_cur
 mov [rdi+28],eax
 .endif
 .endr
 mov rax,[rip+shot_px]
 mov [rip+st_src],rax
 mov eax,[rip+shot_w]
 mov [rip+st_w],eax
 mov eax,[rip+shot_h]
 mov [rip+st_h],eax
 mov dword ptr [rip+st_ok],1
 mov dword ptr [rip+st_bg],0
 mov dword ptr [rip+st_tone],0
 mov dword ptr [rip+sl_cur],-1
 call st_process
 mov dword ptr [rip+st_rn],0
 xor r14d,r14d
 call st_zdata
 test eax,eax
 jz 2f
 lea rax,[rip+ed_stamp]
 lea rcx,[rbp+_box]
 call do_edit
 mov r14d,eax
2: mov dword ptr [rip+st_rn],0
 lea rdi,[rip+shot_save]
 mov rax,[rdi]
 mov [rip+st_src],rax
 mov eax,[rdi+8]
 mov [rip+st_w],eax
 mov eax,[rdi+12]
 mov [rip+st_h],eax
 mov eax,[rdi+16]
 mov [rip+st_ok],eax
 mov eax,[rdi+20]
 mov [rip+st_bg],eax
 mov eax,[rdi+24]
 mov [rip+st_tone],eax
 mov eax,[rdi+28]
 mov [rip+sl_cur],eax
 mov dword ptr [rip+st_zok],0
 mov dword ptr [rip+st_vok],0
 call st_process           # (nothing when there was no stamp)
 call shot_drop
 test r14d,r14d
 jz 90f
 call pk_clear
 mov dword ptr [rip+mode],M_HAND # chosen, ready to be moved and sized
 mov [rip+ob_selpg],ebx
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_sellast],1
 call ob_fresh
 call redraw
90: mov eax,1
 LEAVE_
70: call CloseClipboard
80: STR rcx,"클립보드의 그림을 읽지 못했습니다."
 call message
 jmp 90b
99: xor eax,eax
 LEAVE_

# ---- go to page -----------------------------------------------------------------------------
PROC goto_dialog           # Ctrl+G
 inv DialogBoxIndirectParamW,[rip+hinst],+dlg_goto,[rip+hwnd],+goto_proc,0
 test eax,eax              # 0: given up, or -1: it did not open
 jle 9f
 dec eax
 inv goto_page,rax
9: LEAVE_
PROC goto_proc
 mov rbx,rcx
 cmp edx,0x110
 je 1f
 cmp edx,0x111
 je 3f
8: xor eax,eax
 LEAVE_
1: STR rcx,"쪽 번호로 이동"
 call u8w
 inv SetWindowTextW,rbx,rax
 STR rcx,"쪽 번호 (1 – %u)"
 call u8w
 inv wsprintfW,+statbuf,rax,"dword ptr [rip+npages]"
 inv SetDlgItemTextW,rbx,201,+statbuf
 STR rcx,"이동"
 call u8w
 inv SetDlgItemTextW,rbx,1,rax
 STR rcx,"취소"
 call u8w
 inv SetDlgItemTextW,rbx,2,rax
 mov eax,1
 LEAVE_
3: movzx eax,r8w
 cmp eax,2
 je 5f
 cmp eax,1
 jne 8b
 inv GetDlgItemTextW,rbx,202,+statbuf,10
 lea rdx,[rip+statbuf]
 xor esi,esi
4: movzx eax,word ptr [rdx]
 sub eax,'0'
 cmp eax,9
 ja 41f
 imul esi,esi,10
 add esi,eax
 add rdx,2
 jmp 4b
41: test esi,esi           # nothing typed: it stays open
 jz 8b
 cmp esi,[rip+npages]
 cmova esi,[rip+npages]
 inv EndDialog,rbx,rsi
 mov eax,1
 LEAVE_
5: inv EndDialog,rbx,0
 mov eax,1
 LEAVE_

# ---- the shortcuts ---------------------------------------------------------------------------
PROC hk_open,176           # F1: the list, or away with it
 LOC _wc,0
 LOC _mi,80
 LOC _rc,120
 mov rcx,[rip+hk_hwnd]
 test rcx,rcx
 jz 1f
 call DestroyWindow
 LEAVE_
1: cmp dword ptr [rip+hk_cls],0
 jne 2f
 mov dword ptr [rip+hk_cls],1
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 lea rax,[rip+hk_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 inv LoadCursorW,0,32512
 mov [rbp+_wc+40],rax
 STR rcx,"InkKeys"
 call u8w
 mov [rbp+_wc+64],rax
 inv RegisterClassExW,_wc
2: SCALE esi,760           # the size, and the middle of the window's screen
 SCALE edi,HK_COL*24+64
 inv GetAncestor,[rip+hwnd],2
 mov r12,rax
 inv GetWindowRect,r12,_rc
 mov r13d,[rbp+_rc]
 add r13d,[rbp+_rc+8]
 sub r13d,esi
 sar r13d,1
 mov r14d,[rbp+_rc+4]
 add r14d,[rbp+_rc+12]
 sub r14d,edi
 sar r14d,1
 mov eax,[rbp+_rc]
 mov ecx,[rbp+_rc+4]
 shl rcx,32
 or rax,rcx
 mov dword ptr [rbp+_mi],40
 inv MonitorFromPoint,rax,2
 inv GetMonitorInfoW,rax,_mi
 test eax,eax
 jz 3f
 mov eax,[rbp+_mi+28]      # inside its work area
 sub eax,esi
 cmp r13d,eax
 cmovg r13d,eax
 cmp r13d,[rbp+_mi+20]
 cmovl r13d,[rbp+_mi+20]
 mov eax,[rbp+_mi+32]
 sub eax,edi
 cmp r14d,eax
 cmovg r14d,eax
 cmp r14d,[rbp+_mi+24]
 cmovl r14d,[rbp+_mi+24]
3: STR rcx,"InkKeys"
 call u8w
 mov rbx,rax
 STR rcx,"단축키"
 call u8w
 mov r15,rax
 inv CreateWindowExW,0x80,rbx,r15,0x90C80000,r13,r14,rsi,rdi,r12,0,[rip+hinst],0
 mov [rip+hk_hwnd],rax
 test rax,rax
 jz 9f
 inv SetFocus,rax
9: LEAVE_
PROC hk_proc,160
 LOC _ps,0
 LOC _rc,80
 LOC _cr,96
 LOC _d,112
 mov rbx,rcx
 cmp edx,2
 je 7f
 cmp edx,0x14
 je 8f
 cmp edx,0x0F
 je 1f
 cmp edx,0x100
 jne 6f
 cmp r8d,27
 je 5f
 cmp r8d,13
 je 5f
 cmp r8d,0x70
 jne 6f
5: inv DestroyWindow,rbx
 xor eax,eax
 LEAVE_
6: inv DefWindowProcW,rcx,rdx,r8,r9
 LEAVE_
7: mov qword ptr [rip+hk_hwnd],0
 inv SetFocus,[rip+hwnd]
 xor eax,eax
 LEAVE_
8: mov eax,1
 LEAVE_
1: inv BeginPaint,rbx,_ps
 mov r12,rax
 inv GetClientRect,rbx,_cr
 inv fill,r12,_cr,0xFFFFFF
 inv SetBkMode,r12,1
 inv SelectObject,r12,[rip+font_ui]
 lea rsi,[rip+hk_list]
 xor r13d,r13d             # row
2: cmp byte ptr [rsi],0xFF
 je 4f
 mov eax,r13d
 xor edx,edx
 mov ecx,HK_COL
 div ecx
 mov r14d,edx              # column eax, row in it edx
 imul eax,eax,372
 add eax,16
 call sc
 mov edi,eax
 imul eax,r14d,24
 add eax,8
 call sc
 mov [rbp+_rc+4],eax
 mov r8d,eax
 SCALE eax,24
 add eax,r8d
 mov [rbp+_rc+12],eax
 mov [rbp+_rc],edi
 SCALE eax,350
 add eax,edi
 mov [rbp+_rc+8],eax
 cmp byte ptr [rsi],0      # a heading: a line under it
 jne 3f
 inc rsi
 inv SetTextColor,r12,ACCENT
 inv u8w,rsi
 inv DrawTextW,r12,rax,~0,_rc,0x24
 mov eax,[rbp+_rc+12]
 dec eax
 mov [rbp+_rc+4],eax
 inv fill,r12,_rc,0xE0DCD8
 jmp 31f
3: inv SetTextColor,r12,0x3A3430
 inv u8w,rsi
 inv DrawTextW,r12,rax,~0,_rc,0x24
31: call asciz_next
 mov eax,[rbp+_rc+12]      # (a heading had one text only: its rectangle is a line now)
 sub eax,[rbp+_rc+4]
 cmp eax,2
 jbe 32f
 SCALE eax,128
 add [rbp+_rc],eax
 inv SetTextColor,r12,0x6A625C
 inv u8w,rsi
 inv DrawTextW,r12,rax,~0,_rc,0x24
 call asciz_next
32: inc r13d
 jmp 2b
4: inv EndPaint,rbx,_ps
 xor eax,eax
 LEAVE_
