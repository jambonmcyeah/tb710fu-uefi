//! The DXE core for the tablet.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

#![cfg(target_os = "uefi")]
#![no_std]
#![no_main]

mod tablet;

use core::{ffi::c_void, panic::PanicInfo};

use patina_dxe_core::Core;
use tb710fu_firmware::Firmware;

use tablet::Tablet;

static CORE: Core<Firmware<Tablet>> = Firmware::core();

#[panic_handler]
fn panic(info: &PanicInfo) -> ! {
    Firmware::<Tablet>::panic(info)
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
