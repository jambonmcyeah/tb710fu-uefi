//! The hardware of the tablet.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

use dxe_arm_smmu::pass_through;
use dxe_buttons::{DOWN, ENTER, InputKey, Source, UP};
use dxe_qcom_spmi::{Arbiter, Config};
use dxe_support::{psci::Conduit, registers::Mmio};
use dxe_ufs::Platform;
use patina::error::{EfiError, Result};
use tb710fu_firmware::Hardware;

/// The tablet itself.
pub struct Tablet;

impl Hardware for Tablet {
    const GIC_DISTRIBUTOR: u64 = 0x1710_0000;
    const GIC_REDISTRIBUTORS: u64 = 0x1718_0000;
    const PSCI: Conduit = Conduit::Smc;

    type Buttons = Buttons;

    fn buttons() -> Result<Buttons> {
        // SAFETY: This is the arbiter of the chip, and only used here.
        unsafe { Arbiter::new(&SPMI) }.map(Buttons)
    }

    type Storage = Storage;
    const STORAGE: Storage = Storage;
}

const SPMI: Config = Config { core: 0x0c40_0000, owners: 0x0c42_d000, observers: 0x0c44_0000, environment: 0 };

/// The chip PMK8550 has the power button and the reset input, which is
/// connected to Volume Down.
const PMK8550: u8 = 0;
const PON_STATUS: u16 = 0x1310;
const PON_STATUS_POWER: u8 = 1 << 7;
const PON_STATUS_RESET: u8 = 1 << 6;

/// Volume Up is at GPIO 6 of the chip PM8550 and pulls it low.
const PM8550: u8 = 1;
const GPIO6_STATUS: u16 = 0x8d10;
const GPIO_STATUS_HIGH: u8 = 1 << 0;

/// The buttons at the edge.
pub struct Buttons(Arbiter);

impl Source for Buttons {
    const KEYS: &'static [InputKey] = &[ENTER, UP, DOWN];

    fn read(&mut self) -> Result<u32> {
        let status = self.0.read(PMK8550, PON_STATUS)?;
        let gpio = self.0.read(PM8550, GPIO6_STATUS)?;
        let down = [status & PON_STATUS_POWER != 0, gpio & GPIO_STATUS_HIGH == 0, status & PON_STATUS_RESET != 0];
        Ok(down.iter().enumerate().map(|(i, &down)| u32::from(down) << i).sum())
    }
}

const SMMU: usize = 0x1500_0000;
const UFS_STREAM: u16 = 0x60;

/// The built-in storage. ABL started it.
pub struct Storage;

impl Platform for Storage {
    fn registers(&self) -> Result<Mmio> {
        // SAFETY: This is the controller, and only the driver uses it.
        Ok(unsafe { Mmio::new(0x01d8_4000) })
    }

    fn before_start(&self) -> Result<()> {
        // SAFETY: This is the IOMMU, and only used here.
        let result = pass_through(&unsafe { Mmio::new(SMMU) }, UFS_STREAM);
        log::info!("IOMMU for the storage: {result:?}");
        result.map(|_| ()).map_err(|_| EfiError::AccessDenied)
    }

    /// The first one has the partitions of Android's data and of NixOS. The
    /// others have the boot loaders.
    fn wants_unit(&self, unit: u8) -> bool {
        unit == 0
    }

    fn may_write(&self, unit: u8) -> bool {
        unit == 0
    }
}
