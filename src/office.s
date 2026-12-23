# ============================================================================
#  office.s - docx, pptx and xlsx from what export.s has read (their parts are XML)
# ============================================================================
.macro XMLH
 X "<?xml version='1.0' encoding='UTF-8' standalone='yes'?>\n"
.endm
.section .rdata,"dr"
of_ct: .asciz "<Types xmlns='http://schemas.openxmlformats.org/package/2006/content-types'><Default Extension='rels' ContentType='application/vnd.openxmlformats-package.relationships+xml'/><Default Extension='xml' ContentType='application/xml'/><Default Extension='png' ContentType='image/png'/><Default Extension='jpg' ContentType='image/jpeg'/>"
of_rels: .asciz "<Relationships xmlns='http://schemas.openxmlformats.org/package/2006/relationships'>"
of_rel: .asciz "<Relationship Id='rId%u' Type='http://schemas.openxmlformats.org/officeDocument/2006/relationships/%s' Target='%s'/>"
of_over: .asciz "<Override PartName='/%s' ContentType='application/vnd.openxmlformats-officedocument.%s+xml'/>"
of_sans: .asciz "맑은 고딕"
of_serif: .asciz "바탕"
of_times: .asciz "Times New Roman"
.text
PROC of_relw               # ecx = id, rdx = kind, r8 = target
 mov ebx,ecx
 mov rsi,rdx
 mov rdi,r8
 inv wsprintfA,+ex_fmt,+of_rel,rbx,rsi,rdi
 lea rcx,[rip+ex_fmt]
 call xs
 LEAVE_
PROC of_ovw                # rcx = part, rdx = kind
 mov rbx,rcx
 mov rsi,rdx
 inv wsprintfA,+ex_fmt,+of_over,rbx,rsi
 lea rcx,[rip+ex_fmt]
 call xs
 LEAVE_
.macro RELW id,kind,target
 STR r8,"\target"
 STR rdx,"\kind"
 mov ecx,\id
 call of_relw
.endm
.macro OVW part,kind
 STR rdx,"\kind"
 STR rcx,"\part"
 call of_ovw
.endm
PROC of_begin              # content types and a list of relations start
 XMLH
 inv xs,+of_ct
 LEAVE_
PROC of_relb
 XMLH
 inv xs,+of_rels
 LEAVE_
PROC of_rele
 X "</Relationships>"
 LEAVE_
# of_imgrel: ecx = id, edx = number of the picture, r8 = folder in front of it
PROC of_imgrel
 mov ebx,ecx
 mov esi,edx
 mov rdi,r8
 lea rax,[rip+ex_mext]
 movzx eax,byte ptr [rax+rsi]
 lea r12,[rip+ex_png]
 lea rcx,[rip+ex_jpg]
 test eax,eax
 cmovnz r12,rcx
 STR rdx,"%simage%u.%s"
 inv wsprintfA,+ex_ps2,rdx,rdi,rsi,r12
 STR rdx,"image"
 inv of_relw,rbx,rdx,+ex_ps2
 LEAVE_

# ---- docx -----------------------------------------------------------------------------------
dx_close:                  # the run of text ends
 cmp dword ptr [rip+ex_style],-1
 je 1f
 mov dword ptr [rip+ex_style],-1
 STR rcx,"</w:t></w:r>"
 jmp xs
1: ret
PROC dx_tab
 call dx_close
 X "<w:r><w:tab/></w:r>"
 LEAVE_
PROC dx_run                # rcx = XR, edx = 1: a blank first
 mov rbx,rcx
 mov esi,edx
 mov edi,[rbx+XR_FL]
 and edi,XF_B|XF_I|XF_SERIF
 mov eax,[rbx+XR_SZ]       # half points
 add eax,5
 xor edx,edx
 mov ecx,10
 div ecx
 mov ecx,2
 cmp eax,ecx
 cmovl eax,ecx
 mov r12d,eax
 cmp edi,[rip+ex_style]
 jne 1f
 mov eax,[rbx+XR_COL]
 cmp eax,[rip+ex_stcol]
 jne 1f
 cmp r12d,[rip+ex_stsz]
 je 5f
1: call dx_close
 X "<w:r><w:rPr>"
 test edi,XF_SERIF
 jz 2f
 X "<w:rFonts w:ascii='Times New Roman' w:hAnsi='Times New Roman' w:eastAsia='바탕' w:cs='Times New Roman'/>"
2: test edi,XF_B
 jz 3f
 X "<w:b/>"
3: test edi,XF_I
 jz 4f
 X "<w:i/>"
4: XF "<w:color w:val='%06X'/>","dword ptr [rbx+XR_COL]"
 cmp dword ptr [rip+pa_sc],100
 je 45f
 XF "<w:w w:val='%u'/>","dword ptr [rip+pa_sc]"
45: XF "<w:sz w:val='%u'/><w:szCs w:val='%u'/></w:rPr><w:t xml:space='preserve'>",r12,r12
 mov [rip+ex_style],edi
 mov eax,[rbx+XR_COL]
 mov [rip+ex_stcol],eax
 mov [rip+ex_stsz],r12d
5: test esi,esi
 jz 6f
 X " "
6: inv xt,[rbx+XR_TXT],"dword ptr [rbx+XR_LEN]"
 LEAVE_
.data
 .p2align 3
of_xp: .quad 0             # XP of the page being written
.text
PROC dx_para
 mov dword ptr [rip+dx_last],0
 X "<w:p><w:pPr>"
 cmp dword ptr [rip+ex_new],0
 je 1f
 cmp dword ptr [rip+ex_sec],0 # a section starts on a new page by itself
 jne 1f
 X "<w:pageBreakBefore/>"
1: cmp dword ptr [rip+pa_tn],0
 je 3f
 X "<w:tabs>"
 xor ebx,ebx
2: lea rax,[rip+pa_tab]
 mov esi,[rax+rbx*4]
 XF "<w:tab w:val='left' w:pos='%d'/>",rsi
 inc ebx
 cmp ebx,[rip+pa_tn]
 jb 2b
 X "</w:tabs>"
3: XF "<w:spacing w:before='%d' w:after='0' w:line='%d' w:lineRule='exact'/>","dword ptr [rip+pa_before]","dword ptr [rip+pa_line]"
 mov esi,[rip+pa_first]
 test esi,esi
 js 4f
 XF "<w:ind w:left='%d' w:right='%d' w:firstLine='%d'/>","dword ptr [rip+pa_l]","dword ptr [rip+pa_r]",rsi
 jmp 5f
4: neg esi
 cmp esi,[rip+pa_l]        # (not over the edge)
 cmovg esi,[rip+pa_l]
 XF "<w:ind w:left='%d' w:hanging='%d'/>","dword ptr [rip+pa_l]",rsi
5: cmp dword ptr [rip+pa_both],0
 je 6f
 X "<w:jc w:val='both'/>"
6: cmp dword ptr [rip+pa_al],1
 jl 62f
 je 61f
 X "<w:jc w:val='right'/>"
 jmp 62f
61: X "<w:jc w:val='center'/>"
62: X "</w:pPr>"
 cmp dword ptr [rip+ex_new],0
 je 8f
 mov dword ptr [rip+ex_sec],0
 mov rdi,[rip+of_xp]       # the pictures of the page, where they are on it
 mov ebx,[rdi+XP_IM0]
 mov r12d,[rdi+XP_IMN]
 shl rbx,5
 add rbx,[rip+eb_im]
7: dec r12d
 js 8f
 mov r13d,[rbx+8]
 sub r13d,[rbx]
 imul r13d,r13d,635
 mov r14d,[rbx+12]
 sub r14d,[rbx+4]
 imul r14d,r14d,635
 mov esi,[rbx]
 imul esi,esi,635
 mov edi,[rbx+4]
 imul edi,edi,635
 mov r15d,[rbx+16]
 lea eax,[r15+1]
 mov [rip+of_two],eax
 XF "<w:r><w:drawing><wp:anchor distT='0' distB='0' distL='0' distR='0' simplePos='0' relativeHeight='%u' behindDoc='1' locked='0' layoutInCell='1' allowOverlap='1'><wp:simplePos x='0' y='0'/>",r15
 XF "<wp:positionH relativeFrom='page'><wp:posOffset>%d</wp:posOffset></wp:positionH><wp:positionV relativeFrom='page'><wp:posOffset>%d</wp:posOffset></wp:positionV><wp:extent cx='%d' cy='%d'/>",rsi,rdi,r13,r14
 XF "<wp:effectExtent l='0' t='0' r='0' b='0'/><wp:wrapNone/><wp:docPr id='%u' name='Picture %u'/><wp:cNvGraphicFramePr/><a:graphic><a:graphicData uri='http://schemas.openxmlformats.org/drawingml/2006/picture'>",r15,r15
 XF "<pic:pic><pic:nvPicPr><pic:cNvPr id='%u' name='image%u'/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed='rId%u'/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>",r15,r15,"dword ptr [rip+of_two]"
 XF "<pic:spPr><a:xfrm><a:off x='0' y='0'/><a:ext cx='%d' cy='%d'/></a:xfrm><a:prstGeom prst='rect'><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:anchor></w:drawing></w:r>",r13,r14
 add rbx,32
 jmp 7b
8: mov eax,[rip+pa_a]
 cmp eax,[rip+pa_z]
 ja 9f
 mov dword ptr [rip+ex_style],-1
 inv ex_text,+dx_tab,+dx_run
 call dx_close
9: X "</w:p>"
 LEAVE_
.data
of_two: .long 0            # relation of the picture: its number + 1 (1 is the styles)
.text
PROC dx_sect               # rcx = XP: size and margins of the pages so far
 mov rbx,rcx
 X "<w:sectPr>"
 mov r12d,[rbx+XP_W]
 mov r13d,[rbx+XP_H]
 STR rsi,""
 cmp r12d,r13d
 jle 1f
 STR rsi," w:orient='landscape'"
1: XF "<w:pgSz w:w='%d' w:h='%d'%s/>",r12,r13,rsi
 XF "<w:pgMar w:top='%d' w:right='%d' w:bottom='%d' w:left='%d' w:header='0' w:footer='0' w:gutter='0'/></w:sectPr>","dword ptr [rip+ex_mt]","dword ptr [rip+ex_mr]","dword ptr [rip+ex_mb]","dword ptr [rip+ex_ml]"
 LEAVE_
# dx_table: ecx = table, edx = how far under the paragraph before it
PROC dx_table,32
 LOC _r,0
 LOC _c,4
 LOC _ed,8
 mov ebx,ecx
 shl rbx,6
 add rbx,[rip+eb_tb]
 mov ecx,edx               # two tables must not touch; and it carries the page's pictures
 mov eax,31000
 cmp ecx,eax
 cmovg ecx,eax
 call ex_empty
 call dx_para
 mov dword ptr [rip+ex_new],0
 mov eax,[rbx+TB_L]
 sub eax,[rip+ex_ml]
 add eax,TC_PAD
 mov esi,eax
 mov eax,[rbx+TB_R]
 sub eax,[rbx+TB_L]
 mov edi,eax
 XF "<w:tbl><w:tblPr><w:tblW w:w='%d' w:type='dxa'/><w:tblInd w:w='%d' w:type='dxa'/><w:tblLayout w:type='fixed'/><w:tblCellMar><w:top w:w='0' w:type='dxa'/><w:left w:w='%u' w:type='dxa'/><w:bottom w:w='0' w:type='dxa'/><w:right w:w='%u' w:type='dxa'/></w:tblCellMar></w:tblPr><w:tblGrid>",rdi,rsi,TC_PAD,TC_PAD
 mov eax,[rbx+TB_X]
 shl rax,2
 add rax,[rip+eb_tv]
 mov rsi,rax
 xor edi,edi
1: mov eax,[rsi+rdi*4+4]
 sub eax,[rsi+rdi*4]
 mov r12d,eax
 XF "<w:gridCol w:w='%d'/>",r12
 inc edi
 cmp edi,[rbx+TB_NX]
 jb 1b
 X "</w:tblGrid>"
 mov dword ptr [rbp+_r],0
2: mov eax,[rbx+TB_Y]
 add eax,[rbp+_r]
 shl rax,2
 add rax,[rip+eb_tv]
 mov ecx,[rax+4]
 sub ecx,[rax]
 mov r12d,ecx
 XF "<w:tr><w:trPr><w:cantSplit/><w:trHeight w:val='%d' w:hRule='atLeast'/></w:trPr>",r12
 mov dword ptr [rbp+_c],0
3: mov rcx,rbx
 mov edx,[rbp+_r]
 mov r8d,[rbp+_c]
 call tb_square
 mov rsi,rax
 mov eax,[rsi+TC_R]
 sub eax,[rsi+TC_L]
 mov r12d,eax
 XF "<w:tc><w:tcPr><w:tcW w:w='%d' w:type='dxa'/>",r12
 cmp dword ptr [rsi+TC_CS],1
 je 31f
 XF "<w:gridSpan w:val='%u'/>","dword ptr [rsi+TC_CS]"
31: cmp dword ptr [rsi+TC_RS],1
 je 33f
 mov eax,[rbp+_r]
 cmp eax,[rsi+TC_ROW]
 jne 32f
 X "<w:vMerge w:val='restart'/>"
 jmp 33f
32: X "<w:vMerge/>"
33: X "<w:tcBorders>"
 mov edi,1
34: lea r14,[rip+of_dxe]
 lea eax,[rdi-1]           # top, left, bottom, right: bits 2, 1, 8, 4
 lea r14,[r14+rax*8]
 lea rax,[rip+of_dxb]
 movzx eax,byte ptr [rax+rdi-1]
 test [rsi+TC_BD],eax
 jz 35f
 XF "<w:%s w:val='single' w:sz='4' w:space='0' w:color='%06X'/>",r14,"dword ptr [rbx+TB_COL]"
 jmp 36f
35: XF "<w:%s w:val='nil'/>",r14
36: inc edi
 cmp edi,4
 jbe 34b
 X "</w:tcBorders>"
 cmp dword ptr [rsi+TC_FILL],-1
 je 37f
 XF "<w:shd w:val='clear' w:color='auto' w:fill='%06X'/>","dword ptr [rsi+TC_FILL]"
37: lea r14,[rip+of_dxv]
 mov eax,[rsi+TC_VA]
 lea r14,[r14+rax*8]
 XF "<w:vAlign w:val='%s'/></w:tcPr>",r14
 mov eax,[rbp+_r]
 cmp eax,[rsi+TC_ROW]
 jne 38f
 mov rcx,rsi
 sub rcx,[rip+eb_tc]
 shr rcx,6
 lea rdx,[rip+dx_para]
 call ex_cell_flow
 jmp 39f
38: X "<w:p><w:pPr><w:spacing w:before='0' w:after='0' w:line='20' w:lineRule='exact'/></w:pPr></w:p>"
39: X "</w:tc>"
 mov eax,[rsi+TC_CS]
 add eax,[rbp+_c]
 mov [rbp+_c],eax
 cmp eax,[rbx+TB_NX]
 jb 3b
 X "</w:tr>"
 mov eax,[rbp+_r]
 inc eax
 mov [rbp+_r],eax
 cmp eax,[rbx+TB_NY]
 jb 2b
 X "</w:tbl>"
 mov dword ptr [rip+dx_last],1
 LEAVE_
.section .rdata,"dr"
of_dxe: .ascii "top\0\0\0\0\0left\0\0\0\0bottom\0\0right\0\0\0"
of_dxb: .byte 2,1,8,4
of_dxv: .ascii "top\0\0\0\0\0center\0\0bottom\0\0"
.data
dx_last: .long 0           # a table was the last thing written
.text
PROC dx_all
 call ex_dark
 lea rax,[rip+dx_table]
 mov [rip+ex_tbw],rax
 EB eb_doc
 call eb_reset
 XMLH
 X "<w:document xmlns:w='http://schemas.openxmlformats.org/wordprocessingml/2006/main' xmlns:r='http://schemas.openxmlformats.org/officeDocument/2006/relationships' xmlns:wp='http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing' "
 X "xmlns:a='http://schemas.openxmlformats.org/drawingml/2006/main' xmlns:pic='http://schemas.openxmlformats.org/drawingml/2006/picture'><w:body>"
 xor ebx,ebx
1: mov r12d,ebx
 shl r12,6
 add r12,[rip+eb_xp]
 mov [rip+of_xp],r12
 test ebx,ebx
 jz 2f
 mov eax,[r12+XP_W]        # another size of page: another section
 cmp eax,[r12-64+XP_W]
 jne 15f
 mov eax,[r12+XP_H]
 cmp eax,[r12-64+XP_H]
 je 3f
15: X "<w:p><w:pPr><w:spacing w:before='0' w:after='0' w:line='20' w:lineRule='exact'/>"
 lea rcx,[r12-64]
 call dx_sect
 X "</w:pPr></w:p>"
2: inv ex_margins,rbx
 mov dword ptr [rip+ex_sec],1
3: inv ex_flow,rbx,+dx_para
 inc ebx
 cmp ebx,[rip+npages]
 jb 1b
 cmp dword ptr [rip+dx_last],0 # the text must not end with a table
 je 4f
 X "<w:p><w:pPr><w:spacing w:before='0' w:after='0' w:line='20' w:lineRule='exact'/></w:pPr></w:p>"
4: mov rcx,[rip+of_xp]
 call dx_sect
 X "</w:body></w:document>"
 PART "word/document.xml"
 XMLH
 X "<w:styles xmlns:w='http://schemas.openxmlformats.org/wordprocessingml/2006/main'><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii='맑은 고딕' w:hAnsi='맑은 고딕' w:eastAsia='맑은 고딕' w:cs='Times New Roman'/><w:sz w:val='20'/><w:lang w:val='en-US' w:eastAsia='ko-KR'/></w:rPr></w:rPrDefault><w:pPrDefault/></w:docDefaults>"
 X "<w:style w:type='paragraph' w:default='1' w:styleId='a'><w:name w:val='Normal'/><w:pPr><w:widowControl w:val='0'/><w:autoSpaceDE w:val='0'/><w:autoSpaceDN w:val='0'/></w:pPr></w:style></w:styles>"
 PART "word/styles.xml"
 call of_relb
 RELW 1,"styles","styles.xml"
 xor ebx,ebx
5: cmp ebx,[rip+ex_med]
 jae 6f
 inc ebx
 STR r8,"media/"
 lea ecx,[rbx+1]
 mov edx,ebx
 call of_imgrel
 jmp 5b
6: call of_rele
 PART "word/_rels/document.xml.rels"
 call of_begin
 OVW "word/document.xml","wordprocessingml.document.main"
 OVW "word/styles.xml","wordprocessingml.styles"
 X "</Types>"
 PART "[Content_Types].xml"
 call of_relb
 RELW 1,"officeDocument","word/document.xml"
 call of_rele
 PART "_rels/.rels"
 LEAVE_

# ---- pptx -----------------------------------------------------------------------------------
pp_emu:                    # eax = twips -> eax = EMU on the slide
 cvtsi2sd xmm0,eax
 mulsd xmm0,[rip+ex_scale]
 cvtsd2si eax,xmm0
 ret
# pp_width: rcx = XR, edx = 1: with a blank in front -> eax = its width in the font it gets, twips
PROC pp_width,112
 LOC _sz,0
 LOC _lf,16
 mov rbx,rcx
 mov esi,edx
 mov eax,[rbx+XR_FL]       # one font for each of: sans, bold, serif, serif bold
 mov ecx,eax
 and ecx,XF_B
 and eax,XF_SERIF
 shr eax,1
 or eax,ecx
 mov r12d,eax
 cmp qword ptr [rip+ex_mdc],0
 jne 1f
 inv CreateCompatibleDC,0
 mov [rip+ex_mdc],rax
1: lea rdi,[rip+ex_font]
 mov rax,[rdi+r12*8]
 test rax,rax
 jnz 3f
 mov r13d,400
 test r12d,1
 jz 2f
 mov r13d,700
2: lea rcx,[rip+of_sans]
 lea rdx,[rip+of_serif]
 test r12d,2
 cmovnz rcx,rdx
 call u8w
 mov r14,rax
 xorps xmm0,xmm0           # LOGFONTW
 .irp o,0,16,32,48,64,80
 movups [rbp+_lf+\o],xmm0
 .endr
 mov dword ptr [rbp+_lf],-1000
 mov [rbp+_lf+16],r13d
 mov byte ptr [rbp+_lf+23],1
 lea rcx,[rbp+_lf+28]
 inv lstrcpynW,rcx,r14,32
 inv CreateFontIndirectW,_lf
 mov [rdi+r12*8],rax
3: inv SelectObject,[rip+ex_mdc],rax
 inv GetTextExtentPoint32W,[rip+ex_mdc],[rbx+XR_TXT],"dword ptr [rbx+XR_LEN]",_sz
 mov eax,[rbp+_sz]
 test esi,esi
 jz 4f
 add eax,330
4: imul eax,[rbx+XR_SZ]
 cdq
 mov ecx,1000
 idiv ecx
 LEAVE_
# pp_box: ecx = first, edx = behind the last run in ex_ord: a text box
PROC pp_box,48
 LOC _bx,0
 LOC _sz,16
 LOC _f1,24
 LOC _f2,32
 mov r12d,ecx
 mov r13d,edx
 lea rdi,[rip+ex_ord]
 mov rsi,[rdi+r12*8]
 movups xmm0,[rsi]
 movups [rbp+_bx],xmm0
 mov ebx,r12d
1: mov rax,[rdi+rbx*8]     # around all of them
 movdqu xmm0,[rax]
 movdqu xmm1,[rbp+_bx]
 movdqa xmm2,xmm0
 pminsd xmm0,xmm1
 pmaxsd xmm2,xmm1
 movq [rbp+_bx],xmm0
 psrldq xmm2,8
 movq [rbp+_bx+8],xmm2
 inc ebx
 cmp ebx,r13d
 jb 1b
 test dword ptr [rsi+XR_FL],XF_UP|XF_DOWN
 jnz 2f
 mov eax,[rsi+XR_SZ]       # its letters stand a little higher in the line
 cdq
 mov ecx,10
 idiv ecx
 sub [rbp+_bx+4],eax
 sub [rbp+_bx+12],eax
2: inc dword ptr [rip+ex_id]
 XF "<p:sp><p:nvSpPr><p:cNvPr id='%u' name='Text %u'/><p:cNvSpPr txBox='1'/><p:nvPr/></p:nvSpPr>","dword ptr [rip+ex_id]","dword ptr [rip+ex_id]"
 .irp o,0,4,8,12
 mov eax,[rbp+_bx+\o]
 .if \o>4
 sub eax,[rbp+_bx+\o-8]
 .endif
 call pp_emu
 .if \o==0
 add eax,[rip+ex_ox]
 mov r14d,eax
 .elseif \o==4
 add eax,[rip+ex_oy]
 mov r15d,eax
 .elseif \o==8
 mov ebx,eax
 .else
 mov [rbp+_sz],eax
 .endif
 .endr
 XF "<p:spPr><a:xfrm><a:off x='%d' y='%d'/><a:ext cx='%d' cy='%d'/></a:xfrm><a:prstGeom prst='rect'><a:avLst/></a:prstGeom><a:noFill/></p:spPr>",r14,r15,rbx,"dword ptr [rbp+_sz]"
 STR r14,""
 mov eax,[rsi+XR_FL]
 test eax,XF_UP
 jz 3f
 STR r14," vert='vert270'"
3: test eax,XF_DOWN
 jz 4f
 STR r14," vert='vert'"
4: XF "<p:txBody><a:bodyPr%s wrap='none' lIns='0' tIns='0' rIns='0' bIns='0' anchor='ctr'><a:noAutofit/></a:bodyPr><a:lstStyle/><a:p><a:pPr algn='l'/>",r14
 mov ebx,r12d
5: mov rsi,[rdi+rbx*8]
 mov r15d,[rsi+XR_FL]
 test r15d,XF_SKIP
 jnz 8f
 xor r14d,r14d
 cmp ebx,r12d
 je 51f
 mov r14d,r15d
 shr r14d,3
 and r14d,1
51: mov eax,[rsi+XR_SZ]     # hundredths of a point
 call pp_emu
 cdq
 mov ecx,127
 idiv ecx
 mov ecx,100
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,400000
 cmp eax,ecx
 cmovg eax,ecx
 mov [rbp+_sz],eax
 mov dword ptr [rbp+_sz+4],0 # letters set wider or closer, so that it is as wide as on the page
 test r15d,XF_UP|XF_DOWN
 jnz 53f
 inv pp_width,rsi,r14
 mov ecx,[rsi+XR_R]
 mov edx,[rsi+XR_L]
 test r14d,r14d
 jz 52f
 mov r8,[rdi+rbx*8-8]
 mov edx,[r8+XR_R]
52: sub ecx,edx
 sub ecx,eax
 mov eax,ecx
 call pp_emu
 cdq
 mov ecx,[rsi+XR_LEN]
 add ecx,r14d
 imul ecx,ecx,127
 idiv ecx
 mov ecx,[rbp+_sz]
 sar ecx,2
 cmp eax,ecx
 cmovg eax,ecx
 neg ecx
 cmp eax,ecx
 cmovl eax,ecx
 mov [rbp+_sz+4],eax
53: XF "<a:r><a:rPr lang='ko-KR' sz='%u'","dword ptr [rbp+_sz]"
 test r15d,XF_B
 jz 54f
 X " b='1'"
54: test r15d,XF_I
 jz 55f
 X " i='1'"
55: XF " spc='%d'><a:solidFill><a:srgbClr val='%06X'/></a:solidFill>","dword ptr [rbp+_sz+4]","dword ptr [rsi+XR_COL]"
 lea rdx,[rip+of_sans]
 mov r8,rdx
 test r15d,XF_SERIF
 jz 56f
 lea rdx,[rip+of_times]
 lea r8,[rip+of_serif]
56: mov [rbp+_f1],rdx
 mov [rbp+_f2],r8
 XF "<a:latin typeface='%s'/><a:ea typeface='%s'/></a:rPr><a:t>",[rbp+_f1],[rbp+_f2]
 test r14d,r14d
 jz 57f
 X " "
57: inv xt,[rsi+XR_TXT],"dword ptr [rsi+XR_LEN]"
 X "</a:t></a:r>"
8: inc ebx
 cmp ebx,r13d
 jb 5b
 X "</a:p></p:txBody></p:sp>"
 LEAVE_
# pp_run: a run in a cell: rcx = XR, edx = 1: a blank first
PROC pp_run,32
 LOC _f1,0
 LOC _f2,8
 mov rbx,rcx
 mov r12d,edx
 mov eax,[rbx+XR_SZ]
 call pp_emu
 imul eax,[rip+pa_sc]
 cdq
 mov ecx,12700
 idiv ecx
 mov ecx,100
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,400000
 cmp eax,ecx
 cmovg eax,ecx
 mov esi,eax
 XF "<a:r><a:rPr lang='ko-KR' sz='%u'",rsi
 mov edi,[rbx+XR_FL]
 test edi,XF_B
 jz 1f
 X " b='1'"
1: test edi,XF_I
 jz 2f
 X " i='1'"
2: lea rdx,[rip+of_sans]
 mov r8,rdx
 test edi,XF_SERIF
 jz 3f
 lea rdx,[rip+of_times]
 lea r8,[rip+of_serif]
3: mov [rbp+_f1],rdx
 mov [rbp+_f2],r8
 XF "><a:solidFill><a:srgbClr val='%06X'/></a:solidFill><a:latin typeface='%s'/><a:ea typeface='%s'/></a:rPr><a:t>","dword ptr [rbx+XR_COL]",[rbp+_f1],[rbp+_f2]
 test r12d,r12d
 jz 4f
 X " "
4: inv xt,[rbx+XR_TXT],"dword ptr [rbx+XR_LEN]"
 X "</a:t></a:r>"
 LEAVE_
PROC pp_tab
 X "<a:r><a:rPr lang='ko-KR'/><a:t>&#9;</a:t></a:r>"
 LEAVE_
PROC pp_para               # a paragraph of a cell
 mov eax,[rip+pa_l]
 call pp_emu
 mov ebx,eax
 mov eax,[rip+pa_first]
 call pp_emu
 mov esi,eax
 lea rdi,[rip+of_ppa]
 mov eax,[rip+pa_al]
 lea rdi,[rdi+rax*4]
 lea ecx,[rbx+rsi]         # (not over the edge)
 test ecx,ecx
 jns 1f
 mov esi,ebx
 neg esi
1: XF "<a:p><a:pPr marL='%d' indent='%d' algn='%s'>",rbx,rsi,rdi
 mov eax,[rip+pa_line]
 call .Lpp_pts
 mov ebx,eax
 mov eax,[rip+pa_before]
 call .Lpp_pts
 mov esi,eax
 XF "<a:lnSpc><a:spcPts val='%u'/></a:lnSpc><a:spcBef><a:spcPts val='%u'/></a:spcBef></a:pPr>",rbx,rsi
 mov eax,[rip+pa_a]
 cmp eax,[rip+pa_z]
 ja 2f
 inv ex_text,+pp_tab,+pp_run
 jmp 3f
2: mov ecx,ebx              # an empty one is as high as its letters would be
 mov eax,100
 cmp ecx,eax
 cmovl ecx,eax
 mov ebx,ecx
 XF "<a:endParaRPr lang='ko-KR' sz='%u'/>",rbx
3: X "</a:p>"
 LEAVE_
.Lpp_pts:                  # eax = twips -> hundredths of a point on the slide
 call pp_emu
 cdq
 mov ecx,127
 idiv ecx
 mov ecx,158400
 cmp eax,ecx
 cmovg eax,ecx
 ret
.section .rdata,"dr"
of_ppa: .ascii "l\0\0\0ctr\0r\0\0\0"
of_ppv: .ascii "t\0\0\0ctr\0b\0\0\0"
of_ppl: .ascii "lnL\0lnR\0lnT\0lnB\0"
of_ppb: .byte 1,4,2,8
.text
PROC pp_table,32           # ecx = table
 LOC _r,0
 LOC _c,4
 mov ebx,ecx
 shl rbx,6
 add rbx,[rip+eb_tb]
 inc dword ptr [rip+ex_id]
 XF "<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id='%u' name='Table %u'/><p:cNvGraphicFramePr><a:graphicFrameLocks noGrp='1'/></p:cNvGraphicFramePr><p:nvPr/></p:nvGraphicFramePr>","dword ptr [rip+ex_id]","dword ptr [rip+ex_id]"
 mov eax,[rbx+TB_L]
 call pp_emu
 add eax,[rip+ex_ox]
 mov esi,eax
 mov eax,[rbx+TB_T]
 call pp_emu
 add eax,[rip+ex_oy]
 mov edi,eax
 mov eax,[rbx+TB_R]
 sub eax,[rbx+TB_L]
 call pp_emu
 mov r12d,eax
 mov eax,[rbx+TB_B]
 sub eax,[rbx+TB_T]
 call pp_emu
 mov r13d,eax
 XF "<p:xfrm><a:off x='%d' y='%d'/><a:ext cx='%d' cy='%d'/></p:xfrm><a:graphic><a:graphicData uri='http://schemas.openxmlformats.org/drawingml/2006/table'><a:tbl><a:tblPr/><a:tblGrid>",rsi,rdi,r12,r13
 mov eax,[rbx+TB_X]
 shl rax,2
 add rax,[rip+eb_tv]
 mov rsi,rax
 xor edi,edi
1: mov eax,[rsi+rdi*4+4]
 sub eax,[rsi+rdi*4]
 call pp_emu
 mov r12d,eax
 XF "<a:gridCol w='%d'/>",r12
 inc edi
 cmp edi,[rbx+TB_NX]
 jb 1b
 X "</a:tblGrid>"
 mov dword ptr [rbp+_r],0
2: mov ecx,[rbx+TB_Y]
 add ecx,[rbp+_r]
 shl rcx,2
 add rcx,[rip+eb_tv]
 mov eax,[rcx+4]
 sub eax,[rcx]
 call pp_emu
 mov r12d,eax
 XF "<a:tr h='%d'>",r12
 mov dword ptr [rbp+_c],0
3: mov rcx,rbx
 mov edx,[rbp+_r]
 mov r8d,[rbp+_c]
 call tb_square
 mov rsi,rax
 X "<a:tc"
 cmp dword ptr [rsi+TC_CS],1
 je 32f
 mov eax,[rbp+_c]
 cmp eax,[rsi+TC_COL]
 jne 31f
 XF " gridSpan='%u'","dword ptr [rsi+TC_CS]"
 jmp 32f
31: X " hMerge='1'"
32: cmp dword ptr [rsi+TC_RS],1
 je 34f
 mov eax,[rbp+_r]
 cmp eax,[rsi+TC_ROW]
 jne 33f
 XF " rowSpan='%u'","dword ptr [rsi+TC_RS]"
 jmp 34f
33: X " vMerge='1'"
34: X "><a:txBody><a:bodyPr/><a:lstStyle/>"
 mov eax,[rbp+_r]
 cmp eax,[rsi+TC_ROW]
 jne 35f
 mov eax,[rbp+_c]
 cmp eax,[rsi+TC_COL]
 jne 35f
 mov rcx,rsi
 sub rcx,[rip+eb_tc]
 shr rcx,6
 lea rdx,[rip+pp_para]
 call ex_cell_flow
 jmp 36f
35: X "<a:p><a:endParaRPr lang='ko-KR' sz='100'/></a:p>"
36: mov eax,TC_PAD
 call pp_emu
 mov r12d,eax
 lea r13,[rip+of_ppv]
 mov eax,[rsi+TC_VA]
 lea r13,[r13+rax*4]
 XF "</a:txBody><a:tcPr marL='%d' marR='%d' marT='0' marB='0' anchor='%s'>",r12,r12,r13
 xor edi,edi
4: lea r13,[rip+of_ppl]
 lea r13,[r13+rdi*4]
 lea rax,[rip+of_ppb]
 movzx eax,byte ptr [rax+rdi]
 test [rsi+TC_BD],eax
 jz 41f
 XF "<a:%s w='6350'><a:solidFill><a:srgbClr val='%06X'/></a:solidFill></a:%s>",r13,"dword ptr [rbx+TB_COL]",r13
 jmp 42f
41: XF "<a:%s w='0'><a:noFill/></a:%s>",r13,r13
42: inc edi
 cmp edi,4
 jb 4b
 cmp dword ptr [rsi+TC_FILL],-1
 je 43f
 XF "<a:solidFill><a:srgbClr val='%06X'/></a:solidFill></a:tcPr></a:tc>","dword ptr [rsi+TC_FILL]"
 jmp 44f
43: X "<a:noFill/></a:tcPr></a:tc>"
44: mov eax,[rbp+_c]
 inc eax
 mov [rbp+_c],eax
 cmp eax,[rbx+TB_NX]
 jb 3b
 X "</a:tr>"
 mov eax,[rbp+_r]
 inc eax
 mov [rbp+_r],eax
 cmp eax,[rbx+TB_NY]
 jb 2b
 X "</a:tbl></a:graphicData></a:graphic></p:graphicFrame>"
 LEAVE_
PROC pp_slide              # ecx = page
 mov r15d,ecx
 mov r12d,ecx
 shl r12,6
 add r12,[rip+eb_xp]
 cvtsi2sd xmm0,dword ptr [rip+ex_sw] # as large as it can be, in the middle
 cvtsi2sd xmm1,dword ptr [r12+XP_W]
 divsd xmm0,xmm1
 cvtsi2sd xmm2,dword ptr [rip+ex_sh]
 cvtsi2sd xmm3,dword ptr [r12+XP_H]
 divsd xmm2,xmm3
 minsd xmm0,xmm2
 movsd [rip+ex_scale],xmm0
 mov eax,[r12+XP_W]
 call pp_emu
 mov ecx,[rip+ex_sw]
 sub ecx,eax
 sar ecx,1
 mov [rip+ex_ox],ecx
 mov eax,[r12+XP_H]
 call pp_emu
 mov ecx,[rip+ex_sh]
 sub ecx,eax
 sar ecx,1
 mov [rip+ex_oy],ecx
 mov dword ptr [rip+ex_id],1
 XMLH
 X "<p:sld xmlns:a='http://schemas.openxmlformats.org/drawingml/2006/main' xmlns:r='http://schemas.openxmlformats.org/officeDocument/2006/relationships' xmlns:p='http://schemas.openxmlformats.org/presentationml/2006/main'><p:cSld><p:spTree>"
 X "<p:nvGrpSpPr><p:cNvPr id='1' name=''/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x='0' y='0'/><a:ext cx='0' cy='0'/><a:chOff x='0' y='0'/><a:chExt cx='0' cy='0'/></a:xfrm></p:grpSpPr>"
 mov ebx,[r12+XP_IM0]
 shl rbx,5
 add rbx,[rip+eb_im]
 xor r13d,r13d
1: cmp r13d,[r12+XP_IMN]
 jae 2f
 inc r13d
 inc dword ptr [rip+ex_id]
 lea eax,[r13+1]
 XF "<p:pic><p:nvPicPr><p:cNvPr id='%u' name='Picture %u'/><p:cNvPicPr/><p:nvPr/></p:nvPicPr><p:blipFill><a:blip r:embed='rId%u'/><a:stretch><a:fillRect/></a:stretch></p:blipFill>","dword ptr [rip+ex_id]","dword ptr [rip+ex_id]",eax
 mov eax,[rbx]
 call pp_emu
 add eax,[rip+ex_ox]
 mov esi,eax
 mov eax,[rbx+4]
 call pp_emu
 add eax,[rip+ex_oy]
 mov edi,eax
 mov eax,[rbx+8]
 sub eax,[rbx]
 call pp_emu
 mov r14d,eax
 mov eax,[rbx+12]
 sub eax,[rbx+4]
 call pp_emu
 XF "<p:spPr><a:xfrm><a:off x='%d' y='%d'/><a:ext cx='%d' cy='%d'/></a:xfrm><a:prstGeom prst='rect'><a:avLst/></a:prstGeom></p:spPr></p:pic>",rsi,rdi,r14,eax
 add rbx,32
 jmp 1b
2: inv ex_layout,r12,0
 xor ebx,ebx
3: cmp ebx,[rip+ex_rn]     # a box for every piece of a line
 jae 6f
 mov eax,ebx
 shl eax,5
 lea rsi,[rip+ex_rows]
 add rsi,rax
 inc ebx
 mov edi,[rsi+RW_I0]
 test dword ptr [rsi+RW_FL],XF_TAB
 jz 4f
 mov [rip+fl_xp],r12
 lea rax,[rip+ex_ord]
 mov rax,[rax+rdi*8]
 inv pp_table,"dword ptr [rax+XR_COL]"
 jmp 3b
4: mov r13d,edi
5: inc edi
 cmp edi,[rsi+RW_I1]
 jae 51f
 lea rax,[rip+ex_ord]
 mov rax,[rax+rdi*8]
 test dword ptr [rax+XR_FL],XF_GAP
 jz 5b
51: inv pp_box,r13,rdi
 cmp edi,[rsi+RW_I1]
 jb 4b
 jmp 3b
6: X "</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>"
 inc r15d
 STR rdx,"ppt/slides/slide%u.xml"
 inv wsprintfA,+ex_ps2,rdx,r15
 inv zp_part,+ex_ps2
 call of_relb
 RELW 1,"slideLayout","../slideLayouts/slideLayout1.xml"
 mov ebx,[r12+XP_IM0]
 shl rbx,5
 add rbx,[rip+eb_im]
 xor r13d,r13d
7: cmp r13d,[r12+XP_IMN]
 jae 8f
 inc r13d
 STR r8,"../media/"
 lea ecx,[r13+1]
 mov edx,[rbx+16]
 call of_imgrel
 add rbx,32
 jmp 7b
8: call of_rele
 STR rdx,"ppt/slides/_rels/slide%u.xml.rels"
 inv wsprintfA,+ex_ps2,rdx,r15
 inv zp_part,+ex_ps2
 LEAVE_
.section .rdata,"dr"
of_ns: .asciz " xmlns:a='http://schemas.openxmlformats.org/drawingml/2006/main' xmlns:r='http://schemas.openxmlformats.org/officeDocument/2006/relationships' xmlns:p='http://schemas.openxmlformats.org/presentationml/2006/main'"
of_tree: .asciz "<p:spTree><p:nvGrpSpPr><p:cNvPr id='1' name=''/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>"
.text
PROC pp_theme
 XMLH
 X "<a:theme xmlns:a='http://schemas.openxmlformats.org/drawingml/2006/main' name='Office'><a:themeElements><a:clrScheme name='Office'><a:dk1><a:srgbClr val='000000'/></a:dk1><a:lt1><a:srgbClr val='FFFFFF'/></a:lt1><a:dk2><a:srgbClr val='44546A'/></a:dk2><a:lt2><a:srgbClr val='E7E6E6'/></a:lt2>"
 X "<a:accent1><a:srgbClr val='4472C4'/></a:accent1><a:accent2><a:srgbClr val='ED7D31'/></a:accent2><a:accent3><a:srgbClr val='A5A5A5'/></a:accent3><a:accent4><a:srgbClr val='FFC000'/></a:accent4><a:accent5><a:srgbClr val='5B9BD5'/></a:accent5><a:accent6><a:srgbClr val='70AD47'/></a:accent6>"
 X "<a:hlink><a:srgbClr val='0563C1'/></a:hlink><a:folHlink><a:srgbClr val='954F72'/></a:folHlink></a:clrScheme><a:fontScheme name='Office'><a:majorFont><a:latin typeface='맑은 고딕'/><a:ea typeface='맑은 고딕'/><a:cs typeface=''/></a:majorFont><a:minorFont><a:latin typeface='맑은 고딕'/><a:ea typeface='맑은 고딕'/><a:cs typeface=''/></a:minorFont></a:fontScheme>"
 X "<a:fmtScheme name='Office'><a:fillStyleLst><a:solidFill><a:schemeClr val='phClr'/></a:solidFill><a:solidFill><a:schemeClr val='phClr'/></a:solidFill><a:solidFill><a:schemeClr val='phClr'/></a:solidFill></a:fillStyleLst><a:lnStyleLst>"
 X "<a:ln w='6350'><a:solidFill><a:schemeClr val='phClr'/></a:solidFill></a:ln><a:ln w='12700'><a:solidFill><a:schemeClr val='phClr'/></a:solidFill></a:ln><a:ln w='19050'><a:solidFill><a:schemeClr val='phClr'/></a:solidFill></a:ln></a:lnStyleLst>"
 X "<a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst>"
 X "<a:bgFillStyleLst><a:solidFill><a:schemeClr val='phClr'/></a:solidFill><a:solidFill><a:schemeClr val='phClr'/></a:solidFill><a:solidFill><a:schemeClr val='phClr'/></a:solidFill></a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>"
 PART "ppt/theme/theme1.xml"
 LEAVE_
PROC pp_all
 EB eb_doc
 call eb_reset
 mov r12,[rip+eb_xp]       # the slides are as large as the first page (1 to 56 inches)
 .irp o,0,4
 mov eax,[r12+\o]
 mov ecx,1440
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,80640
 cmp eax,ecx
 cmovg eax,ecx
 imul eax,eax,635
 .if \o==0
 mov [rip+ex_sw],eax
 .else
 mov [rip+ex_sh],eax
 .endif
 .endr
 xor ebx,ebx
1: inv pp_slide,rbx
 inc ebx
 cmp ebx,[rip+npages]
 jb 1b
 call pp_theme
 XMLH
 X "<p:sldLayout"
 inv xs,+of_ns
 X " type='blank'><p:cSld name='Blank'>"
 inv xs,+of_tree
 X "<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>"
 PART "ppt/slideLayouts/slideLayout1.xml"
 call of_relb
 RELW 1,"slideMaster","../slideMasters/slideMaster1.xml"
 call of_rele
 PART "ppt/slideLayouts/_rels/slideLayout1.xml.rels"
 XMLH
 X "<p:sldMaster"
 inv xs,+of_ns
 X "><p:cSld><p:bg><p:bgPr><a:solidFill><a:srgbClr val='FFFFFF'/></a:solidFill><a:effectLst/></p:bgPr></p:bg>"
 inv xs,+of_tree
 X "<p:clrMap bg1='lt1' tx1='dk1' bg2='lt2' tx2='dk2' accent1='accent1' accent2='accent2' accent3='accent3' accent4='accent4' accent5='accent5' accent6='accent6' hlink='hlink' folHlink='folHlink'/><p:sldLayoutIdLst><p:sldLayoutId id='2147483649' r:id='rId1'/></p:sldLayoutIdLst></p:sldMaster>"
 PART "ppt/slideMasters/slideMaster1.xml"
 call of_relb
 RELW 1,"slideLayout","../slideLayouts/slideLayout1.xml"
 RELW 2,"theme","../theme/theme1.xml"
 call of_rele
 PART "ppt/slideMasters/_rels/slideMaster1.xml.rels"
 XMLH
 X "<p:presentation"
 inv xs,+of_ns
 X "><p:sldMasterIdLst><p:sldMasterId id='2147483648' r:id='rId1'/></p:sldMasterIdLst><p:sldIdLst>"
 xor ebx,ebx
2: lea esi,[rbx+256]
 lea edi,[rbx+2]
 XF "<p:sldId id='%u' r:id='rId%u'/>",rsi,rdi
 inc ebx
 cmp ebx,[rip+npages]
 jb 2b
 XF "</p:sldIdLst><p:sldSz cx='%u' cy='%u'/><p:notesSz cx='6858000' cy='9144000'/></p:presentation>","dword ptr [rip+ex_sw]","dword ptr [rip+ex_sh]"
 PART "ppt/presentation.xml"
 call of_relb
 RELW 1,"slideMaster","slideMasters/slideMaster1.xml"
 xor ebx,ebx
3: inc ebx
 STR rdx,"slides/slide%u.xml"
 inv wsprintfA,+ex_ps2,rdx,rbx
 lea ecx,[rbx+1]
 STR rdx,"slide"
 lea r8,[rip+ex_ps2]
 call of_relw
 cmp ebx,[rip+npages]
 jb 3b
 call of_rele
 PART "ppt/_rels/presentation.xml.rels"
 call of_begin
 OVW "ppt/presentation.xml","presentationml.presentation.main"
 OVW "ppt/slideMasters/slideMaster1.xml","presentationml.slideMaster"
 OVW "ppt/slideLayouts/slideLayout1.xml","presentationml.slideLayout"
 OVW "ppt/theme/theme1.xml","theme"
 xor ebx,ebx
4: inc ebx
 STR rdx,"ppt/slides/slide%u.xml"
 inv wsprintfA,+ex_ps2,rdx,rbx
 STR rdx,"presentationml.slide"
 lea rcx,[rip+ex_ps2]
 call of_ovw
 cmp ebx,[rip+npages]
 jb 4b
 X "</Types>"
 PART "[Content_Types].xml"
 call of_relb
 RELW 1,"officeDocument","ppt/presentation.xml"
 call of_rele
 PART "_rels/.rels"
 LEAVE_

# ---- xlsx -----------------------------------------------------------------------------------
# xl_seg: a piece of a line in eb_a: {left, right, row, first, behind last, column}
# xl_cols: the pieces -> columns: narrow pieces make them first, a piece that lies over several
#  (a title) makes none
PROC xl_cols
 lea r15,[rip+xl_wid]
1: mov r14d,[r15]
 mov rsi,[rip+eb_a]
2: cmp rsi,[rip+eb_a+8]
 jae 8f
 cmp dword ptr [rsi+20],0
 jge 7f
 mov eax,[rsi+4]
 sub eax,[rsi]
 cmp eax,r14d
 jg 7f
 cmp dword ptr [rsi+24],0  # alone in its line: last
 je 3f
 cmp dword ptr [r15+4],0
 jne 7f
3: lea rdi,[rip+ex_cl]
 lea rbx,[rip+ex_cr]
 xor ecx,ecx
 xor edx,edx               # columns under it
 mov r8d,-1
4: cmp ecx,[rip+ex_cn]
 jae 5f
 mov eax,[rdi+rcx*4]
 add eax,30
 cmp eax,[rsi+4]
 jge 41f
 mov eax,[rbx+rcx*4]
 sub eax,30
 cmp eax,[rsi]
 jle 41f
 inc edx
 cmp r8d,0
 jl 40f
 mov eax,[rdi+rcx*4]       # the leftmost of them
 cmp eax,[rdi+r8*4]
 jge 41f
40: mov r8d,ecx
41: inc ecx
 jmp 4b
5: test edx,edx
 jnz 6f
 mov ecx,[rip+ex_cn]
 cmp ecx,255
 jae 51f
 mov eax,[rsi]
 mov [rdi+rcx*4],eax
 mov eax,[rsi+4]
 mov [rbx+rcx*4],eax
 mov [rsi+20],ecx
 inc dword ptr [rip+ex_cn]
 jmp 7f
51: mov dword ptr [rsi+20],254
 jmp 7f
6: mov [rsi+20],r8d
 cmp edx,1
 jne 7f
 cmp r8d,[rip+xl_seed]    # (columns of a table stay as they are)
 jb 7f
 mov eax,[rsi]
 cmp eax,[rdi+r8*4]
 jge 61f
 mov [rdi+r8*4],eax
61: mov eax,[rsi+4]
 cmp eax,[rbx+r8*4]
 jle 7f
 mov [rbx+r8*4],eax
7: add rsi,32
 jmp 2b
8: add r15,8
 cmp dword ptr [r15],0
 jne 1b
 xor ecx,ecx               # their order from the left
 lea rdi,[rip+ex_cl]
 lea r9,[rip+ex_ck]
81: cmp ecx,[rip+ex_cn]
 jae 9f
 xor edx,edx
 xor eax,eax
82: cmp edx,[rip+ex_cn]
 jae 85f
 mov r8d,[rdi+rdx*4]
 cmp r8d,[rdi+rcx*4]
 jl 83f
 jne 84f
 cmp edx,ecx
 jae 84f
83: inc eax
84: inc edx
 jmp 82b
85: mov [r9+rcx*4],eax
 inc ecx
 jmp 81b
9: LEAVE_
.section .rdata,"dr"
 .p2align 2
xl_wid: .long 1200,1, 2800,1, 5600,1, 0x7FFFFFFF,1, 0x7FFFFFFF,0, 0
.text
xl_put:                    # ax = character -> the cell's text
 mov ecx,[rip+xl_n]
 cmp ecx,4090
 jae 1f
 lea rdx,[rip+ex_cell]
 mov [rdx+rcx*2],ax
 inc dword ptr [rip+xl_n]
1: ret
.data
xl_n: .long 0
xl_row: .long 0
.text
# xl_num: is the cell a number? -> eax = 0 no, 1 plain, 2 with commas, 3 with commas and a point;
#  ex_num = its digits
PROC xl_num
 lea rsi,[rip+ex_cell]
 lea rdi,[rip+ex_num]
 mov r8d,[rip+xl_n]
 xor ebx,ebx               # commas, point
 xor r9d,r9d               # digits
 xor r10d,r10d             # since the last comma
1: test r8d,r8d            # blanks around it
 jz 8f
 cmp word ptr [rsi+r8*2-2],32
 jne 2f
 dec r8d
 jmp 1b
2: cmp word ptr [rsi],32
 jne 3f
 add rsi,2
 dec r8d
 jmp 2b
3: cmp word ptr [rsi],'-'
 jne 4f
 mov byte ptr [rdi],'-'
 inc rdi
 add rsi,2
 dec r8d
4: cmp r8d,2               # "007" is not one
 jl 5f
 cmp word ptr [rsi],'0'
 jne 5f
 cmp word ptr [rsi+2],'.'
 jne 8f
5: test r8d,r8d
 jz 7f
 movzx eax,word ptr [rsi]
 add rsi,2
 dec r8d
 cmp eax,','
 je 6f
 cmp eax,'.'
 je 61f
 sub eax,'0'
 cmp eax,9
 ja 8f
 add eax,'0'
 mov [rdi],al
 inc rdi
 inc r9d
 inc r10d
 cmp r9d,15
 ja 8f
 jmp 5b
6: test ebx,2              # a comma: three digits between two of them
 jnz 8f
 test r9d,r9d
 jz 8f
 cmp r10d,3
 ja 8f
 test ebx,1
 jz 60f
 cmp r10d,3
 jne 8f
60: or ebx,1
 xor r10d,r10d
 jmp 5b
61: test ebx,2
 jnz 8f
 test r9d,r9d
 jz 8f
 test ebx,1
 jz 62f
 cmp r10d,3
 jne 8f
62: or ebx,2
 mov byte ptr [rdi],'.'
 inc rdi
 xor r10d,r10d
 jmp 5b
7: test r9d,r9d
 jz 8f
 test ebx,2
 jnz 71f
 test ebx,1
 jz 72f
 cmp r10d,3
 jne 8f
 jmp 72f
71: test r10d,r10d         # "12." is not one
 jz 8f
72: mov byte ptr [rdi],0
 mov eax,1
 test ebx,1
 jz 9f
 mov eax,2
 test ebx,2
 jz 9f
 mov eax,3
9: LEAVE_
8: xor eax,eax
 LEAVE_
.data
xl_seed: .long 0           # columns the tables of the page make
xl_al: .long 0             # of the cell being read: how it stands, bold, colour
xl_bold: .long 0
xl_col: .long 0
xl_mgn: .long 0
.bss
 .p2align 2
xl_e: .skip 260*4
.text
# xl_seeds: rcx = XP: the columns of its widest table are the first columns of the sheet; the other
#  tables use them from the first one on, so that nothing has to be put together for them
PROC xl_seeds
 mov r12,rcx
 mov ebx,[r12+XP_TB0]
 shl rbx,6
 add rbx,[rip+eb_tb]
 mov r14d,[r12+XP_TBN]
 lea rdi,[rip+xl_e]
 xor eax,eax
 mov ecx,130
 rep stosq
 mov [rip+xl_seed],eax
1: dec r14d
 js 9f
 mov esi,[rbx+TB_X]
 shl rsi,2
 add rsi,[rip+eb_tv]
 mov r15d,[rbx+TB_NX]
 xor r13d,r13d
 cmp r15d,[rip+xl_seed]
 jbe 2f
 mov [rip+xl_seed],r15d
 mov r13d,1
2: lea rdi,[rip+xl_e]
 lea r8,[rip+ex_cl]
 lea r9,[rip+ex_cr]
 xor ecx,ecx
3: mov eax,[rsi+rcx*4]
 mov edx,[rsi+rcx*4+4]
 test r13d,r13d
 jz 4f
 mov [r8+rcx*4],eax
 mov [r9+rcx*4],edx
4: sub edx,eax              # as wide as the widest of them
 cmp edx,[rdi+rcx*4]
 jle 5f
 mov [rdi+rcx*4],edx
5: inc ecx
 cmp ecx,r15d
 jb 3b
 add rbx,64
 jmp 1b
9: mov eax,[rip+xl_seed]
 mov [rip+ex_cn],eax
 LEAVE_
xl_name:                   # eax = column, rdx = where to: "AB"
 push rdi
 mov rdi,rdx
 xor edx,edx
 mov ecx,26
 div ecx
 test eax,eax
 jz 1f
 add eax,'A'-1
 stosb
1: lea eax,[rdx+'A']
 stosb
 mov byte ptr [rdi],0
 pop rdi
 ret
PROC xl_tab
 mov eax,32
 call xl_put
 LEAVE_
PROC xl_crun               # rcx = XR, edx = 1: a blank first
 mov rbx,rcx
 cmp dword ptr [rip+xl_n],0
 jne 1f
 mov eax,[rbx+XR_COL]
 mov [rip+xl_col],eax
 mov eax,[rbx+XR_FL]
 and eax,XF_B
 mov [rip+xl_bold],eax
1: test edx,edx
 jz 2f
 mov eax,32
 call xl_put
2: xor esi,esi
 mov rdi,[rbx+XR_TXT]
3: cmp esi,[rbx+XR_LEN]
 jae 4f
 movzx eax,word ptr [rdi+rsi*2]
 inc esi
 mov ecx,32
 cmp eax,ecx
 cmovb eax,ecx
 call xl_put
 jmp 3b
4: LEAVE_
PROC xl_para
 mov eax,[rip+pa_a]
 cmp eax,[rip+pa_z]
 ja 9f
 cmp dword ptr [rip+xl_n],0
 je 1f
 mov eax,10
 call xl_put
 jmp 2f
1: mov eax,[rip+pa_al]
 mov [rip+xl_al],eax
2: inv ex_text,+xl_tab,+xl_crun
9: LEAVE_
PROC xl_table,48           # ecx = table: its rows
 LOC _r,0
 LOC _num,8
 LOC _nm,16
 LOC _nm2,24
 mov ebx,ecx
 shl rbx,6
 add rbx,[rip+eb_tb]
 mov dword ptr [rbp+_r],0
1: inc dword ptr [rip+xl_row]
 mov ecx,[rbx+TB_Y]
 add ecx,[rbp+_r]
 shl rcx,2
 add rcx,[rip+eb_tv]
 mov eax,[rcx+4]
 sub eax,[rcx]
 mov ecx,8180              # (a row can be 409 points high)
 cmp eax,ecx
 cmovg eax,ecx
 cdq
 mov ecx,20
 idiv ecx
 imul edx,edx,5
 mov edi,edx
 mov esi,eax
 XF "<row r='%u' ht='%u.%02u' customHeight='1'>","dword ptr [rip+xl_row]",rsi,rdi
 mov r12d,[rip+ex_ck]      # column of the sheet, of the table
 xor r13d,r13d
2: cmp r13d,[rbx+TB_NX]
 jae 9f
 mov r8d,r13d
mov rcx,rbx
 mov edx,[rbp+_r]
 call tb_square
 mov rsi,rax
 mov dword ptr [rip+xl_n],0
 mov dword ptr [rip+xl_al],0
 mov dword ptr [rip+xl_bold],0
 mov dword ptr [rip+xl_col],0
 mov dword ptr [rbp+_num],0
 mov eax,[rbp+_r]
 cmp eax,[rsi+TC_ROW]
 jne 5f
 cmp r13d,[rsi+TC_COL]
 jne 5f
 mov rcx,rsi               # it starts here: its text
 sub rcx,[rip+eb_tc]
 shr rcx,6
 lea rdx,[rip+xl_para]
 call ex_cell_flow
 mov edi,[rsi+TC_CS]       # as far as it goes
 lea edi,[r12+rdi-1]
mov eax,[rsi+TC_RS]
 dec eax
 mov ecx,edi
 sub ecx,r12d
 or ecx,eax
 jz 42f
 add eax,[rip+xl_row]
 mov r14d,eax
 mov eax,r12d
 lea rdx,[rbp+_nm]
 call xl_name
 mov eax,edi
 lea rdx,[rbp+_nm2]
 call xl_name
 EB eb_mg
 lea r15,[rbp+_nm]
 lea rdi,[rbp+_nm2]
 XF "<mergeCell ref='%s%u:%s%u'/>",r15,"dword ptr [rip+xl_row]",rdi,r14
 EB eb_doc
 inc dword ptr [rip+xl_mgn]
42: call xl_num
 mov [rbp+_num],eax
5: lea rdi,[rip+hw_key]     # how it looks
 mov eax,[rip+xl_bold]
 mov ecx,[rbp+_num]
 shl ecx,4
 or eax,ecx
 mov ecx,[rip+xl_al]
 shl ecx,8
 or eax,ecx
 mov ecx,[rsi+TC_VA]
 shl ecx,12
 or eax,ecx
 mov [rdi],eax
 mov eax,[rip+xl_col]
 mov [rdi+4],eax
 mov eax,[rsi+TC_BD]
 mov [rdi+8],eax
 mov eax,[rsi+TC_FILL]
 mov [rdi+12],eax
 mov eax,[rbx+TB_COL]
 mov [rdi+16],eax
 mov dword ptr [rdi+20],0
 inv hw_id,+eb_kf,24
 lea r14d,[rax+6]
 mov eax,r12d
 lea rdx,[rbp+_nm]
 call xl_name
 lea r15,[rbp+_nm]
 cmp dword ptr [rip+xl_n],0
 jne 6f
 XF "<c r='%s%u' s='%u'/>",r15,"dword ptr [rip+xl_row]",r14
 jmp 8f
6: cmp dword ptr [rbp+_num],0
 je 7f
 XF "<c r='%s%u' s='%u'><v>%s</v></c>",r15,"dword ptr [rip+xl_row]",r14,+ex_num
 jmp 8f
7: XF "<c r='%s%u' s='%u' t='inlineStr'><is><t xml:space='preserve'>",r15,"dword ptr [rip+xl_row]",r14
 inv xt,+ex_cell,"dword ptr [rip+xl_n]"
 X "</t></is></c>"
8: inc r12d
 inc r13d
 jmp 2b
9: X "</row>"
 mov eax,[rbp+_r]
 inc eax
 mov [rbp+_r],eax
 cmp eax,[rbx+TB_NY]
 jb 1b
 LEAVE_
# xl_styles: a font, a ground, a border for each kind of cell
PROC xl_styles
 mov rax,[rip+eb_kf+8]
 sub rax,[rip+eb_kf]
 xor edx,edx
 mov ecx,24
 div rcx
 mov r12d,eax
 lea esi,[r12+2]
 XMLH
 XF "<styleSheet xmlns='http://schemas.openxmlformats.org/spreadsheetml/2006/main'><numFmts count='1'><numFmt numFmtId='164' formatCode='#,##0.0#######'/></numFmts><fonts count='%u'>",rsi
 X "<font><sz val='10'/><name val='맑은 고딕'/></font><font><b/><sz val='10'/><name val='맑은 고딕'/></font>"
 mov rbx,[rip+eb_kf]
 mov r13d,r12d
1: dec r13d
 js 2f
 X "<font>"
 test dword ptr [rbx],XF_B
 jz 11f
 X "<b/>"
11: XF "<sz val='10'/><color rgb='FF%06X'/><name val='맑은 고딕'/></font>","dword ptr [rbx+4]"
 add rbx,24
 jmp 1b
2: XF "</fonts><fills count='%u'><fill><patternFill patternType='none'/></fill><fill><patternFill patternType='gray125'/></fill>",rsi
 mov rbx,[rip+eb_kf]
 mov r13d,r12d
3: dec r13d
 js 4f
 cmp dword ptr [rbx+12],-1
 je 31f
 XF "<fill><patternFill patternType='solid'><fgColor rgb='FF%06X'/><bgColor indexed='64'/></patternFill></fill>","dword ptr [rbx+12]"
 jmp 32f
31: X "<fill><patternFill patternType='none'/></fill>"
32: add rbx,24
 jmp 3b
4: lea esi,[r12+1]
 XF "</fills><borders count='%u'><border><left/><right/><top/><bottom/><diagonal/></border>",rsi
 mov rbx,[rip+eb_kf]
 mov r13d,r12d
5: dec r13d
 js 6f
 X "<border>"
 xor edi,edi
51: lea r14,[rip+xl_side]
 lea r14,[r14+rdi*8]
 lea rax,[rip+of_ppb]      # left, right, top, bottom
 movzx eax,byte ptr [rax+rdi]
 test [rbx+8],eax
 jz 52f
 XF "<%s style='thin'><color rgb='FF%06X'/></%s>",r14,"dword ptr [rbx+16]",r14
 jmp 53f
52: XF "<%s/>",r14
53: inc edi
 cmp edi,4
 jb 51b
 X "<diagonal/></border>"
 add rbx,24
 jmp 5b
6: lea esi,[r12+6]
 XF "</borders><cellStyleXfs count='1'><xf numFmtId='0' fontId='0' fillId='0' borderId='0'/></cellStyleXfs><cellXfs count='%u'>",rsi
 .irp f,0,3,164
 X "<xf numFmtId='\f' fontId='0' fillId='0' borderId='0' xfId='0' applyNumberFormat='1'/><xf numFmtId='\f' fontId='1' fillId='0' borderId='0' xfId='0' applyNumberFormat='1' applyFont='1'/>"
 .endr
 mov rbx,[rip+eb_kf]
 xor r13d,r13d
7: cmp r13d,r12d
 jae 8f
 mov eax,[rbx]             # number format, by 0 text, 1 plain, 2 with commas, 3 with a point
 shr eax,4
 and eax,3
 lea rcx,[rip+xl_fmt]
 movzx esi,byte ptr [rcx+rax]
 lea edi,[r13+2]
 lea r14d,[r13+1]
 XF "<xf numFmtId='%u' fontId='%u' fillId='%u' borderId='%u' xfId='0' applyNumberFormat='1' applyFont='1' applyFill='1' applyBorder='1' applyAlignment='1'>",rsi,rdi,rdi,r14
 mov eax,[rbx]
 shr eax,8
 and eax,3
 lea r14,[rip+xl_ha]
 lea r14,[r14+rax*8]
 mov eax,[rbx]
 shr eax,12
 and eax,3
 lea rdi,[rip+of_dxv]
 lea rdi,[rdi+rax*8]
 XF "<alignment horizontal='%s' vertical='%s' wrapText='1'/></xf>",r14,rdi
 add rbx,24
 inc r13d
 jmp 7b
8: X "</cellXfs><cellStyles count='1'><cellStyle name='Normal' xfId='0' builtinId='0'/></cellStyles></styleSheet>"
 LEAVE_
.section .rdata,"dr"
xl_side: .ascii "left\0\0\0\0right\0\0\0top\0\0\0\0\0bottom\0\0"
xl_ha: .ascii "general\0center\0\0right\0\0\0"
xl_fmt: .byte 0,0,3,164
.text
PROC xl_sheet,16           # ecx = page
 LOC _bold,0
 mov r15d,ecx
 mov r12d,ecx
 shl r12,6
 add r12,[rip+eb_xp]
 inv ex_layout,r12,0
 EB eb_a
 call eb_reset
 xor ebx,ebx
1: cmp ebx,[rip+ex_rn]
 jae 4f
 mov eax,ebx
 shl eax,5
 lea rsi,[rip+ex_rows]
 add rsi,rax
 mov edi,[rsi+RW_I0]
 test dword ptr [rsi+RW_FL],XF_TAB
 jz 2f
 inc ebx
 jmp 1b
2: mov ecx,32
 call eb_room
 mov r14,rax
 mov [r14+8],ebx
 mov [r14+12],edi
 mov dword ptr [r14+20],-1
 mov eax,[rsi+RW_FL]
 and eax,XF_GAP
 xor eax,XF_GAP
 mov [r14+24],eax
 lea rdx,[rip+ex_ord]
 mov rax,[rdx+rdi*8]
 mov ecx,[rax+XR_L]
 mov [r14],ecx
 mov ecx,[rax+XR_R]
3: inc edi
 cmp edi,[rsi+RW_I1]
 jae 31f
 mov rax,[rdx+rdi*8]
 test dword ptr [rax+XR_FL],XF_GAP
 jnz 31f
 cmp ecx,[rax+XR_R]
 cmovl ecx,[rax+XR_R]
 jmp 3b
31: mov [r14+4],ecx
 mov [r14+16],edi
 cmp edi,[rsi+RW_I1]
 jb 2b
 inc ebx
 jmp 1b
4: inv xl_seeds,r12
 EB eb_mg
 call eb_reset
 mov dword ptr [rip+xl_mgn],0
 mov dword ptr [rip+xl_row],0
 mov [rip+fl_xp],r12
 call xl_cols
 EB eb_doc
 XMLH
 X "<worksheet xmlns='http://schemas.openxmlformats.org/spreadsheetml/2006/main' xmlns:r='http://schemas.openxmlformats.org/officeDocument/2006/relationships'>"
 cmp dword ptr [rip+ex_cn],0
 je 7f
 X "<cols>"
 xor ebx,ebx
5: xor ecx,ecx             # column ebx from the left
 lea rdx,[rip+ex_ck]
51: cmp [rdx+rcx*4],ebx
 je 52f
 inc ecx
 jmp 51b
52: lea rdx,[rip+ex_cr]
 mov eax,[rdx+rcx*4]
 lea rdx,[rip+ex_cl]
 sub eax,[rdx+rcx*4]
 cmp ecx,[rip+xl_seed]
 jae 53f
 lea rdx,[rip+xl_e]
 mov eax,[rdx+rcx*4]
53: cdq
 mov ecx,100               # a digit is about that wide
 idiv ecx
 add eax,2
 mov ecx,90
 cmp eax,ecx
 cmovg eax,ecx
 mov esi,eax
 inc ebx
 XF "<col min='%u' max='%u' width='%u' customWidth='1'/>",rbx,rbx,rsi
 cmp ebx,[rip+ex_cn]
 jb 5b
 X "</cols>"
7: X "<sheetData>"
 xor r13d,r13d             # row
10: cmp r13d,[rip+ex_rn]
 jae 30f
 mov eax,r13d
 shl rax,5
 lea rcx,[rip+ex_rows]
 add rcx,rax
 test dword ptr [rcx+RW_FL],XF_TAB
 jz 101f
 mov eax,[rcx+RW_I0]
 lea rcx,[rip+ex_ord]
 mov rax,[rcx+rax*8]
 inv xl_table,"dword ptr [rax+XR_COL]"
 inc r13d
 jmp 10b
101: inc dword ptr [rip+xl_row]
 XF "<row r='%u'>","dword ptr [rip+xl_row]"
 xor ebx,ebx               # column
11: cmp ebx,[rip+ex_cn]
 jae 20f
 mov dword ptr [rip+xl_n],0
 mov dword ptr [rbp+_bold],0
 mov rsi,[rip+eb_a]
12: cmp rsi,[rip+eb_a+8]
 jae 16f
 cmp [rsi+8],r13d
 jne 15f
 mov eax,[rsi+20]
 lea rdx,[rip+ex_ck]
 cmp [rdx+rax*4],ebx
 jne 15f
 cmp dword ptr [rip+xl_n],0
 je 13f
 mov eax,32
 call xl_put
13: mov edi,[rsi+12]
14: lea rdx,[rip+ex_ord]
 mov r14,[rdx+rdi*8]
 mov eax,[r14+XR_FL]
 test eax,XF_SKIP
 jnz 144f
 mov ecx,eax
 and ecx,XF_B
 or [rbp+_bold],ecx
 test eax,XF_SP
 jz 141f
 mov eax,32
 call xl_put
141: xor r8d,r8d
 mov r9,[r14+XR_TXT]
142: cmp r8d,[r14+XR_LEN]
 jae 144f
 movzx eax,word ptr [r9+r8*2]
 inc r8d
 call xl_put
 jmp 142b
144: inc edi
 cmp edi,[rsi+16]
 jb 14b
15: add rsi,32
 jmp 12b
16: cmp dword ptr [rip+xl_n],0
 je 19f
 lea rdi,[rip+ex_ps2]       # "AB12"
 mov eax,ebx
 xor edx,edx
 mov ecx,26
 div ecx
 test eax,eax
 jz 17f
 add eax,'A'-1
 stosb
17: lea eax,[rdx+'A']
 stosb
 mov byte ptr [rdi],0
 call xl_num
 mov edi,[rbp+_bold]
 test eax,eax
 jz 18f
 lea eax,[rax+rax-2]
 add edi,eax
 XF "<c r='%s%u' s='%u'><v>%s</v></c>",+ex_ps2,"dword ptr [rip+xl_row]",rdi,+ex_num
 jmp 19f
18: XF "<c r='%s%u' s='%u' t='inlineStr'><is><t xml:space='preserve'>",+ex_ps2,"dword ptr [rip+xl_row]",rdi
 inv xt,+ex_cell,"dword ptr [rip+xl_n]"
 X "</t></is></c>"
19: inc ebx
 jmp 11b
20: X "</row>"
 inc r13d
 jmp 10b
30: X "</sheetData>"
 cmp dword ptr [rip+xl_mgn],0
 je 31f
 XF "<mergeCells count='%u'>","dword ptr [rip+xl_mgn]"
 mov rcx,[rip+eb_mg]
 mov rdx,[rip+eb_mg+8]
 sub rdx,rcx
 call xmem
 X "</mergeCells>"
31:
 inc r15d
 cmp dword ptr [r12+XP_IMN],0
 je 40f
 X "<drawing r:id='rId1'/>"
40: X "</worksheet>"
 STR rdx,"xl/worksheets/sheet%u.xml"
 inv wsprintfA,+ex_ps2,rdx,r15
 inv zp_part,+ex_ps2
 cmp dword ptr [r12+XP_IMN],0
 je 99f
 mov ebx,[r12+XP_IM0]      # a page without text: its picture
 shl rbx,5
 add rbx,[rip+eb_im]
 call of_relb
 STR rdx,"../drawings/drawing%u.xml"
 inv wsprintfA,+ex_ps2,rdx,r15
 STR rdx,"drawing"
 inv of_relw,1,rdx,+ex_ps2
 call of_rele
 STR rdx,"xl/worksheets/_rels/sheet%u.xml.rels"
 inv wsprintfA,+ex_ps2,rdx,r15
 inv zp_part,+ex_ps2
 XMLH
 X "<xdr:wsDr xmlns:xdr='http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing' xmlns:a='http://schemas.openxmlformats.org/drawingml/2006/main' xmlns:r='http://schemas.openxmlformats.org/officeDocument/2006/relationships'>"
 mov esi,[rbx+8]
 imul esi,esi,635
 mov edi,[rbx+12]
 imul edi,edi,635
 XF "<xdr:oneCellAnchor><xdr:from><xdr:col>0</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>0</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from><xdr:ext cx='%u' cy='%u'/>",rsi,rdi
 X "<xdr:pic><xdr:nvPicPr><xdr:cNvPr id='2' name='Picture 1'/><xdr:cNvPicPr/></xdr:nvPicPr><xdr:blipFill><a:blip r:embed='rId1'/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>"
 XF "<xdr:spPr><a:xfrm><a:off x='0' y='0'/><a:ext cx='%u' cy='%u'/></a:xfrm><a:prstGeom prst='rect'><a:avLst/></a:prstGeom></xdr:spPr></xdr:pic><xdr:clientData/></xdr:oneCellAnchor></xdr:wsDr>",rsi,rdi
 STR rdx,"xl/drawings/drawing%u.xml"
 inv wsprintfA,+ex_ps2,rdx,r15
 inv zp_part,+ex_ps2
 call of_relb
 STR r8,"../media/"
 mov ecx,1
 mov edx,[rbx+16]
 call of_imgrel
 call of_rele
 STR rdx,"xl/drawings/_rels/drawing%u.xml.rels"
 inv wsprintfA,+ex_ps2,rdx,r15
 inv zp_part,+ex_ps2
99: LEAVE_
PROC xl_all
 call ex_dark
 EB eb_doc
 call eb_reset
 xor ebx,ebx
1: inv xl_sheet,rbx
 inc ebx
 cmp ebx,[rip+npages]
 jb 1b
 XMLH
 X "<workbook xmlns='http://schemas.openxmlformats.org/spreadsheetml/2006/main' xmlns:r='http://schemas.openxmlformats.org/officeDocument/2006/relationships'><sheets>"
 xor ebx,ebx
2: inc ebx
 X "<sheet name='"
 STR rcx,"%u쪽"
 call u8w
 inv wsprintfW,+ex_cell,rax,rbx
 inv xt,+ex_cell,rax
 XF "' sheetId='%u' r:id='rId%u'/>",rbx,rbx
 cmp ebx,[rip+npages]
 jb 2b
 X "</sheets></workbook>"
 PART "xl/workbook.xml"
 call of_relb
 xor ebx,ebx
3: inc ebx
 STR rdx,"worksheets/sheet%u.xml"
 inv wsprintfA,+ex_ps2,rdx,rbx
 STR rdx,"worksheet"
 inv of_relw,rbx,rdx,+ex_ps2
 cmp ebx,[rip+npages]
 jb 3b
 inc ebx
 STR r8,"styles.xml"
 STR rdx,"styles"
 mov ecx,ebx
 call of_relw
 call of_rele
 PART "xl/_rels/workbook.xml.rels"
 call xl_styles
 PART "xl/styles.xml"
 call of_begin
 OVW "xl/workbook.xml","spreadsheetml.sheet.main"
 OVW "xl/styles.xml","spreadsheetml.styles"
 mov r12,[rip+eb_xp]
 xor ebx,ebx
4: inc ebx
 STR rdx,"xl/worksheets/sheet%u.xml"
 inv wsprintfA,+ex_ps2,rdx,rbx
 STR rdx,"spreadsheetml.worksheet"
 lea rcx,[rip+ex_ps2]
 call of_ovw
 cmp dword ptr [r12+XP_IMN],0
 je 5f
 STR rdx,"xl/drawings/drawing%u.xml"
 inv wsprintfA,+ex_ps2,rdx,rbx
 STR rdx,"drawing"
 lea rcx,[rip+ex_ps2]
 call of_ovw
5: add r12,64
 cmp ebx,[rip+npages]
 jb 4b
 X "</Types>"
 PART "[Content_Types].xml"
 call of_relb
 RELW 1,"officeDocument","xl/workbook.xml"
 call of_rele
 PART "_rels/.rels"
 LEAVE_
