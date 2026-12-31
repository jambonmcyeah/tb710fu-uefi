//! The DXE core for QEMU's virt machine, to test the firmware without the tablet.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

#![cfg(target_os = "uefi")]
#![no_std]
#![no_main]

extern crate alloc;

mod virt;
mod virtio;
#[cfg(feature = "write-test")]
mod write_test;

use core::{ffi::c_void, panic::PanicInfo};

use patina_dxe_core::Core;
use tb710fu_firmware::Firmware;

use virt::Virt;

static CORE: Core<Firmware<Virt>> = Firmware::core();

#[panic_handler]
fn panic(info: &PanicInfo) -> ! {
    Firmware::<Virt>::panic(info)
}

/// Called by the first stage (SEC) with the list of hand-off blocks.
///
/// # Safety
///
/// `hob_list` must point to a valid list.
#[unsafe(export_name = "efi_main")]
pub unsafe extern "efiapi" fn start(hob_list: *const c_void) -> ! {
    Firmware::start(&CORE, hob_list)
}
