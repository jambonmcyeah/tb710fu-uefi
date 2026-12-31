//! The disk of QEMU's virt machine, for tests.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

use alloc::alloc::{Layout, alloc_zeroed, dealloc};
use core::ptr::NonNull;

use dxe_disk::Disk;
use dxe_support::device_path::VendorDevicePath;
use patina::{
    BinaryGuid,
    component::{
        component,
        service::{
            Service,
            uefi_services::{protocol::ProtocolServices, tpl::TplServices},
        },
    },
    error::{EfiError, Result},
};
use virtio_drivers::{
    BufferDirection, Hal, PAGE_SIZE, PhysAddr,
    device::blk::{SECTOR_SIZE, VirtIOBlk},
    transport::{DeviceType, Transport, mmio::MmioTransport},
};

/// The first device goes into the last of the 32 slots.
const SLOT: usize = 0x0A00_3E00;
const SLOT_SIZE: usize = 0x200;

const VENDOR: BinaryGuid = BinaryGuid::from_string("3f1c1a52-6f0e-4b8e-8a51-9d1d2b7c0a11");

struct Firmware;

fn pages(count: usize) -> Layout {
    Layout::from_size_align(count * PAGE_SIZE, PAGE_SIZE).expect("a valid size")
}

// SAFETY: Addresses are the same for the processor and the devices, and QEMU
// has no caches to take care of.
unsafe impl Hal for Firmware {
    fn dma_alloc(count: usize, _: BufferDirection, _: bool) -> (PhysAddr, NonNull<u8>) {
        // SAFETY: The size is not zero.
        let memory = NonNull::new(unsafe { alloc_zeroed(pages(count)) }).expect("enough memory");
        (memory.as_ptr() as PhysAddr, memory)
    }

    unsafe fn dma_dealloc(_: PhysAddr, memory: NonNull<u8>, count: usize, _: bool) -> i32 {
        // SAFETY: It comes from `dma_alloc` with the same size.
        unsafe { dealloc(memory.as_ptr(), pages(count)) };
        0
    }

    unsafe fn mmio_phys_to_virt(address: PhysAddr, _: usize) -> NonNull<u8> {
        NonNull::new(address as *mut u8).expect("a valid address")
    }

    unsafe fn share(buffer: NonNull<[u8]>, _: BufferDirection, _: bool) -> PhysAddr {
        buffer.as_ptr().cast::<u8>() as PhysAddr
    }

    unsafe fn unshare(_: PhysAddr, _: NonNull<[u8]>, _: BufferDirection, _: bool) {}
}

struct VirtioDisk(VirtIOBlk<Firmware, MmioTransport<'static>>);

fn failed(error: virtio_drivers::Error) -> EfiError {
    log::error!("Virtio disk: {error}");
    EfiError::DeviceError
}

impl Disk for VirtioDisk {
    fn block_size(&self) -> u32 {
        SECTOR_SIZE as u32
    }

    fn blocks(&self) -> u64 {
        self.0.capacity()
    }

    fn read_only(&self) -> bool {
        self.0.readonly()
    }

    fn read(&mut self, block: u64, buffer: &mut [u8]) -> Result<()> {
        self.0.read_blocks(block as usize, buffer).map_err(failed)
    }

    fn write(&mut self, block: u64, buffer: &[u8]) -> Result<()> {
        self.0.write_blocks(block as usize, buffer).map_err(failed)
    }

    fn flush(&mut self) -> Result<()> {
        self.0.flush().map_err(failed)
    }
}

/// Looks for the disk and installs it.
#[derive(Default)]
pub struct VirtioDisks;

#[component]
impl VirtioDisks {
    fn entry_point(self, protocols: Service<ProtocolServices>, tpl: Service<TplServices>) -> Result<()> {
        let header = NonNull::new(SLOT as *mut _).ok_or(EfiError::InvalidParameter)?;
        // SAFETY: The virt machine always has this slot.
        let transport = unsafe { MmioTransport::new(header, SLOT_SIZE) }.map_err(|_| EfiError::NotFound)?;
        if transport.device_type() != DeviceType::Block {
            return Err(EfiError::NotFound);
        }

        let disk = VirtioDisk(VirtIOBlk::new(transport).map_err(failed)?);
        log::info!("Virtio disk with {} blocks", disk.blocks());
        dxe_disk::install(disk, VendorDevicePath::leak(VENDOR, [0]), &protocols, tpl)
    }
}
