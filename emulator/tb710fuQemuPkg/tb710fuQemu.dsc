## @file
#  The firmware for QEMU's virt machine, to test it without the tablet
#
#  SPDX-License-Identifier: BSD-2-Clause-Patent
##

[Defines]
  PLATFORM_NAME                  = tb710fuQemu
  PLATFORM_GUID                  = D3B1F0C8-6E1B-4C0E-8E43-5E5B7C6A9F12
  PLATFORM_VERSION               = 1.1
  DSC_SPECIFICATION              = 0x00010005
  OUTPUT_DIRECTORY               = Build/firmware

!include tb710fuPkg/Common.dsc.inc

[LibraryClasses]
  MemoryMapLib|tb710fuQemuPkg/Library/MemoryMapLib/MemoryMapLib.inf

[PcdsFixedAtBuild]
  gArmTokenSpaceGuid.PcdMonitorConduitHvc|TRUE
