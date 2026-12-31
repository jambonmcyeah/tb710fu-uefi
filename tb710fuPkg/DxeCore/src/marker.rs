//! Tells the shim that the firmware worked.
//!
//! The shim leaves a marker in memory before it starts the firmware. If the
//! marker is still there at the next start, the shim starts the second payload.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

use alloc::boxed::Box;
use core::{
    ffi::c_void,
    marker::PhantomData,
    ptr,
    sync::atomic::{AtomicPtr, Ordering},
};

use dxe_support::psci;
use patina::{
    BinaryGuid,
    component::{
        component,
        protocol::Protocol,
        service::{
            Service,
            uefi_services::{event::EventServices, handle::Handle, protocol::ProtocolServices, tpl::Tpl},
        },
    },
    error::{EfiError, Result},
    protocol::ProtocolInterface,
    standard::efi::{
        RESET_SHUTDOWN, Status,
        protocols::{block_io, loaded_image},
    },
    uefi::event::EXIT_BOOT_SERVICES_EVENT_GROUP_GUID,
};

use crate::Hardware;

/// As in `BootShim.S`, behind the log.
const MARKER: usize = 0xac38_0000 + 16 + 160_000;

fn remove_marker() {
    // SAFETY: This reserved memory is always mapped, and only the shim and this
    // use it.
    unsafe { ptr::write_volatile(MARKER as *mut u64, 0) };
}

/// Removes the marker when an operating system takes over.
#[derive(Default)]
pub struct StartSucceeded;

#[component]
impl StartSucceeded {
    fn entry_point(self, events: Service<EventServices>) -> Result<()> {
        let _event = events.on_event_group(EXIT_BOOT_SERVICES_EVENT_GROUP_GUID, Tpl::Callback, remove_marker)?;
        Ok(())
    }
}

type ResetFunction = extern "efiapi" fn(u32, Status, usize, *mut c_void);

/// `EFI_RESET_NOTIFICATION_PROTOCOL`.
#[repr(C)]
struct ResetNotification {
    register: unsafe extern "efiapi" fn(*const Self, ResetFunction) -> Status,
    unregister: unsafe extern "efiapi" fn(*const Self, ResetFunction) -> Status,
}

// SAFETY: As in the UEFI specification.
unsafe impl ProtocolInterface for ResetNotification {
    const PROTOCOL_GUID: BinaryGuid = BinaryGuid::from_string("9da34ae0-eaf9-4bbf-8ec3-fd60226c44be");
}

/// The function gets no context.
static PROTOCOLS: AtomicPtr<Service<ProtocolServices>> = AtomicPtr::new(ptr::null_mut());

/// Whether a program from a disk runs, and not only the firmware.
fn boot_loader_runs(protocols: &ProtocolServices) -> bool {
    let is_from_disk = |&image: &Handle| {
        let device = protocols.with_protocol_on(image, |image: &loaded_image::Protocol| image.device_handle);
        device
            .ok()
            .and_then(Handle::from_raw)
            .is_some_and(|device| protocols.with_protocol_on(device, |_: &block_io::Protocol| ()).is_ok())
    };
    protocols.locate_handles_for::<loaded_image::Protocol>().is_ok_and(|images| images.iter().any(is_from_disk))
}

extern "efiapi" fn before_reset<H: Hardware>(kind: u32, status: Status, _size: usize, _data: *mut c_void) {
    // SAFETY: Set to something that stays, before this was registered.
    let Some(protocols) = (unsafe { PROTOCOLS.load(Ordering::Acquire).as_ref() }) else { return };
    // The watchdog timer restarts the tablet with an error
    if status != Status::SUCCESS {
        return;
    }
    if boot_loader_runs(protocols) {
        remove_marker();
    } else if kind == RESET_SHUTDOWN {
        // It found nothing, but the second payload might
        log::error!("Nothing to start");
        psci::reset(H::PSCI);
    }
}

/// Removes the marker when a boot loader restarts the tablet or turns it off,
/// for example because someone chose that in its menu. Restarts the tablet
/// instead of turning it off when there is nothing to start.
pub struct RestartRequested<H>(PhantomData<H>);

#[component]
impl<H: Hardware> RestartRequested<H> {
    pub fn new() -> Self {
        Self(PhantomData)
    }

    fn entry_point(self, resets: Protocol<ResetNotification>, protocols: Service<ProtocolServices>) -> Result<()> {
        PROTOCOLS.store(Box::leak(Box::new(protocols)), Ordering::Release);
        let resets = resets.resolve().ok_or(EfiError::NotFound)?;
        // SAFETY: This is the installed protocol, and the function stays.
        EfiError::status_to_result(unsafe { (resets.register)(ptr::from_ref(resets), before_reset::<H>) })
    }
}
