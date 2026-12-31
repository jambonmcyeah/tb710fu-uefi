	ldr x1, =0x90000000
	ldr x2, =0x4b434142204c4c41	// "ALL BACK"
	str x2, [x1]
	str x0, [x1, #8]
	b .
