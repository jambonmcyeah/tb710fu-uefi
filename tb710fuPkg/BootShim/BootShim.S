/*
 * What ABL starts instead of Linux: copies the firmware to its address.
 *
 * If the image has a second payload, it is started when the previous start of
 * the firmware failed.
 *
 * SPDX-License-Identifier: BSD-2-Clause-Patent
 */

#define FD_BASE		0xa7100000
#define FD_SIZE		0x300000
/* In the region FD_Reserved: a copy of the devicetree from ABL, see dt_fixup.rs */
#define ABL_FDT		0xa7400000
#define ABL_FDT_MAX	0x200000
/*
 * The zone of ramoops for messages of programs, see RamoopsSerialPortLib. Linux
 * has nothing for it, so the log of the last Linux stays in the console zone.
 */
#define LOG_ZONE	0xac380000
#define LOG_ZONE_SIZE	0x80000
#define LOG_SIGNATURE	0x43474244
#define LOG_CAPACITY	160000
/*
 * Linux corrects the header with this checksum. It is for a full log, so Linux
 * sees all of it, whatever size the firmware wrote last.
 */
#define LOG_CHECKSUM	(LOG_ZONE + LOG_ZONE_SIZE - 64)
/* Behind the log. The firmware removes it when it worked, see fallback.rs */
#define MARKER		(LOG_ZONE + 16 + LOG_CAPACITY)
#define MARKER_VALUE	0xc6a2751e08f93bd4
/* So many bits may be lost while the tablet is off for a moment */
#define MARKER_BITS	12

#ifdef FALLBACK
#define IMAGE_SIZE	(FALLBACK + 0x600000)
#else
#define IMAGE_SIZE	(FD_SIZE + 0x1000)
#endif

	.macro	write_checksum
	ldr	x5, =LOG_CHECKSUM
	adr	x6, checksum
	ldp	x2, x3, [x6]
	stp	x2, x3, [x5]
	ldp	x2, x3, [x6, #16]
	stp	x2, x3, [x5, #16]
	ldp	x2, x3, [x6, #32]
	stp	x2, x3, [x5, #32]
	ldp	x2, x3, [x6, #48]
	stp	x2, x3, [x5, #48]
	.endm

	.text
	.globl _start
_start:
	/* The header of a Linux image */
	adr	x4, payload
	b	1f
	.quad	0			/* Offset */
	.quad	IMAGE_SIZE
	.quad	0xa			/* Little endian, 4 KiB pages, anywhere */
	.quad	0, 0, 0
	.ascii	"ARM\x64"
	.long	0

1:	ldr	x9, =LOG_ZONE
	ldr	w10, =LOG_SIGNATURE
	ldr	x11, =MARKER
	ldr	x12, =MARKER_VALUE

#ifdef FALLBACK
	/* Count the bits that differ */
	ldr	x5, [x11]
	eor	x5, x5, x12
	mov	w6, #0
2:	cbz	x5, 3f
	sub	x7, x5, #1
	and	x5, x5, x7
	add	w6, w6, #1
	b	2b
3:	cmp	w6, #MARKER_BITS
	b.hi	4f

	/* Pass on the whole log, its size may be damaged */
	str	xzr, [x11]
	ldr	w6, =LOG_CAPACITY
	stp	w10, wzr, [x9]
	str	w6, [x9, #8]
	write_checksum
	dsb	sy
	ldr	x5, =FALLBACK - 0x1000
	add	x4, x4, x5
	br	x4
4:
#endif

	/* An empty log */
	mov	x5, x9
5:	stp	xzr, xzr, [x5], #16
	cmp	x5, x11
	b.lo	5b
	str	w10, [x9]
	str	x12, [x11]
	write_checksum

	/* Keep the devicetree, its memory is free for the firmware */
	ldr	x5, =ABL_FDT
	str	xzr, [x5]
	cbz	x0, 7f
	ldr	x6, [x0]
	str	x6, [x5]		/* For the log if it is unusable */
	ldr	w7, =0xedfe0dd0		/* The magic number, big endian */
	cmp	w6, w7
	b.ne	7f
	ldr	w6, [x0, #4]
	rev	w6, w6
	mov	w7, #ABL_FDT_MAX
	cmp	w6, w7
	b.hi	7f
6:	ldr	x7, [x0], #8
	str	x7, [x5], #8
	subs	x6, x6, #8
	b.hi	6b
7:
	ldr	x5, =FD_BASE
	mov	x8, x5
	mov	x6, #FD_SIZE
8:	ldp	x2, x3, [x4], #16
	stp	x2, x3, [x5], #16
	subs	x6, x6, #16
	b.ne	8b

	dsb	sy
	ic	iallu
	dsb	sy
	isb
	br	x8

	.ltorg
	.balign	8
checksum:			/* From tools/ecc.py */
	.byte	0x59, 0xb6, 0x86, 0x2c, 0x11, 0x8a, 0xf1, 0x3c, 0xae, 0xec, 0x38, 0x29, 0xf7, 0xf0, 0xe5, 0x89
	.byte	0xf4, 0x60, 0xb0, 0x44, 0x9f, 0x7c, 0x8b, 0xd2, 0x82, 0x65, 0xe1, 0x11, 0x16, 0xdf, 0x02, 0x89
	.byte	0x70, 0x15, 0x69, 0x0e, 0x52, 0xb1, 0xc8, 0xc1, 0x1f, 0xca, 0x9b, 0x2c, 0xb0, 0x9d, 0xa0, 0x80
	.byte	0x80, 0x0b, 0xc2, 0x67, 0xc4, 0xff, 0x1f, 0x95, 0xc1, 0xf4, 0xff, 0xd8, 0x15, 0x94, 0x91, 0xcf
	.balign	0x1000
payload:
