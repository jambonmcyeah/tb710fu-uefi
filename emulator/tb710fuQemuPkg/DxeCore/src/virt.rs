//! The hardware of QEMU's virt machine.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

use core::ptr;

use dxe_buttons::{ENTER, InputKey, Source};
use dxe_support::{
    psci::Conduit,
    registers::{Mmio, Registers},
};
use dxe_ufs::{Link, Platform};
use patina::error::{EfiError, Result};
use patina_dxe_core::{Add, Component};
use tb710fu_firmware::Hardware;

use crate::virtio::VirtioDisks;

/// The virt machine.
pub struct Virt;

impl Hardware for Virt {
    const GIC_DISTRIBUTOR: u64 = 0x0800_0000;
    const GIC_REDISTRIBUTORS: u64 = 0x080a_0000;
    const PSCI: Conduit = Conduit::Hvc;

    type Buttons = PowerButton;

    fn buttons() -> Result<PowerButton> {
        Ok(PowerButton)
    }

    type Storage = Storage;
    const STORAGE: Storage = Storage;

    fn more_components(add: &mut Add<Component>) {
        if cfg!(feature = "crash") {
            panic!("on purpose");
        }

        add.component(VirtioDisks);
        #[cfg(feature = "write-test")]
        add.component(crate::write_test::WriteTest);
    }
}

/// The data register of the GPIO controller for only pin 3, which is the power
/// button. `system_powerdown` in the monitor of QEMU presses it.
const POWER: *const u32 = (0x0903_0000 + (1 << 3 << 2)) as *const u32;

/// The power button.
pub struct PowerButton;

impl Source for PowerButton {
    const KEYS: &'static [InputKey] = &[ENTER];

    fn read(&mut self) -> Result<u32> {
        // SAFETY: The machine always has this register.
        Ok(u32::from(unsafe { ptr::read_volatile(POWER) } != 0))
    }
}

/// The configuration of the PCI devices on the first bus.
const PCI: usize = 0x3f00_0000;
const DEVICE_ID: u32 = 0x0013_1b36;
/// The memory for the registers of PCI devices.
const WINDOW: u32 = 0x1000_0000;

const COMMAND: usize = 0x04;
const COMMAND_MEMORY_AND_DMA: u32 = 6;
const BAR0: usize = 0x10;

/// The first UFS controller on the PCI bus.
pub struct Storage;

impl Platform for Storage {
    fn registers(&self) -> Result<Mmio> {
        // SAFETY: The machine has the configuration of 32 devices there, and
        // only this uses it.
        let mut devices = (0..32).map(|slot| unsafe { Mmio::new(PCI + (slot << 15)) });
        let device = devices.find(|device| device.read(0) == DEVICE_ID).ok_or(EfiError::NotFound)?;
        device.write(BAR0, WINDOW);
        device.write(BAR0 + 4, 0);
        device.write(COMMAND, COMMAND_MEMORY_AND_DMA);
        // SAFETY: The registers are there now.
        Ok(unsafe { Mmio::new(WINDOW as usize) })
    }

    fn link(&self) -> Link {
        Link::Start
    }

    fn may_write(&self, _unit: u8) -> bool {
        true
    }
}
