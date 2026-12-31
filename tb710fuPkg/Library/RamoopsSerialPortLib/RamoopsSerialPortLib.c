/** @file
  Keep the log of the firmware in the console zone of ramoops. The next Linux
  shows it as /sys/fs/pstore/console-ramoops-0, also after a crash.

  The boot shim writes the header, because every module has its own copy of this
  library and none of them is the first one.

  SPDX-License-Identifier: BSD-2-Clause-Patent
**/

#include <Base.h>
#include <Library/SerialPortLib.h>

// The zone from ramoops@ac300000 in the devicetree, after one record of 256 KiB
#define ZONE_ADDRESS    0xAC380000ULL
#define ZONE_SIGNATURE  0x43474244U // "DBGC"
#define ZONE_CAPACITY   160000U     // The rest is for error correction

typedef struct {
  UINT32    Signature;
  UINT32    Start;
  UINT32    Size;
  UINT8     Data[];
} PERSISTENT_RAM_BUFFER;

RETURN_STATUS
EFIAPI
SerialPortInitialize (
  VOID
  )
{
  return RETURN_SUCCESS;
}

UINTN
EFIAPI
SerialPortWrite (
  IN UINT8  *Buffer,
  IN UINTN  NumberOfBytes
  )
{
  volatile PERSISTENT_RAM_BUFFER  *Zone;
  UINT32                          Size;
  UINTN                           Index;

  Zone = (volatile PERSISTENT_RAM_BUFFER *)(UINTN)ZONE_ADDRESS;
  Size = Zone->Size;
  if (Zone->Signature != ZONE_SIGNATURE) {
    return NumberOfBytes;
  }

  for (Index = 0; Index < NumberOfBytes && Size < ZONE_CAPACITY; Index++) {
    if (Buffer[Index] != '\r') {
      Zone->Data[Size++] = Buffer[Index];
    }
  }

  Zone->Size = Size;
  return NumberOfBytes;
}

UINTN
EFIAPI
SerialPortRead (
  OUT UINT8  *Buffer,
  IN  UINTN  NumberOfBytes
  )
{
  return 0;
}

BOOLEAN
EFIAPI
SerialPortPoll (
  VOID
  )
{
  return FALSE;
}

RETURN_STATUS
EFIAPI
SerialPortSetControl (
  IN UINT32  Control
  )
{
  return RETURN_UNSUPPORTED;
}

RETURN_STATUS
EFIAPI
SerialPortGetControl (
  OUT UINT32  *Control
  )
{
  return RETURN_UNSUPPORTED;
}

RETURN_STATUS
EFIAPI
SerialPortSetAttributes (
  IN OUT UINT64              *BaudRate,
  IN OUT UINT32              *ReceiveFifoDepth,
  IN OUT UINT32              *Timeout,
  IN OUT EFI_PARITY_TYPE     *Parity,
  IN OUT UINT8               *DataBits,
  IN OUT EFI_STOP_BITS_TYPE  *StopBits
  )
{
  return RETURN_UNSUPPORTED;
}
