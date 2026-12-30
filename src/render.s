# ============================================================================
#  render.s - page rasterisation on a worker thread through Windows.Data.Pdf
#
#  The worker owns every WinRT object. The UI publishes the view (zoom, scroll,
#  layout) under [g_lock]; the worker picks the most urgent missing bitmap, renders
#  it and posts WM_APP. Bitmaps live in a small cache of slots:
#    base   = whole page (possibly at reduced resolution for huge zooms)
#    detail = just the visible part of a page at full resolution
# ============================================================================
.set NSLOT,192             # page bitmaps: enough for every page of the overview on a large screen
.set NTHUMB,96             # slots behind the first NSLOT hold panel thumbnails
.set C_PAGE,0              # -1 = free
.set C_KIND,4              # 0 base, 1 detail, 2 thumbnail
.set C_GEN,8
.set C_W,12                # full page width in pixels this was rendered for
.set C_X,16
.set C_Y,20
.set C_RW,24
.set C_RH,28
.set C_FW,32               # full page size used for the mapping
.set C_FH,36
.set C_HMEM,40
.set C_BITS,48
.set C_BMI,56
.set C_USE,64
.set C_SIZE,72
.set CSIZE,80

.set WM_RENDERED,0x8001
.set MAXBASE,12000000      # pages above this many pixels get a detail bitmap

.macro VT tbl,fns:vararg      # fill a vtable
 .set _vo,0
 .irp f,\fns
 lea rax,[rip+\f]
 mov [rip+\tbl+_vo],rax
 .set _vo,_vo+8
 .endr
.endm
PROC render_init
 inv InitializeCriticalSection,+g_lock
 inv CreateEventW,0,0,0,0
 mov [rip+ev_work],rax
 inv CreateEventW,0,0,0,0
 mov [rip+ev_done],rax
 inv CreateEventW,0,0,0,0
 mov [rip+ev_async],rax
 lea rdi,[rip+slots]
 mov ecx,NSLOT+NTHUMB
2: mov dword ptr [rdi+C_PAGE],-1
 add rdi,CSIZE
 dec ecx
 jnz 2b
 # vtables are filled at run time, so the image needs no relocations
 VT vt_handler,h_qi,h_ref,h_ref,h_invoke
 VT vt_stream,s_qi,s_addref,s_release,s_read,s_fail,s_seek,s_fail,s_fail,s_ok,s_ok,s_fail,s_fail,s_stat,s_clone
 lea rax,[rip+vt_handler]
 mov [rip+handler],rax
 inv CreateThread,0,0,+worker,0,0,0
 LEAVE_

# load_doc: (re)open the renderer on the current document buffer. eax = HRESULT
.data
 .p2align 3
ld_pos: .quad 0,0          # pages whose size is read, and all
.text
PROC load_doc
 xor eax,eax
 mov [rip+ld_pos],rax
 mov [rip+ld_pos+8],rax
 mov dword ptr [rip+cmd_load],1
 inv SetEvent,[rip+ev_work]
 inv bz_wait,[rip+ev_done],+ld_pos,0
 mov eax,[rip+load_hr]
 LEAVE_

PROC worker,32
 LOC _job,0
 inv RoInitialize,1
2: inv WaitForSingleObject,[rip+ev_work],~0
3: cmp dword ptr [rip+cmd_load],0
 je 4f
 mov dword ptr [rip+cmd_load],0
 call do_load
 mov [rip+load_hr],eax
 inv SetEvent,[rip+ev_done]
4: cmp dword ptr [rip+cmd_mask],0 # a page of the mask finishing (mask.s): drawn at once
 je 5f
 mov dword ptr [rip+cmd_mask],0
 call mk_render
 inv SetEvent,[rip+ev_done]
 jmp 3b
5: call pick_job
 test eax,eax
 jz 2b
 call do_render
 jmp 3b

PROC mkhs                  # rcx = asciz class name -> rax = HSTRING (fast-pass)
 call u8w_mt
 mov rbx,rax
 inv lstrlenW,rbx
 mov edx,eax
 inv WindowsCreateStringReference,rbx,rdx,+hshdr,+hsval
 mov rax,[rip+hsval]
 LEAVE_
PROC u8w_mt                # worker-thread variant of u8w with its own buffer
 mov r8,rcx
 inv MultiByteToWideChar,65001,0,r8,~0,+wbuf_mt,200
 lea rax,[rip+wbuf_mt]
 LEAVE_
release:                   # rcx = interface or 0
 test rcx,rcx
 jz 2f
 sub rsp,40
 mov rax,[rcx]
 call qword ptr [rax+16]
 add rsp,40
2: ret

# await: rcx = IAsyncAction / IAsyncOperation -> eax = HRESULT
PROC await,16
 LOC _info,0
 LOC _st,8
 mov rbx,rcx
 com rbx,6,+handler
 test eax,eax
 js 9f
 inv WaitForSingleObject,[rip+ev_async],~0
 com rbx,0,+IID_IAsyncInfo,_info
 test eax,eax
 js 9f
 mov dword ptr [rbp+_st],0
 com [rbp+_info],8,_st
 mov rcx,[rbp+_info]
 call release
 mov eax,[rbp+_st]
9: LEAVE_

PROC do_load,64
 LOC _stm,0
 LOC _ras,8
 LOC _op,16
 LOC _page,24
 LOC _size,32
 LOC _new,40
 xor eax,eax
 mov [rbp+_stm],rax
 mov [rbp+_ras],rax
 mov [rbp+_op],rax
 mov [rbp+_new],rax
 cmp qword ptr [rip+statics],0
 jne 2f
 STR rcx,"Windows.Data.Pdf.PdfDocument"
 call mkhs
 inv RoGetActivationFactory,rax,+IID_IPdfDocumentStatics,+statics
 test eax,eax
 js 9f
 STR rcx,"Windows.Data.Pdf.PdfPageRenderOptions"
 call mkhs
 inv RoActivateInstance,rax,_op
 test eax,eax
 js 9f
 com [rbp+_op],0,+IID_IPdfPageRenderOptions,+options
 mov rcx,[rbp+_op]
 call release
 mov qword ptr [rbp+_op],0
 com [rip+options],17,+CLSID_Bmp
 com [rip+options],15,1
2: mov rcx,[rip+docbuf]
 mov rdx,[rip+doclen]
 xor r8d,r8d
 call stream_new
 mov [rbp+_stm],rax
 inv CreateRandomAccessStreamOverStream,rax,0,+IID_IRandomAccessStream,_ras
 test eax,eax
 js 9f
 com [rip+statics],8,[rbp+_ras],_op
 test eax,eax
 js 9f
 inv await,[rbp+_op]
 test eax,eax
 js 9f
 com [rbp+_op],8,_new
 test eax,eax
 js 9f
 mov rcx,[rip+pdfdoc]
 call release
 mov rax,[rbp+_new]
 mov [rip+pdfdoc],rax
 com rax,7,+new_npages
 mov eax,[rip+new_npages]
 cmp eax,MAXPAGES
 jbe 3f
 mov dword ptr [rip+new_npages],MAXPAGES
3: xor ebx,ebx              # page sizes in DIP
4: mov eax,[rip+new_npages]
 mov [rip+ld_pos],rbx
 mov [rip+ld_pos+8],rax
 cmp ebx,eax
 jae 8f
 mov dword ptr [rbp+_size],0x44000000 # 512 fallback
 mov dword ptr [rbp+_size+4],0x44000000
 com [rip+pdfdoc],6,ebx,_page
 test eax,eax
 js 5f
 com [rbp+_page],10,_size
 mov rcx,[rbp+_page]
 call release
5: mov rcx,[rip+pgw]
 mov eax,[rbp+_size]
 mov [rcx+rbx*4],eax
 mov rcx,[rip+pgh]
 mov eax,[rbp+_size+4]
 mov [rcx+rbx*4],eax
 inc ebx
 jmp 4b
8: xor eax,eax
9: mov ebx,eax
 .irp v,_op,_ras,_stm
 mov rcx,[rbp+\v]
 call release
 .endr
 mov eax,ebx
 LEAVE_

# page_px: ebx = page -> eax = width, edx = height in pixels at the current zoom
page_px:
 mov rcx,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rcx+rbx*4]
 mulsd xmm0,[rip+scale]
 cvtsd2si eax,xmm0
 mov rcx,[rip+pgh]
 cvtss2sd xmm0,dword ptr [rcx+rbx*4]
 mulsd xmm0,[rip+scale]
 cvtsd2si edx,xmm0
 cmp eax,1
 adc eax,0
 cmp edx,1
 adc edx,0
 ret
# page_xy: ebx = page, eax = its width -> r8d = x, r9d = y in client pixels
page_xy:
 mov rcx,[rip+pgx]
 mov r8d,[rcx+rbx*4]
 sub r8d,[rip+scrollx]
 add r8d,[rip+viewx]
 mov rcx,[rip+pgy]
 mov r9d,[rcx+rbx*4]
 sub r9d,[rip+scrolly]
 add r9d,[rip+barh]
 ret
# thumb_px: ebx = page -> eax = width, edx = height of its thumbnail
thumb_px:
 mov rcx,[rip+pgw]
 cvtss2sd xmm1,dword ptr [rcx+rbx*4]
 mov rcx,[rip+pgh]
 cvtss2sd xmm2,dword ptr [rcx+rbx*4]
 cvtsi2sd xmm0,dword ptr [rip+th_w]
 divsd xmm0,xmm1
 cvtsi2sd xmm3,dword ptr [rip+th_h]
 divsd xmm3,xmm2
 minsd xmm0,xmm3
 mulsd xmm1,xmm0
 mulsd xmm2,xmm0
 cvtsd2si eax,xmm1
 cvtsd2si edx,xmm2
 cmp eax,1
 adc eax,0
 cmp edx,1
 adc edx,0
 ret
# slot_find: ebx = page, ecx = kind -> rax = slot or 0
slot_find:
 lea rax,[rip+slots]
 mov r8d,NSLOT
 cmp ecx,2
 jne 2f
 add rax,NSLOT*CSIZE
 mov r8d,NTHUMB
2: cmp [rax+C_PAGE],ebx
 jne 3f
 cmp [rax+C_KIND],ecx
 je 4f
3: add rax,CSIZE
 dec r8d
 jnz 2b
 xor eax,eax
4: ret
# slot_room: ZF clear when a page slot is free or holds a page out of sight
slot_room:
 lea rax,[rip+slots]
 mov ecx,NSLOT
2: mov edx,[rax+C_PAGE]
 cmp edx,-1
 je 3f
 cmp edx,[rip+vis0]
 jb 3f
 cmp edx,[rip+vis1]
 ja 3f
 add rax,CSIZE
 dec ecx
 jnz 2b
 xor eax,eax
 ret
3: or eax,1
 ret
# base_w: eax = width, edx = height -> eax = width for the base bitmap (edx = height)
base_w:
 mov r8d,eax
 mov r9d,edx
 imul r8,r9
 cmp r8,MAXBASE
 jbe 2f
 cvtsi2sd xmm0,r8
 movsd xmm1,[rip+c3m]
 divsd xmm1,xmm0
 sqrtsd xmm1,xmm1
 cvtsi2sd xmm0,eax
 mulsd xmm0,xmm1
 cvtsd2si eax,xmm0
 cvtsi2sd xmm0,edx
 mulsd xmm0,xmm1
 cvtsd2si edx,xmm0
2: ret

# pick_job: fill the j_* globals with the most urgent bitmap; eax = 0 when idle
PROC pick_job,48
 LOC _w,0
 LOC _h,4
 LOC _x,8
 LOC _y,12
 LOC _last,16
 inv EnterCriticalSection,+g_lock
 xor r12d,r12d
 cmp qword ptr [rip+pdfdoc],0
 je .Lpj_ret
 cmp dword ptr [rip+npages],0
 je .Lpj_ret
 cmp dword ptr [rip+hold],0
 jne .Lpj_ret
 mov eax,[rip+docgen]
 mov [rip+j_gen],eax
 mov r13d,[rip+vis0]
 mov r14d,[rip+vis1]
 # pass 1: base bitmaps of visible pages
 mov ebx,r13d
2: cmp ebx,r14d
 ja 3f
 call .Lpj_base
 jnz .Lpj_ret
 inc ebx
 jmp 2b
 # pass 2: detail of visible pages
3: mov ebx,r13d
4: cmp ebx,r14d
 ja 5f
 call page_px
 mov [rbp+_w],eax
 mov [rbp+_h],edx
 mov ecx,eax
 mov r8d,edx
 imul rcx,r8
 cmp rcx,MAXBASE
 jbe 45f
 call page_xy
 mov [rbp+_x],r8d
 mov [rbp+_y],r9d
 # visible part of the page in page pixels
 mov esi,[rip+viewx]
 sub esi,r8d
 xor eax,eax
 test esi,esi
 cmovs esi,eax
 mov edi,[rip+barh]
 sub edi,r9d
 cmovs edi,eax
 mov r10d,[rip+clientw]
 sub r10d,r8d
 cmp r10d,[rbp+_w]
 cmovg r10d,[rbp+_w]
 mov r11d,[rip+clienth]
 sub r11d,r9d
 cmp r11d,[rbp+_h]
 cmovg r11d,[rbp+_h]
 cmp r10d,esi
 jle 45f
 cmp r11d,edi
 jle 45f
 mov ecx,1
 call slot_find
 test rax,rax
 jz 6f
 mov ecx,[rip+docgen]
 cmp [rax+C_GEN],ecx
 jne 6f
 mov ecx,[rbp+_w]
 cmp [rax+C_W],ecx
 jne 6f
 cmp [rax+C_X],esi
 jg 6f
 cmp [rax+C_Y],edi
 jg 6f
 mov ecx,[rax+C_X]
 add ecx,[rax+C_RW]
 cmp ecx,r10d
 jl 6f
 mov ecx,[rax+C_Y]
 add ecx,[rax+C_RH]
 cmp ecx,r11d
 jge 45f
6: # not covered: render the visible part plus a margin for panning
 mov eax,[rip+clientw]
 shr eax,2
 mov edx,[rip+clienth]
 shr edx,2
 xor r8d,r8d
 sub esi,eax
 cmovs esi,r8d
 sub edi,edx
 cmovs edi,r8d
 add r10d,eax
 cmp r10d,[rbp+_w]
 cmovg r10d,[rbp+_w]
 add r11d,edx
 cmp r11d,[rbp+_h]
 cmovg r11d,[rbp+_h]
 sub r10d,esi
 sub r11d,edi
 mov [rip+j_page],ebx
 mov dword ptr [rip+j_kind],1
 mov [rip+j_x],esi
 mov [rip+j_y],edi
 mov [rip+j_rw],r10d
 mov [rip+j_rh],r11d
 mov eax,[rbp+_w]
 mov [rip+j_w],eax
 mov [rip+j_fw],eax
 mov eax,[rbp+_h]
 mov [rip+j_fh],eax
 mov r12d,1
 jmp .Lpj_ret
45: inc ebx
 jmp 4b
5: # pass 2b: the first page of the file just opened, for the list on the empty window
 cmp dword ptr [rip+cv_want],0
 je 50f
 mov dword ptr [rip+cv_want],0
 mov eax,[rip+cv_gen]
 cmp eax,[rip+docgen]
 jne 50f
 mov rcx,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rcx]
 mov rcx,[rip+pgh]
 cvtss2sd xmm1,dword ptr [rcx]
 pxor xmm2,xmm2
 ucomisd xmm0,xmm2
 jbe 50f
 ucomisd xmm1,xmm2
 jbe 50f
 mov eax,COVERW
 cvtsi2sd xmm3,eax
 mulsd xmm1,xmm3
 divsd xmm1,xmm0
 cvtsd2si r15d,xmm1
 cmp r15d,1
 adc r15d,0
 mov eax,COVERMAXH
 cmp r15d,eax
 cmovg r15d,eax
 lea rcx,[rip+cv_path]
 call cv_hash              # (it takes rdx, r8, r9)
 mov [rip+cv_jhash],rax
 xor eax,eax
 mov [rip+j_page],eax
 mov [rip+j_x],eax
 mov [rip+j_y],eax
 mov dword ptr [rip+j_kind],3
 mov dword ptr [rip+j_rw],COVERW
 mov dword ptr [rip+j_w],COVERW
 mov dword ptr [rip+j_fw],COVERW
 mov [rip+j_rh],r15d
 mov [rip+j_fh],r15d
 mov r12d,1
 jmp .Lpj_ret
50: # pass 3: thumbnails in the panel
 cmp dword ptr [rip+viewx],0
 je 52f
 mov ebx,[rip+pvis0]
51: cmp ebx,[rip+pvis1]
 jg 52f
 cmp ebx,[rip+npages]
 jae 52f
 call thumb_px
 mov r15d,2
 call .Lpj_check
 jnz .Lpj_ret
 inc ebx
 jmp 51b
52: # pass 4: prefetch the neighbours while memory is cheap
 cmp qword ptr [rip+cachebytes],30000000
 ja .Lpj_ret
 lea ebx,[r14+1]
 cmp ebx,[rip+npages]
 jae 7f
 call .Lpj_base
 jnz .Lpj_ret
 call pv_two               # the other one of the next pair
 jz 7f
 lea ebx,[r14+2]
 cmp ebx,[rip+npages]
 jae 7f
 call .Lpj_base
 jnz .Lpj_ret
7: mov ebx,r13d
 dec ebx
 js .Lpj_ret
 call .Lpj_base
.Lpj_ret:
 inv LeaveCriticalSection,+g_lock
 mov eax,r12d
 LEAVE_
.Lpj_base:                 # queue the base bitmap of page ebx if missing/stale
 call page_px
 call base_w
 xor r15d,r15d
.Lpj_check:                # r15d = kind, eax, edx = wanted size
 mov esi,eax
 mov edi,edx
 mov ecx,r15d
 call slot_find
 test rax,rax
 jnz 81f
 cmp r15d,2                # thumbnails have their own slots
 je 8f
 call slot_room            # no room without dropping a visible page: wait, or the
 jnz 8f                    #  pages would push each other out for ever (flicker)
 xor eax,eax
 ret
81: mov ecx,[rip+docgen]
 cmp [rax+C_GEN],ecx
 jne 8f
 cmp [rax+C_W],esi
 jne 8f
 xor eax,eax
 ret
8: mov [rip+j_page],ebx
 mov [rip+j_kind],r15d
 xor eax,eax
 mov [rip+j_x],eax
 mov [rip+j_y],eax
 mov [rip+j_rw],esi
 mov [rip+j_rh],edi
 mov [rip+j_w],esi
 mov [rip+j_fw],esi
 mov [rip+j_fh],edi
 mov r12d,1
 test r12d,r12d
 ret

PROC do_render,80
 LOC _page,0
 LOC _stm,8
 LOC _ras,16
 LOC _op,24
 LOC _rect,32
 LOC _hg,48
 LOC _ok,56
 LOC _hash,64
 xor eax,eax
 mov [rbp+_page],rax
 mov [rbp+_stm],rax
 mov [rbp+_ras],rax
 mov [rbp+_op],rax
 mov [rbp+_hg],rax
 mov [rbp+_ok],rax
 com [rip+pdfdoc],6,"dword ptr [rip+j_page]",_page
 test eax,eax
 js .Ldr_end
 # SourceRect in DIP = pixels * (page DIP / full pixels)
 mov ebx,[rip+j_page]
 mov rax,[rip+pgw]
 movss xmm2,dword ptr [rax+rbx*4]
 cvtsi2ss xmm0,dword ptr [rip+j_fw]
 divss xmm2,xmm0
 mov rax,[rip+pgh]
 movss xmm3,dword ptr [rax+rbx*4]
 cvtsi2ss xmm0,dword ptr [rip+j_fh]
 divss xmm3,xmm0
 .irp o,0,8
 cvtsi2ss xmm0,dword ptr [rip+j_x+\o]
 mulss xmm0,xmm2
 movss [rbp+_rect+\o],xmm0
 cvtsi2ss xmm0,dword ptr [rip+j_y+\o]
 mulss xmm0,xmm3
 movss [rbp+_rect+4+\o],xmm0
 .endr
 com [rip+options],7,_rect
 com [rip+options],9,"dword ptr [rip+j_rw]"
 com [rip+options],11,"dword ptr [rip+j_rh]"
 inv CreateStreamOnHGlobal,0,0,_stm
 test eax,eax
 js .Ldr_end
 inv CreateRandomAccessStreamOverStream,[rbp+_stm],0,+IID_IRandomAccessStream,_ras
 test eax,eax
 js .Ldr_end
 com [rbp+_page],7,[rbp+_ras],[rip+options],_op
 test eax,eax
 js .Ldr_end
 inv await,[rbp+_op]
 test eax,eax
 js .Ldr_end
 mov dword ptr [rbp+_ok],1
.Ldr_end:
 cmp qword ptr [rbp+_stm],0
 je 2f
 inv GetHGlobalFromStream,[rbp+_stm],_hg
2:
 .irp v,_op,_ras,_stm,_page
 mov rcx,[rbp+\v]
 call release
 .endr
 inv EnterCriticalSection,+g_lock
 mov eax,[rip+j_gen]
 cmp eax,[rip+docgen]
 je 3f
 cmp qword ptr [rbp+_hg],0  # the document changed meanwhile: not wanted any more
 je 5f
 inv GlobalFree,[rbp+_hg]
 jmp 5f
3: cmp dword ptr [rip+j_kind],3
 je .Ldr_cover
 cmp dword ptr [rip+j_kind],4
 je .Ldr_mask
 call .Ldr_slot
 # rbx = slot to fill; failures are cached as empty slots so they are not retried
 mov eax,[rip+j_page]
 mov [rbx+C_PAGE],eax
 mov eax,[rip+j_kind]
 mov [rbx+C_KIND],eax
 mov eax,[rip+j_gen]
 mov [rbx+C_GEN],eax
 mov eax,[rip+j_w]
 mov [rbx+C_W],eax
 .irp o,0,4,8,12,16,20
 mov eax,[rip+j_x+\o]
 mov [rbx+C_X+\o],eax
 .endr
 inc dword ptr [rip+usetick]
 mov eax,[rip+usetick]
 mov [rbx+C_USE],eax
 cmp dword ptr [rbp+_ok],0
 je 4f
 mov rcx,[rbp+_hg]
 mov [rbx+C_HMEM],rcx
 inv GlobalSize,rcx
 xor ecx,ecx
 cmp dword ptr [rip+j_kind],2 # thumbnails have their own budget
 cmove rax,rcx
 mov [rbx+C_SIZE],rax
 add [rip+cachebytes],rax
 inv GlobalLock,[rbp+_hg]
 test rax,rax
 jz 4f
 cmp word ptr [rax],0x4D42  # "BM"
 jne 4f
 lea rcx,[rax+14]
 mov [rbx+C_BMI],rcx
 mov ecx,[rax+10]
 add rcx,rax
 mov [rbx+C_BITS],rcx
 jmp 5f
4: cmp qword ptr [rbp+_hg],0
 je 5f
 cmp dword ptr [rbp+_ok],0
 jne 5f
 inv GlobalFree,[rbp+_hg]
5: inv LeaveCriticalSection,+g_lock
 inv PostMessageW,[rip+hwnd],WM_RENDERED,0,0
 LEAVE_
.Ldr_mask:                 # the picture of a page for the mask finishing: handed over whole
 mov rax,[rbp+_hg]
 cmp dword ptr [rbp+_ok],0
 jne 1f
 test rax,rax
 jz 1f
 inv GlobalFree,rax
 xor eax,eax
1: mov [rip+mk_hg],rax
 inv LeaveCriticalSection,+g_lock
 LEAVE_
.Ldr_cover:                # the picture goes to a file of its own, not to a slot
 mov rax,[rip+cv_jhash]
 mov [rbp+_hash],rax
 inv LeaveCriticalSection,+g_lock
 cmp dword ptr [rbp+_ok],0
 je 1f
 inv cv_save,[rbp+_hash],[rbp+_hg]
1: cmp qword ptr [rbp+_hg],0
 je 2f
 inv GlobalFree,[rbp+_hg]
2: inc dword ptr [rip+cv_done]
 inv PostMessageW,[rip+hwnd],WM_RENDERED,0,0
 LEAVE_
.Ldr_slot:                 # rbx = slot of the same page/kind, a free one, or the LRU
 mov ebx,[rip+j_page]
 mov ecx,[rip+j_kind]
 call slot_find
 test rax,rax
 jnz 7f
 cmp dword ptr [rip+j_kind],2
 je .Ldr_thumb
 lea rdx,[rip+slots]
 mov ecx,NSLOT
 xor eax,eax
 or r8d,-1
2: cmp dword ptr [rdx+C_PAGE],-1
 jne 3f
 cmp qword ptr [rip+cachebytes],60000000
 ja 4f
 mov rax,rdx
 jmp 8f
3: mov r9d,[rdx+C_PAGE]    # evict invisible pages first
 cmp r9d,[rip+vis0]
 jb 5f
 cmp r9d,[rip+vis1]
 jbe 4f
5: cmp [rdx+C_USE],r8d
 jae 4f
 mov r8d,[rdx+C_USE]
 mov rax,rdx
4: add rdx,CSIZE
 dec ecx
 jnz 2b
 test rax,rax
 jnz 7f
 lea rdx,[rip+slots]       # everything is visible: free slot, else the oldest
 mov ecx,NSLOT
 or r8d,-1
6: cmp dword ptr [rdx+C_PAGE],-1
 je 65f
 cmp [rdx+C_USE],r8d
 jae 66f
 mov r8d,[rdx+C_USE]
 mov rax,rdx
66: add rdx,CSIZE
 dec ecx
 jnz 6b
 jmp 7f
65: mov rax,rdx
8: mov rbx,rax
 ret
7: mov rbx,rax
 jmp slot_free
.Ldr_thumb:                # a free one, or the LRU that is out of sight
 lea rdx,[rip+slots+NSLOT*CSIZE]
 mov rax,rdx
 mov ecx,NTHUMB
 or r8d,-1
2: mov r9d,[rdx+C_PAGE]
 cmp r9d,-1
 je 65b
 cmp r9d,[rip+pvis0]
 jl 3f
 cmp r9d,[rip+pvis1]
 jle 4f
3: cmp [rdx+C_USE],r8d
 jae 4f
 mov r8d,[rdx+C_USE]
 mov rax,rdx
4: add rdx,CSIZE
 dec ecx
 jnz 2b
 jmp 7b
slot_free:                 # rbx = slot
 sub rsp,40
 mov rcx,[rbx+C_HMEM]
 test rcx,rcx
 jz 2f
 mov rax,[rbx+C_SIZE]
 sub [rip+cachebytes],rax
 call GlobalUnlock
 mov rcx,[rbx+C_HMEM]
 call GlobalFree
2: xor eax,eax
 mov [rbx+C_HMEM],rax
 mov [rbx+C_BITS],rax
 mov [rbx+C_SIZE],rax
 mov dword ptr [rbx+C_PAGE],-1
 add rsp,40
 ret
PROC thumbs_clear          # the thumbnails got another size
 lea rbx,[rip+slots+NSLOT*CSIZE]
 mov esi,NTHUMB
2: call slot_free
 add rbx,CSIZE
 dec esi
 jnz 2b
 LEAVE_
PROC slots_clear           # drop everything (a different document was opened)
 lea rbx,[rip+slots]
 mov esi,NSLOT+NTHUMB
2: call slot_free
 add rbx,CSIZE
 dec esi
 jnz 2b
 LEAVE_

# slots_perm: the page order changed to [ordlist]; move the bitmaps along
PROC slots_perm
 lea rbx,[rip+slots]
 mov esi,NSLOT+NTHUMB
 lea rdi,[rip+ordlist]
2: mov eax,[rbx+C_PAGE]
 cmp eax,-1
 je 5f
 xor ecx,ecx
3: cmp ecx,[rip+ordn]
 jae 4f
 cmp [rdi+rcx*4],eax
 je 45f
 inc ecx
 jmp 3b
4: call slot_free
 jmp 5f
45: mov [rbx+C_PAGE],ecx
 mov eax,[rip+docgen]      # still up to date if it was before
 dec eax
 cmp [rbx+C_GEN],eax
 jne 5f
 inc dword ptr [rbx+C_GEN]
5: add rbx,CSIZE
 dec esi
 jnz 2b
 LEAVE_

# ---- completion handler shared by all async calls ---------------------------------
h_qi:
 lea r9,[rip+iids_handler]
 mov r10d,4
 jmp com_qi
# com_qi: QueryInterface against the r10d ids at r9; AddRef via slot 1
com_qi:
 movups xmm0,[rdx]
2: movups xmm1,[r9]
 pcmpeqb xmm1,xmm0
 pmovmskb eax,xmm1
 cmp eax,0xFFFF
 je 3f
 add r9,16
 dec r10d
 jnz 2b
 mov qword ptr [r8],0
 mov eax,0x80004002
 ret
3: mov [r8],rcx
 sub rsp,40
 mov rax,[rcx]
 call qword ptr [rax+8]
 add rsp,40
 xor eax,eax
 ret
h_ref:
 mov eax,1
 ret
h_invoke:
 sub rsp,40
 mov rcx,[rip+ev_async]
 call SetEvent
 add rsp,40
 xor eax,eax
 ret

# ---- read-only IStream over the document buffer: {vtable, ref, base, size, pos} -------
PROC stream_new            # rcx = base, rdx = size, r8 = position -> rax
 mov rsi,rcx
 mov rdi,rdx
 mov rbx,r8
 inv GetProcessHeap
 inv HeapAlloc,rax,0,48
 lea rcx,[rip+vt_stream]
 mov [rax],rcx
 mov qword ptr [rax+8],1
 mov [rax+16],rsi
 mov [rax+24],rdi
 mov [rax+32],rbx
 LEAVE_
s_qi:
 lea r9,[rip+iids_stream]
 mov r10d,3
 jmp com_qi
s_addref:
 mov eax,1
 lock xadd [rcx+8],rax
 inc eax
 ret
PROC s_release
 or rbx,-1
 lock xadd [rcx+8],rbx
 dec ebx
 jnz 2f
 mov rsi,rcx
 inv GetProcessHeap
 inv HeapFree,rax,0,rsi
2: mov eax,ebx
 LEAVE_
s_read:                    # (this, buf, cb, *read)
 push rsi
 push rdi
 mov r8d,r8d
 mov r10,rcx
 mov rax,[r10+24]
 sub rax,[r10+32]
 jns 2f
 xor eax,eax
2: cmp rax,r8
 cmova rax,r8
 mov rsi,[r10+16]
 add rsi,[r10+32]
 mov rdi,rdx
 mov rcx,rax
 rep movsb
 add [r10+32],rax
 test r9,r9
 jz 3f
 mov [r9],eax
3: cmp rax,r8
 mov eax,0
 setb al                   # S_FALSE on a short read
 pop rdi
 pop rsi
 ret
s_seek:                    # (this, move, origin, *newpos)
 cmp r8d,1
 jb 3f
 ja 2f
 add rdx,[rcx+32]
 jmp 3f
2: add rdx,[rcx+24]
3: test rdx,rdx
 js 5f
 mov [rcx+32],rdx
 test r9,r9
 jz s_ok
 mov [r9],rdx
s_ok:
 xor eax,eax
 ret
5: mov eax,0x80030019
 ret
s_fail:
 mov eax,0x80004001
 ret
s_stat:                    # (this, STATSTG*, flags)
 push rdi
 mov r10,rcx
 mov rdi,rdx
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rdx+8],2   # STGTY_STREAM
 mov rax,[r10+24]
 mov [rdx+16],rax
 pop rdi
 xor eax,eax
 ret
PROC s_clone               # (this, **out)
 mov rbx,rdx
 mov rdx,[rcx+24]
 mov r8,[rcx+32]
 mov rcx,[rcx+16]
 call stream_new
 mov [rbx],rax
 xor eax,eax
 LEAVE_
