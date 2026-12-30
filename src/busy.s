# ============================================================================
#  busy.s - work that takes long: the window goes on answering, and a small card tells what is
#  being done, how far it is, and lets the user give up where that is possible
#
#  bz_begin / bz_end   around a piece of work (they may lie inside each other). The card comes
#                      after BZ_SHOW ms, so short work shows nothing
#  bz_say              the next stage of it: another text, the bar from the start
#  bz_tick, BZ_BEAT    called again and again by the loops that do the work. Every BZ_EVERY ms the
#                      messages are looked at (Windows calls a window that does not do so for five
#                      seconds "not responding") and the card is drawn again
#  bz_wait, io_run     waiting for another thread in the same way; files are read and written on
#                      a thread of their own, a slow disk or network keeps nobody waiting
#
#  While bz_in is set wndproc takes no message that would touch the document (.Lwp_busy). What is
#  typed and clicked while the card is up is dropped.
# ============================================================================
.data
 .p2align 3
 .globl bz_wnd,bz_on,bz_in,bz_shown,bz_stop
bz_wnd: .quad 0
bz_t0: .quad 0
bz_last: .quad 0
bz_text: .quad 0           # UTF-8
bz_pos: .quad 0
bz_all: .quad 0            # 0 = nobody knows how much there is
bz_on: .long 0             # how many bz_begin are open
bz_lock: .long 0           # the one that holds text and bar, counted from 1
bz_flags: .long 0
bz_stop: .long 0           # given up
bz_in: .long 0             # the messages are being looked at
bz_shown: .long 0          # cards shown so far (the tests look at it)
bz_cls: .long 0
bz_cnt: .long 0
bz_btn: .long 0,0,0,0
 .p2align 3
 .globl io_h,io_size,io_buf,io_pos,io_all
io_path: .quad 0           # what the thread for files works on
io_to: .quad 0
io_h: .quad 0
io_size: .quad 0
io_buf: .quad 0
io_pos: .quad 0
io_all: .quad 0
io_t: .quad 0              # when the last piece was done
io_piece: .long 0          # bytes of the next one
io_test: .long 0           # ms to wait after each piece (INKPDF_SLOWIO, for the tests); -1 = not asked yet
.section .rdata,"dr"
 .p2align 2
bz_rng: .long 0xA0,0xAD,0x200,0x20E,0x100,0x109 # the keys last
.text
# bz_begin: rcx = text, edx = BZ_* flags
PROC bz_begin
 mov rsi,rcx
 mov edi,edx
 cmp dword ptr [rip+bz_on],0
 jne 2f
 call GetTickCount64
 mov [rip+bz_t0],rax
 mov [rip+bz_last],rax
 mov [rip+bz_flags],edi
 mov dword ptr [rip+bz_stop],0
 mov dword ptr [rip+bz_lock],0
2: inc dword ptr [rip+bz_on]
 mov rcx,rsi
 call bz_say
 test edi,BZ_LOCK
 jz 9f
 cmp dword ptr [rip+bz_lock],0
 jne 9f
 mov eax,[rip+bz_on]
 mov [rip+bz_lock],eax
9: LEAVE_
bz_say:                    # rcx = text of the next stage
 cmp dword ptr [rip+bz_lock],0
 jne 2f
 mov [rip+bz_text],rcx
 xor eax,eax
 mov [rip+bz_pos],rax
 mov [rip+bz_all],rax
2: ret
PROC bz_end                # rax is kept
 mov rbx,rax
 mov eax,[rip+bz_on]
 test eax,eax
 jz 9f
 cmp eax,[rip+bz_lock]
 jne 2f
 mov dword ptr [rip+bz_lock],0
2: dec dword ptr [rip+bz_on]
 jnz 9f
 call bz_close
9: mov rax,rbx
 LEAVE_
PROC bz_reset              # from the message loop: nothing is being done
 cmp dword ptr [rip+bz_on],0
 je 9f
 mov dword ptr [rip+bz_on],0
 call bz_close
9: LEAVE_
PROC bz_close              # the card goes (it comes back when the work goes on for long)
 mov rcx,[rip+bz_wnd]
 test rcx,rcx
 jz 9f
 mov qword ptr [rip+bz_wnd],0
 call DestroyWindow
 cmp dword ptr [rip+space_on],0 # Space was let go meanwhile
 je 9f
 inv GetAsyncKeyState,0x20
 test ax,ax
 js 9f
 inv PostMessageW,[rip+hwnd],0x101,0x20,0
9: LEAVE_
PROC bz_again              # after a question to the user: the time counts from here
 call GetTickCount64
 mov [rip+bz_t0],rax
 mov [rip+bz_last],rax
 LEAVE_
# bz_tick: rcx = done, rdx = of how much (0 = not known) -> eax = 0 when the user gave up
bz_tick:
 cmp dword ptr [rip+bz_lock],0
 jne bz_go
# bz_step: the same, from the work that holds the bar
bz_step:
 mov eax,dword ptr gs:[0x48]
 cmp eax,[rip+uithread]
 jne 9f
 mov [rip+bz_pos],rcx
 mov [rip+bz_all],rdx
 jmp bz_go
9: mov eax,1
 ret
PROC bz_go,48
 LOC _msg,0
 mov eax,dword ptr gs:[0x48]
 cmp eax,[rip+uithread]
 jne .Lbg_on
 cmp dword ptr [rip+bz_in],0
 jne .Lbg_on
 call GetTickCount64
 mov rcx,rax
 sub rcx,[rip+bz_last]
 cmp rcx,BZ_EVERY
 jb .Lbg_ret
 mov [rip+bz_last],rax
 mov rdi,rax
 mov dword ptr [rip+bz_in],1 # the whole queue is looked at, nothing taken: only this counts as answering,
 inv PeekMessageW,_msg,0,0,0,0 #  a look at one window or one kind of message does not
 mov dword ptr [rip+bz_in],0
 mov rax,rdi
 mov rbx,[rip+jb_wnd]      # printing, converting: their own window
 test rbx,rbx
 jz 2f
 mov dword ptr [rip+bz_in],1
1: inv PeekMessageW,_msg,rbx,0,0,1
 test eax,eax
 jz .Lbg_out
 inv IsDialogMessageW,rbx,_msg
 test eax,eax
 jnz 1b
 inv TranslateMessage,_msg
 inv DispatchMessageW,_msg
 jmp 1b
2: cmp dword ptr [rip+bz_on],0
 je 3f
 cmp qword ptr [rip+bz_wnd],0
 jne 25f
 sub rax,[rip+bz_t0]
 cmp rax,BZ_SHOW
 jb 3f
 call bz_open
25: mov rcx,[rip+bz_wnd]
 test rcx,rcx
 jz 3f
 inv RedrawWindow,rcx,0,0,0x101 # INVALIDATE UPDATENOW
3: mov dword ptr [rip+bz_in],1
 lea r12,[rip+bz_rng]
 mov r13d,3
 test dword ptr [rip+bz_flags],BZ_KEYS
 jz 4f
 dec r13d
 cmp dword ptr [rip+bz_on],0
 je 4f
 inv PeekMessageW,_msg,0,0x100,0x100,0 # a key pressed: it stays, but for Esc
 test eax,eax
 jz 4f
 mov dword ptr [rip+bz_stop],1
 cmp dword ptr [rbp+_msg+16],27
 jne 4f
 inv PeekMessageW,_msg,0,0x100,0x100,1
4: cmp qword ptr [rip+bz_wnd],0
 je .Lbg_out
5: inv PeekMessageW,_msg,0,"dword ptr [r12]","dword ptr [r12+4]",1
 test eax,eax
 jnz 6f
 add r12,8
 dec r13d
 jnz 5b
 jmp .Lbg_out
6: test dword ptr [rip+bz_flags],BZ_CAN
 jz 5b
 mov eax,[rbp+_msg+8]
 cmp eax,0x100
 jne 7f
 cmp dword ptr [rbp+_msg+16],27
 jne 5b
 mov dword ptr [rip+bz_stop],1
 jmp 5b
7: cmp eax,0x201
 jne 5b
 mov rax,[rbp+_msg]
 cmp rax,[rip+bz_wnd]
 jne 5b
 movsx ecx,word ptr [rbp+_msg+24]
 movsx edx,word ptr [rbp+_msg+26]
 lea r8,[rip+bz_btn]
 cmp ecx,[r8]
 jl 5b
 cmp edx,[r8+4]
 jl 5b
 cmp ecx,[r8+8]
 jge 5b
 cmp edx,[r8+12]
 jge 5b
 mov dword ptr [rip+bz_stop],1
 jmp 5b
.Lbg_out:
 mov dword ptr [rip+bz_in],0
.Lbg_ret:
 mov eax,1
 sub eax,[rip+bz_stop]
 LEAVE_
.Lbg_on:
 mov eax,1
 LEAVE_
bz_beat:                   # from BZ_BEAT, in the middle of anything: every register is kept
 pushfq
 .irp r,rax,rcx,rdx,r8,r9,r10,r11,rbp
 push \r
 .endr
 mov rbp,rsp
 sub rsp,0x90
 and rsp,-16
 .irp n,0,1,2,3,4,5
 movups [rsp+0x20+\n*16],xmm\n
 .endr
 mov dword ptr [rip+bz_cnt],1024
 call bz_go
 .irp n,0,1,2,3,4,5
 movups xmm\n,[rsp+0x20+\n*16]
 .endr
 mov rsp,rbp
 .irp r,rbp,r11,r10,r9,r8,rdx,rcx,rax
 pop \r
 .endr
 popfq
 ret

# ---- the card -------------------------------------------------------------------------------
PROC bz_open,96
 LOC _wc,0
 LOC _rc,80
 inv IsWindowVisible,[rip+hwnd]
 test eax,eax
 jz 9f
 inv GetAncestor,[rip+hwnd],2
 mov r15,rax
 inv IsIconic,r15
 test eax,eax
 jnz 9f
 cmp dword ptr [rip+npages],0 # opening: the window without the list of files
 jne 1f
 inv RedrawWindow,[rip+hwnd],0,0,0x101
1: STR rcx,"InkBusyCard"
 call u8w
 mov r14,rax
 cmp dword ptr [rip+bz_cls],0
 jne 2f
 mov dword ptr [rip+bz_cls],1
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 mov dword ptr [rbp+_wc+4],0x20000 # CS_DROPSHADOW
 lea rax,[rip+bz_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 mov [rbp+_wc+64],r14
 inv LoadCursorW,0,32512
 mov [rbp+_wc+40],rax
 inv RegisterClassExW,_wc
2: inv GetWindowRect,[rip+hwnd],_rc
 SCALE esi,340
 SCALE edi,84
 test dword ptr [rip+bz_flags],BZ_CAN
 jz 3f
 SCALE edi,122
 SCALE eax,14              # its button, at the right
 mov ecx,esi
 sub ecx,eax
 mov edx,edi
 sub edx,eax
 lea r8,[rip+bz_btn]
 mov [r8+8],ecx
 mov [r8+12],edx
 SCALE eax,76
 sub ecx,eax
 mov [r8],ecx
 SCALE eax,30
 sub edx,eax
 mov [r8+4],edx
3: mov r12d,[rbp+_rc]      # in the middle of the window
 add r12d,[rbp+_rc+8]
 sub r12d,esi
 sar r12d,1
 mov r13d,[rbp+_rc+4]
 add r13d,[rbp+_rc+12]
 sub r13d,edi
 sar r13d,1
 inv CreateWindowExW,0x08000080,r14,0,0x80000000,r12,r13,rsi,rdi,r15,0,[rip+hinst],0 # NOACTIVATE TOOLWINDOW, POPUP
 mov [rip+bz_wnd],rax
 test rax,rax
 jz 9f
 mov rbx,rax
 inc dword ptr [rip+bz_shown]
 inv ShowWindow,rbx,4      # SHOWNOACTIVATE
9: LEAVE_
PROC bz_proc,96
 LOC _ps,0
 mov rbx,rcx
 cmp edx,0xF
 jne 2f
 inv BeginPaint,rbx,_ps
 inv bz_paint,rax,rbx
 inv EndPaint,rbx,_ps
 xor eax,eax
 LEAVE_
2: mov eax,1
 cmp edx,0x14
 je 9f
 mov eax,3                 # MA_NOACTIVATE
 cmp edx,0x21
 je 9f
 call DefWindowProcW
9: LEAVE_
bz_mille:                  # -> eax = how far, thousandths; -1 = not known
 mov rcx,[rip+bz_all]
 mov eax,-1
 test rcx,rcx
 jle 2f
 mov rax,[rip+bz_pos]
 mov edx,1000
 mul rdx
 div rcx
 mov ecx,1000
 cmp rax,rcx
 cmova rax,rcx
2: ret
PROC bz_paint,96           # rcx = dc, rdx = window
 LOC _rc,0
 LOC _r2,16
 LOC _dc,32
 LOC _bmp,40
 LOC _old,48
 LOC _w,56
 LOC _h,64
 mov [rbp+_dc],rcx
 inv GetClientRect,rdx,_rc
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
 inv fill,r12,_rc,0xB8B0A8 # frame, paper
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFFFFFF
 inv SelectObject,r12,[rip+font_ui]
 SCALE eax,18
 mov [rbp+_rc],eax
 mov ecx,[rbp+_w]
 sub ecx,eax
 mov [rbp+_rc+8],ecx
 SCALE eax,16
 mov [rbp+_rc+4],eax
 SCALE eax,40
 mov [rbp+_rc+12],eax
 inv SetTextColor,r12,0x3A3430
 mov rcx,[rip+bz_text]
 test rcx,rcx
 jz 2f
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x8024 # VCENTER SINGLELINE END_ELLIPSIS
2: call bz_mille
 mov r14d,eax
 test eax,eax
 js 3f
 xor edx,edx
 mov ecx,10
 div ecx
 mov esi,eax
 STR rcx,"%u%%"
 call u8w
 lea rcx,[rbp+_r2]         # (not statbuf: the work may be using it)
 inv wsprintfW,rcx,rax,rsi
 inv SetTextColor,r12,ACCENT
 inv DrawTextW,r12,_r2,~0,_rc,0x26
3: SCALE eax,52
 mov [rbp+_rc+4],eax
 SCALE eax,59
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xEAE5E1 # the groove
 movups xmm0,[rbp+_rc]
 movups [rbp+_r2],xmm0
 mov ebx,[rbp+_rc+8]
 sub ebx,[rbp+_rc]
 test r14d,r14d
 js 4f
 mov eax,r14d
 imul eax,ebx
 xor edx,edx
 mov ecx,1000
 div ecx
 add eax,[rbp+_rc]
 mov [rbp+_r2+8],eax
 jmp 5f
4: call GetTickCount       # nobody knows how long: a piece that runs along
 xor edx,edx
 mov ecx,1300
 div ecx
 mov eax,edx
 imul eax,ebx
 xor edx,edx
 div ecx
 mov ecx,ebx
 shr ecx,2
 add eax,[rbp+_rc]
 mov [rbp+_r2],eax
 add eax,ecx
 mov ecx,[rbp+_rc+8]
 cmp eax,ecx
 cmovg eax,ecx
 mov [rbp+_r2+8],eax
5: inv fill,r12,_r2,ACCENT
 test dword ptr [rip+bz_flags],BZ_CAN
 jz 6f
 movups xmm0,[rip+bz_btn]
 movups [rbp+_rc],xmm0
 inv fill,r12,_rc,0xC8C0B8
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 mov r8d,0xFFFFFF
 mov eax,0xEAE5E1
 cmp dword ptr [rip+bz_stop],0 # pressed
 cmovne r8d,eax
 inv fill,r12,_rc,r8
 STR rcx,"취소"
 call u8w
 mov rsi,rax
 inv SetTextColor,r12,0x3A3430
 inv DrawTextW,r12,rsi,~0,_rc,0x25
6: inv BitBlt,[rbp+_dc],0,0,"dword ptr [rbp+_w]","dword ptr [rbp+_h]",r12,0,0,0xCC0020
 inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_bmp]
 inv DeleteDC,r12
 LEAVE_

# ---- waiting for another thread ---------------------------------------------------------------
# bz_wait: rcx = event, rdx = where how far it is stands, all of it behind (two quads), or 0;
#  r8d = most ms to wait, 0 = any time -> eax = 0 when it came
PROC bz_wait
 mov rbx,rcx
 mov rsi,rdx
 mov r12d,r8d
 call GetTickCount64
 mov r13,rax
2: inv WaitForSingleObject,rbx,15
 cmp eax,258               # WAIT_TIMEOUT
 jne 9f
 test rsi,rsi
 jz 3f
 inv bz_tick,[rsi],[rsi+8]
 jmp 4f
3: call bz_go
4: test r12d,r12d
 jz 2b
 call GetTickCount64
 sub rax,r13
 cmp rax,r12
 jb 2b
 mov eax,258
9: LEAVE_

# ---- files ----------------------------------------------------------------------------------
# io_run: rcx = one of the routines below, run on a thread -> eax = what it gives. When the work
#  is given up (BZ_CAN) what the thread waits for is broken off
PROC io_run,16
 LOC _rc,0
 mov rsi,rcx
 mov qword ptr [rip+io_pos],0
 mov dword ptr [rip+io_piece],0x100000
 call GetTickCount64
 mov [rip+io_t],rax
 cmp dword ptr [rip+io_test],0
 jne 1f
 mov dword ptr [rip+io_test],-1
 STR rcx,"INKPDF_SLOWIO"
 call u8w
 inv GetEnvironmentVariableW,rax,_rc,8
 test eax,eax
 jz 1f
 movzx eax,word ptr [rbp+_rc]
 sub eax,'0'
 imul eax,eax,100
 mov [rip+io_test],eax
1: inv CreateThread,0,0,rsi,0,0,0
 mov rbx,rax
 test rax,rax
 jnz 2f
 xor ecx,ecx
 call rsi
 LEAVE_
2: inv WaitForSingleObject,rbx,15
 cmp eax,258
 jne 4f
 inv bz_tick,[rip+io_pos],[rip+io_all]
 test eax,eax
 jnz 2b
 test dword ptr [rip+bz_flags],BZ_CAN
 jz 2b
 inv CancelSynchronousIo,rbx
 jmp 2b
4: mov dword ptr [rbp+_rc],0
 inv GetExitCodeThread,rbx,_rc
 inv CloseHandle,rbx
 mov eax,[rbp+_rc]
 LEAVE_
PROC io_open               # (thread) io_path -> io_h, io_size; 1 = opened
 mov qword ptr [rip+io_all],0
 inv CreateFileW,[rip+io_path],0x80000000,7,0,3,0x08000000,0
 mov [rip+io_h],rax
 cmp rax,-1
 je 8f
 inv GetFileSizeEx,rax,+io_size
 test eax,eax
 jnz 9f
 inv CloseHandle,[rip+io_h]
8: xor eax,eax
 LEAVE_
9: mov eax,1
 LEAVE_
PROC io_read,16            # (thread) io_all bytes from io_h to io_buf; 1 = all of them. The file is closed
 LOC _got,0
2: mov rsi,[rip+io_all]
 sub rsi,[rip+io_pos]
 jz 8f
 cmp dword ptr [rip+bz_stop],0 # (between two pieces nothing can be broken off)
 jne 7f
 mov eax,[rip+io_piece]
 cmp rsi,rax
 cmova rsi,rax
 mov rdx,[rip+io_buf]
 add rdx,[rip+io_pos]
 inv ReadFile,[rip+io_h],rdx,rsi,_got,0
 test eax,eax
 jz 7f
 mov eax,[rbp+_got]
 test eax,eax
 jz 7f
 add [rip+io_pos],rax
 call io_pace
 jmp 2b
7: inv CloseHandle,[rip+io_h]
 xor eax,eax
 LEAVE_
8: inv CloseHandle,[rip+io_h]
 mov eax,1
 LEAVE_
PROC io_write,16           # (thread) io_all bytes at io_buf to a new file io_path, which becomes io_to
 LOC _got,0
 inv CreateFileW,[rip+io_path],0x40000000,0,0,2,0x80,0
 cmp rax,-1
 je 8f
 mov r12,rax
2: mov rsi,[rip+io_all]
 sub rsi,[rip+io_pos]
 jz 3f
 mov eax,[rip+io_piece]
 cmp rsi,rax
 cmova rsi,rax
 mov rdx,[rip+io_buf]
 add rdx,[rip+io_pos]
 inv WriteFile,r12,rdx,rsi,_got,0
 test eax,eax
 jz 6f
 mov eax,[rbp+_got]
 cmp rax,rsi
 jne 6f
 add [rip+io_pos],rax
 call io_pace
 jmp 2b
3: mov rbx,[rip+io_to]
 test rbx,rbx
 jz 4f
 inv FlushFileBuffers,r12
4: inv CloseHandle,r12
 test rbx,rbx
 jz 5f
 inv MoveFileExW,[rip+io_path],rbx,9 # replace, write-through
 test eax,eax
 jz 7f
5: mov eax,1
 LEAVE_
6: inv CloseHandle,r12
7: inv DeleteFileW,[rip+io_path]
8: xor eax,eax
 LEAVE_
PROC io_attr               # (thread) the attributes of io_path, -1 = not there
 mov qword ptr [rip+io_all],0
 inv GetFileAttributesW,[rip+io_path]
 LEAVE_
PROC io_pace               # the next piece: larger while it goes fast (a disk likes that), smaller when it
 mov ecx,[rip+io_test]     #  is slow, so that the bar moves and giving up is heard
 test ecx,ecx
 jle 2f
 call Sleep
 LEAVE_
2: call GetTickCount64
 mov rcx,rax
 xchg rax,[rip+io_t]
 sub rcx,rax
 mov eax,[rip+io_piece]
 lea edx,[rax+rax]
 cmp rcx,150
 jb 3f
 mov edx,eax
 cmp rcx,600
 jb 4f
 shr edx,1
3: cmp edx,0x40000
 jb 4f
 cmp edx,0x4000000
 ja 4f
 mov [rip+io_piece],edx
4: LEAVE_
# io_save: rcx = path, rdx = what the file is called in the end, or 0: the document written there -> eax = 1
PROC io_save
 mov [rip+io_path],rcx
 mov [rip+io_to],rdx
 mov rax,[rip+docbuf]
 mov [rip+io_buf],rax
 mov rax,[rip+doclen]
 mov [rip+io_all],rax
 STR rcx,"파일을 쓰는 중"
 inv bz_begin,rcx,0
 inv io_run,+io_write
 call bz_end
 LEAVE_
