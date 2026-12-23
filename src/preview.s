# ============================================================================
#  preview.s - the window that opens before printing (Ctrl+P): the paper as it will come out,
#  and beside it the printer, the pages, the copies and the size. What it decides is left in
#  pr_name_, pr_dm, pr_rng, pr_n, pr_tot, pr_cp and pr_fit for print.s; the place of a page on
#  the paper comes from pr_place, for the picture here as for the printer.
# ============================================================================
.section .rdata,"dr"
 .p2align 2
dlg_print:
 .long 0x80C808C0,0
 .short 24,0,0,470,330
 .short 0,0,0
 .short 9
 .short 'M','a','l','g','u','n',' ','G','o','t','h','i','c',0
 ITEM 530,0x82,0x0D,8,8,300,296           # the paper: drawn here
 ITEM 520,0x82,0,320,10,140,9
 ITEM 501,0x85,0x210003,320,20,140,160    # printer
 ITEM 502,0x80,0x10000,320,37,66,14       # its settings
 ITEM 512,0x82,0,320,55,140,9             # the paper's size
 ITEM 521,0x82,0,320,76,140,9
 ITEM 504,0x80,0x30009,320,87,140,11      # pages: all of them
 ITEM 505,0x80,0x9,320,100,140,11         # the one in view
 ITEM 506,0x80,0x9,320,113,44,11          # these
 ITEM 507,0x81,0x810080,366,112,94,13
 ITEM 522,0x82,0,320,128,140,18
 ITEM 523,0x82,0x20000,320,154,140,9
 ITEM 503,0x81,0x812080,320,164,40,13     # copies
 ITEM 524,0x82,0,320,187,140,9
 ITEM 508,0x85,0x210003,320,197,140,80    # size
 ITEM 513,0x82,0,320,224,140,30           # how many sheets, or what is wrong
 ITEM 1,0x80,0x10001,350,308,52,15
 ITEM 2,0x80,0x10000,408,308,52,15
 ITEM 514,0x80,0x10000,58,309,22,14       # first, before, next, last
 ITEM 509,0x80,0x10000,82,309,22,14
 ITEM 511,0x82,0x201,106,309,104,14
 ITEM 510,0x80,0x10000,212,309,22,14
 ITEM 515,0x80,0x10000,236,309,22,14
 ITEM 525,0x82,0,8,311,48,9
pp_text:                   # control, its text
 .macro PTX id,s
 .short \id
 .asciz "\s"
 .endm
 PTX 520,"프린터"
 PTX 502,"프린터 설정..."
 PTX 521,"인쇄할 쪽"
 PTX 504,"모든 쪽"
 PTX 505,"지금 보는 쪽"
 PTX 506,"고른 쪽"
 PTX 522,"예: 1-3, 5, 8-"
 PTX 523,"부수"
 PTX 524,"크기"
 PTX 1,"인쇄"
 PTX 2,"닫기"
 PTX 514,"|<"
 PTX 509,"<"
 PTX 510,">"
 PTX 515,">|"
 .short 0
 .p2align 2
pp_nocaps: .long 4720,6776,4960,7016,120,120,600,600 # no printer: A4
.data
 .p2align 3
 .globl pr_n,pr_tot,pr_cp,pr_fit,pp_sheet,pp_dlg
pr_dm: .quad 0             # DEVMODEW: the printer's settings (GlobalAlloc)
pp_dlg: .quad 0            # the window while it is open
pp_px: .quad 0             # the page drawn last: BGRA rows, the top one first
pp_page: .long -1
pp_dpi: .long 0
pp_turned: .long 0
pp_w: .long 0
pp_h: .long 0
pp_gen: .long 0
pp_sheet: .long 0          # which of the sheets shows
pp_wh: .long 0
pp_on: .long 0             # the controls are filled: what they report counts
pp_auto: .long 0           # the tests: no other printer than the one that writes a file
pr_n: .long 0              # ranges
pr_tot: .long 0            # pages in them, 0: they make no sense
pr_cp: .long 1
pr_fit: .long 0            # 0 the page's own size, smaller when the paper is; 1 as large as the paper
.bss
 .p2align 3
pr_name_: .skip 1024       # the printer
pr_cap: .skip 32           # its paper: reach x, y, size x, y, start x, y, dots an inch x, y
pl_turn: .skip 4           # a page's place: turned, x, y, width, height in dots
pl_x: .skip 4
pl_y: .skip 4
pl_w: .skip 4
pl_h: .skip 4
 .p2align 3
pp_buf: .skip 1024
.text
PROC pr_capread            # rcx = printer dc -> pr_cap
 mov r12,rcx
 lea rsi,[rip+pr_caps]
 lea rdi,[rip+pr_cap]
1: movzx edx,byte ptr [rsi]
 test edx,edx
 jz 2f
 inv GetDeviceCaps,r12,rdx
 mov [rdi],eax
 inc rsi
 add rdi,4
 jmp 1b
2: LEAVE_
# pr_place: ecx = page: its place on the paper of pr_cap -> pl_*: turned when page and paper lie
#  differently, in the middle of the paper as far as the printer reaches
PROC pr_place
 mov ebx,ecx
 lea rsi,[rip+pr_cap]
 mov rax,[rip+pgw]
 cvtss2sd xmm4,dword ptr [rax+rbx*4]
 mov rax,[rip+pgh]
 cvtss2sd xmm5,dword ptr [rax+rbx*4]
 xor eax,eax
 ucomisd xmm4,xmm5
 seta al
 xor ecx,ecx
 mov edx,[rsi]
 cmp edx,[rsi+4]
 setg cl
 xor eax,ecx
 mov [rip+pl_turn],eax
 jz 1f
 movapd xmm0,xmm4
 movapd xmm4,xmm5
 movapd xmm5,xmm0
1: cvtsi2sd xmm0,dword ptr [rsi+24] # its size in dots
 divsd xmm0,[rip+c_sh96]
 mulsd xmm4,xmm0
 cvtsi2sd xmm0,dword ptr [rsi+28]
 divsd xmm0,[rip+c_sh96]
 mulsd xmm5,xmm0
 cvtsi2sd xmm2,dword ptr [rsi]
 divsd xmm2,xmm4
 cvtsi2sd xmm0,dword ptr [rsi+4]
 divsd xmm0,xmm5
 minsd xmm2,xmm0
 cmp dword ptr [rip+pr_fit],0
 jne 2f
 minsd xmm2,[rip+c1]
2: mulsd xmm4,xmm2
 mulsd xmm5,xmm2
 cvtsd2si eax,xmm4
 cmp eax,[rsi]
 cmovg eax,[rsi]
 mov [rip+pl_w],eax
 cvtsd2si eax,xmm5
 cmp eax,[rsi+4]
 cmovg eax,[rsi+4]
 mov [rip+pl_h],eax
 .irp o,0,4
 mov ecx,[rip+pl_w+\o]
 mov eax,[rsi+8+\o]
 sub eax,ecx
 sar eax,1
 sub eax,[rsi+16+\o]
 mov edx,[rsi+\o]
 sub edx,ecx
 cmp eax,edx
 cmovg eax,edx
 xor edx,edx
 test eax,eax
 cmovs eax,edx
 mov [rip+pl_x+\o],eax
 .endr
 LEAVE_

# ---- the printer ----------------------------------------------------------------------------
PROC pp_dmdrop
 mov rcx,[rip+pr_dm]
 mov qword ptr [rip+pr_dm],0
 test rcx,rcx
 jz 1f
 call GlobalFree
1: LEAVE_
# pp_caps: the paper of the chosen printer with its settings -> pr_cap
PROC pp_caps
 lea rsi,[rip+pp_nocaps]
 lea rdi,[rip+pr_cap]
 mov ecx,8
 rep movsd
 cmp word ptr [rip+pr_name_],0
 je 9f
 call pr_dc
 test rax,rax
 jz 9f
 mov rbx,rax
 inv pr_capread,rbx
 inv DeleteDC,rbx
 .irp o,0,4,8,12,24,28     # nothing sensible: A4 again
 cmp dword ptr [rip+pr_cap+\o],0
 jle 8f
 .endr
 jmp 9f
8: lea rsi,[rip+pp_nocaps]
 lea rdi,[rip+pr_cap]
 mov ecx,8
 rep movsd
9: LEAVE_
pr_dc:                     # -> rax = a dc of the chosen printer
 sub rsp,40
 STR rcx,"WINSPOOL"
 call u8w
 mov rcx,rax
 lea rdx,[rip+pr_name_]
 xor r8d,r8d
 mov r9,[rip+pr_dm]
 call CreateDCW
 add rsp,40
 ret
# pp_settings: ecx = 1: the printer's own window; 0: its settings as they are at first
PROC pp_settings,16
 LOC _h,0
 mov r13d,ecx
 mov qword ptr [rbp+_h],0
 inv OpenPrinterW,+pr_name_,_h,0
 test eax,eax
 jz 8f
 test r13d,r13d
 jz 1f
 mov rsi,[rip+pr_dm]
 test rsi,rsi
 jz 1f
 inv DocumentPropertiesW,[rip+pp_dlg],[rbp+_h],+pr_name_,rsi,rsi,14
 mov r12d,eax
 mov rsi,[rip+pr_dm]
 mov ebx,1                 # copies asked for there: in our own field, once
 cmp r12d,1
 jne 7f
 test byte ptr [rsi+73],1  # DM_COPIES
 jz 7f
 movsx ebx,word ptr [rsi+86]
 mov word ptr [rsi+86],1
 cmp ebx,1
 jle 7f
 inv pp_setnum,rbx
 jmp 7f
1: call pp_dmdrop
 inv DocumentPropertiesW,[rip+pp_dlg],[rbp+_h],+pr_name_,0,0,0
 test eax,eax
 jle 7f
 mov ebx,eax
 inv GlobalAlloc,0x40,rbx
 mov [rip+pr_dm],rax
 test rax,rax
 jz 7f
 mov rsi,rax
 inv DocumentPropertiesW,[rip+pp_dlg],[rbp+_h],+pr_name_,rsi,0,2
 cmp eax,1
 je 2f
 call pp_dmdrop
 jmp 7f
2: mov word ptr [rsi+86],1
7: inv ClosePrinter,[rbp+_h]
8: call pp_caps
 LEAVE_
PROC pp_setnum             # ecx = copies -> the field
 mov ebx,ecx
 STR rcx,"%u"
 call u8w
 inv wsprintfW,+pp_buf,rax,rbx
 inv SetDlgItemTextW,[rip+pp_dlg],503,+pp_buf
 LEAVE_
# pp_printers: the list, the one used last chosen, or the one Windows prefers
PROC pp_printers,32
 LOC _need,0
 LOC _n,4
 LOC _len,8
 xor r12d,r12d
 cmp dword ptr [rip+pp_auto],0
 jne 4f
 mov dword ptr [rbp+_need],0
 inv EnumPrintersW,6,0,4,0,0,_need,_n
 mov ebx,[rbp+_need]
 test ebx,ebx
 jz 5f
 inv GlobalAlloc,0x40,rbx
 test rax,rax
 jz 5f
 mov r12,rax
 inv EnumPrintersW,6,0,4,r12,rbx,_need,_n
 test eax,eax
 jz 5f
 mov r13,r12
 mov r14d,[rbp+_n]
1: dec r14d
 js 2f
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x143,0,[r13] # CB_ADDSTRING
 add r13,24
 jmp 1b
2: cmp word ptr [rip+pr_name_],0 # the one used last: is it still there?
 je 3f
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x158,~0,+pr_name_ # CB_FINDSTRINGEXACT
 test eax,eax
 jns 6f
3: mov dword ptr [rbp+_len],510
 inv GetDefaultPrinterW,+pr_name_,_len
 test eax,eax
 jnz 31f
 mov word ptr [rip+pr_name_],0
31: call pp_dmdrop
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x158,~0,+pr_name_
 test eax,eax
 jns 6f
 xor eax,eax
 jmp 6f
4: STR rcx,"Microsoft Print to PDF"
 call u8w
 mov rbx,rax
 inv lstrcpynW,+pr_name_,rbx,500
 call pp_dmdrop
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x143,0,+pr_name_
 xor eax,eax
6: mov ebx,eax
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x14E,rbx,0 # CB_SETCURSEL
5: test r12,r12
 jz 7f
 inv GlobalFree,r12
7: call pp_chosen
 LEAVE_
# pp_chosen: the printer of the list: its settings, unless they are here already
PROC pp_chosen
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x147,0,0 # CB_GETCURSEL
 test eax,eax
 js 8f
 mov ebx,eax
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x149,rbx,0 # its length
 cmp eax,500
 ja 8f
 inv SendDlgItemMessageW,[rip+pp_dlg],501,0x148,rbx,+pp_buf
 inv lstrcmpiW,+pp_buf,+pr_name_
 test eax,eax
 jnz 1f
 cmp qword ptr [rip+pr_dm],0
 je 1f
 call pp_caps
 LEAVE_
1: inv lstrcpynW,+pr_name_,+pp_buf,500
 call pp_dmdrop
 inv pp_settings,0
 LEAVE_
8: mov word ptr [rip+pr_name_],0
 call pp_dmdrop
 call pp_caps
 LEAVE_

# ---- the pages ------------------------------------------------------------------------------
# pp_ranges: what the controls say -> pr_rng, pr_n, pr_tot (0: no page)
PROC pp_ranges
 lea rsi,[rip+pr_rng]
 mov dword ptr [rip+pr_n],1
 mov eax,[rip+npages]
 mov [rip+pr_tot],eax
 mov dword ptr [rsi],1
 mov [rsi+4],eax
 inv IsDlgButtonChecked,[rip+pp_dlg],504
 test eax,eax
 jnz 9f
 inv IsDlgButtonChecked,[rip+pp_dlg],505
 test eax,eax
 jz 1f
 mov eax,[rip+curpage]
 inc eax
 mov [rsi],eax
 mov [rsi+4],eax
 mov dword ptr [rip+pr_tot],1
 LEAVE_
1: xor eax,eax
 mov [rip+pr_n],eax
 mov [rip+pr_tot],eax
 inv GetDlgItemTextW,[rip+pp_dlg],507,+pp_buf,500
 lea rdi,[rip+pp_buf]
2: mov r12d,-1             # from, to
 mov r13d,-1
 xor r14d,r14d             # a dash was there
3: movzx eax,word ptr [rdi]
 cmp eax,' '
 je 4f
 lea ecx,[rax-'0']
 cmp ecx,9
 jbe 5f
 cmp eax,'-'
 je 7f
 cmp eax,'~'
 je 7f
 cmp eax,','
 je 71f
 test eax,eax
 jz 71f
 jmp 8f                    # anything else: no
4: add rdi,2
 jmp 3b
5: xor edx,edx             # a number
6: movzx eax,word ptr [rdi]
 sub eax,'0'
 cmp eax,9
 ja 61f
 add rdi,2
 cmp edx,1000000
 ja 6b
 lea edx,[rdx+rdx*4]
 lea edx,[rax+rdx*2]
 jmp 6b
61: test r14d,r14d
 jnz 62f
 cmp r12d,-1
 jne 8f                    # two numbers without a dash
 mov r12d,edx
 jmp 3b
62: cmp r13d,-1
 jne 8f
 mov r13d,edx
 jmp 3b
7: test r14d,r14d
 jnz 8f
 inc r14d
 jmp 4b
71: mov eax,r12d           # the end of a range
 and eax,r13d
 cmp eax,-1
 jne 72f
 test r14d,r14d
 jnz 8f
 jmp 76f                   # nothing between two commas
72: cmp r12d,-1
 jne 73f
 mov r12d,1                # "-3"
73: cmp r13d,-1
 jne 74f
 mov r13d,r12d             # one page, or "5-"
 test r14d,r14d
 jz 74f
 mov r13d,[rip+npages]
74: cmp r12d,1
 jl 8f
 cmp r12d,[rip+npages]
 ja 8f
 mov eax,[rip+npages]
 cmp r13d,eax
 cmova r13d,eax
 cmp r13d,r12d
 jl 8f
 mov ecx,[rip+pr_n]
 cmp ecx,32
 jae 8f
 mov [rsi+rcx*8],r12d
 mov [rsi+rcx*8+4],r13d
 inc dword ptr [rip+pr_n]
 sub r13d,r12d
 inc r13d
 add [rip+pr_tot],r13d
76: movzx eax,word ptr [rdi]
 add rdi,2
 test eax,eax
 jnz 2b
9: LEAVE_
8: mov dword ptr [rip+pr_n],0
 mov dword ptr [rip+pr_tot],0
 LEAVE_
pp_nth:                    # ecx = sheet, counted from 0 -> eax = the page on it, or -1
 lea rdx,[rip+pr_rng]
 xor r8d,r8d
1: cmp r8d,[rip+pr_n]
 jae 3f
 mov eax,[rdx+r8*8+4]
 sub eax,[rdx+r8*8]
 inc eax
 cmp ecx,eax
 jb 2f
 sub ecx,eax
 inc r8d
 jmp 1b
2: mov eax,[rdx+r8*8]
 lea eax,[rax+rcx-1]
 ret
3: mov eax,-1
 ret

# ---- the controls ---------------------------------------------------------------------------
# pp_update: ranges, copies and size again, and everything that follows from them
PROC pp_update
 mov rbx,[rip+pp_dlg]
 call pp_ranges
 inv SendDlgItemMessageW,rbx,508,0x147,0,0
 xor ecx,ecx
 cmp eax,1
 sete cl
 mov [rip+pr_fit],ecx
 inv GetDlgItemTextW,rbx,503,+pp_buf,8
 lea rsi,[rip+pp_buf]
 xor ecx,ecx
1: movzx eax,word ptr [rsi]
 add rsi,2
 sub eax,'0'
 cmp eax,9
 ja 2f
 lea ecx,[rcx+rcx*4]
 lea ecx,[rax+rcx*2]
 jmp 1b
2: xor eax,eax             # 1 .. 999
 cmp ecx,999
 cmova ecx,eax
 mov [rip+pr_cp],ecx
 mov eax,[rip+pr_tot]      # the sheet shown is one of them
 dec eax
 jns 21f
 xor eax,eax
21: cmp [rip+pp_sheet],eax
 jle 22f
 mov [rip+pp_sheet],eax
22: cmp dword ptr [rip+pp_sheet],0
 jge 23f
 mov dword ptr [rip+pp_sheet],0
23: mov word ptr [rip+pp_buf],0 # under the picture: which one
 cmp dword ptr [rip+pr_tot],0
 je 3f
 mov ecx,[rip+pp_sheet]
 call pp_nth
 lea esi,[rax+1]
 mov edi,[rip+pp_sheet]
 inc edi
 STR rcx,"%u / %u장  ·  %u쪽"
 call u8w
 inv wsprintfW,+pp_buf,rax,rdi,"dword ptr [rip+pr_tot]",rsi
3: inv SetDlgItemTextW,rbx,511,+pp_buf
 xor r12d,r12d             # can it be printed?
 STR rcx,"프린터가 없습니다. Windows 설정에서 프린터를 추가하세요."
 cmp word ptr [rip+pr_name_],0
 je 4f
 STR rcx,"쪽 번호를 확인하세요."
 cmp dword ptr [rip+pr_tot],0
 je 4f
 STR rcx,"부수는 1에서 999까지입니다."
 cmp dword ptr [rip+pr_cp],0
 je 4f
 mov r12d,1
 mov esi,[rip+pr_tot]
 imul esi,[rip+pr_cp]
 STR rcx,"모두 %u장을 인쇄합니다."
 call u8w
 inv wsprintfW,+pp_buf,rax,rsi
 inv SetDlgItemTextW,rbx,513,+pp_buf
 jmp 5f
4: call u8w
 inv SetDlgItemTextW,rbx,513,rax
5: inv GetDlgItem,rbx,1
 inv EnableWindow,rax,r12
 xor r12d,r12d
 cmp word ptr [rip+pr_name_],0
 setne r12b
 inv GetDlgItem,rbx,502
 inv EnableWindow,rax,r12
 lea rsi,[rip+pr_cap]      # the paper, in millimetres
 .irp r,0,4
 mov eax,[rsi+8+\r]
 imul rax,rax,254
 mov ecx,[rsi+24+\r]
 lea ecx,[rcx+rcx*4]
 add ecx,ecx
 mov edx,ecx
 shr edx,1
 add rax,rdx
 xor edx,edx
 div rcx
 .if \r==0
 mov edi,eax
 .else
 mov r13d,eax
 .endif
 .endr
 STR rcx,"용지 %u × %u mm"
 call u8w
 inv wsprintfW,+pp_buf,rax,rdi,r13
 inv SetDlgItemTextW,rbx,512,+pp_buf
 call pp_redraw
 LEAVE_
PROC pp_redraw
 inv GetDlgItem,[rip+pp_dlg],530
 inv InvalidateRect,rax,0,0
 LEAVE_
PROC pp_go                 # ecx = sheet
 mov eax,[rip+pr_tot]
 dec eax
 js 9f
 cmp ecx,eax
 cmovg ecx,eax
 xor eax,eax
 test ecx,ecx
 cmovs ecx,eax
 cmp ecx,[rip+pp_sheet]
 je 9f
 mov [rip+pp_sheet],ecx
 call pp_update
9: LEAVE_

# ---- the picture ----------------------------------------------------------------------------
# pp_get: ecx = page, edx = dots an inch, turned as pl_turn says -> eax = 1, pp_px, pp_w, pp_h
PROC pp_get
 mov ebx,ecx
 mov esi,edx
 cmp qword ptr [rip+pp_px],0
 je 1f
 mov eax,[rip+pl_turn]
 cmp eax,[rip+pp_turned]
 jne 1f
 cmp esi,[rip+pp_dpi]
 jne 1f
 cmp ebx,[rip+pp_page]
 je 8f
1: mov rcx,[rip+pp_px]
 mov qword ptr [rip+pp_px],0
 call vfree
 mov [rip+shot_dpi],esi
 call shot_whole
 inv shot_page,rbx
 test eax,eax
 jz 9f
 cmp dword ptr [rip+pl_turn],0
 je 2f
 call pr_turn
 test eax,eax
 jz 9f
2: mov rax,[rip+shot_px]
 mov qword ptr [rip+shot_px],0
 mov [rip+pp_px],rax
 mov eax,[rip+shot_w]
 mov [rip+pp_w],eax
 mov eax,[rip+shot_h]
 mov [rip+pp_h],eax
 mov eax,[rip+pl_turn]
 mov [rip+pp_turned],eax
 mov [rip+pp_dpi],esi
 mov [rip+pp_page],ebx
8: mov eax,1
 LEAVE_
9: call shot_drop
 xor eax,eax
 LEAVE_
PROC pp_draw,144           # rcx = DRAWITEMSTRUCT
 LOC _r,0
 LOC _p,16                 # the paper
 LOC _bi,32
 LOC _kk,80                # pixels an inch
 LOC _dc,88
 LOC _bm,96
 LOC _old,104
 LOC _x,112
 LOC _y,116
 LOC _w,120
 LOC _h,124
 mov rbx,rcx
 mov eax,[rbx+48]
 sub eax,[rbx+40]
 mov r13d,eax
 mov eax,[rbx+52]
 sub eax,[rbx+44]
 mov r14d,eax
 inv CreateCompatibleDC,[rbx+32]
 mov r12,rax
 inv CreateCompatibleBitmap,[rbx+32],r13,r14
 mov [rbp+_bm],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 xor eax,eax
 mov [rbp+_r],rax
 mov [rbp+_r+8],r13d
 mov [rbp+_r+12],r14d
 inv fill,r12,_r,0xEBE7E4
 lea rsi,[rip+pr_cap]
 cvtsi2sd xmm4,dword ptr [rsi+8] # the paper in inches
 cvtsi2sd xmm0,dword ptr [rsi+24]
 divsd xmm4,xmm0
 cvtsi2sd xmm5,dword ptr [rsi+12]
 cvtsi2sd xmm0,dword ptr [rsi+28]
 divsd xmm5,xmm0
 SCALE ecx,24
 mov eax,r13d
 sub eax,ecx
 cvtsi2sd xmm2,eax
 divsd xmm2,xmm4
 mov eax,r14d
 sub eax,ecx
 cvtsi2sd xmm0,eax
 divsd xmm0,xmm5
 minsd xmm2,xmm0
 movsd [rbp+_kk],xmm2
 mulsd xmm4,xmm2
 mulsd xmm5,xmm2
 cvtsd2si eax,xmm4
 mov ecx,r13d
 sub ecx,eax
 sar ecx,1
 mov [rbp+_p],ecx
 add ecx,eax
 mov [rbp+_p+8],ecx
 cvtsd2si eax,xmm5
 mov ecx,r14d
 sub ecx,eax
 sar ecx,1
 mov [rbp+_p+4],ecx
 add ecx,eax
 mov [rbp+_p+12],ecx
 mov rax,[rbp+_p]          # a line round it, and a shadow
 mov [rbp+_r],rax
 mov rax,[rbp+_p+8]
 mov [rbp+_r+8],rax
 SCALE ecx,3
 .irp o,0,4,8,12
 add [rbp+_r+\o],ecx
 .endr
 inv fill,r12,_r,0xCFC9C5
 mov rax,[rbp+_p]
 mov [rbp+_r],rax
 mov rax,[rbp+_p+8]
 mov [rbp+_r+8],rax
 dec dword ptr [rbp+_r]
 dec dword ptr [rbp+_r+4]
 inc dword ptr [rbp+_r+8]
 inc dword ptr [rbp+_r+12]
 inv fill,r12,_r,0xA39C97
 inv fill,r12,_p,0xFFFFFF
 mov eax,[rip+pp_gen]      # another document came: the window goes
 cmp eax,[rip+docgen]
 je 1f
 inv PostMessageW,[rip+pp_dlg],0x111,2,0
 jmp 8f
1: cmp dword ptr [rip+pr_tot],0
 je 8f
 mov ecx,[rip+pp_sheet]
 call pp_nth
 cmp eax,[rip+npages]
 jae 8f
 mov r15d,eax
 inv pr_place,rax
 lea rsi,[rip+pr_cap]      # dots of the printer -> pixels here
 .irp o,0,4
 mov eax,[rip+pl_x+\o]
 add eax,[rsi+16+\o]
 cvtsi2sd xmm0,eax
 cvtsi2sd xmm1,dword ptr [rsi+24+\o]
 movsd xmm2,[rbp+_kk]
 divsd xmm2,xmm1
 mulsd xmm0,xmm2
 cvtsd2si eax,xmm0
 add eax,[rbp+_p+\o]
 mov [rbp+_x+\o],eax
 cvtsi2sd xmm0,dword ptr [rip+pl_w+\o]
 mulsd xmm0,xmm2
 cvtsd2si eax,xmm0
 cmp eax,1
 adc eax,0
 mov [rbp+_w+\o],eax
 .endr
 mov rax,[rip+pgw]         # drawn at about the size it is shown at
 cmp dword ptr [rip+pl_turn],0
 je 2f
 mov rax,[rip+pgh]
2: cvtsi2sd xmm0,dword ptr [rbp+_w]
 cvtss2sd xmm1,dword ptr [rax+r15*4]
 divsd xmm0,xmm1
 mulsd xmm0,[rip+c_sh96]
 cvttsd2si edx,xmm0
 inc edx
 inv pp_get,r15,rdx
 test eax,eax
 jz 8f
 lea rdi,[rbp+_bi]
 xor eax,eax
 mov ecx,10
 rep stosd
 mov dword ptr [rbp+_bi],40
 mov eax,[rip+pp_w]
 mov [rbp+_bi+4],eax
 mov eax,[rip+pp_h]
 neg eax
 mov [rbp+_bi+8],eax
 mov dword ptr [rbp+_bi+12],0x200001
 inv SetStretchBltMode,r12,4
 inv StretchDIBits,r12,"dword ptr [rbp+_x]","dword ptr [rbp+_y]","dword ptr [rbp+_w]","dword ptr [rbp+_h]",0,0,"dword ptr [rip+pp_w]","dword ptr [rip+pp_h]",[rip+pp_px],_bi,0,0xCC0020
8: inv BitBlt,[rbx+32],"dword ptr [rbx+40]","dword ptr [rbx+44]",r13,r14,r12,0,0,0xCC0020
 inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_bm]
 inv DeleteDC,r12
 LEAVE_

# ---- the window -----------------------------------------------------------------------------
PROC pp_proc
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov r12,r9
 cmp esi,0x110
 je 1f
 cmp esi,0x2B
 je 2f
 cmp esi,0x20A
 je 3f
 cmp esi,0x111
 je 4f
 cmp esi,2
 je 7f
 xor eax,eax
 LEAVE_
1: mov [rip+pp_dlg],rbx
 mov dword ptr [rip+pp_on],0
 mov dword ptr [rip+pp_wh],0
 STR rcx,"인쇄"
 call u8w
 inv SetWindowTextW,rbx,rax
 lea rsi,[rip+pp_text]
11: movzx edi,word ptr [rsi]
 test edi,edi
 jz 12f
 add rsi,2
 inv u8w,rsi
 inv SetDlgItemTextW,rbx,rdi,rax
 call asciz_next
 jmp 11b
12: STR rcx,"원래 크기 (넘치면 줄임)"
 call u8w
 inv SendDlgItemMessageW,rbx,508,0x143,0,rax
 STR rcx,"용지에 맞춤"
 call u8w
 inv SendDlgItemMessageW,rbx,508,0x143,0,rax
 inv SendDlgItemMessageW,rbx,508,0x14E,"dword ptr [rip+pr_fit]",0
 inv pp_setnum,1
 inv SendDlgItemMessageW,rbx,503,0xC5,3,0
 inv CheckDlgButton,rbx,504,1
 call pp_printers
 mov dword ptr [rip+pp_on],1
 call pp_update
 jmp 8f
2: cmp edi,530
 jne 9f
 inv pp_draw,r12
 jmp 8f
3: mov eax,edi              # the wheel: the sheets
 sar eax,16
 mov ecx,[rip+pp_wh]
 xor ecx,eax
 jns 31f
 mov dword ptr [rip+pp_wh],0
31: add [rip+pp_wh],eax
 mov eax,[rip+pp_wh]
 mov ecx,[rip+pp_sheet]
 inc ecx
 cmp eax,-120
 jle 32f
 sub ecx,2
 cmp eax,120
 jl 8f
32: mov dword ptr [rip+pp_wh],0
 call pp_go
 jmp 8f
4: cmp dword ptr [rip+pp_on],0
 je 9f
 movzx esi,di              # control
 shr edi,16                # what happened to it
 cmp esi,1
 jne 41f
 call pp_update
 cmp word ptr [rip+pr_name_],0
 je 8f
 cmp dword ptr [rip+pr_tot],0
 je 8f
 cmp dword ptr [rip+pr_cp],0
 je 8f
 xor esi,esi
 mov eax,[rip+pp_gen]
 cmp eax,[rip+docgen]
 sete sil
 inv EndDialog,rbx,rsi
 jmp 8f
41: cmp esi,2
 jne 42f
 inv EndDialog,rbx,0
 jmp 8f
42: cmp esi,501
 jne 43f
 cmp edi,1                 # CBN_SELCHANGE
 jne 9f
 call pp_chosen
 jmp 6f
43: cmp esi,502
 jne 44f
 inv pp_settings,1
 jmp 6f
44: cmp esi,508
 jne 45f
 cmp edi,1
 jne 9f
 jmp 6f
45: cmp esi,503
 jne 46f
 cmp edi,0x300             # EN_CHANGE
 jne 9f
 jmp 6f
46: cmp esi,507            # written in: these pages are meant
 jne 47f
 cmp edi,0x300
 jne 9f
 inv CheckDlgButton,rbx,504,0
 inv CheckDlgButton,rbx,505,0
 inv CheckDlgButton,rbx,506,1
 jmp 6f
47: lea eax,[rsi-504]
 cmp eax,2
 ja 48f
 cmp esi,506
 jne 6f
 test edi,edi
 jne 6f
 inv GetDlgItem,rbx,507
 inv SetFocus,rax
 jmp 6f
48: mov ecx,[rip+pp_sheet]
 dec ecx
 cmp esi,509
 je 5f
 add ecx,2
 cmp esi,510
 je 5f
 xor ecx,ecx
 cmp esi,514
 je 5f
 mov ecx,[rip+pr_tot]
 cmp esi,515
 jne 9f
5: call pp_go
 jmp 8f
6: call pp_update
8: mov eax,1
 LEAVE_
7: mov qword ptr [rip+pp_dlg],0
9: xor eax,eax
 LEAVE_
# pp_ask: the window -> eax = 1 to print
PROC pp_ask
 mov dword ptr [rip+pp_sheet],0
 mov dword ptr [rip+pp_page],-1
 mov eax,[rip+docgen]
 mov [rip+pp_gen],eax
 inv GetAncestor,[rip+hwnd],2
 inv DialogBoxIndirectParamW,[rip+hinst],+dlg_print,rax,+pp_proc,0
 mov ebx,eax
 mov rcx,[rip+pp_px]
 mov qword ptr [rip+pp_px],0
 call vfree
 inv SetFocus,[rip+hwnd]
 xor eax,eax
 cmp ebx,1
 sete al
 LEAVE_
