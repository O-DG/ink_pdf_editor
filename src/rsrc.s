# ============================================================================
#  rsrc.s - resource section: icon (32 and 16 px, drawn by the assembler at build
#  time) and the manifest that selects the themed common controls
# ============================================================================
.section .rsrc,"dr"
 .p2align 4
.macro RDIR n                  # IMAGE_RESOURCE_DIRECTORY with n id entries
 .long 0,0,0
 .short 0,\n
.endm
.macro RSUB id,lbl             # entry -> subdirectory
 .long \id,0x80000000+(\lbl-rs_root)
.endm
.macro RLEAF id,lbl            # entry -> data
 .long \id,\lbl-rs_root
.endm
.macro RDATA lbl,from,to
\lbl: .rva \from
 .long \to-\from,0,0
.endm
rs_root:
 RDIR 4
 RSUB 3,rs_icons
 RSUB 14,rs_groups
 RSUB 16,rs_versions
 RSUB 24,rs_manifests
rs_icons: RDIR 2
 RSUB 1,rs_i1
 RSUB 2,rs_i2
rs_groups: RDIR 1
 RSUB 1,rs_g1
rs_versions: RDIR 1
 RSUB 1,rs_v1
rs_manifests: RDIR 1
 RSUB 1,rs_m1
rs_i1: RDIR 1
 RLEAF 1033,rs_di1
rs_i2: RDIR 1
 RLEAF 1033,rs_di2
rs_g1: RDIR 1
 RLEAF 1033,rs_dg
rs_v1: RDIR 1
 RLEAF 1033,rs_dv
rs_m1: RDIR 1
 RLEAF 1033,rs_dm
 RDATA rs_di1,ic32,ic32_end
 RDATA rs_di2,ic16,ic16_end
 RDATA rs_dg,icgrp,icgrp_end
 RDATA rs_dv,verinfo,verinfo_end
 RDATA rs_dm,manif,manif_end
icgrp: .short 0,1,2
 .byte 32,32,0,0
 .short 1,32
 .long ic32_end-ic32
 .short 1
 .byte 16,16,0,0
 .short 1,32
 .long ic16_end-ic16
 .short 2
icgrp_end:
 .p2align 2
# A sheet of paper with text lines and an ink stroke. Coordinates are on a 32-unit
# grid; rows are stored bottom-up.
.macro ICON size,step
 .long 40,\size,2*\size
 .short 1,32
 .long 0,0,0,0,0,0
 .set _y,32-\step
 .rept \size
  .set _x,0
  .rept \size
   .set _c,0
   .if (_x>=4)&&(_x<28)&&(_y>=1)&&(_y<31)&&!((_x-_y)>18)
    .set _c,0xFFFFFFFF
    .if (_x<6)||(_x>=26)||(_y<3)||(_y>=29)||((_x-_y)>16)
     .set _c,0xFF1A5AB8
    .endif
    .if (_x>=9)&&(_x<20)&&((_y>>1)==4)
     .set _c,0xFFB4BCC6
    .endif
    .if (_x>=9)&&(_x<23)&&((_y>>1)==6)
     .set _c,0xFFB4BCC6
    .endif
    .if (_x>=8)&&(_x<24)&&(_y>=15)&&(_y<28)
     .set _d,(_x-8)+(_y-15)*5/4-15
     .if (_d>=-2)&&(_d<=2)
      .set _c,0xFFD62B2B
     .endif
    .endif
   .endif
   .long _c
   .set _x,_x+\step
  .endr
  .set _y,_y-\step
 .endr
 .fill \size*4,1,0              # AND mask (alpha decides)
.endm
ic32: ICON 32,1
ic32_end:
ic16: ICON 16,2
ic16_end:
# version information, shown by Explorer and by "open with"
 .p2align 2
 .p2align 2
verinfo: .short verinfo_end-verinfo,52,0
 .short 'V','S','_','V','E','R','S','I','O','N','_','I','N','F','O',0
 .p2align 2
 .long 0xFEEF04BD,0x10000
 .short VER_MINOR,VER_MAJOR,0,VER_PATCH
 .short VER_MINOR,VER_MAJOR,0,VER_PATCH
 .long 0x3F,0,0x40004,1,0,0,0
 .p2align 2
vi_sfi: .short vi_sfi_end-vi_sfi,0,1
 .short 'S','t','r','i','n','g','F','i','l','e','I','n','f','o',0
 .p2align 2
 .p2align 2
vi_tab: .short vi_tab_end-vi_tab,0,1
 .short '0','4','0','9','0','4','B','0',0
 .p2align 2
 .p2align 2
vi_a: .short vi_a_end-vi_a,8,1
 .short 'F','i','l','e','D','e','s','c','r','i','p','t','i','o','n',0
 .p2align 2
 .short 'I','N','K',' ','P','D','F',0
 .p2align 2
vi_a_end:
 .p2align 2
vi_b: .short vi_b_end-vi_b,8,1
 .short 'P','r','o','d','u','c','t','N','a','m','e',0
 .p2align 2
 .short 'I','N','K',' ','P','D','F',0
 .p2align 2
vi_b_end:
 .p2align 2
vi_c: .short vi_c_end-vi_c,5,1
 .short 'C','o','m','p','a','n','y','N','a','m','e',0
 .p2align 2
 .short 'O','-','D','G',0
 .p2align 2
vi_c_end:
vi_tab_end:
vi_sfi_end:
 .p2align 2
vi_vfi: .short vi_vfi_end-vi_vfi,0,1
 .short 'V','a','r','F','i','l','e','I','n','f','o',0
 .p2align 2
 .p2align 2
vi_tr: .short vi_tr_end-vi_tr,4,0
 .short 'T','r','a','n','s','l','a','t','i','o','n',0
 .p2align 2
 .short 0x409,0x4B0
vi_tr_end:
vi_vfi_end:
verinfo_end:
manif: .ascii "<?xml version=\"1.0\" encoding=\"UTF-8\"?><assembly xmlns=\"urn:schemas-microsoft-com:asm.v1\" manifestVersion=\"1.0\"><trustInfo xmlns=\"urn:schemas-microsoft-com:asm.v3\"><security><requestedPrivileges><requestedExecutionLevel level=\"asInvoker\" uiAccess=\"false\"/></requestedPrivileges></security></trustInfo><dependency><dependentAssembly><assemblyIdentity type=\"win32\" name=\"Microsoft.Windows.Common-Controls\" version=\"6.0.0.0\" processorArchitecture=\"*\" publicKeyToken=\"6595b64144ccf1df\" language=\"*\"/></dependentAssembly></dependency><compatibility xmlns=\"urn:schemas-microsoft-com:compatibility.v1\"><application><supportedOS Id=\"{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}\"/></application></compatibility></assembly>"
manif_end:
 .p2align 4
