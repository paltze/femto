; Machin's Formula Pi Calculator (Extended: 2,047 digits)
; pi = 16 * atan(1/5) - 4 * atan(1/239)
;
; Computes 2,047 digits of Pi using three 1,030-byte (0x0406) Base-100
; big-endian fixed-point arrays in static RAM:
;   sum   : 0x8000 .. 0x8405  (1 integer + 1,023 fractional + 6 guard bytes)
;   power : 0x9000 .. 0x9405
;   term  : 0xA000 .. 0xA405
;
; Packs sum[0..1023] into BCD at 0xF001 .. 0xF400 (1,024 bytes):
;   0xF001: 03  0xF002: 14  0xF003: 15  0xF004: 92  0xF005: 65 ...

main:
    CALL solve
    JMP exit


; --- Solve Routine Start --- ;

solve:
    PUSH R6
    PUSH R7
    PUSH R8
    PUSH R9
    PUSH R10

    ; Zero sum (0x8000), power (0x9000), and term (0xA000)
    MOVI R0, 0x80
    CALL b100_zero
    MOVI R0, 0x90
    CALL b100_zero
    MOVI R0, 0xA0
    CALL b100_zero


    ; === Term 1: sum += 16 * atan(1/5) === ;

    ; Initialize power = 16 / 5 = 3.20
    MOVI R0, 0x90
    CLR R1
    MOVI R2, 3
    STORE R2, R0, R1    ; power[0] = 3
    INC R1
    MOVI R2, 20
    STORE R2, R0, R1    ; power[1] = 20

    ; Active range start (R6:R7) = 0, divisor k (R8:R9) = 1
    CLR R6              ; start_hi = 0
    CLR R7              ; start_lo = 0
    CLR R8              ; k_hi = 0
    MOVI R9, 1          ; k_lo = 1

atan5_loop:
    ; Skip leading zero bytes of power; stop when all 1,030 bytes are zero
    MOV R0, R6
    MOV R1, R7
    CALL advance_start
    MOV R6, R0
    MOV R7, R1
    JNZ atan5_done, R2

    ; term = power / k
    MOVI R0, 0x90       ; src = power
    MOVI R1, 0xA0       ; dst = term
    MOV R2, R6          ; start_hi
    MOV R3, R7          ; start_lo
    MOV R4, R8          ; k_hi
    MOV R5, R9          ; k_lo
    CALL b100_div_u16

    ; If (k & 0b10) == 0 -> sum += term, else -> sum -= term
    MOVI R0, 0b10
    AND R0, R9, R0
    JNZ atan5_sub, R0

    MOV R0, R6
    MOV R1, R7
    CALL b100_add
    JMP atan5_next

atan5_sub:
    MOV R0, R6
    MOV R1, R7
    CALL b100_sub

atan5_next:
    ; power /= 25
    MOVI R0, 0x90
    MOV R1, R6
    MOV R2, R7
    CALL b100_div_25

    ; k += 2 (16-bit)
    MOVI R0, 2
    MOVI R1, 1
    ADD R9, R9, R0
    SHR R0, SR, R1
    ADD R8, R8, R0
    JMP atan5_loop

atan5_done:


    ; === Term 2: sum -= 4 * atan(1/239) === ;

    ; Zero power and initialize power = 4 / 239
    MOVI R0, 0x90
    CALL b100_zero

    MOVI R0, 0x90
    CLR R1
    MOVI R2, 4
    STORE R2, R0, R1    ; power[0] = 4

    MOVI R0, 0x90       ; src = power
    MOVI R1, 0x90       ; dst = power (in-place)
    CLR R2              ; start_hi = 0
    CLR R3              ; start_lo = 0
    CLR R4              ; k_hi = 0
    MOVI R5, 239        ; k_lo = 239
    CALL b100_div_u16

    CLR R6              ; start_hi = 0
    CLR R7              ; start_lo = 0
    CLR R8              ; k_hi = 0
    MOVI R9, 1          ; k_lo = 1

atan239_loop:
    MOV R0, R6
    MOV R1, R7
    CALL advance_start
    MOV R6, R0
    MOV R7, R1
    JNZ atan239_done, R2

    ; term = power / k
    MOVI R0, 0x90       ; src = power
    MOVI R1, 0xA0       ; dst = term
    MOV R2, R6          ; start_hi
    MOV R3, R7          ; start_lo
    MOV R4, R8          ; k_hi
    MOV R5, R9          ; k_lo
    CALL b100_div_u16

    ; Negated signs: if (k & 0b10) == 0 -> sum -= term, else -> sum += term
    MOVI R0, 0b10
    AND R0, R9, R0
    JNZ atan239_add, R0

    MOV R0, R6
    MOV R1, R7
    CALL b100_sub
    JMP atan239_next

atan239_add:
    MOV R0, R6
    MOV R1, R7
    CALL b100_add

atan239_next:
    ; power /= 239^2 (57121 = 0xDF21) in a single pass
    MOVI R0, 0x90       ; src = power
    MOVI R1, 0x90       ; dst = power (in-place)
    MOV R2, R6          ; start_hi
    MOV R3, R7          ; start_lo
    MOVI R4, 0xDF       ; 57121 >> 8
    MOVI R5, 0x21       ; 57121 & 0xFF
    CALL b100_div_u16

    ; k += 2 (16-bit)
    MOVI R0, 2
    MOVI R1, 1
    ADD R9, R9, R0
    SHR R0, SR, R1
    ADD R8, R8, R0
    JMP atan239_loop

atan239_done:


    ; === Pack sum[0..1023] (0x8000..0x83FF) into BCD at 0xF001..0xF400 === ;
    MOVI R0, 0x80       ; src_hi
    CLR R1              ; src_lo
    MOVI R2, 0xF0       ; dst_hi
    MOVI R3, 0x01       ; dst_lo
    MOVI R7, 1          ; SR shift constant
    MOVI R9, 10         ; BCD radix
    MOVI R10, 0x84      ; stop when src_hi == 0x84 (1,024 bytes written)

pack_loop:
    SUB R6, R0, R10
    JZ pack_done, R6

    LOAD R4, R0, R1     ; R4 = Base-100 byte (0..99)
    CLR R5              ; tens = 0

bcd_loop:
    SUB R6, R4, R9      ; R6 = R4 - 10
    SHR R8, SR, R7      ; borrow bit (1 iff R4 < 10)
    JNZ bcd_done, R8
    MOV R4, R6          ; R4 -= 10
    INC R5              ; tens++
    JMP bcd_loop

bcd_done:
    MOVI R6, 4
    SHL R5, R5, R6      ; tens << 4
    OR R4, R5, R4       ; (tens << 4) | ones
    STORE R4, R2, R3    ; write BCD byte to 0xF001..0xF400

    ; src++
    INC R1
    JNZ pack_src_ok, R1
    INC R0
pack_src_ok:

    ; dst++
    INC R3
    JNZ pack_loop, R3
    INC R2
    JMP pack_loop

pack_done:
    POP R10
    POP R9
    POP R8
    POP R7
    POP R6
    RET

; --- Solve Routine End --- ;


; --- Zero 1,030-Byte Page-Aligned Array Start --- ;
;; R0: base_hi (zeroes (R0 << 8) .. (R0 << 8) + 0x0405)

b100_zero:
    MOV R1, R0          ; ptr_hi
    CLR R2              ; ptr_lo
    CLR R3              ; zero
    MOVI R4, 4          ; 4 full pages = 1,024 bytes

b100_zero_page:
    JZ b100_zero_rem_init, R4
    DEC R4
b100_zero_256:
    STORE R3, R1, R2
    INC R2
    JNZ b100_zero_256, R2
    INC R1
    JMP b100_zero_page

b100_zero_rem_init:
    MOVI R4, 6          ; + 6 guard bytes = 1,030 bytes
b100_zero_rem:
    JZ b100_zero_done, R4
    DEC R4
    STORE R3, R1, R2
    INC R2
    JMP b100_zero_rem

b100_zero_done:
    RET

; --- Zero 1,030-Byte Page-Aligned Array End --- ;


; --- Advance Leading-Zero Offset of power (0x9000..0x9405) Start --- ;
;; In:  R0 = start_hi, R1 = start_lo
;; Out: R0 = new start_hi, R1 = new start_lo, R2 = 1 if reached end (0x0406)

advance_start:
    MOVI R3, 6
    SUB R3, R1, R3
    JNZ adv_check_byte, R3
    MOVI R3, 4
    SUB R3, R0, R3
    JNZ adv_check_byte, R3
    MOVI R2, 1
    RET

adv_check_byte:
    MOVI R3, 0x90
    ADD R3, R3, R0
    LOAD R4, R3, R1
    JNZ adv_non_zero, R4

    INC R1
    JNZ advance_start, R1
    INC R0
    JMP advance_start

adv_non_zero:
    CLR R2
    RET

; --- Advance Leading-Zero Offset End --- ;


; --- Base-100 Addition: sum += term (Big-Endian) Start --- ;
;; Adds term[start..1029] into sum[start..1029] and propagates any carry upward.
;; R0: start_hi (0..4)
;; R1: start_lo (0..255)

b100_add:
    PUSH R6
    PUSH R7

    MOV R6, R0          ; start_hi
    MOV R7, R1          ; start_lo
    MOVI R4, 4          ; off_hi = 0x04
    MOVI R5, 5          ; off_lo = 0x05 (index 1,029 = LSB)
    CLR R2              ; carry = 0
    MOVI R3, 1          ; SR shift constant

b100_add_loop:
    MOVI R0, 0x80
    ADD R0, R0, R4
    LOAD R0, R0, R5     ; sum[off]

    MOVI R1, 0xA0
    ADD R1, R1, R4
    LOAD R1, R1, R5     ; term[off]

    ADD R1, R1, R0      ; sum + term (max 198)
    ADD R1, R1, R2      ; + carry    (max 199)

    MOVI R0, 100
    SUB R0, R1, R0      ; R0 = R1 - 100; borrow set iff R1 < 100
    SHR R2, SR, R3      ; R2 = 1 if R1 < 100, else 0
    JNZ b100_add_no_carry, R2

    MOVI R1, 0x80
    ADD R1, R1, R4
    STORE R0, R1, R5
    MOVI R2, 1
    JMP b100_add_check

b100_add_no_carry:
    MOVI R0, 0x80
    ADD R0, R0, R4
    STORE R1, R0, R5
    CLR R2

b100_add_check:
    SUB R0, R5, R7
    JNZ b100_add_dec, R0
    SUB R0, R4, R6
    JZ b100_add_prop, R0

b100_add_dec:
    JNZ b100_add_dec_lo, R5
    DEC R4
b100_add_dec_lo:
    DEC R5
    JMP b100_add_loop

b100_add_prop:
    JZ b100_add_done, R2
    OR R0, R4, R5
    JZ b100_add_done, R0

    JNZ b100_add_prop_lo, R5
    DEC R4
b100_add_prop_lo:
    DEC R5

    MOVI R0, 0x80
    ADD R0, R0, R4
    LOAD R1, R0, R5
    INC R1
    MOVI R2, 100
    SUB R2, R1, R2
    JNZ b100_add_prop_stop, R2

    CLR R1
    STORE R1, R0, R5
    MOVI R2, 1
    JMP b100_add_prop

b100_add_prop_stop:
    STORE R1, R0, R5

b100_add_done:
    POP R7
    POP R6
    RET

; --- Base-100 Addition End --- ;


; --- Base-100 Subtraction: sum -= term (Big-Endian) Start --- ;
;; Subtracts term[start..1029] from sum[start..1029] and propagates borrow upward.
;; R0: start_hi (0..4)
;; R1: start_lo (0..255)

b100_sub:
    PUSH R6
    PUSH R7

    MOV R6, R0          ; start_hi
    MOV R7, R1          ; start_lo
    MOVI R4, 4          ; off_hi = 0x04
    MOVI R5, 5          ; off_lo = 0x05 (index 1,029 = LSB)
    CLR R2              ; borrow = 0
    MOVI R3, 1          ; SR shift constant

b100_sub_loop:
    MOVI R0, 0x80
    ADD R0, R0, R4
    LOAD R0, R0, R5     ; sum[off]

    MOVI R1, 0xA0
    ADD R1, R1, R4
    LOAD R1, R1, R5     ; term[off]

    ADD R1, R1, R2      ; term[off] + borrow (0..100)
    SUB R0, R0, R1      ; sum[off] - (term[off] + borrow)
    SHR R2, SR, R3      ; R2 = 1 if borrow occurred, else 0
    JZ b100_sub_no_borrow, R2

    MOVI R1, 100
    ADD R0, R0, R1

b100_sub_no_borrow:
    MOVI R1, 0x80
    ADD R1, R1, R4
    STORE R0, R1, R5

    SUB R0, R5, R7
    JNZ b100_sub_dec, R0
    SUB R0, R4, R6
    JZ b100_sub_prop, R0

b100_sub_dec:
    JNZ b100_sub_dec_lo, R5
    DEC R4
b100_sub_dec_lo:
    DEC R5
    JMP b100_sub_loop

b100_sub_prop:
    JZ b100_sub_done, R2
    OR R0, R4, R5
    JZ b100_sub_done, R0

    JNZ b100_sub_prop_lo, R5
    DEC R4
b100_sub_prop_lo:
    DEC R5

    MOVI R0, 0x80
    ADD R0, R0, R4
    LOAD R1, R0, R5
    JNZ b100_sub_prop_stop, R1

    MOVI R1, 99
    STORE R1, R0, R5
    MOVI R2, 1
    JMP b100_sub_prop

b100_sub_prop_stop:
    DEC R1
    STORE R1, R0, R5

b100_sub_done:
    POP R7
    POP R6
    RET

; --- Base-100 Subtraction End --- ;


; --- Base-100 In-Place Division by 25 Start --- ;
;; Uses exact Base-100 identity: q = (rem << 2) + (digit / 25), rem = digit % 25
;; R0: base_hi
;; R1: start_hi (0..4)
;; R2: start_lo (0..255)

b100_div_25:
    PUSH R6
    PUSH R7
    PUSH R8

    MOVI R4, 4
    ADD R4, R0, R4      ; end_hi = base_hi + 4
    ADD R1, R0, R1      ; ptr_hi = base_hi + start_hi
    CLR R3              ; rem = 0 (0..24)
    MOVI R7, 25
    MOVI R8, 1

b100_div25_loop:
    MOVI R0, 6
    SUB R0, R2, R0
    JNZ b100_div25_body, R0
    SUB R0, R1, R4
    JZ b100_div25_done, R0

b100_div25_body:
    LOAD R5, R1, R2     ; digit (0..99)
    MOVI R0, 2
    SHL R6, R3, R0      ; q = rem * 4 (0..96)

b100_div25_sub:
    SUB R0, R5, R7      ; digit - 25
    SHR R3, SR, R8      ; borrow = 1 iff R5 < 25
    JNZ b100_div25_store, R3
    MOV R5, R0
    INC R6
    JMP b100_div25_sub

b100_div25_store:
    STORE R6, R1, R2
    MOV R3, R5          ; new rem = digit % 25

    INC R2
    JNZ b100_div25_loop, R2
    INC R1
    JMP b100_div25_loop

b100_div25_done:
    POP R8
    POP R7
    POP R6
    RET

; --- Base-100 In-Place Division by 25 End --- ;


; --- Base-100 Division by 16-bit Unsigned Divisor Start --- ;
;; Computes dst[start..1029] = src[start..1029] / k (supports dst == src)
;; Uses 24-bit remainder and 7-bit binary long division (valid for 1 <= k <= 65535)
;; R0: src_hi
;; R1: dst_hi
;; R2: start_hi (0..4)
;; R3: start_lo (0..255)
;; R4: k_hi
;; R5: k_lo

b100_div_u16:
    PUSH R6
    PUSH R7
    PUSH R8
    PUSH R9
    PUSH R10

    ; Local stack frame (7 bytes):
    ;   SP+0: src_hi    SP+1: dst_hi
    ;   SP+2: off_hi    SP+3: off_lo
    ;   SP+4: k64_0     SP+5: k64_1     SP+6: k64_2
    MOVI R6, 7
    SUB SP, SP, R6

    STORE R0, SP, SP    ; SP+0 = src_hi
    MOVI R6, 1
    STORE R1, SP, R6    ; SP+1 = dst_hi
    MOVI R6, 2
    STORE R2, SP, R6    ; SP+2 = off_hi
    MOVI R6, 3
    STORE R3, SP, R6    ; SP+3 = off_lo

    ; Precompute 24-bit k64 = (k_hi:k_lo) << 6
    MOVI R7, 6
    MOVI R8, 2

    SHL R0, R5, R7      ; k64_0 = k_lo << 6
    MOVI R6, 4
    STORE R0, SP, R6

    SHR R0, R5, R8      ; k_lo >> 2
    SHL R1, R4, R7      ; k_hi << 6
    OR R0, R0, R1       ; k64_1 = (k_lo >> 2) | (k_hi << 6)
    MOVI R6, 5
    STORE R0, SP, R6

    SHR R0, R4, R8      ; k64_2 = k_hi >> 2
    MOVI R6, 6
    STORE R0, SP, R6

    ; Persistent loop state: R8:R7:R6 = 24-bit rem, R9 = 1
    CLR R6              ; rem0 = 0
    CLR R7              ; rem1 = 0
    CLR R8              ; rem2 = 0
    MOVI R9, 1          ; SR shift constant

b100_div16_byte_loop:
    ; Stop when off == (4, 6) [1,030 bytes processed]
    MOVI R0, 3
    LOAD R3, SP, R0     ; off_lo
    MOVI R1, 6
    SUB R1, R3, R1
    JNZ b100_div16_body, R1
    MOVI R0, 2
    LOAD R2, SP, R0     ; off_hi
    MOVI R1, 4
    SUB R1, R2, R1
    JZ b100_div16_done, R1

b100_div16_body:
    ; Compute 24-bit rem = rem * 100 + src[off] via 100 = 4 + 32 + 64

    ; x = 2 * rem
    ADD R6, R6, R6
    SHR R0, SR, R9
    ADD R7, R7, R7
    SHR R1, SR, R9
    ADD R7, R7, R0
    ADD R8, R8, R8
    ADD R8, R8, R1

    ; x = 4 * rem
    ADD R6, R6, R6
    SHR R0, SR, R9
    ADD R7, R7, R7
    SHR R1, SR, R9
    ADD R7, R7, R0
    ADD R8, R8, R8
    ADD R8, R8, R1

    ; acc (R4:R3:R2) = 4 * rem
    MOV R2, R6
    MOV R3, R7
    MOV R4, R8

    ; x = 8 * rem
    ADD R6, R6, R6
    SHR R0, SR, R9
    ADD R7, R7, R7
    SHR R1, SR, R9
    ADD R7, R7, R0
    ADD R8, R8, R8
    ADD R8, R8, R1

    ; x = 16 * rem
    ADD R6, R6, R6
    SHR R0, SR, R9
    ADD R7, R7, R7
    SHR R1, SR, R9
    ADD R7, R7, R0
    ADD R8, R8, R8
    ADD R8, R8, R1

    ; x = 32 * rem
    ADD R6, R6, R6
    SHR R0, SR, R9
    ADD R7, R7, R7
    SHR R1, SR, R9
    ADD R7, R7, R0
    ADD R8, R8, R8
    ADD R8, R8, R1

    ; acc += 32 * rem  (36 * rem)
    ADD R2, R2, R6
    SHR R0, SR, R9
    ADD R3, R3, R7
    SHR R1, SR, R9
    ADD R3, R3, R0
    SHR R0, SR, R9
    OR R0, R0, R1
    ADD R4, R4, R8
    ADD R4, R4, R0

    ; x = 64 * rem
    ADD R6, R6, R6
    SHR R0, SR, R9
    ADD R7, R7, R7
    SHR R1, SR, R9
    ADD R7, R7, R0
    ADD R8, R8, R8
    ADD R8, R8, R1

    ; rem = 64 * rem + acc  (100 * rem)
    ADD R6, R6, R2
    SHR R0, SR, R9
    ADD R7, R7, R3
    SHR R1, SR, R9
    ADD R7, R7, R0
    SHR R0, SR, R9
    OR R0, R0, R1
    ADD R8, R8, R4
    ADD R8, R8, R0

    ; rem += src[off]
    LOAD R0, SP, SP     ; src_hi
    MOVI R1, 2
    LOAD R2, SP, R1     ; off_hi
    MOVI R1, 3
    LOAD R3, SP, R1     ; off_lo
    ADD R0, R0, R2
    LOAD R5, R0, R3     ; digit

    ADD R6, R6, R5
    SHR R0, SR, R9
    ADD R7, R7, R0
    SHR R0, SR, R9
    ADD R8, R8, R0

    ; 7-bit binary long division: s (R4:R3:R2) = 64*k down to 1*k
    MOVI R0, 4
    LOAD R2, SP, R0     ; s0
    MOVI R0, 5
    LOAD R3, SP, R0     ; s1
    MOVI R0, 6
    LOAD R4, SP, R0     ; s2

    CLR R5              ; quotient q = 0
    MOVI R10, 7         ; 7 bits (0..99 < 128)

b100_div16_bit_loop:
    ADD R5, R5, R5      ; q <<= 1

    ; Compare rem (R8:R7:R6) >= s (R4:R3:R2)
    SUB R0, R8, R4
    SHR R1, SR, R9
    JNZ b100_div16_no_sub, R1
    JNZ b100_div16_do_sub, R0

    SUB R0, R7, R3
    SHR R1, SR, R9
    JNZ b100_div16_no_sub, R1
    JNZ b100_div16_do_sub, R0

    SUB R0, R6, R2
    SHR R1, SR, R9
    JNZ b100_div16_no_sub, R1

b100_div16_do_sub:
    ; rem -= s (24-bit overflow-safe)
    SUB R6, R6, R2
    SHR R0, SR, R9      ; borrow0

    SUB R7, R7, R3
    SHR R1, SR, R9
    SUB R7, R7, R0
    SHR R0, SR, R9
    OR R0, R0, R1       ; borrow1

    SUB R8, R8, R4
    SUB R8, R8, R0

    INC R5              ; q |= 1

b100_div16_no_sub:
    DEC R10
    JZ b100_div16_store, R10

    ; s >>= 1 (exact; bottom 6 bits of k64 started as 0)
    SHR R2, R2, R9
    AND R0, R3, R9
    MOVI R1, 7
    SHL R0, R0, R1
    OR R2, R2, R0

    SHR R3, R3, R9
    AND R0, R4, R9
    SHL R0, R0, R1
    OR R3, R3, R0

    SHR R4, R4, R9
    JMP b100_div16_bit_loop

b100_div16_store:
    MOVI R0, 1
    LOAD R1, SP, R0     ; dst_hi
    MOVI R0, 2
    LOAD R2, SP, R0     ; off_hi
    MOVI R0, 3
    LOAD R3, SP, R0     ; off_lo
    ADD R1, R1, R2
    STORE R5, R1, R3    ; dst[off] = q

    ; off++
    INC R3
    JNZ b100_div16_off_ok, R3
    INC R2
    MOVI R0, 2
    STORE R2, SP, R0
b100_div16_off_ok:
    MOVI R0, 3
    STORE R3, SP, R0
    JMP b100_div16_byte_loop

b100_div16_done:
    MOVI R0, 7
    ADD SP, SP, R0
    POP R10
    POP R9
    POP R8
    POP R7
    POP R6
    RET

; --- Base-100 Division by 16-bit Unsigned Divisor End --- ;

exit:
