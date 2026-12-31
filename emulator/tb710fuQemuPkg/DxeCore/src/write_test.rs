//! Overwrites the second disk of QEMU and checks what is on it then.
//!
//! SPDX-License-Identifier: BSD-2-Clause-Patent

use alloc::{vec, vec::Vec};
use core::ptr;

use patina::{
    component::{
        component,
        protocol::Protocol,
        service::{Service, uefi_services::protocol::ProtocolServices},
    },
    error::{EfiError, Result},
    standard::efi::protocols::block_io,
};

/// The one that `disk.sh` makes for this.
const BLOCKS: u64 = 32768;

/// Runs the test.
#[derive(Default)]
pub struct WriteTest;

/// Different for each block and position.
fn fill(buffer: &mut [u8], block: u64, seed: u64) {
    for (i, word) in buffer.as_chunks_mut::<8>().0.iter_mut().enumerate() {
        let value = (block * 512 + i as u64 + 1).wrapping_mul(0x9e37_79b9_7f4a_7c15 ^ seed);
        *word = value.to_le_bytes();
    }
}

fn test(disk: &block_io::Protocol) -> Result<u64> {
    // SAFETY: The driver sets it.
    let media = unsafe { &*disk.media };
    let size = media.block_size as usize;
    let this = ptr::from_ref(disk).cast_mut();
    // SAFETY: These are the functions of this protocol, with buffers of this size.
    let read = |block: u64, buffer: &mut [u8]| unsafe {
        EfiError::status_to_result((disk.read_blocks)(this, 0, block, buffer.len(), buffer.as_mut_ptr().cast()))
    };
    // SAFETY: As above.
    let write = |block: u64, buffer: &mut [u8]| unsafe {
        EfiError::status_to_result((disk.write_blocks)(this, 0, block, buffer.len(), buffer.as_mut_ptr().cast()))
    };

    let mut expected: Vec<u8> = vec![0; 1024 * size];
    for (round, (first, count)) in
        [(0u64, 1024usize), (5, 1), (100, 64), (200, 65), (300, 63), (400, 300), (1023, 1), (0, 2)]
            .into_iter()
            .enumerate()
    {
        // One byte more, so that it is not aligned
        let mut data = vec![0; count * size + 1];
        fill(&mut data[1..], first, round as u64);
        write(BLOCKS - 1024 + first, &mut data[1..])?;
        expected[first as usize * size..][..count * size].copy_from_slice(&data[1..]);
        let mut all = vec![0; 1024 * size];
        read(BLOCKS - 1024, &mut all)?;
        if all != expected {
            return Err(EfiError::VolumeCorrupted);
        }
    }

    // Not even a part of what does not fit
    let mut data = vec![0; 2 * size];
    if write(BLOCKS - 1, &mut data).is_ok() || write(BLOCKS, &mut data).is_ok() || write(0, &mut data[1..]).is_ok() {
        return Err(EfiError::InvalidParameter);
    }
    let mut all = vec![0; 1024 * size];
    read(BLOCKS - 1024, &mut all)?;
    // SAFETY: As above.
    EfiError::status_to_result(unsafe { (disk.flush_blocks)(this) })?;
    if all == expected { Ok(1024 * size as u64) } else { Err(EfiError::VolumeCorrupted) }
}

#[component]
impl WriteTest {
    fn entry_point(self, _disk: Protocol<block_io::Protocol>, protocols: Service<ProtocolServices>) -> Result<()> {
        for handle in protocols.locate_handles_for::<block_io::Protocol>()? {
            protocols.with_protocol_on(handle, |disk: &block_io::Protocol| {
                // SAFETY: The driver sets it.
                if unsafe { &*disk.media }.last_block + 1 == BLOCKS {
                    log::info!("WRITE TEST: {:?}", test(disk));
                }
            })?;
        }
        Ok(())
    }
}
