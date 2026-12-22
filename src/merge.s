# ============================================================================
#  merge.s - page order and merging
#
#  Both end in write_tree: one incremental update with a flat page tree in the
#  order given by [ordlist]. Merging first copies every object the pages of the
#  other file need, under new numbers. While the other file is read, the parser's
#  globals are exchanged with the sw_* block ([swapped] = 1) and references written
#  through wval are renumbered.
# ============================================================================
.set L_NUM,0               # a page: object number (in this document)
.set L_PARENT,4            # number of the node that holds it
.set L_PTR,8
.set L_ATTR,16             # inherited attributes, order of attrkeys
.set LSIZE,48

leaf_ptr:                  # eax = leaf index -> rax
 imul rax,rax,LSIZE
 add rax,[rip+leafs]
 ret
# collect: rax = raw tree node, ecx = number of its parent: append its pages to [leafs]
collect:
 push rbx
 push rsi
 push rdi
 push r12
 push r13
 mov r13d,ecx
 call resolve
 mov rbx,rax
 test rax,rax
 jz .Lco_ret
 inc dword ptr [rip+co_nodes]
 cmp dword ptr [rip+co_nodes],MAXPAGES*4
 ja .Lco_bad
 mov r12d,[rip+resnum]
 DGETR Kids
 mov rdi,rax
 push qword ptr [rip+pg_attr]
 push qword ptr [rip+pg_attr+8]
 push qword ptr [rip+pg_attr+16]
 push qword ptr [rip+pg_attr+24]
 .irp it,0,8,16,24
 lea rdx,[rip+attrkeys+\it*2]
 mov rax,rbx
 call dget
 test rax,rax
 jz 2f
 mov [rip+pg_attr+\it],rax
2:
 .endr
 test rdi,rdi
 jnz 3f
 mov eax,[rip+leafn]
 cmp eax,MAXPAGES
 jae .Lco_bad
 inc dword ptr [rip+leafn]
 call leaf_ptr
 mov [rax+L_NUM],r12d
 mov [rax+L_PARENT],r13d
 mov [rax+L_PTR],rbx
 movups xmm0,[rip+pg_attr]
 movups [rax+L_ATTR],xmm0
 movups xmm0,[rip+pg_attr+16]
 movups [rax+L_ATTR+16],xmm0
 jmp 8f
3: cmp dword ptr [rip+swapped],0 # tree nodes of the other file are not copied
 je 4f
 test r12d,r12d
 jz 4f
 mov rax,[rip+im_map]
 mov dword ptr [rax+r12*4],-1
4: cmp dword ptr [rip+pw_depth],48
 jae 8f
 inc dword ptr [rip+pw_depth]
 mov rsi,rdi
 call lex
5: call skipws
 cmp al,']'
 je 7f
 mov rax,rsi
 mov ecx,r12d
 call collect
 call skipval
 test eax,eax
 jnz 5b
7: dec dword ptr [rip+pw_depth]
8: pop qword ptr [rip+pg_attr+24]
 pop qword ptr [rip+pg_attr+16]
 pop qword ptr [rip+pg_attr+8]
 pop qword ptr [rip+pg_attr]
.Lco_ret:
 pop r13
 pop r12
 pop rdi
 pop rsi
 pop rbx
 ret
.Lco_bad:
 THROW E_STRUCT
PROC collect_all           # append every page of the current parser document
 xor eax,eax
 mov [rip+pw_depth],eax
 mov [rip+co_nodes],eax
 lea rdi,[rip+pg_attr]
 mov ecx,4
 rep stosq
 mov rax,[rip+trailer]
 DGETR Root
 DGET Pages
 xor ecx,ecx
 call collect
 LEAVE_

# tree_begin: start a transaction that will rewrite the page tree
PROC tree_begin
 cmp dword ptr [rip+ix_ok],0
 jne 2f
 call doc_index
 mov dword ptr [rip+ix_ok],1
2: cmp dword ptr [rip+encrypted],0
 je 3f
 THROW E_ENCRYPT
3: inv arena_reset,+a_tmp
 lea rax,[rip+a_tmp]
 mov [rip+curarena],rax
 inv aalloc,MAXPAGES*LSIZE
 mov [rip+leafs],rax
 mov dword ptr [rip+leafn],0
 mov rax,[rip+trailer]
 DGETR Root
 DGET Pages
 call resolve
 mov [rip+root_ptr],rax
 mov ecx,[rip+resnum]
 mov [rip+root_num],ecx
 test ecx,ecx
 jz 8f
 mov rbx,rax
 mov edx,ecx
 shl rdx,4
 add rdx,[rip+objtab]
 mov rdx,[rdx+8]
 shr rdx,48
 mov [rip+root_gen],edx
 DGETR Kids
 test rax,rax
 jz 8f
 call collect_all
 mov eax,[rip+leafn]
 cmp eax,[rip+npages]      # the renderer must agree about what a page is
 jne 8f
 mov [rip+ed_nmain],eax
 call tx_begin
 LEAVE_
8: THROW E_STRUCT

wrefg:                     # eax = number, edx = generation -> "n g R "
 push rdx
 call wint
 WS " "
 pop rax
 call wint
 WS " R "
 ret
wparent:
 WS "/Parent "
 mov eax,[rip+root_num]
 mov edx,[rip+root_gen]
 jmp wrefg
# wattr: rcx = leaf, edx = attribute 0..3, r8 = default text (0 = leave it out)
PROC wattr
 mov rbx,[rcx+rdx*8+L_ATTR]
 mov r12,r8
 mov r13d,edx
 mov rax,rbx
 or rax,r8
 jz 9f
 WS "/"
 lea rdx,[rip+attrkeys]
 mov eax,r13d
 shl eax,4
 add rdx,rax
 call wstr
 WS " "
 test rbx,rbx
 jz 2f
 mov rsi,rbx
 call skipval
 test eax,eax
 jz 2f
 mov rdx,rbx
 mov rcx,rsi
 sub rcx,rbx
 call wval
 jmp 3f
2: mov rdx,r12
 test rdx,rdx
 jnz 25f
 lea rdx,[rip+s_null]
25: call wstr
3: WS "\n"
9: LEAVE_

# write_tree: [ordlist] (leaf indices, [ordn] of them) becomes the page tree
PROC write_tree
 xor ebx,ebx               # pages that hang elsewhere move below the root
2: cmp ebx,[rip+ordn]
 jae 5f
 lea rax,[rip+ordlist]
 mov eax,[rax+rbx*4]
 call leaf_ptr
 mov rsi,rax
 mov eax,[rsi+L_NUM]
 test eax,eax
 jz 3f
 mov ecx,[rsi+L_PARENT]
 cmp ecx,[rip+root_num]
 je 4f
 jmp 35f
3: call newnum
 mov [rsi+L_NUM],eax
35: call tx_obj
 WS "<< "
 call wparent
 inv dict_copy,[rsi+L_PTR],+sk_page
 .irp n,0,1,2,3
 inv wattr,rsi,\n,0
 .endr
 WS ">>\nendobj\n"
 mov eax,[rip+root_num]
 mov [rsi+L_PARENT],eax
4: inc ebx
 jmp 2b
5: mov eax,[rip+root_num]
 call tx_obj
 WS "<< /Count "
 mov eax,[rip+ordn]
 call wint
 WS "\n/Kids ["
 xor ebx,ebx
6: cmp ebx,[rip+ordn]
 jae 7f
 lea rax,[rip+ordlist]
 mov eax,[rax+rbx*4]
 call leaf_ptr
 mov eax,[rax+L_NUM]
 mov edx,eax
 shl rdx,4
 add rdx,[rip+objtab]
 mov rdx,[rdx+8]
 shr rdx,48
 call wrefg
 inc ebx
 test bl,7
 jnz 6b
 WS "\n"
 jmp 6b
7: WS "]\n"
 inv dict_copy,[rip+root_ptr],+sk_pages
 WS ">>\nendobj\n"
 call tx_end
 LEAVE_

PROC ed_reorder            # the caller filled [ordlist] with a permutation
 call tree_begin
 call write_tree
 LEAVE_

# ed_merge: [segs] = {path or 0, first page, end page} - files and page ranges of the
#           open document, in the order of the result
PROC ed_merge
 call tree_begin
 mov dword ptr [rip+ordn],0
 lea rbx,[rip+segs]
 mov r12d,[rip+segn]
2: dec r12d
 js 6f
 mov esi,[rbx+8]
 mov edi,[rbx+12]
 mov rcx,[rbx]
 add rbx,16
 test rcx,rcx
 jz 3f
 mov esi,[rip+leafn]
 call im_file
 mov edi,[rip+leafn]
3: cmp esi,edi
 jae 2b
 mov eax,[rip+ordn]
 cmp eax,MAXPAGES
 jae 8f
 lea rdx,[rip+ordlist]
 mov [rdx+rax*4],esi
 inc dword ptr [rip+ordn]
 inc esi
 jmp 3b
6: call write_tree
 LEAVE_
8: THROW E_STRUCT

# ---- reading the other file ---------------------------------------------------------
swap_docs:                 # exchange the parser's document with the sw_* block
 .irp v,docbuf,doclen,objtab,trailer,prevxref,a_doc,a_doc+8,a_doc+16
 mov rax,[rip+sw_\v]
 xchg rax,[rip+\v]
 mov [rip+sw_\v],rax
 .endr
 .irp v,objmax,encrypted,xrefstm
 mov eax,[rip+sw_\v]
 xchg eax,[rip+\v]
 mov [rip+sw_\v],eax
 .endr
 xor dword ptr [rip+swapped],1
 ret
PROC src_free              # after an import, finished or not
 cmp dword ptr [rip+swapped],0
 je 2f
 call swap_docs
2: .irp v,src_buf,src_tab,im_map
 mov rcx,[rip+\v]
 test rcx,rcx
 jz 3f
 mov qword ptr [rip+\v],0
 inv VirtualFree,rcx,0,0x8000
3:
 .endr
 cmp qword ptr [rip+sw_a_doc],0
 je 4f
 inv arena_reset,+sw_a_doc
4: LEAVE_

# wval: write the value text rdx, rcx = length; in the other file renumber references
wval:
 cmp dword ptr [rip+swapped],0
 je wmem
 push rbx
 push rsi
 push rdi
 push r12
 mov rbx,rdx               # written up to here
 lea r12,[rdx+rcx]
 mov rsi,rdx
2: cmp rsi,r12
 jae 5f
 call lex
 test eax,eax
 jz 5f
 cmp eax,T_NUM
 jne 2b
 push rsi
 mov rdi,rdx
 mov rsi,rdx
 call isref
 test eax,eax
 jnz 3f
 pop rsi
 jmp 2b
3: add rsp,8
 call mapref
 push rax
 mov rdx,rbx
 mov rcx,rdi
 sub rcx,rdx
 call wmem
 mov rbx,rsi
 pop rax
 test eax,eax
 jz 4f
 call wint
 WS " 0 R"
 jmp 2b
4: WS "null"
 jmp 2b
5: mov rdx,rbx
 mov rcx,r12
 sub rcx,rdx
 call wmem
 pop r12
 pop rdi
 pop rsi
 pop rbx
 ret
mapref:                    # eax = number in the other file -> new number, 0 = null
 cmp eax,MAXOBJ
 jae 3f
 mov r8,[rip+im_map]
 mov ecx,[r8+rax*4]
 test ecx,ecx
 jz 2f
 mov eax,ecx
 inc ecx                   # -1 = not copied
 jz 3f
 ret
2: mov rdx,rax
 shl rdx,4
 add rdx,[rip+objtab]
 cmp qword ptr [rdx],0
 je 3f
 mov edx,eax
 xor r8d,r8d
 jmp im_push
3: xor eax,eax
 ret
im_push:                   # edx = number, r8d = leaf + 1 or 0: queue it -> eax = new number
 mov eax,[rip+sw_objmax]
 cmp eax,MAXOBJ-1
 jae 3f
 inc dword ptr [rip+sw_objmax]
 mov rcx,[rip+im_map]
 test edx,edx
 jz 2f
 mov [rcx+rdx*4],eax
2: mov r9d,[rip+im_qn]
 inc dword ptr [rip+im_qn]
 mov [rcx+r9*8+MAXOBJ*4],edx
 mov [rcx+r9*8+MAXOBJ*4+4],r8d
 ret
3: THROW E_STRUCT

PROC im_file,16            # rcx = path: copy all pages of that file, append them to [leafs]
 LOC _size,0
 LOC _got,8
 mov rbx,rcx
 mov [rip+im_name],rcx
 inv CreateFileW,rbx,0x80000000,7,0,3,0x08000000,0
 mov r12,rax
 cmp rax,-1
 je .Lif_read
 inv GetFileSizeEx,r12,_size
 mov rsi,[rbp+_size]
 mov rax,DOCRESERVE/4
 cmp rsi,rax
 ja .Lif_close
 test rsi,rsi
 jz .Lif_close
 lea rdx,[rsi+4096]
 inv VirtualAlloc,0,rdx,0x3000,4
 mov [rip+src_buf],rax
 test rax,rax
 jz .Lif_mem
 mov rdi,rax
 add rsi,rax               # end
2: mov r8,rsi
 sub r8,rdi
 jz 3f
 mov eax,0x10000000
 cmp r8,rax
 cmova r8,rax
 inv ReadFile,r12,rdi,r8,_got,0
 test eax,eax
 jz .Lif_close
 mov eax,[rbp+_got]
 test eax,eax
 jz .Lif_close
 add rdi,rax
 jmp 2b
3: inv CloseHandle,r12
 inv VirtualAlloc,0,MAXOBJ*16,0x3000,4
 mov [rip+src_tab],rax
 test rax,rax
 jz .Lif_mem2
 inv VirtualAlloc,0,MAXOBJ*12,0x3000,4 # number map, then the queue
 mov [rip+im_map],rax
 test rax,rax
 jz .Lif_mem2
 cmp qword ptr [rip+sw_a_doc],0
 jne 4f
 inv arena_init,+sw_a_doc
4: mov rax,[rip+src_buf]
 mov [rip+sw_docbuf],rax
 mov rax,[rbp+_size]
 mov [rip+sw_doclen],rax
 mov rax,[rip+src_tab]
 mov [rip+sw_objtab],rax
 mov dword ptr [rip+sw_objmax],0
 call swap_docs
 call seal_doc
 call doc_index
 cmp dword ptr [rip+encrypted],0
 je 5f
 THROW E_ENCRYPT
5: mov rax,[rip+trailer]   # the catalog stays behind
 DGETR Root
 mov eax,[rip+resnum]
 test eax,eax
 jz 6f
 mov rcx,[rip+im_map]
 mov dword ptr [rcx+rax*4],-1
6: mov r15d,[rip+leafn]
 call collect_all
 mov ebx,r15d
 cmp ebx,[rip+leafn]
 je .Lif_bad
 mov dword ptr [rip+im_qn],0
 mov r14d,[rip+sw_objmax]  # number of queue entry 0
 # the pages get their numbers first, so links between them survive
7: cmp ebx,[rip+leafn]
 jae 9f
 mov rax,[rip+im_skip]     # pages the mask finishing replaces: not copied, nothing points to them
 test rax,rax
 jz 71f
 mov ecx,ebx
 sub ecx,r15d
 cmp byte ptr [rax+rcx],0
 je 71f
 mov eax,ebx
 call leaf_ptr
 mov edx,[rax+L_NUM]
 test edx,edx
 jz 72f
 mov rcx,[rip+im_map]
 mov dword ptr [rcx+rdx*4],-1
72: inc ebx
 jmp 7b
71: mov eax,ebx
 call leaf_ptr
 mov rsi,rax
 mov edx,[rsi+L_NUM]
 test edx,edx
 jz 8f
 mov rcx,[rip+im_map]
 mov eax,[rcx+rdx*4]
 lea ecx,[rax-1]
 cmp ecx,-3
 jbe 85f                   # the same page object listed twice
8: lea r8d,[rbx+1]
 call im_push
85: mov [rsi+L_NUM],eax
 mov eax,[rip+root_num]
 mov [rsi+L_PARENT],eax
 inc ebx
 jmp 7b
9: xor ebx,ebx             # write the queue; it grows with every new reference
.Lif_next:
 cmp ebx,[rip+im_qn]
 jae .Lif_done
 mov rax,[rip+im_map]
 mov r12d,[rax+rbx*8+MAXOBJ*4]
 mov r13d,[rax+rbx*8+MAXOBJ*4+4]
 lea eax,[r14+rbx]
 inc ebx
 call tx_obj
 test r13d,r13d
 jz .Lif_obj
 lea eax,[r13-1]
 call leaf_ptr
 mov rsi,rax
 WS "<< "
 call wparent
 inv dict_copy,[rsi+L_PTR],+sk_import
 STR r8,"<< >>"            # nothing may be inherited from the new root
 inv wattr,rsi,0,r8
 STR r8,"[0 0 612 792]"
 inv wattr,rsi,1,r8
 mov rax,[rsi+L_ATTR+16]
 test rax,rax
 cmovz rax,[rsi+L_ATTR+8]
 mov [rsi+L_ATTR+16],rax
 STR r8,"[0 0 612 792]"
 inv wattr,rsi,2,r8
 STR r8,"0"
 inv wattr,rsi,3,r8
 WS ">>\nendobj\n"
 jmp .Lif_next
.Lif_obj:
 shl r12,4
 add r12,[rip+objtab]
 mov r12,[r12]
 mov rax,r12
 call strm
 test eax,eax
 jz 2f
 mov rsi,rdx
 mov rdi,rcx
 call st_begin
 inv dict_copy,r12,+sk_length
 call st_data
 mov rdx,rsi
 mov rcx,rdi
 call wmem
 call st_end
 jmp .Lif_next
2: mov rsi,r12
 call skipval
 test eax,eax
 jz 3f
 mov rdx,r12
 mov rcx,rsi
 sub rcx,r12
 call wval
 jmp 4f
3: WS "null"
4: WS "\nendobj\n"
 jmp .Lif_next
.Lif_done:
 call src_free
 mov qword ptr [rip+im_name],0
 LEAVE_
.Lif_bad:
 THROW E_STRUCT
.Lif_mem:
 inv CloseHandle,r12
.Lif_mem2:
 THROW E_MEMORY
.Lif_close:
 inv CloseHandle,r12
.Lif_read:
 THROW E_READ
