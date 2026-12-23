// Not application code: this file only feeds the .s sources to the LLVM
// assembler that ships inside rustc. No Rust function ends up in the program.
#![no_std]
#![no_main]
core::arch::global_asm!(
    include_str!("defs.s"),
    include_str!("version.s"),
    include_str!("pdf.s"),
    include_str!("text.s"),
    include_str!("edit.s"),
    include_str!("merge.s"),
    include_str!("render.s"),
    include_str!("main.s"),
    include_str!("panel.s"),
    include_str!("setup.s"),
    include_str!("stamp.s"),
    include_str!("color.s"),
    include_str!("tabs.s"),
    include_str!("upcard.s"),
    include_str!("update.s"),
    include_str!("select.s"),
    include_str!("pane.s"),
    include_str!("dock.s"),
    include_str!("find.s"),
    include_str!("recent.s"),
    include_str!("cover.s"),
    include_str!("lang.s"),
    include_str!("lang_tab.s"),
    include_str!("pick.s"),
    include_str!("tool.s"),
    include_str!("mask.s"),
    include_str!("capture.s"),
    include_str!("print.s"),
    include_str!("export.s"),
    include_str!("table.s"),
    include_str!("office.s"),
    include_str!("hwp.s"),
    include_str!("show.s"),
    include_str!("hands.s"),
    include_str!("data.s"),
    include_str!("rsrc.s"),
    include_str!("icon.s"),
    options(raw)
);
#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    loop {}
}
