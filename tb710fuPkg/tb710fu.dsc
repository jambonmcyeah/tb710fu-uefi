## @file
#  The firmware for the Lenovo Xiaoxin Pad Pro GT (TB710FU)
#
#  SPDX-License-Identifier: BSD-2-Clause-Patent
##

[Defines]
  PLATFORM_NAME                  = tb710fu
  PLATFORM_GUID                  = 0B7F6D2C-0A3E-4C58-9C61-6B4E0B9A7D31
  PLATFORM_VERSION               = 1.1
  DSC_SPECIFICATION              = 0x00010005
  OUTPUT_DIRECTORY               = Build/firmware

!include tb710fuPkg/Common.dsc.inc

[LibraryClasses]
  MemoryMapLib|tb710fuPkg/Library/MemoryMapLib/MemoryMapLib.inf
