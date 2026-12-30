# ============================================================================
#  defs.s - calling-convention macros shared by every module (x86-64, Win64 ABI)
#
#  PROC name, localBytes  standard frame: rbx rsi rdi r12-r15 saved, 15 outgoing
#                         argument slots reserved, stack realigned. Locals are
#                         named with LOC and addressed as [rbp+_name].
#  inv  fn, args...       Win64 call. The first character of an argument picks
#                         how it is passed:
#                           +sym     address of a global        (lea rip)
#                           _loc     address of a local         (lea rbp)
#                           [mem]    64-bit load
#                           "dword ptr [mem]" / eXX   32-bit load, zero extended
#                           rXX      64-bit register
#                           ~n       64-bit constant, bitwise NOT n (~0 = -1)
#                           n / NAME immediate
#                         Stack arguments are stored first (through rax), then
#                         rcx, rdx, r8, r9 are loaded in that order.
#  com  obj, slot, args.. COM call through vtable slot
# ============================================================================
.macro _cls a
 .set _k,0
 .set _i,0
 .irpc c,"\a"
  .if _i==0
   .ifc "\c","+"
    .set _k,1
   .endif
   .ifc "\c","_"
    .set _k,2
   .endif
   .ifc "\c","["
    .set _k,3
   .endif
   .ifc "\c","r"
    .set _k,4
   .endif
   .ifc "\c","~"
    .set _k,5
   .endif
   .ifc "\c","d"
    .set _k,6
   .endif
   .ifc "\c","e"
    .set _k,7
   .endif
  .endif
  .set _i,1
 .endr
.endm
.macro _ld r,d,a
 _cls "\a"
 .if _k==1
  lea \r,[rip \a]
 .elseif _k==2
  lea \r,[rbp+\a]
 .elseif _k==3
  mov \r,\a
 .elseif _k==4
  .ifnc "\r","\a"
   mov \r,\a
  .endif
 .elseif _k==5
  mov \r,\a
 .elseif _k==6
  mov \d,\a
 .elseif _k==7
  mov \d,\a
 .else
  .ifc "\a","0"
   xor \d,\d
  .else
   mov \d,\a
  .endif
 .endif
.endm
.macro _st o,a
 .ifnb \a
 _cls "\a"
 .if _k==1
  lea rax,[rip \a]
  mov [rsp+\o],rax
 .elseif _k==2
  lea rax,[rbp+\a]
  mov [rsp+\o],rax
 .elseif _k==3
  mov rax,\a
  mov [rsp+\o],rax
 .elseif _k==4
  mov [rsp+\o],\a
 .elseif _k==6
  mov eax,\a
  mov [rsp+\o],rax
 .elseif _k==7
  mov dword ptr [rsp+\o],\a
 .else
  mov qword ptr [rsp+\o],\a
 .endif
 .endif
.endm
.macro _args a,b,c,d,e,f,g,h,i,j,k,l,m
 _st 0x20,"\e"
 _st 0x28,"\f"
 _st 0x30,"\g"
 _st 0x38,"\h"
 _st 0x40,"\i"
 _st 0x48,"\j"
 _st 0x50,"\k"
 _st 0x58,"\l"
 _st 0x60,"\m"
 .ifnb \a
  _ld rcx,ecx,"\a"
 .endif
 .ifnb \b
  _ld rdx,edx,"\b"
 .endif
 .ifnb \c
  _ld r8,r8d,"\c"
 .endif
 .ifnb \d
  _ld r9,r9d,"\d"
 .endif
.endm
.macro inv fn,a,b,c,d,e,f,g,h,i,j,k,l,m
 _args "\a","\b","\c","\d","\e","\f","\g","\h","\i","\j","\k","\l","\m"
 call \fn
.endm
.macro com obj,slot,b,c,d,e,f,g
 _args "\obj","\b","\c","\d","\e","\f","\g"
 mov rax,[rcx]
 call qword ptr [rax+8*(\slot)]
.endm
.macro PROC name,loc=0
 .set LB,56+((\loc+15)&0xfffffff0)
 .p2align 4
\name:
 push rbp
 mov rbp,rsp
 push rbx
 push rsi
 push rdi
 push r12
 push r13
 push r14
 push r15
 sub rsp,LB-56+0x78
 and rsp,-16
.endm
.macro LOC name,off
 .set \name,\off-LB
.endm
.macro LEAVE_
 lea rsp,[rbp-56]
 pop r15
 pop r14
 pop r13
 pop r12
 pop rdi
 pop rsi
 pop rbx
 pop rbp
 ret
.endm
.macro BZ_BEAT            # in a loop that may run for long (busy.s); no register changes
 dec dword ptr [rip+bz_cnt]
 jns .Lbeat\@
 call bz_beat
.Lbeat\@:
.endm
# key lookup helpers: rax = dict value -> rax = raw / resolved value pointer or 0
.macro DGET k
 lea rdx,[rip+k_\k]
 call dget
.endm
.macro DGETR k
 lea rdx,[rip+k_\k]
 call dget
 call resolve
.endm
.macro DK k
k_\k: .asciz "\k"
.endm
.macro STR reg,s       # reg = address of an anonymous literal
 .section .rdata,"dr"
.Lstr\@: .asciz "\s"
 .text
 lea \reg,[rip+.Lstr\@]
.endm
.macro WS s            # append a literal to the document tail
 STR rdx,"\s"
 call wstr
.endm
.macro THROW code
 mov ecx,\code
 jmp throw
.endm
.set E_GENERIC,1
.set E_FILTER,2
.set E_STRUCT,3
.set E_MEMORY,4
.set E_ENCRYPT,5
.set E_FONT,6
.set E_READ,7
.set T_EOF,0
.set T_NUM,1
.set T_NAME,2
.set T_STR,3
.set T_HEX,4
.set T_LBR,5
.set T_RBR,6
.set T_DICT,7
.set T_EDICT,8
.set T_KEY,9
.set MAGICQ,0xFE464F454B4E49FE
.set MAXOBJ,1048576
.set MAXPAGES,65536
.set HISTMAX,2048
.set DOCRESERVE,0x200000000
.set UPD_PORT,443
.set UPD_FLAGS,0x00800000    # WINHTTP_FLAG_SECURE
.macro GUID name,a,b,c,d,e,f,g,h,i,j,k
\name: .long \a
 .short \b,\c
 .byte \d,\e,\f,\g,\h,\i,\j,\k
.endm
# tool.s
.set TP_SIZEMIN,4        # the size of the text that can be written in the options
.set TP_SIZEMAX,200
.set TP_KEEP,700           # ms after opening in which another press on the button leaves the options open
# cover.s: the first page kept for the list on the empty window
.set COVERW,240            # pixels wide
.set COVERMAXH,400
# update.s
.set MAXDL,0x1000000
.set WM_UPDATE,0x8003      # wParam = one of these, lParam = 1 when the user is waiting
.set U_NONE,0
.set U_NEW,1
.set U_FAIL,2
.set U_READY,3
.set RT_TIMER,8             # rate.s: the timer that counts the time of use
# where a dragged tab would go (dock.s)
.set DK_NONE,0             # no viewer there: a window of its own
.set DK_CENTER,1           # into that pane's tabs
.set DK_LEFT,2
.set DK_RIGHT,3
.set DK_TOP,4
.set DK_BOTTOM,5
.set DK_STAY,6             # nothing happens (over itself)
# busy.s: work that takes long
.set BZ_SHOW,400
.set BZ_EVERY,40
.set BZ_CAN,1              # flags of bz_begin: can be given up (Esc, the button)
.set BZ_LOCK,2             # text and bar stay those of this work, whatever happens inside it (bz_step moves the bar)
.set BZ_KEYS,4             # a key pressed ends it, and is not lost (looking for words while they are typed)
