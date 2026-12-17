# ============================================================================
#  color.s - the colour palette: preset colours, the colours used last, and the
#  Windows colour picker for any other. The chosen colour replaces the selected
#  swatch of the current tool. Swatches, recent and custom colours persist in HKCU.
# ============================================================================
.set CL_RECENT,10
.set CL_PRESET,20

.section .rdata,"dr"
 .p2align 2
cl_presets:                # COLORREF (0x00BBGGRR)
 .long 0x000000,0x404040,0x808080,0xC0C0C0,0xFFFFFF,0x2B2BD6,0x0080FF,0x00D7FF,0x3C8C1E,0xC8641E
 .long 0x000080,0x2A5A8B,0x008080,0x808000,0x800000,0x800080,0xC8BEFF,0xFFE6B4,0xB4F5C8,0x5CF0FF
 .p2align 2
dlg_color:
 .long 0x80C800C0,0
 .short 3,0,0,206,152
 .short 0,0,0
 .short 9
 .short 'M','a','l','g','u','n',' ','G','o','t','h','i','c',0
 .p2align 2                             # the swatches: our own control
 .long 0x50000000,0
 .short 6,6,194,120,400
 .short 'I','n','k','S','w','a','t','c','h',0
 .short 0,0
 ITEM 401,0x80,0x10000,6,131,96,15      # other colour
 ITEM 2,0x80,0x10000,148,131,52,15

.data
 .p2align 2
 .globl cl_recent
cl_recent: .fill CL_RECENT,4,-1
cl_custom: .fill 16,4,0xFFFFFF
cl_class: .long 0

.text
# ---- keeping them -------------------------------------------------------------------
PROC reg_setb              # rcx = value name (UTF-8), rdx = data, r8d = size
 mov rsi,rdx
 mov edi,r8d
 call u8w
 mov rbx,rax
 inv u8w,+k_app
 inv RegSetKeyValueW,~HKCU,rax,rbx,3,rsi,rdi
 LEAVE_
PROC reg_getb,16           # rcx = value name, rdx = buffer, r8d = size -> eax = 1 when read
 LOC _n,0
 mov rsi,rdx
 mov edi,r8d
 mov [rbp+_n],r8d
 call u8w
 mov rbx,rax
 inv u8w,+k_app
 mov r12,rax
 inv RegGetValueW,~HKCU,r12,rbx,8,0,rsi,_n
 mov ecx,eax
 xor eax,eax
 test ecx,ecx
 jnz 9f
 cmp [rbp+_n],edi
 sete al
9: LEAVE_
PROC color_load            # at start: the swatches and colours of earlier sessions
 STR rcx,"PenColors"
 inv reg_getb,rcx,+colors,16
 STR rcx,"HiColors"
 inv reg_getb,rcx,+hcolors,16
 STR rcx,"RecentColors"
 inv reg_getb,rcx,+cl_recent,CL_RECENT*4
 STR rcx,"CustomColors"
 inv reg_getb,rcx,+cl_custom,64
 LEAVE_
PROC color_save
 STR rcx,"PenColors"
 inv reg_setb,rcx,+colors,16
 STR rcx,"HiColors"
 inv reg_setb,rcx,+hcolors,16
 STR rcx,"RecentColors"
 inv reg_setb,rcx,+cl_recent,CL_RECENT*4
 STR rcx,"CustomColors"
 inv reg_setb,rcx,+cl_custom,64
 LEAVE_
# color_used: ecx = colour that was just used: to the front of the recent list
PROC color_used
 lea rdi,[rip+cl_recent]
 cmp [rdi],ecx
 je 9f                     # already first: nothing changes
 mov eax,CL_RECENT-1       # where it was, or the last place
 xor edx,edx
2: cmp [rdi+rdx*4],ecx
 je 3f
 inc edx
 cmp edx,CL_RECENT-1
 jb 2b
3: mov eax,edx
4: test eax,eax            # shift the ones before it down
 jz 5f
 mov edx,[rdi+rax*4-4]
 mov [rdi+rax*4],edx
 dec eax
 jmp 4b
5: mov [rdi],ecx
 call color_save
9: LEAVE_

# ---- the palette dialog ----------------------------------------------------------------
cl_table:                  # -> rax = swatch table of the current tool
 lea rax,[rip+colors]
 cmp dword ptr [rip+mode],M_HIGH
 jne 2f
 lea rax,[rip+hcolors]
2: ret
# cl_cell: ecx = index (0-19 presets, 20-29 recent), rdx = area RECT*, r8 = RECT* out
#          -> eax = its colour (-1 = empty)
PROC cl_cell
 mov ebx,ecx
 mov rsi,rdx
 mov rdi,r8
 SCALE r12d,8              # margin
 SCALE r13d,22             # a label line
 mov eax,[rsi+8]
 sub eax,[rsi]
 sub eax,r12d
 sub eax,r12d
 xor edx,edx
 mov ecx,10
 div ecx
 mov r14d,eax              # cell
 mov eax,ebx
 xor edx,edx
 mov ecx,10
 div ecx                   # eax = row, edx = column
 mov ecx,[rsi+4]
 add ecx,r12d
 add ecx,r13d
 cmp eax,2
 jb 2f
 lea r8d,[r14+r14]         # the recent row sits under its own label
 add ecx,r8d
 add ecx,r13d
 xor eax,eax
2: imul eax,r14d
 add ecx,eax
 mov eax,edx
 imul eax,r14d
 add eax,[rsi]
 add eax,r12d
 add eax,2
 add ecx,2
 mov [rdi],eax
 mov [rdi+4],ecx
 lea eax,[rax+r14-4]
 mov [rdi+8],eax
 lea ecx,[rcx+r14-4]
 mov [rdi+12],ecx
 lea rax,[rip+cl_presets]
 cmp ebx,CL_PRESET
 jb 3f
 lea rax,[rip+cl_recent-CL_PRESET*4]
3: mov eax,[rax+rbx*4]
 LEAVE_

PROC cl_paint,64           # rcx = dc, rdx = area RECT*
 LOC _a,0
 LOC _r,16
 LOC _cur,32
 mov rbx,rcx
 movups xmm0,[rdx]
 movups [rbp+_a],xmm0
 inv fill,rbx,_a,0xFFFFFF
 call cl_table
 mov ecx,[rip+coloridx]
 mov eax,[rax+rcx*4]
 mov [rbp+_cur],eax
 inv SetBkMode,rbx,1
 inv SelectObject,rbx,[rip+font_ui]
 inv SetTextColor,rbx,0x5A524C
 # labels
 SCALE eax,8
 mov ecx,[rbp+_a]
 add ecx,eax
 mov [rbp+_r],ecx
 mov ecx,[rbp+_a+4]
 add ecx,eax
 mov [rbp+_r+4],ecx
 mov ecx,[rbp+_a+8]
 mov [rbp+_r+8],ecx
 SCALE eax,22
 add eax,[rbp+_r+4]
 mov [rbp+_r+12],eax
 STR rcx,"팔레트"
 call u8w
 inv DrawTextW,rbx,rax,~0,_r,0x24  # left, middle, single line
 inv cl_cell,CL_PRESET,_a,_r       # the second label: above the recent row
 SCALE eax,24
 mov ecx,[rbp+_r+4]
 sub ecx,eax
 mov [rbp+_r+4],ecx
 SCALE eax,22
 add ecx,eax
 mov [rbp+_r+12],ecx
 mov eax,[rbp+_a+8]
 mov [rbp+_r+8],eax
 STR rcx,"최근 사용한 색"
 call u8w
 inv DrawTextW,rbx,rax,~0,_r,0x24
 xor r12d,r12d
2: inv cl_cell,r12,_a,_r
 cmp eax,-1
 je 4f
 mov r13d,eax
 inv frame,rbx,_r,0xC4BEBA,1
 inv fill,rbx,_r,r13
 cmp r13d,[rbp+_cur]
 jne 4f
 SCALE eax,2               # the colour in use
 inv frame,rbx,_r,0xD77800,rax
4: inc r12d
 cmp r12d,CL_PRESET+CL_RECENT
 jb 2b
 LEAVE_

# cl_apply: ecx = colour for the selected swatch of the current tool
PROC cl_apply
 mov ebx,ecx
 call cl_table
 mov ecx,[rip+coloridx]
 mov [rax+rcx*4],ebx
 mov ecx,ebx
 call color_used
 call color_save
 call redraw
 LEAVE_

PROC cl_proc,96            # dialog procedure
 LOC _pt,0
 LOC _a,16
 LOC _r,32
 LOC _cc,48
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov r12,r9
 cmp esi,0x110
 je .Lcl_init
 cmp esi,0x111
 je .Lcl_cmd
 xor eax,eax
 LEAVE_
.Lcl_init:
 STR rcx,"색 고르기"
 call u8w
 inv SetWindowTextW,rbx,rax
 DTEXT 401,"다른 색(&M)..."
 DTEXT 2,"닫기"
 inv GetCursorPos,_pt      # open by the pointer, inside the screen
 inv GetWindowRect,rbx,_a
 mov r13d,[rbp+_a+8]
 sub r13d,[rbp+_a]
 inv GetSystemMetrics,0
 sub eax,r13d
 mov ecx,[rbp+_pt]
 sub ecx,40
 cmp ecx,eax
 cmovg ecx,eax
 xor eax,eax
 test ecx,ecx
 cmovs ecx,eax
 mov r14d,ecx
 SCALE r15d,20
 add r15d,[rbp+_pt+4]
 inv SetWindowPos,rbx,0,r14,r15,0,0,5
 jmp 8f
.Lcl_cmd:
 movzx eax,di
 cmp eax,2
 jne 3f
 inv EndDialog,rbx,0
 jmp 8f
3:
5: cmp eax,401             # the Windows colour picker
 jne 8f
 lea rdi,[rbp+_cc]
 xor eax,eax
 mov ecx,9
 rep stosq
 mov dword ptr [rbp+_cc],72
 mov [rbp+_cc+8],rbx
 call cl_table
 mov ecx,[rip+coloridx]
 mov eax,[rax+rcx*4]
 mov [rbp+_cc+24],eax
 lea rax,[rip+cl_custom]
 mov [rbp+_cc+32],rax
 mov dword ptr [rbp+_cc+40],0x103 # RGB given, full, any colour
 inv ChooseColorW,_cc
 test eax,eax
 jz 6f
 inv cl_apply,"dword ptr [rbp+_cc+24]"
 inv EndDialog,rbx,1
 jmp 8f
6: call color_save         # the custom colours may have changed
 jmp 8f
8: mov eax,1
 LEAVE_
# sw_proc: window procedure of the swatch control
PROC sw_proc,112
 LOC _ps,0
 LOC _a,80
 LOC _r,96
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov r12,r9
 cmp esi,0x0F              # WM_PAINT
 je 2f
 cmp esi,0x202             # WM_LBUTTONUP: the colour under the pointer
 je 3f
 cmp esi,0x20              # WM_SETCURSOR: a hand
 je 6f
 inv DefWindowProcW,rbx,rsi,rdi,r12
 LEAVE_
2: inv BeginPaint,rbx,_ps
 mov r13,rax
 inv GetClientRect,rbx,_a
 inv cl_paint,r13,_a
 inv EndPaint,rbx,_ps
 xor eax,eax
 LEAVE_
3: movsx r13d,r12w
 mov r14d,r12d
 sar r14d,16
 inv GetClientRect,rbx,_a
 xor r15d,r15d
4: inv cl_cell,r15,_a,_r
 cmp eax,-1
 je 5f
 mov esi,eax
 cmp r13d,[rbp+_r]
 jl 5f
 cmp r13d,[rbp+_r+8]
 jge 5f
 cmp r14d,[rbp+_r+4]
 jl 5f
 cmp r14d,[rbp+_r+12]
 jge 5f
 inv cl_apply,rsi
 inv GetParent,rbx
 inv EndDialog,rax,1
 jmp 8f
5: inc r15d
 cmp r15d,CL_PRESET+CL_RECENT
 jb 4b
8: xor eax,eax
 LEAVE_
6: inv LoadCursorW,0,32649
 inv SetCursor,rax
 mov eax,1
 LEAVE_
PROC color_pick,80         # the palette for the selected swatch
 LOC _wc,0
 cmp dword ptr [rip+cl_class],0
 jne 2f
 mov dword ptr [rip+cl_class],1
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 lea rax,[rip+sw_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 STR rcx,"InkSwatch"
 call u8w
 mov [rbp+_wc+64],rax
 inv RegisterClassExW,_wc
2: inv DialogBoxIndirectParamW,[rip+hinst],+dlg_color,[rip+hwnd],+cl_proc,0
 call redraw
 LEAVE_
