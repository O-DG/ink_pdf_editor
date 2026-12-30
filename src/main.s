# ============================================================================
#  main.s - entry point, window procedure, painting, navigation, editing tools
# ============================================================================
.set M_HAND,10
.set M_TEXT,11
.set M_PEN,12
.set M_HIGH,13
.set M_STAMP,14
.set M_CAP,16               # pictures of a part of the page (capture.s)
.set M_MASK,15              # covers what is private: a black box, made final (mask.s)
.set CUR_OPEN,1            # the hands (hands.s), beside the numbers of the system's pointers
.set CUR_SHUT,2
.set D_NONE,0
.set D_PAN,1
.set D_PEN,2
.set D_THUMB,3
.set D_HIGH,4
.set D_PTHUMB,5            # panel: scroll thumb, pressed page, pages on the move
.set D_PRESS,6
.set D_PAGES,7
.set D_ROW,8               # merge list
.set D_BAR,9               # toolbar held: click or swipe
.set D_STAMP,10            # stamp pressed: click or box
.set D_TAB,11              # a tab held: click, new place, or away
.set D_OBJ,12              # an object held (select.s): moved or resized
.set D_BAND,14             # a box drawn on an empty place (pick.s)

.globl start
PROC start,128
 LOC _wc,0
 LOC _msg,80
 mov eax,dword ptr gs:[0x48]
 mov [rip+uithread],eax
 inv AddVectoredExceptionHandler,1,+veh
 inv SetProcessDpiAwarenessContext,~3
 inv CoInitializeEx,0,2
 inv GetModuleHandleW,0
 mov [rip+hinst],rax
 call lang_init
 inv GetCommandLineW       # setup or removal instead of the viewer?
 lea rdx,[rbp+_wc]
 inv CommandLineToArgvW,rax,rdx
 test rax,rax
 jz 15f
 inv setup_main,rax,"dword ptr [rbp+_wc]"
 test eax,eax
 jnz 3f
15: inv arena_init,+a_doc
 inv arena_init,+a_tmp
 mov rdx,DOCRESERVE
 inv VirtualAlloc,0,rdx,0x2000,4
 mov [rip+docbuf],rax
 mov [rip+doccommit],rax
 inv VirtualAlloc,0,MAXOBJ*16,0x3000,4
 mov [rip+objtab],rax
 inv VirtualAlloc,0,MAXPAGES*16,0x3000,4
 mov [rip+pgw],rax
 add rax,MAXPAGES*4
 mov [rip+pgh],rax
 add rax,MAXPAGES*4
 mov [rip+pgy],rax
 add rax,MAXPAGES*4
 mov [rip+pgx],rax
 inv VirtualAlloc,0,MAXOBJ*16,0x2000,4 # committed by tx_grow
 mov [rip+txlist],rax
 lea rcx,[rip+ctab]        # character classes: 1 whitespace, 2 delimiter
 .irp c,0,9,10,12,13,32
 mov byte ptr [rcx+\c],1
 .endr
 .irp c,0x28,0x29,0x3C,0x3E,0x5B,0x5D,0x7B,0x7D,0x2F,0x25
 mov byte ptr [rcx+\c],2
 .endr
 inv QueryPerformanceFrequency,+qfreq
 call render_init
 call color_load
 call tp_load
 call rc_init
 STR rdx,"PanelOn"         # the page panel as it was left
 inv reg_getd,+k_app,rdx,1
 mov [rip+pan_on],eax
 call pv_load
 # window
 STR rcx,"InkPdfViewer"
 call u8w
 mov rsi,rax
 inv GetModuleHandleW,0
 mov [rip+hinst],rax
 mov rbx,rax
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 mov dword ptr [rbp+_wc+4],8 # CS_DBLCLKS
 lea rax,[rip+wndproc]
 mov [rbp+_wc+8],rax
 mov [rbp+_wc+24],rbx
 inv LoadIconW,rbx,1
 mov [rbp+_wc+32],rax
 mov [rbp+_wc+72],rax
 mov [rbp+_wc+64],rsi
 inv GetCommandLineW       # already running: hand the files over
 lea rdx,[rbp+_msg]
 inv CommandLineToArgvW,rax,rdx
 test rax,rax
 jz 16f
 mov r12,rax
 inv tab_lock,r12,"dword ptr [rbp+_msg]"  # one start at a time: two may come at once
 inv fwd_files,r12,"dword ptr [rbp+_msg]"
 inv win_args,r12,"dword ptr [rbp+_msg]"
 inv pn_args,r12,"dword ptr [rbp+_msg]"
16: inv RegisterClassExW,_wc
 inv GetSystemMetrics,16   # wide enough for every button with its name, if the screen is
 mov r12d,1400
 cmp eax,r12d
 cmovl r12d,eax
 inv GetSystemMetrics,17
 mov r13d,880
 cmp eax,r13d
 cmovl r13d,eax
 mov r14d,0x80000000         # CW_USEDEFAULT, or the place a tab was taken to
 mov r15d,r14d
 cmp dword ptr [rip+win_on],0
 je 17f
 lea rax,[rip+win_rc]
 mov r14d,[rax]
 mov r15d,[rax+4]
 mov r12d,[rax+8]
 mov r13d,[rax+12]
17: inv CreateWindowExW,0x10,rsi,0,0x02CF0000,r14,r15,r12,r13,0,0,rbx,0
 mov rbx,rax
 mov rcx,[rip+pn_arghost]  # started for a pane: into that window first
 test rcx,rcx
 jz 171f
 inv pn_join,rcx,"dword ptr [rip+pn_argdir]"
171: inv ShowWindow,rbx,1
 call tab_unlock
 call upd_startup
 call rate_init
 cmp dword ptr [rip+win_on],0
 je 18f
 mov dword ptr [rip+tab_solo],1 # split off: its one tab shows, to drag it back
 inv tab_adopt,[rip+win_file],[rip+win_name],"dword ptr [rip+win_flags]"
 call tab_layout
 jmp 2f
18:
 # file from the command line
 inv GetCommandLineW
 lea rdx,[rbp+_wc]
 inv CommandLineToArgvW,rax,rdx
 test rax,rax
 jz 2f
 mov r12,rax               # every file in a tab
 mov r13d,1
21: cmp r13d,[rbp+_wc]
 jae 2f
 mov rax,[r12+r13*8]
 cmp word ptr [rax],0x2F
 je 22f
 inv tab_open,rax
22: inc r13d
 jmp 21b
2: inv GetMessageW,_msg,0,0,0
 test eax,eax
 jle 3f
 cmp qword ptr [rbp+_msg],0 # the thread's own timer: is the window still there?
 jne 24f
 cmp dword ptr [rbp+_msg+8],0x113
 jne 24f
 inv IsWindow,[rip+hwnd]
 test eax,eax
 jz 3f
 jmp 2b
24: inv TranslateMessage,_msg
 inv DispatchMessageW,_msg
 call bz_reset
 jmp 2b
3: inv ExitProcess,0

# ---- small helpers ---------------------------------------------------------------
PROC u8w                   # rcx = UTF-8 asciz -> rax = UTF-16 in a ring of 8 buffers
 call tr                   # English when that is chosen
 mov rcx,rax
 mov eax,[rip+ringpos]
 inc eax
 and eax,7
 mov [rip+ringpos],eax
 shl eax,10
 lea rbx,[rip+ringbuf]
 add rbx,rax
 mov r8,rcx
 inv MultiByteToWideChar,65001,0,r8,~0,rbx,512
 mov rax,rbx
 LEAVE_
PROC mkfont,96             # rcx = face, edx = height, r8d = weight (| 0x10000 italic,
 LOC _lf,0                 #  | 0x20000 underline) -> rax
 mov rsi,rcx
 lea rdi,[rbp+_lf]
 xor eax,eax
 mov ecx,12
 rep stosq
 neg edx
 mov [rbp+_lf],edx
 bt r8d,16
 setc byte ptr [rbp+_lf+20]
 bt r8d,17
 setc byte ptr [rbp+_lf+21]
 and r8d,0xFFFF
 mov [rbp+_lf+16],r8d
 mov byte ptr [rbp+_lf+23],1
 mov byte ptr [rbp+_lf+26],5
 lea rcx,[rbp+_lf+28]
 inv lstrcpynW,rcx,rsi,32
 inv CreateFontIndirectW,_lf
 LEAVE_
sc:                        # eax = 96-dpi units -> device pixels
 imul eax,[rip+dpi]
 push rdx
 push rcx
 cdq
 mov ecx,96
 idiv ecx
 pop rcx
 pop rdx
 ret
.macro SCALE reg,v
 mov eax,\v
 call sc
 mov \reg,eax
.endm
redraw:
 sub rsp,40
 mov rcx,[rip+hwnd]
 xor edx,edx
 xor r8d,r8d
 call InvalidateRect
 add rsp,40
 ret
PROC message               # rcx = UTF-8 text
 cmp dword ptr [rip+su_quiet],0
 jne 9f
 call u8w
 mov rbx,rax
 STR rcx,"INK PDF"
 call u8w
 mov rsi,rax
 call bz_close
 inv MessageBoxW,[rip+hwnd],rbx,rsi,0x30
 call bz_again
9: LEAVE_
PROC set_title,16
 cmp dword ptr [rip+npages],0
 jne 2f
 STR rcx,"INK PDF"
 call u8w
 inv SetWindowTextW,[rip+hwnd],rax
 LEAVE_
2: lea rsi,[rip+filepath]  # base name
 mov rbx,rsi
3: movzx eax,word ptr [rsi]
 add rsi,2
 test eax,eax
 jz 4f
 cmp eax,0x5C
 jne 3b
 mov rbx,rsi
 jmp 3b
4: inv lstrcpynW,+titlebuf,rbx,400
 mov eax,[rip+hist_i]
 cmp eax,[rip+saved_i]
 je 5f
 STR rcx," *"
 call u8w
 inv lstrcatW,+titlebuf,rax
5: STR rcx," - INK PDF"
 call u8w
 inv lstrcatW,+titlebuf,rax
 inv SetWindowTextW,[rip+hwnd],+titlebuf
 LEAVE_
PROC make_fonts
 .irp f,font_ui,font_ico,font_big,font_sm_ico
 mov rcx,[rip+\f]
 test rcx,rcx
 jz 2f
 inv DeleteObject,rcx
2:
 .endr
 STR rcx,"Malgun Gothic"
 call u8w
 mov rbx,rax
 SCALE edx,11
 inv mkfont,rbx,edx,400
 mov [rip+font_ui],rax
 SCALE edx,15
 inv mkfont,rbx,edx,400
 mov [rip+font_big],rax
 STR rcx,"Segoe MDL2 Assets"
 call u8w
 mov rbx,rax
 SCALE edx,18
 inv mkfont,rbx,edx,400
 mov [rip+font_ico],rax
 SCALE edx,10
 inv mkfont,rbx,edx,400
 mov [rip+font_sm_ico],rax
 SCALE ecx,54
 mov [rip+barh],ecx
 mov [rip+tbh],ecx
 SCALE ecx,12
 mov [rip+gap],ecx
 mov [rip+pan_pad],ecx
 SCALE ecx,176
 mov [rip+pan_w],ecx
 SCALE ecx,178
 mov [rip+pan_cell],ecx
 SCALE ecx,124
 mov [rip+th_w],ecx
 SCALE ecx,146
 mov [rip+th_h],ecx
 call bar_layout
 LEAVE_

# ---- layout and navigation -----------------------------------------------------------
# relayout: page positions for the current zoom. Caller holds [g_lock]
PROC relayout
 cvtsi2sd xmm0,dword ptr [rip+dpi]
 divsd xmm0,[rip+c96]
 mulsd xmm0,[rip+zoom]
 movsd [rip+scale],xmm0
 cmp dword ptr [rip+ov_on],0
 jne .Lrl_grid
 call pv_two
 jz 1f
 call pv_pairs
 jmp 9f
1: xor ebx,ebx
 xor edi,edi               # widest
 mov esi,[rip+gap]
2: cmp ebx,[rip+npages]
 jae 3f
 mov rcx,[rip+pgy]
 mov [rcx+rbx*4],esi
 call page_px
 cmp eax,edi
 cmovg edi,eax
 add esi,edx
 add esi,[rip+gap]
 inc ebx
 jmp 2b
3: add edi,[rip+gap]
 add edi,[rip+gap]
 mov [rip+docw],edi
 mov [rip+doch],esi
 xor ebx,ebx               # one centred column
4: cmp ebx,[rip+npages]
 jae 9f
 call page_px
 mov ecx,[rip+docw]
 sub ecx,eax
 sar ecx,1
 mov rdx,[rip+pgx]
 mov [rdx+rbx*4],ecx
 inc ebx
 jmp 4b
.Lrl_grid:                 # overview: as many columns as fit, the number under each page
 xor ebx,ebx
 xor edi,edi
5: cmp ebx,[rip+npages]
 jae 6f
 call page_px
 cmp eax,edi
 cmovg edi,eax
 inc ebx
 jmp 5b
6: mov r12d,edi            # cell width
 mov r13d,edi
 add r13d,[rip+gap]        # pitch
 SCALE r15d,26             # room for the page number
 mov eax,[rip+vieww]
 sub eax,[rip+gap]
 cdq
 idiv r13d
 mov ecx,1
 cmp eax,ecx
 cmovl eax,ecx
 mov r14d,eax              # columns
 mov esi,[rip+gap]
 xor edi,edi
 xor r10d,r10d             # row height
 xor ebx,ebx
7: cmp ebx,[rip+npages]
 jae 8f
 call page_px
 cmp edx,r10d
 cmovg r10d,edx
 mov ecx,r12d
 sub ecx,eax
 sar ecx,1
 mov eax,edi
 imul eax,r13d
 add eax,ecx
 add eax,[rip+gap]
 mov rcx,[rip+pgx]
 mov [rcx+rbx*4],eax
 mov rcx,[rip+pgy]
 mov [rcx+rbx*4],esi
 inc edi
 cmp edi,r14d
 jb 75f
 add esi,r10d
 add esi,[rip+gap]
 add esi,r15d
 xor edi,edi
 xor r10d,r10d
75: inc ebx
 jmp 7b
8: test edi,edi
 jz 85f
 add esi,r10d
 add esi,[rip+gap]
 add esi,r15d
85: mov [rip+doch],esi
 mov eax,r14d
 imul eax,r13d
 add eax,[rip+gap]
 mov [rip+docw],eax
9: LEAVE_
# view_changed: clamp the scroll position, find visible pages, wake the worker.
# An axis along which everything fits into the window is locked to the centre, so
# neither a drag nor the inertia of a flick can push the paper away.
PROC view_changed
 inv EnterCriticalSection,+g_lock
 mov eax,[rip+npages]      # the page in use may be gone
 dec eax
 xor ecx,ecx
 test eax,eax
 cmovs eax,ecx
 cmp [rip+pv_cur],eax
 jbe 1f
 mov [rip+pv_cur],eax
1: call pv_one             # one row at a time: within that
 jz 11f
 call pv_place
 mov esi,eax
 mov edi,edx
 mov r9d,ecx
 jmp 7f
11:
 mov r8d,[rip+clienth]
 sub r8d,[rip+barh]
 mov eax,[rip+doch]
 sub eax,r8d
 mov ecx,[rip+scrolly]
 jg 2f
 sar eax,1                 # fits: centred
 mov ecx,eax
 jmp 3f
2: xor edx,edx
 test ecx,ecx
 cmovs ecx,edx
 cmp ecx,eax
 cmovg ecx,eax
3: mov [rip+scrolly],ecx
 mov r12d,ecx              # visible range of the document
 lea r13d,[rcx+r8]
 lea r14d,[r12+r13]        # middle, for the page indicator
 sar r14d,1
 xor ebx,ebx
 or esi,-1
 xor edi,edi
 xor r9d,r9d               # widest visible page
 mov dword ptr [rip+curpage],0
4: cmp ebx,[rip+npages]
 jae 6f
 mov rcx,[rip+pgy]
 mov r15d,[rcx+rbx*4]
 cmp r15d,r13d
 jge 6f
 cmp r15d,r14d
 jg 45f
 call pv_two               # of a pair the first one
 jz 44f
 mov eax,[rip+curpage]
 cmp r15d,[rcx+rax*4]
 je 45f
44: mov [rip+curpage],ebx
45: call page_px
 add edx,r15d
 cmp edx,r12d
 jle 5f
 call pv_wide
 cmp eax,r9d
 cmovg r9d,eax
 cmp esi,-1
 cmove esi,ebx
 mov edi,ebx
5: inc ebx
 jmp 4b
6: cmp dword ptr [rip+ov_on],0 # or the one gone to, while its row is the one in view
 jne 65f
 mov ebx,[rip+pv_cur]
 call pv_row
 mov r8d,eax
 mov ebx,[rip+curpage]
 call pv_row
 cmp eax,r8d
 jne 61f
 mov eax,[rip+pv_cur]
 mov [rip+curpage],eax
61: mov eax,[rip+curpage]
 mov [rip+pv_cur],eax
65: cmp esi,-1
 jne 7f
 mov esi,[rip+curpage]
 mov edi,esi
7: mov [rip+vis0],esi
 mov [rip+vis1],edi
 mov eax,[rip+docw]        # sideways: centre +- what the visible pages overhang
 sub eax,[rip+vieww]
 sar eax,1
 xor edx,edx
 cmp r9d,[rip+vieww]
 jle 8f
 mov edx,[rip+gap]
 lea edx,[r9+rdx*2]
 sub edx,[rip+vieww]
 sar edx,1
8: mov ecx,[rip+scrollx]
 lea r8d,[rax+rdx]
 sub eax,edx
 cmp ecx,r8d
 cmovg ecx,r8d
 cmp ecx,eax
 cmovl ecx,eax
 mov [rip+scrollx],ecx
 inv LeaveCriticalSection,+g_lock
 call pan_follow           # updates the panel, wakes the worker, repaints
 LEAVE_
# zoom_to: xmm0 = new zoom, ecx/edx = client point that stays fixed
PROC zoom_to,32
 LOC _rx,0
 LOC _ry,8
 cmp dword ptr [rip+npages],0
 je 9f
 maxsd xmm0,[rip+zmin]
 minsd xmm0,[rip+zmax]
 movapd xmm6,xmm0
 mov dword ptr [rip+pv_fit],0
 mov r12d,ecx
 sub r12d,[rip+viewx]
 mov r13d,edx
 sub r13d,[rip+barh]
 inv EnterCriticalSection,+g_lock
 mov eax,[rip+scrolly]     # page under the anchor
 add eax,r13d
 xor ebx,ebx
2: lea ecx,[rbx+1]
 cmp ecx,[rip+npages]
 jae 3f
 mov rdx,[rip+pgy]
 cmp eax,[rdx+rcx*4]
 jl 3f
 mov ebx,ecx
 jmp 2b
3: mov rdx,[rip+pgy]
 sub eax,[rdx+rbx*4]
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+scale]
 movsd [rbp+_ry],xmm0
 mov eax,[rip+docw]
 sar eax,1
 neg eax
 add eax,[rip+scrollx]
 add eax,r12d
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+scale]
 movsd [rbp+_rx],xmm0
 movsd [rip+zoom],xmm6
 call relayout
 movsd xmm0,[rbp+_rx]
 mulsd xmm0,[rip+scale]
 cvtsd2si eax,xmm0
 mov ecx,[rip+docw]
 sar ecx,1
 add eax,ecx
 sub eax,r12d
 mov [rip+scrollx],eax
 movsd xmm0,[rbp+_ry]
 mulsd xmm0,[rip+scale]
 cvtsd2si eax,xmm0
 mov rdx,[rip+pgy]
 add eax,[rdx+rbx*4]
 sub eax,r13d
 mov [rip+scrolly],eax
 inv LeaveCriticalSection,+g_lock
 call view_changed
9: LEAVE_
zoom_center:               # xmm0 = new zoom around the middle of the view
 mov ecx,[rip+vieww]
 shr ecx,1
 add ecx,[rip+viewx]
 mov edx,[rip+clienth]
 add edx,[rip+barh]
 shr edx,1
 jmp zoom_to
# fit_zoom: ecx = 0 width / 1 whole page -> xmm0
fit_zoom:
 call pv_two
 jnz .Lfz_two
 mov r8d,[rip+curpage]
 mov eax,[rip+vieww]
 sub eax,[rip+gap]
 sub eax,[rip+gap]
 cvtsi2sd xmm0,eax
 mov rax,[rip+pgw]
 cvtss2sd xmm1,dword ptr [rax+r8*4]
 divsd xmm0,xmm1
 test ecx,ecx
 jz 2f
 mov eax,[rip+clienth]
 sub eax,[rip+barh]
 sub eax,[rip+gap]
 sub eax,[rip+gap]
 cvtsi2sd xmm2,eax
 mov rax,[rip+pgh]
 cvtss2sd xmm1,dword ptr [rax+r8*4]
 divsd xmm2,xmm1
 minsd xmm0,xmm2
2: mulsd xmm0,[rip+c96]
 cvtsi2sd xmm1,dword ptr [rip+dpi]
 divsd xmm0,xmm1
 ret
.Lfz_two:                  # a pair: twice the wider one, the higher one
 push rbx
 push rcx
 mov ebx,[rip+curpage]
 call pv_row
 mov edx,eax
 lea r8d,[rax+rcx-1]
 mov rax,[rip+pgw]
 movss xmm3,dword ptr [rax+rdx*4]
 maxss xmm3,dword ptr [rax+r8*4]
 addss xmm3,xmm3
 mov rax,[rip+pgh]
 movss xmm4,dword ptr [rax+rdx*4]
 maxss xmm4,dword ptr [rax+r8*4]
 cvtss2sd xmm3,xmm3
 cvtss2sd xmm4,xmm4
 pop rcx
 pop rbx
 mov edx,[rip+gap]
 mov eax,[rip+vieww]
 sub eax,edx
 sub eax,edx
 sub eax,edx
 cvtsi2sd xmm0,eax
 divsd xmm0,xmm3
 test ecx,ecx
 jz 2b
 mov eax,[rip+clienth]
 sub eax,[rip+barh]
 sub eax,edx
 sub eax,edx
 cvtsi2sd xmm2,eax
 divsd xmm2,xmm4
 minsd xmm0,xmm2
 jmp 2b
# overview: ecx = page to show when leaving (-1: the one it was entered from). Toggles
#  between the reading view and all pages as a grid
PROC overview
 mov ebx,ecx
 cmp dword ptr [rip+npages],0
 je 9f
 cmp dword ptr [rip+ov_on],0
 jne 5f
 mov eax,[rip+curpage]
 mov [rip+ov_page],eax
 movsd xmm0,[rip+zoom]
 movsd [rip+ov_zoom],xmm0
 xorpd xmm1,xmm1           # widest page
 mov ecx,[rip+npages]
 mov rax,[rip+pgw]
2: cvtss2sd xmm2,dword ptr [rax+rcx*4-4]
 maxsd xmm1,xmm2
 dec ecx
 jnz 2b
 movsd xmm0,[rip+c_ovcell]
 divsd xmm0,xmm1
 maxsd xmm0,[rip+zmin]
 minsd xmm0,[rip+zopen]
 movsd [rip+mtmp],xmm0
 inv EnterCriticalSection,+g_lock
 movsd xmm0,[rip+mtmp]
 movsd [rip+zoom],xmm0
 mov dword ptr [rip+ov_on],1
 call relayout
 inv LeaveCriticalSection,+g_lock
 mov ebx,[rip+ov_page]
 jmp 7f
5: test ebx,ebx
 jns 6f
 mov ebx,[rip+ov_page]
6: inv EnterCriticalSection,+g_lock
 mov dword ptr [rip+ov_on],0
 movsd xmm0,[rip+ov_zoom]
 movsd [rip+zoom],xmm0
 call relayout
 inv LeaveCriticalSection,+g_lock
7: mov eax,[rip+docw]
 sub eax,[rip+vieww]
 sar eax,1
 mov [rip+scrollx],eax
 inv goto_page,rbx
 call redraw
9: LEAVE_
PROC goto_page             # ecx = page (clamped)
 xor eax,eax
 test ecx,ecx
 cmovs ecx,eax
 mov edx,[rip+npages]
 dec edx
 js 2f
 cmp ecx,edx
 cmovg ecx,edx
 mov [rip+pv_cur],ecx
 mov rax,[rip+pgy]
 mov eax,[rax+rcx*4]
 sub eax,[rip+gap]
 mov [rip+scrolly],eax
 call view_changed
2: LEAVE_
center_view:               # after open: top of the first page, centred
 mov dword ptr [rip+pv_fit],1
 mov dword ptr [rip+pv_cur],0
 mov eax,[rip+docw]
 sub eax,[rip+vieww]
 sar eax,1
 mov [rip+scrollx],eax
 mov dword ptr [rip+scrolly],0
 jmp view_changed
PROC now                   # -> xmm0 = seconds
 inv QueryPerformanceCounter,+qnow
 cvtsi2sd xmm0,qword ptr [rip+qnow]
 cvtsi2sd xmm1,qword ptr [rip+qfreq]
 divsd xmm0,xmm1
 LEAVE_

# ---- files -----------------------------------------------------------------------------
PROC save_cmd              # save in place; after a merge ask for a name first. eax = 1 if saved
 lea rcx,[rip+filepath]
 cmp dword ptr [rip+need_as],0
 je 2f
 inv file_dialog,1
 test eax,eax
 jz 9f
 lea rcx,[rip+dlgpath]
2: call save_file
9: LEAVE_
PROC confirm_discard       # -> eax = 1 to go on
 mov eax,1
 cmp dword ptr [rip+npages],0
 je 9f
 mov ecx,[rip+hist_i]
 cmp ecx,[rip+saved_i]
 je 9f
 STR rcx,"편집한 내용을 저장할까요?"
 call u8w
 mov rbx,rax
 STR rcx,"INK PDF"
 call u8w
 inv MessageBoxW,[rip+hwnd],rbx,rax,0x33
 cmp eax,7                 # No
 mov ecx,1
 je 8f
 xor ecx,ecx
 cmp eax,6                 # Yes
 jne 8f
 call save_cmd
 mov ecx,eax
8: mov eax,ecx
9: LEAVE_
PROC close_doc
 inv KillTimer,[rip+hwnd],1
 inv EnterCriticalSection,+g_lock
 xor eax,eax
 mov [rip+ov_on],eax
 mov [rip+npages],eax
 mov [rip+vis0],eax
 mov [rip+vis1],eax
 mov [rip+docw],eax
 mov [rip+doch],eax
 mov [rip+hist_i],eax
 mov [rip+hist_n],eax
 mov [rip+saved_i],eax
 mov [rip+ix_ok],eax
 mov [rip+hov_on],eax
 mov [rip+need_as],eax
 mov [rip+pscroll],eax
 mov dword ptr [rip+an_page],-1
 inc dword ptr [rip+docgen]
 call slots_clear
 call sel_clear
 call set_view
 inv LeaveCriticalSection,+g_lock
 LEAVE_
PROC open_path             # rcx = UTF-16 path
 mov rbx,rcx
 STR rcx,"파일을 읽는 중"
 inv bz_begin,rcx,BZ_CAN
 mov [rip+io_path],rbx
 inv io_run,+io_open       # on another thread: the place may be slow, or not there any more
 test eax,eax
 jz .Lop_fail
 mov r12,[rip+io_h]
 mov r13,[rip+io_size]
 mov rcx,DOCRESERVE/2
 cmp r13,rcx
 ja .Lop_close
 test r13,r13
 jz .Lop_close
 cmp dword ptr [rip+bz_stop],0
 jne .Lop_close
 call close_doc
 inv lstrcpynW,+filepath,rbx,1024
 mov rdx,[rip+doccommit]
 sub rdx,[rip+docbuf]
 jz 2f
 inv VirtualFree,[rip+docbuf],rdx,0x4000
2: mov rax,[rip+docbuf]
 mov [rip+doccommit],rax
 mov [rip+wp],rax
 mov [rip+io_buf],rax
 mov [rip+io_all],r13
 lea rcx,[r13+64]
 call doc_ensure
 inv io_run,+io_read
 test eax,eax
 jz .Lop_fail
 and dword ptr [rip+bz_flags],~BZ_CAN # from here on it cannot be broken off
 call bz_close
 STR rcx,"문서를 여는 중"
 call bz_say
 mov [rip+doclen],r13
 mov [rip+hist],r13
 call seal_doc
 call load_doc
 test eax,eax
 js .Lop_bad
 inv EnterCriticalSection,+g_lock
 call slots_clear
 mov eax,[rip+new_npages]
 mov [rip+npages],eax
 mov dword ptr [rip+curpage],0
 mov dword ptr [rip+pancur],-1
 call set_view
 mov ecx,[rip+pv_mode]     # one row at a time: all of it
 shr ecx,1
 and ecx,1
 call fit_zoom
 minsd xmm0,[rip+zopen]
 movsd [rip+zoom],xmm0
 call relayout
 inv LeaveCriticalSection,+g_lock
 call center_view
 call set_title
 inv rc_add,+filepath      # on the empty window's list
 mov eax,1
 call bz_end
 LEAVE_
.Lop_bad:
 cmp eax,0x8007052B        # ERROR_WRONG_PASSWORD
 jne 5f
 STR rcx,"암호로 보호된 PDF는 열 수 없습니다."
 jmp 6f
5: STR rcx,"PDF 파일을 열 수 없습니다. 파일이 손상되었을 수 있습니다."
 jmp 6f
.Lop_close:
 inv CloseHandle,r12
.Lop_fail:
 cmp dword ptr [rip+bz_stop],0 # given up: nothing to explain
 jne 7f
 STR rcx,"파일을 읽을 수 없습니다."
6: call message
7: call bz_end
 call set_title
 call redraw
 xor eax,eax
 LEAVE_
PROC save_file             # rcx = path -> eax = 1 on success
 mov rbx,rcx
 cmp dword ptr [rip+npages],0
 je 8f
 inv lstrcpynW,+tmppath,rbx,1024
 STR rcx,".ink~"
 call u8w
 inv lstrcatW,+tmppath,rax
 inv io_save,+tmppath,rbx
 test eax,eax
 jz 8f
 lea rax,[rip+filepath]
 cmp rax,rbx
 je 4f
 inv lstrcpynW,+filepath,rbx,1024
4: mov eax,[rip+hist_i]
 mov [rip+saved_i],eax
 mov dword ptr [rip+need_as],0
 call set_title
 call redraw
 inv rc_add,+filepath
 mov eax,1
 LEAVE_
8: STR rcx,"저장하지 못했습니다. 다른 이름으로 저장해 보세요."
 call message
 xor eax,eax
 LEAVE_
PROC file_dialog,160       # ecx = 0 open / 1 save -> eax = 1, path in dlgpath
                           # ecx = 2: several files, list in mselbuf
 LOC _ofn,0
 mov ebx,ecx
 lea rdi,[rbp+_ofn]
 xor eax,eax
 mov ecx,19
 rep stosq
 mov word ptr [rip+dlgpath],0
 mov word ptr [rip+mselbuf],0
 cmp ebx,1
 jne 2f
 inv lstrcpynW,+dlgpath,+filepath,1024
2: mov dword ptr [rbp+_ofn],152
 mov rax,[rip+hwnd]
 mov [rbp+_ofn+8],rax
 lea rax,[rip+dlgfilter]
 mov [rbp+_ofn+24],rax
 mov dword ptr [rbp+_ofn+44],1
 lea rax,[rip+dlgpath]
 mov [rbp+_ofn+48],rax
 mov dword ptr [rbp+_ofn+56],1024
 lea rax,[rip+dlgext]
 mov [rbp+_ofn+104],rax
 cmp ebx,1
 je 3f
 mov eax,0x00081804
 cmp ebx,2
 jne 25f
 lea rax,[rip+mselbuf]
 mov [rbp+_ofn+48],rax
 mov dword ptr [rbp+_ofn+56],32768
 mov eax,0x00081A04
25: mov [rbp+_ofn+96],eax # # explorer, file+path must exist
 inv GetOpenFileNameW,_ofn
 LEAVE_
3: mov dword ptr [rbp+_ofn+96],0x00080806 # overwrite prompt
 inv GetSaveFileNameW,_ofn
 LEAVE_

# ---- editing session --------------------------------------------------------------------
PROC err_message           # explain [errcode]
 mov eax,[rip+errcode]
 STR rcx,"편집하지 못했습니다."
 cmp eax,E_FILTER
 jne 2f
 STR rcx,"이 페이지는 지원하지 않는 압축 방식을 사용해 편집할 수 없습니다."
2: cmp eax,E_STRUCT
 jne 3f
 STR rcx,"PDF 구조를 해석할 수 없어 편집할 수 없습니다."
3: cmp eax,E_MEMORY
 jne 4f
 STR rcx,"메모리가 부족합니다."
4: cmp eax,E_ENCRYPT
 jne 5f
 STR rcx,"암호화된 PDF는 편집할 수 없습니다."
5: cmp eax,E_FONT
 jne 6f
 STR rcx,"글꼴(맑은 고딕)을 불러올 수 없습니다."
6: cmp eax,E_READ
 jne 7f
 STR rcx,"파일을 읽을 수 없습니다."
7: cmp qword ptr [rip+im_name],0
 jne 8f
 call message
 LEAVE_
8: call u8w                # say which file could not be merged
 mov rbx,rax
 mov rcx,[rip+im_name]
 call base_name
 mov rsi,rax
 STR rcx,"병합할 수 없는 파일: %s\n\n%s"
 call u8w
 inv wsprintfW,+titlebuf,rax,rsi,rbx
 STR rcx,"INK PDF"
 call u8w
 inv MessageBoxW,[rip+hwnd],+titlebuf,rax,0x30
 LEAVE_
base_name:                 # rcx = path -> rax = file name part
 mov rax,rcx
2: movzx edx,word ptr [rcx]
 add rcx,2
 test edx,edx
 jz 3f
 cmp edx,0x5C
 jne 2b
 mov rax,rcx
 jmp 2b
3: ret
# analyze: ecx = page. Makes pg_*, p2u and the run list describe it. eax = 1 if ok
PROC analyze
 mov ebx,ecx
 cmp ebx,[rip+an_page]
 jne 2f
 mov eax,[rip+an_ok]
 LEAVE_
2: STR rcx,"쪽의 내용을 읽는 중"
 inv bz_begin,rcx,0
 mov dword ptr [rip+an_ok],0
 mov [rip+an_page],ebx
 mov dword ptr [rip+hov_on],0
 cmp dword ptr [rip+ix_ok],0
 jne 3f
 lea rax,[rip+doc_index]
 call guard
 mov [rip+ix_ok],eax
 test eax,eax
 jz 9f
3: cmp dword ptr [rip+encrypted],0
 je 4f
 mov dword ptr [rip+errcode],E_ENCRYPT
 jmp 9f
4: lea rax,[rip+an_boxes]
 mov ecx,ebx
 call guard
 test eax,eax
 jz 9f
 lea rax,[rip+an_text]
 call guard
 test eax,eax
 jz 9f
 mov dword ptr [rip+an_ok],1
9: mov eax,[rip+errcode]
 mov [rip+an_err],eax
 mov eax,[rip+an_ok]
 call bz_end
 LEAVE_
PROC need_page             # ecx = page: analyze, explain a failure
 call analyze
 test eax,eax
 jnz 2f
 mov eax,[rip+an_err]
 mov [rip+errcode],eax
 call err_message
 xor eax,eax
2: LEAVE_
PROC doc_changed           # the buffer holds another revision: reload. eax = HRESULT
 STR rcx,"바뀐 문서를 여는 중"
 inv bz_begin,rcx,0
 inv EnterCriticalSection,+g_lock
 mov dword ptr [rip+hold],1 # no rendering until the new layout is known
 inc dword ptr [rip+docgen]
 cmp dword ptr [rip+ed_struct],1
 jb 4f
 ja 2f
 call slots_perm
 jmp 3f
2: call slots_clear
3: call sel_clear
 mov dword ptr [rip+pancur],-1
4: inv LeaveCriticalSection,+g_lock
 mov dword ptr [rip+an_page],-1
 mov dword ptr [rip+hov_on],0
 mov dword ptr [rip+ix_ok],0
 call load_doc
 mov ebx,eax
 call seal_doc
 inv EnterCriticalSection,+g_lock
 test ebx,ebx
 js 5f
 mov eax,[rip+new_npages]
 mov [rip+npages],eax
 call relayout
5: mov dword ptr [rip+hold],0
 inv LeaveCriticalSection,+g_lock
 call view_changed
 mov eax,ebx
 call bz_end
 LEAVE_
hist_ptr:                  # -> rax = entry of the current revision {len, 16 bytes}
 mov eax,[rip+hist_i]
 lea rax,[rax+rax*2]
 shl rax,3
 lea rdx,[rip+hist]
 add rax,rdx
 ret
# do_edit: rax = editing function, rcx/rdx = its arguments, [ed_struct] = 1 when it
#          changes the page order. eax = 1 on success
PROC do_edit
 mov rbx,rax
 mov rsi,rcx
 mov rdi,rdx
 mov r12,r8
 STR rcx,"변경 내용을 적용하는 중"
 inv bz_begin,rcx,0
 mov rax,rbx
 mov rcx,rsi
 mov rdx,rdi
 mov r8,r12
 call guard
 test eax,eax
 jnz 2f
 call src_free
 call seal_doc
 mov dword ptr [rip+ix_ok],0
 mov dword ptr [rip+an_page],-1
 mov dword ptr [rip+ed_struct],0
 call err_message
 mov qword ptr [rip+im_name],0
 xor eax,eax
 call bz_end
 LEAVE_
2: mov eax,[rip+hist_i]    # a new revision; forget redo entries
 cmp eax,[rip+saved_i]
 jge 3f
 mov dword ptr [rip+saved_i],-1
3: cmp eax,HISTMAX-1
 jb 4f
 lea rdi,[rip+hist]        # full: drop the oldest
 lea rsi,[rdi+24]
 mov ecx,(HISTMAX-1)*3
 rep movsq
 lea rdi,[rip+histk]
 lea rsi,[rdi+1]
 mov ecx,HISTMAX-1
 rep movsb
 dec dword ptr [rip+hist_i]
 dec dword ptr [rip+saved_i]
4: inc dword ptr [rip+hist_i]
 mov eax,[rip+hist_i]
 mov [rip+hist_n],eax
 lea rdx,[rip+histk]
 mov ecx,[rip+ed_struct]
 mov [rdx+rax],cl
 call hist_ptr
 mov rcx,[rip+doclen]
 mov [rax],rcx
 call doc_changed
 mov esi,1
 test eax,eax
 jns 5f
 xor esi,esi
 dec dword ptr [rip+hist_i] # the renderer rejected the result: take it back
 mov eax,[rip+hist_i]
 mov [rip+hist_n],eax
 call hist_ptr
 mov rax,[rax]
 mov [rip+doclen],rax
 shl dword ptr [rip+ed_struct],1
 call doc_changed
 STR rcx,"편집 결과를 표시할 수 없어 변경을 취소했습니다."
 call message
5: mov dword ptr [rip+ed_struct],0
 call set_title
 call redraw
 mov eax,esi
 call bz_end
 LEAVE_
PROC undo
 mov eax,[rip+hist_i]
 test eax,eax
 jz 2f
 call hist_kind
 dec dword ptr [rip+hist_i]
 call hist_ptr
 mov rcx,[rax]
 mov [rip+doclen],rcx
 add rcx,[rip+docbuf]
 movups xmm0,[rcx]         # the sentinel will overwrite these, keep them for redo
 movups [rax+8],xmm0
 jmp hist_done
2: LEAVE_
PROC redo
 mov eax,[rip+hist_i]
 cmp eax,[rip+hist_n]
 jae 2f
 call hist_ptr
 mov rcx,[rax]
 add rcx,[rip+docbuf]
 movups xmm0,[rax+8]
 movups [rcx],xmm0
 inc dword ptr [rip+hist_i]
 mov eax,[rip+hist_i]
 call hist_kind
 call hist_ptr
 mov rcx,[rax]
 mov [rip+doclen],rcx
hist_done:                 # common end of undo and redo
 call doc_changed
 mov dword ptr [rip+ed_struct],0
 call set_title
 call redraw
2: LEAVE_
hist_kind:                 # eax = revision: stepping over it changes the page order?
 lea rdx,[rip+histk]
 movzx eax,byte ptr [rdx+rax]
 add eax,eax
 mov [rip+ed_struct],eax
 ret

# pick_page: ecx,edx = client point -> eax = page or -1; pk_u, pk_v = DIP in the page
PROC pick_page
 mov r12d,ecx
 mov r13d,edx
 cmp dword ptr [rip+npages],0
 je 4f
 cmp ecx,[rip+viewx]
 jl 4f
 mov ebx,[rip+vis0]
2: cmp ebx,[rip+vis1]
 ja 4f
 call page_px
 mov r14d,eax
 mov r15d,edx
 call page_xy
 mov eax,r12d
 sub eax,r8d
 js 3f
 cmp eax,r14d
 jge 3f
 mov eax,r13d
 sub eax,r9d
 js 3f
 cmp eax,r15d
 jge 3f
 mov ecx,r12d
 mov edx,r13d
 call page_uv
 mov eax,ebx
 LEAVE_
3: inc ebx
 jmp 2b
4: or eax,-1
 LEAVE_
page_uv:                   # ebx = page, ecx,edx = client point -> pk_u, pk_v
 push rcx
 push rdx
 call page_px
 call page_xy
 pop rdx
 pop rcx
 sub ecx,r8d
 sub edx,r9d
 cvtsi2sd xmm0,ecx
 cvtsi2sd xmm1,edx
 divsd xmm0,[rip+scale]
 divsd xmm1,[rip+scale]
 movsd [rip+pk_u],xmm0
 movsd [rip+pk_v],xmm1
 ret
pk_user:                   # pk_u, pk_v -> user space xmm0, xmm1
 movsd xmm0,[rip+pk_u]
 movsd xmm1,[rip+pk_v]
 lea rdx,[rip+p2u]
 jmp xform
user2client:               # ebx = page, xmm0,xmm1 user -> eax, edx client pixels
 call u2p
 mulsd xmm0,[rip+scale]
 mulsd xmm1,[rip+scale]
 movsd [rip+uc_x],xmm0
 movsd [rip+uc_y],xmm1
 call page_px
 call page_xy
 cvtsd2si eax,[rip+uc_x]
 cvtsd2si edx,[rip+uc_y]
 add eax,r8d
 add edx,r9d
 ret
PROC grp_rect              # rcx = RECT* : grpbox of page an_page in client pixels
 mov rsi,rcx
 mov ebx,[rip+an_page]
 movsd xmm0,[rip+grpbox]
 movsd xmm1,[rip+grpbox+8]
 call user2client
 mov r12d,eax
 mov r13d,edx
 movsd xmm0,[rip+grpbox+16]
 movsd xmm1,[rip+grpbox+24]
 call user2client
 cmp eax,r12d
 jge 2f
 xchg eax,r12d
2: cmp edx,r13d
 jge 3f
 xchg edx,r13d
3: mov [rsi],r12d
 mov [rsi+4],r13d
 mov [rsi+8],eax
 mov [rsi+12],edx
 LEAVE_
# hover: highlight the line under the pointer in text mode
PROC hover                 # ecx, edx = client point
 cmp qword ptr [rip+h_edit],0
 jne 9f
 cmp dword ptr [rip+mode],M_TEXT
 je 15f
 cmp dword ptr [rip+mode],M_HAND # no tool: text can be pointed at as well
 jne 7f
 cmp dword ptr [rip+space_on],0
 jne 7f
15:
 cmp edx,[rip+barh]
 jl 7f
 call pick_page
 test eax,eax
 js 7f
 mov ecx,eax
 call analyze
 test eax,eax
 jz 7f
 call pk_user
 call hit
 test rax,rax
 jz 7f
 cmp dword ptr [rip+hov_on],0
 je 2f
 cmp dword ptr [rax+R_MARK],0 # still inside the same line
 jne 9f
2: mov rcx,rax
 call group
 mov dword ptr [rip+hov_on],1
 jmp 8f
7: cmp dword ptr [rip+hov_on],0
 je 9f
 mov dword ptr [rip+hov_on],0
8: call redraw
9: LEAVE_
PROC ui_color              # tool colour for the current mode -> ed_color
 mov eax,[rip+coloridx]
 lea rdx,[rip+colors]
 cmp dword ptr [rip+mode],M_HIGH
 jne 2f
 lea rdx,[rip+hcolors]
2: mov eax,[rdx+rax*4]
 mov [rip+ed_color],eax
 LEAVE_

# text_click: open the in-place editor on the line at (ecx,edx), or a new text box
PROC text_click,48
 LOC _rc,0
 LOC _h,16
 LOC _st,24
 mov r12d,ecx
 mov r13d,edx
 call pick_page
 test eax,eax
 js 9f
 mov ebx,eax
 mov ecx,eax
 call need_page
 test eax,eax
 jz 9f
 mov ecx,r12d              # the message loop may have run: recompute
 mov edx,r13d
 call page_uv
 call pk_user
 movsd [rip+ed_pt],xmm0
 movsd [rip+ed_pt+8],xmm1
 call hit
 mov [rip+ed_new],eax
 test rax,rax
 jz 3f
 mov rcx,rax
 mov r14,rax
 call group
 mov dword ptr [rip+ed_new],0
 mov dword ptr [rip+hov_on],1
 inv grp_rect,_rc
 movsd xmm0,[r14+R_SIZE]   # font height in pixels
 divsd xmm0,[rip+p2k]
 mulsd xmm0,[rip+scale]
 cvtsd2si eax,xmm0
 mov [rbp+_h],eax
 mov dword ptr [rbp+_st],0x50800080 # child, visible, border, autohscroll
 lea r15,[rip+grptext]
 jmp 4f
3: mov dword ptr [rip+ed_new],1
 mov [rbp+_rc],r12d
 mov [rbp+_rc+8],r12d
 mov eax,[rip+textsize]    # points -> DIP -> pixels
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+c075]
 mulsd xmm0,[rip+scale]
 cvtsd2si eax,xmm0
 mov [rbp+_h],eax
 mov edx,eax
 shr edx,1
 mov ecx,r13d
 sub ecx,edx
 mov [rbp+_rc+4],ecx
 mov dword ptr [rbp+_st],0x508010C4 # multiline, autoscroll, want return
 lea r15,[rip+emptystr]
4: mov ecx,[rbp+_h]        # keep the editor readable when zoomed out
 cmp ecx,14
 jge 5f
 mov ecx,14
5: mov [rbp+_h],ecx
 mov eax,[rip+barh]        # and on screen
 cmp [rbp+_rc+4],eax
 jge 55f
 mov [rbp+_rc+4],eax
55: mov eax,[rbp+_h]
 mov [rip+ed_fh],eax
 call ed_face
 mov [rip+ed_facep],rax
 call edit_weight
 mov r8d,eax
 inv mkfont,[rip+ed_facep],"dword ptr [rbp+_h]",r8
 mov [rip+h_editfont],rax
 SCALE ecx,90              # width: the line plus room to grow
 mov edx,[rbp+_rc+8]
 sub edx,[rbp+_rc]
 add edx,ecx
 SCALE ecx,260
 cmp edx,ecx
 cmovl edx,ecx
 mov ecx,[rip+clientw]
 sub ecx,[rbp+_rc]
 cmp edx,ecx
 cmovg edx,ecx
 mov edi,edx
 mov esi,[rbp+_h]          # height: Malgun needs 1.35 em
 mov eax,esi
 shr eax,1
 add esi,eax
 cmp dword ptr [rip+ed_new],0
 je 6f
 lea esi,[rsi+rsi*2]
6: STR rcx,"EDIT"
 call u8w
 mov r14,rax
 mov eax,[rbp+_rc]
 sub eax,3
 cmp eax,[rip+viewx]
 cmovl eax,[rip+viewx]
 mov [rbp+_rc],eax
 mov r9d,[rbp+_st]
 inv CreateWindowExW,0,r14,r15,r9,"dword ptr [rbp+_rc]","dword ptr [rbp+_rc+4]",rdi,rsi,[rip+hwnd],100,[rip+hinst],0
 mov [rip+h_edit],rax
 mov rbx,rax
 lea r8,[rip+editproc]
 inv SetWindowLongPtrW,rbx,~3,r8
 mov [rip+oldeditproc],rax
 inv SendMessageW,rbx,0x30,[rip+h_editfont],1
 inv SendMessageW,rbx,0xC5,3900,0 # EM_SETLIMITTEXT
 inv SendMessageW,rbx,0xB1,0,~0 # select all
 inv SetFocus,rbx
 mov dword ptr [rip+hov_on],0 # the editor has its own frame
 call redraw
9: LEAVE_
PROC edit_end              # ecx = 1 commit / 0 cancel
 mov r12d,ecx
 mov rbx,[rip+h_edit]
 test rbx,rbx
 jz 9f
 mov qword ptr [rip+h_edit],0
 inv GetWindowTextW,rbx,+edittext,4000
 mov r13d,eax
 inv DestroyWindow,rbx
 inv DeleteObject,[rip+h_editfont]
 mov dword ptr [rip+hov_on],0
 call redraw
 test r12d,r12d
 jz 9f
 cmp dword ptr [rip+ed_new],0
 jne 5f
 # replace an existing line
 cmp r13d,[rip+grplen]
 jne 2f
 lea rsi,[rip+edittext]
 lea rdi,[rip+grptext]
 mov ecx,r13d
 test ecx,ecx
 jz 9f
 repe cmpsw
 je 9f                     # unchanged
2: lea rax,[rip+ed_replace]
 lea rcx,[rip+edittext]
 mov edx,r13d
 call do_edit
 jmp 9f
5: test r13d,r13d
 jz 9f
 mov eax,[rip+textsize]
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+c075]
 mulsd xmm0,[rip+p2k]
 movsd [rip+ed_size],xmm0
 # click point = middle of the first line; move down to its baseline
 divsd xmm0,[rip+p2k]
 mulsd xmm0,[rip+c035]
 movapd xmm1,xmm0
 mulsd xmm0,[rip+p2u+16]
 mulsd xmm1,[rip+p2u+24]
 addsd xmm0,[rip+ed_pt]
 addsd xmm1,[rip+ed_pt+8]
 movsd [rip+ed_pt],xmm0
 movsd [rip+ed_pt+8],xmm1
 call ui_color
 mov ecx,[rip+ed_color]
 call color_used
 lea rax,[rip+ed_addtext]
 lea rcx,[rip+edittext]
 mov edx,r13d
 call do_edit
9: LEAVE_
PROC editproc,16           # subclassed EDIT: Enter commits, Shift+Enter breaks, Esc cancels
 LOC _l,0
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov [rbp+_l],r9
 cmp esi,0x100             # WM_KEYDOWN
 je 2f
 cmp esi,0x102             # WM_CHAR
 je 4f
 cmp esi,8                 # WM_KILLFOCUS
 je 6f
 jmp 8f
2: cmp edi,27
 jne 21f
 inv edit_end,0
 jmp 7f
21: mov eax,edi            # Ctrl+B / I / U: styles of new text
 lea rcx,[rip+.Lep_keys]
 xor edx,edx
22: cmp al,[rcx+rdx]
 je 23f
 inc edx
 cmp edx,4
 jb 22b
 jmp 3f
23: call .Lep_ctrl
 jns 3f
 cmp edx,3
 je 24f
 add edx,47
 inv command,rdx
 jmp 7f
24: call .Lep_shift        # Ctrl+V: with its looks on the page, or the text alone in the box
 mov ecx,0
 js 25f
 inv GetKeyState,18
 mov ecx,1
 test ax,ax
 js 25f
 mov ecx,[rip+rt_keep]
25: call rt_boxkey
 test eax,eax
 jnz 7f
 inv SendMessageW,rbx,0x302,0,0 # WM_PASTE
 jmp 7f
3: cmp edi,13
 jne 8f
 call .Lep_shift
 js 8f
 inv edit_end,1
 jmp 7f
4: cmp edi,27
 je 7f
 cmp edi,2                 # the characters of Ctrl+B / I / U
 je 41f
 cmp edi,9
 je 41f
 cmp edi,0x16              # (and of Ctrl+V, done already)
 je 41f
 cmp edi,0x15
 jne 42f
41: call .Lep_ctrl
 js 7f
42: cmp edi,13
 jne 8f
 call .Lep_shift
 js 8f
 jmp 7f
6: cmp rbx,[rip+h_edit]
 jne 8f
 inv CallWindowProcW,[rip+oldeditproc],rbx,rsi,rdi,[rbp+_l]
 inv PostMessageW,[rip+hwnd],0x8002,0,0 # commit once the focus change is over
7: xor eax,eax
 LEAVE_
8: inv CallWindowProcW,[rip+oldeditproc],rbx,rsi,rdi,[rbp+_l]
 LEAVE_
.Lep_keys: .ascii "BIUV"
.Lep_ctrl:                 # SF set when Ctrl is down
 push rdx
 sub rsp,32
 mov ecx,17
 call GetKeyState
 add rsp,32
 pop rdx
 test ax,ax
 ret
.Lep_shift:                # SF set when Shift is down
 sub rsp,40
 mov ecx,16
 call GetKeyState
 add rsp,40
 test ax,ax
 ret

ed_face:                   # -> rax = the editor's font: the one chosen for new text, else the default
 sub rsp,40
 xor eax,eax
 cmp dword ptr [rip+ed_new],0
 je 2f
 mov eax,[rip+tx_font]
2: call tx_face
 add rsp,40
 ret
edit_weight:               # -> eax = mkfont weight and flags for the editor
 mov eax,400
 cmp dword ptr [rip+ed_new],0
 je 2f
 cmp dword ptr [rip+tx_bold],0
 je 4f
 mov eax,700
4: cmp dword ptr [rip+tx_italic],0
 je 3f
 or eax,0x10000
3: cmp dword ptr [rip+tx_under],0
 je 2f
 or eax,0x20000
2: ret
PROC edit_style            # a style changed: show it in an open editor for new text
 mov rbx,[rip+h_edit]
 test rbx,rbx
 jz 9f
 cmp dword ptr [rip+ed_new],0
 je 8f
 call ed_face
 mov [rip+ed_facep],rax
 call edit_weight
 mov r8d,eax
 inv mkfont,[rip+ed_facep],"dword ptr [rip+ed_fh]",r8
 mov rsi,rax
 inv SendMessageW,rbx,0x30,rsi,1
 inv DeleteObject,[rip+h_editfont]
 mov [rip+h_editfont],rsi
8: inv SetFocus,rbx
9: call redraw
 LEAVE_
# pen_add: append the client point ecx,edx to the stroke on page pen_page
PROC pen_add
 mov eax,[rip+pen_n]
 cmp eax,8192
 jae 2f
 mov ebx,[rip+pen_page]
 call page_uv
 call pk_user
 mov eax,[rip+pen_n]
 shl eax,4
 lea rdx,[rip+penpts]
 movsd [rdx+rax],xmm0
 movsd [rdx+rax+8],xmm1
 inc dword ptr [rip+pen_n]
2: LEAVE_

# ---- commands ----------------------------------------------------------------------------
PROC command               # ecx = id
 mov ebx,ecx
 lea eax,[rbx-47]          # text styles apply to the open editor
 cmp eax,2
 jbe 2f
 cmp ebx,M_TEXT            # and the text tool's options open beside it
 jne 1f
 cmp ebx,[rip+mode]
 je 2f
1: inv edit_end,1
2: cmp ebx,9                 # Esc
 jne 2f
 cmp dword ptr [rip+ov_on],0
 je 15f
 inv overview,~0           # leaves the overview first
 jmp 9f
15: call pk_clear
 call tp_close
 mov dword ptr [rip+ob_sel],-1 # the selection goes
 mov dword ptr [rip+ob_selpg],-1
 mov ebx,M_HAND
 cmp dword ptr [rip+mg_on],0
 je 2f
 mov ebx,64
2: cmp ebx,70
 jne 2f
 call upd_command
 jmp 9f
2: cmp ebx,90               # the language of the screen
 jne 2f
 call lang_menu
 jmp 9f
2: lea eax,[rbx-91]         # 91 Korean, 92 English
 cmp eax,1
 ja 2f
 mov ecx,eax
 call lang_set
 jmp 9f
2: cmp ebx,63               # Enter, F2: the chosen line opens for editing
 je 23f
 cmp ebx,77
 jne 24f
23: cmp dword ptr [rip+mg_on],0
 jne 24f
 call tl_edit
 jmp 9f
24: cmp ebx,78             # Ctrl+C: the chosen line copied
 jne 25f
 call pk_copy
 jmp 9f
25: cmp ebx,79             # Ctrl+V: the copied objects again
 jne 26f
 call pk_paste
 jmp 9f
26: lea eax,[rbx-130]      # copy and paste, with the looks of the text or without
 cmp eax,5
 ja 26f
 inv rt_cmd,rbx
 jmp 9f
26: cmp ebx,80             # Ctrl+A: everything of the page in view
 jne 27f
 call pk_all
 jmp 9f
27: cmp ebx,93             # F1: the shortcuts
 jne 28f
 call hk_open
 jmp 9f
28: lea eax,[rbx-60]
 cmp eax,4
 ja 2f
 call merge_command
 jmp 9f
2: cmp ebx,1                # open: one file or several, each in a tab of its own
 jne 2f
 call merge_close
 inv file_dialog,2
 test eax,eax
 jz 9f
 call open_list
 jmp 9f
2: cmp ebx,36               # tabs: close, next, previous
 jne 2f
 cmp qword ptr [rip+pn_host],0 # an empty pane: the pane closes
 je 22f
 cmp dword ptr [rip+npages],0
 jne 22f
 cmp dword ptr [rip+tab_n],1
 ja 22f
 inv DestroyWindow,[rip+hwnd]
 jmp 9f
22: call tab_chosen         # the chosen tabs, or the open one
 inv tab_close_set,rax
 jmp 9f
2: cmp ebx,76               # the list of files opened last emptied
 jne 2f
 call rc_clear
 jmp 9f
2: lea eax,[rbx-73]         # find, next, the one before
 cmp eax,2
 ja 2f
 inv fd_command,rbx
 jmp 9f
2: cmp ebx,72               # every tab but the open one
 jne 2f
 mov eax,1
 mov ecx,[rip+tab_n]
 shl rax,cl
 dec eax
 mov ecx,[rip+tab_cur]
 btr eax,ecx
 inv tab_close_set,rax
 jmp 9f
2: cmp ebx,37
 jne 2f
 inv tab_step,1
 jmp 9f
2: cmp ebx,38
 jne 2f
 inv tab_step,~0
 jmp 9f
2: cmp ebx,39              # the open tab to a window of its own
 jne 2f
 cmp dword ptr [rip+mg_on],0
 jne 9f
 call tab_detach
 jmp 9f
2: cmp ebx,58              # panes: Ctrl+\ side by side
 je 21f
 lea eax,[rbx-65]
 cmp eax,6
 ja 2f
 cmp eax,5
 je 2f
21: call pn_command
 jmp 9f
2: cmp dword ptr [rip+mg_on],0 # the merge list is modal
 jne 9f
 cmp ebx,14
 jne 2f
 call stamp_cmd
 jmp 9f
2: mov ecx,ebx             # the screen: an area, all of it
 sub ecx,81
 je 21f
 cmp ecx,2
 jne 2f
 mov ecx,1
21: call shot_screen
 jmp 9f
2: cmp dword ptr [rip+npages],0 # everything else needs a document
 je 8f
 cmp ebx,2
 jne 2f
 call save_cmd
 jmp 9f
2: cmp ebx,3
 jne 2f
 inv file_dialog,1
 test eax,eax
 jz 9f
 inv save_file,+dlgpath
 jmp 9f
2: cmp ebx,35
 jne 2f
 inv overview,~0
 jmp 9f
2: lea eax,[rbx-120]       # how the pages are laid out, the presentation
 cmp eax,7
 ja 2f
 inv pv_command,rbx
 jmp 9f
2: cmp ebx,82              # the page as a picture
 jne 2f
 call shot_cur
 jmp 9f
2: cmp ebx,84              # Ctrl+X, Ctrl+D
 jne 2f
 call pk_cut
 jmp 9f
2: cmp ebx,85
 jne 2f
 call pk_dup
 jmp 9f
2: cmp ebx,86              # the page turned left, right
 jne 2f
 inv page_rotate,"dword ptr [rip+curpage]",270
 jmp 9f
2: cmp ebx,87
 jne 2f
 inv page_rotate,"dword ptr [rip+curpage]",90
 jmp 9f
2: cmp ebx,88              # the page deleted
 jne 2f
 inv page_delete,"dword ptr [rip+curpage]"
 jmp 9f
2: cmp ebx,89
 jne 2f
 call goto_dialog
 jmp 9f
2: cmp ebx,110             # print, convert
 jne 2f
 call pr_cmd
 jmp 9f
2: cmp ebx,111
 jne 2f
 call ex_menu
 jmp 9f
2: lea eax,[rbx-112]
 cmp eax,7
 ja 2f
 mov ecx,eax
 call ex_cmd
 jmp 9f
2: lea eax,[rbx-95]        # the mask tool: look for what is private, make the boxes final
 cmp eax,4
 ja 2f
 lea ecx,[rax+410]
 call mk_action
 jmp 9f
2: lea eax,[rbx-32]        # the fitting zooms are for the reading view
 cmp eax,2
 ja 2f
 cmp dword ptr [rip+ov_on],0
 je 2f
 inv overview,~0
2: cmp ebx,20
 jne 2f
 call undo
 jmp 9f
2: cmp ebx,21
 jne 2f
 call redo
 jmp 9f
2: cmp ebx,30
 jne 2f
 movsd xmm0,[rip+zoom]
 divsd xmm0,[rip+c125]
 call zoom_center
 jmp 9f
2: cmp ebx,31
 jne 2f
 movsd xmm0,[rip+zoom]
 mulsd xmm0,[rip+c125]
 call zoom_center
 jmp 9f
2: cmp ebx,32
 jne 2f
 mov esi,[rip+curpage]
 mov ecx,1
 call fit_zoom
 call zoom_center
 mov dword ptr [rip+pv_fit],1
 inv goto_page,esi
 jmp 9f
2: cmp ebx,33
 jne 2f
 xor ecx,ecx
 call fit_zoom
 call zoom_center
 jmp 9f
2: cmp ebx,34
 jne 2f
 movsd xmm0,[rip+c1]
 call zoom_center
 jmp 9f
2: cmp ebx,50
 jne 2f
 mov ecx,-1
 call pv_step
 jmp 9f
2: cmp ebx,51
 jne 2f
 mov ecx,1
 call pv_step
 jmp 9f
2: cmp ebx,52
 jne 2f
 inv goto_page,0
 jmp 9f
2: cmp ebx,53
 jne 2f
 inv goto_page,MAXPAGES
 jmp 9f
2: cmp ebx,59              # Del: the selected object goes
 jne 2f
 call ms_delete            # or the objects chosen together
 test eax,eax
 jnz 9f
 mov eax,2
 call ob_change
 jmp 9f
2: lea eax,[rbx-54]        # arrows move a selected object by a pixel
 cmp eax,3
 ja 2f
 xor ecx,ecx
 xor edx,edx
 cmp ebx,54
 jne 21f
 dec edx
21: cmp ebx,55
 jne 22f
 inc edx
22: cmp ebx,56
 jne 23f
 dec ecx
23: cmp ebx,57
 jne 24f
 inc ecx
24: call ob_nudge
 test eax,eax
 jnz 9f
2: SCALE esi,80
 xor ecx,ecx
 xor edx,edx
 cmp ebx,54
 jne 2f
 sub edx,esi
 jmp 7f
2: cmp ebx,55
 jne 2f
 add edx,esi
 jmp 7f
2: cmp ebx,56
 jne 2f
 sub ecx,esi
 jmp 7f
2: cmp ebx,57
 jne 8f
 add ecx,esi
7: call pv_scroll
 jmp 9f
8: # tool state, also without a document
 mov eax,ebx
 sub eax,M_HAND
 cmp eax,3
 jbe 80f
 cmp ebx,M_MASK
 je 80f
 cmp ebx,M_CAP
 jne 2f
80:
 cmp ebx,[rip+mode]        # the tool again: its options
 jne 81f
 cmp ebx,M_HAND
 je 81f
 inv tp_toggle,rbx
 jmp 9f
81: mov [rip+mode],ebx
 call tp_close
 mov dword ptr [rip+hov_on],0
 mov dword ptr [rip+ob_hov],-1
2: lea eax,[rbx-40]
 cmp eax,3
 ja 2f
 cmp eax,[rip+coloridx]    # the selected one again: the palette
 je 25f
 mov [rip+coloridx],eax
 jmp 2f
25: call color_pick
2: lea eax,[rbx-47]        # styles of new text
 cmp eax,2
 ja 2f
 lea rcx,[rip+tx_bold]
 xor dword ptr [rcx+rax*4],1
 call edit_style
2: cmp dword ptr [rip+mode],M_PEN # [ and ]: the pen in use, else the size of text
 jne 2f
 lea eax,[rbx-44]
 test eax,-3
 jnz 2f
 shr eax,1
 lea ecx,[rax+512]         # as its - and + buttons do
 call tp_do
 mov eax,[rip+pen_sz]
 xor edx,edx
 mov ecx,10
 div ecx
 mov r8d,edx
 mov edx,eax
 STR rcx,"펜 굵기 %u.%upt"
 call toast
 jmp 3f
2: cmp ebx,44
 jne 2f
 cmp dword ptr [rip+textsize],6
 jle 2f
 sub dword ptr [rip+textsize],2
2: cmp ebx,46
 jne 2f
 cmp dword ptr [rip+textsize],96
 jge 2f
 add dword ptr [rip+textsize],2
2: cmp ebx,44
 je 21f
 cmp ebx,46
 jne 3f
21: call tp_save
 STR rcx,"글자 크기 %upt"
 inv toast,rcx,"dword ptr [rip+textsize]",0
3: call redraw
9: LEAVE_

# ---- toolbar ------------------------------------------------------------------------------
# bar_hit: ecx,edx = client point -> eax = button id or 0
PROC bar_hit
 mov r12d,ecx
 xor eax,eax
 cmp edx,[rip+tbh]
 jge 9f
 lea rbx,[rip+buttons]
 SCALE esi,6
 sub esi,[rip+tb_scroll]
2: movzx edi,word ptr [rbx]
 cmp edi,0xFFFF
 je 8f
 call bw
 add esi,eax
 cmp r12d,esi
 jl 3f
 add rbx,32
 jmp 2b
3: mov eax,edi
 cmp eax,45
 jne 9f
8: xor eax,eax
9: LEAVE_
PROC fill                  # rcx = dc, rdx = RECT*, r8d = colour
 mov rbx,rcx
 mov rsi,rdx
 inv SetDCBrushColor,rbx,r8
 inv GetStockObject,18     # DC_BRUSH
 inv FillRect,rbx,rsi,rax
 LEAVE_
PROC draw_bar,80           # rcx = dc
 LOC _rc,0
 LOC _r2,16
 LOC _col,32
 LOC _tipb,40
 LOC _tipx,48
 LOC _st,56                # state shown: 1 undo, 2 redo, 4 save, 8 panel, 16 overview, 32 merge; pages, page, zoom
 mov r12,rcx
 inv tab_draw,r12
 cmp qword ptr [rip+pn_host],0 # a pane: the window's toolbar serves it
 jne 9f
 inv pn_barstat,_st        # with panes: the state of the pane it works on
 mov qword ptr [rbp+_tipb],0
 xor eax,eax
 mov [rbp+_rc],rax
 mov eax,[rip+barw]
 mov [rbp+_rc+8],eax
 mov eax,[rip+tbh]
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xFFFFFF
 mov eax,[rip+tbh]
 dec eax
 mov [rbp+_rc+4],eax
 inv fill,r12,_rc,0xDDD9D6
 lea rbx,[rip+buttons]
 SCALE r13d,6
 sub r13d,[rip+tb_scroll]
.Lbar_next:
 movzx edi,word ptr [rbx]
 cmp edi,0xFFFF
 je .Lbar_right
 call bw
 mov esi,eax               # width
 mov [rbp+_rc],r13d
 add r13d,esi
 mov [rbp+_rc+8],r13d
 cmp edi,[rip+hotbtn]      # remember it for the tip
 jne 15f
 mov [rbp+_tipb],rbx
 mov eax,[rbp+_rc]
 mov [rbp+_tipx],eax
15:
 SCALE ecx,4
 mov [rbp+_rc+4],ecx
 mov eax,[rip+tbh]
 sub eax,ecx
 dec eax
 mov [rbp+_rc+12],eax
 test edi,edi              # separator
 jnz 2f
 mov eax,[rbp+_rc]
 add eax,[rbp+_rc+8]
 sar eax,1
 mov [rbp+_rc],eax
 inc eax
 mov [rbp+_rc+8],eax
 SCALE ecx,12
 mov [rbp+_rc+4],ecx
 mov eax,[rip+tbh]
 sub eax,ecx
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xDDD9D6
 jmp .Lbar_skip
2: mov dword ptr [rbp+_col],0x3A3430
 xor r14d,r14d             # 1 = selected
 cmp edi,[rip+mode]
 sete r14b
 cmp edi,60
 jne 21f
 mov r14d,[rbp+_st]
 shr r14d,3
 and r14d,1
21: lea eax,[rdi-47]
 cmp eax,2
 ja 210f
 lea rcx,[rip+tx_bold]
 mov r14d,[rcx+rax*4]
210: cmp edi,35
 jne 211f
 mov r14d,[rbp+_st]
 shr r14d,4
 and r14d,1
211: cmp edi,61
 jne 22f
 mov r14d,[rbp+_st]
 shr r14d,5
 and r14d,1
22: cmp edi,70             # lit: a new version is waiting, grey: busy
 jne 23f
 mov r14d,[rip+upd_new]
 cmp dword ptr [rip+upd_busy],0
 jne 4f
23: lea eax,[rdi-40]
 cmp eax,[rip+coloridx]
 jne 3f
 mov r14d,1
3: cmp edi,20              # enabled?
 jne 3f
 test byte ptr [rbp+_st],1
 jz 4f
3: cmp edi,21
 jne 3f
 test byte ptr [rbp+_st],2
 jz 4f
3: cmp edi,2
 jne 3f
 test byte ptr [rbp+_st],4
 jz 4f
3: test r14d,r14d
 jz 3f
 inv fill,r12,_rc,0xFBEBDD
 mov dword ptr [rbp+_col],0xB85A1A
 jmp 5f
3: cmp edi,[rip+hotbtn]
 jne 5f
 inv fill,r12,_rc,0xF4F1EF
 jmp 5f
4: mov dword ptr [rbp+_col],0xBDB7B2
5: lea eax,[rdi-40]
 cmp eax,3
 ja 6f
 # colour swatch
 lea rdx,[rip+colors]
 cmp dword ptr [rip+mode],M_HIGH
 jne 55f
 lea rdx,[rip+hcolors]
55: inv SetDCBrushColor,r12,"dword ptr [rdx+rax*4]"
 inv GetStockObject,18
 inv SelectObject,r12,rax
 inv GetStockObject,8      # NULL_PEN
 inv SelectObject,r12,rax
 SCALE ecx,9
 mov r8d,[rbp+_rc]
 add r8d,[rbp+_rc+8]
 sar r8d,1
 mov r9d,[rip+tbh]
 sar r9d,1
 mov edx,r9d
 sub edx,ecx
 mov r10d,r8d
 sub r10d,ecx
 add r8d,ecx
 inc r8d
 add r9d,ecx
 inc r9d
 mov r11d,r9d
 mov r9d,r8d
 mov r8d,edx
 mov edx,r10d
 inv Ellipse,r12,rdx,r8,r9,r11
 jmp .Lbar_skip
6: inv SetTextColor,r12,"dword ptr [rbp+_col]"
 cmp edi,45
 je 7f
 inv SelectObject,r12,[rip+font_ico]
 mov rax,[rbp+_rc]
 mov [rbp+_r2],rax
 mov rax,[rbp+_rc+8]
 mov [rbp+_r2+8],rax
 cmp dword ptr [rip+tb_compact],0 # icon only: centre it
 jne 65f
 cmp byte ptr [rbx+8],0
 je 65f
 SCALE ecx,30
 mov [rbp+_r2+12],ecx
65: cmp edi,14              # the stamp: drawn, the icon font has none
 jne 66f
 inv stamp_icon,r12,_r2,"dword ptr [rbp+_col]"
 jmp 67f
66: lea rdx,[rbx+4]
 inv DrawTextW,r12,rdx,1,_r2,0x25
67: lea eax,[rdi-M_TEXT]     # text, pen, highlighter: their colour, and a mark for their options
 cmp eax,2
 ja 671f
 call .Lbar_tool
671: cmp dword ptr [rip+tb_compact],0
 jne .Lbar_skip
 cmp byte ptr [rbx+8],0
 je .Lbar_skip
 inv SelectObject,r12,[rip+font_ui]
 SCALE ecx,29
 mov [rbp+_rc+4],ecx
 lea rcx,[rbx+8]
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x25
 jmp .Lbar_skip
7: STR rcx,"%upt"          # current text size
 call u8w
 mov r8d,[rip+textsize]
 inv wsprintfW,+statbuf,rax,r8
 inv SelectObject,r12,[rip+font_ui]
 inv DrawTextW,r12,+statbuf,~0,_rc,0x25
.Lbar_skip:
 add rbx,32
 jmp .Lbar_next
.Lbar_tool:                # edi = tool, _r2 = its icon's box, r14d = 1 when it is the tool in use
 push rbx
 sub rsp,48
 lea rdx,[rip+colors]
 cmp edi,M_HIGH
 jne .Lbt_have
 lea rdx,[rip+hcolors]
.Lbt_have: mov eax,[rip+coloridx]
 mov ebx,[rdx+rax*4]
 SCALE r8d,8
 SCALE r9d,6
 SCALE r10d,3
 mov eax,[rbp+_rc]
 add eax,[rbp+_rc+8]
 sar eax,1
 mov ecx,eax
 sub ecx,r8d
 add eax,r8d
 mov [rbp+_r2],ecx
 mov [rbp+_r2+8],eax
 mov eax,[rbp+_r2+12]
 sub eax,r9d
 mov [rbp+_r2+4],eax
 add eax,r10d
 mov [rbp+_r2+12],eax
 inv fill,r12,_r2,rbx
 test r14d,r14d
 jz .Lbt_end
 SCALE r8d,13              # in use: a small arrow, its options open from here
 SCALE r9d,12              # (SCALE takes eax: the sizes first)
 SCALE r10d,4
 mov eax,[rbp+_rc+8]
 sub eax,r8d
 mov [rbp+_r2],eax
 add eax,r9d
 mov [rbp+_r2+8],eax
 mov eax,[rbp+_rc+4]
 add eax,r10d
 mov [rbp+_r2+4],eax
 add eax,r9d
 mov [rbp+_r2+12],eax
 inv SelectObject,r12,[rip+font_sm_ico]
 inv SetTextColor,r12,0x8A827C
 inv DrawTextW,r12,+bar_chev,1,_r2,0x25
.Lbt_end: add rsp,48
 pop rbx
 ret
.section .rdata,"dr"
 .p2align 1
bar_chev: .short 0xE70D
.text
.Lbar_right:
 cmp dword ptr [rbp+_st+4],0
 je 8f
 SCALE ecx,116             # no room left for the counter: leave it out
 add ecx,r13d
 cmp ecx,[rip+barw]
 jg 8f
 STR rcx,"%u / %u  ·  %u%%"
 call u8w
 mov rdx,rax
 mov r8d,[rbp+_st+8]
 inc r8d
 mov r9d,[rbp+_st+4]
 mov r10d,[rbp+_st+12]
 inv wsprintfW,+statbuf,rdx,r8,r9,r10
 mov [rbp+_rc],r13d
 mov dword ptr [rbp+_rc+4],0
 mov eax,[rip+tbh]
 mov [rbp+_rc+12],eax
 SCALE ecx,16
 mov eax,[rip+barw]
 sub eax,ecx
 mov [rbp+_rc+8],eax
 inv SelectObject,r12,[rip+font_ui]
 inv SetTextColor,r12,0x6A625C
 inv DrawTextW,r12,+statbuf,~0,_rc,0x26
8: cmp dword ptr [rip+tb_scroll],0 # arrows where buttons are hidden
 jle 82f
 xor ecx,ecx
 mov edx,0xE76B
 call .Lbar_arrow
82: mov eax,[rip+tb_total]
 sub eax,[rip+tb_scroll]
 cmp eax,[rip+barw]
 jle 83f
 SCALE ecx,18
 neg ecx
 add ecx,[rip+barw]
 mov edx,0xE76C
 call .Lbar_arrow
83: mov rbx,[rbp+_tipb]    # icons only: the name of the button under the pointer
 test rbx,rbx
 jz 9f
 cmp dword ptr [rip+drag],D_NONE
 jne 9f
 cmp dword ptr [rip+tip_on],0 # rested on it: name, shortcut and what it does
 je 86f
 inv tip_draw,r12,rbx,"dword ptr [rbp+_tipx]"
 LEAVE_
86: cmp dword ptr [rip+tb_compact],0
 je 9f
 cmp byte ptr [rbx+8],0
 je 9f
 cmp dword ptr [rip+drag],D_NONE
 jne 9f
 lea rcx,[rbx+8]
 call u8w
 mov rsi,rax
 inv SelectObject,r12,[rip+font_ui]
 xor eax,eax
 mov [rbp+_rc],rax
 mov [rbp+_rc+8],rax
 inv DrawTextW,r12,rsi,~0,_rc,0x420 # measure
 mov r13d,[rbp+_rc+8]
 mov r14d,[rbp+_rc+12]
 SCALE ecx,7
 lea r13d,[r13+rcx*2]
 SCALE ecx,3
 lea r14d,[r14+rcx*2]
 SCALE r8d,2
 mov edx,[rip+barw]
 sub edx,r13d
 sub edx,r8d
 mov eax,[rbp+_tipx]
 cmp eax,edx
 jle 84f
 mov eax,edx
84: cmp eax,r8d
 jge 85f
 mov eax,r8d
85: mov [rbp+_rc],eax
 add eax,r13d
 mov [rbp+_rc+8],eax
 SCALE ecx,4
 add ecx,[rip+barh]
 mov [rbp+_rc+4],ecx
 add ecx,r14d
 mov [rbp+_rc+12],ecx
 inv fill,r12,_rc,0x3A3430
 inv SetTextColor,r12,0xFFFFFF
 inv DrawTextW,r12,rsi,~0,_rc,0x25
9: LEAVE_
.Lbar_arrow:               # ecx = left edge, edx = glyph: white strip with a chevron
 push rbx
 sub rsp,48                 # DrawTextW takes a fifth argument
 mov [rbp+_col],edx
 mov [rbp+_rc],ecx
 SCALE eax,18
 add eax,ecx
 mov [rbp+_rc+8],eax
 mov dword ptr [rbp+_rc+4],0
 mov eax,[rip+tbh]
 dec eax
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xFFFFFF
 inv SelectObject,r12,[rip+font_ico]
 inv SetTextColor,r12,0x8A827C
 inv DrawTextW,r12,_col,1,_rc,0x25
 add rsp,48
 pop rbx
 ret

# ---- responsive toolbar ---------------------------------------------------------------
# When the buttons and the page counter do not fit, the bar gets lower and shows icons
# only (the name appears as a tip under the pointer). What still does not fit can be
# swiped sideways with inertia, or moved with the wheel over the bar.
bw:                        # rbx = button -> eax = its width in pixels
 movzx eax,word ptr [rbx+2]
 cmp dword ptr [rip+tb_compact],0
 je 3f
 sub eax,4                 # colours and sizes: a little narrower
 cmp word ptr [rbx],0
 jne 2f
 mov eax,7                 # separator
2: cmp byte ptr [rbx+8],0
 je 3f
 mov eax,34                # labelled button: the icon alone
3: jmp sc
bar_width:                 # eax = width of all buttons with the margins, in pixels
 push rbx
 push rsi
 SCALE esi,12
 lea rbx,[rip+buttons]
2: cmp word ptr [rbx],0xFFFF
 je 3f
 call bw
 add esi,eax
 add rbx,32
 jmp 2b
3: mov eax,esi
 pop rsi
 pop rbx
 ret
bar_clamp:                 # keeps [tb_scroll] in 0 .. hidden part
 mov eax,[rip+tb_total]
 sub eax,[rip+clientw]
 jg 2f
 xor eax,eax
2: cmp [rip+tb_scroll],eax
 jle 3f
 mov [rip+tb_scroll],eax
3: cmp dword ptr [rip+tb_scroll],0
 jge 4f
 mov dword ptr [rip+tb_scroll],0
4: ret
PROC bar_layout            # the bar for the current window width
 mov dword ptr [rip+tb_compact],0
 call bar_width
 mov ebx,eax
 SCALE ecx,110             # room for "page / pages  ·  zoom"
 add ebx,ecx
 SCALE ecx,54
 cmp ebx,[rip+barw]
 jle 2f
 mov dword ptr [rip+tb_compact],1
 SCALE ecx,40
2: cmp qword ptr [rip+pn_host],0 # a pane: no toolbar of its own
 je 21f
 xor ecx,ecx
21: mov [rip+tbh],ecx
 mov eax,2                 # the strip: two tabs, or one in panes and split-off windows
 cmp qword ptr [rip+pn_host],0
 jne 22f
 cmp dword ptr [rip+pn_n],1
 ja 22f
 cmp dword ptr [rip+tab_solo],0
 je 23f
22: mov eax,1
23: mov [rip+tab_min],eax
 cmp [rip+tab_n],eax
 jb 3f
 SCALE eax,32              # the tab strip
 add ecx,eax
3: mov [rip+barh],ecx
 call bar_width
 mov [rip+tb_total],eax
 call bar_clamp
 LEAVE_
PROC bar_down              # ecx, edx = pointer pressed in the bar
 mov r12d,ecx
 mov r13d,edx
 mov dword ptr [rip+tip_on],0
 inv KillTimer,[rip+hwnd],4
 mov eax,[rip+tb_total]
 cmp eax,[rip+barw]
 jg 2f
 inv bar_hit,r12,r13       # everything visible: act at once
 test eax,eax
 jz 9f
 inv bar_cmd,eax
 LEAVE_
2: inv KillTimer,[rip+hwnd],3 # it may slide: a click is decided when released
 mov [rip+dragx],r12d
 mov [rip+tb_x0],r12d
 mov [rip+tb_y0],r13d
 mov dword ptr [rip+tb_moved],0
 xor eax,eax
 mov [rip+tb_v],rax
 call now
 movsd [rip+tb_t],xmm0
 mov dword ptr [rip+drag],D_BAR
 inv SetCapture,[rip+hwnd]
9: LEAVE_
PROC bar_drag              # ecx = pointer x while the bar is held
 mov r12d,ecx
 cmp dword ptr [rip+tb_moved],0
 jne 2f
 mov eax,ecx
 sub eax,[rip+tb_x0]
 cdq
 xor eax,edx
 sub eax,edx
 mov ebx,eax
 SCALE ecx,5
 cmp ebx,ecx
 jl 9f                     # still a click
 mov dword ptr [rip+tb_moved],1
 mov dword ptr [rip+hotbtn],0
 call set_cursor
2: mov esi,r12d
 sub esi,[rip+dragx]
 jz 9f
 mov [rip+dragx],r12d
 sub [rip+tb_scroll],esi
 call bar_clamp
 call now
 movapd xmm3,xmm0
 subsd xmm0,[rip+tb_t]
 ucomisd xmm0,[rip+c0001]
 jb 3f
 movsd [rip+tb_t],xmm3
 mov eax,esi
 neg eax
 cvtsi2sd xmm1,eax
 divsd xmm1,xmm0
 addsd xmm1,[rip+tb_v]
 mulsd xmm1,[rip+chalf]
 movsd [rip+tb_v],xmm1
3: call redraw
9: LEAVE_
PROC bar_up                # the bar is let go
 cmp dword ptr [rip+tb_moved],0
 jne 2f
 inv bar_hit,"dword ptr [rip+tb_x0]","dword ptr [rip+tb_y0]"
 test eax,eax
 jz 9f
 inv bar_cmd,eax
 jmp 9f
2: call now
 movapd xmm1,xmm0
 subsd xmm0,[rip+tb_t]
 ucomisd xmm0,[rip+c006]   # held still before letting go: no flick
 ja 9f
 movsd xmm0,[rip+tb_v]
 mulsd xmm0,xmm0
 ucomisd xmm0,[rip+c4e4]
 jb 9f
 movsd [rip+tb_t],xmm1
 cvtsi2sd xmm0,dword ptr [rip+tb_scroll]
 movsd [rip+tb_f],xmm0
 inv SetTimer,[rip+hwnd],3,10,0
9: call redraw
 LEAVE_
PROC bar_fling             # timer 3: the bar slides on after a flick
 call now
 movapd xmm1,xmm0
 subsd xmm0,[rip+tb_t]
 movsd [rip+tb_t],xmm1
 minsd xmm0,[rip+c006]
 movsd xmm2,[rip+tb_v]
 movapd xmm1,xmm2
 mulsd xmm1,xmm0
 addsd xmm1,[rip+tb_f]
 movsd [rip+tb_f],xmm1
 cvtsd2si eax,xmm1
 mov [rip+tb_scroll],eax
 mov esi,eax
 mulsd xmm0,[rip+c4]       # friction
 movsd xmm1,[rip+c1]
 subsd xmm1,xmm0
 mulsd xmm2,xmm1
 movsd [rip+tb_v],xmm2
 call bar_clamp
 call redraw
 cmp [rip+tb_scroll],esi
 jne 2f                    # reached an end
 movsd xmm0,[rip+tb_v]
 mulsd xmm0,xmm0
 ucomisd xmm0,[rip+c900]
 jae 9f
2: inv KillTimer,[rip+hwnd],3
9: LEAVE_
PROC bar_wheel             # ecx = wheel delta over the bar -> eax = 1 when the bar moved
 mov ebx,ecx
 xor eax,eax
 mov edx,[rip+tb_total]
 cmp edx,[rip+barw]
 jle 9f
 inv KillTimer,[rip+hwnd],3
 SCALE eax,48
 imul ebx
 mov ecx,120
 idiv ecx
 sub [rip+tb_scroll],eax
 call bar_clamp
 call redraw
 mov eax,1
9: LEAVE_
PROC track_leave,32        # ask for WM_MOUSELEAVE, to drop the hover and its tip
 LOC _tme,0
 mov dword ptr [rbp+_tme],24
 mov dword ptr [rbp+_tme+4],2
 mov rax,[rip+hwnd]
 mov [rbp+_tme+8],rax
 mov qword ptr [rbp+_tme+16],0
 inv TrackMouseEvent,_tme
 LEAVE_

# ---- painting -------------------------------------------------------------------------------
# blit: rcx = dc, rdx = slot, r8 = RECT* destination {x,y,w,h}
PROC blit
 mov r10,[rdx+C_BMI]
 mov r11,[rdx+C_BITS]
 test r11,r11
 jz 2f
 mov eax,[r10+4]
 mov ebx,[r10+8]
 mov esi,ebx
 neg esi
 cmovs esi,ebx
 mov edi,eax
 mov r12,rcx
 mov r13,r8
 mov r14,r10
 mov r15,r11
 inv SetStretchBltMode,r12,3
 inv StretchDIBits,r12,"dword ptr [r13]","dword ptr [r13+4]","dword ptr [r13+8]","dword ptr [r13+12]",0,0,rdi,rsi,r15,r14,0,0xCC0020
2: LEAVE_
PROC paint_pages,80        # rcx = dc
 LOC _rc,0
 LOC _r2,16
 LOC _w,32
 LOC _h,36
 LOC _x,40
 LOC _y,44
 mov r12,rcx
 mov ebx,[rip+vis0]
.Lpp_next:
 cmp ebx,[rip+vis1]
 ja .Lpp_done
 cmp ebx,[rip+npages]
 jae .Lpp_done
 call page_px
 mov [rbp+_w],eax
 mov [rbp+_h],edx
 call page_xy
 mov [rbp+_x],r8d
 mov [rbp+_y],r9d
 dec r8d                   # thin border + white paper
 dec r9d
 mov [rbp+_rc],r8d
 mov [rbp+_rc+4],r9d
 mov eax,[rbp+_w]
 lea eax,[rax+r8+2]
 mov [rbp+_rc+8],eax
 mov eax,[rbp+_h]
 lea eax,[rax+r9+2]
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xC4BEBA
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFFFFFF
 xor ecx,ecx
 call slot_find
 test rax,rax
 jz 2f
 inc dword ptr [rip+usetick]
 mov ecx,[rip+usetick]
 mov [rax+C_USE],ecx
 lea r8,[rbp+_r2]
 mov ecx,[rbp+_x]
 mov [r8],ecx
 mov ecx,[rbp+_y]
 mov [r8+4],ecx
 mov ecx,[rbp+_w]
 mov [r8+8],ecx
 mov ecx,[rbp+_h]
 mov [r8+12],ecx
 mov rdx,rax
 mov rcx,r12
 call blit
2: mov eax,[rbp+_w]        # sharp detail on top when the base is reduced
 mov ecx,[rbp+_h]
 imul rax,rcx
 cmp rax,MAXBASE
 jbe 3f
 mov ecx,1
 call slot_find
 test rax,rax
 jz 3f
 mov r13,rax
 inc dword ptr [rip+usetick]
 mov ecx,[rip+usetick]
 mov [r13+C_USE],ecx
 .macro DMAP src,full,size,org,dst
 movsxd rax,dword ptr [r13+\src]
 movsxd rcx,dword ptr [rbp+\size]
 imul rax,rcx
 cqo
 movsxd rcx,dword ptr [r13+\full]
 idiv rcx
 .ifnb \org
 add eax,[rbp+\org]
 .endif
 mov [rbp+_r2+\dst],eax
 .endm
 DMAP C_X,C_FW,_w,_x,0
 DMAP C_Y,C_FH,_h,_y,4
 DMAP C_RW,C_FW,_w,,8
 DMAP C_RH,C_FH,_h,,12
 inv blit,r12,r13,_r2
3: inc ebx
 jmp .Lpp_next
.Lpp_done:
 LEAVE_
# paint_ov: rcx = dc. Overview: page numbers, a frame on the page it was entered from
#  and on the page under the pointer
PROC paint_ov,64
 LOC _rc,0
 LOC _f,16
 mov r12,rcx
 or r15d,-1
 cmp dword ptr [rip+st_in],0
 je 2f
 mov eax,[rip+cury]
 cmp eax,[rip+barh]
 jl 2f
 inv pick_page,"dword ptr [rip+curx]","dword ptr [rip+cury]"
 mov r15d,eax
2: inv SelectObject,r12,[rip+font_ui]
 inv SetTextColor,r12,0x6A625C
 mov ebx,[rip+vis0]
3: cmp ebx,[rip+vis1]
 ja 9f
 cmp ebx,[rip+npages]
 jae 9f
 call page_px
 mov r13d,eax
 mov r14d,edx
 call page_xy
 mov [rbp+_rc],r8d
 mov [rbp+_rc+4],r9d
 add r8d,r13d
 add r9d,r14d
 mov [rbp+_rc+8],r8d
 mov [rbp+_rc+12],r9d
 mov esi,0xD77800          # where the reading view was
 SCALE edi,3
 cmp ebx,[rip+ov_page]
 je 4f
 mov esi,0xE0B78A          # under the pointer
 SCALE edi,2
 cmp ebx,r15d
 jne 5f
4: inv frame,r12,_rc,rsi,rdi
5: SCALE eax,4             # the number below
 add [rbp+_rc+12],eax
 mov eax,[rbp+_rc+12]
 mov [rbp+_rc+4],eax
 SCALE eax,20
 add [rbp+_rc+12],eax
 STR rcx,"%u"
 call u8w
 lea r8d,[rbx+1]
 inv wsprintfW,+statbuf,rax,r8
 inv DrawTextW,r12,+statbuf,~0,_rc,0x25
 inc ebx
 jmp 3b
9: LEAVE_
PROC frame,16              # rcx = dc, rdx = RECT* (inner), r8d = colour, r9d = thickness
 LOC _r,0
 mov rbx,rcx
 mov rsi,rdx
 mov r12d,r8d
 mov r13d,r9d
 mov eax,[rsi]             # top
 sub eax,r13d
 mov [rbp+_r],eax
 mov edx,[rsi+4]
 sub edx,r13d
 mov [rbp+_r+4],edx
 mov ecx,[rsi+8]
 add ecx,r13d
 mov [rbp+_r+8],ecx
 mov ecx,[rsi+4]
 mov [rbp+_r+12],ecx
 inv fill,rbx,_r,r12
 mov eax,[rsi+12]          # bottom
 mov [rbp+_r+4],eax
 add eax,r13d
 mov [rbp+_r+12],eax
 inv fill,rbx,_r,r12
 mov eax,[rsi+4]           # left
 mov [rbp+_r+4],eax
 mov eax,[rsi+12]
 mov [rbp+_r+12],eax
 mov eax,[rsi]
 mov [rbp+_r+8],eax
 inv fill,rbx,_r,r12
 mov eax,[rsi+8]           # right
 mov [rbp+_r],eax
 add eax,r13d
 mov [rbp+_r+8],eax
 inv fill,rbx,_r,r12
 LEAVE_
# overlays: hovered line, stroke and highlight in progress, scroll thumb
PROC paint_overlay,64      # rcx = dc
 LOC _rc,0
 LOC _pen,16
 LOC _old,24
 mov r12,rcx
 cmp dword ptr [rip+ov_on],0
 je 15f
 inv paint_ov,r12
 jmp 5f
15: cmp dword ptr [rip+hov_on],0
 je 2f
 inv grp_rect,_rc
 inv GetStockObject,5      # NULL_BRUSH
 inv SelectObject,r12,rax
 SCALE edx,1
 inv CreatePen,0,edx,0xE08A3C
 mov [rbp+_pen],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 mov edx,[rbp+_rc]
 sub edx,3
 mov r8d,[rbp+_rc+4]
 sub r8d,2
 mov r9d,[rbp+_rc+8]
 add r9d,3
 mov eax,[rbp+_rc+12]
 add eax,2
 inv Rectangle,r12,rdx,r8,r9,rax
 call .Lov_free
2: cmp dword ptr [rip+drag],D_PEN
 jne 4f
 mov ebx,[rip+pen_page]
 xor esi,esi
 lea rdi,[rip+penpx]
3: cmp esi,[rip+pen_n]
 jae 35f
 mov eax,esi
 shl eax,4
 lea rdx,[rip+penpts]
 movsd xmm0,[rdx+rax]
 movsd xmm1,[rdx+rax+8]
 call user2client
 mov [rdi+rsi*8],eax
 mov [rdi+rsi*8+4],edx
 inc esi
 jmp 3b
35: call ui_color
 call pen_width
 mulsd xmm0,[rip+scale]
 cvtsd2si edx,xmm0
 cmp edx,1
 jge 36f
 mov edx,1
36: inv CreatePen,0,edx,"dword ptr [rip+ed_color]"
 mov [rbp+_pen],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 inv Polyline,r12,+penpx,"dword ptr [rip+pen_n]"
 call .Lov_free
4: cmp dword ptr [rip+drag],D_HIGH
 jne 5f
 cmp dword ptr [rip+mode],M_CAP
 jne 40f
 inv cap_paint,r12
 jmp 5f
40: inv hl_rect,_rc
 mov esi,0xA000C9          # PATAND: a highlight shows what is under it
 cmp dword ptr [rip+mode],M_MASK
 jne 41f
 mov esi,0xF00021          # PATCOPY: a mask hides it
 xor eax,eax
 mov [rip+ed_color],eax
 jmp 42f
41: lea rcx,[rbp+_rc]
 call hl_shape_c
 call ui_color
42: inv CreateSolidBrush,"dword ptr [rip+ed_color]"
 mov [rbp+_pen],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 mov r9d,[rbp+_rc+8]
 sub r9d,[rbp+_rc]
 mov eax,[rbp+_rc+12]
 sub eax,[rbp+_rc+4]
 inv PatBlt,r12,"dword ptr [rbp+_rc]","dword ptr [rbp+_rc+4]",r9,rax,rsi
 call .Lov_free
5: inv paint_stamp,r12
 inv paint_sel,r12
 inv pk_paint,r12
 call thumb                # scroll thumb
 test eax,eax
 jz 9f
 mov [rbp+_rc+4],eax
 add eax,edx
 mov [rbp+_rc+12],eax
 SCALE ecx,9
 mov eax,[rip+clientw]
 sub eax,ecx
 mov [rbp+_rc],eax
 SCALE ecx,6
 add ecx,[rbp+_rc]
 mov [rbp+_rc+8],ecx
 mov r8d,0xA39C97
 cmp dword ptr [rip+drag],D_THUMB
 jne 6f
 mov r8d,0x6A625C
6: inv fill,r12,_rc,r8
9: LEAVE_
.Lov_free:                 # local helper: needs its own shadow space
 sub rsp,40
 inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_pen]
 add rsp,40
 ret
pen_width:                 # -> xmm0 = stroke width in DIP: pen_sz tenths of a point * 96/72
 mov eax,[rip+pen_sz]
 cvtsi2sd xmm0,eax
 mulsd xmm0,[rip+c_pw]
 ret
.section .rdata,"dr"
 .p2align 3
c_pw: .double 0.13333333333333333
.text
thumb:                     # -> eax = top (0 = none), edx = height, in client pixels
 mov r9d,[rip+doch]
 mov r11d,[rip+scrolly]
 xor eax,eax               # (a row alone, in the middle: above the start)
 test r11d,r11d
 cmovs r11d,eax
thumb_calc:                # r9d = content height, r11d = scroll position
 mov r8d,[rip+clienth]
 sub r8d,[rip+barh]
 mov ecx,r9d
 sub r9d,r8d
 jle 3f
 mov eax,r8d
 imul rax,rax
 xor edx,edx
 div rcx
 mov r10d,eax
 SCALE ecx,36
 cmp r10d,ecx
 cmovl r10d,ecx
 mov eax,r8d
 sub eax,r10d
 movsxd rax,eax
 movsxd rcx,r11d
 imul rax,rcx
 cqo
 movsxd rcx,r9d
 idiv rcx
 add eax,[rip+barh]
 mov edx,r10d
 ret
3: xor eax,eax
 ret
# hl_shape_u: rcx = box in user space (y up, ordered): what the highlighter puts down,
#  the box itself, a line along its bottom, or one through its middle (hl_style)
hl_shape_u:
 mov eax,[rip+hl_style]
 test eax,eax
 jz 9f
 movsd xmm0,[rcx+24]       # thickness: 8 % of the height, at least a point
 subsd xmm0,[rcx+8]
 mulsd xmm0,[rip+c_hlt]
 maxsd xmm0,[rip+c1]
 movsd xmm1,[rcx+8]        # underline: from the bottom up
 cmp eax,1
 je 2f
 movsd xmm1,[rcx+8]        # strike out: round the middle
 addsd xmm1,[rcx+24]
 mulsd xmm1,[rip+c_hlh]
 movapd xmm2,xmm0
 mulsd xmm2,[rip+c_hlh]
 subsd xmm1,xmm2
2: movsd [rcx+8],xmm1
 addsd xmm1,xmm0
 movsd [rcx+24],xmm1
9: ret
# hl_shape_c: rcx = RECT* on screen (y down): the same while it is drawn
hl_shape_c:
 mov eax,[rip+hl_style]
 test eax,eax
 jz 9f
 mov r8d,[rcx+12]
 sub r8d,[rcx+4]
 imul r8d,r8d,8
 push rax
 mov eax,r8d
 cdq
 mov r8d,100
 idiv r8d
 mov r8d,eax
 pop rax
 cmp r8d,2
 jge 1f
 mov r8d,2
1: cmp eax,1
 jne 2f
 mov edx,[rcx+12]          # underline: up from the bottom
 sub edx,r8d
 mov [rcx+4],edx
 ret
2: mov edx,[rcx+4]         # strike out
 add edx,[rcx+12]
 sar edx,1
 mov eax,r8d
 sar eax,1
 sub edx,eax
 mov [rcx+4],edx
 add edx,r8d
 mov [rcx+12],edx
9: ret
.section .rdata,"dr"
 .p2align 3
c_hlt: .double 0.08
c_hlh: .double 0.5
.text
PROC hl_rect               # rcx = RECT* from the highlight drag, ordered
 mov eax,[rip+dragx]
 mov edx,[rip+curx]
 cmp eax,edx
 jle 2f
 xchg eax,edx
2: mov [rcx],eax
 mov [rcx+8],edx
 mov eax,[rip+dragy]
 mov edx,[rip+cury]
 cmp eax,edx
 jle 3f
 xchg eax,edx
3: mov [rcx+4],eax
 mov [rcx+12],edx
 LEAVE_
PROC on_paint,112
 LOC _ps,0
 LOC _rc,80
 inv BeginPaint,[rip+hwnd],_ps
 mov r12,rax
 mov rbx,[rip+backdc]
 test rbx,rbx
 jz 9f
 inv EnterCriticalSection,+g_lock
 xor eax,eax
 mov [rbp+_rc],rax
 mov eax,[rip+clientw]
 mov [rbp+_rc+8],eax
 mov eax,[rip+clienth]
 mov [rbp+_rc+12],eax
 inv fill,rbx,_rc,0xEBE7E4
 inv SetBkMode,rbx,1
 cmp dword ptr [rip+mg_on],0
 je 15f
 inv paint_merge,rbx
 jmp 3f
15: cmp dword ptr [rip+npages],0
 je 2f
 inv paint_pages,rbx
 inv paint_overlay,rbx
 inv fd_paint,rbx
 inv pan_paint,rbx
 inv ph_paint,rbx
 jmp 3f
2: cmp dword ptr [rip+bz_on],0 # a file is on its way
 jne 3f
 inv rc_paint,rbx          # the files opened last
 mov esi,eax
 inv SelectObject,rbx,[rip+font_big]
 inv SetTextColor,rbx,0x7A726C
 STR rcx,"PDF 파일을 여기로 끌어다 놓거나 Ctrl+O로 여세요"
 call u8w
 mov rdi,rax
 mov edx,0x25
 test esi,esi
 jz 21f
 mov [rbp+_rc+4],esi       # under the list
 mov edx,0x21
21: inv DrawTextW,rbx,rdi,~0,_rc,rdx
3: inv LeaveCriticalSection,+g_lock
 inv toast_paint,rbx
 inv draw_bar,rbx
 inv pn_mark,rbx
 inv BitBlt,r12,0,0,"dword ptr [rip+barw]","dword ptr [rip+tbh]",rbx,0,0,0xCC0020 # the toolbar
 mov esi,[rip+clienth]
 sub esi,[rip+tbh]
 inv BitBlt,r12,0,"dword ptr [rip+tbh]","dword ptr [rip+clientw]",rsi,rbx,0,"dword ptr [rip+tbh]",0xCC0020
 call pn_check             # with panes: tools and state to the others
9: inv EndPaint,[rip+hwnd],_ps
 LEAVE_
PROC on_size               # ecx = width, edx = height
 test ecx,ecx
 jz 9f
 test edx,edx
 jz 9f
 mov esi,ecx
 mov edi,edx
 inv GetDC,[rip+hwnd]
 mov rbx,rax
 cmp qword ptr [rip+backdc],0
 jne 2f
 inv CreateCompatibleDC,rbx
 mov [rip+backdc],rax
2: mov r13d,[rip+pn_barw]   # the toolbar may reach past this pane
 cmp r13d,esi
 cmovl r13d,esi
 inv CreateCompatibleBitmap,rbx,r13,rdi
 mov r12,rax
 inv SelectObject,[rip+backdc],rax
 mov rcx,[rip+backbmp]
 mov [rip+backbmp],r12
 test rcx,rcx
 jz 3f
 inv DeleteObject,rcx
3: inv ReleaseDC,[rip+hwnd],rbx
 inv EnterCriticalSection,+g_lock
 mov [rip+clientw],esi
 mov [rip+clienth],edi
 mov [rip+barw],r13d
 call bar_layout
 call pan_fit
 call set_view
 inv LeaveCriticalSection,+g_lock
 call view_changed
 call fd_place
9: LEAVE_

# ---- pointer input ----------------------------------------------------------------------------
PROC pan_start             # ecx, edx = client point
 mov dword ptr [rip+drag],D_PAN
 mov [rip+dragx],ecx
 mov [rip+dragy],edx
 xor eax,eax
 mov [rip+velx],rax
 mov [rip+vely],rax
 call now
 movsd [rip+dragt],xmm0
 inv SetCapture,[rip+hwnd]
 call set_cursor
 LEAVE_
PROC on_ldown              # ecx, edx, r8d = MK_ flags
 mov r12d,ecx
 mov r13d,edx
 mov r14d,r8d
 inv tp_outside,r12,r13    # the tool options go, unless their button is pressed
 inv KillTimer,[rip+hwnd],1
 cmp qword ptr [rip+h_edit],0
 je 2f
 cmp r13d,[rip+barh]       # a text style button, or the text tool's options, keep the editor open
 jge 15f
 inv bar_hit,r12,r13
 cmp eax,M_TEXT
 jne 14f
 cmp eax,[rip+mode]
 je 141f
14: lea ecx,[rax-47]
 cmp ecx,2
 ja 15f
141: inv command,rax
 jmp 9f
15: inv edit_end,1         # clicking elsewhere commits the text
 jmp 9f
2: cmp r13d,[rip+tbh]       # the window's toolbar: the keys stay in the pane it works on
 jge 21f
 cmp dword ptr [rip+pn_act],0
 jne 22f
21: inv SetFocus,[rip+hwnd]
22: cmp r13d,[rip+tbh]
 jge 25f
 inv bar_down,r12,r13
 jmp 9f
25: cmp r13d,[rip+barh]
 jge 3f
 inv tab_down,r12,r13,r14
 jmp 9f
3: cmp dword ptr [rip+mg_on],0
 je 31f
 inv merge_down,r12,r13
 jmp 9f
31: cmp dword ptr [rip+npages],0
 jne 311f
 inv rc_click,r12,r13      # the empty window: a file of the list
 jmp 9f
311: inv ph_in,r12,r13     # the handle at the panel's edge: in or out
 test eax,eax
 jz 312f
 inv command,60
 jmp 9f
312: cmp r12d,[rip+viewx]
 jge 32f
 inv pan_down,r12,r13,r14
 jmp 9f
32: call thumb
 test eax,eax
 jz 4f
 mov esi,eax
 SCALE ecx,14
 add ecx,r12d
 cmp ecx,[rip+clientw]
 jl 4f
 mov eax,r13d              # grab offset inside the thumb
 sub eax,esi
 js 35f
 cmp eax,edx
 jl 36f
35: mov eax,edx
 sar eax,1
36: mov [rip+dragy],eax
 mov dword ptr [rip+drag],D_THUMB
 inv SetCapture,[rip+hwnd]
 inv thumb_move,r13
 jmp 9f
4: cmp dword ptr [rip+ov_on],0 # overview: a drag scrolls, a tap opens the page
 je 41f
 mov [rip+ov_px],r12d
 mov [rip+ov_py],r13d
 jmp 5f
41: cmp dword ptr [rip+space_on],0 # Space held: the pointer moves the view
 jne 5f
 inv GetKeyState,32
 test ax,ax
 js 5f
 cmp dword ptr [rip+mode],M_HAND
 jne 6f
 inv sel_down,r12,r13      # no tool: objects and text
 jmp 9f
5: inv pan_start,r12,r13
 jmp 9f
6: cmp dword ptr [rip+mode],M_TEXT
 jne 65f
 inv text_click,r12,r13
 jmp 9f
65: cmp dword ptr [rip+mode],M_STAMP
 jne 7f
 inv stamp_down,r12,r13
 test eax,eax
 jz 5b                     # outside the paper: pan
 jmp 9f
7: cmp dword ptr [rip+mode],M_CAP # a capture may begin beside the paper, and take what cannot be edited
 je 71f
 inv pick_page,r12,r13
 test eax,eax
 js 5b                     # outside the paper the pen tools pan as well
 mov [rip+pen_page],eax
 mov ecx,eax
 call need_page
 test eax,eax
 jz 9f
71: mov [rip+dragx],r12d
 mov [rip+dragy],r13d
 mov [rip+curx],r12d
 mov [rip+cury],r13d
 mov eax,D_HIGH
 cmp dword ptr [rip+mode],M_HIGH
 je 8f
 cmp dword ptr [rip+mode],M_MASK
 je 8f
 cmp dword ptr [rip+mode],M_CAP
 je 8f
 mov dword ptr [rip+pen_n],0
 inv pen_add,r12,r13
 mov eax,D_PEN
8: mov [rip+drag],eax
 inv SetCapture,[rip+hwnd]
9: LEAVE_
PROC thumb_move            # ecx = client y
 mov ebx,ecx
 call thumb
 test eax,eax
 jz 9f
 mov eax,[rip+clienth]
 sub eax,[rip+barh]
 mov r8d,[rip+doch]
 sub r8d,eax
 sub eax,edx
 jle 9f
 mov r9d,eax
 mov eax,ebx
 sub eax,[rip+dragy]
 sub eax,[rip+barh]
 imul r8d
 idiv r9d
 mov [rip+scrolly],eax
 call pv_one
 jz 5f
 mov eax,[rip+scrolly]
 call pv_at
5: call view_changed
9: LEAVE_
PROC on_move,16            # ecx, edx
 mov r12d,ecx
 mov r13d,edx
 mov [rip+curx],ecx
 mov [rip+cury],edx
 inv ph_hover,r12,r13
 mov eax,[rip+drag]
 cmp eax,D_PAN
 je 2f
 cmp eax,D_PEN
 je 4f
 cmp eax,D_THUMB
 je 5f
 cmp eax,D_HIGH
 je 6f
 cmp eax,D_BAR
 jne 63f
 inv bar_drag,r12
 LEAVE_
63: cmp eax,D_STAMP
 jne 66f
 call redraw
 LEAVE_
66: cmp eax,D_TAB
 jne 67f
 inv tab_dmove,r12,r13
 LEAVE_
67: cmp eax,D_OBJ
 jne 68f
 inv sel_move,r12,r13
 LEAVE_
68: cmp eax,D_BAND
 jne 64f
 inv band_move,r12,r13
 LEAVE_
64: cmp eax,D_PTHUMB
 jb 65f
 inv pan_move,r12,r13
 LEAVE_
65: inv bar_hit,r12,r13
 cmp eax,[rip+hotbtn]
 je 7f
 mov [rip+hotbtn],eax
 call tip_reset             # its tip after a moment
 call track_leave
 call redraw
7: cmp dword ptr [rip+mg_on],0
 je 75f
 inv merge_hover,r12,r13
 LEAVE_
75: cmp dword ptr [rip+npages],0 # the empty window: its list of files
 jne 751f
 inv rc_move,r12,r13
 LEAVE_
751: cmp dword ptr [rip+ov_on],0 # overview: the frame follows the pointer
 je 74f
 mov dword ptr [rip+st_in],1
 call track_leave
 call redraw
 LEAVE_
74: cmp dword ptr [rip+mode],M_STAMP # the stamp follows the pointer
 jne 76f
 mov dword ptr [rip+st_in],1
 call track_leave
 call redraw
 LEAVE_
76: call sel_ok            # no tool: objects first, then text
 jne 77f
 inv sel_hover,r12,r13
 test eax,eax
 jz 77f
 cmp dword ptr [rip+hov_on],0
 je 9f
 mov dword ptr [rip+hov_on],0
 call redraw
 LEAVE_
77: inv hover,r12,r13
 LEAVE_
2: # drag = the paper follows the pointer; remember the speed for the flick
 sub ecx,[rip+dragx]
 sub edx,[rip+dragy]
 mov eax,ecx
 or eax,edx
 jz 9f
 mov esi,ecx
 mov edi,edx
 mov [rip+dragx],r12d
 mov [rip+dragy],r13d
 sub [rip+scrollx],esi
 sub [rip+scrolly],edi
 call now
 movapd xmm6,xmm0
 subsd xmm0,[rip+dragt]
 ucomisd xmm0,[rip+c0001]
 jb 3f
 movsd [rip+dragt],xmm6
 cvtsi2sd xmm1,esi
 divsd xmm1,xmm0
 cvtsi2sd xmm2,edi
 divsd xmm2,xmm0
 movsd xmm3,[rip+velx]
 addsd xmm3,xmm1
 mulsd xmm3,[rip+chalf]
 movsd [rip+velx],xmm3
 movsd xmm3,[rip+vely]
 addsd xmm3,xmm2
 mulsd xmm3,[rip+chalf]
 movsd [rip+vely],xmm3
3: call view_changed
 LEAVE_
4: inv pen_add,r12,r13
 call redraw
 LEAVE_
5: inv thumb_move,r13
 LEAVE_
6: call redraw
9: LEAVE_
PROC on_up,48              # ecx, edx
 LOC _rc,0
 LOC _box,16
 mov r12d,ecx
 mov r13d,edx
 mov ebx,[rip+drag]
 test ebx,ebx
 jz 9f
 mov dword ptr [rip+drag],D_NONE
 inv ReleaseCapture
 call set_cursor
 cmp ebx,D_BAR
 jne 14f
 inv bar_up
 jmp 9f
14: cmp ebx,D_STAMP
 jne 16f
 inv stamp_up,r12,r13
 jmp 9f
16: cmp ebx,D_TAB
 jne 17f
 inv tab_dup,r12,r13
 jmp 9f
17: cmp ebx,D_OBJ
 jne 18f
 call sel_up
 jmp 9f
18: cmp ebx,D_BAND
 jne 15f
 call band_up
 jmp 9f
15: cmp ebx,D_PTHUMB
 jb 2f
 inv pan_up,ebx
 jmp 8f
2: cmp ebx,D_PAN
 jne 4f
 cmp dword ptr [rip+ov_on],0
 je 25f
 SCALE esi,6
 mov eax,r12d
 sub eax,[rip+ov_px]
 mov ecx,eax
 neg ecx
 cmovns eax,ecx
 mov edx,r13d
 sub edx,[rip+ov_py]
 mov ecx,edx
 neg ecx
 cmovns edx,ecx
 cmp eax,edx
 cmovl eax,edx
 cmp eax,esi
 jge 25f
 inv pick_page,r12,r13
 test eax,eax
 js 25f
 inv overview,rax
 jmp 9f
25: call now               # flick: keep moving when released at speed
 subsd xmm0,[rip+dragt]
 ucomisd xmm0,[rip+c006]
 ja 9f
 movsd xmm0,[rip+velx]
 mulsd xmm0,xmm0
 movsd xmm1,[rip+vely]
 mulsd xmm1,xmm1
 addsd xmm0,xmm1
 ucomisd xmm0,[rip+c4e4]
 jb 9f
 cvtsi2sd xmm0,dword ptr [rip+scrollx]
 movsd [rip+fltx],xmm0
 cvtsi2sd xmm0,dword ptr [rip+scrolly]
 movsd [rip+flty],xmm0
 call now
 movsd [rip+dragt],xmm0
 inv SetTimer,[rip+hwnd],1,10,0
 jmp 9f
4: cmp ebx,D_PEN
 jne 5f
 call ui_color
 mov ecx,[rip+ed_color]
 call color_used
 call pen_width
 mulsd xmm0,[rip+p2k]
 movsd [rip+ed_size],xmm0
 lea rax,[rip+ed_stroke]
 lea rcx,[rip+penpts]
 mov edx,[rip+pen_n]
 call do_edit
 jmp 9f
5: cmp ebx,D_HIGH
 jne 8f
 mov [rip+curx],r12d
 mov [rip+cury],r13d
 inv hl_rect,_rc
 mov eax,[rbp+_rc+8]
 sub eax,[rbp+_rc]
 mov ecx,[rbp+_rc+12]
 sub ecx,[rbp+_rc+4]
 cmp eax,3
 jl 51f
 cmp ecx,3
 jge 52f
51: cmp dword ptr [rip+mode],M_CAP
 jne 511f
 inv shot_click,r12,r13
 jmp 8f
511: cmp dword ptr [rip+mode],M_MASK # pressed, not dragged: the line or picture under it is covered
 jne 8f
 mov ecx,r12d
 mov edx,r13d
 call mk_click
 jmp 8f
52: cmp dword ptr [rip+mode],M_CAP
 jne 53f
 inv shot_drag,_rc
 jmp 8f
53: mov ebx,[rip+pen_page]
 mov ecx,[rbp+_rc]
 mov edx,[rbp+_rc+4]
 call page_uv
 call pk_user
 movsd [rbp+_box],xmm0
 movsd [rbp+_box+8],xmm1
 mov ecx,[rbp+_rc+8]
 mov edx,[rbp+_rc+12]
 call page_uv
 call pk_user
 movsd [rbp+_box+16],xmm0
 movsd [rbp+_box+24],xmm1
 lea rcx,[rbp+_box]
 call normbox
 cmp dword ptr [rip+mode],M_MASK
 jne 55f
 movups xmm0,[rbp+_box]    # the whole box, in black
 movups xmm1,[rbp+_box+16]
 lea rcx,[rip+mk_box]
 movups [rcx],xmm0
 movups [rcx+16],xmm1
 mov dword ptr [rip+mk_n],1
 lea rax,[rip+ed_mask]
 lea rcx,[rip+mk_n]
 call do_edit
 jmp 8f
55: lea rcx,[rbp+_box]
 call hl_shape_u
 call ui_color
 mov ecx,[rip+ed_color]
 call color_used
 lea rax,[rip+ed_highlight]
 lea rcx,[rbp+_box]
 call do_edit
8: call redraw
9: LEAVE_
PROC on_timer              # inertia after a flick
 call now
 movapd xmm6,xmm0
 subsd xmm0,[rip+dragt]
 movsd [rip+dragt],xmm6
 minsd xmm0,[rip+c006]
 movsd xmm1,[rip+velx]
 movapd xmm2,xmm1
 mulsd xmm1,xmm0
 movsd xmm3,[rip+fltx]
 subsd xmm3,xmm1
 movsd [rip+fltx],xmm3
 cvtsd2si eax,xmm3
 mov [rip+scrollx],eax
 mov esi,eax
 movsd xmm1,[rip+vely]
 movapd xmm4,xmm1
 mulsd xmm1,xmm0
 movsd xmm3,[rip+flty]
 subsd xmm3,xmm1
 movsd [rip+flty],xmm3
 cvtsd2si eax,xmm3
 mov [rip+scrolly],eax
 mov edi,eax
 mulsd xmm0,[rip+c4]       # friction
 movsd xmm1,[rip+c1]
 subsd xmm1,xmm0
 mulsd xmm2,xmm1
 mulsd xmm4,xmm1
 movsd [rip+velx],xmm2
 movsd [rip+vely],xmm4
 mulsd xmm2,xmm2
 mulsd xmm4,xmm4
 addsd xmm2,xmm4
 movapd xmm7,xmm2
 call view_changed
 xor edx,edx
 mov eax,[rip+scrollx]     # an axis that ran into its limit (or is locked) stops
 cmp eax,esi
 je 3f
 mov [rip+velx],rdx
 cvtsi2sd xmm0,eax
 movsd [rip+fltx],xmm0
3: mov eax,[rip+scrolly]
 cmp eax,edi
 je 4f
 mov [rip+vely],rdx
 cvtsi2sd xmm0,eax
 movsd [rip+flty],xmm0
4: ucomisd xmm7,[rip+c900]
 jae 5f
 inv KillTimer,[rip+hwnd],1
5: LEAVE_
PROC on_wheel,16           # ecx = delta, edx = key flags, r8 = screen point
 LOC _pt,0
 mov ebx,ecx
 mov esi,edx
 movsx eax,r8w
 mov [rbp+_pt],eax
 sar r8d,16
 mov [rbp+_pt+4],r8d
 inv KillTimer,[rip+hwnd],1
 inv edit_end,1
 inv ScreenToClient,[rip+hwnd],_pt
 mov eax,[rbp+_pt+4]       # over the toolbar: slide it
 cmp eax,[rip+tbh]
 jge 15f
 inv bar_wheel,rbx
 test eax,eax
 jnz 9f
15: cmp dword ptr [rip+npages],0 # the empty window: its list moves
 jne 16f
 cmp dword ptr [rip+mg_on],0
 jne 16f
 inv rc_wheel,rbx
 LEAVE_
16: mov ecx,[rbp+_pt]
 mov edx,ebx
 call pan_wheel            # over the panel or the merge list
 test eax,eax
 jnz 9f
 test esi,8                # Ctrl: zoom at the pointer
 jz 3f
 mov eax,ebx
 neg eax
 cmovs eax,ebx
 cvtsi2sd xmm1,eax
 divsd xmm1,[rip+c600]
 addsd xmm1,[rip+c1]
 movsd xmm0,[rip+zoom]
 test ebx,ebx
 js 2f
 mulsd xmm0,xmm1
 jmp 25f
2: divsd xmm0,xmm1
25: mov ecx,[rbp+_pt]
 mov edx,[rbp+_pt+4]
 call zoom_to
 LEAVE_
3: SCALE eax,100
 imul ebx
 mov ecx,120
 idiv ecx
 neg eax
 xor ecx,ecx
 mov edx,eax
 test esi,4                # Shift: sideways
 jz 5f
 xchg ecx,edx
5: call pv_scroll
 mov ecx,[rip+curx]
 mov edx,[rip+cury]
 call hover
9: LEAVE_
# hand_cur: ecx = CUR_OPEN / CUR_SHUT -> rax = that hand, as large as the screen asks for
PROC hand_cur
 lea ebx,[rcx-1]
 mov eax,[rip+dpi]
 cmp eax,[rip+hand_dpi]
 je 2f
 mov [rip+hand_dpi],eax    # another screen: drawn again
 .irp o,0,8
 mov rcx,[rip+hand_h+\o]
 mov qword ptr [rip+hand_h+\o],0
 test rcx,rcx
 jz 1f
 call DestroyCursor
1:
 .endr
2: lea rsi,[rip+hand_h]
 mov rax,[rsi+rbx*8]
 test rax,rax
 jnz 9f
 SCALE r12d,32
 xor ecx,ecx               # the picture at least that large
 cmp r12d,32
 setg cl
 xor eax,eax
 cmp r12d,48
 setg al
 add ecx,eax
 lea eax,[rbx+rbx*2]
 add eax,ecx
 shl eax,4
 lea rdi,[rip+hand_tab]
 add rdi,rax
 inv CreateIconFromResourceEx,[rdi],"dword ptr [rdi+8]",0,0x30000,r12,r12,0
 mov [rsi+rbx*8],rax
9: LEAVE_
PROC set_cursor
 mov edx,CUR_SHUT          # the view is held, wherever the pointer gets to
 mov eax,[rip+drag]
 cmp eax,D_PAN
 je 8f
 cmp eax,D_BAR             # the toolbar too, once it moves
 jne 1f
 cmp dword ptr [rip+tb_moved],0
 jne 8f
1: call pn_cursor          # over a bar between panes
 mov edx,eax
 test eax,eax
 jnz 8f
 inv ph_in,"dword ptr [rip+curx]","dword ptr [rip+cury]"
 mov edx,32649             # the panel's handle
 test eax,eax
 jnz 8f
 mov edx,32512
 mov eax,[rip+cury]
 cmp eax,[rip+barh]
 jl 8f
 mov eax,[rip+curx]
 cmp eax,[rip+viewx]
 jl 8f
 call sel_cursor
 mov edx,eax
 test eax,eax
 jnz 8f
 mov edx,32512
 cmp dword ptr [rip+npages],0
 je 8f
 cmp dword ptr [rip+mg_on],0
 jne 8f
 mov edx,CUR_OPEN          # Space: ready to take hold
 cmp dword ptr [rip+space_on],0
 jne 8f
 mov edx,32512
 mov eax,[rip+curx]
 cmp eax,[rip+viewx]
 jl 8f
 mov eax,[rip+mode]
 cmp eax,M_HAND
 jne 3f
 mov edx,32649
3: cmp eax,M_TEXT
 jne 4f
 mov edx,32513
4: cmp eax,M_HAND
 jne 41f
 mov edx,32512             # no tool: the arrow
41: cmp eax,M_PEN
 jb 8f
 mov edx,32515
8: mov [rip+cur_now],edx
 mov ebx,edx
 cmp edx,CUR_SHUT
 ja 85f
 inv hand_cur,rdx
 test rax,rax
 jnz 86f
 mov ebx,32649
85: inv LoadCursorW,0,rbx
86: inv SetCursor,rax
 LEAVE_
PROC on_key                # ecx = virtual key
 mov ebx,ecx
 cmp dword ptr [rip+drag],D_PAGES
 jne 12f
 cmp ebx,27                # Esc drops the pages where they were
 jne 9f
 inv ReleaseCapture
 jmp 9f
12:
 inv GetKeyState,17
 xor esi,esi
 test ax,ax
 jns 2f
 mov esi,0x100
 inv GetKeyState,16
 test ax,ax
 jns 13f
 or esi,0x200
13: inv GetKeyState,18
 test ax,ax
 jns 2f
 or esi,0x400
2: test esi,esi           # Shift without Ctrl: Shift+key first, then the key alone
 jnz 21f
 inv GetKeyState,16
 test ax,ax
 jns 21f
 mov esi,0x200
21: or esi,ebx
 lea rdi,[rip+keymap]
3: movzx eax,word ptr [rdi]
 test eax,eax
 jnz 31f
 btr esi,10                # not found with Alt: without it
 jnc 32f
 lea rdi,[rip+keymap]
 jmp 3b
32: cmp esi,0x200         # not found with Shift: as before, without
 jb 9f
 test esi,0x100
 jnz 9f
 and esi,0xFF
 lea rdi,[rip+keymap]
 jmp 3b
31: add rdi,4
 cmp eax,esi
 jne 3b
 inv KillTimer,[rip+hwnd],1
 movzx ecx,word ptr [rdi-2]
 call command
9: LEAVE_

# ---- window procedure -----------------------------------------------------------------------------
PROC wndproc,0x120
 LOC _path,0
 LOC _x,0x10
 LOC _l,0xB0
 .irp n,6,7,8,9,10,11,12,13,14,15
 movups [rbp+_x+(\n-6)*16],xmm\n
 .endr
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov r12,r9
 mov [rbp+_l],r9
 movsx r13d,r9w            # client coordinates of mouse messages
 mov r14d,r9d
 sar r14d,16
 cmp dword ptr [rip+bz_in],0 # looked at in the middle of long work (busy.s)
 jne .Lwp_busy
.Lwp_all:
 .macro MSG id,lbl
 cmp esi,\id
 je \lbl
 .endm
 MSG 0x200,.Lwp_move
 MSG 0x2A3,.Lwp_leave
 MSG 0x1C,.Lwp_actapp
 MSG 0x0F,.Lwp_paint
 MSG 0x14,.Lwp_one
 MSG 0x113,.Lwp_timer
 MSG WM_RENDERED,.Lwp_rendered
 MSG 0x8002,.Lwp_commit
 MSG WM_UPDATE,.Lwp_update
 MSG 0x201,.Lwp_ldown
 MSG 0x203,.Lwp_ldown
 MSG 0x202,.Lwp_up
 MSG 0x207,.Lwp_mdown
 MSG 0x208,.Lwp_up
 MSG 0x215,.Lwp_lost
 MSG 0x20A,.Lwp_wheel
 MSG 0x20E,.Lwp_hwheel
 MSG 0x1D,.Lwp_fontchg
 MSG 0x100,.Lwp_key
 MSG 0x102,.Lwp_char
 MSG 0x10D,.Lwp_imes
 MSG 0x10E,.Lwp_imee
 MSG 0x10F,.Lwp_imec
 MSG 0x101,.Lwp_keyup
 MSG 8,.Lwp_nofocus
 MSG 7,.Lwp_focus
 MSG 0x111,.Lwp_cmd
 MSG 0x20,.Lwp_cursor
 MSG 5,.Lwp_size
 MSG 1,.Lwp_create
 MSG 0x233,.Lwp_drop
 MSG 0x2E0,.Lwp_dpi
 MSG 0x24,.Lwp_minmax
 MSG 0x10,.Lwp_close
 MSG 0x4A,.Lwp_copy
 MSG 0x8011,.Lwp_handed
 MSG 0x8012,.Lwp_handed2
 MSG 0x205,.Lwp_rup
 MSG 2,.Lwp_destroy
 MSG 0x8013,.Lwp_pjoin
 MSG 0x8014,.Lwp_pfloat
 MSG 0x8015,.Lwp_pleave
 MSG 0x8016,.Lwp_pgather
 MSG 0x8017,.Lwp_pcount
 MSG 0x8018,.Lwp_pbecome
 MSG 0x801A,.Lwp_pact
 MSG 0x801B,.Lwp_pflush
 MSG 0x801C,.Lwp_pbcast
 MSG 0x801D,.Lwp_pisact
 MSG 0x801E,.Lwp_pinfo
 MSG 0x801F,.Lwp_tpclose
 MSG 0x204,.Lwp_rdown
 jmp .Lwp_def
.Lwp_busy:                 # nothing that touches the document: those messages come again afterwards
 cmp esi,0x0F              # drawn afterwards
 je .Lwp_zero
 cmp esi,0x10              # not now
 je .Lwp_zero
 cmp esi,0x8018
 je .Lwp_zero
 .irp n,5,0x111,0x113,0x233,0x8002,0x8011,0x8012,0x8013,0x8014,0x8015,0x8016,0x801A,0x801B,0x801C,0x801D,0x801F
 cmp esi,\n
 je 2f
 .endr
 jmp .Lwp_all
2: inv PostMessageW,rbx,rsi,rdi,r12
 jmp .Lwp_zero
.Lwp_actapp:               # another program comes forward: the tool options go, once it stays there
 test edi,edi
 jnz .Lwp_def
 cmp qword ptr [rip+tp_hwnd],0
 je .Lwp_def
 mov dword ptr [rip+tp_away],0
 inv SetTimer,rbx,6,200,0
.Lwp_def:
 inv DefWindowProcW,rbx,rsi,rdi,[rbp+_l]
 jmp .Lwp_ret
.Lwp_move:
 inv pn_mouse,r13,r14      # the bars between panes
 test eax,eax
 jnz .Lwp_zero
 inv on_move,r13,r14
 jmp .Lwp_zero
.Lwp_paint:
 call on_paint
 call pn_paint
 jmp .Lwp_zero
.Lwp_timer:
 cmp edi,RT_TIMER
 jne 1f
 call rate_tick
 jmp .Lwp_zero
1: cmp edi,7
 jne 1f
 call toast_off
 jmp .Lwp_zero
1: cmp edi,6
 jne 1f
 call tp_look
 jmp .Lwp_zero
1: cmp edi,5
 jne 1f
 call pan_slide
 jmp .Lwp_zero
1: cmp edi,4
 je .Lwp_tip
 cmp edi,2
 je .Lwp_auto
 cmp edi,3
 je .Lwp_bar
 call on_timer
 jmp .Lwp_zero
.Lwp_bar:
 call bar_fling
 jmp .Lwp_zero
.Lwp_tip:                  # the pointer rested on a button: its tip
 inv KillTimer,rbx,4
 cmp dword ptr [rip+hotbtn],0
 je .Lwp_zero
 mov dword ptr [rip+tip_on],1
 call redraw
 jmp .Lwp_zero
.Lwp_leave:
 mov dword ptr [rip+ph_hot],0
 mov dword ptr [rip+hotbtn],0
 mov dword ptr [rip+rc_hot],-1
 mov dword ptr [rip+rc_thot],0
 call tip_reset
 mov dword ptr [rip+st_in],0
 call redraw
 jmp .Lwp_zero
.Lwp_auto:
 call pan_auto
 jmp .Lwp_zero
.Lwp_rendered:
 call redraw
 jmp .Lwp_zero
.Lwp_tpclose:              # from a pane: pressed there, Esc, or another tool
 call tp_close
 jmp .Lwp_zero
.Lwp_update:
 inv upd_result,edi
 jmp .Lwp_zero
.Lwp_commit:
 inv edit_end,1
 jmp .Lwp_zero
.Lwp_ldown:
 cmp esi,0x203             # a tool's button twice: its options, whatever the first press did
 jne .Lwp_ldown1
 inv bar_hit,r13,r14
 lea ecx,[rax-M_TEXT]
 cmp ecx,2
 jbe .Lwp_topts
.Lwp_ldown1:
 xor eax,eax
 cmp esi,0x203
 sete al
 mov [rip+pk_dbl],eax
 mov edx,r14d
 call pn_focus
 inv pn_mouse,r13,r14
 test eax,eax
 jnz .Lwp_zero
 inv on_ldown,r13,r14,rdi
 jmp .Lwp_zero
.Lwp_up:
 inv pn_mouse,r13,r14
 test eax,eax
 jnz .Lwp_zero
 inv on_up,r13,r14
 jmp .Lwp_zero
.Lwp_mdown:
 mov edx,r14d
 call pn_focus
 cmp dword ptr [rip+npages],0
 je .Lwp_zero
 cmp dword ptr [rip+mg_on],0
 jne .Lwp_zero
 cmp dword ptr [rip+drag],D_NONE
 jne .Lwp_zero
 inv KillTimer,rbx,1
 inv edit_end,1
 inv pan_start,r13,r14
 jmp .Lwp_zero
.Lwp_lost:                 # capture taken away
 cmp dword ptr [rip+drag],D_TAB # (a tab being let go has already left the drag)
 jne 2f
 call dock_hide
 mov dword ptr [rip+tab_out],0
2: inv KillTimer,rbx,2
 mov dword ptr [rip+drag],D_NONE
 call redraw
 jmp .Lwp_zero
.Lwp_wheel:
 cmp qword ptr [rip+tp_hwnd],0 # over the tool options: they scroll
 je .Lwp_wheel2
 inv tp_wheel,rdi,r12
 test eax,eax
 jnz .Lwp_zero
.Lwp_wheel2:
 mov ecx,edi
 sar ecx,16
 movzx edx,di
 mov r8d,r12d
 call on_wheel
 jmp .Lwp_zero
.Lwp_fontchg:              # WM_FONTCHANGE: the installed fonts are read again when wanted
 mov dword ptr [rip+fl_ready],0
 jmp .Lwp_zero
.Lwp_hwheel:
 mov ecx,edi
 sar ecx,16
 neg ecx
 mov edx,4
 mov r8d,r12d
 call on_wheel
 jmp .Lwp_zero
.Lwp_key:
 cmp dword ptr [rip+tp_fld],0 # a field of the tool options has the keys
 je 1f
 inv tp_key,rdi
 jmp .Lwp_zero
1: cmp edi,0x20            # Space: the hand while it is held
 jne 2f
 cmp dword ptr [rip+space_on],0
 jne .Lwp_zero
 mov dword ptr [rip+space_on],1
 mov dword ptr [rip+ob_hov],-1
 mov dword ptr [rip+hov_on],0
 call set_cursor
 call redraw
 jmp .Lwp_zero
2: inv on_key,edi
 jmp .Lwp_zero
.Lwp_char:                 # a letter for the field of the tool options
 cmp dword ptr [rip+tp_fld],0
 je .Lwp_def
 inv tp_char,rdi
 jmp .Lwp_zero
.Lwp_imes:                 # the input method: its own window is not wanted, the field shows the letters
 cmp dword ptr [rip+tp_fld],0
 je .Lwp_def
 jmp .Lwp_zero
.Lwp_imee:
 cmp dword ptr [rip+tp_fld],0
 je .Lwp_def
 mov dword ptr [rip+tp_clen],0
 jmp .Lwp_zero
.Lwp_imec:
 cmp dword ptr [rip+tp_fld],0
 je .Lwp_def
 inv tp_ime,r12
 jmp .Lwp_zero
.Lwp_keyup:
 cmp edi,0x20
 jne .Lwp_def
.Lwp_nofocus:
 mov dword ptr [rip+space_on],0
 call set_cursor
 jmp .Lwp_def
.Lwp_focus:                # the keys: to the pane the toolbar works on, or the open editor
 cmp dword ptr [rip+tp_fld],0 # (unless a field of the tool options has them)
 jne .Lwp_zero
 cmp qword ptr [rip+pn_host],0
 jne 3f
 cmp dword ptr [rip+pn_n],1
 jbe 3f
 mov eax,[rip+pn_act]
 test eax,eax
 jz 3f
 lea rcx,[rip+pn_hw]
 inv SetFocus,[rcx+rax*8]
 jmp .Lwp_zero
3: mov rcx,[rip+h_edit]
 test rcx,rcx
 jz .Lwp_def
 inv SetFocus,rcx
 jmp .Lwp_zero
.Lwp_cmd:
 mov eax,edi
 shr eax,16
 jz 2f
 cmp edi,0x3000065         # EN_CHANGE of the find box: look again as the words change
 jne .Lwp_zero
 inv fd_find,0
 jmp .Lwp_zero
2:
 cmp edi,100
 je .Lwp_zero
 inv bar_cmd,edi
 jmp .Lwp_zero
.Lwp_cursor:
 cmp r12w,1                # HTCLIENT
 jne .Lwp_def
 cmp rdi,rbx
 jne .Lwp_def
 call set_cursor
.Lwp_one:
 mov eax,1
 jmp .Lwp_ret
.Lwp_size:
 inv edit_end,1
 movzx ecx,r12w
 mov [rip+pn_W],ecx
 mov edx,r12d
 shr edx,16
 mov [rip+pn_H],edx
 call pn_layout            # the panes share it
 jmp .Lwp_zero
.Lwp_create:
 mov [rip+hwnd],rbx
 inv GetDpiForWindow,rbx
 mov [rip+dpi],eax
 call make_fonts
 inv DragAcceptFiles,rbx,1
 inv ImmAssociateContext,rbx,0
 call set_title
 jmp .Lwp_zero
.Lwp_drop:
 inv edit_end,1
 inv on_drop,rdi
 jmp .Lwp_zero
.Lwp_dpi:
 movzx eax,di
 mov [rip+dpi],eax
 call make_fonts
 inv EnterCriticalSection,+g_lock
 call set_view
 call relayout
 inv LeaveCriticalSection,+g_lock
 mov r8d,[r12]
 mov r9d,[r12+4]
 mov eax,[r12+8]
 sub eax,r8d
 mov r10d,eax
 mov eax,[r12+12]
 sub eax,r9d
 mov r11d,eax
 inv SetWindowPos,rbx,0,r8,r9,r10,r11,0x14
 jmp .Lwp_zero
.Lwp_minmax:
 SCALE ecx,480
 mov [r12+24],ecx
 SCALE ecx,320
 mov [r12+28],ecx
 jmp .Lwp_zero
.Lwp_copy:
 inv pn_copy,rdi,r12       # tools or state from a pane of the same window
 test eax,eax
 jnz .Lwp_ret
 inv on_copydata,r12
 jmp .Lwp_ret
.Lwp_handed:
 inv on_handed,r12
 jmp .Lwp_zero
.Lwp_handed2:
 inv on_handed2,r12
 jmp .Lwp_zero
.Lwp_rdown:
 mov edx,r14d
 call pn_focus
 jmp .Lwp_zero
.Lwp_rup:                  # right button: the menu of a tab, or of what is under it
 cmp r14d,[rip+tbh]
 jge 1f
 inv bar_hit,r13,r14       # a tool's button: its options
 lea ecx,[rax-M_TEXT]
 cmp ecx,2
 ja .Lwp_def
.Lwp_topts:                # eax = tool
 mov r15d,eax
 cmp eax,[rip+mode]
 je 11f
 inv command,r15
11: cmp r15d,[rip+tp_tool]
 je .Lwp_zero
 inv tp_open,r15
 jmp .Lwp_zero
1:
 cmp r14d,[rip+barh]
 jge 2f
 mov eax,[rip+tab_min]
 cmp [rip+tab_n],eax
 jb .Lwp_def
 inv tab_menu,r13,r14
 jmp .Lwp_zero
2: cmp dword ptr [rip+drag],D_NONE
 jne .Lwp_zero
 inv ctx_menu,r13,r14
 jmp .Lwp_zero
.Lwp_close:
 call tab_quit
 test eax,eax
 jz .Lwp_zero
 call pn_close             # the other panes may ask too
 test eax,eax
 jz .Lwp_zero
 inv DestroyWindow,rbx
 jmp .Lwp_zero
.Lwp_destroy:
 mov rcx,[rip+pn_host]     # a pane: the host lays out the rest
 test rcx,rcx
 jz 2f
 inv PostMessageW,rcx,0x8015,rbx,0
2: inv PostQuitMessage,0
 jmp .Lwp_zero
.Lwp_pjoin:
 inv pn_add,rdi,r12
 jmp .Lwp_zero
.Lwp_pfloat:
 call pn_float
 jmp .Lwp_zero
.Lwp_pleave:
 inv pn_remove,rdi
 jmp .Lwp_zero
.Lwp_pgather:
 inv pn_gather,rdi
 jmp .Lwp_zero
.Lwp_pcount:
 mov eax,[rip+pn_n]
 jmp .Lwp_ret
.Lwp_pbecome:
 inv pn_join,rdi,r12
 jmp .Lwp_ret
.Lwp_pact:
 inv pn_actof,rdi
 jmp .Lwp_zero
.Lwp_pflush:
 call pn_flush
 jmp .Lwp_zero
.Lwp_pbcast:
 inv pn_bcast,rdi
 jmp .Lwp_zero
.Lwp_pinfo:
 inv pn_info,rdi,r12
 jmp .Lwp_ret
.Lwp_pisact:
 mov [rip+pn_isact],edi
 call redraw
 jmp .Lwp_zero
.Lwp_zero:
 xor eax,eax
.Lwp_ret:
 .irp n,6,7,8,9,10,11,12,13,14,15
 movups xmm\n,[rbp+_x+(\n-6)*16]
 .endr
 LEAVE_

# ---- tips of the toolbar buttons --------------------------------------------------------------
tip_reset:                 # the pointer is on another button (or none): wait again
 sub rsp,40
 mov dword ptr [rip+tip_on],0
 mov rcx,[rip+hwnd]
 mov edx,4
 call KillTimer
 cmp dword ptr [rip+hotbtn],0
 je 2f
 mov rcx,[rip+hwnd]
 mov edx,4
 mov r8d,550
 xor r9d,r9d
 call SetTimer
2: add rsp,40
 ret
# tip_draw: rcx = dc, rdx = button, r8d = its left edge: a box under the bar
PROC tip_draw,96
 LOC _rc,0
 LOC _t,16
 LOC _d,32
 mov r12,rcx
 movzx eax,word ptr [rdx]
 lea rsi,[rip+tips]        # find its text: id, then "title\0description\0"
2: movzx ecx,word ptr [rsi]
 cmp ecx,0xFFFF
 je 9f
 add rsi,2
 cmp ecx,eax
 je 4f
3: cmp byte ptr [rsi],0    # skip both strings
 lea rsi,[rsi+1]
 jne 3b
31: cmp byte ptr [rsi],0
 lea rsi,[rsi+1]
 jne 31b
 jmp 2b
4: mov [rbp+_d],r8d
 mov rcx,rsi
 call u8w
 inv lstrcpynW,+tip_t,rax,120
 mov rdi,rsi
5: cmp byte ptr [rdi],0
 lea rdi,[rdi+1]
 jne 5b
 mov rcx,rdi
 call u8w
 inv lstrcpynW,+tip_s,rax,400
 inv SelectObject,r12,[rip+font_ui]
 SCALE r13d,280            # width of the description
 xor eax,eax               # measure
 mov [rbp+_t],rax
 mov [rbp+_t+8],r13d
 mov dword ptr [rbp+_t+12],0
 inv DrawTextW,r12,+tip_t,~0,_t,0x420
 mov r14d,[rbp+_t+8]       # title width, height
 mov r15d,[rbp+_t+12]
 xor eax,eax
 mov [rbp+_rc],rax
 mov [rbp+_rc+8],r13d
 mov dword ptr [rbp+_rc+12],0
 inv DrawTextW,r12,+tip_s,~0,_rc,0x410 # word wrap
 mov eax,[rbp+_rc+8]
 cmp eax,r14d
 cmovl eax,r14d
 mov r13d,eax              # inner width
 mov ebx,[rbp+_rc+12]      # description height
 SCALE esi,8               # padding
 SCALE r8d,4               # gap
 SCALE edi,4               # between title and description
 mov eax,[rbp+_d]          # the box, kept inside the window
 lea ecx,[r13+rsi*2]
 mov edx,[rip+barw]
 sub edx,ecx
 sub edx,r8d
 cmp eax,edx
 cmovg eax,edx
 cmp eax,r8d
 cmovl eax,r8d
 mov [rbp+_t],eax
 add eax,ecx
 mov [rbp+_t+8],eax
 mov ecx,r8d
 add ecx,[rip+tbh]
 mov [rbp+_t+4],ecx
 lea eax,[rsi*2+r15]
 add eax,ebx
 add eax,edi
 add eax,ecx
 mov [rbp+_t+12],eax
 inv fill,r12,_t,0xD0C8C2  # border
 inc dword ptr [rbp+_t]
 inc dword ptr [rbp+_t+4]
 dec dword ptr [rbp+_t+8]
 dec dword ptr [rbp+_t+12]
 inv fill,r12,_t,0xFFFFFF
 mov eax,[rbp+_t]          # title
 add eax,esi
 mov [rbp+_rc],eax
 add eax,r13d
 mov [rbp+_rc+8],eax
 mov eax,[rbp+_t+4]
 add eax,esi
 mov [rbp+_rc+4],eax
 add eax,r15d
 mov [rbp+_rc+12],eax
 inv SetTextColor,r12,0x2A2420
 inv DrawTextW,r12,+tip_t,~0,_rc,0x820
 mov eax,[rbp+_rc+12]      # description
 add eax,edi
 mov [rbp+_rc+4],eax
 add eax,ebx
 mov [rbp+_rc+12],eax
 inv SetTextColor,r12,0x6A625C
 inv DrawTextW,r12,+tip_s,~0,_rc,0x810
9: LEAVE_
