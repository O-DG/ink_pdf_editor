# ============================================================================
#  upcard.s - the update card: a small window in the lower right corner of the main one.
#  It tells of a new version, shows how far the download is, and what came of it. It asks
#  nothing by force: the document stays usable, and the keyboard focus stays where it is.
# ============================================================================
.set UC_NONE,0
.set UC_CHECK,1            # asking for the newest version
.set UC_LATEST,2           # this is it
.set UC_NEW,3              # there is a newer one
.set UC_LOAD,4             # downloading
.set UC_DONE,5             # replaced: start again?
.set UC_NOCHECK,6          # could not ask
.set UC_NOSWAP,7           # could not replace the file
.set UC_NOLOAD,8           # could not download
.set UC_RATE,9             # an hour of use: a star on GitHub? (rate.s)

.section .rdata,"dr"
 .p2align 3
uc_text:                   # title (%s new version), detail (%s this version), buttons
 .quad 0,0,0,0
 .quad uct1,ucd1,0,ucb_close
 .quad uct2,ucd1,0,ucb_close
 .quad uct3,ucd3,ucb_go,ucb_later
 .quad uct4,0,0,ucb_cancel
 .quad uct5,ucd5,ucb_restart,ucb_later
 .quad uct6,ucd6,ucb_retry,ucb_close
 .quad uct7,ucd7,ucb_retry,ucb_close
 .quad uct8,ucd6,ucb_retry,ucb_close
 .quad uct9,ucd9,ucb_rate,ucb_later
uct1: .asciz "새 버전을 확인하는 중"
uct2: .asciz "최신 버전을 사용하고 있습니다"
uct3: .asciz "새 버전 %s 업데이트가 있습니다"
uct4: .asciz "새 버전 %s 받는 중"
uct5: .asciz "%s 버전으로 업데이트했습니다"
uct6: .asciz "새 버전을 확인하지 못했습니다"
uct7: .asciz "프로그램 파일을 바꾸지 못했습니다"
uct8: .asciz "업데이트를 받지 못했습니다"
uct9: .asciz "INK PDF가 도움이 되셨나요?"
ucd1: .asciz "현재 버전 %s"
ucd3: .asciz "현재 버전 %s"
ucd5: .asciz "다시 시작하면 새 버전으로 열립니다."
ucd6: .asciz "인터넷 연결을 확인하고 다시 시도하세요."
ucd7: .asciz "다른 INK PDF 창을 닫고 다시 시도하세요."
ucd9: .asciz "GitHub에서 별(★)로 평가해 주세요."
ucb_close: .asciz "닫기"
ucb_go: .asciz "지금 업데이트"
ucb_later: .asciz "나중에"
ucb_cancel: .asciz "취소"
ucb_restart: .asciz "지금 다시 시작"
ucb_retry: .asciz "다시 시도"
ucb_rate: .asciz "평가하러 가기"

.data
 .p2align 3
 .globl uc_hwnd,uc_state,uc_shown,uc_r1,uc_r2
uc_hwnd: .quad 0
uc_state: .long 0
uc_shown: .long 0          # the bar as drawn, thousandths: it runs after the bytes smoothly
uc_hot: .long 0            # button under the pointer
uc_cls: .long 0
uc_r1: .long 0,0,0,0       # the buttons
uc_r2: .long 0,0,0,0
.text

# uc_show: ecx = UC_*: the card in that state
PROC uc_show,80
 LOC _wc,0
 mov [rip+uc_state],ecx
 mov dword ptr [rip+uc_hot],0
 cmp ecx,UC_LOAD
 jne 1f
 mov dword ptr [rip+uc_shown],0
1: cmp dword ptr [rip+uc_cls],0
 jne 2f
 mov dword ptr [rip+uc_cls],1
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 lea rax,[rip+uc_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 STR rcx,"InkUpdateCard"
 call u8w
 mov [rbp+_wc+64],rax
 inv RegisterClassExW,_wc
2: cmp qword ptr [rip+uc_hwnd],0
 jne 3f
 STR rcx,"InkUpdateCard"
 call u8w
 mov r14,rax
 inv CreateWindowExW,0,r14,0,0x54000000,0,0,10,10,[rip+hwnd],102,[rip+hinst],0 # CHILD VISIBLE CLIPSIBLINGS
 mov [rip+uc_hwnd],rax
 test rax,rax
 jz 9f
3: call uc_place
 mov eax,[rip+uc_state]
 cmp eax,UC_CHECK
 je 4f
 cmp eax,UC_LOAD
 je 4f
 inv KillTimer,[rip+uc_hwnd],1
 jmp 5f
4: inv SetTimer,[rip+uc_hwnd],1,16,0
5: inv InvalidateRect,[rip+uc_hwnd],0,0
9: LEAVE_
PROC uc_hide
 mov rcx,[rip+uc_hwnd]
 mov dword ptr [rip+uc_state],UC_NONE
 test rcx,rcx
 jz 9f
 mov qword ptr [rip+uc_hwnd],0
 call DestroyWindow
9: LEAVE_
# uc_place: into the corner, above the panes; and where its buttons are
PROC uc_place,16
 LOC _rc,0
 cmp qword ptr [rip+uc_hwnd],0
 je 9f
 inv GetClientRect,[rip+hwnd],_rc
 cmp dword ptr [rbp+_rc+12],0
 je 9f                     # minimized
 SCALE esi,320
 SCALE edi,132
 SCALE r14d,20
 mov eax,[rbp+_rc+8]       # a narrow window: as wide as it can be
 sub eax,r14d
 sub eax,r14d
 cmp esi,eax
 cmovg esi,eax
 mov r12d,[rbp+_rc+8]
 sub r12d,esi
 sub r12d,r14d
 mov r13d,[rbp+_rc+12]
 sub r13d,edi
 sub r13d,r14d
 SCALE ebx,14              # the buttons from the right: the one that puts it away, the one that acts
 SCALE r14d,72
 SCALE r15d,30
 lea rdx,[rip+uc_r2]
 mov ecx,esi
 sub ecx,ebx
 mov [rdx+8],ecx
 sub ecx,r14d
 mov [rdx],ecx
 mov eax,edi
 sub eax,ebx
 mov [rdx+12],eax
 sub eax,r15d
 mov [rdx+4],eax
 mov r9d,eax
 SCALE r8d,8
 lea rdx,[rip+uc_r1]
 sub ecx,r8d
 mov [rdx+8],ecx
 SCALE r8d,112
 sub ecx,r8d
 mov [rdx],ecx
 mov [rdx+4],r9d
 add r9d,r15d
 mov [rdx+12],r9d
 inv SetWindowPos,[rip+uc_hwnd],0,r12,r13,rsi,rdi,0x10 # on top of its siblings, not activated
9: LEAVE_

PROC uc_proc,96            # rcx = hwnd, edx = msg, r8 = wParam, r9 = lParam
 LOC _ps,0
 mov rbx,rcx
 mov esi,edx
 mov r12,r8
 mov r13,r9
 cmp edx,0xF
 jne 2f
 inv BeginPaint,rbx,_ps
 inv uc_paint,rax
 inv EndPaint,rbx,_ps
 jmp 90f
2: cmp edx,0x14            # no background of its own: painted at once
 je 91f
 cmp edx,0x113
 jne 3f
 call uc_tick
 jmp 90f
3: cmp edx,0x202           # let go on a button
 jne 4f
 call .Luc_at
 inv uc_do,rax
 jmp 90f
4: cmp edx,0x200
 jne 5f
 call .Luc_at
 mov edi,eax
 cmp eax,[rip+uc_hot]
 je 41f
 mov [rip+uc_hot],eax
 inv InvalidateRect,rbx,0,0
41: mov edx,32512
 mov eax,32649             # a hand over the buttons
 test edi,edi
 cmovnz edx,eax
 inv LoadCursorW,0,rdx
 inv SetCursor,rax
 mov dword ptr [rbp+_ps],24
 mov dword ptr [rbp+_ps+4],2
 mov [rbp+_ps+8],rbx
 mov qword ptr [rbp+_ps+16],0
 inv TrackMouseEvent,_ps
 jmp 90f
5: cmp edx,0x2A3
 jne 6f
 mov dword ptr [rip+uc_hot],0
 inv InvalidateRect,rbx,0,0
 jmp 90f
6: cmp edx,0x20
 je 91f
 inv DefWindowProcW,rbx,rsi,r12,r13
 LEAVE_
90: xor eax,eax
 LEAVE_
91: mov eax,1
 LEAVE_
.Luc_at:                   # r13 = lParam -> eax = 1 the acting button, 2 the other, 0 none
 movsx ecx,r13w
 mov edx,r13d
 sar edx,16
 mov r8d,[rip+uc_state]
 shl r8d,5
 lea r9,[rip+uc_text]
 add r9,r8
 lea r10,[rip+uc_r1]
 xor eax,eax
.Luc_an:
 cmp qword ptr [r9+rax*8+16],0
 je .Luc_ax
 cmp ecx,[r10]
 jl .Luc_ax
 cmp ecx,[r10+8]
 jge .Luc_ax
 cmp edx,[r10+4]
 jl .Luc_ax
 cmp edx,[r10+12]
 jge .Luc_ax
 inc eax
 ret
.Luc_ax:
 lea r10,[rip+uc_r2]
 inc eax
 cmp eax,2
 jb .Luc_an
 xor eax,eax
 ret

# uc_tick: the bar runs on
PROC uc_tick
 cmp dword ptr [rip+uc_state],UC_LOAD
 jne 8f
 mov eax,1000
 cmp dword ptr [rip+upd_done],0
 jne 2f
 xor eax,eax
 mov ecx,[rip+upd_total]
 test ecx,ecx
 jz 2f
 mov eax,[rip+upd_got]
 mov edx,1000
 mul rdx
 div rcx
 mov ecx,1000
 cmp eax,ecx
 cmova eax,ecx
2: mov ecx,[rip+uc_shown]
 lea edx,[rcx+40]
 cmp eax,edx
 cmovg eax,edx
 cmp eax,ecx
 cmovl eax,ecx
 mov [rip+uc_shown],eax
 cmp dword ptr [rip+upd_done],0
 je 8f
 cmp ecx,1000              # it was seen full
 jb 8f
 inv uc_show,UC_DONE
 LEAVE_
8: inv InvalidateRect,[rip+uc_hwnd],0,0
 LEAVE_

PROC uc_do                 # ecx = button
 mov eax,[rip+uc_state]
 test ecx,ecx
 jz 9f
 cmp ecx,1
 je 3f
 cmp eax,UC_LOAD           # the other button: put away; a download is given up
 jne 2f
 cmp dword ptr [rip+upd_done],0
 jne 21f                   # too late: it is in place already
 mov dword ptr [rip+upd_cancel],1
2: call uc_hide
 LEAVE_
21: inv uc_show,UC_DONE
 LEAVE_
3: cmp eax,UC_DONE
 je 6f
 cmp eax,UC_NOCHECK
 je 5f
 cmp eax,UC_RATE
 je 7f
 call upd_start            # download, or once more
 LEAVE_
5: call upd_ask
 LEAVE_
6: call upd_restart
 LEAVE_
7: call rate_go
9: LEAVE_

# ---- drawing ------------------------------------------------------------------------------
PROC uc_paint,128          # rcx = dc
 LOC _rc,0
 LOC _r2,16
 LOC _dc,32
 LOC _bmp,40
 LOC _old,48
 LOC _font,56
 LOC _w,64
 LOC _h,72
 mov [rbp+_dc],rcx
 inv GetClientRect,[rip+uc_hwnd],_rc
 mov eax,[rbp+_rc+8]
 mov [rbp+_w],rax
 mov eax,[rbp+_rc+12]
 mov [rbp+_h],rax
 inv CreateCompatibleDC,[rbp+_dc]
 mov r12,rax
 inv CreateCompatibleBitmap,[rbp+_dc],"dword ptr [rbp+_w]","dword ptr [rbp+_h]"
 mov [rbp+_bmp],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 inv SetBkMode,r12,1
 inv fill,r12,_rc,0xB8B0A8 # frame, paper, a stripe on top
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFFFFFF
 SCALE eax,3
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,ACCENT
 mov r14d,[rip+uc_state]
 shl r14d,5
 lea rax,[rip+uc_text]
 add r14,rax
 cmp qword ptr [r14],0
 je .Luc_end
 STR rcx,"Malgun Gothic"   # the title
 call u8w
 mov rsi,rax
 SCALE edx,14
 inv mkfont,rsi,edx,700
 mov [rbp+_font],rax
 inv SelectObject,r12,rax
 SCALE eax,16
 mov [rbp+_rc],eax
 mov ecx,[rbp+_w]
 sub ecx,eax
 mov [rbp+_rc+8],ecx
 SCALE eax,13
 mov [rbp+_rc+4],eax
 SCALE eax,35
 mov [rbp+_rc+12],eax
 inv SetTextColor,r12,0x3A3430
 inv u8w,+upd_ver
 mov rsi,rax
 mov rcx,[r14]
 call u8w
 inv wsprintfW,+statbuf,rax,rsi
 inv DrawTextW,r12,+statbuf,~0,_rc,0x8024
 inv SelectObject,r12,[rip+font_ui]
 inv DeleteObject,[rbp+_font]
 SCALE eax,38              # what it says below
 mov [rbp+_rc+4],eax
 SCALE eax,56
 mov [rbp+_rc+12],eax
 inv SetTextColor,r12,0x7A726C
 mov rcx,[r14+8]
 test rcx,rcx
 jz .Luc_bytes
 call u8w
 mov rsi,rax
 inv u8w,+curver
 inv wsprintfW,+statbuf,rsi,rax
 inv DrawTextW,r12,+statbuf,~0,_rc,0x8024
 jmp .Luc_bar
.Luc_bytes:                # got / all KB, and how much of it
 mov esi,[rip+upd_got]
 add esi,1023
 shr esi,10
 mov edi,[rip+upd_total]
 add edi,1023
 shr edi,10
 STR rcx,"%u / %u KB"
 test edi,edi
 jnz .Luc_b2
 STR rcx,"%u KB"
.Luc_b2:
 call u8w
 inv wsprintfW,+statbuf,rax,rsi,rdi
 inv DrawTextW,r12,+statbuf,~0,_rc,0x24
 call .Luc_known
 jz .Luc_bar
 mov eax,[rip+uc_shown]
 xor edx,edx
 mov ecx,10
 div ecx
 mov esi,eax
 STR rcx,"%u%%"
 call u8w
 inv wsprintfW,+statbuf,rax,rsi
 inv SetTextColor,r12,ACCENT
 inv DrawTextW,r12,+statbuf,~0,_rc,0x26
.Luc_bar:
 mov eax,[rip+uc_state]
 cmp eax,UC_CHECK
 je .Luc_b3
 cmp eax,UC_LOAD
 je .Luc_b3
 cmp eax,UC_DONE
 jne .Luc_btns
.Luc_b3:
 SCALE eax,64
 mov [rbp+_rc+4],eax
 SCALE eax,70
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xEAE5E1 # the groove
 movups xmm0,[rbp+_rc]
 movups [rbp+_r2],xmm0
 mov ebx,[rbp+_rc+8]
 sub ebx,[rbp+_rc]         # its length
 cmp dword ptr [rip+uc_state],UC_DONE
 je .Luc_full
 cmp dword ptr [rip+uc_state],UC_CHECK
 je .Luc_run
 call .Luc_known
 jz .Luc_run
 mov eax,[rip+uc_shown]
 imul eax,ebx
 xor edx,edx
 mov ecx,1000
 div ecx
 add eax,[rbp+_rc]
 mov [rbp+_r2+8],eax
.Luc_full:
 inv fill,r12,_r2,ACCENT
 jmp .Luc_btns
.Luc_run:                  # nobody knows how long: a piece that runs along
 inv GetTickCount
 xor edx,edx
 mov ecx,1300
 div ecx
 mov eax,edx
 imul eax,ebx
 xor edx,edx
 div ecx
 mov ecx,ebx
 shr ecx,2
 mov esi,eax
 add esi,[rbp+_rc]
 mov [rbp+_r2],esi
 add esi,ecx
 cmp esi,[rbp+_rc+8]
 cmovg esi,[rbp+_rc+8]
 mov [rbp+_r2+8],esi
 inv fill,r12,_r2,ACCENT
.Luc_btns:
 mov ebx,1
.Luc_bn:
 mov rdi,[r14+rbx*8+8]
 test rdi,rdi
 jz .Luc_bx
 lea rax,[rip+uc_r1]
 cmp ebx,1
 je .Luc_bm
 lea rax,[rip+uc_r2]
.Luc_bm:
 movups xmm0,[rax]
 movups [rbp+_r2],xmm0
 mov esi,0xFFFFFF          # its words
 mov r8d,ACCENT
 cmp ebx,1
 je .Luc_bp
 mov esi,0x3A3430
 mov r8d,0xF1EEEB
.Luc_bp:
 cmp ebx,[rip+uc_hot]
 jne .Luc_bq
 mov eax,r8d               # darker under the pointer
 shr eax,3
 and eax,0x1F1F1F
 sub r8d,eax
.Luc_bq:
 inv fill,r12,_r2,r8
 inv SetTextColor,r12,rsi
 inv u8w,rdi
 inv DrawTextW,r12,rax,~0,_r2,0x25
.Luc_bx:
 inc ebx
 cmp ebx,2
 jbe .Luc_bn
.Luc_end:
 inv BitBlt,[rbp+_dc],0,0,"dword ptr [rbp+_w]","dword ptr [rbp+_h]",r12,0,0,0xCC0020
 inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_bmp]
 inv DeleteDC,r12
 LEAVE_
.Luc_known:                # nz when the length of the download is known (or it is done)
 mov eax,[rip+upd_total]
 or eax,[rip+upd_done]
 ret
