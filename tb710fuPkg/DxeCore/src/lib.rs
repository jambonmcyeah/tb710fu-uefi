//! The firmware of the Lenovo Xiaoxin Pad Pro GT (TB710FU), based on Patina.
//!
//! This has everything that does not depend on whether it runs on the tablet,
//! which is in `main.rs`, or on something that stands in for it.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

#![no_std]

extern crate alloc;

mod marker;

use core::{ffi::c_void, marker::PhantomData, panic::PanicInfo};

use dxe_buttons::{ButtonKeyboard, Source};
use dxe_dt_cpus::FailedCpus;
use dxe_framebuffer::FramebufferDisplay;
use dxe_ramoops::Ramoops;
use dxe_support::{
    framebuffer::{Framebuffer, PixelFormat},
    psci::{self, Conduit},
};
use dxe_ufs::Ufs;
use log::LevelFilter;
use patina::{
    BinaryGuid, debug::log::Format, error::Result, protocol::ProtocolInterface,
    standard::efi::protocols::graphics_output,
};
use patina_adv_logger::logger::{AdvancedLogger, TargetFilter};
use patina_dxe_core::{Add, Component, ComponentInfo, Core, CpuInfo, GicBases, MemoryInfo, PlatformInfo};
use patina_ffs_extractors::CompositeSectionExtractor;
use patina_stacktrace::StackTrace;

use marker::{RestartRequested, StartSucceeded};

/// The zone for messages of programs in ramoops@ac300000 of the devicetree. Linux
/// has its own log before it.
const LOG_ZONE: usize = 0xac38_0000;
/// The rest of the zone is for error correction and the marker of the shim.
const LOG_CAPACITY: u32 = 160_000;

/// Where the shim keeps the devicetree from ABL, in the region UEFI_FD_Reserved.
const ABL_FDT: usize = 0xa740_0000;
const ABL_FDT_MAX_SIZE: usize = 0x20_0000;

/// The one that `SiliciumPkg` expects for the keypad.
const KEYPAD: BinaryGuid = BinaryGuid::from_string("d7f58a0e-bed2-4b5a-bb43-8ab23dd0e2b0");

// SAFETY: The zone is reserved for this.
const LOG_IN_MEMORY: Ramoops = unsafe { Ramoops::new(LOG_ZONE, LOG_CAPACITY) };
#[cfg(not(feature = "screen"))]
const LOG: Ramoops = LOG_IN_MEMORY;
#[cfg(feature = "screen")]
// SAFETY: The picture is always mapped.
const LOG: Ramoops = unsafe { LOG_IN_MEMORY.with_screen(DISPLAY) };

/// ABL set it up, in the region Display_Reserved.
const DISPLAY: Framebuffer =
    Framebuffer { address: 0xd510_0000, width: 3200, height: 2000, stride: 3200, format: PixelFormat::Bgrx };

static LOGGER: AdvancedLogger<Ramoops> = AdvancedLogger::new(
    Format::Standard,
    &[
        TargetFilter { target: "goblin", log_level: LevelFilter::Off, hw_filter_override: None },
        TargetFilter { target: "gcd_measure", log_level: LevelFilter::Off, hw_filter_override: None },
        TargetFilter { target: "allocations", log_level: LevelFilter::Off, hw_filter_override: None },
        TargetFilter { target: "efi_memory_map", log_level: LevelFilter::Off, hw_filter_override: None },
    ],
    LevelFilter::Info,
    LOG,
);

/// What the firmware runs on.
pub trait Hardware: 'static {
    /// The distributor of the interrupt controller.
    const GIC_DISTRIBUTOR: u64;
    /// The first redistributor of the interrupt controller.
    const GIC_REDISTRIBUTORS: u64;
    /// How to call the firmware below this one.
    const PSCI: Conduit;

    /// The buttons that move through a menu.
    type Buttons: Source;
    /// Prepares the buttons.
    fn buttons() -> Result<Self::Buttons>;

    /// The built-in storage.
    type Storage: dxe_ufs::Platform;
    /// The built-in storage.
    const STORAGE: Self::Storage;

    /// Adds what only this has.
    fn more_components(_add: &mut Add<Component>) {}
}

/// The firmware for this hardware.
pub struct Firmware<H>(PhantomData<H>);

impl<H: Hardware> MemoryInfo for Firmware<H> {
    /// The UFS controller and its IOMMU context were set up by ABL for memory
    /// below 4 GiB.
    fn prioritize_32_bit_memory() -> bool {
        true
    }
}

impl<H: Hardware> CpuInfo for Firmware<H> {
    fn gic_bases() -> GicBases {
        // SAFETY: These are the addresses of the interrupt controller, and
        // nothing else in the firmware uses it.
        unsafe { GicBases::new(H::GIC_DISTRIBUTOR, H::GIC_REDISTRIBUTORS) }
    }
}

impl<H: Hardware> ComponentInfo for Firmware<H> {
    fn components(mut add: Add<Component>) {
        H::more_components(&mut add);
        // SAFETY: The shim copied it there, and nothing else uses the region.
        add.component(unsafe { FailedCpus::new(ABL_FDT, ABL_FDT_MAX_SIZE) });
        add.component(StartSucceeded);
        add.component(RestartRequested::<H>::new());
        // SAFETY: The picture is always mapped.
        add.component(unsafe { FramebufferDisplay::new(DISPLAY, graphics_output::Protocol::PROTOCOL_GUID) });
        add.component(ButtonKeyboard::new(KEYPAD, H::buttons));
        add.component(Ufs::new(H::STORAGE));
    }
}

impl<H: Hardware> PlatformInfo for Firmware<H> {
    type MemoryInfo = Self;
    type CpuInfo = Self;
    type ComponentInfo = Self;
    type Extractor = CompositeSectionExtractor;

    const UEFI_SPEC_VERSION: patina::UefiSpecVersion = patina::UefiSpecVersion::V2_7;
}

impl<H: Hardware> Firmware<H> {
    /// Everything that the firmware needs, for a static variable.
    pub const fn core() -> Core<Self> {
        Core::new(CompositeSectionExtractor::new())
    }

    /// Starts it with the list of hand-off blocks from the first stage (SEC),
    /// which must be valid.
    pub fn start(core: &'static Core<Self>, hob_list: *const c_void) -> ! {
        if log::set_logger(&LOGGER).is_ok() {
            log::set_max_level(LevelFilter::Info);
        }

        log::info!("Patina DXE core for the TB710FU, version {}", env!("CARGO_PKG_VERSION"));
        core.entry_point(hob_list)
    }

    /// Writes the reason to the log and restarts.
    pub fn panic(info: &PanicInfo) -> ! {
        log::error!("{info}");

        // SAFETY: This only reads the stack of the panicking code.
        if let Err(error) = unsafe { StackTrace::dump() } {
            log::error!("No stack trace: {error}");
        }

        // Time to read the screen
        #[cfg(feature = "screen")]
        dxe_support::time::wait(core::time::Duration::from_secs(15));
        psci::reset(H::PSCI)
    }
}
